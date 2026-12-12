---
name: oculum-map-validator
description: Controllare catalogo, integrità, griglia esagonale, scala e leggibilità delle mappe di Oculum normale, distinguendo metadati da verifica visiva top-down.
---

# Mappe e movimento

Leggi [AGENTS.md](<C:/Oculum App/oculum/AGENTS.md>), [CAPITOLATO](<C:/Oculum App/oculum/docs/rinascita/CAPITOLATO-RINASCITA.md>), [STATO](<C:/Oculum App/oculum/docs/rinascita/STATO-RINASCITA.md>), [regole](<C:/Oculum App/oculum/docs/OCULUM_REGOLE_CONFERMATE.md>), [manuale](<C:/Oculum App/oculum/docs/manuale-consultazione.md>) e [canone visivo](<C:/Oculum App/oculum/design/OCULUM-VISUAL-BIBLE.md>).

```powershell
python plugins/oculum-development-studio/scripts/oculum_studio.py map-validator --report build/development-studio-20261212/mappe-01.json
python plugins/oculum-development-studio/scripts/oculum_studio.py bug-hunter --query 'oculumVttDistanceCells' --test test/oculum_vtt_core_test.dart --execute
```

Il primo comando estrae le mappe effettive e la factory da `lib/src/main/oculum_vtt.dart`, controlla metadata hex, scala positiva e tavole referenziate. Leggi il risultato rispetto alle regole: oggi le mappe pronte partono con esagoni e 2 metri per passo, ma i valori restano modificabili dal Master. Il secondo esegue la regressione geometrica già presente.

Apri le immagini identificate dagli SHA e controlla vista dall'alto, proporzioni, coperture, passaggi e leggibilità. Non dichiarare camera top-down, assenza di prospettiva o percorribilità da header o metadata; quando non puoi vedere la tavola marca il punto non verificato. Verifica tutte e sei le tavole correnti, conservando le aree storiche e le scelte autoriali.

Nella UI controlla che griglia, snap, misure e pedina condividano i centri su desktop/tablet/telefono; che riaprire la stessa tavola conservi pedine e annotazioni; che un'altra scena non mantenga per errore la vecchia immagine. Muri, porte e personalizzazioni salvate restano del Master. Registra separatamente integrità, geometria, controllo visivo e runtime con file, commit e viewport. Per limiti degli strumenti usa il [riferimento del runner](../../references/runner.md).
