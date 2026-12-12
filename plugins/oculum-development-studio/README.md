# Oculum Development Studio

Plugin locale dedicato a **Oculum normale**, checkout `C:\Oculum App\oculum`, repository `Mich369/Oculum`. Non gestisce Oculum RL. Il manifest portabile `plugin.json` usa Agent Plugins 1.0; le nove skill sono scoperte in `skills/`. Nessun hook, server, credenziale, SDK di telemetria o pacchetto da installare è incluso.

Le skill affiancano il lavoro nel progetto: continuità, regole, riproduzione dei bug, prove UI, invarianti di bilanciamento, inventario artistico, mappe, online e release. Il runner usa soltanto la libreria standard di Python. Il suo `status` distingue eseguibili trovati e salute non verificata; non certifica che questo plugin sia installato nell'interfaccia.

```powershell
python scripts/configure_oculum_studio.py
python scripts/configure_oculum_studio.py --apply
codex plugin list --marketplace oculum-local --json --available
python plugins/oculum-development-studio/scripts/oculum_studio.py status
python plugins/oculum-development-studio/scripts/oculum_studio.py memory --query 'Schivate'
python plugins/oculum-development-studio/scripts/oculum_studio.py art-director --report build/development-studio-20261212/art.json
python plugins/oculum-development-studio/scripts/oculum_studio.py map-validator
python -m unittest discover -s plugins/oculum-development-studio/tests -v
```

Il primo comando verifica il progetto. Il secondo crea il catalogo locale solo se manca e aggiunge a `.codex/config.toml` le sole sezioni necessarie. Le preferenze esistenti, compresa un'eventuale disabilitazione esplicita, vengono conservate. La CLI richiede un client compatibile con il profilo attivo. Se il selettore conserva la cache precedente, riapri il progetto nel client desktop e verifica i campi `installed` ed `enabled`. La configurazione globale rimane indipendente.

Per gli aggiornamenti incrementa `version` nel manifest dopo aver verificato il plugin. La cache del client può trattenere una versione già installata quando cambia il contenuto dei file. Confronta la versione e le skill caricate prima di certificare la nuova installazione.

Le procedure operative e tutti i comandi sono nel [riferimento del runner](references/runner.md). L'attivazione nel marketplace e la salute dei connettori vengono documentate dal progetto in [STATO-RINASCITA](<C:/Oculum App/oculum/docs/rinascita/STATO-RINASCITA.md>), separatamente dalla validazione dei file del plugin. Le fonti esterne usate per il formato sono la [documentazione OpenAI](https://developers.openai.com/plugins/build/plugins) e lo [schema Agent Plugins](https://agent-plugins.org/schemas/1.0.0/plugin.schema.json).

Il plugin può essere personalizzato nei testi delle nove skill, nei prompt UI, nei gruppi di test e nelle procedure del runner. Gli asset approvati e le definizioni delle schede non vengono riscritti dal runner. I valori di gioco continuano a essere modificabili con gli editor dell'app e conservati nei JSON delle schede. Provenienza iniziale dell'integrazione: `1c7a8683`; ogni ricevuta acquisisce il vero HEAD corrente.
