// Synthetic regular files and an in-memory GitHub fixture only. No UI, shell,
// network, games, profiles, credentials or user folders are opened.
using System;
using System.Collections.Generic;
using System.IO;
using System.Diagnostics;
using System.IO.Compression;
using System.Linq;
using System.Text;
using System.Threading;
using System.Web.Script.Serialization;
using Json = System.Collections.Generic.Dictionary<string, object>;

namespace Oculum.Update
{
    internal sealed class FakeSource : ISource
    {
        internal readonly Dictionary<string, byte[]> Files = new Dictionary<string, byte[]>();
        internal readonly List<Json> Rows = new List<Json>();
        internal readonly Dictionary<string, byte[]> Ranges = new Dictionary<string, byte[]>();
        internal readonly List<string> Calls = new List<string>();
        internal readonly Dictionary<string, byte[]> Responses = new Dictionary<string, byte[]>();
        internal Action<Json, Json, Json> Alter;
        internal string Damaged;
        internal int Truncate;
        internal int ArchiveBytes = 10000;
        internal const string Art = "data/flutter_assets/assets/portrait.webp";
        internal const string Twin = "data/flutter_assets/assets/duplicate.webp";
        internal const string Spell = "data/flutter_assets/assets/effects.webp";
        const string Base = GitHub.Releases + "oculum-build-12345678901/";
        const string Archive = "Oculum-Windows-Folder.zip";
        const string Index = "Oculum-Windows-Incrementale.json";
        static readonly string Commit = new string('a', 40);
        static readonly JavaScriptSerializer Serializer = new JavaScriptSerializer();
        static byte[] Bytes(object data) { return Encoding.UTF8.GetBytes(Serializer.Serialize(data)); }
        internal static string Hash(byte[] bytes)
        {
            using (var stream = new MemoryStream(bytes)) return Catalog.Hash(stream);
        }

        internal FakeSource()
        {
            long offset = 48;
            foreach (string name in new string[] {"oculum.exe", "WebView2Loader.dll", "flutter_windows.dll",
                "msvcp140.dll", "vcruntime140.dll", "vcruntime140_1.dll", "data/app.so", "data/icudtl.dat",
                "data/flutter_assets/AssetManifest.bin", Art, Twin, Spell, "data/flutter_assets/assets/empty.bin"})
            {
                var bytes = Encoding.UTF8.GetBytes(name == Twin || name == Art ? new string('x', 500) :
                    name.EndsWith("empty.bin") ? "" : "synthetic runtime for " + name);
                var payload = bytes;
                bool deflated = name == Art || name == "data/app.so";
                if (deflated)
                {
                    using (var stream = new MemoryStream())
                    {
                        using (var deflate = new DeflateStream(stream, CompressionMode.Compress, true))
                            deflate.Write(bytes, 0, bytes.Length);
                        payload = stream.ToArray();
                    }
                }
                Rows.Add(new Json { {"path", name}, {"sha256", Hash(bytes)}, {"bytes", bytes.Length},
                    {"offset", offset}, {"compressedBytes", payload.Length}, {"method", deflated ? 8 : 0} });
                offset += payload.Length + 42;
                Files[name] = bytes;
                Ranges[name] = payload;
            }
        }

