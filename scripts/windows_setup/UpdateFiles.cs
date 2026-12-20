// All writes go to a dedicated content cache or a new staging directory.
// Never enumerate the selected installation. Only read paths from the verified
// destination manifest. Opening an older or unidentifiable version is harmless.
using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;

namespace Oculum.Update
{
    internal sealed class Plan
    {
        internal VersionInfo Version;
        internal string Source, Cache, Destination;
        internal readonly Dictionary<string, string> Available = new Dictionary<string, string>();
        internal readonly List<Item> Needed = new List<Item>();
        internal long DownloadBytes, CacheBytes;
        internal int ReusedFiles;
        internal long SavedBytes { get { return Version.Compressed - DownloadBytes; } }
        internal int DownloadCount { get { return Needed.Count(i => i.Compressed != 0); } }
    }

    internal static class Files
    {
        const long Margin = 128L * 1024 * 1024;
        static readonly StringComparer IgnoreCase = StringComparer.OrdinalIgnoreCase;

        static void Ordinary(string path)
        {
            for (var p = path; !String.IsNullOrEmpty(p); p = Path.GetDirectoryName(p))
            {
                try
                {
                    if ((File.GetAttributes(p) & FileAttributes.ReparsePoint) != 0)
                        throw new IOException("Scegli una posizione senza collegamenti o reindirizzamenti.");
                }
                catch (FileNotFoundException) {}
                catch (DirectoryNotFoundException) {}
            }
        }

        static string Root(string path)
        {
            if (String.IsNullOrWhiteSpace(path) || !Path.IsPathRooted(path))
                throw new IOException("Scegli una cartella locale.");
            var full = Path.GetFullPath(path);
            if (full.StartsWith(@"\\", StringComparison.Ordinal) || full == Path.GetPathRoot(full))
                throw new IOException("Scegli una cartella locale diversa dalla radice del disco.");
            full = full.TrimEnd(Path.DirectorySeparatorChar);
            Ordinary(full);
            if (File.Exists(full)) throw new IOException("Scegli una cartella, non un file.");
            return full;
        }

        static bool ContainsPath(string parent, string child)
        {
            return IgnoreCase.Equals(parent, child) || child.StartsWith(parent + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase);
        }

        static void Separate(string one, string two)
        {
            if (ContainsPath(one, two) || ContainsPath(two, one))
                throw new IOException("Usa cartelle separate per la vecchia versione, la nuova e la cache.");
        }

        static string Child(string root, string relative)
        {
            var result = Path.GetFullPath(Path.Combine(root, relative.Replace('/', Path.DirectorySeparatorChar)));
            if (!ContainsPath(root, result) || IgnoreCase.Equals(result, root) || result.Length > 259)
                throw new IOException("Percorso non valido o troppo lungo. Scegli una cartella più vicina alla radice del disco.");
            Ordinary(result);
            return result;
        }

        static bool Matches(string path, Item item)
        {
            Ordinary(path);
            if (!File.Exists(path)) return false;
            using (var stream = File.OpenRead(path))
                return stream.Length == item.Length && Catalog.Hash(stream) == item.Hash;
        }

        // A corrupt cache entry is never reused, overwritten or deleted. Leave
        // it in place and use a spare slot in this updater's own cache.
        static string Slot(Plan plan, Item item, bool create)
        {
            string free = null;
            for (int n = 0; n < 4; n++)
            {
                string key = item.Hash + (n == 0 ? "" : "-" + n) + ".bin";
                // A manual cleanup can leave a verified spare but remove the
                // original slot. Only probe existing files after a free slot.
                if (free != null && !File.Exists(Path.Combine(plan.Cache, key))) continue;
                var path = Child(plan.Cache, key);
                if (Matches(path, item)) return path;
                if (free == null && !File.Exists(path) && !Directory.Exists(path)) free = path;
            }
            if (!create) return null;
            if (free == null) throw new IOException("Cache non utilizzabile. Riprova in una nuova posizione.");
            return free;
        }

