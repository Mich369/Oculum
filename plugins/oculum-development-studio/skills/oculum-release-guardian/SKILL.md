---
name: oculum-release-guardian
description: Verificare eleggibilità e consegna di una candidata esatta di Oculum normale distinguendo QA, revisione, build, pacchetti, CI e download pubblici anonimi.
---

# Candidata e consegna

Leggi [AGENTS.md](<C:/Oculum App/oculum/AGENTS.md>), [CAPITOLATO](<C:/Oculum App/oculum/docs/rinascita/CAPITOLATO-RINASCITA.md>), [STATO](<C:/Oculum App/oculum/docs/rinascita/STATO-RINASCITA.md>), [pubblicazione GitHub](<C:/Oculum App/oculum/docs/PUBBLICAZIONE_GITHUB.md>) e [registro cumulativo](<C:/Oculum App/oculum/docs/REGISTRO_AGGIORNAMENTI.md>). Conserva ogni rinvio esplicito ancora aperto: un gate tecnico positivo non è un nuovo via libera dell'utente.

Prima di ogni versione esegui la revisione indipendente e quella obbligatoria di CodeRabbit. Segui i [comandi di revisione](../../references/runner.md#strumenti-collegati), riproduci ogni segnalazione e ripeti i controlli dopo i fix. Verifica su GitHub lo stato delle discussioni e il risultato sul commit esatto. Mantieni sospesa la pubblicazione se la revisione manca o fallisce.

Identifica il commit completo della candidata e il run reale. Per le prove remote usa gli adapter in lettura.

```powershell
python plugins/oculum-development-studio/scripts/oculum_studio.py release-guardian --gate-command review --sha SHA40 --execute
python plugins/oculum-development-studio/scripts/oculum_studio.py release-guardian --sha SHA40 --source-run-id RUN_ID --execute
```

I valori vanno sostituiti con quelli reali. Il comando delega al vero `scripts/oculum_release_gate.py`, propaga il risultato e non pubblica né sigilla ricevute. Non costruire JSON di approvazione per aggirare QA o CodeRabbit. Indisponibilità, autenticazione mancante, review non superata e prove discordanti restano blocchi.

Prima della distribuzione verifica le parti cambiate e i percorsi critici su desktop/tablet/telefono, correggi i bug e ripeti sui pacchetti ricompilati. Prepara tramite `scripts/build_local_app_candidate.ps1` una nuova cartella in `build/distribution`: Windows e Windows Test con runtime in cartelle separate, i due ZIP separati e APK firmato con certificato stabile e numero Android corretto. Controlla prima spazio, processi e lock, senza cleanup; preserva vecchi pacchetti, rollback, salvataggi e personalizzazioni. Il runner del plugin non avvia una build.

Aggiorna il registro cumulativo e ULTIMO_AGGIORNAMENTO con conteggi verificati; esegui `python scripts/sync_cumulative_update_log.py` e includi l'asset offline. La transizione a log separati resta quella stabilita in AGENTS. La pubblicazione legge il log del commit compilato.

Solo dopo il via libera già applicabile e i controlli richiesti verifica commit degli artifact, integrità, download senza login, pagina download e menu web; tutti gli artifact riusciti devono avere la rispettiva consegna pubblica. Windows Test rimane distinto e il menu resta solo web senza traffico Supabase. Non dichiarare distribuzione conclusa da un ZIP locale o una CI verde. Riporta cosa cambia, cosa è modificabile e ogni verifica non svolta. Il [riferimento del runner](../../references/runner.md) definisce le prove senza confonderne gli ambiti.
