# Rinascita · verifica online di Oculum normale

La candidata resta sospesa finché `releaseHold` è attivo in [STATO-RINASCITA.json](STATO-RINASCITA.json). Il gate legge sia il commit compilato sia il ramo principale attuale. Azzerare il blocco da solo non certifica la versione.

## Controlli automatici

1. **Build distribution** esegue analisi, quattro parti della suite e creazione degli artifact. Estrae i due ZIP Windows, avvia normale e Test con directory temporanee distinte, controlla il profilo atteso, il primo frame, la modalità offline e gli errori Flutter. Verifica la firma dell’APK e l’identità dell’app con il certificato già fissato. Queste prove non coprono l’installazione sul telefono né il caricamento di una campagna storica.
2. **Independent release review** controlla CodeRabbit sul commit esatto. Nel caso di merge o squash che genera un nuovo SHA, ammette la revisione della testa della PR effettivamente unita solo se gli alberi Git coincidono. Una revisione fallita, saltata o con rilievi aperti blocca la pubblicazione.
3. **Oculum Release QA** esegue le regressioni mirate, verifica i log delle suite e lancia Playwright su tre dimensioni dello schermo con backend disabilitato. Per le modifiche online esegue anche i test live con credenziali dedicate allo staging. Un controllo mancante, saltato o fallito non vale come prova. La ricevuta include gli hash GitHub degli artifact, il commit, le run, le catture e i log offline. Il log live resta sul runner temporaneo.
4. **Download, Pages e macOS** controllano nuovamente origine, SHA, job, ricevute e blocchi prima della pubblicazione, anche su avvio manuale. Un nuovo tentativo o artifact diverso invalida la corrispondente prova online. Le PR non attivano i publisher.

La voce `online-three-clients` in `requiredEvidence` richiede tre sessioni UI distinte. Per una versione che modifica esclusivamente asset, documentazione, design o test, la si può omettere indicando `previousPublishedRunId` della precedente distribuzione pubblica. Il gate verifica il tag pubblicato, il workflow di origine e il confronto con la candidata. Senza una base accertata, con un confronto incompleto o modifiche ad altri percorsi, richiede il collaudo online.

## Preparazione dello staging

Usare una postazione di collaudo autorizzata, un checkout pulito dello SHA compilato senza override locali, GitHub CLI in sola lettura, Flutter, Python 3.11+, Node 22 e Playwright con Chromium. Utilizzare esclusivamente dati sintetici e un progetto di staging già autorizzato con le migrazioni dell’app. La procedura non crea progetti, chiavi o abbonamenti. I comandi live generano eventi e account sintetici sullo staging. Non eseguirli contro il database di produzione.

| Nome | Dove predisporlo | Contenuto |
|---|---|---|
| `OCULUM_QA_STAGING_URL` | Postazione e variabile GitHub Actions | URL HTTPS del progetto di staging, senza percorso. Il codice rifiuta il progetto di produzione. |
| `OCULUM_QA_STAGING_PUBLISHABLE_KEY` | Postazione e secret GitHub Actions | Chiave pubblicabile dello staging. Le chiavi amministrative vengono rifiutate. |
| `OCULUM_QA_VERIFY_KEY` | Postazione e variabile GitHub Actions | Chiave pubblica Ed25519 della postazione in DER SPKI, codificata in Base64. |
| `OCULUM_QA_SIGNING_KEY_FILE` | Solo postazione | Percorso del file PEM Ed25519 privato, esterno al repository, accessibile soltanto all’operatore autorizzato. |
| `OCULUM_QA_ONLINE_RECEIPT` | Variabile GitHub Actions, o ambiente locale per rieseguire la verifica | Contenuto integrale del file firmato prodotto dal raccoglitore. |

Conservare il controllo della chiave privata separato dalle autorizzazioni di pubblicazione. Non riportare credenziali nei sorgenti, nei verbali o nei messaggi. Se mancano queste configurazioni la verifica resta bloccata. Non sostituirle con quelle dell’app in produzione.

## Raccolta delle misure

Esempio PowerShell nella radice di Oculum, indicando l’ID di una vera run riuscita di **Build distribution** su `main`. Il percorso di destinazione deve essere nuovo e sotto `build/`.

```powershell
$candidateSha = git rev-parse HEAD
$candidateRun = Read-Host 'ID della build di main da collaudare'
python -B scripts/oculum_release_gate.py staging-config
if ($LASTEXITCODE -ne 0) { throw 'Staging non disponibile' }
python -B scripts/oculum_release_gate.py record-online --source-run-id $candidateRun --sha $candidateSha --evidence-dir "build/qa-online-$candidateRun"
```

Il comando verifica SDK, configurazione, sorgenti e chiave. Compila il Web in un profilo isolato e serve la nuova build sul solo indirizzo di loopback. Il raccoglitore apre tre processi Chromium con profili temporanei, disabilita i service worker e limita le connessioni dell’app al server locale e allo staging.

1. Nelle tre finestre entrare con tre account di prova distinti nella stessa stanza. Il Master approva gli altri due e assegna il ruolo Co-Master a uno di loro. Interagire con ogni finestra.
2. Il Master condivide la turnistica. Verificare su entrambe le altre finestre l’ordine visibile e attendere la conferma di ricezione nel terminale.
3. Ricaricare la finestra Player e rientrare nella stessa stanza con lo stesso account. Dopo la conferma della nuova sessione, il Master condivide un nuovo turno. Usare **Aiuta compagno** per inviare un bonus al prossimo tiro a una scheda controllata da un’altra finestra.
4. Controllare anche in UI Vita, costi, log, esito dell’aiuto e assenza di duplicati. Registrare eventuali difetti e mantenere il blocco se mancano le prove richieste dal [capitolato](CAPITOLATO-RINASCITA.md).

Il raccoglitore associa gli eventi confermati dal server alle letture dei destinatari, confronta ruoli, account e sessioni e verifica che il Player abbia cambiato sessione. Per l’aiuto richiede un bonus numerico tra schede diverse, la lettura del destinatario, la sua conferma `combat_ack` in fase `help` e la ricezione della conferma dal mittente. Confronta richiesta, scontro e tag delle due schede tramite HMAC temporaneo. Esclude ricevute di ricompense, spese di turno e letture di soli spettatori.

Firma soltanto misure compatibili con le tre finestre, due turni distinti e un aiuto confermato. Dopo 30 minuti senza misure sufficienti termina senza certificare la prova. Il file `online-receipt.json` contiene identificatori pseudonimizzati per la singola prova, il vincolo a SHA, run, tentativo, staging e artifact, e la firma. I dati dei giocatori, le credenziali e il contenuto degli eventi restano esclusi.

Un operatore autorizzato può rendere disponibile la ricevuta nella variabile dedicata e rieseguire la verifica. La verifica locale legge lo stesso documento e non pubblica nulla.

```powershell
$env:OCULUM_QA_ONLINE_RECEIPT = Get-Content -Raw -LiteralPath "build/qa-online-$candidateRun/online-receipt.json"
python -B scripts/oculum_release_gate.py publication --source-run-id $candidateRun --sha $candidateSha
```

La firma autentica la postazione e le osservazioni raccolte. Restano separati la verifica visiva e delle regole, le prove di autorizzazione, le prove su telefono fisico, l’installazione e i download anonimi. Tre processi sullo stesso PC usano connessioni distinte e possono condividere la stessa rete fisica.
