// The transport accepts only release metadata from the official repository.
// The console tests inject an in-memory transport. The GUI has no URL override.
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;
using Json = System.Collections.Generic.Dictionary<string, object>;

namespace Oculum.Update
{
    internal sealed class Item
    {
        internal string Path, Hash;
        internal long Length, Offset, Compressed;
        internal bool Deflated;
    }

    internal sealed class VersionInfo
    {
        internal string Commit, ArchiveUrl, ArchiveHash, ManifestHash;
        internal long Run, ArchiveBytes, Expanded, Compressed;
        internal readonly List<Item> Files = new List<Item>();
    }

    internal interface ISource
    {
        byte[] Metadata(string url, int limit);
        void ReadRange(VersionInfo version, Item item, Action<Stream> receive);
    }

    internal sealed class GitHub : ISource
    {
        const string Api = "https://api.github.com/repos/Mich369/Oculum/";
        internal const string Releases = "https://github.com/Mich369/Oculum/releases/download/";
        internal const string Channel = Api + "releases/tags/oculum-downloads";
        internal const string Tags = Api + "releases/tags/oculum-build-";
        internal const string Runs = Api + "actions/runs/";
        volatile Uri cachedUrl;

        internal static void VerifyUrl(Uri uri, bool api)
        {
            if (!uri.IsAbsoluteUri || uri.Scheme != "https" || uri.Port != 443 ||
                uri.UserInfo.Length != 0 || uri.Fragment.Length != 0 ||
                (api ? !uri.AbsoluteUri.StartsWith(Api, StringComparison.Ordinal) :
                !(uri.AbsoluteUri.StartsWith(Releases, StringComparison.Ordinal) ||
                uri.Host == "release-assets.githubusercontent.com" || uri.Host == "objects.githubusercontent.com")))
                throw new InvalidDataException("Indirizzo GitHub non autorizzato.");
        }

        static HttpWebResponse Open(Uri uri, bool api, Item range)
        {
            for (int i = 0; i < 5; i++)
            {
                VerifyUrl(uri, api);
                var request = (HttpWebRequest)WebRequest.Create(uri);
                request.UserAgent = "Oculum-Windows-Aggiorna";
                request.AllowAutoRedirect = false;
                request.AutomaticDecompression = DecompressionMethods.None;
                if (range != null && request.ServicePoint.ConnectionLimit < 4)
                    request.ServicePoint.ConnectionLimit = 4;
                request.Timeout = request.ReadWriteTimeout = 30000;
                request.Accept = api ? "application/vnd.github+json" : "application/octet-stream";
                if (range != null) request.AddRange(range.Offset, range.Offset + range.Compressed - 1);
                var response = (HttpWebResponse)request.GetResponse();
                try
                {
                    int status = (int)response.StatusCode;
                    if (!api && (status == 301 || status == 302 || status == 303 || status == 307 || status == 308))
                    {
                        uri = new Uri(uri, response.Headers[HttpResponseHeader.Location]);
                        continue;
                    }
                    if (status != (range == null ? 200 : 206) ||
                        (!String.IsNullOrEmpty(response.ContentEncoding) &&
                         !String.Equals(response.ContentEncoding, "identity", StringComparison.OrdinalIgnoreCase)))
                        throw new InvalidDataException("Risposta diversa da quella richiesta. Nessun pacchetto completo scaricato.");
                    var result = response;
                    response = null;
                    return result;
                }
                finally { if (response != null) response.Close(); }
            }
            throw new InvalidDataException("Troppi reindirizzamenti GitHub.");
        }

        public byte[] Metadata(string url, int limit)
        {
            using (var response = Open(new Uri(url), url.StartsWith(Api, StringComparison.Ordinal), null))
            using (var input = response.GetResponseStream())
            using (var output = new MemoryStream())
            {
                if (response.ContentLength > limit) throw new InvalidDataException("Metadati troppo grandi.");
                byte[] buffer = new byte[32768];
                int n;
                while ((n = input.Read(buffer, 0, buffer.Length)) > 0)
                {
                    if (output.Length + n > limit) throw new InvalidDataException("Metadati troppo grandi.");
                    output.Write(buffer, 0, n);
                }
                return output.ToArray();
            }
        }

