# Oculum · Salotto locale

Questa anteprima funziona sullo stesso PC con sessioni temporanee. Usa solo nomi e contenuti di prova. Chiunque sul PC raggiunga l’indirizzo locale può creare una sessione e vedere chi è presente. Ogni conversazione e la relativa segnalazione WebRTC sono riservate ai membri selezionati. Qui i nomi identificano sessioni locali senza autenticazione degli account Oculum.

1. Su Windows apri Oculum-Salotto.exe e lascia aperta la sua console. Il browser apre un indirizzo 127.0.0.1. Se necessario copia l’indirizzo mostrato.
2. Entra con un nome, poi apri un’altra sessione locale dallo stesso indirizzo in un’altra finestra. Usa un nome diverso per ogni partecipante.
3. Scegli una persona per i messaggi privati. Con ＋ crei un gruppo di 2–6 partecipanti. «Chiama» invia lo squillo. «Rispondi» entra con microfono e webcam spenti.
4. Attiva solo i dispositivi che vuoi usare. Quando provi più sessioni sullo stesso PC usa cuffie per evitare il ritorno audio. «Fissa» ingrandisce un partecipante. «Griglia» mostra tutti. «Stacca» sposta la chiamata in una finestra ridimensionabile. Il browser può richiedere l’autorizzazione per aprirla.
5. «Termina» chiude il tuo collegamento audio e video. «Esci» disconnette la sessione. Premi Invio nella console per fermare l’anteprima. La cronologia temporanea non viene salvata.

Su Windows puoi anche avviare il Salotto dal pannello Amici Oculum nella pagina Online. Usa il pulsante di riapertura dello stesso pannello per aggiungere una sessione. Il comando di arresto chiude tutte le sessioni collegate a quella finestra di Oculum. L’EXE separato avvia un Salotto indipendente. I gruppi non persistono quando le sessioni terminano. Non è stato attivato alcun servizio di chiamata tra reti diverse. Restano da verificare account, inviti remoti, autorizzazioni e blocchi, riavvio del client, dispositivi reali e reti indipendenti. Nessuna registrazione audio o video.

## Verifiche per lo sviluppo

Dalla radice del progetto usa `dart tools/oculum_calls/server.dart` per il solo server e `dart tools/oculum_calls/server_test.dart` per i casi di ammissione e instradamento. Con Playwright e Chromium disponibili usa `node tools/oculum_calls/playtest.cjs`. Il playtest avvia un server locale separato, usa tre contesti e dispositivi multimediali virtuali e chiude le sessioni alla fine. Per ricreare l’anteprima compila `tools/oculum_calls/launch.dart` con `dart compile exe` e colloca index.html, style.css, app.js e media.js nella stessa cartella dell’eseguibile.