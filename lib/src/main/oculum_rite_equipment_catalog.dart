part of '../../main.dart';

/// Una scelta è una famiglia di tre pezzi, non un aumento di rarità applicato
/// all'inventario già salvato. L'id non cambia mentre il giocatore prova livelli.
class OculumRiteKit {
  const OculumRiteKit._(this.level, this.postea, this._model);
  final int level;
  final bool postea;
  final _RitePattern _model;

  int get grade => oculumGradeForLevel(level);
  String get id =>
      'rite_${postea ? 'postea' : 'regni'}_${weapon.toLowerCase()}';
  String get weapon => _model.weapon;
  _RiteCut get _cut => postea ? _model.postea : _model.regni;
  _RiteWorkshop get _workshop =>
      postea ? _ritePosteaWorkshops[grade] : _riteMedievalWorkshops[grade];
  String get name => _cut.name;
  String get description => '${_cut.detail} ${_workshop.detail}';
  String get summary => '${_cut.weapon} · ${_cut.shield} · ${_cut.coat}';
  String get series => _workshop.name;
  String get technique => _cut.attack;
  String get protection => _cut.parry;
  String get utility => _cut.aid;
  String get element => postea ? 'plasma' : _model.element;

  /// Un'anteprima non è una ricevuta. I modelli non condividono liste o CD.
  List<InventoryItem> get items => [
    for (final slot in _RiteSlot.values) _ritePiece(this, slot, bond: ''),
  ];
}

List<OculumRiteKit> oculumRiteEquipmentCatalog(
  int level, {
  bool postea = false,
}) => [
  for (final model in _ritePatterns)
    OculumRiteKit._(max(0, level), postea, model),
];

enum _RiteSlot { weapon, shield, coat }

enum _RiteGuard { absorb, brace, ward, guard, returnStep, recover }

enum _RiteAid { aid, vitality, guard, focus, sprint, mend }

class _RitePattern {
  const _RitePattern(
    this.weapon,
    this.weight,
    this.element,
    this.guard,
    this.aid,
    this.regni,
    this.postea,
  );
  final String weapon;
  final double weight;
  final String element;
  final _RiteGuard guard;
  final _RiteAid aid;
  final _RiteCut regni;
  final _RiteCut postea;
}

class _RiteCut {
  const _RiteCut(
    this.name,
    this.detail,
    this.weapon,
    this.shield,
    this.coat,
    this.attack,
    this.parry,
    this.aid,
  );
  final String name;
  final String detail;
  final String weapon;
  final String shield;
  final String coat;
  final String attack;
  final String parry;
  final String aid;
}

class _RiteWorkshop {
  const _RiteWorkshop(this.name, this.detail);
  final String name;
  final String detail;
}

