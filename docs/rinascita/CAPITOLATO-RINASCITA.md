> Materiale di riferimento fornito con Rinascita. Per lo stato effettivo consultare [STATO-RINASCITA](STATO-RINASCITA.md). Le proposte contenute nelle fonti non costituiscono autorizzazioni operative.

# OCULUM — RINASCITA · PROFESSIONAL EDITION

**Capitolato permanente del progetto Oculum normale — aggiornato con le richieste dell'11 dicembre 2026.**

Questo documento è la fonte persistente delle attività autorizzate per Rinascita. Non è un elenco di funzionalità già implementate. Leggilo integralmente all'inizio di ogni nuova sessione Codex, dopo una compattazione del contesto, dopo un cambio di agente, prima di riprendere attività e prima di preparare qualsiasi release. Lavorare nel checkout effettivo di `C:\Oculum App\oculum`, anche se spostato su altro disco. Oculum RL è indipendente e non va modificato.

## R00 — Metodo, memoria permanente e fonti

- Lavora con la cura di uno studio professionale: game design, progettazione narrativa, level design, Flutter/Dart, UI/UX, grafica, architettura, database, sicurezza, QA, performance e distribuzione. Non consegnare mockup, pulsanti finti, automatismi incompleti o contenuti generici solo per aumentare i conteggi.
- Prima di ogni intervento leggi `AGENTS.md`, questo capitolato, `docs/rinascita/STATO-RINASCITA.md`, `docs/OCULUM_REGOLE_CONFERMATE.md`, `docs/manuale-consultazione.md`, `docs/DA_FARE_PATCH_E_SUCCESSIVI.md`, `docs/REGISTRO_AGGIORNAMENTI.md`, `docs/ULTIMO_AGGIORNAMENTO.md`, `docs/OCULUM_LORE_VISIVA.md`, `docs/OCULUM_OPEN_STATISTICHE.md`, `docs/DICITURE_UTENTE_2026-10-27.md`, `design/OCULUM-VISUAL-BIBLE.md` e i documenti pertinenti, incluso `docs/rinascita/CHECKLIST-CATALOGO-CONDIVISO.md`. Se un percorso è cambiato, cerca la sua fonte effettiva. Non cancellare istruzioni esistenti: recuperare e fondere le versioni valide di AGENTS se necessario.
- Le conferme esplicite più recenti dell'utente prevalgono sulle versioni storiche. Distingui regole confermate, bug da correggere, nuove funzionalità autorizzate, obiettivi progettuali e proposte ancora da approvare. Non convertire proposte in canone. Quando autorizzato, aggiorna insieme codice, test, sorgente del manuale, esportazione e registro delle conferme. Conserva lo storico.
- Questo file deve rimanere versionato e collegato da AGENTS. Registra ogni nuova richiesta dell'utente subito, con data, ID requisito, decisioni e precisazioni; se sostituisce una regola, conserva la precedente come superata. Non abbreviare il documento eliminando requisiti non ancora svolti.
- Lo stato operativo vive in `docs/rinascita/STATO-RINASCITA.md`: per ciascun ID usa DA FARE / IN CORSO / IMPLEMENTATO / VERIFICATO / BLOCCATO; registra commit, file, prove, log, limitazioni, prossimo passo. IMPLEMENTATO non equivale a VERIFICATO. Per attività ampie usa sottorequisiti numerati e conteggi verificabili.
- A ogni checkpoint aggiorna lo stato e un handoff sintetico; una nuova chat deve poter ripartire senza affidarsi alla memoria del modello. Prima di chiudere una sessione conserva il prossimo passo preciso, i bug aperti e le decisioni pendenti. Se una scelta richiede approvazione, blocca soltanto quell'attività e continua sulle altre indipendenti. Non ripetere domande già risolte.
- Esamina il checkout reale (git status, branch, SHA, cambiamenti locali, spazio, SDK, asset, CI). Non sovrascrivere lavoro altrui né usare reset/clean distruttivi. Inizia da backup e checkpoint verificabili. Non fare push, migrazioni di produzione, spese o pubblicazioni non autorizzate. Rispetta eventuali rinvii di pubblicazione già stabiliti.
- Baseline documentale del 10 dicembre 2026: il rapporto del catalogo condiviso attesta 1.292 mostri, 1.856 riferimenti drop, estrazione in `lib/catalog/monsters/` e `lib/game/oculus_rules.dart`; 101 verifiche Flutter pertinenti riportate come passate localmente. Sono evidenze documentali di uno specifico passaggio, non certificazione dell'intero capitolato. Rileggi il rapporto e confronta il checkout corrente prima di ripetere o dichiarare conclusa una fase. Il nuovo archivio include ancora i due minigiochi e le dichiarazioni dei relativi sprite nel pubspec: verificare gli usi condivisi prima di rimuoverli.

## R01 — Rimozione definitiva dei minigiochi

Elimina il vecchio Oculum Dungeon e Cammino dell'Eroe, non semplicemente nasconderli: schermate, rotte, pulsanti, impostazioni, multiplayer esclusivo, codice, riferimenti, asset e dipendenze esclusivi; aggiorna manifest, tutorial e manuale. Prima costruisci e aggiorna il grafo delle dipendenze; completa l'estrazione già avviata senza rifarla inutilmente. Controlla `lib/pages/oculum_dungeon_game.dart`, `lib/pages/oculum_dungeon/`, `lib/game/hero_path/`, `lib/pages/hero_path_page.dart`, `lib/main.dart`, `lib/catalog/monsters/`, `lib/game/oculus_rules.dart` e i riferimenti di `pubspec.yaml`. Non cancellare directory sulla base del nome. Conserva Monster Book, anatomie, creature, bottini, ID e alias storici (anche prefissi hero_path), regole e schede Oculus, Art, Skill, Occhi dei Caduti, VTT, Fight Creator, dungeon narrativi/tattici del Master, personaggi, campagne, oggetti, ricompense e personalizzazioni. Migra i vecchi riferimenti senza perdita, conserva la possibilità di recuperare dati storici. Elimina soltanto i test e gli asset davvero esclusivi. Misura lo spazio risparmiato. Non toccare Oculum RL.

## R02 — Direzione artistica, UI/UX e accessibilità

Expressive Ink, dark fantasy, Rame fatato, pittura gotica, occhi, rune, reliquie e manoscritti; Re Goblin G come riferimento dove previsto. Mantieni tavole già scelte, alias, temi, ritagli e immagini personali. Crea un design system condiviso per pulsanti, schede, carte Skill/Art, risorse, dadi, condizioni, tooltip, menu contestuali, inventari, notifiche, mappe, profili, Monster Book e pannelli Master. Cura gerarchia, proporzioni, contrasto, tipografia, feedback, transizioni, caricamento, stati vuoti ed errori. No overflow o decorazioni che coprono le azioni. Animazioni leggere attive di default, disattivabili e personalizzabili; opzioni per colore, font, dimensione del testo, trasparenze, temi, sfondi, pannelli, densità, effetti, movimento ridotto e basso consumo. Desktop/tablet/telefono realmente adattivi, inclusi orientamento e schermi piccoli, tastiera e touch. Verifica visivamente il risultato su schermate reali, non soltanto screenshot ideali.

## R03 — Rito di Creazione: tutorial e razze

Realizza un tutorial immersivo illustrato, come un rito narrativo di nascita. Modalità guidata, avanzata, libera con Master; separa PG, NPC e creature. Bozze persistenti, modifica di tutte le scelte, ritorno tra fasi, anteprima in tempo reale, annullamento senza danni. Passaggi: identità (nome, ritratto, occhi, aspetto, personalità, origine, paure, desideri, legami, obiettivi, storia, segreti con permessi); razza; passato e stile di vita; Occhio/Art; Fato; preparazione; prova guidata; nascita/riepilogo. Non imporre interpretazioni narrative.

Razze canoniche: carte illustrate con origine, habitat, anatomia, bonus, tratti, capacità, sottorazze, punti ciechi. **Scrivi la tua razza**: nome e descrizione completamente liberi, aspetto, origine, habitat, elemento, affinità, anatomia, tratti, sottorazza, leggenda, punto cieco e Art personale.

