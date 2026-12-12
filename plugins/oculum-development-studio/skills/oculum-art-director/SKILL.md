---
name: oculum-art-director
description: Verificare e dirigere l'arte di Oculum normale conservando canone, scelte approvate, ID e superfici distinte di desktop, telefono, reliquie e mostri.
---

# Direzione e integrità dell'arte

Leggi [AGENTS.md](<C:/Oculum App/oculum/AGENTS.md>), [CAPITOLATO](<C:/Oculum App/oculum/docs/rinascita/CAPITOLATO-RINASCITA.md>), [STATO](<C:/Oculum App/oculum/docs/rinascita/STATO-RINASCITA.md>), [lore visiva](<C:/Oculum App/oculum/docs/OCULUM_LORE_VISIVA.md>), [diciture utente](<C:/Oculum App/oculum/docs/DICITURE_UTENTE_2026-10-27.md>) e [Visual Bible](<C:/Oculum App/oculum/design/OCULUM-VISUAL-BIBLE.md>). Usa Rame fatato e il riferimento Expressive Ink approvato pertinente; le ricevute e le scelte più recenti prevalgono su raccomandazioni storiche.

```powershell
python plugins/oculum-development-studio/scripts/oculum_studio.py art-director --report build/development-studio-20261212/art-prima.json
```

Il runner legge le vere mappe runtime approvate, conserva l'associazione superficie/ID e calcola SHA, dimensioni e alpha dichiarato dall'header. Il confronto `--baseline` rileva sostituzioni e scambi fra due ID. Non effettua decoding, generazione né copie di asset: una ricevuta integra non certifica qualità pittorica.

Prima di usare imagegen per le tavole richieste cerca export, gallerie e ricevute già esistenti. Ispeziona le immagini effettive e confronta contorno, masse d'ombra, anatomia, palette, bordi e ritaglio nella UI. Progetta in Figma i riferimenti di impaginazione modificabili se pertinenti. Tieni separati desktop, telefono e reliquia, incluse le quattro superfici di Senka. Conserva fallback e precedenza delle immagini personalizzate. Nel Monster Book usa soltanto gli sfondi delle pagine secondo le regole, senza ritratti.

Quando la scelta è delegata, scegli e registra la delega senza chiedere nuovamente. Per una scelta aperta mostra la tavola prima delle opzioni. Una revisione non sostituisce un approvato prima della relativa scelta. Consegna nuovi asset nel formato previsto dal progetto, verifica decoding con strumenti presenti e ritaglio stretto/ampio, aggiorna ricevuta e test di ID/mappa runtime. Riporta modificabilità degli editor e personalizzazioni conservate. Il [runner](../../references/runner.md) documenta esattamente cosa verifica.