// I nomi di bottega distinguono i tagli offerti ai tredici Gradi. I parametri
// meccanici sono determinati dal livello effettivo e dagli usi della scheda.
const _riteMedievalWorkshops = [
  _RiteWorkshop(
    'Filo di canapa',
    'La stessa treccia cerata rinforza le cuciture e la presa.',
  ),
  _RiteWorkshop(
    'Rame battuto',
    'Piccole lamine di rame riparano i punti dove la presa si consuma.',
  ),
  _RiteWorkshop(
    'Bosso nero',
    'Le impugnature di bosso annerito portano gli intagli di chi le ha provate.',
  ),
  _RiteWorkshop(
    'Salice bianco',
    'Sotto il cuoio, sottili stecche di salice tornano dritte dopo il colpo.',
  ),
  _RiteWorkshop(
    'Ferro di marea',
    'Il fabbro ha inciso il segno dell’alta marea sugli anelli di ferro.',
  ),
  _RiteWorkshop(
    'Seta d’ortica',
    'Il filo glabro all’esterno lascia una presa ruvida sotto le dita.',
  ),
  _RiteWorkshop(
    'Corno marezzato',
    'Le placche si incastrano seguendo le venature del corno.',
  ),
  _RiteWorkshop(
    'Vetro di nube',
    'Nei passanti traslucidi il fiato lascia una riga di brina.',
  ),
  _RiteWorkshop(
    'Oro bruno',
    'Le agemine d’oro scuro segnano il verso dei pezzi da rimontare.',
  ),
  _RiteWorkshop(
    'Ambra sonora',
    'Le gocce d’ambra cucite all’interno vibrano prima di un urto.',
  ),
  _RiteWorkshop(
    'Argento di Vaitern',
    'I due lembi d’argento combaciano soltanto sulla mano di chi li porta.',
  ),
  _RiteWorkshop(
    'Prismarite',
    'Il taglio del cristallo devia un riflesso diverso a ogni torsione.',
  ),
  _RiteWorkshop(
    'Ultima tempra',
    'Una riga d’inchiostro nella lega conserva il tremore del primo colpo.',
  ),
];
const _ritePosteaWorkshops = [
  _RiteWorkshop(
    'Banco di recupero',
    'Le prese isolate portano ancora le tacche del banco di recupero.',
  ),
  _RiteWorkshop(
    'Linea di scavo',
    'I condotti smaltiscono la polvere prima che raggiunga le rune.',
  ),
  _RiteWorkshop(
    'Campo di prova',
    'Una lastrina opaca registra gli urti sul bordo dell’innesto.',
  ),
  _RiteWorkshop(
    'Stazione cava',
    'Due contatti sfalsati tengono chiuso il circuito anche sotto sforzo.',
  ),
  _RiteWorkshop(
    'Arco voltaico',
    'La treccia conduttrice si accende lungo il lato in tensione.',
  ),
  _RiteWorkshop(
    'Vetro conduttore',
    'Un reticolo sottile resta leggibile anche sotto il vetro incrinato.',
  ),
  _RiteWorkshop(
    'Officina orbitale',
    'I contrappesi scorrono in guide sigillate lungo l’avambraccio.',
  ),
  _RiteWorkshop(
    'Capsula profonda',
    'Gli innesti a pressione espellono l’acqua dalle guarnizioni.',
  ),
  _RiteWorkshop(
    'Sesto rotore',
    'Una ruota di bilanciamento vibra a ogni cambio di direzione.',
  ),
  _RiteWorkshop(
    'Forgia d’anime',
    'Le rune portano il calco del primo impulso di chi le ha incise.',
  ),
  _RiteWorkshop(
    'Doppia elica',
    'Due piste luminose si alternano seguendo la cadenza del respiro.',
  ),
  _RiteWorkshop(
    'Nucleo inverso',
    'Le piste di ritorno recuperano il bagliore del plasma disperso.',
  ),
  _RiteWorkshop(
    'Sole Errante',
    'Un diaframma d’oro chiude il circuito alla luce del Sole Errante.',
  ),
];