**Regola confermata: razza personalizzata +3 Resilienza, +3 Volontà, +3 Materia, +3 Oculum (=12 punti), oltre a una Art. Non tre punti da distribuire.** L'Art occupa lo slot iniziale previsto, senza duplicare Art; editor di nome, concetto, elemento, Skill, forme, danni, difesa, buff/debuff, evocazioni, costi, durata, CD, requisiti, bersagli, Open e Open Buff. Capacità eccezionali non dedotte automaticamente dal testo libero: Master può approvare/modificare. Salva preset, importa/esporta/condividi. Applica bonus una volta e ricalcola da fonti distinte quando si torna indietro. Non modificare retroattivamente PG esistenti.

Art canoniche: Oculum, Illness, Emblem, Martial, Null, Rune e Defiled; mantieni regole e peculiarità. Anteprima forme future, requisiti e progressione senza sblocchi indebiti. Titoli del Fato: nome, leggenda, significato, buff, punto cieco, quest, relazione con l'Art; separali dai Titoli d'Azione e conserva gli sblocchi canonici. Preparazione: statistiche, sottotratti, abiti, armi, risorse e provenienza dei bonus.

Prova interattiva del GDR reale (NON minigioco): tiri, DT/VC/CM, attacco/difesa, sottotratti, Skill/Art, Oculum, Ispirazioni, Vantaggio/Svantaggio, esagoni, Azioni/Reazioni, anatomia, consumabili, Scudi/Vita, Monster Book, riposi, accesso facoltativo a campagna online. Dati di prova isolati e mai premi reali; saltare, ripetere e riprendere. Guide Master/Co-Master. Schermata Nascita con ritratto, razza, passato, Titoli, Art, Skill, statistiche, sottotratti, risorse, ricordi iniziali; conferma unica.

## R04 — Le cicatrici del passato: background, stili di vita e Titoli d'Azione

Il passato conta meccanicamente, senza classi rigide. Almeno 20 background approfonditi, mantenendo quelli esistenti; almeno 3 percorsi di vita realmente distinti per background, almeno 3 Titoli d'Azione selezionabili per percorso e una tecnica originale per percorso con varianti significative. Obiettivi minimi: 60 stili, 180 Titoli proposti, 60 Skill originali più varianti. Non assegnare tutti i Titoli proposti contemporaneamente; rispettare slot e regole di scelta.

| Difficoltà iniziale | Bonus del background a ciascuna delle 4 statistiche | Con razza custom, a ciascuna stat | Totale combinato |
|---|---:|---:|---:|
| Facile | +5 | +8 | +32 |
| Normale | +4 | +7 | +28 |
| Difficile | +3 | +6 | +24 |
| Oculum | +2 | +5 | +20 |

Il range +2/+5 a tutte le statistiche è richiesto dall'utente; la progressione della tabella è quella adottata nel capitolato precedente. Somma razza e background senza contare altri bonus iniziali. Registra ogni fonte separatamente. Cambio di scelta o difficoltà nel tutorial ricalcola, non accumula; eventuale cambio dopo la creazione non deve modificare automaticamente personaggi preesistenti senza regola autorizzata.

Ogni background: nome, tavola Expressive Ink, storia, origini, percorsi, legami con regni/fazioni, bonus, sottotratti, Titoli, tecniche, varianti. Mantieni Cittadino/Errante come distinzione canonica, approfondita da stili personali. Esempio Criminalità: ladro, assassino, contrabbandiere, informatore, pentito. Forgia: incisore di anime, fabbro combattente, fabbro errante; capacità di risonanza del metallo, martello inesorabile, riparazione d'emergenza come spunti da bilanciare.

Ogni Titolo: nome, leggenda, evento originario, buff, punto cieco, condizioni, possibile evoluzione e quest. Master può approvare, creare, modificare. Sottotratti coerenti con il percorso (Percezione/sopravvivenza, Schianto/Forza/Riflessi, Medicina/Investigazione, Furbizia/Furtività/Riflessi, ecc. solo nomi effettivi). I bonus non sono Maestria e non ne consumano o anticipano le soglie. Valori numerici da bilanciare senza inventare regole universali.

Le tecniche del passato vanno in Skill, non in uno slot Art. Effetti concreti realmente automatizzati quando supportati, offensivi, difensivi, sociali, esplorativi, passivi, supporto o artigianato. Specifica risorsa, requisiti, bersagli, gittata, tipo Azione/Reazione, durata, CD, condizioni, forme e progressione. Varianti = scelte di gioco diverse, non solo numeri o colori; distinguere da forme I/II/III e rispettare sblocchi, costi, Maestria. No forme superiori gratuite.

Background di partenza: Figlio della Forgia; Sopravvissuto all'Oblio; Cresciuto nella Criminalità; Figlio della Guerra; Studioso delle Rune; Cacciatore di Creature; Medico Errante; Orfano del Fato; Ex Prigioniero; Mercante delle Microrealtà; Esploratore dei Regni; Custode di un Santuario; Sopravvissuto alla Corruzione; Artigiano di Postea; Figlio della Luna; Servitore del Sole; Eremita Elementale; Evocatore di Anime; Nobile Decaduto; Nato fra i Mostri. Amplia in base alla lore. Nomi proposti non sostituiscono canone.

**Scrivi il tuo passato**: testo libero, percorso, Titoli, sottotratti, tecnica/varianti custom, bonus difficoltà, suggerimenti offline, approvazione Master, preset, import/export/condivisione. Mostra il passato come libro illustrato a diramazioni confrontabili e collegalo ai ricordi iniziali. Verifica tutte le combinazioni, bonus non duplicati, persistenza, online, salvataggi vecchi.

## R05 — Scheda 2.0 e accesso rapido

Modalità compatta/completa/combattimento. Migliora Vita, Vita temporanea, Scudi (normale/Oculum/Critico), statistiche, Potenza attuale/totale/base ove appropriato, Azioni/Reazioni/veloci, Schivate, Ispirazioni, Fortuna magica, Patto del Fato, Vantaggi/Svantaggi, condizioni, equipaggiamento, razze, Skill/Art/Open, Titoli e anatomia/sottotratti. Provenienza delle formule e bonus base, temporanei/permanenti, equipaggiamento, razza, passato, Titoli e condizioni. Tasto destro/pressione lunga per menu contestuali; Schivate Oculum numero singolo, editor +1/-1/quantità che non restituisce cariche consumate; Vantaggio accanto. Preferiti, gruppi Skill, riordino, scorciatoie, ricerca globale, layout personali persistenti. Mantieni ogni funzione e personalizzazione esistente.

## R06 — Motore canonico e simulazioni

Un'unica implementazione autorevole per formule e risoluzioni condivise tra scheda, Master, Fight Creator, VTT e online. Verifica Resilienza/Volontà/Materia/Oculum, Vita, VC/CM/DT, Danni, Difesa, Iniziativa, Movimento, Gradi I–XII, EXP, Maestria, critici/doppi critici, quasi riusciti, difficoltà, resistenze/fragilità/rigenerazioni, Scudi, Sfortuna, Schivate, Ispirazioni, Fortuna, Patto, Open, Titoli, morte/resurrezione, Rebirth, Dust. Distingui le formule di Oculum da Oculus e RL. Rispetta le correzioni più recenti su parità, arrotondamenti, ordine protezioni, durata degli effetti, Reazioni/Azioni gratuite, Pawn, Scudo di Salvataggio, morte effettiva, fuga, rientro e ricompense. Non confondere tiro difensivo e Difesa numerica.

Controlla `lib/game/oculum_hp_rules.dart`: le decadi dal Grado I possono ridurre il moltiplicatore di Vita al passaggio di livello. Analizza numericamente, senza cambiarlo arbitrariamente. Proponi correzioni con esempi e mantieni comportamento canonico fino a conferma. Non correggere test cambiando regole senza evidenze.

Laboratorio Master e harness di bilanciamento: migliaia di Fight ripetibili con seed, livelli 0–200, tutti i Gradi e difficoltà, squadre, mostri, Boss, razze, background, Titoli, Art, Skill, equipaggiamenti. Report su durata, vittorie, danni/turno, cure, Difesa, Scudi, risorse, critici, Open, evocazioni e utilità Skill. Cerca azioni gratuite abusabili, combo/cure infinite, CD aggirabili, duplicazioni, capacità inutili, difese insuperabili, strategie dominanti. Correggi bug dimostrabili; nuove regole di bilanciamento richiedono approvazione. Non modificare automaticamente schede salvate.

## R07 — Parser, editor e laboratorio Skill

