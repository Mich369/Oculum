// Local information only, and only after installation. Nothing in the package,
// user settings, command line or network may supply a support link or terms.
using System;
using System.Diagnostics;
using System.Windows.Forms;

internal static class InstallSupport
{
    internal static Button Create()
    {
        var info = new Button {
            Visible = false, Enabled = false, FlatStyle = FlatStyle.Flat,
            UseMnemonic = true, AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink,
            UseVisualStyleBackColor = true, TextAlign = System.Drawing.ContentAlignment.MiddleLeft,
#if OCULUM_SUPPORT_READY
            Text = "&Sostegno facoltativo con PayPal",
#else
            Text = "&Info sul sostegno · PayPal non attivo",
#endif
            AccessibleDescription = "Leggi le informazioni qui. Oculum è gratuito."
        };
        info.FlatAppearance.BorderSize = 0;
#if OCULUM_SUPPORT_READY
        info.Click += delegate { Show(info.FindForm()); };
#else
        string caption = info.Text;
        info.Click += delegate {
            info.Text = info.Text == caption ?
                "Oculum è gratuito.\nIl sostegno è facoltativo.\nPayPal non è attivo.\nNessun dato inviato o sito aperto.\n&Riduci" : caption;
        };
#endif
        return info;
    }

#if OCULUM_SUPPORT_READY
    static void Show(IWin32Window owner)
    {
        const string title = "Sostegno facoltativo a Oculum";
        const string url = "https://mich369.github.io/Oculum/sostieni/";
        const string terms = "Oculum è gratuito. Sostenerlo è facoltativo.\n\n" +
            "Da 0,50 € a 3,68 € ricevi una revisione extra per donazione.\n" +
            "Da 3,69 € ricevi una revisione extra per donazione e l’accesso con ricevuta.\n" +
            "Ogni 10 € cumulativi ricevi altre due revisioni.\n\n" +
            "Controlla le condizioni sulla pagina ufficiale prima di decidere. " +
            "Aprire la pagina non comporta alcun pagamento.";
        if (MessageBox.Show(owner, terms + "\n\nAprire nel browser la pagina ufficiale?\n" + url,
            title, MessageBoxButtons.YesNo, MessageBoxIcon.Information, MessageBoxDefaultButton.Button2)
            != DialogResult.Yes) return;
        try { Process.Start(new ProcessStartInfo(url) { UseShellExecute = true }); }
        catch (Exception)
        {
            MessageBox.Show(owner, "Impossibile aprire il browser. Puoi continuare a giocare gratuitamente.",
                title, MessageBoxButtons.OK, MessageBoxIcon.Information);
        }
    }
#endif
}
