using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Net;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

[assembly: System.Reflection.AssemblyTitle("Installa o aggiorna Oculum")]
[assembly: System.Reflection.AssemblyProduct("Oculum")]
[assembly: System.Reflection.AssemblyVersion("1.0.0.0")]

namespace Oculum.Update
{
    internal sealed class UpdateWindow : Form
    {
        static readonly string Local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
        static readonly string DefaultParent = Path.Combine(Local, "Programs", "Oculum");
        static readonly string Cache = Path.Combine(Local, "Oculum", "UpdateCache", "v1");
        static readonly bool Contrast = SystemInformation.HighContrast;
        static readonly Color Ink = Contrast ? SystemColors.WindowText : Color.FromArgb(12, 38, 45);
        static readonly Color Body = Contrast ? SystemColors.WindowText : Color.FromArgb(56, 76, 80);
        static readonly Color Teal = Contrast ? SystemColors.Highlight : Color.FromArgb(9, 99, 94);
        static readonly Color Ocean = Contrast ? SystemColors.Highlight : Color.FromArgb(7, 37, 45);
        static readonly Color Gold = Contrast ? SystemColors.HighlightText : Color.FromArgb(255, 215, 144);
        static readonly Color White = Contrast ? SystemColors.Window : Color.White;
        static readonly Color Light = Contrast ? SystemColors.Window : Color.FromArgb(234, 245, 242);
        static readonly Color Line = Contrast ? SystemColors.WindowText : Color.FromArgb(201, 218, 216);

        readonly Panel viewport = new Panel { AutoScroll = true };
        readonly Panel page = new Panel();
        readonly Panel head = new Panel { BackColor = Ocean };
        readonly Panel footer = new Panel { BackColor = White };
        readonly Panel strip = new Panel { BackColor = Gold };
        readonly Panel divider = new Panel { BackColor = Line };
        readonly Panel panel = new Panel { BackColor = Light };
        readonly Panel rule = new Panel { BackColor = Line };
        readonly PictureBox emblem = new PictureBox { SizeMode = PictureBoxSizeMode.Zoom, AccessibleName = "Oculum" };
        const string NameOnScreen = "Oculum";
        const string ProfileNote = "";
        readonly Label title = LabelOf(NameOnScreen, Contrast ? SystemColors.HighlightText : Color.White);
        readonly Label edition = LabelOf("WINDOWS  ·  64 BIT", Gold);
        readonly Label origin = LabelOf("", Ink);
        readonly Label hint = LabelOf("", Body);
        readonly Label destination = LabelOf("Destinazione", Ink);
        readonly Label safety = LabelOf("Il gioco avrà una cartella separata. I salvataggi restano intatti.", Body);
        readonly Label status = LabelOf("", Ink);
        readonly Label detail = LabelOf("", Body);
        readonly Label[] labels = { LabelOf("Da scaricare", Body), LabelOf("File riutilizzati", Body), LabelOf("Risparmio", Body) };
        readonly Label[] amounts = { LabelOf("", Ink), LabelOf("", Ink), LabelOf("", Ink) };
        readonly TextBox source = FileNameBox("Versione precedente");
        readonly TextBox target = FileNameBox("Cartella di destinazione");
        readonly Button choose = ActionButton("&Scegli oculum.exe…", false);
        readonly Button fresh = ActionButton("&Prima installazione", false);
        readonly Button change = ActionButton("&Cambia cartella…", false);
        readonly Button next = ActionButton("&Verifica versione", true);
        readonly Button cancel = ActionButton("C&hiudi", false);
        readonly Button support = InstallSupport.Create();
        readonly ProgressBar bar = new ProgressBar { AccessibleName = "Avanzamento" };
        readonly float factor;
        readonly Font heading, headingLarge, metric, brand;
        string executable;
        string folder = DefaultParent;
        string installed;
        Plan plan;
        CancellationTokenSource active;
        bool closing, arranging;
        int sequence;