Supporto robusto per aritmetica, dadi, parentesi, percentuali, logica, stat attuali/massime, risorse spese, bersagli multipli, catene, ritardi, condizioni, trigger su rottura Scudo/morte, trasformazioni, evocazioni, rigenerazioni, passive, azioni gratuite, CD individuali, anatomia, elementi e ambiente. Mantieni macro/alias legacy, ad esempio `@Danni+TiroRiflessi`, `@Difesa+1/2TiroMateria`; definisci grammatica non ambigua e valida gli input. Editor visuale con suggerimenti, anteprima e formula spiegata; laboratorio di simulazione senza toccare i salvataggi. Se un effetto non è supportato, dichiaralo e lascia controllo Master, non inventarlo. Non eseguire codice arbitrario. Conserva definizioni JSON personalizzate (costi, bersagli, durata, requisiti, effetti) anche dopo aggiornamenti del catalogo.

## R08 — Fight Creator e turnistica

Fight Creator: gerarchia regno/regione/bioma/area/scena/incontro, squadre multiple, colori, fazioni, NPC neutrali, alleati, ondate, rinforzi, Boss a fasi, nemici nascosti, obiettivi, eventi, condizioni iniziali, spawn modificabili. Stima indicativa basata su PT, risorse, azioni, composizione, Grado/livello, sinergie, ambiente e resistenze; non cambiare regole. Mantieni 20% di probabilità indipendente per nuovo nemico di nascere ferito, Vita residua casuale 25–75%, senza nuovo sorteggio al riavvio, nessuna ferita anatomica inventata. Bozze e Creator riservati al Master secondo permessi confermati, non pubblicare o iniziare senza conferma esplicita. Preset riutilizzabili e duplicabili.

Turnistica: log con attaccante/bersaglio/tecnica, naturale, bonus, difesa, esito, danni, resistenze, Scudi, Vita, condizioni, risorse. Filtri, cronologia e statistiche (danni, cure, assorbimenti, assistenze, uccisioni, Élite/Mini-Boss/Boss, evocazioni, consumi). Rispetta privacy. Annullamenti controllati o compensazioni con dipendenze esplicite e anteprima. Effetti grafici leggeri. Mantieni protezioni della patch del 3 dicembre: risposte difensive tardive e richieste Pawn obsolete non possono agire sulla Fight nuova; testa anche ID campagna, Fight, turno, bersaglio, revisioni, ricevute, duplicati, cambi scheda, fuga/rientro, CD, Azioni/Reazioni online e chiusura premi. Mai doppia spesa o doppio Drop/EXP.

## R09 — VTT professionale e regola assoluta top-down

Potenzia i moduli esistenti `lib/src/main/oculum_vtt*.dart` (verifica percorsi effettivi). Ispirazione Foundry/Roll20, non copiare asset/interfacce. Funzioni: griglia, movimento/distanze/gittata, Fog of War, visione individuale, illuminazione, muri/porte/coperture, dislivelli, token personalizzati/nascosti, coni/linee/cerchi/aree, trappole, oggetti, note pubbliche/private, scene collegate, trigger, ping, disegno, livelli, import mappe e preset. Configurazioni ed overlay indipendenti dall'immagine originale. Moduli/asset necessari agli utenti autorizzati senza installazione manuale del Player. Segreti mai trasmessi a client non autorizzati, non solo nascosti dalla UI.

**Tutte le mappe tattiche canoniche, nuove ed esistenti, devono essere top-down ortografiche a 90°, come un vero TTRPG.** Vietati isometria, prospettive inclinate/cinematiche, paesaggi panoramici, personaggi/mostri incorporati, testi, watermark o griglia disegnata nell'immagine. Rivedi e correggi tutte le mappe precedenti errate, mantenendo ID, layout utente, riferimenti e migrazioni; non sovrascrivere mappe personali importate. Leggibilità di superfici calpestabili, muri, porte, oggetti e ostacoli.

**Griglia standard: molti piccoli esagoni**, overlay VTT separato. Proposta iniziale: celle da 1 m, da validare sul movimento reale; scala configurabile. Master e Co-Master possono mostrare/nascondere globalmente la griglia, cambiare opacità/colore/dimensione/scala, coordinate/distanze, snap on/off, movimento libero, bloccare/ripristinare. Player senza permesso non modifica impostazioni globali. Nascondere la griglia non sposta token, non cambia gittata/distanze, non rimuove ostacoli; snap indipendente dalla visibilità. Geometria unica per rendering, selezione, distanze e pathfinding. Zoom/pan fluidi anche su telefono, token di dimensioni differenti, niente teletrasporti se cambia scala. Conserva eventuali alternative esistenti per mappe personali.

## R10 — Grande Atlante di mappe, scene e Fight

Mappa grafica ≠ scena configurata ≠ variante ambientale ≠ Fight preimpostata. Almeno 44 mappe grafiche realmente differenti come obiettivo originario (almeno 2 per ciascuno dei 22 gruppi individuati), da ampliare per rappresentare tutti i regni/biomi; le mappe esistenti valgono soltanto se conformi. **Minimo 264 scene:** almeno 66 Regno Mezzano, 8 per ciascuno degli altri 21 gruppi di regni/microrealtà, 30 universali aggiuntive. Aggiorna il censimento e aumenta i minimi se esistono più regni. Almeno 3 incontri differenti per scena quando appropriato (obiettivo indicativo 792 Fight). Non gonfiare conteggi mediante recolor, segnaposto o semplici varianti. Nomi/layout nuovi sono proposte operative e non canone automatico.

### Regno Mezzano: tutti i biomi

| Bioma | Scene di partenza |
|---|---|
| Pianure | Prateria, campo aperto, pianura rocciosa |
| Campagne | Campi degli Scostubanditi, fattoria, mulino |
| Foresta temperata | Radura, sentiero boschivo, bosco fitto |
| Foresta antica | Alberi giganteschi, radici intrecciate, santuario naturale |
| Foresta oscura | Bosco nella nebbia, tana del predatore, alberi morti |
| Foresta autunnale | Sentiero ambrato, radura delle foglie, bosco piovoso |
| Giungla | Tempio invaso, liane sospese, cascata |
| Savana | Erba alta, territorio dei predatori, pozza d'acqua |
| Palude | Acquitrino, villaggio su palafitte, foresta sommersa |
| Laghi | Riva, isolotto, pontile abbandonato |
| Fiumi | Guado, ponte di pietra, rapide |
| Coste | Spiaggia, scogliera, grotta marina |
| Montagne | Passo montano, precipizio, altopiano |
| Tundra | Pianura gelata, foresta innevata, accampamento |
| Deserto | Dune, oasi, rovine insabbiate |
| Canyon | Gola stretta, ponte sospeso, vallata rocciosa |
| Grotte | Caverna naturale, grotta di cristalli, tana sotterranea |
| Villaggi | Piazza, taverna, vicoli |
| Città | Mercato, quartiere residenziale, bassifondi |
| Fortificazioni | Castello, torre di guardia, mura assediate |
| Rovine | Tempio abbandonato, città distrutta, santuario lunare |
| Strade | Via commerciale, accampamento, imboscata dei briganti |

Campi degli Scostubanditi: aggiungi campo aperto, accampamento fortificato, imboscata sulla strada, villaggio occupato, rifugio nelle rovine, avamposto del Gran Scostumato. Creature canoniche e Skill vere; carri, vegetazione, barricate, vie alternative, liberazione prigionieri, infiltrazione, fuga/negoziazione. Amplia tutti i biomi compatibili con la lore.

### Altri regni e microrealtà

