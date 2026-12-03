# Difese tardive dopo il riavvio di una Fight

## Difetto riprodotto

Riavviando lo stesso incontro con gli stessi partecipanti, le richieste ordinarie rimanevano pendenti mentre cambiava `fightInstanceId`. Le difese locali e le risposte ricevute confrontavano incontro e partecipanti senza confrontare quell’istanza. Tre regressioni hanno riprodotto l’accettazione della vecchia richiesta prima della correzione: Master, Player e risposta remota duplicata. Il log è `build/qa-fight-restart-20261203/PRIMA-DEL-FIX-R2.log`.

## Correzione

- L’avvio chiude le richieste pendenti precedenti; lo storico delle risoluzioni resta conservato e viene marcato come appartenente alla Fight chiusa.
- Ricezione, difesa locale, reinvio e continuazioni dopo un’attesa controllano le istanze dei partecipanti prima di modificare risorse, danno, effetti e contributi alle ricompense. La guardia precede anche l’elaborazione delle ricevute di Azione/Reazione.
- Le richieste legacy vengono legate ai token precedenti prima di sostituire gli snapshot, compresi gli incontri non selezionati. Un token sorgente non ancora arrivato conserva il fallback già esistente.
- Le nuove attese Pawn salvano il contesto della Fight. Risultati obsoleti, anche dopo timeout e recupero, non applicano Vita e liberano soltanto la propria richiesta e i propri timer. Il controllo si applica anche ai riflessi.
- Contrattacchi, riflessi, Corruzione e Guardia Reale ricontrollano la Fight dopo le rispettive attese. La validità usa i token dell’incontro della richiesta, anche se la selezione visibile cambia.

## Verifiche locali

- 64 test passati nell’insieme di dieci file: 11 nuove regressioni e i test esistenti di consegna, danno, Pawn, Core, contrattacco, Re Goblin, Corruzione e log cumulativo. Prova in `build/qa-fight-restart-20261203/TEST-VERIFICA-FINALE.log`.
- Analisi statica di cinque file applicativi e due file di test: nessun problema. Prova in `ANALYZE-VERIFICA-FINALE.log`, nella stessa cartella.
- Registro cumulativo sincronizzato con `python scripts/sync_cumulative_update_log.py`; verificata la corrispondenza con l’asset offline e il comportamento del popup su telefono e desktop.
- Asset esistenti riusati con `--no-test-assets`. Verificate integralmente le 5.363 coppie protette, 10.726 file: SHA-256, dimensioni, identità NTFS e date invariati; nessuna immagine scritta o eliminata. Prova in `ASSET-PROTETTI-VERIFICATI.json`.

L’ultima aggiunta al controllo interno del tiro di resistenza alla Corruzione ha una verifica mirata separata, registrata nella ricevuta conclusiva della stessa cartella QA.

## Compatibilità e limiti

Non cambiano le formule di combattimento. Abilità, costi, durata, bersagli, effetti, valori Pawn, immagini e impostazioni personali continuano a usare gli editor e il JSON esistenti. I dati dei profili reali e i pacchetti precedenti non sono stati modificati.

Le vecchie richieste Pawn persistite prive del nuovo contesto conservano il fallback precedente: il legame con la Fight può essere verificato soltanto quando è disponibile. Le nuove attese lo salvano esplicitamente.

Sono prove locali isolate con trasporti simulati. Restano da eseguire le tre sessioni online indipendenti, l’installazione su telefono, la nuova candidata Windows normale/Test e APK, CI e pubblicazione. Nessuna build o rimozione è stata avviata: la capacità disponibile su C: resta inferiore al preflight della candidata.
