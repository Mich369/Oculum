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
    readonly FlowLayoutPanel panel = new FlowLayoutPanel { Dock = DockStyle.Fill,
        FlowDirection = FlowDirection.TopDown, WrapContents = false, AutoScroll = true };
    readonly FlowLayoutPanel footer = new FlowLayoutPanel { Dock = DockStyle.Bottom,
        FlowDirection = FlowDirection.RightToLeft, WrapContents = false };
    readonly Label message = new Label { AutoSize = true, UseMnemonic = false };
    readonly TextBox pathBox = new TextBox { ReadOnly = true, Multiline = true, WordWrap = true,
        BorderStyle = BorderStyle.None, AccessibleName = "Percorso di installazione" };
    readonly ProgressBar bar = new ProgressBar();
    readonly CheckBox desktop = new CheckBox { AutoSize = true, Text = "Crea un collegamento sul desktop" };
    readonly Button next = new Button { AutoSize = true, Text = "&Installa gratis" };
    readonly Button cancel = new Button { AutoSize = true, Text = "C&hiudi" };
    readonly Button support = InstallSupport.Create();
    readonly string root = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"Programs\Oculum");
    string executable;
    bool busy;

    Setup()
    {
        Text = "Oculum per Windows";
        Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        Font = new Font("Segoe UI", Math.Max(10f, SystemFonts.MessageBoxFont.SizeInPoints));
        FormBorderStyle = FormBorderStyle.FixedDialog;
        StartPosition = FormStartPosition.CenterScreen;
        MaximizeBox = false;
        next.Font = new Font(Font, FontStyle.Bold);
        if (!SystemInformation.HighContrast)
        {
            BackColor = Color.White;
            ForeColor = Color.FromArgb(12, 38, 45);
            footer.BackColor = Color.FromArgb(234, 245, 242);
            support.ForeColor = next.BackColor = Color.FromArgb(9, 99, 94);
            next.ForeColor = cancel.BackColor = Color.White;
            next.FlatStyle = cancel.FlatStyle = FlatStyle.Flat;
            next.FlatAppearance.BorderColor = next.BackColor;
            cancel.FlatAppearance.BorderColor = Color.FromArgb(104, 134, 133);
        }
        Arrange();
        message.Text = "Installazione offline gratuita. Tieni lo ZIP accanto all'installer. Le versioni precedenti e i salvataggi restano intatti.";
        panel.Controls.AddRange(new Control[] {
            new Label { Text = "Oculum", Font = new Font("Georgia", Font.SizeInPoints * 1.9f, FontStyle.Bold), AutoSize = true },
            message, pathBox, bar, desktop, support });
        footer.Controls.AddRange(new Control[] { next, cancel });
        Controls.AddRange(new Control[] { panel, footer });
        Shown += delegate { SetPath(root); next.Focus(); };
        AcceptButton = next;
        CancelButton = cancel;
        cancel.Click += delegate { if (!busy) Close(); };
        support.Click += delegate { panel.ScrollControlIntoView(support); };
        next.Click += OnNext;
        FormClosing += (s, e) => e.Cancel = busy;
    }

    void Arrange()
    {
        int line = Font.Height;
        var area = Screen.FromPoint(Cursor.Position).WorkingArea;
        ClientSize = new Size(Math.Min(31 * line, area.Width - 2 * line), Math.Min(17 * line, area.Height - 3 * line));
        int inner = ClientSize.Width - line * 3 - SystemInformation.VerticalScrollBarWidth;
        panel.Padding = new Padding(line);
        footer.Padding = new Padding(line, line / 2, line, line / 2);
        footer.Height = 4 * line;
        next.Padding = cancel.Padding = new Padding(line / 2, line / 4, line / 2, line / 4);
        pathBox.Width = inner;
        pathBox.BackColor = BackColor;
        pathBox.ForeColor = ForeColor;
        message.MaximumSize = desktop.MaximumSize = support.MaximumSize = new Size(inner, 0);
        message.Margin = new Padding(3, line / 3, 3, line / 2);
        bar.Size = new Size(inner, line / 2);
        support.Margin = new Padding(0, line / 3, 0, 0);
    }

    void SetPath(string path)
    {
        pathBox.Text = path;
        pathBox.Height = (pathBox.GetLineFromCharIndex(path.Length - 1) + 1) * Font.Height + 3;
        pathBox.Select(0, 0);
    }

    void Completed()
    {
        next.Text = "&Avvia gratis";
        message.Text = "Installazione completata. Oculum è gratuito.";
        SetPath(executable);
        desktop.Visible = false;
        support.Enabled = support.Visible = true;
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
            desktop.Enabled = next.Enabled = cancel.Enabled = false;
            message.Text = "Verifica dell'integrità dello ZIP…";
            bar.Style = ProgressBarStyle.Marquee;
            string archive = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "Oculum-Windows.zip");
            executable = await Task.Run(() => OculumPackage.Install(archive, root, value =>
                Invoke((Action)(() => {
                    bar.Style = ProgressBarStyle.Continuous;
                    bar.Value = value;
                    message.Text = "Installazione in corso · " + value + "%";
                }))));
            Completed();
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
        finally { busy = false; next.Enabled = cancel.Enabled = true; next.Focus(); }
    }

    [STAThread]
    static void Main()
    {
        Application.EnableVisualStyles();
        Application.Run(new Setup());
    }
}