        internal void Publish()
        {
            const long run = 12345678901L;
            var archiveHash = new string('d', 64);
            var manifest = new Json {
                {"schemaVersion", 1}, {"edition", "normal"}, {"platform", "windows"}, {"runId", run},
                {"commit", Commit}, {"package", new Json {{"url", Base+Archive}, {"bytes", ArchiveBytes}, {"sha256", archiveHash}}},
                {"files", Rows}
            };
            var raw = Bytes(manifest);
            var digest = "sha256:" + Hash(raw);
            var group = new Json {
                {"runId", run}, {"commit", Commit}, {"workflow", "Build distribution"},
                {"artifacts", new [] {new Json {{"name","Oculum-Windows-Folder"}, {"url",Base+Archive},
                    {"bytes",ArchiveBytes}, {"sha256","sha256:"+archiveHash}}}},
                {"incremental", new [] {new Json {{"artifact","Oculum-Windows"}, {"edition","normal"},
                    {"url",Base+Index},{"bytes",raw.Length},{"sha256",digest}}}}
            };
            var origin = new Json {{"full_name","Mich369/Oculum"}};
            var build = new Json {
                {"id",run},{"head_sha",Commit},{"head_branch","main"},{"conclusion","success"},{"status","completed"},
                {"path",".github/workflows/build_distribution.yml"},{"event","push"},{"repository",origin},{"head_repository",origin}
            };
            var release = new Json {{"tag_name","oculum-build-"+run}, {"target_commitish",Commit},
                {"draft",false},{"prerelease",true},{"assets",new [] {
                    new Json {{"name",Index},{"browser_download_url",Base+Index},{"size",raw.Length},{"digest",digest},{"state","uploaded"}},
                    new Json {{"name",Archive},{"browser_download_url",Base+Archive},{"size",ArchiveBytes},{"digest","sha256:"+archiveHash},{"state","uploaded"}}
                }}};
            if (Alter != null) Alter(group,build,release);
            var channel = new Json {{"tag_name","oculum-downloads"},{"draft",false},{"prerelease",false},
                {"body","<!-- OCULUM_DOWNLOADS:" + Serializer.Serialize(new Json {{"1",group}}) + " -->"}};
            Responses[GitHub.Channel] = Bytes(channel);
            Responses[GitHub.Tags+run] = Bytes(release);
            Responses[GitHub.Runs+run] = Bytes(build);
            Responses[Base+Index] = raw;
        }

        public byte[] Metadata(string url, int limit)
        {
            var bytes = Responses[url];
            if (bytes.Length > limit) throw new Exception("Unexpected metadata size");
            return bytes;
        }

        public void ReadRange(VersionInfo version, Item item, Action<Stream> receive)
        {
            lock (Calls) Calls.Add(item.Path);
            var bytes = (byte[])Ranges[item.Path].Clone();
            if (Damaged == item.Path) bytes[0] ^= 0x7f;
            if (Truncate != 0) Array.Resize(ref bytes, bytes.Length + Truncate);
            using (var stream = new MemoryStream(bytes)) receive(stream);
        }
    }

    internal static class UpdateTests
    {
        static int passed;
        static readonly Action<int, string> Quiet = delegate { };
        static void Check(bool good, string why)
        {
            if (!good) throw new Exception("FAIL " + why);
            Console.WriteLine("OK " + why);
            passed++;
        }

        static void Refuse(string why, Action action)
        {
            try { action(); }
            catch (Exception ex)
            {
                if (!(ex is InvalidDataException || ex is IOException || ex is OperationCanceledException))
                    throw;
                Check(true, why);
                return;
            }
            throw new Exception("Accepted " + why);
        }

        static void InvalidOrigin(string label, Action<Json, Json, Json> change)
        {
            var s = new FakeSource {Alter = change};
            s.Publish();
            Refuse(label, delegate { Catalog.Load(s); });
        }

        static void InvalidIndex(string label, Action<List<Json>> change)
        {
            var s = new FakeSource();
            change(s.Rows);
            s.Publish();
            Refuse(label, delegate { Catalog.Load(s); });
        }

