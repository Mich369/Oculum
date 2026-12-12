# Bugfix Oculum — 1 dicembre 2026

## Difetti riprodotti e corretti

1. **Vita delle schede storiche inattive.** Una scheda viva senza `currentHp` entrava nella turnistica a 0 invece del massimo (64 nella regressione). Il getter ora distingue il campo assente dallo zero salvato: usa il massimo soltanto se la scheda non è a terra o morta. La scheda aperta continua a leggere il proprio controller. Il settlement EXP usa lo stesso getter: una scheda sana non riceve più il bonus per una falsa perdita di tutta la Vita.
2. **Conferma del crafting.** Dopo il tiro, la creazione poteva produrre l’oggetto anche se nel frattempo erano spariti materiali o Oculum. Ora ricontrolla scheda, ambito dei permessi, ricetta, materiali e risorsa prima di qualunque consumo. Se non bastano più, si annulla con un avviso. Il percorso normale continua a pagare una volta sola.
3. **Quantità fuori scala.** Nei campi dei materiali `1e999` e `1e307` provocavano un errore arrotondando un valore infinito. Sono controllati sia il numero iniziale sia la conversione kg→g. Si rifiuta anche un positivo che diventerebbe zero all’arrotondamento quando zero non è consentito. Virgola decimale e suffissi delle unità restano supportati.
4. **Rinnovo di consumabili personalizzati.** Azzerando nel JSON un bonus dello stesso consumabile, il rinnovo lasciava attivo il valore precedente (6 invece di 0 nella regressione). Il vecchio effetto della stessa fonte viene ora rimosso prima di applicare i nuovi valori. Le altre fonti ed effetti restano distinti.

Non sono state cambiate regole di probabilità, costi, durata o ricompense. Le correzioni applicano le regole già presenti nel manuale e nel registro delle conferme. Nessun salvataggio reale, catalogo artistico, asset approvato o file del progetto autonomo Oculum RL è stato modificato.

## Verifiche eseguite

- **44 test Flutter passati** su otto file: nuove regressioni turnistica/EXP/crafting/consumabili e test esistenti di riepilogo Mappa, crafting, fauna e ricompense. Log: `build/qa-bugfix-20261201/focused-green.log`.
- **6 test del registro passati**, compresi uguaglianza fra registro cumulativo e asset offline e chiusura del popup a 320 e 1440 px. Log: `build/qa-bugfix-20261201/version-log-green.log`.
- **Analisi statica dei cinque sorgenti e quattro file test modificati: nessun problema.** Log: `build/qa-bugfix-20261201/analyze.log`.
- Riproduzioni precedenti alla correzione: `legacy-hp-red.log` (0 invece di 64), `crafting-consumables-red.log` (bonus 6 invece di 0), `crafting-rewards-red-2.log` (falso deficit Vita, overflow e creazione senza risorse). I primi errori di accesso SDK e di fixture non costituiscono prove del comportamento dell’app.
- Review indipendente dei fallback Vita e dei controlli crafting/consumabili completata, senza nuovi problemi concreti.
- Eseguito `python scripts/sync_cumulative_update_log.py`; conservato il registro cumulativo completo dalla build `b917217d`.

La suite completa del repository, tre sessioni online indipendenti, telefono reale, avvio nativo dei nuovi binari e CI non sono certificati da queste prove locali.

## Distribuzione: capacità insufficiente prima dell’avvio

Lo script standard richiede circa **9,85 GB** per i soli prodotti finali, misurati sulla candidata precedente: EXE e runtime Windows normale/Test separati, due ZIP e APK firmato. Le copie APK intermedie possono portare il fabbisogno a circa **13,84 GB**, oltre agli altri intermedi; con 2 GiB di riserva il budget operativo minimo stimato è circa **16 GB**. Non è un limite superiore garantito della cache di compilazione.

All’inizio del lavoro erano disponibili circa 7,24 GB su C:, già insufficienti per i soli prodotti finali. La compilazione della nuova candidata non è stata avviata. Ricevuta: `build/qa-bugfix-20261201/BUILD-PREFLIGHT.json`.

La candidata completa `build/distribution/Oculum-App-20261130-Reliquie-Telefono-b754b40c` e tutti i pacchetti precedenti restano conservati. **Non contengono questi nuovi bugfix.** Nessuna pulizia, sostituzione di pacchetti, pubblicazione GitHub, release o aggiornamento dei siti è stata eseguita.

## Personalizzazioni conservate

Vita e statistiche rimangono modificabili dagli editor della scheda. Ingredienti, grammi, quantità, risultati e costi delle ricette conservano gli editor esistenti. Scorte, quantità, note ed effetti dei consumabili restano conservabili nel JSON; il rinnovo rispetta anche i bonus personalizzati portati a zero. Non sono stati aggiunti nuovi controlli di bilanciamento.