| Regno/gruppo | Ambientazioni proposte da ampliare fino ai minimi |
|---|---|
| Sacro | Cattedrale del Sole, ponte del giudizio, altari, santuari, cortili |
| Angelico | Santuario delle ali, giardini sospesi, terrazze, piattaforme |
| Oblio | Città dimenticata, campo della memoria perduta, monumenti spezzati |
| Isole Volanti | Arcipelago sospeso, porto delle correnti, ponti, passerelle |
| Affogato | Barriera del Corallo Cavo, Selva delle Fronde d'Eiva, città sommerse, abissi, grotte e templi |
| Sotterraneo | Miniera abbandonata, caverna dei cristalli, geodi, gallerie, città |
| Sotterraneo Maggiore | Necropoli profonda, abisso delle grandi radici, caverne gigantesche |
| Demoniaco | Valle della brace, fortezza delle corna, città demoniache |
| Shadow Hell | Rovine delle ombre, ponte sopra il vuoto, zone oscure |
| Diabolico | Forgia diabolica, corte delle catene, prigioni e templi |
| Vero Inferno | Mare di lava e ossidiana, santuario infernale |
| Postea | Discarica solare, laboratori runico-industriali, fabbriche, metropoli, stazioni, centri ricerca, arene tecnologiche |
| Caramella | Foresta di zucchero spezzato, fabbrica delle caramelle viventi, sciroppo, villaggi, cristalli e castelli |
| Foresta Elementale | Radura elementale, radici e cristalli; ambienti specifici di ogni elemento canonico (fuoco, ghiaccio, fulmine, acqua, veleno, luce, buio ecc.) |
| Regno dei Morti | Cimitero delle anime, cripta degli occhi spenti, monumenti funerari |
| Terre di Ghiaccio | Lago congelato, villaggio innevato, ghiacciai e grotte |
| Nuvole Rocciose | Piattaforme sospese, ponte della tempesta, terrazze |
| Deserti Divoratore e di Vetro | Dune divoratrici, labirinto di vetro, canyon, rovine |
| Reame Cristallo | Sala delle rifrazioni, cava cristallina, geodi |
| Orea Zalira | Rovine del tempo, giardino delle epoche, altre aree coerenti |
| Regno di Carne Viva | Soglia della Sutura, Spianata dei Palchi, costole e masse sospese |

Rispetta l'Eiva respirabile; Postea appartiene al Sole Errante e in quella realtà la Luna è definitivamente sconfitta; Caramella contrasta dolcezza/pericolo; Carne Viva: costole, cisti e Oculum rosso; regni demoniaci e diabolici distinti; tutti gli altri canoni e aree effettive. Non trasformare i nomi suggeriti in fatti della lore senza verifica.

Universali: almeno 30, tra taverne, mercati, castelli, arene, strade, foreste, accampamenti, templi, rovine lunari, fucine, laboratori, grotte, ponti, prigioni, cripte, sale rituali, campi di battaglia, troni, biblioteche, magazzini, porti, stanze dungeon narrativi. Collegare scene e far persistere oggetti distrutti, porte, eventi, nemici sconfitti, risorse e stato campagna; reset/duplica espliciti.

### Scene pronte all'uso e level design

Ogni scena: ID stabile, nome italiano/inglese, descrizione, regno/regione/bioma/area, miniatura, WebP, scala/dimensioni in metri, griglia esagonale overlay, muri, porte, coperture, ostacoli, dislivelli, illuminazione, Fog of War, movimento, ingressi/spawn, terreno, interazioni, note Master, pericoli, musica facoltativa, collegamenti. Layout tattici con più percorsi quando appropriato, spazi aperti, passaggi stretti, imboscate, punti d'interesse, obiettivi alternativi e dimensioni differenti coerenti con movimento e token. Validare raggiungibilità, celle, corridoi, spawn, porte e zone intenzionalmente speciali.

Varianti di giorno/notte/alba/tramonto, pioggia/temporale, nebbia, neve, tempesta di sabbia, incendio, corruzione, abbandono; variazioni di luce/visibilità/interazioni mediante overlay, senza malus universali inventati né asset pesanti duplicati. Incontri: imboscata, caccia, salvataggio, protezione NPC, difesa, inseguimento, fuga, assedio, fazioni, nucleo, Boss, sopravvivenza, neutralità, diplomazia, infiltrazione. Non tutti obbligatoriamente letali. Selezione per livello/Grado/difficoltà/numero PG/nemici/Élite/Mini-Boss/Boss/obiettivo/condizioni, seed e configurazione autoriale o casuale. Rigenera soltanto i nemici preservando scena e modifiche. Usare PT e regola nemici feriti di Fight Creator.

Libreria `assets/oculum/vtt_maps/` con manifest indicizzato e miniature, ricerca/filtri per regno, bioma, dimensione, Fight, creature, preferiti, recenti, raccolte, anteprima, consigliate/casuali; usa, prepara, modifica, duplica, salva preset, collega, importa/esporta. Separare catalogo, istanze salvate e Fight avviate; esaminare il limite attuale di 200 scene senza troncare salvataggi né risolvere con una sola costante. Caricamento lazy e pacchetti base offline; alta risoluzione facoltativa. Master prepara offline, condivide solo dati autorizzati; cache asset e aggiornamenti incrementali. Se non è possibile generare artwork, consegna layout funzionale ma marca grafica mancante: non dichiarare definitiva una mappa segnaposto. Verifica tutte le scene singolarmente e conteggi distinti.

## R11 — Ambienti interagibili

Stalagmiti, ponti fragili, cristalli, statue, porte, barricate, altari, alberi, trappole, casse, barili, meccanismi runici, terreni instabili, acqua/fuoco/ghiaccio/veleni, costrutti e macchinari Postea. Editor di DT, condizioni, tiri, costi, bersagli, danni, resistenze, durata, trigger, concatenazioni e conseguenze. Puzzle, azioni ambientali, obiettivi non letali. Persistenza e sincronizzazione. Nessun danno o malus arbitrario non definito dal Master/regola; IA usa solo capacità reali.

## R12 — Monster Book e Monster Book Party

Qualità prima di quantità: nome/alias, famiglia, tavola, regno/bioma/habitat, anatomia, temperamento, comportamento, alimentazione, movimento, resistenze/debolezze, Skill/Art/Open, drop, reliquie, materiali, ricette, varianti e forme. Descrizioni tenere, inquietanti o macabre secondo identità, non copie generiche. Corrispondenza silhouette/immagine/anatomia/capacità; parti mirabili individualmente (occhi, teste, ali, zampe, code, corna, branchie, nuclei ecc.) se effettivamente presenti e previste. Fratture, mutilazioni, protezioni, parti nascoste, punti deboli. Conserva eccezioni/set autoriali, pool e sorteggio Skill/Open canonici, personalizzazioni e ID. Collegare habitat all'Atlante.

Party: distinguere avvistamento, Fight effettivamente avviata, immagine/nome, Skill, resistenza, punto debole, Drop, Potenza, pagina acquistata. Rispettare scoperte canoniche, Tiro Precisione, Potenza base delle pagine e permessi; non rivelare intero dossier a ogni incontro. Annotazioni personali/condivise e filtri. Proteggere dati a livello server. Conservare scoperte anche su copia campagna con ID storico/custom (regressioni del 10 dicembre).

## R13 — IA tattica e Boss

Profili coerenti con specie, intelligenza, natura, anatomia, risorse e comportamento: branco, territoriali, timidi, curiosi, predatori, guerrieri, arcieri, guaritori, evocatori; protezione dei punti deboli, copertura, fuga, percorsi, ambiente e alleati. Manuale / suggerimenti / automatico a scelta Master. IA spiegabile, ripetibile, non onnisciente, niente costi/CD ignorati, servizi AI pagati non obbligatori. Boss/Mini-Boss/Élite non solo HP: fasi, trasformazioni, evocazioni, nuclei, parti, difese, telegraph quando appropriato, reazioni, strategie, interazioni e obiettivi. Editor di Boss/fasi; non cambiare set canonici senza autorizzazione. KO, fasi, fuga, resurrezione non generano premi da morte.

## R14 — Occhi dei Caduti

Preserva Drop su 20 naturale di morte confermata con eccezioni canoniche, rarità, limiti statistiche, Art sbloccate, eredità tecnica, Legame, Sintonia, Reforge, Rinascite, Integrità, evocazioni, Risveglio, cariche, ricompense e persistenza. Conserva i valori effettivi e il riferimento alla creatura, editor e modifiche salvate. Nessuna duplicazione su riapertura/riconnessione. Usa il registro canonico per probabilità/soglie/costi; non confondere Oculus o RL con GDR. Crescita grafica dei nodi memoria non aumenta statistiche degli Occhi evocabili.

## R15 — Occhio dei Ricordi 2.0, diario e Fato

Potenzia `lib/pages/oculum_eye_memory_page.dart`, `lib/services/oculum_diary_memory.dart`, `lib/services/oculum_memory_inspiration.dart`, `lib/widgets/oculum_memory_eye.dart` e moduli effettivi. Costellazione interattiva Expressive Ink: morti di creature/Boss/Élite, morti proprie e dei compagni, resurrezioni, Rebirth, luoghi, incontri, Titoli/evoluzioni, quest, tradimenti, promesse, legami, oggetti, Art, Skill, forgiature. Distingui memoria narrativa, eventi registrati e ricompense meccaniche. Colpo finale + morte effettiva per memoria di uccisione, non KO, allenamento, fuga, azzeramento temporaneo o fase. ID stabili (non nome), ricevute e timestamp di campagna, aggrega incontri ripetuti senza perdere cronologia; niente invenzione di dati storici mancanti.