        static Label LabelOf(string text, Color color)
        {
            return new Label {Text = text, AutoSize = false, UseMnemonic = false, ForeColor = color,
                TextAlign = ContentAlignment.MiddleLeft, BackColor = Color.Transparent};
        }

        static TextBox FileNameBox(string name)
        {
            return new TextBox { ReadOnly = true, Multiline = true, WordWrap = true, BorderStyle = BorderStyle.None, BackColor = White,
                ForeColor = Body, AccessibleName = name, ShortcutsEnabled = true };
        }

        static Button ActionButton(string caption, bool primary)
        {
            var b = new Button {Text = caption, UseMnemonic = true, AutoSize = false, FlatStyle = FlatStyle.Flat,
                UseVisualStyleBackColor = false, BackColor = primary ? Teal : White,
                ForeColor = primary ? (Contrast ? SystemColors.HighlightText : Color.White) : Ink};
            b.FlatAppearance.BorderColor = primary ? Teal : Contrast ? Ink : Color.FromArgb(104, 134, 133);
            if (!Contrast)
            {
                b.FlatAppearance.MouseOverBackColor = primary ? Color.FromArgb(5, 76, 72) : Light;
                b.FlatAppearance.MouseDownBackColor = primary ? Ocean : Line;
            }
            return b;
        }

        UpdateWindow()
        {
            Text = "Installa o aggiorna " + NameOnScreen;
            Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
            if (Icon != null) emblem.Image = Icon.ToBitmap();
            AutoScaleMode = AutoScaleMode.None;
            Font = new Font("Segoe UI", Math.Max(10f, SystemFonts.MessageBoxFont.SizeInPoints));
            using (var g = Graphics.FromHwnd(IntPtr.Zero))
                factor = Math.Max(1f, Math.Max(g.DpiY / 96f, Font.Height / 18f));
            heading = new Font(Font, FontStyle.Bold);
            headingLarge = new Font(Font.FontFamily, Font.SizeInPoints * 1.18f, FontStyle.Bold);
            metric = new Font(Font.FontFamily, Font.SizeInPoints * 1.42f, FontStyle.Bold);
            brand = new Font("Georgia", Font.SizeInPoints * 2f, FontStyle.Bold);
            title.Font = brand;
            edition.Font = status.Font = next.Font = heading;
            origin.Font = destination.Font = headingLarge;
            next.FlatAppearance.BorderSize = Px(1);
            BackColor = White;
            StartPosition = FormStartPosition.CenterScreen;
            FitWorkArea();
            head.Controls.AddRange(new Control[]{ emblem, title, edition, strip });
            panel.Controls.AddRange(new Control[]{ status, detail, bar });
            for (int i = 0; i < amounts.Length; i++)
            {
                amounts[i].Font = metric;
                panel.Controls.Add(labels[i]);
                panel.Controls.Add(amounts[i]);
            }
            support.ForeColor = Contrast ? Ink : Teal;
            support.TabIndex = 5;
            page.Controls.AddRange(new Control[] { head, origin, hint, source, choose, fresh, divider, destination, target, change, safety, panel, support });
            viewport.Controls.Add(page);
            footer.Controls.AddRange(new Control[]{rule, next, cancel});
            Controls.AddRange(new Control[]{viewport, footer});
            viewport.TabIndex = 0;
            footer.TabIndex = 1;
            choose.TabIndex = 0;
            source.TabIndex = 1;
            fresh.TabIndex = 2;
            change.TabIndex = 3;
            target.TabIndex = 4;
            next.TabIndex = 0;
            cancel.TabIndex = 1;
            AcceptButton = next;
            CancelButton = cancel;
            choose.Click += PickSource;
            fresh.Click += delegate { executable = null; folder = DefaultParent; ResetPlan(); };
            change.Click += delegate {
                using (var dialog = new FolderBrowserDialog { Description = "Dove vuoi creare la nuova cartella di Oculum?" })
                {
                    if (dialog.ShowDialog(this) != DialogResult.OK) return;
                    folder = dialog.SelectedPath;
                    ResetPlan();
                }
            };
            support.Click += delegate { Arrange(false); viewport.ScrollControlIntoView(support); };
            next.Click += Start;
            cancel.Click += delegate { if (active == null) Close(); else Stop(); };
            FormClosing += delegate(object sender, FormClosingEventArgs e) {
                if (active != null) { e.Cancel = true; closing = true; Stop(); }
            };
            Resize += delegate { Arrange(false); };
            ResetPlan();
        }

