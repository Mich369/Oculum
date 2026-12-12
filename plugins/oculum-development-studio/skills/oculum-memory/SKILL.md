---
name: oculum-memory
description: Riprendere Oculum normale ricostruendo requisiti, arretrati, scelte e prove dal checkout canonico, senza includere Oculum RL.
---

# Continuità di Oculum

Usa questa skill quando riprendi una sessione, rispondi sullo stato del progetto o devi conservare lavoro rinviato. La root è `C:\Oculum App\oculum`; anche una skill installata in cache deve leggere le fonti da lì.

Leggi [AGENTS.md](<C:/Oculum App/oculum/AGENTS.md>), [CAPITOLATO-RINASCITA](<C:/Oculum App/oculum/docs/rinascita/CAPITOLATO-RINASCITA.md>) e [STATO-RINASCITA](<C:/Oculum App/oculum/docs/rinascita/STATO-RINASCITA.md>). Quindi consulta soltanto i punti pertinenti di [arretrati](<C:/Oculum App/oculum/docs/DA_FARE_PATCH_E_SUCCESSIVI.md>), [verifica app](<C:/Oculum App/oculum/docs/VERIFICA_ARRETRATI_APP_2026-11-23.md>) e [registro cumulativo](<C:/Oculum App/oculum/docs/REGISTRO_AGGIORNAMENTI.md>). Una voce storica non prova che il codice attuale sia ancora incompleto: confronta sorgenti, ricevute e commit.

Esegui dalla root:

```powershell
python plugins/oculum-development-studio/scripts/oculum_studio.py memory --query 'tema da riprendere'
python plugins/oculum-development-studio/scripts/oculum_studio.py status
```

La ricerca restituisce file, SHA e righe, senza diffondere il testo dei documenti. Leggi i passaggi trovati e costruisci una lista di requisiti con stato, fonte, ultima prova e prossimo passo. Conserva decisioni delegate, ID e personalizzazioni; non ricreare lotti già consegnati. Prosegui il lavoro autorizzato indipendente da una scelta ancora aperta.

Riporta separatamente implementazione, prove locali, UI, installazione, CI e pubblicazione. Questo inventario non legge né aggiorna la memoria personale di Codex; eventuali aggiornamenti di quella memoria richiedono la richiesta esplicita dell'utente. Per comandi ed evidenze leggi il [riferimento del runner](../../references/runner.md).
