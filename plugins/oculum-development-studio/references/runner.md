# Comandi reali e limiti delle prove

Eseguire dalla root `C:\Oculum App\oculum`. Sotto, `studio` significa:

```powershell
python plugins/oculum-development-studio/scripts/oculum_studio.py
```

Usare il percorso completo anche quando la skill è stata caricata dalla cache del plugin: i documenti del progetto sono nel checkout canonico, non nella cache. Il runner verifica percorso canonico, root Git, origin `Mich369/Oculum`, `name: oculum` e HEAD completo prima di leggere o eseguire un adapter. Percorsi Oculum RL, profili, credenziali, input nascosti e alias sono rifiutati. Non esegue shell arbitraria, installazioni, cleanup, commit, push o scritture sul database.

| Comando dopo `studio` | Comportamento effettivo |
| --- | --- |
| `status` | Hash e presenza dei documenti, presenza degli eseguibili; nessun controllo di salute dei servizi. |
| `memory --query 'Schivate'` | Inventario delle fonti di continuità e ricerca con file, SHA e numeri di riga. Non legge la memoria personale di Codex. |
| `rule-guardian --query 'Fight Creator'` | Cerca in regole, manuale, lib e test. Restituisce provenienza, senza decidere regole. |
| `bug-hunter --query 'fightInstanceId' --test test/oculum_online_fight_restart_test.dart --execute` | Ricerca statica e reale esecuzione del test scelto, con `flutter --suppress-analytics test --no-pub`. Senza `--execute` il test è saltato. |
| `balance --execute` | Esegue quattro file esistenti: audit del catalogo, coerenza mostri, Open mostri e progressione Vita/Livello/Grado. Non introduce formule o soglie. |
| `art-director` | Legge le mappe approvate runtime, calcola SHA-256, dimensioni e alpha dichiarato nei contenitori PNG/WebP/JPEG. Non decodifica i pixel. |
| `art-director --baseline build/development-studio-20261212/art-prima.json` | Confronta esattamente superficie + ID + percorso + SHA, rilevando anche scambi fra immagini. La baseline è confronto tecnico, non approvazione dell'utente. |
| `map-validator` | Estrae il catalogo reale da `oculum_vtt.dart`, verifica metadati hex e scala positiva, hash e header delle tavole. Non prova prospettiva o percorribilità. |
| `multiplayer-inspector --execute` | Inventario statico SQL (RLS/policy/definer) e sette file locali di regressione online inclusi gli aiuti tardivi. La verifica con tre client reali richiede una prova separata. |
| `playtester --url http://127.0.0.1:8765 --source-commit SHA40 --isolated --output build/development-studio-20261212/browser-01 --execute` | Invoca realmente `scripts/qa_oculum_browser.cjs` con URL loopback, SHA completo e isolamento. Mancanza di Node/script o exit nonzero non può produrre un pass. |
| `release-guardian --gate-command review --sha SHA40 --execute` | Delega la lettura delle prove di revisione al vero `scripts/oculum_release_gate.py`. |
| `release-guardian --sha SHA40 --source-run-id RUN_ID --execute` | Delega il gate `publication` per l'esatto commit/run; è un controllo di eleggibilità in lettura, non pubblica. |

Sostituisci `SHA40` e `RUN_ID` con i valori reali. I test Flutter richiedono SDK e dipendenze già presenti. Con `--no-pub` eviti di scaricare pacchetti. Su Windows il runner usa lo snapshot di Flutter già presente nella cache. Usa `--no-test-assets` solo per test che non richiedono il bundle degli asset. Il report include conteggi di test eseguiti, saltati e falliti, codice d'uscita e digest dell'output, senza copiarne il testo. Un'esecuzione vuota, incompleta o con test saltati resta bloccata. Non aggiungere nel JSON chiavi, token, email, righe del database, schermate private o dump dei profili.

Ogni comando accetta `--report build/development-studio-YYYYMMDD/nome-nuovo.json`. Il percorso viene controllato prima di avviare la prova e la scrittura finale è esclusiva. Se la scrittura fallisce, il JSON diagnostico resta disponibile su stdout e l'errore esce su stderr con codice 2. `status: completed` indica che l'ispezione richiesta si è conclusa. Leggi anche `scope`, `checks`, `limitations` e `notVerified`. `passed` riguarda solo la prova indicata. `skipped` identifica un controllo non eseguito. Il codice 1 indica una prova fallita e il codice 2 indica un blocco.

Il runner legge il checkout locale. `checkoutCommit` identifica HEAD alla partenza e `worktree` riporta lo stato iniziale e finale, inclusi eventuali cambi di HEAD. Anche due letture pulite lasciano `localEvidenceOnly` a `true` e `sourceCommit` a `null` perché i file possono cambiare durante la prova. Per attribuire un risultato a un commit usa una build da sorgenti immutabili e il gate di pubblicazione. Nella verifica Web, `browserEvidence.sourceCommit` identifica la candidata indicata nel rapporto del browser. Un fallimento iniziale conserva le asserzioni e l'eventuale immagine diagnostica. Per il superamento servono tutte e tre le schermate principali.

Il configuratore con `--apply` serializza gli aggiornamenti con un lock del sistema operativo in `.codex/.oculum-development-studio.lock`. Il file rimane sul disco e il lock si libera alla chiusura. Se il TOML usa tabelle inline che impediscono l'aggiunta, conserva le preferenze e converti le relative voci in tabelle standard prima di riprovare. La verifica senza `--apply` è in sola lettura.

## Strumenti collegati

Le skill usano gli strumenti effettivamente presenti nella sessione. Per Dart/Flutter i nomi osservati sono `mcp__dart_mcp_server__roots`, `analyze_files`, `lsp`, `pub`, `dtd`, `hot_reload` e `widget_inspector`. Consultare il contratto del tool prima di chiamarlo; `pub` può modificare dipendenze e non è un controllo innocuo di salute. Con DTD collegato, dopo modifiche Dart eseguire hot reload o restart e verificare la schermata coinvolta.

Playwright MCP espone `mcp__playwright__browser_navigate`, `browser_snapshot`, `browser_resize`, `browser_console_messages` e `browser_take_screenshot`. Usare un contesto QA isolato; non certificare app installate o telefono reale da un viewport. Per Supabase scoprire nella sessione `mcp__codex_apps__supabase_list_tables` e l'eventuale tool SQL: limitare le diagnosi a SELECT aggregati di schema/policy, senza leggere segreti né cambiare schema o righe. Le tre sessioni reali hanno una ricevuta distinta.

Per ogni versione sono obbligatorie una revisione indipendente e la revisione CodeRabbit. Verifica la sessione con `coderabbit auth status --agent` e usa `coderabbit review --agent -t committed --base-commit SHA_BASE -c AGENTS.md` con il commit di partenza reale. Riproduci le anomalie, correggi la causa e ripeti test e revisione. Sul commit candidato controlla tramite GitHub esito di CodeRabbit e discussioni ancora aperte. Se manca una prova richiesta, registra il blocco in STATO-RINASCITA e lascia sospesa la pubblicazione.

Verifica le API con Context7 usando `resolve_library_id` e `query_docs`, indicando la versione usata e quella restituita. Per progettare o confrontare un'interfaccia usa Figma con testi e componenti modificabili. Per artwork richiesti usa imagegen dopo il controllo delle tavole già disponibili e del canone. Consulta Sentry soltanto con accesso autorizzato in lettura a errori già registrati. Non attivare raccolta dati, nuovi costi o invio di profili. Riporta separatamente disponibilità dello strumento, connessione, autenticazione e risultato effettivo.