        void PickSource(object sender, EventArgs args)
        {
            // The updater never probes its neighbours. Only the user's chosen
            // executable can become a source, and it is never run by setup.
            using (var dialog = new OpenFileDialog {
                InitialDirectory = executable == null ? AppDomain.CurrentDomain.BaseDirectory : Path.GetDirectoryName(executable),
                Filter = "Oculum per Windows|oculum.exe", Title = "Seleziona oculum.exe nella vecchia cartella",
                CheckFileExists = true, DereferenceLinks = false, RestoreDirectory = true })
            {
                if (dialog.ShowDialog(this) != DialogResult.OK) return;
                executable = dialog.FileName;
                var parent = Directory.GetParent(Path.GetDirectoryName(executable));
                folder = parent != null && parent.Parent != null ? parent.FullName : DefaultParent;
                ResetPlan();
            }
        }

        void FitWorkArea()
        {
            var area = Screen.FromPoint(Cursor.Position).WorkingArea;
            int width = Math.Max(1, area.Width - Px(28)), height = Math.Max(1, area.Height - Px(60));
            MinimumSize = new Size(Math.Min(Px(370), width), Math.Min(Px(310), height));
            ClientSize = new Size(Math.Min(Px(704), width), Math.Min(Px(574), height));
        }

        int Px(int units) { return (int)Math.Ceiling(units * factor); }

        int TextHeight(Label label, int width)
        {
            return TextRenderer.MeasureText(label.Text, label.Font, new Size(Math.Max(1, width), Int32.MaxValue),
                TextFormatFlags.WordBreak | TextFormatFlags.NoPrefix | TextFormatFlags.TextBoxControl).Height + Px(3);
        }

        int Wrap(Label label, int x, int y, int width)
        {
            var height = TextHeight(label, width);
            label.SetBounds(x, y, width, height);
            return y + height;
        }

        int PathRow(TextBox box, int x, int y, int width)
        {
            // Keep the entire destination readable and selectable with the keyboard.
            box.SetBounds(x, y, width, Font.Height + Px(2));
            int last = box.GetLineFromCharIndex(Math.Max(0, box.TextLength - 1));
            int lines = Math.Max(1, last - box.GetLineFromCharIndex(0) + 1);
            box.Height = lines * Font.Height + Px(2);
            return box.Bottom;
        }

        int ActionWidth(Button b)
        {
            return TextRenderer.MeasureText(b.Text.Replace("&", ""), b.Font).Width + Px(34);
        }

        void Arrange(bool reveal)
        {
            if (arranging || ClientSize.Width < 1 || WindowState == FormWindowState.Minimized) return;
            arranging = true;
            try
            {
                int w = ClientSize.Width, h = ClientSize.Height;
                int gap = Px(12), button = Px(40), edge = Px(w < Px(540) ? 18 : 28);
                int foot = button + Px(30);
                footer.SetBounds(0, h - foot, w, foot);
                rule.SetBounds(0, 0, w, 1);
                int cancelWidth = Math.Min(ActionWidth(cancel), w / 3);
                int nextWidth = Math.Min(Math.Max(Px(176), ActionWidth(next)), w - edge * 2 - gap - cancelWidth);
                cancel.SetBounds(edge, Px(15), cancelWidth, button);
                next.SetBounds(w - edge - nextWidth, Px(15), nextWidth, button);
                viewport.SetBounds(0, 0, w, h - foot);
                // Reset a previous scroll offset before sizing the new content.
                int previous = -viewport.AutoScrollPosition.Y;
                viewport.AutoScrollPosition = Point.Empty;
                int content = LayoutPage(w, edge, button);
                if (content > viewport.Height)
                {
                    w -= SystemInformation.VerticalScrollBarWidth + 2;
                    content = LayoutPage(w, edge, button);
                }
                page.Size = new Size(w, content);
                // On short screens finish at the launch instructions, never at the optional support control.
                int end = Math.Max(0, content - viewport.Height);
                viewport.AutoScrollPosition = new Point(0, reveal ? (installed != null ? 0 : end) : Math.Min(previous, end));
            }
            finally { arranging = false; }
        }