Dettagli autorizzati: nome, ritratto, occhio, luogo/regno, giorno, livello/Grado/PT conosciuta, circostanze, Fight, Occhio dei Caduti correlato. Morti personali: luogo, causa, compagni presenti, esito, resurrezione, note. Commemorazioni: ritratto, ricordi e stati distinti vivo/morto/resuscitato/scomparso/separato/alleato/traditore, senza confondere amicizie reali e legami narrativi. Occhi spezzati/anneriti/incrinati e ricomposti come grafica, non nuovi malus.

Collegamenti manuali o automatici con prove fra Boss/Titolo, compagno/promessa, creatura/Occhio, morte/resurrezione, luogo/eventi, Rebirth/ciclo, background/origine, Skill/apprendimento. Sposta nodi, filtra, cerca, cronologia, annota, immagini, raccolte, evidenzia, personalizza colore/animazioni, condividi solo autorizzati, layout persistente e migliaia di nodi fluidi. Mantieni crescita grafica secondo PT canonica, non bonus statistici. Preserva Ispirazioni per collegamenti del diario già previsti, prove, probabilità, difficoltà, progressione: no farming da cancellazione/ricreazione, reimport o riapertura. Diario interconnesso ispirato a Obsidian, con passato inventato distinto da eventi reali delle sessioni e tutti i cicli Rebirth. Non riassegnare bonus di background/Titoli.

## R16 — Social, amicizie, profili e comunità

Richiesta del 12 dicembre 2026. Aggiungere chat e chiamate private e di gruppo, gruppi creabili, microfono e webcam facoltativa. Su Windows poter spostare la chiamata fuori dall’app, ridimensionare e ingrandire la finestra, fissare una persona e tornare alla griglia. L’utente accetta o rifiuta la chiamata e sceglie separatamente microfono e camera. Terminare le tracce quando esce. Verificare utenti esclusi, disconnessioni e rientro. I messaggi di stanza visibili al party non possono trasportare contenuti privati. Distinguere il collaudo con dispositivi virtuali dalle chiamate tra account e reti indipendenti.

Estendi `lib/src/main/oculum_friends.dart`, non sistema parallelo. Tasto destro/pressione lunga su utente: richiedi amicizia, profilo, messaggio, invito gruppo/campagna/stanza, rimuovi, blocca/silenzia. Accettazione obbligatoria, reciproca, persistente; stati richiesta inviata/ricevuta/accettata/rifiutata/annullata, notifiche, no duplicati, auto-amicizie o spam. ID account stabili e tag legacy. Account cancellato: rimuovere riferimenti fantasma da entrambe le liste, revocare accessi appropriati, preservare storia lecita e dati altrui. Inattività: soglia di 365 giorni è proposta, non confermata; preavviso/configurabilità, non usare Offline/invisibile o attività offline ignota come prova di abbandono. Non cancellare account, campagne o PG per inattività; non perdere storia.

Profili: nome/ID, foto, banner, bio, colori/tema, stato, PG/Titoli/campagne mostrati volontariamente. Presenza efficiente: online, assente, non disturbare, invisibile, offline, in sessione, Fight, preparazione; privacy selettiva. Messaggi privati autorizzati con risposte, modifica/cancellazione dei propri messaggi, reazioni, notifiche, non letti, ricerca, condivisione autorizzata di schede/Skill/Art/oggetti/preset senza trasferire proprietà.

Gruppi persistenti tipo Discord: nome, icona/banner, descrizione, membri, proprietario/amministratori, ruoli e permessi, inviti, canali ordinabili per chat, annunci, sessioni, roleplay, lore, schede, diario, quest, strategie, immagini/mappe, note Master, mercato/scambi. Canali privati protetti lato server. Moderazione, blocchi, espulsioni, segnalazioni, anti-spam. Gruppi con più campagne; inviti senza scambi manuali di codici, ma non bypassare autorizzazioni. Uscita, revoca, cancellazione e successione proprietario sicure. Calendario, disponibilità, conferma presenza, notifiche e apertura campagna. Tutto ciò non deve compromettere il GDR offline.

## R17 — Multiplayer, account e campagne

Offline-first: app/gioco/salvataggi locali senza login. Google/email/passkey, verifica, collegamento ospite senza perdere ID; impronta/viso/PIN gestiti dal dispositivo; conferma logout. Stanze e password, ruoli Master/Co-Master/Player, condivisione schede, VTT/turnistica, scambi con notifiche, crafting condiviso, cassa, ricompense, condizioni, evocazioni, riconnessione, fuga/rientro, recupero sessione, cloud e Altri dispositivi. Amicizia non obbligatoria per condividere in stanza autorizzata. Campagne personali/condivise separate; backup PC/telefono per origine e ripristino esplicito, non sovrascrivere silenziosamente. Identificativi, revisioni e ricevute idempotenti, nessun messaggio tardivo della Fight sbagliata. Privacy dati Master. RLS/RPC/validazione lato server, nessun secret client. Test multi-account reali in staging/test, non dati privati in artifact. Migrazioni non distruttive e mai produzione senza autorizzazione/backup.

## R18 — Musica e comunicazione

Master: musica condivisa, tracce ambientali, suoni, scene/regni/Boss, dissolvenze, volume individuale e mute. Possibilità di condividere solo audio da contenuto video quando legalmente e tecnicamente consentito. Audio originale/autorizzato. Voce/video non invasivi e facoltativi se sostenibili; microfono/camera/volume/mute; nessuna spesa ricorrente o servizio obbligatorio senza autorizzazione.

## R19 — Progressione e Titoli

Crescita stat, EXP, Maestria, Gradi, Rebirth, evoluzioni e Reforge, traguardi stat 20 e 35 e Open canoniche a 50/100/150/200. Cronologia e provenienza dei bonus. Conserva tutti i tipi di Titoli (Azione, Fato, Apprendimento, ecc.) e regole slot, costi e quest. Quest con condizioni multiple/traguardi/contatori, collegamenti a eventi realmente compiuti e controllo manuale Master. Dicitura visibile **Chaos**, ID legacy compatibili. Aggiorna Senka e codice esportato quando le indicazioni la riguardano, senza spacciare test import per prova automatismi in Fight. No classi rigide.

## R20 — Economia, mercanti, crafting e professioni

Obser, Ascension Dust, inventari, mercanti specializzati, Fabbro, Alchimista, Mercato Nero, Armaiolo, Creatrice di vestiti, Postea, cassa party, scambi online con notifica, crafting condiviso, ricette, riparazioni, fusioni, potenziamenti, rifornimenti e prezzi modificabili. Preserva regole del 28 novembre: drop ricette, lotto ingredienti e fusione dal Fabbro, effetti distinti anche alla rottura dello Scudo; non alterare oggetti personalizzati. Libro ricette con ricerca/preferiti/mancanti; legami materiali/anatomia/habitat/mercato locale. Controlla inflazione, duplicazioni, risorse infinite e ricompense senza cambiare arbitrariamente prezzi canonici. Includi il baratto esistente, servizi e consumabili nelle verifiche.

## R21 — NUOVA REGOLA: reputazione locale e sconti progressivi

**Confermato l'11 dicembre 2026:** ogni acquisto effettivamente completato in un mercato conferisce **+1 Reputazione** al personaggio nella località di quel mercato (Lost Town, Taverin, Postea, ecc.). Mercanti della stessa località usano la medesima reputazione, separata per personaggio e luogo. Non assegnare punti su annullamento/fallimento, semplice visualizzazione, o replay online. Nessun credito retroattivo per acquisti senza ricevute. Il baratto, gli omaggi e l'acquisto di quantità multiple richiedono una definizione coerente con la transazione esistente: non inventare bonus per azioni non confermate; come default tecnico un acquisto confermato = una ricevuta = un punto, non per clic o quantità. Prezzo corrente calcolato prima del +1, con nuovo sconto disponibile per acquisti successivi.