        internal static void VerifyRange(Item item, long bytes, long length, string contentRange)
        {
            var end = item.Offset + item.Compressed - 1;
            if ((length >= 0 && length != item.Compressed) ||
                contentRange != "bytes " + item.Offset + "-" + end + "/" + bytes)
                throw new InvalidDataException("Intervallo di byte diverso da quello richiesto.");
        }

        public void ReadRange(VersionInfo version, Item item, Action<Stream> receive)
        {
            HttpWebResponse response = null;
            var previous = cachedUrl;
            if (previous != null)
            {
                try { response = Open(previous, false, item); }
                catch (WebException ex)
                {
                    using (var failed = ex.Response as HttpWebResponse)
                    {
                        if (failed == null || !new int[] {401,403,404,410}.Contains((int)failed.StatusCode)) throw;
                    }
                    cachedUrl = null;
                }
            }
            using (response = response ?? Open(new Uri(version.ArchiveUrl), false, item))
            {
                VerifyRange(item, version.ArchiveBytes, response.ContentLength, response.Headers["Content-Range"]);
                cachedUrl = response.ResponseUri;
                using (var stream = response.GetResponseStream()) receive(stream);
            }
        }
    }

    internal static class Catalog
    {
        const int MetadataLimit = 2 * 1024 * 1024;
        const int ManifestLimit = 12 * 1024 * 1024;
        const long ArchiveLimit = 2147483647;
        const string Windows = "Oculum-Windows";
        const string Index = Windows + "-Incrementale.json";
        const string Folder = Windows + "-Folder.zip";
        static readonly UTF8Encoding Utf8 = new UTF8Encoding(false, true);

        internal static void Require(bool condition, string message)
        {
            if (!condition) throw new InvalidDataException(message);
        }

        internal static string Hash(Stream stream)
        {
            using (var sha = SHA256.Create())
                return BitConverter.ToString(sha.ComputeHash(stream)).Replace("-", "").ToLowerInvariant();
        }

        static Json Parse(string text)
        {
            var json = new JavaScriptSerializer { MaxJsonLength = ManifestLimit, RecursionLimit = 32 };
            return Map(json.DeserializeObject(text));
        }

        static Json Map(object value)
        {
            Require(value is Json, "Formato dei metadati Oculum non valido.");
            return (Json)value;
        }

        static object Get(Json map, string key)
        {
            object value;
            Require(map.TryGetValue(key, out value), "Campo mancante nei metadati ufficiali. " + key);
            return value;
        }

        static string Text(Json map, string key)
        {
            var value = Get(map, key) as string;
            Require(!String.IsNullOrEmpty(value), "Campo non valido. " + key);
            return value;
        }

        static long Number(Json map, string key, long min, long max)
        {
            var value = Get(map, key);
            Require(value is long || value is int, "Numero non valido. " + key);
            long n = Convert.ToInt64(value);
            Require(n >= min && n <= max, "Dimensione o numero fuori intervallo. " + key);
            return n;
        }

        static string Hex(Json map, string key, int length)
        {
            string value = Text(map, key);
            Require(value.Length == length && Regex.IsMatch(value, @"\A[a-f0-9]+\z"), "Identificativo non valido. " + key);
            return value;
        }

        static IEnumerable<Json> Rows(Json map, string key)
        {
            var array = Get(map, key) as object[];
            Require(array != null, "Elenco non valido. " + key);
            return array.Select(Map);
        }

        static Json Single(IEnumerable<Json> rows, string key, string expected)
        {
            var matches = rows.Where(x => Text(x, key) == expected).Take(2).ToArray();
            Require(matches.Length == 1, "Elemento mancante o ambiguo. " + expected);
            return matches[0];
        }

        static Json Read(ISource server, string url)
        {
            return Parse(Utf8.GetString(server.Metadata(url, MetadataLimit)));
        }

