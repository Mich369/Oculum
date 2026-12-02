# Collaudo Ponte 13 bugfix · 0.9.83

## Campagna con input automatizzati al motore

| Seed e difficoltà | Risultato | Configurazione |
| --- | --- | --- |
| 3690 Caramella · Molto facile | Vittoria su 36 piani, Arconte in due fasi e Aerovyr in tre | Mappa sospesa a otto direzioni della UI; cammino, scatti, attacchi, mercanti e interazione con portali. |
| 67 · Molto facile | Raggiunto il piano 5 | Mappa speciale corrente, input reali al motore. Prova circoscritta dei primi cinque portali. |
| 76 · Facile | Raggiunto il piano 5 sulla mappa sospesa. Vittoria della campagna Postea con la geometria esplorativa precedente. | Entrambe le prove usano comandi di movimento e combattimento al motore. |
| 3 Inferno · Difficile | Raggiunto il piano 5 sulla mappa sospesa. Vittoria con la geometria esplorativa precedente. | Boss profondo al piano 3 e portale raggiunto sulla mappa attuale. |
| 3690 Caramella · Molto facile | Vittoria, Arconte in due fasi e Aerovyr in tre | Geometria esplorativa precedente. |
| 72241 Postea · Oculum | Lo script automatico è stato sconfitto al piano 4 | Geometria esplorativa precedente. Riscontrata sconfitta in combattimento. |

In Medio, il seed 3690 è arrivato al piano 6 sulla mappa sospesa. Verificati 1.000 layout iniziali sulla mappa di produzione. La verifica geometrica conferma la raggiungibilità del Fight, del portale e dei banchi. In 16 seed il giocatore automatico ha raggiunto a piedi il banco e la Pittrice e ha ripercorso il tragitto indietro.

## Modalità e regressioni mirate

- Boss Rush, seed 13 Campo, dal checkpoint di preparazione sul piano 13. Ingresso a piedi, tre scontri con IA attiva e 11 attacchi ordinari. Ricaricata la run durante Ombra. Ottenuti un livello e una Dust, una sola volta.
- Mano di Madre Natura, seed 456 Difficile, da checkpoint preparato sul piano 24. Confermati 0,9 s di preavviso, prosecuzione dopo ripristino, danno se si resta nel cerchio e fuga con input reali del motore.
- Atto segreto con 33 avanzamenti, 12 boss e le fasi di Iridefice. Il driver prepara gli stati di vittoria dei combattimenti e attraversa fisicamente i varchi.
- Co-op simulata, seed 251. Movimento dell’ospite e fusione ripresa dopo il ripristino una sola volta con gradi 12 e 4 e due cariche Stareyes. Il caricamento di un checkpoint col tipo di campo errato restituiva un errore Dart. Dopo la correzione rifiuta quello stato e riprende al checkpoint sano successivo.
- Tutti contro tutti con azioni del guest e server simulato. Verificati movimento, mercato, ripresa e sei harness locali. Un acquisto ripetuto ha prodotto un solo addebito.

- Boss Rush co-op, seed 1011585. Da un checkpoint preparato l’impostore compare con i due giocatori in posizioni separate. Il Re Goblin è stato sconfitto con tre attacchi, seguiti dalla riapertura del portale. Provati i premi per entrambi e il ripristino senza duplicazioni.

## Prove della distribuzione

Compilazioni e controlli locali di Windows, Windows Test, APK debug e Web. Le ricevute della suite, dei pacchetti e della prima partita in Chrome sono nella cartella della distribuzione. Co-op tra due dispositivi ancora rinviata. Pubblicazione GitHub fuori da questo collaudo locale.

Suite Flutter sul codice integrato: 1188 test superati e 1 saltato. Chrome con profilo pulito ha aperto il piano 0 da Gioca subito, seed 1854111957. Movimento di 2,71 m, frecce 12 → 11 e mappa visibile. Nessuna eccezione Dart o JavaScript emersa durante questa prova.

Indici Windows verificati per SHA-256 e intervalli dei dati compressi. Dal Ponte 12 il delta locale comprende 2 file e 6684297 byte per Windows, 2 file e 6686544 byte per Windows Test.