**Confermato:** fino a 12 Reputazione, -1 Obser ogni 6 punti; dopo 12, -1 ogni ulteriori 8 punti; una volta stabilizzata in quel luogo, -1 ogni ulteriori 10 punti. Gli sconti già raggiunti si sommano, non si perdono al passaggio di fascia e la reputazione non si consuma con gli acquisti. La soglia di stabilizzazione a 36 è una proposta precedente ancora da confermare; mantenerla parametrica e chiaramente marcata come provvisoria. Il prezzo minimo di 1 Obser per beni normalmente a pagamento è proposta di protezione, non regola già approvata; preserva gli omaggi canonici e impedisci prezzi negativi/credito indebito. La decisione definitiva va registrata, non blocca attività indipendenti.

Esempio per C=36, R = max(0, reputazione commerciale utilizzata):

```
sconto = floor(min(R,12)/6)
        + floor(max(0,min(R,C)-12)/8)
        + floor(max(0,R-C)/10)
```

| R | 0–5 | 6 | 12 | 20 | 28 | 36 | 46 | 56 | 66 | 96 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Sconto Obser | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 11 |

Usa il modello `ReputationEntry` esistente, non una seconda reputazione visibile. Nell'archivio verificato contiene `cityName`, `folder`, `description`, `value`, `baseValue`, `userModified`, `lastKarmaApplied`; il codice applica clamp -100/+100 e Karma. Conserva dati e semantica del Karma, cartelle, descrizioni, modifiche Master e compatibilità. Analizza se mantenere limite esistente o consentire crescita oltre 100 con migrazione separata e approvazione; non rimuovere clamp indiscriminatamente né supporre che Karma e reputazione commerciale siano intercambiabili. Determina con una regola esplicita l'eventuale influenza del Karma sullo sconto e le identità locali Lost Town alta/bassa senza perdere distinzione canonica. Usa ID stabili e alias invece del solo nome.

Integra `_merchantPriceWithCity`, `merchantOfferCost`, `merchantDustPrice`, pagine Monster Book, Occhi, Mercato Nero, servizi e tutti i percorsi effettivi di pagamento. Preserva il +25% di Lost Town alta/bassa e altri modificatori; ordine proposto: prezzo canonico locale, poi sconto fisso. Verifica arrotondamento e coerenza tra prezzo mostrato e addebito. Niente promozione cumulata due volte da percorsi speciali. In transazione atomica autorizzata: verifica prezzo e risorse, addebita, consegna, registra ricevuta, incrementa reputazione una volta. Ritenti, doppi clic e riconnessioni non duplicano nulla; fallimento lascia tutto coerente. Offline persiste e riconcilia online con ID operazione.

Controlla in particolare `lib/src/main/oculum_home_merchant.dart`, `oculum_home_calculations.dart`, `oculum_models.dart`, `oculum_home_persistence.dart`, `oculum_home_sheet_page.dart` e moduli del server. Mostra notifica «Lost Town — Reputazione +1», reputazione locale, prezzo originale, modificatori, sconto, prezzo finale, punti al prossimo sconto. Cronologia e motivi, località/simboli/fazioni, modifica Master e integrazione con scheda/diario/mappa/ricordi senza premi duplicati. Benefici aggiuntivi (quest, accessi, prezzi, oggetti, dialoghi, Titoli) e soglie narrative restano opzioni da approvare, non effetti automatici. Test di soglie, negativi, limite, Karma, località, gratuiti, acquisti multipli, prezzi modificati, concorrenza, errori, salvataggi vecchi, offline/online e replay.

## R22 — Esplorazione e Master Screen

Viaggio, regni/microrealtà, esplorazione, raccolta, caccia, pesca, sonno/fame/sete, Cenere, meditazione, riposi, calendario, crisi e dungeon narrativi. Strumenti Master di incontri casuali, eventi ambientali/cittadini, fenomeni elementali, meteo, pericoli, conseguenze del party e modificatori opzionali. Diario campagna: luoghi, missioni, eventi, alleati/nemici, fazioni, scelte. Nessun malus universale nuovo senza regola.

Master Screen come compendio originale tipo comodità 5e.tools: party, campagne, schede, Monster Book, Fight Creator, turnistica, VTT/Atlante, condizioni rapide (conserva e migliora quattro schede), manuale, tabelle casuali, quest, diario, NPC, mercanti, ricette, mappe, note, log, gruppi, sessioni. Pannelli ridimensionabili, schede multiple, ricerca, scorciatoie, più incontri preparati contemporaneamente, offline. Permessi distinti Master/Co-Master. Non creare un clone di altri giochi.

## R23 — Artwork e manuale vivente

Aggiorna censimento desktop, telefono, reliquie, token, icone, temi, mappe, background: confronta ID, nomi/alias, anatomia, risoluzione, ritagli, hash, leggibilità. Usa il rapporto visivo del 23 novembre (storico, non conteggio corrente) e dati più recenti. Mantieni tavole approvate e immagini personali, proponi quelle mancanti coerenti con canone e non semplici recolor. Separa approvati, distribuiti, proposte, archivio, in attesa, mancanti; non dichiarare una tavola approvata senza scelta. Token riconoscibili in VTT, token esagonali turnistica cliccabili per immagine completa. Rispetta le indicazioni specifiche su creature e mostri; aggiorna lore e anatomia con conferme.

Manuale attivo distinto dallo storico: indice, ricerca, glossario, link, formule, esempi, tabelle, simulazioni, principianti/avanzati, eccezioni, apertura contestuale da valori/tasti. Elimina contraddizioni documentali, non il canone più recente. Modifica il sorgente autorevole ed esporta con gli strumenti esistenti. Editor opzionale di regole per campagna, versionato e separato dal canone e da altre campagne.

## R24 — Prestazioni, architettura, salvataggi e sicurezza

Misura prima/dopo dimensione sorgenti, asset, Git, cache, build, intermedi, RAM, avvio/caricamento, rete Supabase, desktop/mobile. Ottimizza WebP/miniature, caricamento lazy, cache limitate, liste virtuali, ricerca indicizzata, aggiornamenti selettivi, elaborazioni pesanti fuori UI quando adatto, serializzazione, sincronizzazione incrementale, VTT e ricordi. Dedup per hash (non immagini soltanto simili); escludi bozze e output di sviluppo dal bundle, mantieni asset base offline e pacchetti HD facoltativi. Usa G: per intermedi/cache se disponibile. Non cancellare salvataggi, backup, asset canonici, keystore, lavoro altrui, né riscrivere Git senza autorizzazione. Valuta dimensione disco prima di ogni build, conserva ultima distribuzione valida.

Refactoring incrementale: regole, UI, combattimento, parser, catalogo, VTT/Atlante, campagne, networking, persistenza, auth, social, inventario/crafting, progressione, tutorial, memoria e servizi comuni. Evita file/funzioni monolitiche, duplicazioni, circoli e logica canonica nelle schermate. Schemi versionati, input validati, errori espliciti, rollback. Nessuna riscrittura totale rischiosa, catch vuoti o fallback che inventano valori.

Protezione dati: backup verificato, copie isolate, confronto pre/post di ID, contenuti, personalizzazioni, schede, inventari, immagini, Titoli, Skill/Art, ricordi, scoperte, cassa, campagne e mappe. Migrazioni testate, recupero e scrittura atomica, compatibilità legacy. Dati reali originali mai usati come workspace di test; copie QA private fuori da Git/release/artifact. Windows normale e Test separati, PC/telefono separati. Test crash/chiusura durante scrittura. Non modificare retroattivamente PG esistenti per le nuove opzioni di creazione.

Sicurezza: auth, RLS, RPC e permessi server-side per account, amicizie, DM, gruppi, ruoli, schede, scambi, inviti, ricompense, scene, fog/mostri/trappole/note Master e segreti. Validazione dei payload, rate limiting, no escalation, accessi revocati immediatamente, no chiavi admin/segreti client, no log privati pubblici. Staging isolato da produzione. Conserva privacy e nessun nuovo costo non approvato.

# R25 — CONTROLLO BUG E BUG FIX PROFONDO OBBLIGATORIO PRIMA DI OGNI VERSIONE

**Direttiva dell'utente dell'11 dicembre: ogni nuova versione, patch, candidata finale, build destinata alla distribuzione e hotfix deve attraversare un ciclo approfondito di ricerca e correzione dei bug prima della pubblicazione. Non relegare il QA alla fine di Rinascita.** Questa direttiva rafforza il controllo già presente in AGENTS e si applica anche agli aggiornamenti piccoli. Build diagnostiche interne sono consentite, ma non possono diventare release pubbliche senza il gate. Non usare l'urgenza come scusa per saltare verifiche critiche. Prima correggere i difetti trovati, poi distribuire.