        int LayoutPage(int w, int edge, int button)
        {
            bool narrow = w < Px(575);
            int inner = w - edge * 2, gap = Px(10);
            int top = Px(75);
            head.SetBounds(0, 0, w, top);
            strip.SetBounds(0, top - Px(3), w, Px(3));
            emblem.SetBounds(edge, Px(17), Px(38), Px(38));
            int available = inner - Px(50);
            int brandWidth = TextRenderer.MeasureText(title.Text, title.Font).Width + Px(6);
            title.SetBounds(emblem.Right + Px(12), 0, Math.Min(brandWidth, available), top - Px(4));
            edition.Visible = available > brandWidth + Px(194);
            edition.SetBounds(w - edge - Px(182), 0, Px(182), top - Px(4));
            edition.TextAlign = ContentAlignment.MiddleRight;
            int y = top + Px(16);
            if (installed == null)
            {
                origin.SetBounds(edge, y, inner, Px(27));
                y = origin.Bottom + Px(3);
                if (executable == null) y = Wrap(hint, edge, y, inner);
                else y = PathRow(source, edge, y, inner);
                y += Px(11);
                int first = Math.Min(ActionWidth(choose), inner);
                choose.SetBounds(edge, y, first, button);
                int second = Math.Min(ActionWidth(fresh), inner);
                bool stack = first + gap + second > inner;
                fresh.SetBounds(stack ? edge : choose.Right + gap, stack ? choose.Bottom + gap : y, second, button);
                y = (executable == null ? choose.Bottom : fresh.Bottom) + Px(16);
                divider.SetBounds(edge, y, inner, 1);
                y += Px(12);
            }
            destination.SetBounds(edge, y, inner, button);
            int changeWidth = Math.Min(ActionWidth(change), inner);
            change.SetBounds(narrow ? edge : w-edge-changeWidth, narrow ? y+button : y, changeWidth, button);
            if (!narrow && installed == null) destination.Width -= changeWidth + gap;
            y = (narrow && installed == null ? change.Bottom : destination.Bottom) + Px(5);
            y = PathRow(target, edge, y, inner);
            y = Wrap(safety, edge, y + Px(8), inner);
            y += Px(16);
            int x = Px(16), span = inner - 2*x;
            int v = Wrap(status, x, Px(13), span);
            if (plan != null)
            {
                v += Px(10);
                if (!narrow)
                {
                    int width = span / 3;
                    for (int i = 0; i < 3; i++)
                    {
                        labels[i].SetBounds(x + i * width, v, width - 2, Px(21));
                        amounts[i].SetBounds(x + i * width, labels[i].Bottom, width - 2, Px(31));
                    }
                    v = amounts[0].Bottom;
                }
                else
                {
                    for (int i = 0; i < 3; i++)
                    {
                        labels[i].SetBounds(x, v, span / 2, Px(31));
                        amounts[i].SetBounds(x + span / 2, v, span / 2, Px(31));
                        v = labels[i].Bottom;
                    }
                }
            }
            if (active != null)
            {
                bar.SetBounds(x, v + Px(10), span, Px(12));
                v = bar.Bottom;
            }
            if (detail.Text.Length > 0) v = Wrap(detail, x, v + Px(6), span);
            panel.SetBounds(edge, y, inner, v + Px(14));
            if (installed == null) return panel.Bottom + Px(16);
            support.MaximumSize = new Size(inner, 0);
            support.Location = new Point(edge, panel.Bottom + Px(10));
            return support.Bottom + Px(16);
        }

