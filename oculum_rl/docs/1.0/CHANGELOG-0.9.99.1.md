# Oculum RL 0.9.99.1 · Campagna co-op

Candidata del 10 dicembre 2026. Identificatore tecnico `0.9.100+82`.

## Combattimento co-op

- Le nuove campagne a difficoltà Medio usano il numero di giocatori confermati all’avvio per calcolare Vita, rinforzi e danni dei nemici comuni della prima ondata standard. Con sei giocatori, il Campo passa da 3 a 7 nemici al piano 0 e da 7 a 16 al piano 9 nel caso provato.
- I rinforzi appaiono su punti raggiungibili e liberi. Non occupano il posto del campione o l’atrio. Il portale indica quanti rinforzi possono comparire e la missione conta quelli schierati. Il checkpoint conserva la formazione e i posti ammessi.
- Il danno dei normali colpi da mischia e da distanza contro Master e ospiti cresce del 15%, 25%, 35%, 45% o 55% con 2–6 giocatori. Il fattore resta valido per un proiettile già partito anche dopo un salvataggio o se il tiratore è sconfitto. Boss, ambienti, evocati, NPC e formule speciali seguono le proprie regole.

## Correzioni visive e di gioco

- Durante il soccorso della Brigante l’HUD alleati mostra «Open bloccata» per i due personaggi coinvolti. La disponibilità ritorna alla fine del soccorso e coincide con la regola del combattimento.
- Sistemate la sovrapposizione degli Scostubanditi al piano 8 del Campo e quella di Pustryth con un cucciolo del Divoramitù al piano 2 del Dungeon. Entrambi i casi sono coperti da prove di regressione.
- Nelle nuove campagne le formazioni standard lasciano spazio attorno ai nemici anche in solo e alle altre difficoltà. Nelle 372 formazioni Difficile controllate, le coppie già sovrapposte allo schieramento passano da 355 a zero. La disposizione delle sfide con una formazione dedicata e le istanze già salvate restano valide.
- Fayrek usa otto direzioni per riposo, guardia e impatto di Schianto del tronco e Morso Cremisi. Il Morso a Nord-Est mostra il tronco intero. Camminata Nord e Sud con sei pose ciascuna.
- Al piano 16 gli atlanti necessari compaiono insieme a ombre e barre. Durante il caricamento l’arena mostra lo stato di attesa. Nelle ali sospese il fondo regionale resta visibile finché arriva la texture dedicata.
- Il Regno Sommerso ha una texture di pietra a scala del mondo. Nelle Nuvole Rocciose la tempesta è breve, annunciata e bloccata dalle Nubi setose. I Forzieri di pietra restano parte del bioma.
- Il terminale di Resertch ha un’identità visiva elettronica in Postea. Occhi e bare di rinascita nelle nuove campagne appaiono più raramente.

## Prove già completate

- Le 2.728 ondate campionate da due e sei posti nei sei biomi accolgono tutti i rinforzi previsti, senza sovrapposizioni o punti non validi per i rinforzi. Il dialogo del portale è stato verificato in Flutter su viewport desktop, tablet e telefono.
- Superati 33 test mirati sulla nuova taratura, compresi colpi effettivi su Master e ospite, ripristino di un proiettile già in volo, pacchetti co-op affollati e HUD durante il soccorso.
- Due campagne complete sulla mappa compatta, seed 251, difficoltà Medio. Master e ospite sono arrivati vivi a fine Atto III, con entrambe le fasi di Arconte e tutte e tre le fasi di Aerovyr osservate.

| Misura sulla run compatta | Vita e rinforzi | Con la taratura dei danni |
| --- | ---: | ---: |
| Durata di gioco simulata | 495,100 s | 514,683 s |
| EXP cumulativa per giocatore | 7.929 | 7.929 |
| Obser apparsi a terra, minimo osservato | 1.268 | 1.260 |
| Saldo Obser Master / ospite | 1.674 / 2.372 | 1.781 / 2.479 |
| Pergamene apparse a terra, minimo osservato | 160 | 156 |
| Cristalli / Polvere | 39 / 37 | 39 / 37 |

Sulla geometria sospesa usata nella nuova campagna abbiamo completato altre due run con lo stesso seed. Entrambi i giocatori sono arrivati vivi ad Aerovyr. Sono state osservate le due fasi di Arconte e le tre di Aerovyr.

| Misura sulla run sospesa | Vita e rinforzi | Con la taratura dei danni |
| --- | ---: | ---: |
| Durata di gioco simulata | 891,933 s | 881,133 s |
| EXP cumulativa per giocatore | 8.467 | 8.496 |
| Obser apparsi a terra, minimo osservato | 1.498 | 1.471 |
| Saldo Obser Master / ospite | 2.448 / 2.472 | 2.476 / 2.524 |
| Pergamene apparse a terra, minimo osservato | 108 | 114 |
| Cristalli / Polvere | 41 / 40 | 41 / 40 |
| Rianimazioni del Master | 1 | 5 |

Sono campioni del motore locale con due profili isolati e opzioni di gioco identiche. Le due geometrie hanno dato variazioni di durata opposte. Il saldo incorpora spese e ricompense. I drop raccolti nello stesso istante possono sfuggire al conteggio a terra. La prova su due dispositivi resta sospesa.

## Stato della consegna

Per la prima candidata sono stati compilati Windows, Windows Test, Android e Web. La revisione con la separazione estesa delle formazioni è in collaudo. Verificati gli archivi Windows separati, firma e versione dell’APK e contenuto dello ZIP Web. Nel Web compilato abbiamo aperto una nuova run e la mappa a 1280×800, 820×1024 e 390×740. La prova telefono è un controllo del viewport.
