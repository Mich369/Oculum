# Rinascita · Registro delle verifiche

## 12 dicembre 2026 · Oculum normale

La base applicativa è `1c7a8683`. La pubblicazione è sospesa. Per ogni nuova candidata ricollegare i risultati al suo SHA completo, alla run e agli hash dei pacchetti. Lo [stato](STATO-RINASCITA.json) conserva i rinvii su lotti, nomi e contenuto. Le prove locali qui sotto non sbloccano Actions. I log diagnostici e le catture dei profili di prova restano fuori da Git in `build/development-studio-20261212/`.

### Correzioni e controlli indipendenti

| Percorso e impatto | Riproduzione e causa accertata | Correzione e verifica |
|---|---|---|
| R03, identità del personaggio, alto | Nel Rito passare da mostro a PG lasciava origine del Monster Book e approvazioni del mostro. Una delle tre nuove prove falliva. | `701bac63` rimuove i metadati incompatibili preservando ID della scheda e personalizzazioni. 33 prove superate con creazione e progressione. |
| R08, aiuto tardivo, alto | Riavviare la stessa Fight e consegnare una cura della precedente aggiungeva ancora 7 Vita. Il percorso generico saltava il controllo della Fight. Anche Postea riutilizzava una chiave a parità di turno. | `701bac63` verifica le identità di origine e destinazione prima di applicare effetti e consumi. Postea distingue gli scontri. 107 prove mirate superate nel primo giro. |
| R08, ordine di consegna, alto | CodeRabbit ha segnalato una cura in anticipo sui token. Consegna prima della turnistica, poi aggiornamento del Master. Il solo invio diretto poteva andare perduto. Verificato anche il trattamento con Medicina. | `87e1d38b` conserva la richiesta con lo stesso ID per un massimo di 6 tentativi entro 45 secondi. Controlla sessione, destinatario della conferma e stato della Fight. Prove su ricezione, duplicati, conferma estranea e tiro di Medicina con trasporto simulato. |
| R08, cure a Fight conclusa, alto | La seconda revisione CodeRabbit ha rilevato che i token rimasti associavano la nuova cura allo scontro finito. Entrambe le nuove prove fallivano. | Niente associazione allo scontro finito per le nuove cure. Quelle tardive che portano ancora l'identità di quello scontro vengono scartate, anche se compare solo il mittente. 31 prove superate nella ripetizione mirata. |
| R08, reinvio dopo la Fight, alto | Tra due aggiornamenti della stessa iniziativa conclusa il client riassegnava l'identità della vecchia Fight a una nuova cura. MCP ha riportato 29 successi e un errore, confermato con Flutter. | Esclusa la riassegnazione solo se la Fight è sempre la stessa e conclusa. Provati aggiornamento singolo, elenco incontri e interruzione del reinvio al riavvio. 27 prove superate, incluse due su Medicina. |
| R08 e R09, etichette, visivo | Nel browser con un solo partecipante compariva «1 partecipanti». A mappa caricata erano visibili due pulsanti identici «Incolla token». | `87e1d38b` sceglie il singolare e un solo comando contestuale per mappa o token. Confermato nelle schermate desktop di Fight e VTT. Le due condizioni fanno parte del [percorso Web](../../scripts/qa_oculum_browser.cjs). |

Non sommare gli esiti delle suite sovrapposte. Un giro esteso ha avuto 111 successi e 5 errori durante la ricostruzione concorrente del manifest degli asset. I cinque casi su Bunnys, ghiaccio e Resilienza sono tutti passati nel gruppo di 31 con il bundle pronto. Tenere separata la produzione degli asset dai test che li leggono.

### Strumenti e prove