        void ResetPlan()
        {
            plan = null;
            Present("Verifica online", "Controlla la versione ufficiale e lo spazio richiesto. Decidi tu se scaricarla.", false);
        }

        void Present(string message, string description, bool error)
        {
            bool busy = active != null, done = installed != null, selected = executable != null;
            bool preview = plan != null;
            origin.Text = selected ? "Versione precedente" : "Hai già Oculum?";
            hint.Text = "Scegli oculum.exe per riutilizzare i file identici. Se è la prima installazione, vai a Verifica versione.";
            origin.Visible = choose.Visible = change.Visible = divider.Visible = !done;
            source.Visible = fresh.Visible = !done && selected;
            hint.Visible = !done && !selected;
            source.Text = executable ?? "";
            choose.Text = selected ? "&Scegli un’altra copia…" : "&Scegli oculum.exe…";
            target.Text = done ? Path.GetDirectoryName(installed) : preview ? plan.Destination : folder;
            destination.Text = done ? "Oculum è pronto" : preview ? "Nuova cartella" : "Dove installare";
            safety.Text = (done ? "Chiudi le altre versioni, poi avvia gratis oculum.exe nella nuova cartella." :
                "Installazione gratuita in una cartella separata. I salvataggi restano intatti.") + ProfileNote;
            support.Visible = support.Enabled = done && !busy;
            status.Text = message;
            detail.Text = description;
            detail.Visible = description.Length > 0;
            status.ForeColor = Contrast ? Ink : error ? Color.FromArgb(132, 51, 24) : Teal;
            panel.BackColor = !Contrast && error ? Color.FromArgb(255, 241, 229) : Light;
            bar.Visible = busy;
            bar.Value = 0;
            next.Enabled = choose.Enabled = change.Enabled = fresh.Enabled = !busy;
            next.BackColor = !Contrast && busy ? Light : Teal;
            next.Text = done ? "Apri &cartella" : busy ? (preview ? "Installazione…" : "Verifica…") :
                preview ? "&Installa Oculum" : "&Verifica versione";
            cancel.Text = busy ? "&Annulla" : "C&hiudi";
            cancel.Enabled = true;
            for (int i = 0; i < 3; i++) labels[i].Visible = amounts[i].Visible = preview;
            if (preview)
            {
                labels[0].Text = done ? "Download" : "Da scaricare";
                amounts[0].Text = SizeText(plan.DownloadBytes);
                amounts[1].Text = plan.ReusedFiles.ToString("N0");
                amounts[2].Text = SizeText(plan.SavedBytes);
            }
            Arrange(busy || preview || done || error);
        }

        static string SizeText(long n)
        {
            if (n < 1024) return n + " B";
            if (n < 1048576) return (n / 1024.0).ToString("N1") + " KiB";
            if (n < 1073741824) return (n / 1048576.0).ToString("N1") + " MiB";
            return (n / 1073741824.0).ToString("N2") + " GiB";
        }

        static string Release(Plan p)
        {
            return "Versione " + p.Version.Run + "  ·  " + p.Version.Commit.Substring(0, 8);
        }

        static string Transfer(Plan p)
        {
            return p.DownloadCount == 0 ? "Nessun file da scaricare" :
                p.DownloadCount.ToString("N0") + " file da scaricare";
        }

        static string Summary(Plan p)
        {
            return Release(p) + "\n" + Transfer(p) + "  ·  " + SizeText(p.DownloadBytes) +
                "\n" + p.ReusedFiles.ToString("N0") + " file riutilizzati su " + p.Version.Files.Count.ToString("N0") +
                "  ·  Risparmio " + SizeText(p.SavedBytes) + "\n" + Space(p) +
                "\n\nInstallare il gioco in questa nuova cartella?\n" + p.Destination;
        }

