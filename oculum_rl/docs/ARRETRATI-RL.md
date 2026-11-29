# Arretrati di Oculum RL

## 0.9.68 · Scambi, pet e incontri del Mezzano

- Gli alleati vicini possono offrire Obser, armi di riserva e Art apprese. Il destinatario accetta, rifiuta o offre un oggetto in cambio. Le Art passano a un personaggio con Grimorio e la tempra segue l’arma.
- I dieci pet sbloccabili scattano in combattimento e usano mosse proprie. Quando il proprietario resta nascosto continuano a seguirlo.
- Pyrel parte con quattro fiamme orbitanti che si alternano nel tiro sui nemici in allerta. Cadenza e danno crescono col livello. Le fiamme si consumano insieme per una sola rinascita.
- I chakram fusi lanciano entrambe le coppie. Se l’uscita audio rifiuta temporaneamente il brano di lotta, il mixer riprova a riprodurlo nella stessa sala.
- Se il checkpoint cooperativo è occupato o fallisce, la sala corrente viene salvata al primo tentativo utile.
- Fayrek è una possibile sfida iniziale del Campo. Conserva il tronco, il Morso cremisi e la Guardia ferina. I guadi del Mezzano e della Foresta hanno Cinghiali territoriali, con il Bipede all’1% delle loro generazioni.
- La simulazione in difficoltà Oculum legge i colpi a terra anche nei piani precedenti all’Atto III.

## 0.9.67 · Comandi cooperativi al cambio di sala

- Quando il voto al portale apre la sala successiva, il Master rilascia movimento, camminata, attacco, blocco e soccorso ereditati dalla sala precedente.
- Le richieste di ingresso di una nuova sessione ricevono i frame della stanza. Quando la sessione che occupava il posto smette di inviare comandi, il giocatore può rientrare e tornare a muoversi con lo stesso account.

## 0.9.66 · Creature canoniche

- Gambio vive a Orea Zalira. Si avvicina con curiosità e si allontana se ferito. È pacifico anche quando il resto della fauna diventa aggressivo.
- La Rondine delle guglie nuota nelle cappelle del Regno Sommerso. Prima di attaccare cambia assetto e lascia una breve scia d’acqua. Le livree ocra e perla/magenta mantengono colori e scie distinti.
- Il Golem di Carne può comparire nei dungeon. Base, Marmo e Natura condividono la nuova taglia, con ingombro e barra Vita adeguati. Prepara il colpo sollevando un braccio, colpisce nell’area segnalata e si assesta; Marmo produce schegge e polvere calcarea, Natura fa emergere radici e corteccia.
- Le fonti approvate e gli hash dei sei atlanti Expressive Ink sono registrati in CREATURE-CANONICHE-20261129.json.

## 0.9.65 · Vita e resa dei personaggi

- I nemici comuni generati hanno il 10% di Vita in più. Mini boss, Elité, boss e NPC alleati, compresi i pet, ne hanno il 15% in più. Il bonus si combina con la difficoltà e il numero di giocatori.
- Gli Echi di Veyrth mantengono un solo punto Vita. Chi riprende una stanza conserva la Vita salvata delle creature presenti.
- I vecchi salvataggi senza aspetto recuperano la resa Ink canonica del personaggio. Gli aspetti salvati dall’utente si conservano.

## 0.9.64 · Voci del Gran Scostumato

- Il Gran Scostumato gigante della fuga usa la registrazione del boss all'inizio dello scontro. È l'unico a farla partire.
- Il Gran Scostumato normale usa la registrazione base all'avvistamento. Funziona anche negli incontri in cui combatte senza pattuglia.
- Rimossa la seconda battuta del gigante prodotta dal normale richiamo d'allerta. Il richiamo della banda resta attivo.

## 0.9.63 · Mercanti e pavimenti

- Pittrice, Istruttore di Art, Armaiola e Goblin hanno quattro pose a figura intera con i piedi allineati. Da vicino la Pittrice traccia un piccolo sigillo, l'Istruttore si inchina, l'Armaiola saluta e il Goblin scaccia le mosche.
- L'ordine di disegno dei mercanti segue la posizione dei piedi. L'Istruttore e i mercanti possono apparire anche mentre l'atlante comune del Ristoro è ancora in caricamento.
- La superficie di Postea usa lastre di metallo con rune incassate. Le immagini degli altri terreni conservano le proporzioni. Il terreno viene ricalcolato a ogni cambio d'arena e Deserto e Orea hanno un ripiego coerente con la loro zona.
- 534 test locali superati. Il test co-op su due client autenticati è stato eseguito separatamente e ha verificato combattimento, obiettivi e sincronizzazione.

## 0.8.0 · Guardia e bottino