        internal static Plan Prepare(ISource server, string executable, string targetParent, string cache,
            CancellationToken stop, Action<int, string> report)
        {
            var plan = new Plan {Cache = Root(cache)};
            string parent = Root(targetParent);
            if (!String.IsNullOrEmpty(executable))
            {
                if (!IgnoreCase.Equals(Path.GetFileName(executable), "oculum.exe"))
                    throw new IOException("Seleziona oculum.exe dell’edizione normale.");
                plan.Source = Root(Path.GetDirectoryName(executable));
                foreach (string marker in new [] { "oculum.exe", "flutter_windows.dll", "data/app.so" })
                    if (!File.Exists(Child(plan.Source, marker)))
                        throw new IOException("La cartella scelta non contiene il client Windows normale.");
                Separate(plan.Source, plan.Cache);
                if (ContainsPath(plan.Source, parent))
                    throw new IOException("Scegli la cartella accanto alla vecchia installazione.");
            }
            stop.ThrowIfCancellationRequested();
            report(0, "Verifico la pubblicazione ufficiale di Oculum…");
            plan.Version = Catalog.Load(server);
            string folder = "Oculum-" + plan.Version.Run + "-" + plan.Version.Commit.Substring(0, 8);
            plan.Destination = Child(parent, folder);
            Separate(plan.Destination, plan.Cache);
            if (plan.Source != null) Separate(plan.Source, plan.Destination);
            if (Directory.Exists(plan.Destination) || File.Exists(plan.Destination))
                throw new IOException("Questa versione è già presente nella destinazione. Scegli un’altra cartella.");
            var requested = plan.Version.Files.GroupBy(x => x.Hash)
                .ToDictionary(g => g.Key, g => g.OrderBy(x => x.Compressed).First());
            var sizes = new HashSet<long>(requested.Values.Select(x => x.Length));
            int examined = 0;
            foreach (var item in plan.Version.Files)
            {
                stop.ThrowIfCancellationRequested();
                if (plan.Destination.Length + 1 + item.Path.Length > 259)
                    throw new IOException("Scegli una cartella più vicina alla radice del disco.");
                if (++examined % 16 == 1) report(60 * examined / plan.Version.Files.Count, "Controllo i componenti del gioco…");
                if (plan.Source == null) continue;
                var local = Child(plan.Source, item.Path);
                if (!File.Exists(local)) continue;
                // A running older version may have locked an optional input.
                // Keep path checks strict; only fall back for an unreadable
                // local candidate. The preview still discloses every download.
                FileStream source;
                try { source = File.OpenRead(local); }
                catch (IOException) { continue; }
                catch (UnauthorizedAccessException) { continue; }
                using (var stream = source)
                {
                    if (!sizes.Contains(stream.Length)) continue;
                    var hash = Catalog.Hash(stream);
                    Item wanted;
                    if (requested.TryGetValue(hash, out wanted) && stream.Length == wanted.Length)
                        plan.Available[hash] = local;
                }
            }
            bool hasCache = Directory.Exists(plan.Cache);
            examined = 0;
            foreach (var item in requested.Values)
            {
                stop.ThrowIfCancellationRequested();
                if (++examined % 32 == 1) report(60 + 40 * examined / requested.Count, "Verifico i file già scaricati…");
                if (plan.Available.ContainsKey(item.Hash)) continue;
                var cached = hasCache ? Slot(plan, item, false) : null;
                if (cached != null) plan.Available.Add(item.Hash, cached);
                else
                {
                    plan.Needed.Add(item);
                    plan.DownloadBytes += item.Compressed;
                    plan.CacheBytes += item.Length;
                }
            }
            plan.ReusedFiles = plan.Version.Files.Count(x => plan.Available.ContainsKey(x.Hash));
            report(100, "Anteprima pronta.");
            return plan;
        }

        static void Space(Plan plan)
        {
            string a = Path.GetPathRoot(plan.Cache), b = Path.GetPathRoot(plan.Destination);
            var extra = plan.Version.Files.Count * 4096L + Margin;
            var cacheNeed = plan.CacheBytes + extra;
            var gameNeed = plan.Version.Expanded + extra;
            if (IgnoreCase.Equals(a, b)) gameNeed += cacheNeed;
            else if (new DriveInfo(a).AvailableFreeSpace < cacheNeed)
                throw new IOException("Spazio libero insufficiente sul disco della cache.");
            if (new DriveInfo(b).AvailableFreeSpace < gameNeed)
                throw new IOException("Spazio libero insufficiente per la nuova versione affiancata.");
        }