        static string Space(Plan p)
        {
            return "Spazio per il gioco " + SizeText(p.Version.Expanded) + "   ·   Cache " + SizeText(p.CacheBytes);
        }

        void Stop()
        {
            if (active == null || active.IsCancellationRequested) return;
            active.Cancel();
            cancel.Enabled = false;
            status.Text = "Annullamento in corso…";
            Arrange(true);
        }

        async void Start(object sender, EventArgs args)
        {
            if (active != null) return;
            if (installed != null)
            {
                try
                {
                    // Show the exact executable in Explorer, never launch the game.
                    var windows = Environment.GetFolderPath(Environment.SpecialFolder.Windows);
                    if (String.IsNullOrEmpty(windows) || !File.Exists(installed)) throw new IOException();
                    Process.Start(new ProcessStartInfo(Path.Combine(windows, "explorer.exe"), "/select,\"" + installed + "\"")
                        { UseShellExecute = false });
                }
                catch (Exception) { Present("Apri la cartella indicata sopra.", "Cerca oculum.exe nella nuova cartella.", true); }
                return;
            }
            if (plan != null && MessageBox.Show(this, Summary(plan),
                "Conferma installazione", MessageBoxButtons.YesNo, MessageBoxIcon.Question,
                MessageBoxDefaultButton.Button2) != DialogResult.Yes) return;
            active = new CancellationTokenSource();
            var token = active.Token;
            // Redirects are scoped to this one preview or installation attempt.
            var server = new GitHub();
            int request = ++sequence;
            Present(plan == null ? "Controllo della versione…" : "Preparo la nuova cartella…", "", false);
            Action<int, string> report = (progress, label) => BeginInvoke((Action)delegate {
                if (request != sequence || token.IsCancellationRequested) return;
                bar.Value = progress;
                if (status.Text == label) return;
                status.Text = label;
                if (TextHeight(status, status.Width) != status.Height) Arrange(true);
            });
            string message = "", description = "";
            bool error = false;
            try
            {
                if (plan == null)
                {
                    plan = await Task.Run(() => Files.Prepare(server, executable, folder, Cache, token, report), token);
                    token.ThrowIfCancellationRequested();
                    message = Release(plan) + "   ·   " + Transfer(plan);
                    description = Space(plan);
                }
                else
                {
                    installed = await Task.Run(() => Files.Install(server, plan, token, report), token);
                    message = "Installazione completata e verificata";
                    description = Release(plan) + "   ·   Salvataggi invariati.";
                }
            }
            catch (Exception ex)
            {
                plan = null;
                error = !(ex is OperationCanceledException);
                message = error ? "Operazione interrotta" : "Operazione annullata";
                description = !error ? "Puoi riprovare. I file già verificati verranno riutilizzati." :
                    ex is WebException ? "Impossibile raggiungere il canale ufficiale. Riprova più tardi." :
                    ex is UnauthorizedAccessException ? "Scegli una cartella in cui puoi scrivere." :
                    ex is IOException || ex is InvalidDataException ? ex.Message : "Impossibile verificare la versione. Riprova più tardi.";
            }
            finally
            {
                sequence++;
                active.Dispose();
                active = null;
                if (closing) Close();
                else { Present(message, description, error); next.Focus(); }
            }
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing && !IsDisposed)
            {
                if (emblem.Image != null) { emblem.Image.Dispose(); emblem.Image = null; }
                heading.Dispose(); headingLarge.Dispose(); metric.Dispose(); brand.Dispose();
            }
            base.Dispose(disposing);
        }

        [STAThread]
        static void Main()
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            if (!Environment.Is64BitOperatingSystem || String.IsNullOrEmpty(Local))
            {
                MessageBox.Show("Servono Windows a 64 bit e una cartella locale utente.");
                return;
            }
            ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12;
            Application.Run(new UpdateWindow());
        }
    }
}