const _ritePatterns = [
  _RitePattern(
    'Spada',
    1.5,
    'taglio',
    _RiteGuard.brace,
    _RiteAid.guard,
    _RiteCut(
      'Guardia delle scale',
      'La guardia curva ferma il ferro nemico. La falda corta lascia libere le ginocchia sui gradini di Lost Town.',
      'Spada a guardia ricurva',
      'Scudo dei pianerottoli',
      'Farsetto delle scale',
      'Fendente in salita',
      'Tallone sul gradino',
      'Passo della scorta',
    ),
    _RiteCut(
      'Apripista',
      'Il filo di plasma apre un varco nella lamiera. La visiera del giubbotto si scurisce prima della scarica.',
      'Spada da breccia',
      'Scudo a diaframma',
      'Giubbotto da breccia',
      'Filo di fusione',
      'Chiusura a iride',
      'Profilo blindato',
    ),
  ),
  _RitePattern(
    'Alabarda',
    3,
    'perforante',
    _RiteGuard.ward,
    _RiteAid.focus,
    _RiteCut(
      'Custode della chiusa',
      'Il gancio d’acciaio afferra le catene della chiusa. Il piccolo scudo si lega al braccio e lascia entrambe le mani sull’asta.',
      'Alabarda della chiusa',
      'Scudo a legaccio',
      'Brigantina dei canali',
      'Dente della chiusa',
      'Argine serrato',
      'Occhio alla catena',
    ),
    _RiteCut(
      'Gru di salvataggio',
      'Il gancio al plasma apre le capsule piegate. Una piastra retrattile libera entrambe le mani per tirare.',
      'Alabarda da estrazione',
      'Scudo a pistone',
      'Tuta da sollevamento',
      'Trancio dei cavi',
      'Arresto idraulico',
      'Puntamento della gru',
    ),
  ),
  _RitePattern(
    'Boomerang',
    .5,
    'contundente',
    _RiteGuard.returnStep,
    _RiteAid.sprint,
    _RiteCut(
      'Staffetta dei tetti',
      'Un incavo segna dove riprendere il legno di ritorno. Il mantello si stringe con un nodo al fianco per la corsa.',
      'Boomerang di frassino',
      'Scudo da gronda',
      'Mantello della staffetta',
      'Ritorno cieco',
      'Scarto di gronda',
      'Corsa sui coppi',
    ),
    _RiteCut(
      'Cartografo di rovine',
      'La scia del plasma disegna gli ostacoli oltre una curva. La tuta segna sul polso i passaggi ancora aperti.',
      'Boomerang tracciante',
      'Scudo da ricognizione',
      'Tuta del cartografo',
      'Eco di ritorno',
      'Rotta di fuga',
      'Mappa al polso',
    ),
  ),
  _RitePattern(
    'Chakram',
    .6,
    'taglio',
    _RiteGuard.absorb,
    _RiteAid.focus,
    _RiteCut(
      'Argentiere di Vaitern',
      'Il disco ha una presa di filo intrecciato. Sullo scudo, due mezze lune racchiudono il punzone della bottega.',
      'Chakram da cesello',
      'Scudo delle due falci',
      'Cappa dell’argentiere',
      'Solco d’argento',
      'Riflesso di bottega',
      'Misura del cesello',
    ),
    _RiteCut(
      'Mazziere del banco',
      'Il disco di plasma gira come una fiche fra le dita. Il polsino della giacca ne arresta il moto senza bruciare il panno.',
      'Chakram del banco',
      'Scudo a settori',
      'Giacca del mazziere',
      'Taglio del mazzo',
      'Banco coperto',
      'Conteggio perfetto',
    ),
  ),
  _RitePattern(
    'Coltellino',
    .2,
    'perforante',
    _RiteGuard.recover,
    _RiteAid.aid,
    _RiteCut(
      'Speziale dei vicoli',
      'La punta fine separa le erbe senza schiacciarle. Nella fodera del grembiule le bende restano asciutte sotto la pioggia.',
      'Coltellino da innesto',
      'Scudo del cerusico',
      'Grembiule da campo',
      'Punta d’ortica',
      'Presa emostatica',
      'Impacco di radici',
    ),
    _RiteCut(
      'Soccorso nelle macerie',
      'Una punta di plasma cauterizza i bordi del taglio. Tasche sigillate custodiscono le garze sotto la cenere.',
      'Coltellino cauterizzante',
      'Scudo da barella',
      'Tuta del soccorso',
      'Sezione sterile',
      'Tamponamento rapido',
      'Sutura termica',
    ),
  ),
  _RitePattern(
    'Falce',
    2.5,
    'taglio',
    _RiteGuard.guard,
    _RiteAid.mend,
    _RiteCut(
      'Custode dei semi',
      'La lama recide i rovi prima del raccolto. Fra il feltro della veste e il lino interno riposano semi ancora vivi.',
      'Falce dei germogli',
      'Scudo di vimini',
      'Veste del semenzaio',
      'Mietitura obliqua',
      'Intreccio di vimini',
      'Linfa di riserva',
    ),
    _RiteCut(
      'Addetto ai condotti',
      'La curva al plasma stacca le incrostazioni senza bucare i tubi. Una rete filtra i fumi prima che arrivino al viso.',
      'Falce da spurgo',
      'Scudo deflettore',
      'Tuta a circuito chiuso',
      'Ansa incandescente',
      'Valvola di sfogo',
      'Filtro di riserva',
    ),
  ),
  _RitePattern(
    'Lancia',
    1.8,
    'perforante',
    _RiteGuard.absorb,
    _RiteAid.guard,
    _RiteCut(
      'Sentinella delle covate',
      'La punta uncinata ferma i predatori senza avvicinarsi alle uova. La casacca lascia scorrere via l’acqua.',
      'Lancia da corrente',
      'Scudo a ventaglio',
      'Casacca delle covate',
      'Stoccata di riva',
      'Ventre della corrente',
      'Cerchio del nido',
    ),
    _RiteCut(
      'Cercatore di capsule',
      'La sonda illumina le fenditure con un punto di plasma. Le ginocchiere si agganciano alle pareti dei pozzi.',
      'Lancia da sondaggio',
      'Scudo da pozzo',
      'Tuta di pressione',
      'Punta di sondaggio',
      'Paratia mobile',
      'Camera stagna',
    ),
  ),
  _RitePattern(
    'Ascia',
    1.9,
    'taglio',
    _RiteGuard.brace,
    _RiteAid.vitality,
    _RiteCut(
      'Battitore delle piste',
      'La testa stretta incide i tronchi per chi viene dopo. Il cappuccio si apre ai lati per sentire gli animali nel vento.',
      'Ascia dei sentieri',
      'Scudo di scorza',
      'Pelliccia del battitore',
      'Tacca del ritorno',
      'Scorza contro ferro',
      'Fiato della pista',
    ),
    _RiteCut(
      'Scavatore di Postea',
      'Il cuneo di plasma si spegne a contatto con un cavo vivo. Il collare irrigidito protegge dalla caduta dei detriti.',
      'Ascia da scavo',
      'Scudo frangidetriti',
      'Tuta dello scavatore',
      'Cuneo di plasma',
      'Volta di sicurezza',
      'Ossigeno residuo',
    ),
  ),
  _RitePattern(
    'Mazza',
    2,
    'contundente',
    _RiteGuard.ward,
    _RiteAid.vitality,
    _RiteCut(
      'Campanaro',
      'La testa cava conserva il suono di una campana. Il cappuccio imbottito lo smorza all’altezza delle orecchie.',
      'Mazza del battaglio',
      'Scudo della torre',
      'Cotta del campanaro',
      'Rintocco cupo',
      'Muro del campanile',
      'Secondo respiro',
    ),
    _RiteCut(
      'Fabbro di anime',
      'La testa di plasma corre su due guide. Nel grembiule a lamelle, i frammenti di fusione cadono verso l’esterno.',
      'Mazza da ribattitura',
      'Scudo da colata',
      'Grembiule termico',
      'Colpo di pressa',
      'Parete di colata',
      'Spinta dei mantici',
    ),
  ),
  _RitePattern(
    'Arco',
    1.1,
    'perforante',
    _RiteGuard.returnStep,
    _RiteAid.focus,
    _RiteCut(
      'Pista bianca',
      'La corda di tendine è protetta dal gelo. Lo scudo stretto aderisce al braccio che regge l’arco.',
      'Arco delle piste bianche',
      'Scudo dell’arciere',
      'Mantella di tormenta',
      'Freccia sottovento',
      'Riparo nella neve',
      'Lettura del vento',
    ),
    _RiteCut(
      'Ricognitore dei piloni',
      'La corda tesa accende un dardo di plasma. Una lente nel bavero segue il moto dei piloni durante la mira.',
      'Arco a induzione',
      'Scudo di parallasse',
      'Giubba del ricognitore',
      'Impulso radente',
      'Fuori asse',
      'Compensazione ottica',
    ),
  ),
  _RitePattern(
    'Bastone',
    1,
    'contundente',
    _RiteGuard.recover,
    _RiteAid.mend,
    _RiteCut(
      'Ospitaliere',
      'Il puntale sonda i gradini dei santuari. L’interno della tonaca è cucito in fasce che si possono strappare per medicare.',
      'Bastone da pellegrino',
      'Scudo dell’ospizio',
      'Tonaca da viaggio',
      'Colpo di puntale',
      'Mano ferma',
      'Bende del pellegrino',
    ),
    _RiteCut(
      'Tecnico di innesti',
      'La punta al plasma salda i contatti rotti. Il manicotto del tecnico isola il braccio dalle scariche di ritorno.',
      'Bastone saldante',
      'Scudo isolante',
      'Cappotto da officina',
      'Punto di saldatura',
      'Scarico a terra',
      'Microinnesto',
    ),
  ),
  _RitePattern(
    'Pugnale',
    .4,
    'perforante',
    _RiteGuard.guard,
    _RiteAid.sprint,
    _RiteCut(
      'Ombra dei vicoli',
      'La lama sottile passa fra le sbarre. L’orlo piombato della giubba non si solleva mentre salti da un tetto all’altro.',
      'Pugnale da serratura',
      'Scudo da sotterfugio',
      'Giubba delle gronde',
      'Fra le maglie',
      'Lembo di ferro',
      'Balzo della gronda',
    ),
    _RiteCut(
      'Recuperatore di automi',
      'Il pugnale al plasma segue le giunzioni del telaio. Le maniche si sganciano se un rotore prende il tessuto.',
      'Pugnale cerca-giunti',
      'Scudo di servizio',
      'Tuta a strappo',
      'Giunto scoperto',
      'Fermo meccanico',
      'Sgancio di emergenza',
    ),
  ),
];

