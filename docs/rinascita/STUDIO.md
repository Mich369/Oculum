# Oculum Development Studio

Aprire il checkout di Oculum normale. Il [marketplace del progetto](../../.agents/plugins/marketplace.json) punta al [plugin locale](../../plugins/oculum-development-studio/plugin.json). Per abilitare la copia locale dal checkout consultare [installazione](../../plugins/oculum-development-studio/README.md). Prima di aggiornare controllare il plugin già registrato e preservare le impostazioni del progetto e dell’utente. Il [runner](../../plugins/oculum-development-studio/scripts/oculum_studio.py) rifiuta altri progetti e il repository RL. Usare il percorso del checkout, anche quando Codex carica una copia dalla cache.

## Avviare i controlli

```powershell
$studio = 'plugins/oculum-development-studio/scripts/oculum_studio.py'
python $studio status
python $studio memory --query 'R25'
python $studio rule-guardian --query 'Fight Creator'
python $studio bug-hunter --query 'fightInstanceId' --test test/oculum_online_fight_restart_test.dart --execute
python $studio balance --execute
python $studio art-director
python $studio map-validator
python $studio multiplayer-inspector --execute
python $studio playtester --help
python $studio release-guardian --help
```

Gli argomenti, i limiti e i codici di uscita sono nel [riferimento dei comandi](../../plugins/oculum-development-studio/references/runner.md). Il controllo della presenza di un eseguibile va seguito con una chiamata reale. Confrontare sempre [capitolato](CAPITOLATO-RINASCITA.md), [stato](STATO-RINASCITA.md), [AGENTS](../../AGENTS.md), [regole](../OCULUM_REGOLE_CONFERMATE.md), [manuale](../manuale-consultazione.md), [arretrati](../DA_FARE_PATCH_E_SUCCESSIVI.md) e prove più recenti.

## Ciclo per ogni candidata

1. Registrare SHA, modifiche preesistenti, spazio libero, versione, lock, profilo, firma e ultima distribuzione integra. Isolare salvataggi, account e dati di prova. Conservare log diagnostici privati fuori da Git. Verificare che il rinvio della pubblicazione sia rispettato.
2. Affidare la revisione indipendente a chi non ha scritto la modifica. Con CodeRabbit verificare autenticazione e quota inclusa prima della revisione. Se manca accesso, completare il login nel terminale senza comunicare token. Limitare la revisione ai sorgenti pertinenti. Usare il commit base verificato, senza crediti extra.
3. Registrare per ogni anomalia versione, gravità, origine, passi, atteso, osservato, prova prima della modifica, causa, correzione, regressioni ed esito del riesame. Dare precedenza a dati, permessi, regressioni, duplicati e crash. Controllare anche consumo di memoria, caricamento, ritardi e difetti visivi. Ripetere i controlli sulle dipendenze indirette e sulla candidata ricompilata.
4. Aggiungere la radice a Dart MCP. Eseguire `analyze_files` senza correzioni automatiche e `run_tests` quando esposto dall’SDK. Leggere sempre il risultato dei test nel messaggio MCP anche quando il trasporto termina con successo. Evitare rigenerazioni concorrenti del bundle di test. Per una sessione debug identificare l’app corretta tramite DTD, poi riavviarla e verificare gli errori. In assenza di collegamento, registrare il limite ed eseguire analisi e test con l’SDK Flutter. Eseguire tutti gli shard di release. I test rapidi servono alle iterazioni.
5. Con Playwright MCP aprire la build locale in un nuovo contesto, bloccare traffico esterno e usare solo dati sintetici. Eseguire le azioni del [registro QA](VERIFICHE-STUDIO.md), verificare le catture a vista, tablet, telefono e desktop, tastiera e touch, anche a 320 pixel e in orizzontale. Confrontare con la tavola Figma e con il canone in [Visual Bible](../../design/OCULUM-VISUAL-BIBLE.md). Per le proposte ImageGen consultare [lore](../OCULUM_LORE_VISIVA.md) e [diciture](../DICITURE_UTENTE_2026-10-27.md) prima di generare. Registrare fonte, formato, hash, superficie e approvazione. Nessuna sostituzione automatica delle immagini scelte.
6. Consultare Context7 per le API usate e annotare se la versione richiesta non è indicizzata. In Supabase leggere stato, avvisi, policy, permessi e soli dati aggregati necessari. Verificare l'autorità Master con tre client distinti su ambiente autorizzato per i cambi online. Non eseguire migrazioni o scritture in produzione. Sentry può leggere incidenti già raccolti solo se il progetto e le credenziali locali di sola lettura sono disponibili. Evitare contenuto di eventi privati, nuove spese e telemetria.
7. Controllare il [gate](../../scripts/oculum_release_gate.py) e la [QA in Actions](../../.github/workflows/release_qa.yml) usando GitHub. Associare SHA, run, artifact, firma e hash. Verificare entrambi gli avvii Windows e l’APK della candidata. Il superamento dei controlli automatici lascia distinte la revisione visiva, la prova su dispositivo, i client indipendenti e la verifica dei download anonimi. Aggiornare [stato](STATO-RINASCITA.json) e [registro](VERIFICHE-STUDIO.md) con eventuali blocchi.