        // A range may be deflated. Bound both the compressed HTTP body and the
        // expanded stream; the streaming result is always checked by SHA-256.
        sealed class BoundedStream : Stream
        {
            readonly Stream source;
            readonly CancellationToken stop;
            internal long Remaining;
            internal BoundedStream(Stream input, long length, CancellationToken cancellation)
            { source = input; Remaining = length; stop = cancellation; }
            public override int Read(byte[] data, int offset, int count)
            {
                stop.ThrowIfCancellationRequested();
                if (Remaining == 0 || count == 0) return 0;
                int n = source.Read(data, offset, (int)Math.Min(Remaining, count));
                if (n == 0) throw new EndOfStreamException("Intervallo di download incompleto.");
                Remaining -= n;
                return n;
            }
            public override bool CanRead { get { return true; } }
            public override bool CanSeek { get { return false; } }
            public override bool CanWrite { get { return false; } }
            public override void Flush() { }
            public override long Length { get { throw new NotSupportedException(); } }
            public override long Position { get { throw new NotSupportedException(); } set { throw new NotSupportedException(); } }
            public override long Seek(long x, SeekOrigin y) { throw new NotSupportedException(); }
            public override void SetLength(long x) { throw new NotSupportedException(); }
            public override void Write(byte[] x, int y, int z) { throw new NotSupportedException(); }
        }

