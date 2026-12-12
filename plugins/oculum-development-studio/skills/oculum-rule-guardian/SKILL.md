---
name: oculum-rule-guardian
description: Tracciare una regola di Oculum normale dalle conferme dell'utente a manuale, codice e test, risolvendo regressioni senza inventare meccaniche.
---

# Provenienza delle regole

Prima di intervenire leggi [AGENTS.md](<C:/Oculum App/oculum/AGENTS.md>), [CAPITOLATO](<C:/Oculum App/oculum/docs/rinascita/CAPITOLATO-RINASCITA.md>) e [STATO](<C:/Oculum App/oculum/docs/rinascita/STATO-RINASCITA.md>). Le [regole confermate](<C:/Oculum App/oculum/docs/OCULUM_REGOLE_CONFERMATE.md>) prevalgono sul [manuale precedente](<C:/Oculum App/oculum/docs/manuale-consultazione.md>) quando riportano una correzione esplicita più recente. Un suggerimento o un test non è una nuova regola.

```powershell
python plugins/oculum-development-studio/scripts/oculum_studio.py rule-guardian --query 'Fight Creator'
```

Usa le righe trovate per seguire requisito, funzione runtime, serializzazione JSON, editor e test. Annota separatamente conferma dell'utente, regola del manuale e questione irrisolta. Non dedurre costi, durata, bersagli, probabilità o arrotondamenti da convenienze tecniche. Se la contraddizione resta reale, chiedi la scelta una sola volta e continua le parti indipendenti.

Quando la regola è definita, correggi il percorso interessato e il test pertinente preservando personalizzazioni e identificativi legacy. Aggiorna registro e manuale nello stesso lavoro: il manuale completo è esportato, quindi modifica il sorgente `lib/src/main/oculum_manual_sections.dart` e usa il percorso di esportazione del progetto. La dicitura visibile resta Chaos. Per Senka aggiorna anche il progetto e il codice esportato; distingue importazione e automatismi effettivi in combattimento.

Usa Dart MCP `roots`, `lsp` e `analyze_files` quando presenti, senza chiamare `pub` per una semplice ricerca. Le procedure e i nomi effettivi sono nel [riferimento del runner](../../references/runner.md). Registra le prove eseguite e i limiti, senza trasformare una ricerca statica in verifica di gioco.
