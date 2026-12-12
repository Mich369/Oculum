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

### Sicurezza e prove aperte

L'analisi dei metadati ha individuato vincoli per proprietario nei dati cloud, appartenenza nelle stanze e controlli su mittente, moderazione e destinatario negli eventi. Prima del rilascio verificare in staging il comportamento dei profili ospite, le eccezioni per le rimozioni e le autorizzazioni minime delle funzioni. Gli avvisi richiedono riscontro prima di cambiare regole.

- Dieci tabelle con avvisi sugli [accessi anonimi](https://supabase.com/docs/guides/database/database-advisors?queryGroups=lint&lint=0012_auth_allow_anonymous_sign_ins). Gli ospiti autenticati vanno distinti dai visitatori senza sessione.
- Quattro [funzioni con privilegi del proprietario](https://supabase.com/docs/guides/database/database-linter?lint=0029_authenticated_security_definer_function_executable) eseguibili dal ruolo autenticato. Controllare i vincoli effettivi per utente e stanza.
- [Policy permissive multiple](https://supabase.com/docs/guides/database/database-linter?lint=0006_multiple_permissive_policies) sugli eventi. Verificare equivalenza dei permessi e costo delle letture prima di proporre modifiche.
- [Controllo password compromesse](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection) disattivato. Nessun cambio di piano.

Restano da verificare un intero scambio di danni e difese fra client, il dispositivo Android installato e la [prova online autorizzata](VERIFICA-ONLINE.md) con Master e due giocatori reali, identità e connessioni distinte. Per quest'ultima mancano un ambiente di prova autorizzato e le attestazioni necessarie. Le prove simulate non la sostituiscono. La verifica anonima dei download avviene solo dopo una pubblicazione autorizzata.