        static void CatalogCases()
        {
            InvalidOrigin("wrong branch", (g,b,r) => b["head_branch"]="preview");
            InvalidOrigin("wrong repository", (g,b,r) => b["head_repository"]=new Json {{"full_name","other/game"}});
            InvalidOrigin("pull request", (g,b,r) => b["event"]="pull_request_target");
            InvalidOrigin("wrong release commit", (g,b,r) => r["target_commitish"] = new string('b',40));
            InvalidOrigin("draft", (g,b,r) => r["draft"]=true);
            InvalidOrigin("no incremental index", (g,b,r) => g["incremental"] = new object[0]);
            InvalidOrigin("Test index", (g,b,r) => ((Json[])g["incremental"])[0]["edition"]="test");
            InvalidOrigin("unverified digest", (g,b,r) => ((Json[])r["assets"])[0]["digest"]="sha256:"+new string('b',64));
            InvalidOrigin("wrong source URL", (g,b,r) => ((Json[])r["assets"])[1]["browser_download_url"]="https://example.test/other.zip");
            InvalidIndex("wrong runtime", files => files.RemoveAll(i => (string)i["path"] == "data/app.so"));
            InvalidIndex("missing C++ runtime", files => files.RemoveAll(i => (string)i["path"] == "vcruntime140_1.dll"));
            InvalidIndex("overlapping ranges", files => files[1]["offset"]=files[0]["offset"]);
            InvalidIndex("bad ZIP compression", files => files[1]["method"]=9);
            InvalidIndex("duplicate insensitive path", files => files[2]["path"]="WEBVIEW2LOADER.DLL");
            InvalidIndex("unknown size for a digest", files => files[0]["sha256"]=files[2]["sha256"]);
            foreach (var name in new [] { "../any.dll", "C:/bad.dll", "data/app.so:alternate", "data/flutter_assets/aux.png",
                "data/flutter_assets/profile/x.json", "data/flutter_assets/oculum_save_blobs/id", "data/flutter_assets/oculum_backup_1.json",
                "Oculum-Test.exe", "data/other.json", "data/flutter_assets/x./file", "data/flutter_assets/../../x" })
                Refuse("path " + name, () => Catalog.CheckName(name));
            foreach (var url in new [] { "http://github.com/x", "https://github.com/elsewhere/releases/download/asset",
                "https://example.test/asset", "https://github.com:9090/x", "https://user@github.com/x" })
                Refuse("redirect " + url, () => GitHub.VerifyUrl(new Uri(url),false));
            GitHub.VerifyUrl(new Uri(GitHub.Releases + "oculum-build-1/index"), false);
            var row = new Item {Offset=10, Compressed=5};
            GitHub.VerifyRange(row,100,5,"bytes 10-14/100");
            Refuse("incorrect Content-Range", () => GitHub.VerifyRange(row,100,5,"bytes 11-15/100"));
            Refuse("incorrect length", () => GitHub.VerifyRange(row,100,4,"bytes 10-14/100"));
            Refuse("reserved update directory", () => Catalog.CheckName("data/flutter_assets/.oculum-local/a"));
            Refuse("snapshot", () => Catalog.CheckName("data/flutter_assets/Oculum-20261010122030300.json"));
            var broken = new FakeSource();
            broken.Publish();
            broken.Responses.Values.Last()[0] ^= 1;
            Refuse("corrupt index", delegate { Catalog.Load(broken); });
        }

        static string FileAt(string dir, string relative)
        {
            return Path.Combine(dir, relative.Replace('/',Path.DirectorySeparatorChar));
        }

        static void Put(string dir, string relative, byte[] bytes)
        {
            string path = FileAt(dir, relative);
            Directory.CreateDirectory(Path.GetDirectoryName(path));
            using (var stream = new FileStream(path,FileMode.CreateNew,FileAccess.Write))
                stream.Write(bytes,0,bytes.Length);
        }