        static string VerifyAsset(Json release, Json listed, string name, string url, long length)
        {
            var asset = Single(Rows(release, "assets"), "name", name);
            string hash = Text(asset, "digest");
            Require(Text(asset, "state") == "uploaded" &&
                Text(asset, "browser_download_url") == url && Text(listed, "url") == url &&
                Number(asset, "size", 1, ArchiveLimit) == length && hash == Text(listed, "sha256") &&
                Regex.IsMatch(hash, @"\Asha256:[a-f0-9]{64}\z"),
                "La pubblicazione non corrisponde al catalogo. " + name);
            return hash.Substring(7);
        }

        internal static VersionInfo Load(ISource server)
        {
            var channel = Read(server, GitHub.Channel);
            Require(Text(channel, "tag_name") == "oculum-downloads" &&
                false.Equals(Get(channel, "draft")) && false.Equals(Get(channel, "prerelease")),
                "Il canale ufficiale di Oculum non è disponibile.");
            var markers = Regex.Matches(Text(channel, "body"), @"(?s)<!-- OCULUM_DOWNLOADS:(.*?) -->");
            Require(markers.Count == 1, "Catalogo mancante o ambiguo.");
            var group = Single(Parse(markers[0].Groups[1].Value).Values.Select(Map), "workflow", "Build distribution");
            var version = new VersionInfo { Run = Number(group, "runId", 1, Int64.MaxValue), Commit = Hex(group, "commit", 40) };
            var run = Read(server, GitHub.Runs + version.Run);
            const string repository = "Mich369/Oculum";
            Require(Number(run, "id", 1, Int64.MaxValue) == version.Run &&
                Text(run, "head_sha") == version.Commit && Text(run, "head_branch") == "main" &&
                Text(run, "conclusion") == "success" && Text(run, "status") == "completed" &&
                Text(run, "path") == ".github/workflows/build_distribution.yml" &&
                !Text(run, "event").StartsWith("pull_request", StringComparison.OrdinalIgnoreCase) &&
                Text(Map(Get(run, "repository")), "full_name") == repository &&
                Text(Map(Get(run, "head_repository")), "full_name") == repository,
                "Non risulta una compilazione ufficiale riuscita sul ramo main.");
            var release = Read(server, GitHub.Tags + version.Run);
            string tag = "oculum-build-" + version.Run;
            string baseUrl = GitHub.Releases + tag + "/";
            Require(Text(release, "tag_name") == tag && Text(release, "target_commitish") == version.Commit &&
                false.Equals(Get(release, "draft")), "Versione e commit della pubblicazione non coincidono.");
            var index = Single(Rows(group, "incremental"), "artifact", Windows);
            var folder = Single(Rows(group, "artifacts"), "name", Windows + "-Folder");
            Require(Text(index, "edition") == "normal", "Edizione di Oculum non valida.");
            int size = (int)Number(index, "bytes", 1, ManifestLimit);
            version.ManifestHash = VerifyAsset(release, index, Index, baseUrl + Index, size);
            version.ArchiveUrl = baseUrl + Folder;
            version.ArchiveBytes = Number(folder, "bytes", 1, ArchiveLimit);
            version.ArchiveHash = VerifyAsset(release, folder, Folder, version.ArchiveUrl, version.ArchiveBytes);
            var raw = server.Metadata(baseUrl + Index, size);
            using (var stream = new MemoryStream(raw))
                Require(raw.Length == size && Hash(stream) == version.ManifestHash, "Impronta dell’indice non valida.");
            ReadManifest(version, Parse(Utf8.GetString(raw).TrimStart('\ufeff')));
            return version;
        }