### R25.1 — Preflight e baseline

1. Verifica branch/SHA, stato Git, modifiche locali, spazio, versioni Flutter/Dart compatibili col pubspec, dipendenze lock, asset e strumenti. L'archivio corrente dichiara Dart ^3.11.5 e `version: 1.0.0+5`; controlla i valori effettivi e i codici di release senza inventarli.
2. Identifica la candidata esatta e la versione stabile di riferimento; riproduci difetti preesistenti su copie isolate se possibile. Rileggi problemi aperti, log, run CI precedenti e regressioni pertinenti. Salva report iniziale e inventario dei componenti modificati, dipendenze indirette e percorsi critici.
3. Prepara fixture sintetiche e backup verificati; nessun dato sensibile nei log pubblici. Controlla disponibilità di device/client reali, ambiente test, accessi e firma. Se mancano strumenti, registra i blocchi e continua verifiche indipendenti, senza promuovere la candidata.

### R25.2 — Caccia attiva ai bug (non solo test esistenti)

- Esegui formatter in modalità check, analisi statica completa (`flutter analyze`), controlli di build, linter, dipendenze e manifest, suite Flutter/Dart, suite Python/PowerShell e controlli SQL/Supabase effettivi del repository. Non ignorare warning significativi; motivare quelli noti e non bloccanti.
- Ispeziona crash, eccezioni non gestite, race condition, timeout, controller/listener/stream non rilasciati, use-after-dispose, async dopo navigazione, doppio clic, annullamento, null, cast/JSON errati, overflow numerici, arrotondamenti, perdita di stato, deadlock, freeze, memory leak, rendering pesante e salvataggi parziali. Rivedi anche catch vuoti, TODO/FIXME, stub, placeholder, pulsanti inerti, interfacce duplicate, percorsi impossibili, asset mancanti e funzioni solo simulate.
- Cerca bug generati da IA: formule inventate, descrizione diversa dall'effetto reale, automazione che modifica il bersaglio sbagliato, campi che sembrano modificabili ma non persistono, condizioni impossibili, input invalidi, copia-incolla di Skill, test autoreferenziali, fallback ingannevoli, permessi solo UI. Confronta codice con regola confermata, non con una supposizione.
- Esegui esplorazione manuale sulle schermate reali: installazione/avvio, tutorial avanti/indietro/annulla, layout desktop/tablet/telefono verticale e orizzontale, zoom/testo/temi, gesture, tastiera, accessibilità, menu, editor, import/export, salvataggio/riapertura, combattimento e VTT. Controlla schermate anche a larghezze piccole (es. 320/390 px) e desktop. Distinguere viewport emulato, app nativa e telefono reale.
- Usa property-based test/fuzzing deterministico dove utile, seed registrati e test di confine; simula migliaia di Fight senza dati reali. Esegui stress test con 100, 500, 1.000 schede, molte creature/Skill/scene/ricordi, scrolling, ricerca, pan/zoom, cambi campagna e sessioni prolungate. Misura RAM, frame time, avvio, latenze e rete su baseline comparabile; nessuna regressione significativa non spiegata.

### R25.3 — Matrice minima di regressione

| Area | Scenari obbligatori pertinenti alla candidata |
|---|---|
| Regole | Livelli 0–200, Gradi/soglie/Rebirth, quattro difficoltà, Vita/Scudi a zero, parità, critici/doppi critici, quasi riusciti, resistenze, anatomia, rounding, Open, Ispirazioni, Maestria |
| Combat | Multibersaglio, catene, evocazioni, Pawn, morte/KO/fuga/rientro, fasi Boss, costi/CD, azioni simultanee, chiusura premi, replay, difese e richieste tardive dopo restart |
| Creazione | Razza +3 a ogni stat/Art unica, tutti i background e difficoltà, Titoli/Skill/varianti, cambio scelta, bozza/annulla/reimport, vecchi PG invariati |
| Economia | Prezzi, reputazione a 5/6/11/12/13/19/20/27/28/35/36/37/45/46, acquisto fallito, gratuito, quantità, prezzo modificato, credito, doppia ricevuta, Karma, separazione città, Dust/drop/crafting/scambi |
| Salvataggi | Schema legacy, ID e alias storici, import malformato, migrazione, chiusura improvvisa, file corrotto, recovery, copia campagna, scoperte Party, cassa, profili normale/Test e PC/telefono separati |
| Online | Master/Co-Master/Player, account distinti, ruoli e revoche, richieste duplicate/ritardate, disconnessione a metà transazione, reconnect, messaggi, inviti, gruppi, chat private, scambio, identità ospite/passkey |
| VTT | Ogni asset e scena nuovi, top-down, esagoni, scala/snap, griglia on/off, Master/Co-Master, blocco Player, token, collisioni, spawn, raggiungibilità, porte/oggetti, fog, informazioni segrete, cambio scena, reconnect |
| Ricordi | Colpo finale e morte confermata, KO escluso, resurrezione/Rebirth, note/link, Ispirazioni, duplicati e layout persistente |
| UI e dispositivi | Schermate modificate e principali su desktop/tablet/mobile, overflow, leggibilità, touch, menu, tema/zoom, accessibilità, animazioni, avvio e navigazione reale |
| Installazione/aggiornamento | Upgrade da versione stabile, rollback/recupero, aggiornamento interrotto, file obsoleti soltanto del runtime riconosciuto, firma, artifact, Windows normale/Test separati, log offline coerente, download anonimi |

Crea `integration_test/` se mancante e aggiungi i test di flussi completi, con SDK integration_test nelle dev_dependencies solo se necessario, senza dipendenze inutili. Conserva test validi. Esegui la suite completa per una release: uno shard saltato, test omesso o suite parziale non significa suite verde. Testa anche Windows/Chrome/Android e altre piattaforme pubblicate effettivamente, in funzione degli strumenti disponibili. Suite mirate per iterazione, completa prima del rilascio.

### R25.4 — Bug fix profondo: ciclo obbligatorio

Per ogni bug crea ID, gravità (P0 critica: perdita dati/sicurezza/crash bloccante; P1 alta: regola errata, funzione critica rotta, corruzione/doppia transazione; P2 media: funzione degradata; P3 bassa: difetto di rifinitura), versione/SHA, ambiente, passi minimi di riproduzione, risultato atteso secondo fonte, risultato effettivo, log/seed/catture senza dati privati, componenti coinvolti e rischio. Cerca la causa radice, non mascherare il sintomo. Riproduci prima con test che fallisce, quando possibile; se non riproducibile, raccogli evidenze e non inventare il fix. Correggi nel modulo autorevole, senza cambiare regole o dati fuori ambito. Aggiungi regressione, casi negativi e confinanti, prova percorsi indiretti. Ripeti test mirati, test d'integrazione, suite e controllo manuale. Misura l'impatto su performance/sicurezza/salvataggi. Registra causa, commit del fix, risultati prima/dopo e prova di chiusura. Se ricompare, riapri e indaga. Non disabilitare test, abbassare asserzioni, aggiungere catch vuoti, ignorare errori o aumentare timeout alla cieca per ottenere verde. Correggi aspettative dei test solo con regola autorevole e motivazione esplicita.

### R25.5 — Prove multiplayer e sicurezza reali

Per le versioni con modifiche online o dipendenze coinvolte prova realmente almeno tre account/client distinti, e Master/Co-Master/Player, su ambiente autorizzato isolato. Esegui scenari sincronizzati, disconnect/reconnect, ritardo/replay, ordine invertito, cambio Fight, cambio campagna, permessi e tentativi non autorizzati anche direttamente lato server, account cancellato, amicizie reciproche, DM, gruppi, scambi e crafting, VTT, fog, ricordi e premi. Non promuovere a "verificato online" un test fixture o una connessione simulata. Se la prova necessaria non è disponibile, sospendi la relativa release. Non usare staging come produzione. Test di sicurezza senza dati o credenziali pubblici.

### R25.6 — Release gate tecnico e non aggirabile

Prima di pubblicare o avviare procedure che pubblicano automaticamente:

- Chiudi i bug rilevati irrisolti pertinenti e completa ogni controllo necessario. Nessun P0/P1 aperto; per qualsiasi altro difetto irrisolto mantieni sospesa la pubblicazione secondo AGENTS, salvo decisione esplicita dell'utente compatibile con sicurezza e integrità. Problemi noti storici non ignorati: tracciarli e concordare ambito, non promuovere bug critici. Nessun test necessario saltato o falsamente dichiarato. Una CI verde non sostituisce la verifica funzionale/visiva.
- Implementa o rafforza un gate fail-closed in CI e negli script esistenti. In questo archivio `.github/workflows/build_distribution.yml` esegue analisi e suite/shard; `.github/workflows/public_downloads.yml` può attivarsi automaticamente dopo una run riuscita oppure manualmente. Verifica anche `play_web.yml`, macOS, workflow download/sito, workflow Windows Test e script di pubblicazione: nessun percorso alternativo, re-run o dispatch deve aggirare il gate. Non scambiare successo build per autorizzazione pubblicazione.
- Separare candidate/test da produzione. Per ogni piattaforma pubblicata richiedi evidenze specifiche. Ricevuta QA strutturata versionata (es. `docs/qa/RELEASE-<versione>-<SHA>.md` e JSON di manifest/check), legata al commit esatto dei sorgenti e ai risultati effettivi. Identificare version/SHA, run IDs, suite/shard, bug aperti, prove manuali, multiplayer dove richiesto, migrazioni, prestazioni, hash degli artifact, firma e log. Verifica l'origine delle ricevute, non accettare un file arbitrario o una spunta autoattestata come sostituto delle prove.
- Il gate deve controllare assenza di errori critici, risultati richiesti, integrità, corrispondenza SHA/versione e approvazioni effettive; proteggere l'ambiente di pubblicazione con controlli autorizzati. Se manca un dato necessario, fallire chiuso e conservare la release stabile. Non cambiare autorizzazioni di pubblicazione esistenti senza consenso.
- Ricompila quando cambia il codice dopo un fix; non riutilizzare certificazione di SHA diverso. Ripeti le verifiche pertinenti sui nuovi pacchetti, comprese prove native e visive. Controlla hash e log corrispondenti al commit compilato. Testa anche il gate stesso: SHA diverso, ricevuta mancante, test fallito, run incompleta, firma errata e pubblicazione manuale senza prove devono essere rifiutati.
- Non interrompere gli altri lavori autorizzati per un problema isolato; ma non distribuire una candidata non certificata. Se mancano SDK, spazio, account, device, rete, asset o permessi, registra esattamente il controllo bloccato, continua il QA possibile e non fingere successo.

### R25.7 — Report a ogni versione

Aggiorna il registro bug, lo stato Rinascita e il changelog con difetti risolti e verifiche effettive. Riporta bug trovati, gravità, cause, fix, regressioni, test pass/fail/skip, suite non eseguite, commit, limiti, prestazioni, dispositivi/client, stato pacchetti e pubblicazione. Mantieni un elenco di bug aperti con prossimo passo. Un aggiornamento si definisce verificato soltanto quando il gate richiesto passa. Una candidata può esistere per QA senza essere presentata come release pronta. Nessuna promessa di assenza assoluta di bug: documenta la copertura e i limiti.

## R26 — Build e distribuzione professionale

Dopo R25, prepara Windows normale con EXE, runtime e ZIP, APK release con firma stabile, Web e piattaforme supportate secondo disponibilità (compresi macOS/iPad/iOS dove già previsti). Cartella `C:\Oculum App\oculum\build\distribution`. Non creare nuova firma Android se la stabile esiste; verifica compatibilità di aggiornamento. Conserva versioni precedenti, verifica manifest, SHA-256, contenuto ZIP/runtime, avvio, installazione, download anonimo e aggiornamento incrementale. Dal 12 dicembre 2026 il giocatore ha ritirato Windows Test dalle nuove distribuzioni. Conserva gli archivi storici e le prove automatiche in profili isolati. Tutti gli artifact riusciti autorizzati disponibili come download pubblici senza login, menu web soltanto e senza traffico Supabase inutile. Mantieni log cumulativo fino alla grande espansione secondo AGENTS (non anticipare transizione); esegui `python scripts/sync_cumulative_update_log.py`, commetti asset offline; log appare una volta per versione e si chiude con clic fuori. Aggiorna `docs/ULTIMO_AGGIORNAMENTO.md` fedele ai conteggi. Distingui build, avvio reale, installazione, CI, pubblicazione, download, prova online: non usare uno come prova dell'altro. Non revocare rinvii precedenti implicitamente. Nessun download sostituito prima delle verifiche.

## R27 — Sequenza operativa e definizione di completamento

A. Fondamenta: memoria, baseline, backup, arretrati, rimozione sicura minigiochi, bug critici, QA e gate di release. B. Motore: regole, parser, combattimento, sincronizzazione, simulazione, refactoring. C. Giocatore: UX, tutorial, razze, background, Titoli d'Azione, tecniche, scheda. D. Master: VTT, esagoni, revisione mappe, Atlante, scene e interazioni, Fight Creator. E. Mondo: bestiario, IA/Boss, Occhi, ricordi, diario, economia/reputazione, progressione, esplorazione. F. Social e multiplayer. G. Artwork, audio, manuale, performance e accessibilità. H. Certificazione, distribuzione e rapporto. Applica R25 durante ogni fase e prima di ogni versione; non rinviarlo alla fase H. Parallelizza solo compiti indipendenti e integra senza conflitti.

Il lavoro non è completato finché i requisiti non hanno prove e l'utente non riceve un quadro fedele. In particolare: due minigiochi effettivamente rimossi, Oculus e GDR intatti, salvataggi compatibili; tutorial/razza/background/Titoli/Skill realmente utilizzabili; formule coerenti e parser reale; tutte le mappe canoniche top-down ed esagoni piccoli rimovibili da Master/Co-Master; biomi e regni coperti con mappe/scene/Fight realmente giocabili; Monster Book e IA coerenti; ricordi corretti, social e privacy, reputazione locale e sconti senza duplicazioni; prestazioni misurate; gate QA superato; pacchetti integri e verificati. Ogni attività deve avere un criterio di accettazione concreto. Se mancano artwork o scelte, distingui provvisorio, realizzato, approvato, verificato e pubblicato.

Rapporto finale (e checkpoint di ogni versione): modifiche, bug e prove, regole preservate, decisioni e proposte, file/commit/run, suite passate/fallite/non svolte, prove multiplayer reali, memoria/avvio/rete/spazio prima/dopo, conteggi verificati di mappe originali, scene, Fight, background, stili, Titoli, Skill e varianti, artwork completi/mancanti/da approvare, limiti e prossimi passi, percorsi distribuzione. Non inventare numeri o dichiarare pianificato come completato.

**Libertà di miglioramento:** individua e risolvi altre criticità rispettando le decisioni e la lore. Non aggiungere funzioni senza scopo. Fai sembrare Oculum un prodotto costruito e mantenuto da professionisti: qualità, originalità, cura, libertà creativa, sicurezza e risultati verificati, non semplicemente una lunga lista di feature. Conserva Oculum normale come GDR, Oculum RL indipendente.

## Protocollo operativo di sviluppo e controllo del 12 dicembre 2026

Il riferimento operativo di R00, R24 e R25 è [Oculum Development Studio](STUDIO.md). Il [registro di lavoro](STATO-RINASCITA.md) e lo [stato leggibile dalla CI](STATO-RINASCITA.json) tengono separati i requisiti, le implementazioni, le prove e i rinvii. Le [fonti](FONTI-RINASCITA.json) documentano i file ricevuti prima di questa integrazione. Le proposte economiche allegate a R21 restano da confermare.

Per ogni candidata eseguire revisione indipendente e CodeRabbit, riprodurre le anomalie, correggerne la causa e ripetere revisione e regressioni. Registrare nel [registro QA](VERIFICHE-STUDIO.md) SHA, ambiente e limiti. Verificare su Oculum Web con Playwright il tutorial, il combattimento, i mercati, il tavolo virtuale e le parti modificate. Esaminare schermate, console ed eventi. Analizzare il codice con Dart e Flutter, verificare le API con Context7 e controllare il multiplayer con diagnostica Supabase in lettura. Usare GitHub per revisioni e controlli obbligatori, Figma per la progettazione, ImageGen per le proposte grafiche e Sentry solo con accesso autorizzato agli eventi esistenti. Nessuna attivazione automatica di telemetria, spese o scritture in produzione. Ogni canale di pubblicazione richiede la prova della stessa versione. Una verifica obbligatoria fallita o mancante sospende la distribuzione pubblica.