        static void Scenarios(string root)
        {
            var s = new FakeSource();
            s.Publish();
            string legacy = FileAt(root,"Giochi e prove • 版本e vecchia");
            string oldExe = FileAt(legacy,"oculum.exe");
            string cache = FileAt(root,"cache");
            string parent = FileAt(root,"versioni");
            foreach (var pair in s.Files)
                if (pair.Key != FakeSource.Spell && pair.Key != FakeSource.Twin)
                    Put(legacy,pair.Key,pair.Key == "data/app.so" ? Encoding.UTF8.GetBytes("old") : pair.Value);
            Put(legacy,"data/non-gestito.txt",new byte[] {0x32});
            using (var held = File.Open(FileAt(legacy,"data/non-gestito.txt"),FileMode.Open,FileAccess.Read,FileShare.None))
            {
                var plan = Files.Prepare(s,oldExe,parent,cache,CancellationToken.None,Quiet);
                Check(!Directory.Exists(cache) && !Directory.Exists(parent) && s.Calls.Count==0, "preview never writes or downloads runtime");
                Check(plan.DownloadCount==2 && plan.ReusedFiles==s.Files.Count-2 &&
                    plan.DownloadBytes==s.Ranges["data/app.so"].Length+s.Ranges[FakeSource.Spell].Length &&
                    plan.SavedBytes==plan.Version.Compressed-plan.DownloadBytes, "exact payload sizes and reuse without old index");
                s.Damaged = FakeSource.Spell;
                Refuse("corrupt range", delegate { Files.Install(s,plan,CancellationToken.None,Quiet); });
                Check(!Directory.Exists(plan.Destination) && File.ReadAllText(FileAt(legacy,"data/app.so"))=="old",
                    "failure preserves original and never exposes partial install");
                s.Damaged = null;
                s.Calls.Clear();
                plan = Files.Prepare(s,oldExe,parent,cache,CancellationToken.None,Quiet);
                Check(plan.DownloadCount==1, "resume previously verified component");
                string exe = Files.Install(s,plan,CancellationToken.None,Quiet);
                Check(s.Calls.SequenceEqual(new string[]{FakeSource.Spell}), "only missing bytes requested");
                Check(!File.Exists(FileAt(plan.Destination,"data/non-gestito.txt")) && held.Length==1, "unknown file ignored");
                Check(File.Exists(exe) && s.Files.All(x => File.ReadAllBytes(FileAt(plan.Destination,x.Key)).SequenceEqual(x.Value)),
                    "installed all files and duplicated content without second request");
                Refuse("existing destination", delegate { Files.Install(s,plan,CancellationToken.None,Quiet); });
                Check(File.ReadAllText(FileAt(legacy,"data/app.so"))=="old", "old executable and runtime unchanged");
                File.WriteAllText(FileAt(plan.Destination,FakeSource.Art),"new copy changed");
                Check(File.ReadAllBytes(FileAt(legacy,FakeSource.Art)).SequenceEqual(s.Files[FakeSource.Art]),"no hardlinks to old installation");
            }
            var empty = Files.Prepare(s,null,FileAt(root,"first"),cache,CancellationToken.None,Quiet);
            Check(empty.DownloadCount==s.Files.Count-4, "first install reuses cache and skips duplicate and empty payload");
            Files.Install(s,empty,CancellationToken.None,Quiet);
            var all = Files.Prepare(s,null,FileAt(root,"second"),cache,CancellationToken.None,Quiet);
            Check(all.DownloadCount==0 && all.DownloadBytes==0, "zero download after completed first install");
            string badCache = FileAt(cache,FakeSource.Hash(s.Files[FakeSource.Spell])+".bin");
            File.WriteAllText(badCache,"changed cache");
            var repair = Files.Prepare(s,null,FileAt(root,"repair"),cache,CancellationToken.None,Quiet);
            Check(repair.DownloadCount==1, "discard untrusted cache byte");
            Files.Install(s,repair,CancellationToken.None,Quiet);
            Check(File.ReadAllText(badCache)=="changed cache","untrusted existing file unchanged");
            var cancel = new CancellationTokenSource();
            var interrupted = Files.Prepare(s,null,FileAt(root,"cancel"),cache,CancellationToken.None,Quiet);
            Refuse("cancellation during assembly", delegate {
                Files.Install(s,interrupted,cancel.Token,(progress,msg) => {if (progress>=47) cancel.Cancel();});
            });
            Check(!Directory.Exists(interrupted.Destination),"no partial release on cancellation");
            var replaced = Files.Prepare(s,oldExe,FileAt(root,"changed"),cache,CancellationToken.None,Quiet);
            File.WriteAllText(FileAt(legacy,"flutter_windows.dll"),"changed after preview");
            Refuse("verified source changed during confirmation",delegate {Files.Install(s,replaced,CancellationToken.None,Quiet);});
            Check(!Directory.Exists(replaced.Destination),"no incomplete candidate after changed source");
            Refuse("overlapping source",delegate { Files.Prepare(s,oldExe,legacy,cache,CancellationToken.None,Quiet); });
            Refuse("wrong executable",delegate { Files.Prepare(s,FileAt(legacy,"Oculum-Test.exe"),parent,cache,CancellationToken.None,Quiet); });
            var altered = Files.Prepare(s,null,FileAt(root,"altered"),cache,CancellationToken.None,Quiet);
            s.Rows.Last()["offset"]=9950;
            s.Publish();
            Refuse("changed publication after explicit preview", delegate { Files.Install(s,altered,CancellationToken.None,Quiet); });
            foreach (int d in new [] { -1, 1 }) {
                s.Truncate=d;
                string unique = FileAt(root,"empty"+d);
                var partial=Files.Prepare(s,null,FileAt(root,"size"+d),unique,CancellationToken.None,Quiet);
                Refuse("bad range body "+d,delegate{Files.Install(s,partial,CancellationToken.None,Quiet);});
            }
        }