        internal static void CheckName(string path)
        {
            Require(path.Length > 0 && path.Length <= 240 &&
                !Regex.IsMatch(path, @"[\x00-\x1f\x7f\\:""<>|?*]"), "Percorso Windows non valido.");
            foreach (string part in path.Split('/'))
            {
                string device = part.Split('.')[0].TrimEnd(' ');
                Require(part.Length != 0 && !part.EndsWith(".") && !part.EndsWith(" ") &&
                    !Regex.IsMatch(device, @"^(CON|PRN|AUX|NUL|CONIN\$|CONOUT\$|COM[1-9¹²³]|LPT[1-9¹²³])$",
                        RegexOptions.IgnoreCase | RegexOptions.CultureInvariant), "Nome Windows riservato.");
                Require(!Regex.IsMatch(part, @"^(?:profiles?|saves?|savegames?|salvataggi|userdata|user[-_]data|oculum[-_]save|shared_preferences|oculum_progress_journal|oculum[-_]backup|oculum-update-backups|\.oculum|oculum[-_]test|oculum[-_]profile|oculum[-_]\d{17,20})(?:[-_.].*|$)",
                    RegexOptions.IgnoreCase | RegexOptions.CultureInvariant), "Il catalogo contiene dati locali o una seconda edizione.");
            }
            Require(path == "oculum.exe" || path == "native_assets.json" ||
                Regex.IsMatch(path, @"\A[^/]+\.dll\z", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant) ||
                path == "data/app.so" || path == "data/icudtl.dat" || path.StartsWith("data/flutter_assets/", StringComparison.Ordinal),
                "Percorso fuori dal runtime Windows.");
        }

        static void ReadManifest(VersionInfo version, Json manifest)
        {
            var archive = Map(Get(manifest, "package"));
            Require(Number(manifest, "schemaVersion", 1, 1) == 1 &&
                Text(manifest, "platform") == "windows" && Text(manifest, "edition") == "normal" &&
                Text(manifest, "commit") == version.Commit && Number(manifest, "runId", 1, Int64.MaxValue) == version.Run &&
                Text(archive, "url") == version.ArchiveUrl && Text(archive, "sha256") == version.ArchiveHash &&
                Number(archive, "bytes", 1, ArchiveLimit) == version.ArchiveBytes, "Indice incompatibile con questa versione.");
            var files = new Dictionary<string, Item>(StringComparer.OrdinalIgnoreCase);
            var dirs = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            foreach (var row in Rows(manifest, "files"))
            {
                var item = new Item {
                    Path = Text(row, "path"), Hash = Hex(row, "sha256", 64),
                    Length = Number(row, "bytes", 0, ArchiveLimit), Offset = Number(row, "offset", 0, version.ArchiveBytes - 1),
                    Compressed = Number(row, "compressedBytes", 0, version.ArchiveBytes)
                };
                CheckName(item.Path);
                long method = Number(row, "method", 0, 8);
                item.Deflated = method == 8;
                Require((method == 0 && item.Length == item.Compressed || item.Deflated && item.Compressed > 0) &&
                    item.Offset + item.Compressed <= version.ArchiveBytes, "Intervallo ZIP non valido.");
                Require(!files.ContainsKey(item.Path) && !dirs.ContainsKey(item.Path), "Percorso duplicato nell’indice.");
                for (int p = item.Path.IndexOf('/'); p >= 0; p = item.Path.IndexOf('/', p + 1))
                {
                    string dir = item.Path.Substring(0, p);
                    string original;
                    Require(!files.ContainsKey(dir) && (!dirs.TryGetValue(dir, out original) || original == dir),
                        "Percorso ambiguo nell’indice.");
                    dirs[dir] = dir;
                }
                files.Add(item.Path, item);
                version.Expanded += item.Length;
                version.Compressed += item.Compressed;
                Require(version.Expanded <= 32L * 1024 * 1024 * 1024 && files.Count <= 100000,
                    "Installazione più grande del previsto.");
            }
            foreach (string expected in new [] { "oculum.exe", "flutter_windows.dll", "WebView2Loader.dll",
                "vcruntime140.dll", "vcruntime140_1.dll", "msvcp140.dll", "data/app.so", "data/icudtl.dat", "data/flutter_assets/AssetManifest.bin" })
                Require(files.ContainsKey(expected) && files[expected].Length > 0, "Componente mancante. " + expected);
            long end = 0;
            foreach (var item in files.Values.OrderBy(x => x.Offset))
            {
                if (item.Compressed > 0)
                {
                    Require(item.Offset >= end, "Intervalli ZIP sovrapposti.");
                    end = item.Offset + item.Compressed;
                }
                version.Files.Add(item);
            }
            foreach (var group in version.Files.GroupBy(x => x.Hash))
                Require(group.All(x => x.Length == group.First().Length), "Dimensioni discordanti per la stessa impronta.");
        }
    }
}