// Ogni riga segue i tre percorsi del background indicato. Memorizziamo
// l'identificatore dell'origine, mai il posto nell'elenco dei background.
const _riteProfessions = <String, List<String>>{
  'contatto_naturale': ['Coltellino', 'Arco', 'Falce'],
  'povero_citta': ['Pugnale', 'Boomerang', 'Coltellino'],
  'benestante': ['Spada', 'Chakram', 'Bastone'],
  'umano_postea': ['Ascia', 'Boomerang', 'Coltellino'],
  'bocciolo_angelico': ['Coltellino', 'Bastone', 'Mazza'],
  'nobile_decaduto': ['Spada', 'Mazza', 'Pugnale'],
  'servitore_del_sole': ['Pugnale', 'Spada', 'Boomerang'],
  'studioso_delle_rune': ['Bastone', 'Chakram', 'Coltellino'],
  'medico_errante': ['Bastone', 'Coltellino', 'Falce'],
  'cresciuto_nella_criminalita': ['Coltellino', 'Pugnale', 'Boomerang'],
  'ex_prigioniero': ['Mazza', 'Alabarda', 'Coltellino'],
  'voce_dei_condotti': ['Lancia', 'Mazza', 'Falce'],
  'figlio_della_luna': ['Chakram', 'Bastone', 'Alabarda'],
  'orfano_del_fato': ['Coltellino', 'Chakram', 'Bastone'],
  'figlio_della_guerra': ['Boomerang', 'Ascia', 'Alabarda'],
  'figlio_della_forgia': ['Bastone', 'Mazza', 'Ascia'],
  'artigiano_di_postea': ['Bastone', 'Lancia', 'Pugnale'],
  'mazziere_del_sole': ['Chakram', 'Bastone', 'Pugnale'],
  'custode_di_un_santuario': ['Mazza', 'Bastone', 'Coltellino'],
  'cercatore_di_forzieri': ['Pugnale', 'Boomerang', 'Chakram'],
  'esploratore_dei_regni': ['Boomerang', 'Lancia', 'Alabarda'],
  'nato_fra_i_mostri': ['Lancia', 'Falce', 'Arco'],
  'eremita_elementale': ['Arco', 'Falce', 'Bastone'],
  'evocatore_di_anime': ['Bastone', 'Falce', 'Chakram'],
  'sopravvissuto_all_oblio': ['Bastone', 'Arco', 'Pugnale'],
  'cacciatore_di_creature': ['Ascia', 'Coltellino', 'Arco'],
  'mercante_delle_microrealta': ['Chakram', 'Spada', 'Alabarda'],
  'sopravvissuto_alla_corruzione': ['Coltellino', 'Bastone', 'Spada'],
  'maschera_di_zucchero': ['Coltellino', 'Chakram', 'Pugnale'],
};