        static void Download(ISource server, Plan plan, Item item, CancellationToken stop)
        {
            string destination = Slot(plan, item, true);
            if (!File.Exists(destination))
            {
                string temporary = Child(plan.Cache, Guid.NewGuid().ToString("N") + ".part");
                bool created = false;
                try
                {
                    using (var output = new FileStream(temporary, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                    {
                        created = true;
                        if (item.Compressed > 0)
                            server.ReadRange(plan.Version, item, delegate(Stream input)
                            {
                                var limited = new BoundedStream(input, item.Compressed, stop);
                                if (item.Deflated)
                                {
                                    using (var inflater = new DeflateStream(limited, CompressionMode.Decompress, true))
                                    {
                                        var expanded = new BoundedStream(inflater, item.Length, stop);
                                        expanded.CopyTo(output);
                                        if (expanded.Remaining != 0 || inflater.ReadByte() != -1)
                                            throw new InvalidDataException("Dimensione del file estratto non valida.");
                                    }
                                }
                                else limited.CopyTo(output);
                                if (limited.Remaining != 0 || input.ReadByte() != -1)
                                    throw new InvalidDataException("Lunghezza dell’intervallo non valida.");
                            });
                        output.Flush(true);
                    }
                    if (!Matches(temporary, item)) throw new InvalidDataException("File scaricato non verificato. " + item.Path);
                    Ordinary(destination);
                    File.Move(temporary, destination);
                    created = false;
                }
                finally
                {
                    if (created) { Ordinary(temporary); File.Delete(temporary); }
                }
            }
            if (!Matches(destination, item)) throw new InvalidDataException("Cache cambiata durante l’installazione.");
            lock (plan.Available) plan.Available[item.Hash] = destination;
        }

        internal static void VerifyTree(string stage, VersionInfo version, CancellationToken stop, Action<int, string> report)
        {
            var expected = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            var folders = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            int i = 0;
            foreach (var item in version.Files)
            {
                stop.ThrowIfCancellationRequested();
                var path = Child(stage, item.Path);
                if (!Matches(path, item)) throw new InvalidDataException("Verifica finale fallita. " + item.Path);
                expected.Add(path);
                for (var dir = Path.GetDirectoryName(path); !IgnoreCase.Equals(dir, stage); dir = Path.GetDirectoryName(dir))
                    folders.Add(dir);
                if (++i % 16 == 1) report(75 + 24 * i / version.Files.Count, "Verifico tutti i file installati…");
            }
            var pending = new Stack<string>();
            pending.Push(stage);
            while (pending.Count != 0)
            {
                var dir = pending.Pop();
                Ordinary(dir);
                foreach (var path in Directory.EnumerateFileSystemEntries(dir))
                {
                    stop.ThrowIfCancellationRequested();
                    Ordinary(path);
                    if (Directory.Exists(path) && folders.Remove(path)) pending.Push(path);
                    else if (!expected.Remove(path)) throw new IOException("Elemento inatteso nella cartella in preparazione.");
                }
            }
            if (expected.Count != 0 || folders.Count != 0) throw new IOException("Installazione incompleta.");
        }

        internal static string Install(ISource server, Plan plan, CancellationToken stop, Action<int, string> report)
        {
            stop.ThrowIfCancellationRequested();
            Ordinary(plan.Destination);
            Ordinary(plan.Cache);
            if (Directory.Exists(plan.Destination) || File.Exists(plan.Destination))
                throw new IOException("La destinazione è già occupata. Ripeti la verifica.");
            report(0, "Ricontrollo la versione che hai scelto…");
            var remote = Catalog.Load(server);
            if (plan.Version.ManifestHash != remote.ManifestHash || plan.Version.Commit != remote.Commit || plan.Version.Run != remote.Run)
                throw new InvalidDataException("Il catalogo è cambiato. Ripeti la verifica per vedere la nuova anteprima.");
            Space(plan);
            var parent = Path.GetDirectoryName(plan.Destination);
            Directory.CreateDirectory(parent);
            Directory.CreateDirectory(plan.Cache);
            Ordinary(parent);
            Ordinary(plan.Cache);
            var stage = Child(parent, ".oculum-" + Guid.NewGuid().ToString("N").Substring(0, 16));
            if (Directory.Exists(stage) || File.Exists(stage)) throw new IOException("Cartella temporanea occupata.");
            Directory.CreateDirectory(stage);
            Ordinary(stage);
            var created = new List<string>();
            bool moved = false;
            try
            {
                int finished = 0;
                Action<Item> transfer = item => {
                    stop.ThrowIfCancellationRequested();
                    Download(server, plan, item, stop);
                    lock (plan.Available)
                    {
                        finished++;
                        if (finished <= 4 || finished % 8 == 0 || finished == plan.Needed.Count)
                            report(47 * finished / plan.Needed.Count,
                                "Componenti verificati · " + finished + " / " + plan.Needed.Count);
                    }
                };
                if (plan.Needed.Count <= 4) plan.Needed.ForEach(transfer);
                else
                {
                    try
                    {
                        Parallel.ForEach(plan.Needed, new ParallelOptions {
                            CancellationToken = stop, MaxDegreeOfParallelism = 4
                        }, transfer);
                    }
                    catch (AggregateException ex) { throw ex.Flatten().InnerExceptions.First(); }
                }
                int i = 0;
                foreach (var item in plan.Version.Files)
                {
                    stop.ThrowIfCancellationRequested();
                    var input = plan.Available[item.Hash];
                    var output = Child(stage, item.Path);
                    Ordinary(input);
                    Directory.CreateDirectory(Path.GetDirectoryName(output));
                    Ordinary(output);
                    using (var reader = File.OpenRead(input))
                    using (var writer = new FileStream(output, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                    {
                        created.Add(output);
                        if (reader.Length != item.Length)
                            throw new IOException("Un componente è cambiato dopo l’anteprima. Ripeti la verifica.");
                        new BoundedStream(reader, item.Length, stop).CopyTo(writer);
                    }
                    if (++i % 16 == 1) report(47 + 28 * i / plan.Version.Files.Count, "Preparo la nuova cartella…");
                }
                VerifyTree(stage, plan.Version, stop, report);
                stop.ThrowIfCancellationRequested();
                Ordinary(plan.Destination);
                Ordinary(stage);
                Directory.Move(stage, plan.Destination);
                moved = true;
                return Path.Combine(plan.Destination, "oculum.exe");
            }
            finally
            {
                if (!moved)
                {
                    // Only remove files we created during this attempt. Never
                    // recursively delete an unknown directory or follow links.
                    foreach (string file in created)
                    {
                        try { Ordinary(file); File.Delete(file); }
                        catch (IOException) { }
                        catch (UnauthorizedAccessException) { }
                    }
                    foreach (var dir in created.Select(Path.GetDirectoryName).Distinct().OrderByDescending(x => x.Length))
                        for (var p = dir; !IgnoreCase.Equals(p, stage) && ContainsPath(stage, p); p = Path.GetDirectoryName(p))
                        {
                            try { Ordinary(p); Directory.Delete(p, false); }
                            catch (IOException) { break; }
                            catch (UnauthorizedAccessException) { break; }
                        }
                    try { Ordinary(stage); Directory.Delete(stage, false); }
                    catch (IOException) { }
                    catch (UnauthorizedAccessException) { }
                }
            }
        }
    }
}
