---
name: oculum-playtester
description: Eseguire prove funzionali e visive di Oculum normale su desktop, tablet e telefono con browser QA isolato, conservando prove e limiti per dispositivo.
---

# Prove dell'app

Leggi [AGENTS.md](<C:/Oculum App/oculum/AGENTS.md>), [CAPITOLATO](<C:/Oculum App/oculum/docs/rinascita/CAPITOLATO-RINASCITA.md>), [STATO](<C:/Oculum App/oculum/docs/rinascita/STATO-RINASCITA.md>) e l'[arretrato visivo](<C:/Oculum App/oculum/docs/ARRETRATO_VISIVO_APP_2026-11-23.md>). Per gli esiti di gioco consulta [regole](<C:/Oculum App/oculum/docs/OCULUM_REGOLE_CONFERMATE.md>) e [manuale](<C:/Oculum App/oculum/docs/manuale-consultazione.md>).

Prepara la candidata identificata dal commit completo e un server locale su loopback con dati QA isolati. Non usare il profilo dell'utente, cloud o una stanza reale come fixture automatica. Esegui:

```powershell
python plugins/oculum-development-studio/scripts/oculum_studio.py playtester --url http://127.0.0.1:8765 --source-commit SHA40 --isolated --output build/development-studio-20261212/browser-01 --execute
```

Sostituisci `SHA40` con il commit reale e usa una cartella nuova. L'adapter richiama il vero `scripts/qa_oculum_browser.cjs`; assenza dello script, dipendenze mancanti, timeout o exit nonzero restano visibili. Leggi il report e le schermate prodotte. Per un'esplorazione aggiuntiva usa Playwright MCP disponibile con snapshot, resize e screenshot, mantenendo contesto e dati isolati.

Sulle parti modificate e sui percorsi critici prova avvio senza login, apertura scheda, editor, ritorno e annullamento, overflow, target cliccabili e conservazione dei dati. Verifica desktop 1440×900, tablet 768×1024 e telefono 390×844; poi i breakpoint pertinenti al bug. Una schermata acquisita senza controllo dell'esito non è una prova passata.

Registra candidata, percorso, viewport, azione, atteso, osservato e file di prova. Le viewport mobile non certificano APK installato o telefono reale; la prova online a tre sessioni è separata. Dopo una correzione ricompila la candidata quando cambia l'app e ripeti le verifiche pertinenti sui nuovi pacchetti. Il [riferimento del runner](../../references/runner.md) distingue tutti gli stati.
