// Oculus II • catalogo giocabile. Gli appunti del Master sono custoditi a parte.
const List<Map<String, dynamic>> oculusAdventureCharacters = [
  {
    "id": "riva-neris",
    "group": "I sei di Rivaferma",
    "name": "Neris Vhal",
    "role": "Distanza",
    "line": "«A terra. Mi serve la tua ombra.»",
    "race": "Selenita",
    "trait":
        "Quando dormi, puoi trasmettere un’immagine a chi dorme accanto a te.",
    "title": "L’Ultimo Occhio",
    "gift":
        "Una volta per scena chiedi quale dettaglio rivela una presenza soprannaturale. Ricevi un indizio vero.",
    "blind": "Ignorare una verità scomoda ti ostacola.",
    "art": "Falce di mezzanotte",
    "sign":
        "Sul tuo zigomo appare la falce della Luna come la ricordava tua madre.",
    "story":
        "Tre notti fa Lys ha dormito per te. Nel suo sogno tua madre era ancora sulla riva, col cane al guinzaglio. Tu ricordi di averli seppelliti insieme.",
    "equipment": "Balestra a staffa, fune cerata, cannocchiale.",
    "armor": "Mantello di maglia",
    "dice": [4, 6, 6, 4],
    "level": 2,
    "hp": 5,
    "specialties": [
      "Sopravvivenza",
      "Empatia",
      "Precisione",
      "Riflessi",
      "Percezione",
      "Sigilli",
    ],
    "token": "La scheggia di luna",
    "tokenText":
        "Pianta la scheggia nel legno. Per un gesto, anche al buio, tutto ciò che si muove proietta un’ombra verso di te. Con lo stesso gesto puoi inchiodarne una. Chi ti cerca vede il lampo.",
    "clone": false,
    "talents": [
      {
        "name": "Chiodo di falce",
        "stat": 2,
        "forms": [
          "Inchioda un’ombra al terreno. Chi la proietta è Legato finché si libera o la luce cambia.",
          "Inchiodi l’ombra e infliggi 1 danno. Il vincolo cede se si spegne la luce.",
          "Se il riflesso della tua falce tocca il bersaglio, infliggi 2 danni e lo rendi Legato. La tua ombra indica dove sei.",
        ],
      },
      {
        "name": "Il lato nascosto",
        "stat": 3,
        "forms": [
          "Un alleato nella tua ombra diventa Velato. Tu resti visibile.",
          "Un alleato Velato nella tua ombra può cambiare riparo attraversando la luce senza scoprirsi.",
          "Fai passare due persone fra due ombre vicine. Tu rimani nella prima, ben visibile.",
        ],
      },
      {
        "name": "Ora del cane",
        "stat": 1,
        "forms": [
          "Fischia. La prima traccia lasciata da qualcuno di cui conosci il nome prende luce.",
          "Rivedi dieci passi della fuga. Chi insegue con te riceve un aiuto per superare il primo ostacolo.",
          "Mordi il fermaglio. Intercetta il fuggitivo alla prossima svolta se esiste un percorso. Lasci cadere la balestra.",
        ],
      },
    ],
    "open": "Eclissi di un respiro",
    "openText":
        "Materia. Mostra in cielo ciò che tua madre ha nascosto, poi spegni l’ultima luce che porti. Un nemico dalla sagoma ben visibile subisce 4 danni. Per un istante sei cieca.",
    "deed":
        "Conduci fuori dal buio chi ha paura di aprire gli occhi. Lasciagli scegliere quando fermarsi.",
    "redImmune": false,
    "ashCopy": false,
    "difficulty": 1,
  },
  {
    "id": "riva-vera",
    "group": "I sei di Rivaferma",
    "name": "Vera Rintocco",
    "role": "Mischia",
    "line": "«Tieniti forte. Pago io il ritorno.»",
    "race": "Umana delle Campane",
    "trait": "Riconosci un segnale intenzionale nel rumore e sai ripeterlo.",
    "title": "La Culla di Cenere",
    "gift":
        "Una volta per scena tieni cosciente un alleato a 0 Vita. Prima del soccorso può parlare o passare un oggetto.",
    "blind": "Lasciare chi potresti salvare ti ostacola.",
    "art": "Marea di bronzo",
    "sign":
        "Sfiori il bronzo. L’acqua vicina comincia a pulsare in cerchi concentrici.",
    "story":
        "Tuo fratello Neri conta ancora i colpi di remo dal fondo del pozzo. Quando arrivi a dodici smette sempre. L’ultima traversata di Ivo ne richiese tredici.",
    "equipment": "Remo ferrato, corda, olio e una moneta falsa.",
    "armor": "Cerata imbottita",
    "dice": [6, 4, 6, 4],
    "level": 2,
    "hp": 6,
    "specialties": [
      "Tenuta",
      "Sopravvivenza",
      "Controllo corporeo",
      "Comando",
      "Riflessi",
      "Percezione",
    ],
    "token": "L’obolo del traghetto",
    "tokenText":
        "Metti la moneta sotto la lingua. Fino alla riva più vicina puoi camminare sull’acqua e portare una persona. Appena parli, la moneta cade e il viaggio finisce.",
    "clone": false,
    "talents": [
      {
        "name": "Risacca ferrata",
        "stat": 2,
        "forms": [
          "Se hai spazio per girare il remo, infliggi 1 danno e spingi di un passo. Su un ciglio il nemico si aggrappa.",
          "Muovi un avversario di un passo e infliggi 2 danni. Può ancora aggrapparsi a una sporgenza.",
          "Colpisci due avversari affiancati per 1 danno a testa e apri un corridoio. Uno dei due finisce a terra.",
        ],
      },
      {
        "name": "Riva di ritorno",
        "stat": 0,
        "forms": [
          "Tendi il remo e trascina un compagno vicino fuori dal pericolo. Tu rimani al suo posto.",
          "Trascina un compagno fino al tuo riparo. Il remo gli resta in mano.",
          "Se una fune vi lega, porta al sicuro due persone in un gesto. Lascia indietro il carico.",
        ],
      },
      {
        "name": "Il tredicesimo colpo",
        "stat": 1,
        "forms": [
          "Batti il manico sul legno. Chi sente il richiamo sa dove trovarti anche al buio.",
          "I compagni che rispondono possono cambiare posizione con te. Scegline uno.",
          "Chiudi una via con l’onda provocata da un colpo nell’acqua. Rimane impraticabile fino al tuo prossimo gesto anche per te.",
        ],
      },
    ],
    "open": "Nona campana",
    "openText":
        "Materia. Fai suonare insieme due campane, poi spezza il manico del remo. L’onda colpisce due bersagli affiancati per 2 danni a testa. Un solo tiro contro la Difesa maggiore.",
    "deed":
        "Porta a riva una persona che aveva rifiutato il passaggio. Dovrà essere lei a tenderti la mano.",
    "redImmune": false,
    "ashCopy": false,
    "difficulty": 1,
  },
  {
    "id": "riva-lys",
    "group": "I sei di Rivaferma",
    "name": "Lys Meria",
    "role": "Sostegno",
    "line": "«Bevi. Questa è pioggia. Del pozzo mi occupo io.»",
    "race": "Ninfea Pallida",
    "trait": "Toccando acqua ferma senti se qualcuno è morto qui da poco.",
    "title": "La Corona senza Testa",
    "gift":
        "Usa Resilienza di un grado più alta quando ti esponi a un colpo al posto di un altro.",
    "blind": "Ammettere la sconfitta in pubblico ti ostacola.",
    "art": "Giardino delle vene",
    "sign":
        "Le venature del tuo fiore cambiano colore quando la corrente si inverte.",
    "story":
        "Orven ha portato in spalla il tuo giardino per tre giorni. Gli avevi chiesto di non aprire la cassa piccola. Ti ha risposto di non avere mai sentito russare una pianta.",
    "equipment": "Falcetto, fasce, fiasca e registro dei morti.",
    "armor": "Mantello di giunco",
    "dice": [4, 6, 4, 6],
    "level": 2,
    "hp": 5,
    "specialties": [
      "Sopravvivenza",
      "Empatia",
      "Precisione",
      "Artigianato",
      "Percezione",
      "Medicina",
    ],
    "token": "Il fiore fra i denti",
    "tokenText":
        "Metti un petalo nell’acqua. Per un gesto senti le ultime parole dette sulla sua superficie. Anche una goccia ricorda. Le sente pure chi sta sotto.",
    "clone": false,
    "talents": [
      {
        "name": "Linfa bifronte",
        "stat": 3,
        "forms": [
          "Una volta per scena bagna una radice. Cura 2 Vita a una persona cosciente al tocco oppure rendi Legato un nemico sul bagnato.",
          "Cura 2 Vita attraverso una radice condivisa anche a distanza oppure lega un bersaglio e trascinalo di un passo.",
          "Dividi 3 Vita fra due compagni coscienti sull’acqua. Rovescia l’ultima riserva della fiasca.",
        ],
      },
      {
        "name": "Vena del lago",
        "stat": 3,
        "forms": [
          "Estrai una spina. Al tocco cancelli Brucia oppure Fratturato. Rimane una cicatrice verde.",
          "Cancelli un effetto fisico a una persona e senti quale arma l’ha provocato.",
          "Assorbi nelle tue radici un solo effetto comune a due compagni. Non puoi muoverti finché non recidi i fusti.",
        ],
      },
      {
        "name": "La sete dei sepolti",
        "stat": 1,
        "forms": [
          "Una radice beve una goccia e si volge verso la fonte da cui proviene.",
          "Scopri il nome che una persona ha sussurrato a quella fonte. Il suo riflesso si volta verso di te.",
          "Se chiami quel nome sull’acqua, chi lo porta può rispondere con una frase anche da oltre una soglia chiusa.",
        ],
      },
    ],
    "open": "Serra del silenzio",
    "openText":
        "Oculum. Pronuncia il nome di una persona dimenticata e pianta l’unico fiore vivo in acqua ferma. Due alleati coscienti recuperano 2 Vita ciascuno. Perdi il Segno fino al riposo.",
    "deed":
        "Fai fiorire una radice in un luogo dove non ti lasciano entrare. Chiedi permesso a chi è sepolto lì.",
    "redImmune": false,
    "ashCopy": false,
    "difficulty": 2,
  },
  {
    "id": "riva-ivo",
    "group": "I sei di Rivaferma",
    "name": "Ivo d’Arven",
    "role": "Distanza",
    "line": "«Metti due piatti. Se lui non viene, mangio io.»",
    "race": "Nato di Vetro",
    "trait": "Una volta per scena, tra superfici riflettenti diventi Velato.",
    "title": "Il Cartografo del Vuoto",
    "gift":
        "Una volta per scena, entrando in un luogo nuovo, chiedi quale uscita resta percorribile e cosa la blocca.",
    "blind": "Seguire un piano alla cieca ti ostacola.",
    "art": "Vetro errante",
    "sign": "La tua lente conserva l’ultimo colore che ha toccato.",
    "story":
        "Tua sorella Lia riconosce le persone dal passo. Da quando Vera ti ha portato sulla riva sbagliata, Lia ti apre la porta due volte.",
    "equipment": "Fionda, specchietto, gesso e lente incrinata.",
    "armor": "",
    "dice": [4, 4, 6, 6],
    "level": 2,
    "hp": 5,
    "specialties": [
      "Inganno",
      "Precisione",
      "Riflessi",
      "Artigianato",
      "Percezione",
      "Sigilli",
    ],
    "token": "Il guanto sinistro",
    "tokenText":
        "Manda il Mancino da un riflesso visibile. Il clone compie un gesto comune al tuo posto. Tira due volte il dado della Stat, senza Fato né Chaos. Un solo successo fa pagare a te il prezzo. Se entrambi passano riesci. Con zero fallisci e paghi.",
    "clone": true,
    "talents": [
      {
        "name": "Grandine inversa",
        "stat": 3,
        "forms": [
          "Due nemici nello stesso riflesso subiscono 1 danno ciascuno. Tira una sola volta contro la Difesa maggiore.",
          "Nel riflesso scegli un solo nemico. Subisce 2 danni anche dietro una copertura visibile nello specchio.",
          "Se due specchi si guardano, dividi 3 danni fra due nemici riflessi. Uno specchio si incrina.",
        ],
      },
      {
        "name": "Scheggia del nord",
        "stat": 3,
        "forms": [
          "Rivela in uno specchio una via nascosta. Chi la percorre per primo ottiene un aiuto.",
          "Tieni ferma per un gesto una porta che si chiude. Passa una persona con il suo carico.",
          "Attraversa un vetro verso l’altro lato visibile con un compagno. Lascia da questa parte qualcosa che riflette.",
        ],
      },
      {
        "name": "Tiro di sponda",
        "stat": 2,
        "forms": [
          "Colpisci la mano armata con la fionda. Fai cadere un oggetto leggero al posto dei danni.",
          "Colpisci un’arma su una superficie dura di rimbalzo. Cade ai piedi di chi scegli fra i presenti.",
          "Con un rimbalzo fra due superfici solide infliggi 2 danni e rendi Esposto il bersaglio. La biglia è perduta.",
        ],
      },
    ],
    "open": "Mille finestre",
    "openText":
        "Oculum. Disponi due specchi in modo da vedere un solo bersaglio in entrambi. Nomina il volto che hai dimenticato. Spezza lo specchio più caro per infliggere 4 danni.",
    "deed":
        "Trova una via oltre un muro senza infrangere il vetro che lo riveste. Fai passare per primo qualcun altro.",
    "redImmune": false,
    "ashCopy": false,
    "difficulty": 3,
  },
  {
    "id": "riva-orven",
    "group": "I sei di Rivaferma",
    "name": "Orven",
    "role": "Mischia",
    "line": "«Se si chiude, resto dalla parte sbagliata io.»",
    "race": "Ferrum",
    "trait":
        "Hai una protezione naturale. Lo scudo copre anche altri. Puoi ridurre il danno una sola volta per scena.",
    "title": "La Figlia del Temporale",
    "gift":
        "Alza Materia di un grado se corri incontro a un pericolo per precederlo. Vale soltanto per l’avvicinamento.",
    "blind": "Restare immobile mentre il tempo stringe ti ostacola.",
    "art": "Incudine cava",
    "sign":
        "Avvicinando il palmo a un ferro freddo, ne senti l’ultimo colpo di martello.",
    "story":
        "Ti hanno murato nella fucina dopo l’incendio. Lys ha infilato una cannuccia nella serratura per farti bere. Sei rimasto lì otto giorni senza dirle che non avevi sete.",
    "equipment": "Martello, scudo, cunei e tenaglie.",
    "armor": "Corazza viva",
    "dice": [6, 4, 6, 4],
    "level": 2,
    "hp": 7,
    "specialties": [
      "Tenuta",
      "Controllo corporeo",
      "Empatia",
      "Comando",
      "Riflessi",
      "Artigianato",
    ],
    "token": "La chiave nel petto",
    "tokenText":
        "Stacca la chiave e girala in un cardine. Per un gesto scegli tu da che parte si apre quella porta, anche se pesa una tonnellata. La chiave vi resta saldata.",
    "clone": false,
    "talents": [
      {
        "name": "Faglia di guardia",
        "stat": 0,
        "forms": [
          "Una volta per scena intervieni per un alleato vicino. Se riesci lo salvi e l’aggressore è Esposto. Il prezzo lo rischi tu.",
          "Raccogli in un solo riparo due persone minacciate dallo stesso colpo. Tu rimani fuori.",
          "Salva un alleato vicino e imprigiona l’arma nel tuo torace. Se è di ferro il nemico deve lasciarla per allontanarsi.",
        ],
      },
      {
        "name": "Dente di bronzo",
        "stat": 2,
        "forms": [
          "Incastra a terra un’arma. Il nemico sceglie se lasciarla cadere o rimanere Legato.",
          "Martella un giunto scoperto. Infliggi 2 danni e l’avversario lascia la presa.",
          "Spezzando uno dei tuoi cunei disarmi due avversari affiancati che usano armi di metallo.",
        ],
      },
      {
        "name": "La porta di Orven",
        "stat": 0,
        "forms": [
          "Tieni aperto con il corpo un passaggio in movimento perché qualcuno lo attraversi.",
          "Respingi chi cerca di superare una soglia e infliggi 1 danno.",
          "Scardina una porta che hai già sorretto. Piantala dove sei per creare un riparo per due persone.",
        ],
      },
    ],
    "open": "Cuore della fornace",
    "openText":
        "Resilienza. Richiama il tuono sul martello e pianta lo scudo. Ferma un unico impatto che avrebbe travolto tutti quelli dietro di te. Lo scudo si spacca.",
    "deed":
        "Ripara lo scudo di chi un tempo ti ferì. Mettiti alla sua portata mentre tieni occupate entrambe le mani.",
    "redImmune": false,
    "ashCopy": false,
    "difficulty": 2,
  },
  {
    "id": "riva-aurel",
    "group": "I sei di Rivaferma",
    "name": "Aurel degli Echi",
    "role": "Sostegno",
    "line":
        "«Lo so, eravamo in sei al tavolo. Chi ha chiesto il settimo bicchiere?»",
    "race": "Eco",
    "trait": "Ripeti alla perfezione l’ultima frase che hai sentito.",
    "title": "Il Santo senza Palpebre",
    "gift":
        "Alza Volontà di un grado per resistere alla paura se continui a guardare ciò che la provoca.",
    "blind": "Distogliere gli occhi da un pericolo altrui ti ostacola.",
    "art": "Coro dei senza voce",
    "sign":
        "Il diapason trattiene per un istante la vibrazione di un nome pronunciato.",
    "story":
        "Sei uscito da una chiesa senza finestre con la voce di sette persone. Ogni volta che compri un biglietto al teatro la cassiera ti chiede se siete al completo.",
    "equipment": "Bastone, diapason, nastro e maschera d’osso.",
    "armor": "",
    "dice": [4, 6, 4, 6],
    "level": 2,
    "hp": 6,
    "specialties": [
      "Controllo corporeo",
      "Empatia",
      "Inganno",
      "Comando",
      "Percezione",
      "Sigilli",
    ],
    "token": "Il nodo del coro",
    "tokenText":
        "Sciogli il nodo. Il nastro ripete una frase che gli hai sussurrato, con la tua voce, da dove lo hai lasciato. Puoi cantare con te stesso o attirare chi ti cerca.",
    "clone": false,
    "talents": [
      {
        "name": "Contracanto",
        "stat": 1,
        "forms": [
          "Una volta per scena dai un aiuto senza tiro né gesto a chi ti sente, oppure usa il gesto per infliggere 1 danno e rendere Esposto chi grida.",
          "Un coro di due compagni ottiene un aiuto ciascuno sul prossimo tiro se continua a cantare. Usi il tuo gesto.",
          "Ripeti la nota dell’urlo avversario. Infliggi 2 danni e rendi Esposto chi l’ha emesso. Poi parla solo a gesti fino al tuo prossimo turno.",
        ],
      },
      {
        "name": "Pausa rubata",
        "stat": 3,
        "forms": [
          "Soffoca una voce per un gesto. Interrompi un ordine. Devi tacere anche tu.",
          "Trattieni il rumore di un’intera stanza per un gesto. Torna tutto insieme quando espiri.",
          "Raccogli una frase appena detta. Per il resto della scena chi parla può comunicarla solo scrivendo. Tu porti il peso del silenzio.",
        ],
      },
      {
        "name": "Prova d’acustica",
        "stat": 1,
        "forms": [
          "Una nota torna dal passaggio più largo. Individui la prossima via aperta.",
          "Con la nota giusta incrini un vetro o muovi un oggetto leggero sul quale hai posato il diapason.",
          "Sfonda una parete già crepata, purché un altro intoni la nota con te. Il passaggio resta aperto. Chi è di là vi sente.",
        ],
      },
    ],
    "open": "Coro dei caduti",
    "openText":
        "Volontà. Fai cantare una strofa intera, senza interruzioni, a due persone che non si sono mai parlate. Diventano Velate. Tu rimani immobile a sostenere l’ultima nota.",
    "deed":
        "Ottieni un momento di silenzio da chi aveva giurato di gridare. Deve sceglierlo.",
    "redImmune": false,
    "ashCopy": false,
    "difficulty": 3,
  },
  {
    "id": "sole-01",
    "group": "Gli Oculus e le loro capacità speciali",
    "name": "Rada Tre Chiodi",
    "role": "Distanza",
    "line": "«Se esce anche solo un raggio, tenetemelo fermo.»",
    "race": "Umana delle Frontiere",
    "trait":
        "Ritrovi un percorso battuto una volta, anche seguendolo a ritroso.",
    "title": "La misuratrice",
    "gift":
        "Una volta per scena sai se un oggetto è stato spostato e in che direzione.",
    "blind": "Quando menti su una misura, subisci un ostacolo.",
    "art": "Meridiana",
    "sign": "Il mirino disegna un filo d’oro sulla parete.",
    "story":
        "Per trent’anni hai chiuso le imposte dei poveri all’ora prescritta. Stamattina tua figlia ha venduto il proprio compleanno per comprare un’ora di sole.",
    "equipment": "Balestra da tetti, martello, tre chiodi da grondaia.",
    "armor": "Corpetto di rame",
    "dice": [4, 6, 6, 4],
    "level": 2,
    "hp": 5,
    "specialties": [
      "Tenuta",
      "Sopravvivenza",
      "Comando",
      "Precisione",
      "Riflessi",
      "Percezione",
    ],
    "token": "Lente gialla",
    "tokenText":
        "Su una serratura chiusa leggi il profilo esatto della chiave. Puoi riportarlo sul legno.",
    "clone": false,
    "talents": [
      {
        "name": "Chiodo a U",
        "stat": 2,
        "forms": [
          "Fissa alla parete l’abito di un avversario. È Legato finché si libera dalla stoffa.",
          "Trapassa l’orlo e la pelle. Infliggi 1 danno e rendi Legato il bersaglio.",
          "Se hai un sostegno solido dietro al bersaglio lo inchiodi per 2 danni e lo rendi Legato. Lasci il chiodo sul posto.",
        ],
      },
      {
        "name": "Tiro in piazza",
        "stat": 2,
        "forms": [
          "Colpisci una fune visibile, sottile come un dito. Scegli dove cade il carico fra due punti vicini.",
          "Taglia la corda senza far rumore e cala il carico a terra.",
          "Con una corda già in tensione travolgi due nemici per 1 danno ciascuno e li separi.",
        ],
      },
      {
        "name": "Ore rubate",
        "stat": 1,
        "forms": [
          "Rivela a chi appartiene l’ombra di un oggetto anche sotto un travestimento.",
          "Fai apparire l’ombra di chi è passato per ultimo sotto una finestra. Mostra cosa portava.",
          "Costringi un’ombra inchiodata a ripetere l’ultimo gesto del proprietario. Chi lo studia ha un aiuto per anticiparlo.",
        ],
      },
    ],
    "open": "Sole fermo",
    "openText":
        "Materia. Pianta i tre chiodi sui lati dello stesso quadrante. Trattieni un singolo raggio finché tutti i presenti hanno attraversato la piazza. I chiodi fondono.",
    "deed":
        "Spegni a tue spese il lampione di un ricco per accendere quello del vicolo.",
    "redImmune": true,
    "ashCopy": false,
    "difficulty": 1,
  },
  {
    "id": "sole-02",
    "group": "Gli Oculus e le loro capacità speciali",
    "name": "Savia di Pece",
    "role": "Mischia",
    "line":
        "«Tocca di nuovo il pane di uno di questi e ti faccio mangiare il forno.»",
    "race": "Ossidiana",
    "trait": "Senti col palmo se una lastra di pietra è cava.",
    "title": "La bocca del forno",
    "gift":
        "Una volta per scena ti accorgi di chi cerca di aggirarti anche da dietro.",
    "blind": "Cedere davanti a una divisa ti costa un ostacolo.",
    "art": "Fornace nera",
    "sign": "La tua impronta rimane calda sul ferro.",
    "story":
        "Hai lasciato la guardia del Sole quando ti hanno ordinato di pesare i bambini prima di lasciarli mangiare. Tua moglie porta ancora la divisa.",
    "equipment": "Mannaia, grembiule da forno, mestolo battuto.",
    "armor": "Scudo di ossidiana",
    "dice": [6, 4, 6, 4],
    "level": 2,
    "hp": 7,
    "specialties": [
      "Tenuta",
      "Controllo corporeo",
      "Empatia",
      "Comando",
      "Riflessi",
      "Artigianato",
    ],
    "token": "Tessera di guardia",
    "tokenText":
        "Mostrala e ottieni un passaggio attraverso un posto di guardia del Sole. Lasciala al sergente.",
    "clone": false,
    "talents": [
      {
        "name": "Dietro di me",
        "stat": 0,
        "forms": [
          "Copri un compagno vicino dal colpo annunciato. Se c’è un prezzo, lo paghi tu.",
          "Copri un compagno e spingi l’assalitore al di là di una soglia vicina.",
          "Copri due persone dallo stesso colpo e fai cadere l’arma al nemico. Per rialzare lo scudo occorrono entrambe le mani.",
        ],
      },
      {
        "name": "Taglio di crosta",
        "stat": 2,
        "forms": [
          "Spezzi un gancio, una cinghia o un bordo di scudo a portata.",
          "Spacchi una protezione esposta e infliggi 1 danno.",
          "Scaldando la mannaia a una fiamma vera, colpisci per 3 danni. Lasci cadere il manico rovente.",
        ],
      },
      {
        "name": "Fuliggine",
        "stat": 0,
        "forms": [
          "Soffi sulle braci. Chi si ripara dietro di te è Velato.",
          "Celi due persone vicine finché restano nel fumo.",
          "Copri la ritirata di tutti per un corridoio. Resta esposta la tua posizione perché reggi la porta.",
        ],
      },
    ],
    "open": "Forno di tutti",
    "openText":
        "Resilienza. Arroventa lo scudo e accostalo alla pietra. Blocca un crollo o un impatto collettivo fino al passaggio dell’ultimo alleato. Lo scudo si salda al muro.",
    "deed":
        "Rompi la fila degli aventi diritto. Da’ il tuo pane a chi hai fatto aspettare.",
    "redImmune": true,
    "ashCopy": false,
    "difficulty": 1,
  },
  {
    "id": "sole-03",
    "group": "Gli Oculus e le loro capacità speciali",
    "name": "Mina dell’Orto",
    "role": "Sostegno",
    "line": "«Trattieni il respiro. Il tuo punto è attaccato al suo.»",
    "race": "Selenita",
    "trait": "Al buio distingui il filo spezzato da quello soltanto sciolto.",
    "title": "La vicina di tutti",
    "gift":
        "Una volta per scena un abitante ti dice dove trovare qualcuno che conosce.",
    "blind": "Rivelare una confidenza ti ostacola.",
    "art": "Sotto pelle",
    "sign": "Un filo teso fra due dita batte come un polso.",
    "story":
        "Rammendi i guanti di chi lavora il sale. Tutti pagano con una notizia. Da tre giorni ti dicono la stessa cosa, parola per parola.",
    "equipment": "Due aghi lunghi, erbe, filo rosso da materassi.",
    "armor": "",
    "dice": [4, 6, 4, 6],
    "level": 2,
    "hp": 6,
    "specialties": [
      "Sopravvivenza",
      "Empatia",
      "Inganno",
      "Artigianato",
      "Percezione",
      "Medicina",
    ],
    "token": "L’ago della festa",
    "tokenText":
        "Rattoppa una protezione morbida dopo uno scontro. Si potrà usare già nella scena corrente.",
    "clone": false,
    "talents": [
      {
        "name": "Punto e a capo",
        "stat": 3,
        "forms": [
          "Una volta per scena chiudi una ferita al tocco. Un cosciente recupera 2 Vita.",
          "Puoi curare 2 Vita dal capo di un filo legato al polso del ferito.",
          "Dividi 3 Vita fra due coscienti cucendo insieme le loro maniche. Restano uniti fino a quando tagliano il filo.",
        ],
      },
      {
        "name": "Orlo basso",
        "stat": 3,
        "forms": [
          "Leghi un nemico per la caviglia a un oggetto pesante. Finché il filo regge è Legato.",
          "Cuci tra loro due orli vicini. Chi dei due corre per primo finisce a terra.",
          "Leghi un avversario alla sua arma. Se la lasciasse, subirebbe 2 danni. Può spendere il gesto a sciogliere il nodo.",
        ],
      },
      {
        "name": "Aghi di casa",
        "stat": 1,
        "forms": [
          "Rassicura con una voce familiare. Un alleato ha un aiuto per resistere alla paura.",
          "Due compagni che ti tengono per mano hanno un aiuto alla prossima prova di Volontà.",
          "Cuci il nome di una persona alla sua manica. Per una scena conserva quel nome anche se l’Oblio lo cancella altrove.",
        ],
      },
    ],
    "open": "Un abito per due",
    "openText":
        "Oculum. Collega i lembi delle vesti di due feriti coscienti e racconta il giorno in cui vi siete conosciuti. Entrambi recuperano 2 Vita. Lasci l’ago nell’orlo.",
    "deed":
        "Riconosci la voce che manca a una famiglia. Chiedi di poter finire il suo lavoro.",
    "redImmune": true,
    "ashCopy": false,
    "difficulty": 1,
  },
  {
    "id": "sole-04",
    "group": "Gli Oculus e le loro capacità speciali",
    "name": "Erem delle Rondini",
    "role": "Distanza",
    "line": "«Volete la ricevuta o preferite che me la mangi?»",
    "race": "Umano delle Torri",
    "trait":
        "Conosci il significato dei segni dei corrieri su finestre e tetti.",
    "title": "L’indirizzo mancante",
    "gift":
        "Una volta per scena trovi il punto alto più vicino raggiungibile a piedi.",
    "blind": "Lasciare un messaggio a metà ti ostacola.",
    "art": "Posta aerea",
    "sign": "La punta di una penna indica da che parte tira il vento.",
    "story":
        "Hai portato cento lettere nella casa di un uomo che non c’è. Stamane sul davanzale hai trovato una risposta con le zampe.",
    "equipment": "Balestra corta, gancio, sacco impermeabile.",
    "armor": "",
    "dice": [4, 4, 6, 6],
    "level": 2,
    "hp": 6,
    "specialties": [
      "Sopravvivenza",
      "Controllo corporeo",
      "Inganno",
      "Precisione",
      "Riflessi",
      "Percezione",
    ],
    "token": "Francobollo vivo",
    "tokenText":
        "Incollalo a un oggetto. La rondine lo ritrova una sola volta entro il quartiere.",
    "clone": false,
    "talents": [
      {
        "name": "Consegna rapida",
        "stat": 2,
        "forms": [
          "Manda una cosa piccola a una mano tesa, anche dall’altro lato di un canale.",
          "Consegna una fiala o una chiave dietro una copertura e rendi Velato chi la riceve.",
          "Porta due oggetti a due destinatari che si vedono fra loro. La rondine resta con chi è più lontano.",
        ],
      },
      {
        "name": "Penna maestra",
        "stat": 3,
        "forms": [
          "Un dardo segue una corrente d’aria dietro un angolo e infligge 1 danno.",
          "Se la rondine vede il nemico oltre l’angolo, il dardo infligge 2 danni.",
          "Con il vento in faccia, colpisci due nemici lungo la stessa traiettoria per 2 e 1 danno. Perdi la penna guida.",
        ],
      },
      {
        "name": "Dritto a casa",
        "stat": 3,
        "forms": [
          "Vedi per un istante ciò che vede la tua rondine. Il tuo corpo resta fermo.",
          "La guidi al nido più vicino. Conosci una via sicura fino a quel tetto.",
          "Fai convergere lo stormo alle finestre. Per un gesto il vicolo è invisibile dalle case.",
        ],
      },
    ],
    "open": "Tutta la posta arretrata",
    "openText":
        "Oculum. Leggi ad alta voce l’indirizzo di un nemico che hai già raggiunto. Brucia la borsa. Lo stormo gli consegna in un colpo solo 4 danni.",
    "deed":
        "Consegna alla persona giusta una lettera che ti era stato ordinato di bruciare.",
    "redImmune": true,
    "ashCopy": false,
    "difficulty": 1,
  },
  {
    "id": "sole-05",
    "group": "Gli Oculus e le loro capacità speciali",
    "name": "Cavo",
    "role": "Mischia",
    "line": "«Prego. La porta sono io.»",
    "race": "Golem di Creta",
    "trait":
        "Se pianti i piedi sul selciato, una sola persona non riesce a spostarti.",
    "title": "Il capofamiglia",
    "gift": "Una volta per scena puoi chiedere quale sostegno sta per cedere.",
    "blind": "Chiudere fuori una persona indifesa ti ostacola.",
    "art": "Argilla del porto",
    "sign": "Sul palmo compare il negativo di una pietra toccata.",
    "story":
        "Sulla tua schiena è ancora scritto il prezzo della casa che reggevi. Gli inquilini dormono adesso sotto i portici. Hai rimesso i cardini sulle spalle.",
    "equipment": "Catena, mazza di cotto, tegola del numero civico.",
    "armor": "Piastre di creta",
    "dice": [6, 4, 6, 4],
    "level": 2,
    "hp": 7,
    "specialties": [
      "Tenuta",
      "Sopravvivenza",
      "Controllo corporeo",
      "Comando",
      "Riflessi",
      "Artigianato",
    ],
    "token": "Numero civico",
    "tokenText":
        "Fissalo su una soglia. Per un gesto nessuno può chiuderla contro di te.",
    "clone": false,
    "talents": [
      {
        "name": "Catena bassa",
        "stat": 2,
        "forms": [
          "Aggancia una gamba. Fai cadere il bersaglio a portata o lascialo Legato alla tua catena.",
          "Tira a te un nemico e infliggi 1 danno. Resta Legato finché tieni la catena.",
          "Se giri la catena intorno a un pilastro trascini due nemici ai suoi piedi. Infliggi 1 danno a ciascuno.",
        ],
      },
      {
        "name": "Architrave",
        "stat": 0,
        "forms": [
          "Reggi un peso immobile per far uscire una persona.",
          "Solleva un blocco e portalo per un tratto breve. Chi ci sta dietro è Velato.",
          "Tieni ferma una macchina per una scena a mani nude. Devi restare fermo con lei.",
        ],
      },
      {
        "name": "Colpo di fornace",
        "stat": 2,
        "forms": [
          "Trasforma un braccio in una mazza. Colpisci per 2 danni anche disarmato.",
          "Colpisci per 2 danni e spingi di un passo il bersaglio.",
          "Se hai le spalle contro un muro, infliggi 3 danni. La parete si crepa e non puoi usarla ancora.",
        ],
      },
    ],
    "open": "Casa numero nove",
    "openText":
        "Resilienza. Pianta le mani dove c’erano i cardini. Sostituisci per un gesto un’intera arcata crollata. Chi passa deve chiamarti per nome. La tua catena resta murata.",
    "deed":
        "Sorreggi un tetto mentre l’ultima famiglia prende ciò che vuole portare via.",
    "redImmune": true,
    "ashCopy": false,
    "difficulty": 1,
  },
  {
    "id": "sole-06",
    "group": "Gli Oculus e le loro capacità speciali",
    "name": "Sesto di Sale",
    "role": "Sostegno",
    "line": "«Parla un po’ più piano. Qui i muri ripetono tutto male.»",
    "race": "Umano dei Monasteri Ciechi",
    "trait": "Riconosci una voce familiare anche se esce da una bocca diversa.",
    "title": "Orecchio del molo",
    "gift":
        "Una volta per scena individui l’origine di un rumore dietro una parete.",
    "blind": "Lasciare un appello senza risposta ti ostacola.",
    "art": "Sale armonico",
    "sign": "Il sale forma anelli ogni volta che qualcuno mente per paura.",
    "story":
        "Tieni la contabilità delle saline a orecchio. Un sacco pieno canta in fa. Quella mattina, nella pesa del mercato, hai sentito un coro.",
    "equipment": "Diapason, bastone e cristalli neri.",
    "armor": "",
    "dice": [4, 6, 4, 6],
    "level": 2,
    "hp": 6,
    "specialties": [
      "Tenuta",
      "Empatia",
      "Comando",
      "Percezione",
      "Sigilli",
      "Medicina",
    ],
    "token": "Sasso nero",
    "tokenText":
        "Posalo sulla lingua. Distingui per un gesto le parole di una voce in mezzo a qualunque frastuono.",
    "clone": false,
    "talents": [
      {
        "name": "Battuta giusta",
        "stat": 1,
        "forms": [
          "Dai a un alleato che ti sente un aiuto per il prossimo gesto. Se non corri rischi non si tira.",
          "Due alleati che ti sentono ottengono un aiuto sullo stesso compito o su due parti dello stesso piano.",
          "Un alleato che tiene il ritmo si libera da Legato e ottiene un aiuto per fuggire. Il nemico ti sente.",
        ],
      },
      {
        "name": "Sale sulla lingua",
        "stat": 3,
        "forms": [
          "Spezza il grido di un avversario udibile e lo rendi Esposto.",
          "Infliggi 1 danno a chi comanda gridando e rendilo Esposto.",
          "Frantuma un cristallo. L’urlo torna a chi lo ha lanciato per 2 danni e lo rende Esposto.",
        ],
      },
      {
        "name": "Bassa marea",
        "stat": 3,
        "forms": [
          "La crosta di sale svela una traccia lavata via.",
          "Rivela tutte le impronte di una persona fra due punti del vicolo.",
          "Cristallizza una pozza. Chi la sta attraversando è Legato finché rompe la crosta. Il sale non distingue gli amici.",
        ],
      },
    ],
    "open": "Campana di sale",
    "openText":
        "Volontà. Versa un cerchio di sale e tieni la stessa nota per un respiro. Chiudi un’apertura soprannaturale finché la linea resta intatta. Perdi la voce fino alla pausa.",
    "deed":
        "Distingui una voce vera fra le altre e trova il coraggio di risponderle da solo.",
    "redImmune": true,
    "ashCopy": false,
    "difficulty": 1,
  },
  {
    "id": "sole-07",
    "group": "Gli Oculus e le loro capacità speciali",
    "name": "Marza Boccalarga",
    "role": "Distanza",
    "line": "«Servizio per dodici. Sei, se si muovono.»",
    "race": "Goblin dei moli",
    "trait":
        "Riconosci a occhi chiusi la terracotta di ogni quartiere della città.",
    "title": "La sparecchiatrice",
    "gift": "Una volta per scena trovi una via di servizio dove si mangia.",
    "blind": "Se rovini del cibo hai un ostacolo al prossimo tiro.",
    "art": "Porcellana",
    "sign": "Le crepe delle tazze si ricuciono sotto il tuo dito.",
    "story":
        "Ai matrimoni raccogli i piatti che gli sposi rompono sul sagrato. Dentro l’ultimo c’è una pianta di casa tua. In cucina hanno segnato una tomba.",
    "equipment": "Fionda doppia, cocci smaltati, carretto a un manico.",
    "armor": "",
    "dice": [4, 6, 6, 4],
    "level": 2,
    "hp": 6,
    "specialties": [
      "Tenuta",
      "Sopravvivenza",
      "Empatia",
      "Inganno",
      "Precisione",
      "Artigianato",
    ],
    "token": "Piatto del cane",
    "tokenText":
        "Posalo a terra. Punta col bordo sbeccato verso la persona che gli ha dato da mangiare per ultima.",
    "clone": false,
    "talents": [
      {
        "name": "Il buon servizio",
        "stat": 2,
        "forms": [
          "Dai 2 danni a distanza. A terra resta una scheggia che tintinna se calpestata.",
          "Rompi il piatto fra due bersagli vicini per 1 danno a ciascuno. Copri di cocci un passaggio.",
          "Se qualcuno fa rumore sui cocci, rimbalza un secondo piatto sul primo. Infliggi 3 danni e rompi la fionda.",
        ],
      },
      {
        "name": "Cameriera!",
        "stat": 1,
        "forms": [
          "Una persona sente sbattere le stoviglie dietro di sé. Un alleato ha un aiuto per passare.",
          "Scegli in quale stanza tutti sentono cadere un armadio. Chi lo cerca ti lascia campo libero.",
          "Dal frastuono isola un sussurro. Ripetilo a chiunque abbia una tazza in mano. Anche il proprietario ti sente.",
        ],
      },
      {
        "name": "Colla di pesce",
        "stat": 2,
        "forms": [
          "Riattacca due pezzi di un oggetto rotto. Resistono per un gesto.",
          "Le parti tengono per la scena anche sotto carico.",
          "Ricomponi una cosa a cui manca un pezzo. Lascia al suo posto un tuo dente d’oro.",
        ],
      },
    ],
    "open": "Tavola per tutti",
    "openText":
        "Materia. Rovescia il carretto. I piatti si saldano in un ponte lungo quanto la sala. Cade quando passa l’ultimo. Perdi il servizio.",
    "deed":
        "Riporta a una sposa ciò che ha rotto. Ascoltala prima di ripararlo.",
    "redImmune": true,
    "ashCopy": false,
    "difficulty": 2,
  },
  {
    "id": "sole-08",
    "group": "Gli Oculus e le loro capacità speciali",
    "name": "Ruma Noveviti",
    "role": "Mischia",
    "line": "«Chi mi tiene il grembiule? È quello buono.»",
    "race": "Minotaura",
    "trait":
        "Distingui dall’odore se in una stanza ha dormito qualcuno durante l’ultima notte.",
    "title": "La prima pagnotta",
    "gift":
        "Una volta per scena puoi spostare un compagno disposto a farsi prendere in braccio insieme al tuo passo.",
    "blind": "Subisci un ostacolo se spingi qualcuno verso le fiamme.",
    "art": "Lievito selvatico",
    "sign": "In mano tua un impasto si gonfia a vista d’occhio.",
    "story":
        "Tuo padre ti ha lasciato un forno con nove viti. Ogni volta che ne allenti una, il pane lievita il doppio e il forno si sposta verso il porto. Ne resta una.",
    "equipment": "Pala di ferro, farina, guanti da forno.",
    "armor": "Grembiule a scaglie",
    "dice": [6, 4, 6, 4],
    "level": 2,
    "hp": 7,
    "specialties": [
      "Tenuta",
      "Sopravvivenza",
      "Controllo corporeo",
      "Empatia",
      "Comando",
      "Artigianato",
    ],
    "token": "Vite di ottone",
    "tokenText":
        "Stringila nella parete. Senti per un gesto quello che avviene dall’altra parte.",
    "clone": false,
    "talents": [
      {
        "name": "Sfornata",
        "stat": 2,
        "forms": [
          "Solleva un nemico piccolo con la pala. Lo sposti di un passo e infliggi 1 danno.",
          "Rovescia anche chi è grande come te. Infliggi 2 danni e spostalo.",
          "Se alle sue spalle c’è una parete dai 3 danni e incastri la pala. Per recuperarla devi liberarla a mano.",
        ],
      },
      {
        "name": "Crosta",
        "stat": 0,
        "forms": [
          "Interponi la spalla. Prendi tu un colpo per un vicino e ne riduci il danno di 1. Vale come tuo gesto.",
          "Fai da cuneo a una porta e resisti a una spinta di gruppo per un giro.",
          "Cancella un crollo su chi ripara sotto di te. Resti Legata sotto il peso finché qualcuno ti tira fuori.",
        ],
      },
      {
        "name": "Madre acida",
        "stat": 2,
        "forms": [
          "Blocca una fessura o una ruota con una manciata di impasto.",
          "La pasta avvolge un piede. Il bersaglio è Legato.",
          "La pasta monta fino alla vita di due vicini. Sono Legati. Perdi il tuo lievito fino alla prossima pausa.",
        ],
      },
    ],
    "open": "La bocca del forno",
    "openText":
        "Resilienza. Offri l’ultima pagnotta al fuoco. Per un giro puoi spalancare un varco fra le fiamme e portare fuori tutti i vicini. La pala fonde.",
    "deed": "Dividi il pane di domani tra gli sconosciuti di oggi.",
    "redImmune": true,
    "ashCopy": false,
    "difficulty": 2,
  },
  {
    "id": "sole-09",
    "group": "Gli Oculus e le loro capacità speciali",
    "name": "Matilde Conti",
    "role": "Sostegno",
    "line": "«Mandatemi pure all’inferno. Mi devono sei mesi.»",
    "race": "Nana dei registri",
    "trait":
        "Sai contare esattamente persone e oggetti visibili con un colpo d’occhio.",
    "title": "La creditrice",
    "gift":
        "Una volta per scena un debitore indica chi può pagare al suo posto, se lo sai nominare.",
    "blind": "Hai un ostacolo a chiedere una cosa in regalo.",
    "art": "Partita doppia",
    "sign": "Una cifra alterata macchia il polpastrello di verde.",
    "story":
        "Tieni i conti di due ospizi e di una banda di scassinatori. Hai prestato la stessa chiave a entrambi. Stanotte te ne hanno restituite tre.",
    "equipment": "Mazzo di chiavi, registro, gesso verde.",
    "armor": "Fascia di maglia",
    "dice": [4, 6, 4, 6],
    "level": 2,
    "hp": 5,
    "specialties": [
      "Sopravvivenza",
      "Empatia",
      "Inganno",
      "Artigianato",
      "Percezione",
      "Sigilli",
    ],
    "token": "Chiave spaiata",
    "tokenText":
        "Infila la chiave in una serratura. Scopri quante copie esistono e se una è nei paraggi.",
    "clone": false,
    "talents": [
      {
        "name": "Anticipo",
        "stat": 1,
        "forms": [
          "Indica chi aiuti e quale attrezzo gli presti. Ha un aiuto al prossimo gesto adatto.",
          "In cambio del prestito cancella Fratturato a chi lo riceve.",
          "Aiuta due alleati a scambiarsi di posto anche se uno è Legato. Il legame si trasferisce a te.",
        ],
      },
      {
        "name": "Sotto chiave",
        "stat": 3,
        "forms": [
          "Sigilla una piccola serratura finché tieni stretta la chiave.",
          "Chi tenta di aprire è Legato alla maniglia.",
          "Chiudi un passaggio per un giro intero. Funziona in entrambe le direzioni. Lascia sul posto la chiave.",
        ],
      },
      {
        "name": "Mora",
        "stat": 1,
        "forms": [
          "Chi non mantiene una promessa fatta a te diventa Esposto quando gli mostri la firma.",
          "Se nega il debito di fronte a un testimone, subisce anche 1 danno.",
          "Strappa la ricevuta. Infliggi 2 danni e rendilo Esposto. Non hai più prove contro di lui.",
        ],
      },
    ],
    "open": "Saldi di fine anno",
    "openText":
        "Volontà. Pareggia i conti di due alleati consenzienti. Sposta fino a 3 Vita fra i due, lasciando almeno 1 a chi dona. Il registro perde l’ultima pagina.",
    "deed": "Cancella un debito vero lasciando che il costo ricada su di te.",
    "redImmune": true,
    "ashCopy": false,
    "difficulty": 2,
  },
  {
    "id": "sole-10",
    "group": "Gli Oculus e le loro capacità speciali",
    "name": "Berto Miracoli",
    "role": "Distanza",
    "line": "«Miracoli è il cognome. Per il resto si fa a ore.»",
    "race": "Umano delle Rovine",
    "trait":
        "Dentro un condotto stretto puoi girarti anche con lo zaino sulle spalle.",
    "title": "Il santo dei tetti",
    "gift": "Una volta per scena sai se un tetto regge il tuo peso.",
    "blind": "Hai un ostacolo quando lasci indietro chi soffre di vertigini.",
    "art": "Cielo di fuliggine",
    "sign": "Su un muro pulito puoi tracciare il contorno di un fumo antico.",
    "story":
        "Hai dipinto le stelle sul cappotto nell’ordine in cui le hai viste dal fondo dei camini. Stanotte una ha cambiato posizione. Sotto quel tetto vive il tuo ex marito.",
    "equipment": "Balestra corta, scovolo, gancio, mantello a stelle.",
    "armor": "",
    "dice": [4, 4, 6, 6],
    "level": 2,
    "hp": 6,
    "specialties": [
      "Sopravvivenza",
      "Controllo corporeo",
      "Inganno",
      "Precisione",
      "Artigianato",
      "Percezione",
    ],
    "token": "Ricevuta celeste",
    "tokenText":
        "Soffia sulla ricevuta. Vedi il quartiere per un istante dalla cima del camino più alto.",
    "clone": false,
    "talents": [
      {
        "name": "Spazzola volante",
        "stat": 2,
        "forms": [
          "Un colpo di balestra disperde la cenere. Dai 1 danno e scopri un nemico Velato.",
          "Infliggi 2 danni. Lasci un segno scuro visibile anche se il bersaglio torna Velato.",
          "Dall’alto spara in una condotta. Dai 3 danni a chi ne sorveglia lo sbocco. Per un giro la tosse rivela dove sei.",
        ],
      },
      {
        "name": "Stella polare",
        "stat": 3,
        "forms": [
          "Segna un punto con la fuliggine. Ti orienti sempre verso di esso per la scena.",
          "Un altro portatore del segno può indicarti una deviazione senza parlare.",
          "I due segni scambiano un piccolo oggetto che passa per un camino. Il cappotto perde una stella.",
        ],
      },
      {
        "name": "Direttissima",
        "stat": 2,
        "forms": [
          "Aggancia una gronda e sali fino al primo appiglio.",
          "Nel salto porta un compagno disposto a seguirti.",
          "Se sei già in alto trascina in salvo due persone appese. Taglia la corda dietro di voi.",
        ],
      },
    ],
    "open": "Processione sul tetto",
    "openText":
        "Oculum. Spegni l’unica luce che porti. Le stelle cucite al mantello disegnano il percorso libero fino a un tetto che conosci. Le perdete all’arrivo.",
    "deed":
        "Resta a pulire una casa anche dopo aver saputo che nessuno ti pagherà.",
    "redImmune": true,
    "ashCopy": false,
    "difficulty": 2,
  },
  {
    "id": "sole-11",
    "group": "Gli Oculus e le loro capacità speciali",
    "name": "Sir Gualco",
    "role": "Mischia",
    "line": "«Non lasciatemi mai solo con un airone.»",
    "race": "Ranide",
    "trait":
        "Rimani sott’acqua per una scena finché non provi a pronunciare un discorso.",
    "title": "Sua Umidità",
    "gift":
        "Una volta per scena imponi un attimo di silenzio mostrando il sigillo a una guardia.",
    "blind": "Se ignorano il tuo vero nome hai un ostacolo nel dare ordini.",
    "art": "Acqua bassa",
    "sign": "L’acqua ferma si increspa verso di te quando tossisci.",
    "story":
        "Il tuo regno misura sei passi a seconda di quanto piove. Da ieri si può attraversare senza bagnarsi i piedi. Sotto il fango è comparsa una scala di marmo.",
    "equipment": "Spadone a foglia, catino, sigillo cerato.",
    "armor": "Usbergo reale",
    "dice": [6, 4, 6, 4],
    "level": 2,
    "hp": 7,
    "specialties": [
      "Tenuta",
      "Sopravvivenza",
      "Empatia",
      "Comando",
      "Precisione",
      "Riflessi",
    ],
    "token": "Corona storta",
    "tokenText":
        "Posala sulla testa di un altro. Parlate sott’acqua e vi capite per un’intera scena.",
    "clone": false,
    "talents": [
      {
        "name": "Affondo regale",
        "stat": 2,
        "forms": [
          "Salta da un bordo asciutto su uno bagnato. Infliggi 2 danni a un nemico all’arrivo.",
          "All’atterraggio spingi anche un secondo avversario di un passo.",
          "Atterra di punta per 3 danni. Se non c’è acqua nel punto d’arrivo subisci 1 danno.",
        ],
      },
      {
        "name": "Catino d’arme",
        "stat": 0,
        "forms": [
          "Prepara il catino contro un colpo da lontano. Riduci di 2 il primo danno contro te o un vicino.",
          "Se lo annulli del tutto l’attaccante è Esposto.",
          "Rimanda il colpo al mittente per 2 danni. Il catino si buca e non protegge più fino alla riparazione.",
        ],
      },
      {
        "name": "Lingua lunga",
        "stat": 2,
        "forms": [
          "Recupera un oggetto leggero e incustodito a un passo da te.",
          "Prendi anche quello che un nemico ha appena lasciato cadere prima che lo recuperi.",
          "Strappa una chiave o un coltello da una cintura. Sei Esposto finché non lo posi.",
        ],
      },
    ],
    "open": "Il confine avanza",
    "openText":
        "Resilienza. Capovolgi il catino su una crepa. L’acqua solleva tutti i vicini fino al primo piano. Ti manca il fiato per parlare fino alla pausa.",
    "deed":
        "Affida la corona a qualcuno abbastanza piccolo da non essere preso sul serio.",
    "redImmune": true,
    "ashCopy": false,
    "difficulty": 2,
  },
  {
    "id": "sole-12",
    "group": "Gli Oculus e le loro capacità speciali",
    "name": "Naìl",
    "role": "Sostegno",
    "line": "«L’ultima nota la decide chi resta.»",
    "race": "Elfo delle gallerie",
    "trait": "Distinguendo il passo di chi conosci sai se cammina da solo.",
    "title": "Il congedo",
    "gift":
        "Una volta per scena puoi raccogliere le ultime parole rimaste in una stanza vuota.",
    "blind": "Se vuoi coprire una voce che implora aiuto hai un ostacolo.",
    "art": "Arco muto",
    "sign": "Il crine dello strumento freme sul tempo di un cuore vicino.",
    "story":
        "Ai funerali suoni bendato per lasciare ai vivi la libertà di piangere. Oggi qualcuno ha messo due monete sulla benda prima di chiederti di suonare.",
    "equipment": "Violino bianco, arco a seghetto, benda.",
    "armor": "Giaco imbottito",
    "dice": [4, 6, 4, 6],
    "level": 2,
    "hp": 5,
    "specialties": [
      "Sopravvivenza",
      "Empatia",
      "Comando",
      "Riflessi",
      "Percezione",
      "Medicina",
    ],
    "token": "Archetto d’osso",
    "tokenText":
        "Striscialo sul legno di un uscio. Riconosci la voce che lo ha attraversato più spesso.",
    "clone": false,
    "talents": [
      {
        "name": "Nota tenuta",
        "stat": 3,
        "forms": [
          "Scegli un alleato che ti sente. Finché resti fermo e suoni gli dai un aiuto al prossimo tiro.",
          "La nota gli permette anche di scrollarsi di dosso Fratturato.",
          "Mantieni la nota mentre due alleati trascinano un terzo. Ognuno dei due ha un aiuto e il ferito non subisce Brucia per un giro.",
        ],
      },
      {
        "name": "Stonatura",
        "stat": 1,
        "forms": [
          "Un nemico che ti ascolta perde il filo e diventa Esposto.",
          "Un ordine appena gridato arriva come rumore. Il capo diventa Esposto.",
          "Spezza una corda. Infliggi 2 danni al capo e rendilo Esposto. La sua voce resta roca per la scena.",
        ],
      },
      {
        "name": "Suono cavo",
        "stat": 3,
        "forms": [
          "Batti il legno sul pavimento. Senti dove si apre un vuoto.",
          "Conti quanti corpi si muovono dietro la parete.",
          "Distingui il passo che conosci fra tutti. Chi lo segue raggiunge la fonte al buio. Devi toglierti la benda.",
        ],
      },
    ],
    "open": "Bis per i vivi",
    "openText":
        "Volontà. Suona una canzone cara a chi è a terra. Si rialza a 1 Vita e può chiamare aiuto. Dimentichi il volto di chi ti ha insegnato il brano.",
    "deed": "Lascia che l’ultima parola sia di chi sa di averti deluso.",
    "redImmune": true,
    "ashCopy": false,
    "difficulty": 2,
  },
  {
    "id": "sole-13",
    "group": "Gli Oculus e le loro capacità speciali",
    "name": "Velia Settegradi",
    "role": "Distanza",
    "line": "«Un tetto rosso. Tre neri. Manca il mio.»",
    "race": "Draconide",
    "trait":
        "Riconosci al tatto la direzione da cui un metallo ha ricevuto calore.",
    "title": "La traghettatrice",
    "gift":
        "Una volta per scena trovi un appiglio per due persone su una sponda.",
    "blind":
        "Se sei la prima ad abbandonare un luogo in pericolo hai un ostacolo.",
    "art": "Rame vivo",
    "sign": "Un filo sospeso trema sopra il calore di un vivente.",
    "story":
        "Su ogni treccia annodi un filo di rame per la famiglia che hai traghettato oltre il canale. C’è un filo che conduce fuori dall’acqua e non ricordi chi regga l’altro capo.",
    "equipment": "Arco ricurvo, filo di rame, sei quadrelli di selce.",
    "armor": "",
    "dice": [4, 6, 6, 4],
    "level": 2,
    "hp": 6,
    "specialties": [
      "Tenuta",
      "Sopravvivenza",
      "Empatia",
      "Precisione",
      "Artigianato",
      "Percezione",
    ],
    "token": "Anello del molo",
    "tokenText":
        "Posalo su una cima. Per un gesto regge da sola il peso di un carro.",
    "clone": false,
    "talents": [
      {
        "name": "Sutura",
        "stat": 2,
        "forms": [
          "Tendi il rame fra due appigli. Il primo che forza il filo è Legato.",
          "Al primo strappo infliggi anche 1 danno.",
          "Se hai già teso il filo, scaldalo. Dai 2 danni e rendi Esposto chi lo tiene. Il rame fonde.",
        ],
      },
      {
        "name": "Tiro a caldo",
        "stat": 2,
        "forms": [
          "Colpisci di rimbalzo un bersaglio dietro un riparo per 2 danni.",
          "Al rimbalzo puoi troncare anche una corda sottile.",
          "Scaglia il colpo attraverso una brace per 3 danni. Lasci la corda dell’arco fumante. Devi cambiarla.",
        ],
      },
      {
        "name": "In cordata",
        "stat": 1,
        "forms": [
          "Lega il polso di un alleato al tuo. Finché siete uniti gli dai un aiuto per un salto.",
          "Al primo strappo lo tiri in salvo da un bordo anche se è privo di sensi.",
          "Porta in salvo due alleati seguendo il rame a ritroso. Resti tu sospesa al posto loro.",
        ],
      },
    ],
    "open": "Il grande telaio",
    "openText":
        "Materia. Raccogli tre fili tesi nella stessa stanza. Solleva una rete che arresta una caduta di gruppo. Ogni filo che usi si spezza.",
    "deed":
        "Segui un filo di cui non riconosci più il proprietario. Riportalo a casa.",
    "redImmune": true,
    "ashCopy": false,
    "difficulty": 3,
  },
  {
    "id": "sole-14",
    "group": "Gli Oculus e le loro capacità speciali",
    "name": "Ada Martello",
    "role": "Mischia",
    "line": "«Se devi mentire, figliolo, fallo con cura. Ho tutta la notte.»",
    "race": "Umana delle Corti",
    "trait":
        "Capisci dall’usura di un sigillo quale parte del documento è stata letta più volte.",
    "title": "La rimandata",
    "gift":
        "Dopo una testimonianza puoi chiedere al Master quale frase è stata preparata. Una volta per scena.",
    "blind": "Hai un ostacolo contro chi ti ha appena concesso pietà.",
    "art": "Peso della prova",
    "sign": "Le bilance pendono verso l’oggetto che nomini, se è vicino.",
    "story":
        "Sessantacinque anni, due ginocchia rifatte e una condanna da ritirare. L’uomo a cui devi le scuse questa mattina ti ha ceduto il posto sul carro.",
    "equipment": "Mazzuolo, bilancia a mano, due pesi di ghisa.",
    "armor": "Toga di anelli",
    "dice": [6, 4, 6, 4],
    "level": 2,
    "hp": 7,
    "specialties": [
      "Tenuta",
      "Controllo corporeo",
      "Empatia",
      "Inganno",
      "Comando",
      "Percezione",
    ],
    "token": "Busta chiusa",
    "tokenText":
        "Mostrala alla persona che l’ha scritta. Ti indica il destinatario con lo sguardo.",
    "clone": false,
    "talents": [
      {
        "name": "Primo richiamo",
        "stat": 2,
        "forms": [
          "Colpisci per 2 danni. Enuncia l’azione che vuoi fermare.",
          "Dopo 2 danni l’avversario lascia cadere un oggetto impugnato male.",
          "Contro chi compie l’azione già vietata dai 3 danni e rendilo Esposto. Cedi il martello a un testimone.",
        ],
      },
      {
        "name": "Riserva",
        "stat": 0,
        "forms": [
          "Metti la mano sulla bilancia. Fino al tuo turno non possono spostare te o un vicino con la forza.",
          "Se tentano, il primo a spingere è Fratturato.",
          "Tieni aperto un varco per tutti. Poi il braccio cede. Sei Fratturata.",
        ],
      },
      {
        "name": "Contrappeso",
        "stat": 2,
        "forms": [
          "Lancia un peso di ghisa per sbilanciare una struttura. Il prossimo a muoverla ha un aiuto.",
          "Capovolgi una copertura mobile e rivoltala contro chi la usava.",
          "Fa’ cadere due nemici dalla stessa pedana per 1 danno ciascuno. Anche il tuo lato crolla.",
        ],
      },
    ],
    "open": "La sentenza a terra",
    "openText":
        "Resilienza. Spezza i piatti della bilancia a terra. Tutti depongono ciò che hanno in mano per un gesto. Anche tu. La bilancia è persa.",
    "deed": "Chiedi perdono davanti a chi ti crede infallibile.",
    "redImmune": true,
    "ashCopy": false,
    "difficulty": 3,
  },
  {
    "id": "sole-15",
    "group": "Gli Oculus e le loro capacità speciali",
    "name": "Piuma di Corte",
    "role": "Sostegno",
    "line": "«Questo non è rubare. È recapitare in ordine inverso.»",
    "race": "Arpia",
    "trait":
        "Plani da un piano al successivo se le mani sono libere e le ali asciutte.",
    "title": "La postina",
    "gift": "Sai sempre da quale lato di una casa si può passare un biglietto.",
    "blind": "Con una lettera aperta in mano hai un ostacolo a mentire.",
    "art": "Inchiostro migratore",
    "sign":
        "Le parole che sussurri passano da un foglio all’altro per un istante.",
    "story":
        "Consegni lettere d’amore alle finestre sbagliate per far conoscere i vicini. La più bella ti è tornata chiusa, con un minuscolo becco che la picchietta da dentro.",
    "equipment": "Borsa di lettere, laccetti, pennino e campanello.",
    "armor": "Spallaccio di corno",
    "dice": [4, 6, 4, 6],
    "level": 2,
    "hp": 5,
    "specialties": [
      "Sopravvivenza",
      "Empatia",
      "Inganno",
      "Precisione",
      "Riflessi",
      "Percezione",
    ],
    "token": "Francobollo d’oro",
    "tokenText":
        "Applicalo alla porta di una casa. Per un gesto chi è dentro può sentirti anche dal fondo della strada.",
    "clone": false,
    "talents": [
      {
        "name": "Consegna urgente",
        "stat": 1,
        "forms": [
          "Grida una parola d’ordine a un alleato. Ha un aiuto se agisce prima che qualcuno la ripeta.",
          "L’alleato può anche passarti un oggetto mentre agisce.",
          "Due alleati si danno il cambio dallo stesso riparo. Entrambi hanno un aiuto. Tu rimani Esposta.",
        ],
      },
      {
        "name": "Errore di recapito",
        "stat": 3,
        "forms": [
          "Porta un sussurro all’orecchio sbagliato. L’ascoltatore è Esposto.",
          "Cambia la direzione apparente di una voce e attira altrove chi la stava cercando.",
          "Se hai una firma puoi far giungere un contrordine a una squadra. Brucia la lettera. Lo sentirà anche chi comanda.",
        ],
      },
      {
        "name": "Becco di carta",
        "stat": 3,
        "forms": [
          "Un foglio piegato percorre un corridoio e torna col colore della porta in fondo.",
          "Torna con l’impronta di una piccola serratura.",
          "Riporta una parola letta oltre la porta da te indicata. Il foglio strilla nel venire aperto.",
        ],
      },
    ],
    "open": "Tutte le finestre",
    "openText":
        "Oculum. Lascia volare il contenuto della borsa. Per un giro ogni stanza con finestra riceve lo stesso messaggio. Rinunci alla segretezza delle lettere.",
    "deed":
        "Porta una brutta notizia al vero indirizzo. Aspetta finché ti rispondono.",
    "redImmune": true,
    "ashCopy": false,
    "difficulty": 3,
  },
  {
    "id": "sole-16",
    "group": "Gli Oculus e le loro capacità speciali",
    "name": "Terso",
    "role": "Distanza",
    "line": "«Mai tirare al primo rumore. È quello che ti vuole morto.»",
    "race": "Ratfolk",
    "trait":
        "Percepisci una corrente d’aria dietro una parete se la tocchi con i baffi.",
    "title": "Il guardasponde",
    "gift":
        "Una volta per scena distingui a orecchio se una barriera sta per cedere.",
    "blind": "Con l’acqua sopra il petto hai un ostacolo a prendere la mira.",
    "art": "Eco delle chiuse",
    "sign": "Sei tu a decidere da quale lato della grata cade una goccia.",
    "story":
        "Cerchi il fratello che ha costruito la chiusa con te. Sui progetti, accanto alla tua firma, c’è il disegno preciso di un ratto con la sciarpa gialla.",
    "equipment": "Arco da fogna, specchietto, rocchetto e sciarpa.",
    "armor": "Cuoio cerato",
    "dice": [4, 4, 6, 6],
    "level": 2,
    "hp": 5,
    "specialties": [
      "Tenuta",
      "Sopravvivenza",
      "Controllo corporeo",
      "Precisione",
      "Riflessi",
      "Percezione",
    ],
    "token": "Dente d’argento",
    "tokenText":
        "Mordi una grata. Una sola sbarra si piega quanto basta a farti passare.",
    "clone": false,
    "talents": [
      {
        "name": "Secondo rumore",
        "stat": 2,
        "forms": [
          "Se un alleato fa rumore per distrarre un nemico, infliggi 2 danni senza tradire la posizione.",
          "Dai 2 danni e rendi Esposto chi si gira.",
          "Se un nemico si volta verso l’esca, infliggi 3 danni e porta anche l’esca al coperto. Lasci cadere l’arco.",
        ],
      },
      {
        "name": "Periscopio",
        "stat": 3,
        "forms": [
          "Una pozza ti mostra un angolo cieco vicino.",
          "Svela un nemico Velato e un passaggio sotto il pavimento, se c’è.",
          "Un compagno vede la stessa scena dalla tua pupilla e ha un aiuto. Resti cieco per un gesto.",
        ],
      },
      {
        "name": "Nodo d’alzaia",
        "stat": 2,
        "forms": [
          "Fissa un attrezzo lontano alla tua cintura. Tiralo verso di te.",
          "Il nodo trattiene il piede di un inseguitore. È Legato.",
          "Chiudi di scatto un cancello già collegato al nodo. Separa due avversari e spezza la cintura.",
        ],
      },
    ],
    "open": "Controcorrente",
    "openText":
        "Oculum. Lega lo specchio alla chiusa. Per un giro inverte lo scorrere dell’acqua in un canale. La tua ultima immagine resta al fondo al suo posto.",
    "deed":
        "Affida la sciarpa a qualcuno e torna nella chiusa senza più distinguerti da tuo fratello.",
    "redImmune": true,
    "ashCopy": false,
    "difficulty": 3,
  },
  {
    "id": "sole-17",
    "group": "Gli Oculus e le loro capacità speciali",
    "name": "Moro e Lino",
    "role": "Mischia",
    "line": "«Piano con le parole. Lino le ripete a mia madre.»",
    "race": "Mezzorco",
    "trait":
        "Capisci dal canto di un uccello se il pericolo è a terra o in cielo.",
    "title": "La montagna gentile",
    "gift":
        "Una volta per scena apri un passaggio nella folla se porti un ferito.",
    "blind": "Hai un ostacolo ad alzare la voce con un innocente.",
    "art": "Ferro piumato",
    "sign": "Un oggetto leggero resta in aria per il tempo di un fischio.",
    "story":
        "Hai promesso di riportare Lino al reparto dei bambini prima del tramonto. L’uccellino si rifiuta di entrare nella gabbia da quando ne hanno fatto un lampadario.",
    "equipment": "Scure senza punta, semini, gabbia d’ottone.",
    "armor": "Piastre ricamate",
    "dice": [6, 4, 6, 4],
    "level": 2,
    "hp": 7,
    "specialties": [
      "Tenuta",
      "Sopravvivenza",
      "Empatia",
      "Comando",
      "Riflessi",
      "Percezione",
    ],
    "token": "Gabbia aperta",
    "tokenText":
        "Spezza il lucchetto. Un vincolo comune che trattiene un vicino si apre a sua volta.",
    "clone": false,
    "talents": [
      {
        "name": "Piatto della scure",
        "stat": 2,
        "forms": [
          "Colpisci per 2 danni oppure spingi via un vicino senza ferirlo.",
          "Infliggi 2 danni e spingi il bersaglio di un passo.",
          "Se non ci sono innocenti sulla traiettoria dai 3 danni e getta il nemico oltre un riparo. La scure vola con lui.",
        ],
      },
      {
        "name": "Sotto l’ala",
        "stat": 0,
        "forms": [
          "Prendi un colpo per un vicino. Riduci il danno di 1 se hai un braccio libero. Spendi il tuo gesto.",
          "Se resti in piedi sposta anche il protetto alle tue spalle.",
          "Ripara due vicini dallo stesso colpo. Subisci il danno una volta soltanto. Ti ritrovi a terra.",
        ],
      },
      {
        "name": "Lino ha visto",
        "stat": 2,
        "forms": [
          "Indica con lo sguardo un angolo. Dal canto capisci se è sicuro.",
          "Il canto guida un alleato Velato fino a te anche al buio.",
          "Il canto attira lontano un inseguitore. Per riavere Lino devi raggiungere il suo nuovo rifugio.",
        ],
      },
    ],
    "open": "Braccia al cielo",
    "openText":
        "Resilienza. Solleva senza sforzo un ostacolo grande come un carro fino al prossimo giro. Quando torna il peso subisci 1 danno e devi lasciarlo.",
    "deed":
        "Consegna il primo seme della giornata a una creatura di cui avevi paura.",
    "redImmune": true,
    "ashCopy": false,
    "difficulty": 3,
  },
  {
    "id": "sole-18",
    "group": "Gli Oculus e le loro capacità speciali",
    "name": "Pio delle Postille",
    "role": "Sostegno",
    "line": "«Posso anche firmare col sangue, ma scrive male.»",
    "race": "Umano delle Torri",
    "trait":
        "Conservi a memoria una pagina letta per intero finché non ne scegli un’altra.",
    "title": "Il postillatore",
    "gift":
        "Una volta per scena riconosci la mano che ha corretto un testo già noto.",
    "blind": "Se dai un ordine diretto senza spiegarti hai un ostacolo.",
    "art": "Nota a margine",
    "sign": "L’inchiostro si sposta verso la parola a cui stai pensando.",
    "story":
        "Ti hanno assunto per togliere una virgola da una legge. A causa di quella virgola ora la piazza appartiene a un mendicante. Stai facendo di tutto per nasconderlo ai notai.",
    "equipment": "Piuma, inchiostro rosa, fischietto e calamaio.",
    "armor": "",
    "dice": [4, 6, 4, 6],
    "level": 2,
    "hp": 6,
    "specialties": [
      "Tenuta",
      "Empatia",
      "Inganno",
      "Comando",
      "Precisione",
      "Sigilli",
    ],
    "token": "Piumino rosa",
    "tokenText":
        "Una parola scritta con questa piuma rimane leggibile per la scena anche sotto acqua, fuoco o vernice.",
    "clone": false,
    "talents": [
      {
        "name": "Asterisco",
        "stat": 1,
        "forms": [
          "Un alleato che segue la tua breve nota ottiene un aiuto per un gesto di precisione.",
          "L’aiuto vale anche per un secondo alleato che ripete il gesto.",
          "La nota cambia mani e libera da Fratturato due lettori. Tu resti Fratturato per il tremore alle dita.",
        ],
      },
      {
        "name": "Punto fermo",
        "stat": 3,
        "forms": [
          "Traccia un punto sull’ombra di un piede. Il bersaglio è Legato finché cancella la macchia.",
          "Se si libera spezzando la superficie diventa Esposto.",
          "Sotto una luce ferma lega insieme due ombre vicine. Devi restare fermo sulla tua.",
        ],
      },
      {
        "name": "Errata corrige",
        "stat": 3,
        "forms": [
          "Sotto una cancellatura leggi l’ultima parola che c’era.",
          "Una firma nascosta riappare su tutte le copie nella stanza.",
          "Ricostruisci la parte bruciata di un contratto se ne hai almeno metà. Sacrifica la pagina che ricordi.",
        ],
      },
    ],
    "open": "Entrata in vigore",
    "openText":
        "Volontà. Fai firmare a due nemici la stessa frase di tregua. Finché la leggi ad alta voce chi accetta può allontanarsi. In fondo devi firmare anche tu.",
    "deed":
        "Fa’ riconoscere a un povero un diritto che ti farebbe comodo usurpare.",
    "redImmune": true,
    "ashCopy": false,
    "difficulty": 3,
  },
  {
    "id": "hidenas-01",
    "group": "Hidenas",
    "name": "Ilde Nerofilo",
    "role": "Distanza",
    "line": "«Leda conta fino a tre. Io ho promesso di provarci.»",
    "race": "Umana di Hidenas",
    "trait":
        "Toccando una parete riconosci il punto in cui qualcuno ha già provato a sfondarla.",
    "title": "La spaccamura",
    "gift":
        "Una volta per scena trovi il lato sicuro di un cedimento imminente.",
    "blind": "Hai un ostacolo a manovrare di nascosto dopo il primo botto.",
    "art": "Esplosione",
    "sign":
        "Una pallina di polvere scoppia tra le dita con il suono di un tappo.",
    "story":
        "La stessa ciocca bianca di Leda. La stessa bruciatura sottile sulla guancia destra. Da piccole vi scambiavate i posti alla fucina. Oggi tua sorella porta ancora una chiave che tu dovresti aver distrutto.",
    "equipment": "Pietre cave, guanto da getto, pianta delle scale.",
    "armor": "Giubba di scaglie",
    "dice": [4, 6, 6, 4],
    "level": 2,
    "hp": 5,
    "specialties": [
      "Tenuta",
      "Sopravvivenza",
      "Comando",
      "Precisione",
      "Riflessi",
      "Artigianato",
    ],
    "token": "Ghiaia sonora",
    "tokenText":
        "Spezzala sul pavimento. Senti per un gesto quanti piani abitati ci sono sotto di te.",
    "clone": false,
    "talents": [
      {
        "name": "Un palmo di cielo",
        "stat": 2,
        "forms": [
          "Scaglia una pietra cava. Esplode per 2 danni a distanza.",
          "Il colpo da 2 danni spinge il bersaglio di un passo nella direzione indicata prima del tiro.",
          "Un colpo dritto per 3 danni oppure un ventaglio di schegge per 1 danno a ciascuno di tre vicini. Rimani Esposta.",
        ],
      },
      {
        "name": "Porta nuova",
        "stat": 2,
        "forms": [
          "Apri in un muro lesionato un varco grande come una testa.",
          "Il foro lascia passare una persona alla volta e la polvere vela la prima.",
          "Apri un corridoio in una barricata. Fai scegliere a un altro quale sostegno resterà in piedi. L’altro lato cede.",
        ],
      },
      {
        "name": "Conto alla rovescia",
        "stat": 1,
        "forms": [
          "Pronuncia un numero. Chi ti ha già vista all’opera esita e diventa Esposto.",
          "Fai partire il rumore da un altro punto che vedi. Un alleato ha un aiuto per aggirarlo.",
          "Scoppiano tutti i tuoi sassolini insieme. Chi stava dando un ordine lo perde. Due alleati possono fare un passo. Sei disarmata.",
        ],
      },
    ],
    "open": "La decima finestra",
    "openText":
        "Materia. Ricalca con le dita la sagoma di una casa. Puoi spalancare un lato di una torre e liberarne gli occupanti. Poi reggi la breccia da sola finché passa l’ultimo.",
    "deed":
        "Prima di aprire un varco chiedi chi c’è dall’altra parte. Dagli il tempo di uscire.",
    "redImmune": false,
    "ashCopy": false,
    "difficulty": 1,
  },
  {
    "id": "hidenas-02",
    "group": "Hidenas",
    "name": "Leda Nerofilo",
    "role": "Sostegno",
    "line": "«Uno. Due. Ilde, stavolta aspetta.»",
    "race": "Umana di Hidenas",
    "trait":
        "A occhi chiusi riconosci dalla vibrazione se una catena di torre è ancora in tiro.",
    "title": "La campanara",
    "gift":
        "Una volta per scena trasmetti un segnale a un alleato che tocca lo stesso metallo.",
    "blind":
        "Con i piedi staccati da un sostegno hai un ostacolo a deviare energia.",
    "art": "Fulmine",
    "sign": "Fra due anelli vicini scocca un filo di luce azzurra.",
    "story":
        "La stessa ciocca bianca di Ilde. La stessa bruciatura sottile sulla guancia destra. Dormi con una chiave in bocca. Ti hanno affidato la catena che fa suonare tutte le torri tranne quella dove siete nate.",
    "equipment": "Catena di rame, chiave a sette denti, rocchetto.",
    "armor": "Guanti foderati",
    "dice": [4, 6, 4, 6],
    "level": 2,
    "hp": 5,
    "specialties": [
      "Tenuta",
      "Empatia",
      "Comando",
      "Artigianato",
      "Percezione",
      "Sigilli",
    ],
    "token": "Dente d’argento vivo",
    "tokenText":
        "Prova il settimo dente sulla catena. Senti dove si interrompe anche se è sotto terra.",
    "clone": false,
    "talents": [
      {
        "name": "Messa a terra",
        "stat": 3,
        "forms": [
          "Collega un alleato al ferro. Riduci di 2 il prossimo danno da calore o magia prima del tuo turno.",
          "Il contatto libera anche da Brucia. La scarica indica da dove arriva il colpo.",
          "Collega due vicini e annulla una sola scarica che li colpirebbe entrambi. Prendi 1 danno senza protezione.",
        ],
      },
      {
        "name": "Campana muta",
        "stat": 3,
        "forms": [
          "Una scintilla raggiunge un’arma metallica. Il suo portatore è Fratturato.",
          "Unisci due anelli del suo equipaggiamento. È Legato e il metallo suona.",
          "Svuota di luce un sigillo attivo per un giro. Resti Legata alla sua catena finché l’incanto si riaccende.",
        ],
      },
      {
        "name": "Staffetta",
        "stat": 1,
        "forms": [
          "Scegli un compagno sulla rete di catene. La tua voce gli dà un aiuto al prossimo gesto concordato.",
          "Il messaggio raggiunge anche una seconda torre e torna con una risposta di tre parole.",
          "Due alleati lontani ricevono un aiuto per agire insieme. Il nemico può seguirne il percorso fino a te.",
        ],
      },
    ],
    "open": "Corona di tempesta",
    "openText":
        "Oculum. Chiudi un anello metallico intorno al gruppo. Devia un’ondata di magia nella torre vuota che hai indicato. Lì la scala si spezza e tu perdi la chiave.",
    "deed":
        "Spegni una torre a cui tieni per tenere accesa la via di fuga di un altro.",
    "redImmune": false,
    "ashCopy": false,
    "difficulty": 3,
  },
  {
    "id": "hidenas-03",
    "group": "Hidenas",
    "name": "Oma la Cotta",
    "role": "Mischia",
    "line": "«La prima tazza si rompe. Vale anche per i regni.»",
    "race": "Nana del cratere",
    "trait":
        "Distingui la pietra che ha già assorbito troppo calore dalla pietra ancora stabile.",
    "title": "La seconda cottura",
    "gift":
        "Una volta per scena, quando qualcosa si rompe, ne salvi un frammento utile.",
    "blind":
        "Se calpesti una casa appena demolita hai un ostacolo ad affrontarne gli abitanti.",
    "art": "Lava",
    "sign":
        "Fra le nocche si forma una goccia di roccia fusa che si raffredda in aria.",
    "story":
        "Hai modellato i mattoni delle prime torri. Ogni assedio ne tieni uno e ci incidi la data. Il piccolo segno tondo sotto lo zigomo è la firma di un bambino che tirò troppo presto una tazza dal forno.",
    "equipment": "Maglio da cava, stampo, sacco di argilla.",
    "armor": "Manopola di basalto",
    "dice": [6, 4, 6, 4],
    "level": 2,
    "hp": 7,
    "specialties": [
      "Tenuta",
      "Sopravvivenza",
      "Controllo corporeo",
      "Precisione",
      "Artigianato",
      "Percezione",
    ],
    "token": "Tazza di terra nera",
    "tokenText":
        "Rovescia la tazza su una crepa. Il contenuto si solidifica e tiene insieme il muro fino al termine della scena.",
    "clone": false,
    "talents": [
      {
        "name": "Pugno di colata",
        "stat": 2,
        "forms": [
          "Colpisci un vicino per 2 danni. Lasci un’impronta rossa.",
          "Su un’impronta già lasciata infliggi 2 danni e Brucia.",
          "Stringi l’impronta finché cede. Dai 3 danni e rompi una protezione comune. La manopola si salda al pavimento.",
        ],
      },
      {
        "name": "Argine",
        "stat": 0,
        "forms": [
          "Alza una costa di lava fra te e un nemico. Il prossimo alleato dietro ha un aiuto per ripararsi.",
          "La colata raffredda in un gradino che trattiene un inseguitore. È Legato.",
          "La costa chiude una via per la scena. Per tenere salda la base rinunci al prossimo spostamento.",
        ],
      },
      {
        "name": "Vaso incrinato",
        "stat": 2,
        "forms": [
          "Segna un punto cedevole in un’armatura. Chi la indossa è Esposto.",
          "Stacca una piastra. Usala per ridurre di 1 un colpo subito entro la scena.",
          "Ingabbia un’arma nel basalto. Per liberarsi il nemico deve lasciarla. Il tuo maglio resta accanto alla sua arma.",
        ],
      },
    ],
    "open": "Quartiere nuovo",
    "openText":
        "Resilienza. Stringi il mattone su cui hai inciso una data. La lava ricuce una strada distrutta. La data sparisce anche dalla tua memoria.",
    "deed":
        "Restituisci a una famiglia la soglia della casa che hai usato come difesa.",
    "redImmune": false,
    "ashCopy": false,
    "difficulty": 2,
  },
  {
    "id": "hidenas-04",
    "group": "Hidenas",
    "name": "Nilo dell’Ultimo Forno",
    "role": "Distanza",
    "line": "«Quando ci contate, lasciate sempre un posto vuoto.»",
    "race": "Cenerita",
    "trait":
        "Riconosci persone e animali dalle orme lasciate nella polvere anche dopo una folata.",
    "title": "Il secondo turno",
    "gift":
        "Una volta per scena sai chi ha appena attraversato un luogo coperto di cenere.",
    "blind": "Quando piove hai un ostacolo a seguire le tue tracce.",
    "art": "Cenere",
    "sign": "Una manciata disegna per un istante il gesto della tua mano.",
    "story":
        "Una striscia di pelle lucida sale dallo zigomo all’orecchio. Dopo l’incendio della fornace hai iniziato a lasciare due scope contro il muro. Al mattino il lavoro è fatto da entrambi i lati.",
    "equipment": "Cerbottana d’osso, ampolla di cenere, due scope.",
    "armor": "",
    "dice": [4, 4, 6, 6],
    "level": 2,
    "hp": 6,
    "specialties": [
      "Tenuta",
      "Sopravvivenza",
      "Precisione",
      "Riflessi",
      "Percezione",
      "Sigilli",
    ],
    "token": "La seconda scopa",
    "tokenText":
        "Evoca la copia di cenere per la scena. Al primo colpo subito svanisce. Quando tiri, tira il tuo stesso dado e aggiungi al personale metà del suo risultato per difetto. La Forza resta invariata.",
    "clone": false,
    "talents": [
      {
        "name": "Polvere negli occhi",
        "stat": 3,
        "forms": [
          "Un soffio a distanza infligge 1 danno e rende il bersaglio Esposto.",
          "Il soffio stacca la polvere dai muri e svela anche una sagoma Velata.",
          "Colpisci per 2 danni e rendi Esposto il bersaglio. Mostra dove si trova tutto ciò che respirava nel cono, incluso te.",
        ],
      },
      {
        "name": "Dardo spento",
        "stat": 2,
        "forms": [
          "Un grumo compresso colpisce per 2 danni a distanza.",
          "Con 2 danni spezza anche un oggetto fragile che il bersaglio regge.",
          "Se il bersaglio ha calpestato la tua cenere infliggi 3 danni attraverso una fessura. La cerbottana si tappa fino alla pulizia.",
        ],
      },
      {
        "name": "Ricalco",
        "stat": 3,
        "forms": [
          "Ricostruisci con la cenere il contorno di un oggetto sparito.",
          "La sagoma ripete l’ultimo movimento dell’oggetto. Un alleato ha un aiuto per seguirlo.",
          "La sagoma regge il peso di un oggetto per un giro. Se la tocchi si sbriciola. Perdi l’ampolla.",
        ],
      },
    ],
    "open": "L’ultimo respiro del forno",
    "openText":
        "Oculum. Spargi a terra la cenere che porti sul cuore. I vicini passano in un soffio attraverso una grata. Tu resti a ricomporli dall’esterno. La copia si disperde.",
    "deed":
        "Torna indietro di persona dove avresti potuto mandare la copia. Riporta qualcuno per mano.",
    "redImmune": false,
    "ashCopy": true,
    "difficulty": 3,
  },
  {
    "id": "hidenas-05",
    "group": "Hidenas",
    "name": "Brun Cottodue",
    "role": "Mischia",
    "line": "«Ottime notizie. Anche stavolta la barba ricresce.»",
    "race": "Nano di Hidenas",
    "trait":
        "Riconosci se un’armatura è stata riparata in fretta nelle ultime nove ore.",
    "title": "Il ben cotto",
    "gift":
        "Una volta per scena puoi sganciarti da una protezione rovente prima che ti blocchi.",
    "blind": "Se ti strappano gli occhiali hai un ostacolo al lavoro fine.",
    "art": "Fuoco",
    "sign": "Soffi su un chiodo e lo accendi come uno stoppino.",
    "story":
        "Sotto gli occhiali la pelle è chiara. Il resto porta i segni del fuoco che ti sorprese con lo sportello aperto. Da allora hai aggiunto una cerniera a ogni corazza che costruisci.",
    "equipment": "Tenaglie lunghe, mazza da fabbro, occhiali.",
    "armor": "Corazza a cerniera",
    "dice": [6, 4, 6, 4],
    "level": 2,
    "hp": 7,
    "specialties": [
      "Tenuta",
      "Sopravvivenza",
      "Controllo corporeo",
      "Empatia",
      "Precisione",
      "Artigianato",
    ],
    "token": "Stoppino di barba",
    "tokenText":
        "Accendilo. Una fiamma distante che vedi si spegne e ricompare sulla tua mazza.",
    "clone": false,
    "talents": [
      {
        "name": "Barba di brace",
        "stat": 2,
        "forms": [
          "Un colpo vicino dà 1 danno e Brucia.",
          "Serra le tenaglie sul ferro già rovente. Dai 2 danni e lascia il bersaglio Legato alle tenaglie.",
          "Con la mazza su un’arma accesa dai 3 danni. L’arma si spegne e ti ritrovi Esposto.",
        ],
      },
      {
        "name": "Sportello aperto",
        "stat": 0,
        "forms": [
          "Accogli una fiamma nell’armatura. Elimina Brucia da un vicino e accendi il tuo ferro.",
          "Proteggi invece due persone accanto allo stesso fuoco. Ti prendi Brucia.",
          "Raccogli in pancia la vampata che invaderebbe una stanza. La corazza si apre e perde la sua protezione fino alla pausa.",
        ],
      },
      {
        "name": "Saldatura",
        "stat": 2,
        "forms": [
          "Unisci due pezzi di ferro per la scena.",
          "Blocca i giunti di un’armatura vicina. Il nemico è Fratturato.",
          "Fissa uno scudo al terreno. Regge un’intera carica. Servirà una forgia per rimuoverlo.",
        ],
      },
    ],
    "open": "L’ultima cerniera",
    "openText":
        "Resilienza. Spalanca il petto della corazza. Il fuoco prende la forma di una porta attraverso cui esce chi è intrappolato nell’edificio. Lasci dentro il ferro.",
    "deed":
        "Ripara la corazza di un avversario che accetta di portar via i feriti.",
    "redImmune": false,
    "ashCopy": false,
    "difficulty": 1,
  },
  {
    "id": "hidenas-06",
    "group": "Hidenas",
    "name": "Sael Vetrofuso",
    "role": "Sostegno",
    "line": "«Guarda bene. Il fuoco ha imparato il tuo nome.»",
    "race": "Elfo della caldera",
    "trait":
        "Distingui dal colore di una fiamma se qualcuno ci ha appena soffiato sopra.",
    "title": "Il vegliante",
    "gift":
        "Una volta per scena riconosci il proprietario di un lume che hai acceso.",
    "blind":
        "Se spegni l’ultima luce di un luogo hai un ostacolo finché non ne riaccendi una.",
    "art": "Fuoco di vetro",
    "sign": "Un riflesso arancione batte nel vetro al ritmo del tuo polso.",
    "story":
        "Soffi nel vetro una fiamma per ogni difensore che non torna. Ti rimane una sola ampolla vuota. Ieri, vicino al letto, l’hai sentita chiederti di scegliere.",
    "equipment": "Bastone cavo, ampolla vuota, cristallo nero.",
    "armor": "Mantello refrattario",
    "dice": [4, 6, 4, 6],
    "level": 2,
    "hp": 5,
    "specialties": [
      "Tenuta",
      "Empatia",
      "Inganno",
      "Percezione",
      "Sigilli",
      "Medicina",
    ],
    "token": "Ultimo lucignolo",
    "tokenText":
        "Un alleato che vedi può dirti una frase attraverso una fiamma anche se non può usare la voce.",
    "clone": false,
    "talents": [
      {
        "name": "Fiamma al riparo",
        "stat": 3,
        "forms": [
          "Una luce schermata rende Velato un alleato finché non attacca o lascia il riparo.",
          "Puoi velare invece due persone vicine finché tieni il bastone immobile.",
          "Sottrai alla vista una scala con i suoi occupanti per un giro. La tua luce rimane ben visibile.",
        ],
      },
      {
        "name": "Chiamata del lume",
        "stat": 1,
        "forms": [
          "Nomina chi sorregge il tuo fuoco. Ha un aiuto per raggiungere la tua voce.",
          "La luce libera anche da Fratturato chi si dirige verso di te.",
          "Un alleato a terra ti risponde e si rialza a 1 Vita. Cedi 1 Vita. Devi averne almeno 2.",
        ],
      },
      {
        "name": "Vetro cantore",
        "stat": 3,
        "forms": [
          "Una fiammata dentro il quarzo fa vibrare un’arma nemica. Chi la impugna è Esposto.",
          "Se il bersaglio continua a impugnarla riceve anche 1 danno.",
          "Frantuma il cristallo per 2 danni. Il nemico è Fratturato e il tuo bastone resta vuoto.",
        ],
      },
    ],
    "open": "Veglia di tutte le torri",
    "openText":
        "Oculum. Infrangi l’ampolla. Finché resti al buio ogni lume dei difensori mostra la via per uscire dalla torre in cui si trova. Rinunci a vedere la tua.",
    "deed":
        "Lascia che chi porta il lume scelga la sua strada anche se lo vorresti con te.",
    "redImmune": false,
    "ashCopy": false,
    "difficulty": 2,
  },
];
const Map<String, List<String>> oculusAdventureSubtraits = {
  "Resilienza": ["Tenuta", "Sopravvivenza", "Controllo corporeo"],
  "Volontà": ["Empatia", "Inganno", "Comando"],
  "Materia": ["Precisione", "Riflessi", "Artigianato"],
  "Oculum": ["Percezione", "Sigilli", "Medicina"],
};
const List<Map<String, dynamic>> oculusAdventureDrops = [
  {
    "id": "inspired_falena_sepolcro",
    "name": "Falena del Sepolcro",
    "meat": "Lobo di seta",
    "material": "Sale da veglia",
    "weapon": "Falce di falena",
    "armor": "Manto di bozzolo",
    "shield": "Ala ripiegata",
  },
  {
    "id": "inspired_pipistrello_iride",
    "name": "Pipistrello dell’Iride Vuota",
    "meat": "Lingua fredda",
    "material": "Vetro del fanale",
    "weapon": "Stiletto di vetro",
    "armor": "Cappa d’eco",
    "shield": "Palpebra tesa",
  },
  {
    "id": "giullare_ossa_filo",
    "name": "Giullare Ossa-Filo",
    "meat": "Midollo nero",
    "material": "Filo di platea",
    "weapon": "Ago di scena",
    "armor": "Giubba di palco",
    "shield": "Scudo di boccascena",
  },
  {
    "id": "il_doppione",
    "name": "Duploryn",
    "meat": "Carne a specchio",
    "material": "Lembo di avorio",
    "weapon": "Lama gemella",
    "armor": "Cotta rovescia",
    "shield": "Faccia di riserva",
  },
  {
    "id": "cavaliere_non_ritorno",
    "name": "Cavaliere del Non Ritorno",
    "meat": "Tendine di sella",
    "material": "Chiodo del pedaggio",
    "weapon": "Lancia da guado",
    "armor": "Cotta di staffe",
    "shield": "Ruota ferrata",
  },
  {
    "id": "specchio_mangiavoce",
    "name": "Specchio Mangiavoce",
    "meat": "Lingua di stagno",
    "material": "Pane del saluto",
    "weapon": "Rasoio muto",
    "armor": "Abito d’argento",
    "shield": "Specchio cieco",
  },
  {
    "id": "levriero",
    "name": "Levriero del dazio",
    "meat": "Filetto di luce",
    "material": "Dente d’oro",
    "weapon": "Mannaia del dazio",
    "armor": "Pettorale di raggi",
    "shield": "Disco del dazio",
  },
  {
    "id": "censore",
    "name": "Gran censore",
    "meat": "Cuore di carta",
    "material": "Carta carbone",
    "weapon": "Penna a lama",
    "armor": "Gabbia di decreti",
    "shield": "Sigillo da parata",
  },
  {
    "id": "fondale",
    "name": "La Bestia del fondo",
    "meat": "Polpa del fondo",
    "material": "Uncino d’osso",
    "weapon": "Coltello di vena",
    "armor": "Manto nodoso",
    "shield": "Piastra di morsa",
  },
  {
    "id": "breccia",
    "name": "Mastino da breccia",
    "meat": "Coda di brace",
    "material": "Scoria cava",
    "weapon": "Uncino di scoria",
    "armor": "Giaco di ferrite",
    "shield": "Muso di ferro",
  },
  {
    "id": "quarzo",
    "name": "Cieca di quarzo",
    "meat": "Nervo di quarzo",
    "material": "Quarzo spento",
    "weapon": "Verga risonante",
    "armor": "Abito di roccia",
    "shield": "Scudo a prisma",
  },
  {
    "id": "rompitorri",
    "name": "Il Rompitorri",
    "meat": "Muscolo di roccia",
    "material": "Bronzo sonoro",
    "weapon": "Maglio cavo",
    "armor": "Cotta di basalto",
    "shield": "Scudo a campana",
  },
];
const List<Map<String, dynamic>> oculusAdventureRecipes = [
  {
    "name": "Lume da veglia",
    "ingredients": ["Sale da veglia", "Olio"],
    "effect":
        "Mostra per una scena le orme che qualcuno ha tentato di cancellare.",
  },
  {
    "name": "Amo di luna",
    "ingredients": ["Vetro del fanale", "Spago"],
    "effect":
        "Recupera al primo lancio un piccolo oggetto perso in acqua. Poi si rompe.",
  },
  {
    "name": "Giunto di palco",
    "ingredients": ["Filo di platea", "Midollo nero"],
    "effect": "Libera un vicino da Legato prima che lo trascinino via.",
  },
  {
    "name": "Calco di cera",
    "ingredients": ["Lembo di avorio", "Cera"],
    "effect":
        "Riproduce una firma o un sigillo. Si scioglie dopo una sola impronta.",
  },
  {
    "name": "Staffa di ritorno",
    "ingredients": ["Chiodo del pedaggio", "Tendine di sella", "Spago"],
    "effect":
        "Tira in salvo una persona da una caduta. Il chiodo serve a fissarla prima.",
  },
  {
    "name": "Confessore",
    "ingredients": ["Pane del saluto", "Lingua di stagno"],
    "effect":
        "Custodisce una frase di chi lo tocca. La ripete una volta a chi lo spezza.",
  },
  {
    "name": "Morsa del gabelliere",
    "ingredients": ["Dente d’oro", "Filo di rame"],
    "effect":
        "Stringe una fune in tensione per un giro anche se lascia la presa chi la tiene.",
  },
  {
    "name": "Permesso in bianco",
    "ingredients": ["Carta carbone", "Cera"],
    "effect":
        "Trattiene la copia di una scritta anche se l’originale viene cancellato. Una sola pagina.",
  },
  {
    "name": "Coltello di risalita",
    "ingredients": ["Uncino d’osso", "Polpa del fondo", "Spago"],
    "effect":
        "Taglia una volta un vincolo soprannaturale che trattiene un vivente. Poi si sgretola.",
  },
  {
    "name": "Suola dei tetti",
    "ingredients": ["Scoria cava", "Cuoio"],
    "effect":
        "Consente una traversata su pietra incandescente senza danni ai piedi.",
  },
  {
    "name": "Fischio da torre",
    "ingredients": ["Quarzo spento", "Filo di rame"],
    "effect":
        "Interrompe una concentrazione magica a portata di voce. Si frantuma al primo uso.",
  },
  {
    "name": "Cuore di campana",
    "ingredients": ["Bronzo sonoro", "Muscolo di roccia", "Cuoio"],
    "effect":
        "Assorbe un’onda d’urto che investe te e i vicini. Dopo l’impatto tace per sempre.",
  },
];