- L'attacco base funziona con F premuto, anche in cooperativa. Per un secondo il blocco consuma il 30% di Resistenza in più. Oltre la Resistenza esaurita si applica il normale danno residuo.
- Alzare il blocco durante la carica conserva il colpo e il secondo fendente. Il sovraccarico del blocco viene ripristinato dal salvataggio e dai frame co-op.
- Il negozio ha da quattro a sei anfore Expressive Ink. Ogni anfora ha il 60% di lasciare 21–70 Obser, si rompe una volta e lascia accessibili le botteghe. Il risultato è salvato con la stanza.

## 0.7.0 · Controlli co-op e audio

- Il rilascio del movimento, del blocco e della presa di soccorso viaggia anche mentre il client ritenta un'azione. Gli scatti e gli acquisti ritrasmessi non si duplicano e un pacchetto fuori ordine non ripristina la direzione precedente.
- Il joystick touch rispetta l'intensità del movimento. Le diagonali da tastiera mantengono la stessa velocità degli altri assi.
- L'ospite in stordimento perde gli ordini di movimento e attacco trattenuti. Una modifica di volume preserva l'attenuazione della voce spaziale già in corso.
- Il mixer co-op applica −25% alla musica e −40% agli effetti dopo i controlli personali. Muto e volumi salvati restano utilizzabili.

## Lavori per la prossima versione

| Intervento | Stato |
| --- | --- |
| Percezione dei mostri, cespugli per ambiente e forma pipistrello | Implementati nel mondo di gioco. Verificati cono e occlusione, ultima posizione, avvistamenti condivisi e separati per giocatore, 10 s e 1,3 s, ingresso osservato, 0,9 s e 60%, salvataggi e frame a sei. |
| Battute, ruggiti e sottotitoli d’allerta | Audio italiano ed effetti già collegati in solo e co-op. Verificati ritardo di 3 s, battuta unica dopo l’allerta del gruppo, coda e muto. |
| Animazioni dei mostri | Mosca Campana e Armadillo Corazzato nella 0.4.28. Per la prossima versione sono integrati Miruscyrus e Costrutto Minore dalle tavole approvate. Esistono clip registrate dal renderer. |
| Grimorio persistente | Sei slot configurabili da HUD in solo e co-op. Le Art apprese dalla Pittrice restano nel profilo e il Master risolve gli ordini dei tasti in cooperativa. Passate le prove di acquisto, Oculum, recupero, assegnazione, salvataggi precedenti e ripristino, più la prova live di assegnazione e uso. L’apprendimento dalle pergamene usa ancora le regole RL esistenti. |
| Nuove tavole | Il lotto del 28 novembre ha le collocazioni previste. Restano da scegliere le tavole ancora in proposta. |

## Prima della 0.5