        static void RecoverableSources(string root)
        {
            var s = new FakeSource();
            s.Publish();
            var old = FileAt(root,"old · fallback");
            var cache = FileAt(root,"secondary-cache");
            foreach (var member in s.Files) Put(old,member.Key,member.Value);
            var spell = s.Files[FakeSource.Spell];
            var slot = FakeSource.Hash(spell);
            Put(cache,slot + "-2.bin",spell);
            var first = Files.Prepare(s,null,FileAt(root,"secondary"),cache,CancellationToken.None,Quiet);
            Check(first.Available.ContainsKey(slot) && first.Needed.All(x => x.Hash != slot),
                "verified spare cache slot reused even when first slot no longer exists");
            using (var locked = File.Open(FileAt(old,FakeSource.Spell),FileMode.Open,FileAccess.Read,FileShare.None))
            {
                var ready = Files.Prepare(s,FileAt(old,"oculum.exe"),FileAt(root,"busy"),cache,CancellationToken.None,Quiet);
                Check(ready.DownloadCount == 0 && ready.ReusedFiles == s.Files.Count,
                    "busy old game member falls back to verified cache");
                Files.Install(s,ready,CancellationToken.None,Quiet);
                Check(s.Calls.Count == 0 && locked.Length == spell.Length, "no re-download, modification or deletion of busy file");
            }
            Put(root,"occupied",new byte[] {1});
            Refuse("regular file cannot be destination folder", delegate {
                Files.Prepare(s,null,FileAt(root,"occupied"),cache,CancellationToken.None,Quiet);
            });
            Refuse("regular file cannot be cache folder", delegate {
                Files.Prepare(s,null,FileAt(root,"next"),FileAt(root,"occupied"),CancellationToken.None,Quiet);
            });
            var failed = Files.Prepare(s,FileAt(old,"oculum.exe"),FileAt(root,"io-stop"),cache,CancellationToken.None,Quiet);
            Refuse("synthetic disk error while assembling", delegate {
                Files.Install(s,failed,CancellationToken.None,(n,text) => { if (n >= 47) throw new IOException("synthetic IO"); });
            });
            Check(!Directory.Exists(failed.Destination) && !Directory.EnumerateFileSystemEntries(FileAt(root,"io-stop")).Any(),
                "no partial tree after disk failure");
        }

        static void LargeManifest(string root)
        {
            var f = new FakeSource { ArchiveBytes = 2000000 };
            // 7,004 virtual members, 7,004 distinct hashes. No file tree written.
            for (int i = f.Rows.Count; i < 7004; i++)
            {
                var data = Encoding.UTF8.GetBytes("synthetic-content-" + i);
                f.Rows.Add(new Json {
                    {"path","data/flutter_assets/assets/texture-"+i+".webp"},
                    {"bytes",data.Length},{"compressedBytes",data.Length},{"sha256",FakeSource.Hash(data)},
                    {"offset",10000+i*90},{"method",0}
                });
            }
            f.Publish();
            var timer = Stopwatch.StartNew();
            var p = Files.Prepare(f,null,FileAt(root,"large-target"),FileAt(root,"large-cache"),CancellationToken.None,Quiet);
            Check(p.Version.Files.Count == 7004 && p.DownloadCount == 7002 && !Directory.Exists(p.Destination)
                && !Directory.Exists(p.Cache) && f.Calls.Count == 0, "7,004-file first-install preview in " + timer.ElapsedMilliseconds + " ms");
        }

        static void Main()
        {
            string root = Path.Combine(Directory.GetCurrentDirectory(),"fixture-"+Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(root);
            CatalogCases();
            Scenarios(root);
            RecoverableSources(root);
            LargeManifest(root);
            Console.WriteLine("PASS {0} checks in {1}",passed,root);
        }
    }
}
