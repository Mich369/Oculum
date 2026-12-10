# Rinascita — catalogo condiviso prima della rimozione dei minigiochi

Verifica aggiunta dall’utente il 10 dicembre 2026: il Monster Book e i dati Oculus ancora necessari al GDR devono essere indipendenti dal vecchio Dungeon e dal Cammino dell’Eroe. Gli ID di mostri e bottini sono riferimenti persistiti e restano invariati. Questo passaggio riguarda l’estrazione e la compatibilità; gli altri sistemi del capitolato Rinascita restano attività distinte.

| Requisito | Stato | Implementazione e prova |
|---|---|---|
| Grafo delle dipendenze prima delle modifiche | Verificato | `build/rinascita-catalogo-20261210/AUDIT-GRAFO-CATALOGO.json`: 67 file condivisi, 63 part, 14 semi di mostri e 12 ruoli di tecniche. |
| Fight Creator prima dello spostamento | Passato | 12 test; il file coincide con il blob del riferimento pubblico `7e5020c6`. Log `FIGHT-CREATOR-PRIMA.log`. |
| Catalogo fuori dalle directory dei minigiochi | Implementato | `lib/catalog/monsters/`; semi storici nello stesso catalogo e regole pure in `lib/game/oculus_rules.dart`. Cinque export compatibili mantengono un’unica definizione e uno stato condiviso. |
| ID, dati, bottini e asset conservati | Verificato | Snapshot prima/dopo identico: 1.292 mostri, 1.856 riferimenti drop. Nessuna rinomina degli ID storici `hero_path_…` o `hero_path:…`; 56 riferimenti asset conservati. |
| Strumenti artistici ancora collegati al catalogo | Verificato | Tre lettori Python usano il percorso canonico con fallback per checkout storici. Sette test passati; il controllo dei ritiri prima falliva sullo shim. |
| Scoperte e cassa conservate nel salvataggio | Verificato localmente | Quattro regressioni fallivano prima e passano dopo la correzione di salvataggio/ricaricamento. Cinque ulteriori prove coprono recupero con nuovo ID campagna, annullamento, cambio campagna durante la conferma ed eliminazione isolata con successivo riavvio da disco. Gli ID di mostri, oggetti e bottini restano invariati. |
| Fight Creator dopo e regressioni pertinenti | Passati | Fight Creator 12/12 prima e dopo. Complessivamente 86 verifiche Flutter pertinenti superate fra suite e retest mirato: catalogo, personalizzazioni, voci ritirate, bottino, campagne, regole Oculus, log ed effetti. Analisi statica senza segnalazioni. |
| Campagna storica nell’edizione Test | Copia pronta, prova nativa da eseguire | Backup autentico del 28 novembre: cinque campagne; campagna selezionata con 17 schede e 33 oggetti. Copia NTFS indipendente in `build/rinascita-catalogo-20261210/campagna-storica-test`, profilo Test e rete isolati. |
| Scoperte pregresse non vuote | Prova controllata distinta | Nei nove campioni autentici esaminati non risultano scoperte Party pregresse non vuote; l’utente non conosce un altro backup. La fixture positiva sarà indicata come controllata, separata dalla prova autentica. |
| Nuovi pacchetti Windows normale/Test, ZIP e APK | Da compilare e verificare | Nuova cartella in `build/distribution`, senza sostituire i pacchetti precedenti; preflight di spazio, processi, lock, profili e firma. |
| GitHub e CI | Preparati | Ramo `codex/oculum-preflight-rinascita-catalogo-20261210`: verifica il commit senza attivare la pubblicazione automatica dei pacchetti. Il push ordinario può pubblicare release; il rinvio storico su lotti e nomi resta da riconciliare prima di quella pubblicazione. |
| Rimozione dei due minigiochi | Non eseguita da questo passaggio | Restano protetti i dati condivisi e gli asset ancora referenziati, anche quando il percorso contiene `oculum_dungeon`. La rimozione dipende dalle prove precedenti. |

Le copie QA contengono dati privati e restano fuori da Git, release e artifact pubblici. Non confondere test locali, prova nell’app Test, integrità dei pacchetti, CI e download pubblici.

La prima suite estesa ha identificato un’aspettativa preesistente errata su Fayrek: Morso cremisi e Guardia ferina hanno solo I, come i preset e il manuale. È stato corretto il controllo, conservando vuoti gli slot II/III e senza aggiungere forme. Nel nuovo test del ciclo di vita, due attese sono state adeguate alla creazione già prevista della cassa vuota della campagna attiva; i confronti integrali di contenuti e ID restano presenti. Le due parentesi mancanti segnalate dal linter nel controllo degli effetti sono state aggiunte senza cambiare comportamento.

Le prove ripetibili sono in `build/rinascita-catalogo-20261210`: `FIGHT-CREATOR-PRIMA.log`, `REGRESSIONI-FINALI.log`, `CAMPAGNE-CICLO-VITA-GREEN.log`, `ANALYZE-FINALE.log`, `CONFRONTO-CATALOGO.json` e `PYTHON-CI-COMMAND.log`. Per la scelta del ramo CI e il rinvio della pubblicazione consultare `GITHUB-AUDIT.json`. Il runbook storico `scripts/commit_oculum_patch_no_build.ps1` resta protetto e non è adatto a questa migrazione.

Restano personalizzabili dagli editor esistenti nomi e descrizioni dei mostri, categorie, punti deboli e resistenze, bottini, statistiche delle schede, abilità con costi, durata e bersagli, equipaggiamento e immagini personali. Le definizioni del catalogo non sostituiscono le personalizzazioni JSON salvate.