| Intervento | Regola e verifica |
| --- | --- |
| Assassino | Sblocco al piano 3 con un’eliminazione furtiva per piano eleggibile. Metà Vita, rigenerazione fuori pericolo, lame incrociate, due copie evasive e velo condiviso. Il costume Ricognitore di cenere parte con la pistola. Nella 0.5.2, C comanda il nascondiglio in scatola. Nella candidata, C usa la vegetazione del luogo per tutte le livree. La scatola rimane come scenetta dopo sei secondi con la Pistola del ricognitore. Le altre livree diventano invisibili finché non agiscono. Verificati avvio solo, kit, pressione C, selezione touch, avvistamento, autorità ospite e ripresa dal checkpoint locale. |
| Scostubanditi e Gran Scostumato | Gli MP3 forniti segnalano l’avvistamento diretto. L’allerta si diffonde nella stanza dopo 2 s per lo Scostubandito e 3 s per il Gran Scostumato. Perdono le tracce dopo 3 s senza contatto visivo da alcun nemico. Dopo 0,9 s il controllo passa al 35% in sospetto e al 60% se sono già allertati. Gli altri incontri mantengono i propri valori. I due MP3 originali sono stati verificati nel bundle di test e decodificati con Chrome. |
| Audio adattivo | Campo, Foresta, Sotterraneo, Postea, Deserto e Orea hanno due brani originali ciascuno. Il mixer passa da quiete a scontro quando il mondo conferma l’allerta e ripristina la quiete dopo che si perdono le tracce. I temi boss hanno precedenza. La firma del Gran Scostumato scatta una sola volta per incontro, su un canale condiviso con gli avvistamenti, e segue il volume effetti. Verificati i 14 file nel bundle di test, il routing dai frame della cooperativa e i volumi salvati. |
| Furtività dei compagni | Pet, alleati, copie ed evocazioni seguono in silenzio il proprietario finché le guardie non lo rilevano. Gli avvistamenti sono separati tra giocatori. I compagni rientrano in combattimento dopo il rilevamento. Nella Boss Rush e contro l’Elité già aggressivo l’incontro parte in combattimento. |
| Fuga dal Campo Scostubanditi | Il colpo fatale dei banditi sui piani principali prima del finale apre la prigionia dopo i salvataggi dalla morte. Risveglio al 25% Vita. Si perde il 60% dell’inventario di run, pergamene comprese, e si conserva almeno l’arma impugnata. Scostubandito e Gran conservano il bottino e usano R una volta. I due corridoi si attraversano anche con guardie vive. Nell’arena l’Elité spara tre colpi ad area e usa il cannone in mischia. Finché vive, tornano i rinforzi caduti a intervalli di 60 s, escluso il primo Gran di rinforzo abbattuto. In co-op la deviazione parte dopo la caduta di tutti. |
| Errato e Veterano | Soccorso al 25% o al 5%, esiti esclusivi. Il Veterano porta Errati ostili nei corridoi e nell’arena finché è vivo. Le due apparizioni sbloccano i due personaggi individualmente. Sprite derivati dalle tavole Ink approvate di Oculum, con spada, bastone, scudo spirituale e cicatrice del Veterano. |
| Boss Rush | Incontro facoltativo oltre il piano 12. Entrata sigilla le uscite. Primo subito. Secondo alla morte del primo o a 30 s. Terzo alla morte del secondo oppure a 45 s se il primo è caduto entro 16 s, altrimenti a 60 s. Ricompensa di un livello una sola volta, anche dopo ripresa. Tempi verificati nel combattimento. In solo la cinematica congela il tempo. |
| Attributi e potenza dei mostri | Quattro punti per livello. Distribuzione automatica per i preset e manuale per il personaggio creato. Resilienza per la Vita, Volontà per Danni (+3 per punto) e portata, Materia per schivata e velocità d’attacco, Oculum per la riserva. I mostri ricevono valori per tipo, piano e difficoltà. |
| Vitalium | Grezzo e Ridefinito usano la Vita di riferimento del piano. Il Grezzo mantiene il coefficiente del 20%. Il Ridefinito cura fino al 100% del riferimento e ripristina Oculum. Prove con riserva Vita elevata, ospite riconnesso e pet del proprietario. |
| Effetti Ink Expressive | Riprese dall’arena per la Croce di mezzelune dell’Assassino e le cure di Bunnys dalla tavola H. Materia mostra scie brevi e un segnale «Schivata». |
| Fasi di Arconte e Aerovyr | Arconte cambia fase al 50% della Vita. Aerovyr cambia fase al 50% e alla prima sconfitta si rialza una sola volta con il 50% della Vita massima. La vittoria e le ricompense arrivano dopo la terza fase. Quattro campagne simulate arrivano al finale, una in difficoltà Oculum con esplorazione. Le fasi sono state verificate anche dopo il ripristino da salvataggio e da frame co-op. |
| Fuga co-op verificata | Due client autenticati nella stessa stanza Supabase hanno completato la fuga. Verificati rientro reale del Master con recupero del checkpoint, corde individuali, penalità di inventario applicata una volta, furtività dei pet per proprietario, portali con voto condiviso e uscita dopo l’Elité con rinforzi vivi. Lo stesso test prova assegnazione e uso del Grimorio dal client ospite. |
| Animazioni | Il Doppelganger usa le pose Ink del Costrutto Minore, con trasformazione, riposo, camminata, corsa e attacco. L’Open di un ospite mantiene le sue pose quando il Master è trasformato. Provate le attivazioni Open dei 47 personaggi, con 13 famiglie di glifi condivise. Completare i cicli autonomi delle specie che riusano fotogrammi. |

## Completati nella 0.5.1

- Aggiornamento incrementale Windows e Windows Test con confronto SHA-256, conteggio di file e byte, trasferimenti HTTP parziali e staging separato. Le installazioni restano indipendenti e conservano il rollback.
- Cicli distinti per Bunnys, rifiniture di Orbryx e Rasvyr da pose Ink approvate e nuove sequenze Open con livrea corretta per Luce e Ombra.

## Lavori ancora aperti

- Daphne, Riflesso, Levitazione e la versione avanzata del Necromante.
- Occhi dei Caduti evocabili e fino a due personaggi salvati come compagni.
- Ciclo della giornata, fame e gestione di due pasti. Nel Ristoro esistono già i cibi con effetti a stanze.
- Entrate con moneta e R nelle Micro Realtà e nei Regni ancora assenti. L’Occhio del Deserto ha già esiti e ritorno condivisi.
- Chiamata audio/video, finestre delle webcam e condivisione audio del Master.
- Verifica dall’interfaccia Windows con più computer su reti distinte, incluso il rientro dell’host. Il test live della 0.4.28 ha già verificato sei client autenticati e il recupero del checkpoint dell’Occhio del Deserto.