```powershell
coderabbit auth status --agent
coderabbit usage --agent
coderabbit review --agent --committed --base-commit $baseVerificata -c AGENTS.md
python -m unittest discover -s scripts/tests -p test_oculum_release_gate.py
```

In PowerShell una finestra aperta prima dell'installazione può conservare il vecchio PATH. Verificare con `Get-Command coderabbit`. Per l'installazione utente di Windows si può eseguire direttamente `& "$env:LOCALAPPDATA\Programs\coderabbit\coderabbit.exe" auth status --agent` nella stessa finestra. Se la sessione è già attiva, proseguire con lo stesso eseguibile senza ripetere il login. Evitare di condividere le risposte integrali di autenticazione.

Il controllo dei log Flutter è ripetibile anche sul PC. Eseguire i comandi di [Release QA](../../.github/workflows/release_qa.yml) usando il reporter JSON e quindi `python scripts/oculum_release_gate.py test-log --group functional --log build/release-qa/functional.log` e l'equivalente per `security`. Il gate distingue le suite richieste, include la prova del contrasto del cursore VTT e rifiuta prove saltate. Le prove di staging richiedono l'ambiente autorizzato. Ogni creazione di release, caricamento e aggiornamento del canale ricontrolla lo stato prima di scrivere. Se una verifica cambia esito, conservare le ricevute dei singoli file già caricati e fermare la promozione.

## Web locale ripetibile

Usare un percorso di output separato per ogni prova. Dal primo terminale eseguire la compilazione e il server. Dal secondo eseguire il runner con Playwright e Chromium installati, sullo stesso checkout pulito e sullo stesso SHA. Il workflow fissa le versioni degli strumenti. Non collegare un profilo personale.

```powershell
$shaOculum = git rev-parse HEAD
flutter build web --no-pub --no-web-resources-cdn --release --output=build/qa-web --dart-define=OculumSaveProfile=test --dart-define=OculumSupabaseUrl=disabled "--dart-define=OculumSourceCommit=$shaOculum"
python -c "from pathlib import Path; from scripts.stamp_oculum_web import stamp_web_version; import sys; stamp_web_version(Path('build/qa-web'),sys.argv[1])" $shaOculum
python -m http.server 8765 --bind 127.0.0.1 --directory build/qa-web
```

```powershell
node scripts/qa_oculum_browser.cjs --url http://127.0.0.1:8765 --output build/release-qa/browser --source-commit (git rev-parse HEAD) --isolated
```

Per una nuova sessione verificare anche la configurazione nei riferimenti ufficiali di [Codex](https://developers.openai.com/plugins/build/plugins), [Flutter](https://docs.flutter.dev/ai/get-started), [Playwright](https://github.com/microsoft/playwright-mcp), [Context7](https://github.com/upstash/context7) e [CodeRabbit](https://docs.coderabbit.ai/cli).
