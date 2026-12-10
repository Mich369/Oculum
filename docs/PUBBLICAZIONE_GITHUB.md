# Push e avvio GitHub Actions

## Verifiche obbligatorie prima della pubblicazione

Conferma dell'utente del 10 dicembre 2026: a ogni nuovo aggiornamento controllare e correggere anche i bug visivi prima di pubblicare.

1. Identificare candidata e commit, modifiche e pacchetti da distribuire, conservando la versione precedente verificata.
2. Controllare le funzioni interessate e i percorsi critici, comprese le regressioni pertinenti a salvataggi, personalizzazioni e ID.
3. Verificare visivamente interfaccia e contenuti nelle dimensioni desktop, tablet e telefono: leggibilità, elementi tagliati o sovrapposti, dialoghi, controlli raggiungibili, immagini/ritagli ed effetti interessati. Registrare separatamente controlli delle viewport, app installate e telefoni reali; una simulazione non certifica un dispositivo reale.
4. Correggere i difetti trovati, ricompilare se cambiano codice o asset dell'app e ripetere le verifiche interessate sulla nuova candidata. Riportare soltanto prove effettivamente eseguite, con risultati ed eventuali limiti.
5. Pubblicare solo dopo questi controlli, senza bug rilevati irrisolti o verifiche necessarie ancora aperte. Restano validi gli altri rinvii espliciti dell'utente; questa regola non è un via libera alla pubblicazione.

**Completare le verifiche prima di avviare comandi o workflow che possono pubblicare automaticamente.** CI riuscita, integrità dei pacchetti e controllo visivo sono prove distinte. Per la sola QA usare un push su `codex/oculum-preflight-*`: `build_distribution.yml` esclude i job dei pacchetti e `public_downloads.yml` ignora quel branch. Gli avvii manuali vanno controllati anche nei loro input di pubblicazione; non usare un avvio generico della release per anticipare le verifiche.

## Avvio dopo le verifiche e il via libera applicabile

Pubblicare una patch selezionata e seguirne le build:

```powershell
.\scripts\publish_patch_to_github.ps1 -Message "Descrizione patch" -Path @("lib/file.dart", "test/file_test.dart") -SubmitActions -WaitForActions
```

Ripetere push e avvio anche senza nuove modifiche:

```powershell
.\scripts\publish_patch_to_github.ps1 -Message "Avvio build" -SubmitActions -WaitForActions
```

Lo script riusa le build in corso o riuscite per lo stesso commit. Se non ce ne sono avvia i workflow `build_distribution.yml` e `build_macos.yml`, mostra i link e, con `-WaitForActions`, restituisce un errore se la build fallisce. Senza attesa conferma solo l'avvio, non il completamento.

I file gia staged bloccano la pubblicazione per evitare commit misti. `-Branch` deve coincidere con il branch aperto. `-All` include esplicitamente tutte le modifiche; preferire `-Path` per una patch mirata.

Punti modificabili: lista dei workflow e attesa nello script; piattaforme e artifact in `.github/workflows/build_distribution.yml`; test e release Apple in `.github/workflows/build_macos.yml`. `-BuildLocalDistribution` prepara anche la distribuzione locale; `-WaitForAppleArtifacts` attende gli artifact Apple.
