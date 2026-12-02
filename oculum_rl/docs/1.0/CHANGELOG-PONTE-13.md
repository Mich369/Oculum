# Oculum RL 0.9.83 · Ponte 13 bugfix

## Correzioni

- Baghest ora applica la difficoltà scelta e il modificatore del seed 67 ai danni del ventaglio e della presa. Anche il recupero degli attacchi segue la difficoltà.
- Bunnys resta visibile come nemico e come pet durante il caricamento delle pose. Il gioco usa l’atlante canonico della camminata appena disponibile.
- Nei vecchi salvataggi la Polvere d’Ascensione viene attribuita all’ala sospesa quando i dati conservati permettono di risalire al difensore. I premi già ricevuti restano registrati.
- Una coppia fusa si lascia e si riprende dalla Griglia come un solo oggetto. Conserva ordine delle armi, gradi di Tempra e carica di Stareyes. Il recupero richiede capacità per entrambe.
- La stanza co-op aspetta un checkpoint leggibile prima di aprirsi e salvare. I campi con tipi incoerenti vengono gestiti come gli altri checkpoint illeggibili, con ripresa possibile quando torna uno stato valido.

- La Boss Rush co-op riapre il portale e assegna il premio dopo l’ultimo boss anche se resta vivo l’impostore ambientale. Confermata una sola ricompensa per giocatore anche ricaricando.

## Compatibilità

Usa la stessa versione per Master e ospiti. Un checkpoint salvato con una coppia fusa a terra richiede il lettore di questa versione. Per riaprirlo con il Ponte 12, recupera prima la coppia e salva di nuovo.
