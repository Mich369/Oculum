---
name: oculum-balance
description: Verificare coerenza di costi, forme, progressione e catalogo di Oculum normale contro le formule confermate, senza ridefinire il bilanciamento autoriale.
---

# Coerenza del bilanciamento

Consulta [AGENTS.md](<C:/Oculum App/oculum/AGENTS.md>), [CAPITOLATO](<C:/Oculum App/oculum/docs/rinascita/CAPITOLATO-RINASCITA.md>), [STATO](<C:/Oculum App/oculum/docs/rinascita/STATO-RINASCITA.md>), [regole confermate](<C:/Oculum App/oculum/docs/OCULUM_REGOLE_CONFERMATE.md>) e [manuale](<C:/Oculum App/oculum/docs/manuale-consultazione.md>). Una statistica insolita può essere una scelta autoriale; segnala la differenza e la fonte prima di proporre un nuovo valore.

```powershell
python plugins/oculum-development-studio/scripts/oculum_studio.py balance --execute
```

Il comando esegue davvero i quattro gruppi locali esistenti per audit del catalogo, coerenza dei mostri, Open e progressione. Non usa dati online, non stima vittorie e non introduce un modello alternativo di Potenza. Per casi casuali aggiuntivi usa seed fissati e controlli degli estremi; non lanciare simulazioni o servizi a pagamento.

Traccia ogni scostamento fino a formula, grado, arrotondamento, costo, forma e fonte. Nel Fight Creator usa il calcolo di Potenza già esistente; il budget scelto dal Master non è una nuova regola di difficoltà. Distingui preset del catalogo e valori personalizzati della scheda: gli aggiornamenti non sovrascrivono il JSON salvato. Conserva costi, requisiti, recuperi ed eccezioni confermate degli Open.

Una correzione di coerenza richiede il test pertinente e l'aggiornamento delle fonti se cambia una regola confermata. Un risultato locale positivo riguarda gli invarianti provati, non il divertimento o l'equilibrio di ogni Fight. Riporta campione, limiti e casi da playtest. Per dettagli e codici d'uscita leggi il [runner](../../references/runner.md).
