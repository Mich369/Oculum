---
name: oculum-bug-hunter
description: Riprodurre e correggere bug di Oculum normale con traccia sorgente, fixture isolate e regressioni mirate su salvataggi, editor e combattimento.
---

# Ricerca e riproduzione dei bug

Leggi [AGENTS.md](<C:/Oculum App/oculum/AGENTS.md>), [CAPITOLATO](<C:/Oculum App/oculum/docs/rinascita/CAPITOLATO-RINASCITA.md>) e [STATO](<C:/Oculum App/oculum/docs/rinascita/STATO-RINASCITA.md>), poi le [regole](<C:/Oculum App/oculum/docs/OCULUM_REGOLE_CONFERMATE.md>) e il [manuale](<C:/Oculum App/oculum/docs/manuale-consultazione.md>) pertinenti. Confronta l'anomalia con gli [arretrati verificati](<C:/Oculum App/oculum/docs/VERIFICA_ARRETRATI_APP_2026-11-23.md>) prima di aprire un duplicato.

Parti da un trigger concreto e dall'effetto atteso. Consulta le segnalazioni di CodeRabbit e GitHub sul commit esaminato. Usa Sentry solo con accesso autorizzato in lettura agli errori effettivamente registrati, senza attivare nuova telemetria. Per dubbi sulle API consulta la versione pertinente tramite Context7. Cerca sorgente e test, quindi riproduci in una fixture isolata dai profili reali.

```powershell
python plugins/oculum-development-studio/scripts/oculum_studio.py bug-hunter --query 'fightInstanceId' --test test/oculum_online_fight_restart_test.dart --execute
```

La ricerca da sola localizza codice; non dimostra un bug. Il runner esegue realmente il file scelto e conserva exit code e digest dell'output. Se il test fallisce, leggi il normale output della prova nel terminale del progetto: non cambiare un'aspettativa per farla passare prima di verificare la regola. Riduci il caso alla causa e correggi il percorso che la produce, includendo il caso legacy o duplicato se pertinente.

Controlla round-trip JSON, ID, valori personalizzati e annullamento quando la correzione tocca persistenza o editor. Per difese online tardive verifica istanza Fight, Vita, log e ricompense una volta sola. Dopo una modifica Dart usa analisi mirata e hot reload/restart via DTD se disponibile, poi verifica la schermata interessata. Usa il [runner](../../references/runner.md) per i comandi e registra distintamente riproduzione, test, UI e limiti residui. La verifica di compilazione e i pacchetti sono attività successive distinte.
