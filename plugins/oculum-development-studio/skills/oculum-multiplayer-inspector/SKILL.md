---
name: oculum-multiplayer-inspector
description: Diagnosticare autorizzazioni, consegna, riconnessione e istanze Fight di Oculum normale con regressioni locali e ispezioni online in lettura, senza mutare Supabase.
---

# Ispezione dell'online

Leggi [AGENTS.md](<C:/Oculum App/oculum/AGENTS.md>), [CAPITOLATO](<C:/Oculum App/oculum/docs/rinascita/CAPITOLATO-RINASCITA.md>), [STATO](<C:/Oculum App/oculum/docs/rinascita/STATO-RINASCITA.md>), [regole](<C:/Oculum App/oculum/docs/OCULUM_REGOLE_CONFERMATE.md>) e [manuale](<C:/Oculum App/oculum/docs/manuale-consultazione.md>). L'online resta compatibile con Supabase Free.

```powershell
python plugins/oculum-development-studio/scripts/oculum_studio.py multiplayer-inspector --execute
```

Il comando conta le dichiarazioni SQL di RLS, policy e funzioni privilegiate, poi esegue sette file di regressione locali, inclusi gli aiuti tardivi. Verifica le policy installate separatamente con Supabase. Parti da `get_issues` e dai conteggi aggregati in `query_logs`. Usa `list_tables` e, se serve, SELECT circoscritte ai metadati delle policy. Preserva produzione e privacy evitando modifiche e letture di schede o profili personali. Escludi token e contenuti sensibili dalle ricevute.

Traccia mittente autorizzato, partecipanti, turn order, request ID, fightInstanceId, duplicati e riordino. In particolare prova una difesa tardiva della Fight precedente dopo il riavvio dello stesso encounter e con gli stessi partecipanti: Vita, log e ricompense devono rispettare l'istanza corretta e l'idempotenza. Includi legacy/currentHp assente, riconnessione, aiuti in difesa, Monster Book Party, EXP/Drop e allenamento non letale quando il percorso cambia.

La verifica reale richiede tre sessioni UI indipendenti con connessioni distinte nello stesso ordine del Master; due client o una simulazione non bastano. Usa una stanza di prova isolata, identità e salvataggi non reali, e registra ogni sessione senza esporre credenziali. Il Player può vedere e attivare le proprie funzioni; le mutazioni riservate restano autorizzate dal Master. Confronta sorgente, test locale, SQL remoto e prova reale come evidenze distinte. I [comandi e limiti](../../references/runner.md) conservano i controlli saltati.
