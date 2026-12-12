# Oculum normale — continuità del lavoro

Chat operativa: `01a22b27-21fd-74a2-b769-72933ab400d1`. Sostituisce la chat `01a20a17-ea6d-79b0-9a4e-30f6b2b8282f`, che l’utente segnala in crash. Checkout `C:\Oculum App\oculum`, branch `codex/oculum-app-feriti-20261123`, base `8acbff52`. Oculum RL rimane all’altra chat e non è compreso nelle modifiche di questa candidata.

## Selezioni e candidata del 30 novembre

La [ricevuta](theme-art/approved-delegated-art-20261130.json) ammette 30 reliquie e 5 scene telefono su delega esplicita. Include i lotti 2238/0437 e undici reliquie prioritarie pregresse. Desktop, originali, ID, override personali, Angelico telefono e Senka preservati. Test e pacchetti sono attestati solo dalle ricevute effettive in `build/temi-integrazione-20261130` e `build/distribution`.

Restano senza nuova tavola eleggibile il Lunare (`element_pack_lunare`, chiarimento pregresso su fatine/simboli) e le scene telefono non ancora prodotte. Radice e Lume mantengono il fallback desktop; Eclissi lunare, Reliquiario solare e Vervain richiedono il controllo del fuoco previsto nelle preparazioni, senza dedurre nuovi voti.

Le tre automazioni esistenti risultano puntare alla nuova chat, con gli stessi ID e frequenze: `preparazione-dei-10-lotti-oculum` (5 ore), `10-lotti-illustrati-di-oculum` (6 ore), `rimuovi-le-proposte-mostri-rifiutate` (30 minuti). Nessuna copia creata.

## Arretrati preservati

- Gioco locale: confrontare [attività](DA_FARE_PATCH_E_SUCCESSIVI.md), [verifica app](VERIFICA_ARRETRATI_APP_2026-11-23.md), [Schivate](VERIFICA_SCHIVATE_2026-11-24.md), regole confermate e manuale con codice e prove attuali. Fight Creator/squadre, feriti 20% con Vita 25–75%, Schivate, Vantaggio/Svantaggio, Rebirth, azione gratuita, filtri Master, consumabili e pagine acquistate non vanno riclassificati come mancanti senza verifica.
- Online: tre client reali indipendenti; autorità Master, riconnessione, ordine e duplicati, aiuti in difesa, Monster Book Party, EXP/Drop, allenamento e banche isolate. Verificare ultimo colpo degli Occhi collegato alla creatura e nodo scalato con Potenza, incluso legacy/shared senza `currentHp`. Gli FX offline di Golem di Carne, Rondine e Gambio attendono prova visiva in stanza reale.
- Crafting: ricetta adattata, probabilità confermate (25% per mostro, materiali 25–75%), oggetto del fabbro rinominabile, due effetti separati e bonus +1 confermati. Prove locali e Fight online con salvataggi isolati.
- Account: Google e caricamento profilo su telefono reale, campagne dello stesso account in Altri dispositivi, bootstrap ospite/email/Google, passkey facoltative, collegamento ospite conservando ID e schede, annullamento. Simulazione e dispositivo reale restano prove distinte; Supabase Free.
- Arte: [inventario visivo](ARRETRATO_VISIVO_APP_2026-11-23.md) e JSON, gallerie `build/mostri-69-20261129/galleria` e `build/galleria-scelta-mostri-20261129/index.html`; recuperare export prima di generare. Conservare Re Goblin G/V5, voti base/I/J e skill, sei mappe esagonali e ambienti, A01–A25 e scelta runa Mammuth. Fayrek e Cinghiale Bipede già integrati. Lenti allineate fuori dal selettore, legacy conservato; Monster Book senza ritratti imposti.
- Pubblicazione: verificare l’ultimo via libera su lotti e nomi prima di push/release. La precedente sospensione resta vincolante finché non è superata da una conferma. Seguire [procedura GitHub](PUBBLICAZIONE_GITHUB.md) e `build/arretrati-20261128/release`; tenere distinti commit CI, artifact, firma/integrità, download anonimi, Pages e online reale. Restano differenziale per piattaforma/edizione, versioni saltate, cache/resume mobile, file personali e confronto assistito IA senza nuove spese o esposizione di chiavi.
- Conservazione: candidata precedente `Oculum-App-20261129-Reliquie-8acbff52`, APK 100379, da preservare. Il rollback `714d1714` resta da localizzare con prove in `build/qa-caricamento-20261129`. La chat della pulizia `01a1de0b-f530-7be0-97db-8de23be04879` è l’unico responsabile; `deferParallelCleanups` resta true. Nessuna rimozione autorizzata da questa integrazione.

## Personalizzazioni

Restano gli editor di schede, ritratto/ritaglio, temi/reliquie, dimensione/opacità/movimento, abilità (costi, durata, bersagli, effetti e azione gratuita), oggetti, consumabili, squadre e Fight Creator. I valori salvati e il JSON personale mantengono la precedenza sulle nuove definizioni di catalogo.
