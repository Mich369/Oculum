using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;
using System.Threading.Tasks;
using System.Windows.Forms;

[assembly: System.Reflection.AssemblyTitle("Oculum per Windows")]
[assembly: System.Reflection.AssemblyProduct("Oculum")]

public static class OculumPackage
{
    static string Member(string name)
    {
        string relative = name.Replace('/', '\\');
        foreach (var part in relative.Split('\\'))
        {
            if (part.Length == 0 || part.EndsWith(".") || part.EndsWith(" ") ||
                part.IndexOfAny(Path.GetInvalidFileNameChars()) >= 0)
                throw new InvalidDataException("Percorso non valido nello ZIP.");
        }
        return relative;
    }

    static void CheckDirectory(string path)
    {
        if ((File.GetAttributes(path) & FileAttributes.ReparsePoint) != 0)
            throw new IOException("Cartella di installazione reindirizzata.");
    }

    public static string Install(string archive, string root, Action<int> progress)
    {
        string destination = Path.Combine(root, Package.Sha256.Substring(0, 12));
        string stage = Path.Combine(root, "tmp-" + Guid.NewGuid().ToString("N").Substring(0, 10));
        if (Directory.Exists(destination) || File.Exists(destination))
            throw new IOException("Questa versione è già presente. Non è stato sovrascritto alcun file.\n" + destination);
        if (!File.Exists(archive))
            throw new FileNotFoundException("Metti Oculum-Windows.zip accanto a Oculum-Setup.exe e riprova.");

        using (var stream = new FileStream(archive, FileMode.Open, FileAccess.Read, FileShare.Read))
        {
            using (var sha = SHA256.Create())
            {
                if (BitConverter.ToString(sha.ComputeHash(stream)).Replace("-", "") != Package.Sha256)
                    throw new InvalidDataException("ZIP incompleto o di un'altra versione. Usa lo ZIP distribuito con questo installer.");
            }
            progress(10);
            stream.Position = 0;
            using (var zip = new ZipArchive(stream, ZipArchiveMode.Read, false, Encoding.UTF8))
            {
                var files = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                long total = 0;
                foreach (var entry in zip.Entries)
                {
                    if (entry.Name.Length == 0) continue;
                    string path = Member(entry.FullName);
                    if (!files.Add(path)) throw new InvalidDataException("File duplicato nello ZIP.");
                    total = checked(total + entry.Length);
                }
                foreach (var required in new [] { "oculum.exe", "flutter_windows.dll", @"data\app.so",
                    @"data\icudtl.dat", "WebView2Loader.dll", "vcruntime140.dll", "msvcp140.dll" })
                    if (!files.Contains(required)) throw new InvalidDataException("File mancante nello ZIP: " + required);

                if (new DriveInfo(Path.GetPathRoot(root)).AvailableFreeSpace < checked(total + 128L * 1024 * 1024))
                    throw new IOException("Spazio libero insufficiente per installare Oculum.");
                Directory.CreateDirectory(root);
                CheckDirectory(root);
                if (Directory.Exists(stage)) throw new IOException("Cartella temporanea occupata.");
                Directory.CreateDirectory(stage);
                CheckDirectory(stage);
                long done = 0;
                int previous = 10;
                foreach (var entry in zip.Entries)
                {
                    if (entry.Name.Length == 0) continue;
                    string path = Path.Combine(stage, Member(entry.FullName));
                    string folder = Path.GetDirectoryName(path);
                    Directory.CreateDirectory(folder);
                    CheckDirectory(folder);
                    using (var source = entry.Open())
                    using (var output = new FileStream(path, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                    {
                        source.CopyTo(output);
                        if (output.Length != entry.Length) throw new InvalidDataException("Estrazione incompleta.");
                    }
                    done += entry.Length;
                    int percent = 10 + (int)(89 * done / Math.Max(1L, total));
                    if (percent > previous) progress(previous = percent);
                }
            }
        }
        Directory.Move(stage, destination);
        progress(100);
        return Path.Combine(destination, "oculum.exe");
    }
}

internal sealed class Setup : Form
{
    readonly Label message = new Label { AutoSize = true, MaximumSize = new Size(440, 0), UseMnemonic = false };
    readonly ProgressBar bar = new ProgressBar { Width = 440, Height = 14 };
    readonly CheckBox desktop = new CheckBox { AutoSize = true, Text = "Crea un collegamento sul desktop" };
    readonly Button next = new Button { AutoSize = true, Text = "Installa Oculum", Padding = new Padding(12, 4, 12, 4) };
    readonly string root = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"Programs\Oculum");
    string executable;
    bool busy;

    Setup()
    {
        Text = "Oculum per Windows";
        Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        Font = new Font("Segoe UI", 10);
        FormBorderStyle = FormBorderStyle.FixedDialog;
        StartPosition = FormStartPosition.CenterScreen;
        AutoSize = true;
        AutoSizeMode = AutoSizeMode.GrowAndShrink;
        MaximizeBox = false;
        var panel = new FlowLayoutPanel { FlowDirection = FlowDirection.TopDown, Padding = new Padding(20),
            WrapContents = false, AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink };
        message.Text = "Installazione offline per questo utente. Tieni lo ZIP accanto all'installer. Le versioni precedenti e i salvataggi restano intatti.\n\n" + root;
        panel.Controls.AddRange(new Control[] {
            new Label { Text = "Oculum", Font = new Font(Font.FontFamily, 19, FontStyle.Bold), AutoSize = true },
            message, bar, desktop, next });
        Controls.Add(panel);
        next.Click += OnNext;
        FormClosing += (s, e) => e.Cancel = busy;
    }

    async void OnNext(object sender, EventArgs args)
    {
        if (busy) return;
        try
        {
            if (executable != null)
            {
                Process.Start(new ProcessStartInfo(executable) { WorkingDirectory = Path.GetDirectoryName(executable), UseShellExecute = false });
                Close();
                return;
            }
            busy = true;
            desktop.Enabled = next.Enabled = false;
            message.Text = "Verifica dell'integrità dello ZIP…";
            bar.Style = ProgressBarStyle.Marquee;
            string archive = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "Oculum-Windows.zip");
            executable = await Task.Run(() => OculumPackage.Install(archive, root, value =>
                Invoke((Action)(() => {
                    bar.Style = ProgressBarStyle.Continuous;
                    bar.Value = value;
                    message.Text = "Installazione in corso · " + value + "%";
                }))));
            next.Text = "Avvia Oculum";
            message.Text = "Installazione completata.\n" + executable;
            if (desktop.Checked)
            {
                try
                {
                    var path = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory),
                        "Oculum " + Package.Sha256.Substring(0, 12) + ".lnk");
                    if (File.Exists(path)) throw new IOException("Collegamento già presente.");
                    dynamic shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
                    dynamic link = shell.CreateShortcut(path);
                    link.TargetPath = executable;
                    link.WorkingDirectory = Path.GetDirectoryName(executable);
                    link.Save();
                }
                catch (Exception e) { message.Text += "\nCollegamento non creato. " + e.Message; }
            }
        }
        catch (Exception e)
        {
            message.Text = e.Message;
            bar.Style = ProgressBarStyle.Continuous;
            bar.Value = 0;
            desktop.Enabled = executable == null;
        }
        finally { busy = false; next.Enabled = true; }
    }

    [STAThread]
    static void Main()
    {
        Application.EnableVisualStyles();
        Application.Run(new Setup());
    }
}