OculumStarterChoice? _riteOrigin(String id) =>
    oculumStarterBackgrounds.where((b) => b.id == id).firstOrNull;

bool oculumRiteUsesPostea({String backgroundId = '', String origin = ''}) =>
    _riteOrigin(backgroundId)?.luogo == 'Postea' ||
    RegExp(r'\bpostea\b', caseSensitive: false).hasMatch(origin);

List<String> _riteWeapons(Iterable<String> weapons) {
  final names = <String>{};
  for (final chosen in weapons) {
    final normalized = chosen.trim().toLowerCase();
    for (final pattern in _ritePatterns) {
      if (pattern.weapon.toLowerCase() == normalized) names.add(pattern.weapon);
    }
    if (names.length == 2) break;
  }
  return names.toList();
}

String _riteSpecialtyWeapon(String specialty) {
  final text = oculumNormalizeText(specialty);
  for (final pattern in _ritePatterns) {
    if (text == pattern.weapon.toLowerCase()) return pattern.weapon;
  }
  if (RegExp('medicin|medic|curator|soccors|alchimi|guarit').hasMatch(text)) {
    return 'Coltellino';
  }
  if (RegExp('difesa|guardian|guardia|scorta|sentinella|tank').hasMatch(text)) {
    return 'Spada';
  }
  if (RegExp('precisione|arcier|tirator|cacciator').hasMatch(text)) {
    return 'Arco';
  }
  if (RegExp(r'furtiv|velo$|furt[oia]|ladro|assassin').hasMatch(text)) {
    return 'Pugnale';
  }
  if (RegExp('forza|fabbro|meccanica|artigian').hasMatch(text)) return 'Mazza';
  if (RegExp('sapere|rune|sostegno|supporto|magia|studio').hasMatch(text)) {
    return 'Bastone';
  }
  if (RegExp('riflessi|velocit|scout|cartograf|corrier').hasMatch(text)) {
    return 'Boomerang';
  }
  if (RegExp('negozia|prestigio|percezione|fantasia').hasMatch(text)) {
    return 'Chakram';
  }
  if (RegExp('natura|botanica|raccolta').hasMatch(text)) return 'Falce';
  if (RegExp('sopravvivenza|scavatore|bosco').hasMatch(text)) return 'Ascia';
  if (RegExp('esplora|nuoto|mare|immersion').hasMatch(text)) return 'Lancia';
  if (RegExp('militar|guerra|soldat').hasMatch(text)) return 'Alabarda';
  return '';
}

String oculumSuggestRiteKitId(
  int level, {
  String backgroundId = '',
  String backgroundPath = '',
  String origin = '',
  String specialty = '',
  Iterable<String> weapons = const [],
}) {
  final postea = oculumRiteUsesPostea(
    backgroundId: backgroundId,
    origin: origin,
  );
  final choices = oculumRiteEquipmentCatalog(level, postea: postea);
  final background = _riteOrigin(backgroundId);
  final paths = _riteProfessions[backgroundId];
  final path = background?.percorsi.indexOf(backgroundPath.trim()) ?? -1;
  final specialtyWeapon = _riteSpecialtyWeapon(specialty);
  final weapon =
      _riteWeapons(weapons).firstOrNull ??
      (path >= 0 && paths != null && path < paths.length
          ? paths[path]
          : specialtyWeapon.isNotEmpty
          ? specialtyWeapon
          : paths?.first ?? (postea ? 'Ascia' : 'Spada'));
  return choices.firstWhere((kit) => kit.weapon == weapon).id;
}