- **Oculum Development Studio**. Plugin locale 1.0.1 attivo nel progetto. Nove skill rilevate e validate, 23 prove Python del runner. Controllati i nove comandi, le fonti, 141 associazioni grafiche, sei mappe e nove riferimenti alle migrazioni. Esecuzioni del plugin su `701bac63` con 12 prove di bilanciamento, 65 di multiplayer simulato e 3 del Rito. Il creatore di plugin non era disponibile. Usati il formato del marketplace locale e Skill Creator. Conservate le impostazioni globali.
- **Dart e Flutter**. La radice MCP è quella del progetto normale. Due richieste di analisi dall'host hanno raggiunto il timeout. Il server MCP dell’SDK ha restituito zero errori sui due test di regressione. Un primo comando di test è stato interrotto prima della raccolta dell'esito. Il riavvio a caldo richiede una sessione debug connessa.
- **CodeRabbit e GitHub**. Verificato l'accesso della CLI dopo l'autenticazione. Revisioni sui commit applicativi, senza crediti extra. Confrontare anche il controllo dell'app GitHub e le conversazioni ancora aperte. La CLI da sola non certifica la PR. Il protocollo è in [Studio](STUDIO.md).
- **Playwright MCP**. Profilo Web locale temporaneo, traffico esterno bloccato. Provati Player, Rito, avanti e indietro, salto alla scheda, inventario, mercato con cinque offerte a pagamento disabilitate e baratto disabilitato. Provati Master, Fight Creator, scelta del partecipante, allenamento non letale e preparazione. Dal cambio pagina aperta Mappa, elenco di sei mappe, Discarica solare di Postea e posa del token fino al comando di rimozione. Controllate anche le finestre 390, 320 × 680 e 844 × 390. Una finestra stretta non dimostra l'esecuzione su telefono.
- **Context7 e Figma**. Consultate le API Playwright per isolamento, richieste e schermate. La versione puntuale 1.66.0 non risultava indicizzata. La [tavola modificabile](https://www.figma.com/design/8VnQaHDQbmqWxLIdi2c9dE?node-id=2-12) organizza quattro percorsi su tre larghezze con 25 testi modificabili. Verificata la struttura. Conservate le immagini approvate.
- **Supabase**. Solo lettura di stato, avvisi, metadati delle policy e conteggi. Unico progetto disponibile in produzione. Lo stato era sano. I log delle 24 ore restituivano nove voci Postgres e nessuna voce Realtime. Questo campione non basta a escludere errori. Nessun aggiornamento dello schema o dei profili.
- **Sentry**. Accesso a progetto ed eventi storici non disponibile. Nessun SDK aggiunto, nuova telemetria o piano a pagamento. Con un accesso autorizzato in sola lettura verificare gli incidenti per versione, frequenza e primo stack applicativo, senza riportare payload privati.

### Verifica della base intermedia `5c8b52bd`

Il terzo giro CodeRabbit ha riesaminato nove sorgenti senza nuove segnalazioni dopo le correzioni dei due problemi in `lib/src/main/oculum_online_attacks.dart` (cura dopo lo scontro, major, e reinvio Postea, minor). Il dubbio sul trattamento dei parassiti è coperto dalle prove Medicina. Analisi Dart senza avvisi su nove sorgenti e due test.

Playwright ha eseguito 18 controlli su profili temporanei, 8 a 1440 × 900 e 5 per ciascuna delle dimensioni 768 × 1024 e 390 × 844. Riusciti il primo log, il Rito, l'inventario, il mercato senza fondi, la preparazione e l'avvio di un allenamento privato e il token sulla mappa. Il runner blocca anche i GET per identità Google, catalogo di aggiornamento e font Noto esterni. In precedenza questi blocchi intenzionali causavano tre errori del controllo runtime. Quattro test Node verificano il filtro limitato agli URL previsti. Il validatore locale ha accettato il report e le 14 schermate. In una sessione Playwright MCP separata sulla stessa Web ho tirato VC e CM, applicato 3 danni fisici e curato 3 Vita. La scheda ha mostrato 18/18, 15/18 e di nuovo 18/18.

La revisione visiva ha però rilevato che su Classic Oculum il selettore dei permessi dei token aveva 648 pixel interni tutti color rame. In 46 punti l'accento del tema sostituiva il colore del cursore già calcolato per il contrasto. Rimossa la sostituzione. Questa candidata intermedia è esclusa dalla distribuzione e le prove visive vanno ripetute sulla successiva.

Con 500 Obser nel solo profilo sintetico, l'acquisto del Polline dei Riflessi a 17 ha portato il saldo a 483, l'inventario da zero a un esemplare e il baratto da disabilitato ad attivo. Catture locali `mcp-purchase.png`, `mcp-bought.png` e `mcp-balance.png`. Rimangono da provare la vendita e lo scambio con un altro giocatore.

### Controlli aggiunti dopo la verifica visiva

La correzione `48bd7eb5` conserva la personalizzazione del tema ed eredita il contrasto da SwitchTheme. Il [test dei permessi](../../test/oculum_vtt_switch_contrast_test.dart) ha superato i due tocchi e la lettura dei pixel dipinti sul cursore e sulla pista, con contrasto almeno 3 a 1. La prima compilazione nativa è stata scartata dal controllo di integrità quando sono cambiati i sorgenti. I runtime intermedi non costituiscono una consegna.

Il controllo del [gate](../../scripts/oculum_release_gate.py) ha rilevato due falsi esiti favorevoli. Ora un passo obbligatorio saltato blocca la pubblicazione su tutte le piattaforme e un semplice commento non annulla una richiesta di modifiche pendente. Sono richiesti i 14 PNG dei percorsi effettivi. Prove locali con API simulate, 31 test del gate, 25 del publisher, 16 del differenziale Android e 4 di isolamento Node superati. Il test di pubblicazione PowerShell è passato in PowerShell 7. La versione 5.1 ha superato il controllo sintattico, ma l'esecuzione dello script era bloccata dalla policy locale. Nessuna modifica alla policy. Mancano ancora le prove di pubblicazione reali sul ramo principale.

ImageGen ha prodotto una proposta per le Nuvole rocciose in quiete, vista dall'alto con due forzieri. WebP 1536 × 1024 senza perdita, SHA-256 `b19cc0b1a8a9fdf9a77de25e03ab1a058a03b132a3d0a0611678c40678d4ab56`. Confrontati i pixel decodificati con il PNG originale. La proposta non è ancora approvata. Tempesta e danno periodico restano da realizzare.

### Candidata applicativa `2d0bdae19d46c5ab6e58d4faeaf77fdccdc772ca`

Le due edizioni Windows hanno mostrato il primo fotogramma in profili temporanei differenti. Al primo tentativo la copia di Test era incompleta. La ripetizione dopo la copia ha verificato entrambi i profili in `build/native-app-smoke-20261212-085148305/NATIVE-BOOTSTRAP-VERIFIED.json`. Le verifiche di archivio e di firma sono separate.

Il primo tentativo Web ha superato i controlli tablet e telefono ma è scaduto sul desktop. Nel secondo sono apparsi il token e la griglia prima della tavola. Mancava il log sul tablet al momento della verifica. Il Rito era già visibile. Il codice consente l'avvio dopo un errore o un timeout del log, ma non abbiamo isolato quale evento lo abbia provocato. Il runner ora verifica i pixel della Discarica solare di Postea prima di salvare la schermata. Sul terzo tentativo sono passati tutti i 18 controlli e sono state lette le 14 immagini. I pixel della pista e del cursore danno un rapporto di contrasto passato da 1 a 5,78. Il fotogramma della mappa coincide con la cattura precedente completa. Nel mercato offline la freccia U+2192 nella raccomandazione dell'Arco di Piume di Arpia appare come un riquadro. Conservare il riscontro anche dopo il superamento dei controlli automatici.

La [prima CI](https://github.com/Mich369/Oculum/actions/runs/48946049911) ha segnalato otto errori nelle fixture Python su Windows. La radice temporanea ora viene risolta come quella del progetto prima di confrontare i discendenti. La [prova successiva](https://github.com/Mich369/Oculum/actions/runs/48947051599) riguarda il commit `482cf145`. Nel primo shard di Flutter della prima CI sono passati 872 test e ne è fallito uno, con 38 Vita sottratte a fronte delle 40 attese nel fuoco amico. Il preflight non avvia la pubblicazione.

### Revisione di Studio e dei publisher

CodeRabbit ha indicato 19 problemi sugli strumenti, sei maggiori e tredici minori. Verifiche e correzioni sono raggruppate per componente.

- Il runner distingue il commit del checkout dalle prove locali, conta gli errori successivi alla fine di un test, controlla il percorso di uscita prima di avviare i comandi e rifiuta numeri di mappa parziali. Conserva le prove incomplete del browser. Il configuratore serializza gli aggiornamenti e protegge le tabelle TOML preesistenti. Il riferimento allo stato usa un collegamento relativo.
- In fase di ripetizione il sigillo usa i nomi degli artifact dei singoli produttori. La ricerca della QA richiede la stessa build e lo stesso commit. L'ulteriore dubbio sulla cronologia delle ripetizioni resta da confermare in Actions. La simulazione locale usa la cronologia completa e l'ultimo tentativo per ciascun job.
- Il publisher segue la run restituita dal comando di avvio e può riprendere la stessa build con `-SourceRunId`. Ricontrolla il blocco prima della promozione, gestisce l'ID vuoto e controlla i cambiamenti durante il trasferimento. Corrette le prove che confondevano un errore di simulazione o un ramo escluso con un esito valido.
- La lettura della versione nel browser ha una scadenza anche durante la ricezione del corpo. L'errore di chiusura del browser viene aggiunto al report. Le osservazioni online sono associate alla stanza e alla generazione della sessione all'inizio della richiesta. Una risposta precedente alla riconnessione non dimostra la consegna alla nuova sessione.

Controllate le API di [Playwright](https://playwright.dev/docs/api/class-request) e [AbortSignal.timeout](https://developer.mozilla.org/en-US/docs/Web/API/AbortSignal/timeout_static). Ultimo giro locale degli strumenti con 35 test del gate, 28 del publisher, 16 del differenziale Android, 31 del plugin e 7 Node superati. Sono passati anche 18 scenari simulati del publisher PowerShell 7. Le chiamate di pubblicazione sono simulate. Il plugin locale 1.0.2 risulta installato e attivo nel progetto con 24 file identici in cache. Verificata la rimozione della sola abilitazione globale duplicata aggiunta dalla CLI.

### Riscontri successivi del 12 dicembre

- La seconda CI ha superato il job di analisi su Windows. Nel test del fuoco amico il personaggio conservava tre punti Fortuna spendibili anche con il valore caratteristica impostato a -1000. Il risultato poteva dipendere da un dado. La prova ora azzera e verifica la riserva prima del colpo. L'atteso resta 40. Superati 20 test mirati locali, senza cambiare la regola in gioco.
- L'alchimista della candidata addebitava 43 Obser ma ne registrava 53 per la prima Dust. La prova in `review/dust-paid-red.log` ha riprodotto il problema. Il prezzo viene ricalcolato dopo l'incremento del contatore. Il log deve usare la stessa cifra sottratta al saldo.
- Controllo indipendente della pubblicazione. Due log contenenti lo stesso test generico passavano anche al posto di due gruppi diversi. Il gate ora controlla i file delle suite, gli eventi di inizio e fine di ogni prova e il nome della prova visiva del cursore. Richiede sei suite funzionali e sette di sicurezza, oltre alle quattro di staging quando previste. Un altro controllo ha riprodotto l'aggiornamento della QA durante la creazione o il caricamento di una versione. Il publisher verifica di nuovo la candidata prima di ogni scrittura, inclusi i singoli file del tag. Le prove usano servizi simulati.
- L'APK locale di `2d0bdae1` ha codice 100385 e certificato corrispondente a quello fissato nel progetto. La ricevuta è `build/Oculum-App-20261212-Studio-2d0bdae1-ANDROID-SIGNATURE.json`. La verifica della firma non dimostra l'avvio su Android.
- L'anteprima locale delle Nuvole rocciose in `build/development-studio-20261212/nuvole-rocciose.html` ha superato in Playwright il passaggio da quiete a tempesta, pausa, griglia, apertura di due forzieri e controllo a 390 px. Proposta visiva separata dal gioco. Nessuna modifica alle campagne o al calcolo dei danni.

La [seconda CI](https://github.com/Mich369/Oculum/actions/runs/48947051599) su `482cf145` ha completato analisi e quattro gruppi Flutter con 873, 842, 765 e 733 prove superate. Totale di 3.213 superate e 6 saltate nel secondo gruppo. Questa esecuzione precede le correzioni della fixture Fortuna, del mercato e del controllo dei log. Nessun artifact di distribuzione è atteso dal ramo di preflight.

Ripetizione locale dopo la revisione indipendente del blocco di pubblicazione. Superati 38 test del gate, 30 del publisher, 16 del differenziale Android, 31 del plugin e 7 Node. Verificata anche l'integrità delle 14 catture Web di `2d0bdae1`. I test dei servizi GitHub sono simulati. I risultati precedenti dello stesso gruppo non si sommano.

La ricevuta `build/Oculum-App-20261212-Studio-2d0bdae1-PACKAGES-VERIFIED.json` conferma dimensioni e SHA-256 dei 12.751 file, corrispondenza dei 6.371 membri per ciascuno ZIP al rispettivo runtime e registro cumulativo in entrambi i runtime e nell'APK. Questa copia locale conserva il problema della ricevuta Dust e del simbolo nelle raccomandazioni.

### Mercato e offerte importate

Il server ufficiale Dart e Flutter MCP 1.2.2 ha ripetuto analisi e prove di tutorial e aiuti sulla base applicativa di Studio. Nessun errore di analisi e 30 prove superate in `review/mcp-verified.log` dopo la correzione delle cure successive alla Fight. Non risulta una sessione di debug connessa a DTD. Le build di prova vengono ricompilate.

Su [d8ff23ef](https://github.com/Mich369/Oculum/commit/d8ff23ef0e38eb911efa212c10f5811075e436b0) il prezzo della Dust viene letto una volta per acquisto. L'asserzione verifica la cifra in ciascuna delle tre ricevute e il saldo complessivo dopo un quarto clic non valido. La raccomandazione e il pulsante dell'alchimista usano testo leggibile senza la freccia mancante offline. Passate 38 prove mirate e analisi di 18 file. La [CI intermedia](https://github.com/Mich369/Oculum/actions/runs/48954377704) e la build Web si riferiscono a quel commit.

La revisione indipendente ha poi individuato una particolarità dello stock personalizzato. Con Volontà a 4 e Oculum a zero un'offerta con Volontà +2 e una voce extra Fortuna +3 indicava Oculum +3. Riproduzione in `review/mixed-bonuses-red.log`. Il suggerimento ora considera soltanto le chiavi usate nel calcolo del bisogno e preserva l'offerta originale. La protezione del confezionamento ha fermato la candidata nativa intermedia `d8ff23ef` al cambio dei sorgenti. Nessuna certificazione né assegnazione del numero Android per il tentativo interrotto.

### Ventus, Dardi e distribuzione Windows normale

La CI del ramo di verifica per d8ff23ef, run 48954377704, riporta 3.214 test superati e 6 saltati nei quattro gruppi Flutter. Questa prova precede Ventus. Studio 1.0.3 è stato installato localmente e controllato sui 24 file della ricevuta. Restano separati la verifica del ramo e il rilascio.

Nel primo giro locale 41 prove riuscite e 2 errori. Bagnato è uno stato neutrale. Acqua ora rallenta e Nuvola applica Vista appannata. Un pacchetto di test dichiarava un contrattacco critico privo di difesa precedente e veniva correttamente respinto. La regressione richiede il rifiuto e poi un attacco valido con 20 naturale. Il secondo giro mirato è passato 16/16. La revisione indipendente ha individuato la perdita dei limiti di maestria nella conversione Skill/Art e il rischio di addebitare due azioni. La terza serie è passata 17/17 dopo aver vincolato il quinto nucleo alla distruzione dei primi quattro. Include la spesa di 4 Oculum, il bonus +6, una sola Azione, la soglia 19, la difesa da 100 a 25 e il danno normale ai nuclei. I pacchetti online sono simulati.

Il giocatore ha ritirato Oculum Test dalle nuove distribuzioni. Rimangono le prove in profili isolati. Windows normale conserva EXE, runtime e ZIP. Il gate richiede le prove Windows normale, Android e tre client indipendenti. Le verifiche locali di layout e pubblicazione, anche negative, non attestano un download anonimo. Il canale vocale R16 è separato dalla candidata di gioco.

### Revisione della candidata 28e53079

Windows normale è arrivato al primo fotogramma offline su una cartella vuota con zero errori di framework. Verificati 6.380 file, i 6.372 membri dello ZIP e il certificato stabile dell’APK 100386. Non risultano pacchetti Test. L’analisi nella run 48960008169 ha segnalato una direttiva inutilizzata e un blocco senza parentesi graffe. Correzione in 9e339264. Le verifiche di una candidata non certificano la successiva.

CodeRabbit ha indicato quattro casi minori. Il primo tentativo nella copia ridotta non aveva gli asset del banco di prova. Dopo aver fornito manifest, tema e icona, le prove precedenti alla correzione hanno registrato 5 successi e 4 errori. Cura rapida dopo un turno svolto, squadra dell’evocazione, modifica del nome con lato rifiutato e deduplicazione dello stesso Ventus sono ora coperti. Le stesse prove sono passate 9/9 dopo la correzione. L’ipotesi di una variante automatica di Ventus non si applica al catalogo, che esclude i mostri con tecniche canoniche. Le soglie delle tecniche originali restano invariate.

### R16 · Salotto locale

Il prototipo in tools/oculum_calls usa HTTP e segnalazione WebSocket sul solo indirizzo di loopback e canali multimediali WebRTC. Cinque prove del server superate, incluse ammissione, separazione DM e gruppi, segnali, rifiuto di origini estranee e disconnessioni. Playwright ha usato tre contesti Chromium sullo stesso PC con dispositivi virtuali. Corrette la perdita del foglio di stile nella finestra separata e la sovrapposizione dello squillo al comando Invia. Giro finale 11/11 con 14 catture. Confermati audio remoto, video bidirezionale, scelta del partecipante, griglia, ingrandimento, distacco e rientro, chiusura delle tracce, rifiuto e chiamata privata. L’EXE separato in modalità senza browser ha servito i quattro file con esito HTTP 200 e si è chiuso con codice 0.

È un banco locale esterno al gioco. Manca l’integrazione con Amici e gli account. Restano da verificare la moderazione e la persistenza dei gruppi, la connettività tra reti indipendenti e i dispositivi fisici. Nessun servizio multimediale attivato in produzione.

### Sicurezza e prove aperte

L'analisi dei metadati ha individuato vincoli per proprietario nei dati cloud, appartenenza nelle stanze e controlli su mittente, moderazione e destinatario negli eventi. Prima del rilascio verificare in staging il comportamento dei profili ospite, le eccezioni per le rimozioni e le autorizzazioni minime delle funzioni. Gli avvisi richiedono riscontro prima di cambiare regole.

- Dieci tabelle con avvisi sugli [accessi anonimi](https://supabase.com/docs/guides/database/database-advisors?queryGroups=lint&lint=0012_auth_allow_anonymous_sign_ins). Gli ospiti autenticati vanno distinti dai visitatori senza sessione.
- Quattro [funzioni con privilegi del proprietario](https://supabase.com/docs/guides/database/database-linter?lint=0029_authenticated_security_definer_function_executable) eseguibili dal ruolo autenticato. Controllare i vincoli effettivi per utente e stanza.
- [Policy permissive multiple](https://supabase.com/docs/guides/database/database-linter?lint=0006_multiple_permissive_policies) sugli eventi. Verificare equivalenza dei permessi e costo delle letture prima di proporre modifiche.
- [Controllo password compromesse](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection) disattivato. Nessun cambio di piano.

Restano da verificare un intero scambio di danni e difese fra client, il dispositivo Android installato e la [prova online autorizzata](VERIFICA-ONLINE.md) con Master e due giocatori reali, identità e connessioni distinte. Per quest'ultima mancano un ambiente di prova autorizzato e le attestazioni necessarie. Le prove simulate non la sostituiscono. La verifica anonima dei download avviene solo dopo una pubblicazione autorizzata.
