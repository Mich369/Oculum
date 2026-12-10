part of 'oculum_lite_run.dart';

enum LiteRestStation {
  tavern('Taverniera', Point(9, 9)),
  forge('Fabbro', Point(15, 6.3)),
  merchant('Mercante', Point(16, 14)),
  seer('Veggente', Point(22, 9.8)),
  art('Istruttrice di Art', Point(23, 16.5)),
  relics('Mercante delle Reliquie', Point(19.2, 5.2));

  const LiteRestStation(this.label, this.position);
  final String label;
  final Point<double> position;
}

enum LiteRestItem {
  stufato(
    'Stufato di Brace',
    LiteRestStation.tavern,
    29,
    '+20% Danni con le armi per 3 piani.',
  ),
  crosta(
    'Crosta di Ferro',
    LiteRestStation.tavern,
    34,
    '−20% Danni subiti per 3 piani.',
  ),
  spiedino(
    'Spiedino d’Ossidiana',
    LiteRestStation.tavern,
    38,
    'Recuperi 18 Resistenza del blocco all’inizio dei prossimi 3 piani.',
  ),
  tisana(
    'Tisana dell’Iride',
    LiteRestStation.tavern,
    32,
    '+0,5 Oculum al secondo per 3 piani.',
  ),
  chakram(
    'Chakram d’Iridio',
    LiteRestStation.forge,
    60,
    'Si lancia e rientra. +9 Danni, 9 m, recupero 0,32 s.',
  ),
  falce(
    'Falce runica',
    LiteRestStation.forge,
    51,
    'Fendente ampio e lama richiamabile.',
  ),
  carabina(
    'Carabina a impulsi',
    LiteRestStation.forge,
    57,
    'Proiettile caricato che perfora.',
  ),
  lame(
    'Doppie lame',
    LiteRestStation.forge,
    48,
    'Due fendenti separati da uno spostamento.',
  ),
  picca(
    'Picca d’ossidiana',
    LiteRestStation.forge,
    49,
    'Affondo stretto da 4,3 m.',
  ),
  balestra(
    'Balestra runica',
    LiteRestStation.forge,
    62,
    'Quadrello runico da 11 m.',
  ),
  brace(
    'Pergamena Brace errante',
    LiteRestStation.merchant,
    19,
    'Una palla di fuoco che rimbalza.',
  ),
  faglia(
    'Pergamena Spaccaterra',
    LiteRestStation.merchant,
    23,
    'Una faglia lungo la linea di mira.',
  ),
  linfa(
    'Pergamena Linfa verde',
    LiteRestStation.merchant,
    21,
    'Cura il 20% della Vita e ripara il blocco.',
  ),
  falciLunari(
    'Pergamena Falci di Vaitern',
    LiteRestStation.merchant,
    31,
    'Lancia due falci lunari divergenti da 14 Danni ciascuna.',
  ),
  token(
    'Gettone di Rinascita',
    LiteRestStation.merchant,
    180,
    'Restituisce il 35% della Vita. In co-op si attiva solo se scade il tempo per il soccorso. '
        'Ogni acquisto aumenta il prezzo del 25% per chi compra e del 5% per i compagni.',
  ),
  spirale(
    'Iride a spirale',
    LiteRestStation.merchant,
    56,
    'Scaglia una spirale ogni 6 s. Al rango III cura gli alleati al contatto, fino a tre volte per piano.',
  ),
  bastione(
    'Cuore di fucina',
    LiteRestStation.forge,
    45,
    'Inizia ogni piano con Scudo extra. Migliorabile fino al rango III.',
  ),
  tempra(
    'Tempra dell’arma',
    LiteRestStation.forge,
    17,
    '+4% Danni per rango. Crescono anche gli effetti della tecnica su G.',
  ),
  artPlasma(
    'Raggio al plasma',
    LiteRestStation.art,
    72,
    'Oculum Art · Raggio diritto a lunga portata.',
  ),
  artFalci(
    'Falci di Vaitern',
    LiteRestStation.art,
    62,
    'Oculum Art · Due falci divergenti.',
  ),
  artLinfa(
    'Linfa verde',
    LiteRestStation.art,
    56,
    'Oculum Art · Recupera Vita e resistenza del blocco.',
  ),
  artCorruzione(
    'Presa della Corruzione Rossa',
    LiteRestStation.art,
    94,
    'Defiled Art · Onda a cinque forme, stordisce i nemici comuni.',
  ),
  artBrace(
    'Incisione di brace',
    LiteRestStation.art,
    68,
    'Un ventaglio di braci che rimbalzano sulle pareti.',
  ),
  artBasalto(
    'Piega di basalto',
    LiteRestStation.art,
    74,
    'Spacca il terreno in linea e può rompere i ripari.',
  ),
  artEcoVelata(
    'Eco velata',
    LiteRestStation.art,
    82,
    'Evoca due copie d’ombra temporanee.',
  ),
  artPassoSenzaLuce(
    'Passo senza luce',
    LiteRestStation.art,
    66,
    'Scatto continuo con intangibilità.',
  ),
  artFiloOmbra(
    'Filo d’Ombra',
    LiteRestStation.art,
    96,
    'Raggio guidato dalla mira. Il lanciatore resta ancorato.',
  ),
  beccoCaverna(
    'Becco della Caverna',
    LiteRestStation.forge,
    53,
    'Picca di selce. La tecnica spinge lungo una stoccata stretta.',
  ),
  falceFunerys(
    'Falce di Funerys',
    LiteRestStation.forge,
    64,
    'Falce ossaria. La tecnica raccoglie e rallenta i nemici.',
  ),
  bobinaPostea(
    'Bobina di Postea',
    LiteRestStation.forge,
    67,
    'Scettro runico. La tecnica salta fra tre nemici senza oltrepassare i muri.',
  ),
  lenteGittata('Lente di gittata', LiteRestStation.forge, 43,
    '+4% portata delle armi per rango. Vale per il party in questa run.'),
  irideAttrazione('Iride d’attrazione', LiteRestStation.merchant, 38,
    '+0,6 m di attrazione Obser per rango. Vale per il party in questa run.'),
  richiamoDellaSquadra('Richiamo della squadra', LiteRestStation.merchant, 52,
    '+6% al ritmo e al movimento dei compagni per rango. Vale per il party in questa run.'),
  sigilloDelloScudo('Sigillo dello Scudo', LiteRestStation.forge, 60,
    '+5 Scudo ora e a ogni nuovo piano per rango. Vale per il party in questa run.'),
  impugnaturaDifensiva('Impugnatura difensiva', LiteRestStation.forge, 67,
    '+8 Resistenza massima del blocco per rango. Vale per il party in questa run.'),
  sigilloDelRiflusso('Sigillo del riflusso', LiteRestStation.merchant, 72,
    '+3 Scudo quando attivi l’Open per rango. Vale per il party in questa run.'),
  incisoDelleSchegge('Incisione delle schegge', LiteRestStation.forge, 79,
    '+5 Danni dell’onda da ripari infranti per rango. Vale per il party in questa run.'),
  perdonoMadreNatura(
    'Perdono di Madre Natura',
    LiteRestStation.merchant,
    95,
    'La fauna si placa con chi acquista. Interrompe la Mano di Madre Natura.',
  ),
  lacrimaCongelata(
    'Lacrima Congelata',
    LiteRestStation.relics,
    72,
    'Ogni colpo rallenta dello 0,5% per 3 s. Fino a 20 accumuli indipendenti.',
  ),
  radarSegreto(
    'Radar Segreto',
    LiteRestStation.merchant,
    200,
    'Mostra soltanto il contorno di 1d3 + 3 stanze segrete distinte della run, sulla mappa e quando ti avvicini.',
  ),
  occhioAnima(
    'Occhio dell’Anima',
    LiteRestStation.merchant,
    500,
    'Un acquisto per personaggio per run. Da fantasma premi E su un corpo che controlli per consumare l’Occhio e fermare la perdita spontanea di Vita.',
  );

  const LiteRestItem(this.label, this.station, this.basePrice, this.effect);
  final String label, effect;
  final LiteRestStation station;
  final int basePrice;

  static int revivalTokenPrice(int own, [int companions = 0]) {
    const maxExactObser = 0x1FFFFFFFFFFFFF;
    final price = token.basePrice * pow(1.25, own) * pow(1.05, companions);
    return price >= maxExactObser ? maxExactObser : price.ceil();
  }

  LiteLearnedArt? get art => switch (this) {
    artPlasma => LiteLearnedArt.plasma,
    artFalci => LiteLearnedArt.falci,
    artLinfa => LiteLearnedArt.linfa,
    artCorruzione => LiteLearnedArt.corruzione,
    artBrace => LiteLearnedArt.brace,
    artBasalto => LiteLearnedArt.basalto,
    artEcoVelata => LiteLearnedArt.ecoVelata,
    artPassoSenzaLuce => LiteLearnedArt.passoSenzaLuce,
    artFiloOmbra => LiteLearnedArt.filoOmbra,
    _ => null,
  };
  bool get meal => station == LiteRestStation.tavern;
  bool get evolution => this == spirale || this == bastione;
  LiteWeapon? get weapon => switch (this) {
    chakram => LiteWeapon.chakram,
    falce => LiteWeapon.falceRunica,
    carabina => LiteWeapon.carabinaImpulsi,
    lame => LiteWeapon.doppieLame,
    picca => LiteWeapon.piccaOssidiana,
    balestra => LiteWeapon.balestraRunica,
    beccoCaverna => LiteWeapon.beccoCaverna,
    falceFunerys => LiteWeapon.falceFunerys,
    bobinaPostea => LiteWeapon.bobinaPostea,
    _ => null,
  };
  LiteScroll? get scroll => switch (this) {
    brace => LiteScroll.braceErrante,
    faglia => LiteScroll.spaccaterra,
    linfa => LiteScroll.linfaVerde,
    falciLunari => LiteScroll.falciLunari,
    _ => null,
  };
}

class LiteRestMemory {
  const LiteRestMemory(this.id, this.item, this.rank);
  final String id;
  final LiteRestItem item;
  final int rank;
  List<Object> get frame => [id, item.name, rank];

  static LiteRestMemory? read(Object? value) {
    if (value is! List || value.length != 3 || value[0] is! String) return null;
    final item = LiteRestItem.values
        .where((item) => item.name == value[1])
        .firstOrNull;
    return item == null
        ? null
        : LiteRestMemory(
            value[0] as String,
            item,
            _int(value[2], 1).clamp(1, 3),
          );
  }
}

enum _LiteSoulEyeState { unpurchased, available, spent }

class LiteRestLoadout {
  static const _maxScrollStack = 99;

  int _stareyesSwings = 0;
  int _revivalTokenPurchases = 0;
  final _inventoryLayout = _LiteInventoryLayout();
  final _treasureBuffs = _LiteTreasureBuffs();
  final _foodUntil = <LiteRestItem, int>{};
  final _evolutions = <LiteRestItem, int>{};
  final _receipts = <LiteRestItem, int>{};
  bool _ownsFrozenTear = false;
  _LiteSecretRadar? _secretRadar;
  bool get hasSecretRadar => _secretRadar != null;
  int get secretRadarRemaining => _secretRadar?.remaining ?? 0;
  _LiteSoulEyeState _soulEye = _LiteSoulEyeState.unpurchased;
  bool get hasPurchasedSoulEye => _soulEye != _LiteSoulEyeState.unpurchased;
  bool get hasSoulEye => _soulEye == _LiteSoulEyeState.available;
  bool get soulEyeSpent => _soulEye == _LiteSoulEyeState.spent;

  void _spendSoulEye() {
    if (hasSoulEye) _soulEye = _LiteSoulEyeState.spent;
  }

  final scrolls = <LiteScroll, int>{};
  final _forgeRanks = <LiteWeapon, int>{};
  LiteWeaponFusion? _fusion;
  int _fusionRevision = 0;
  int _temperRevision = 0;
  int get fusionRevision => _fusionRevision;

  void _replaceFusion(LiteWeaponFusion? pair) {
    _fusion = pair;
    _fusionRevision++;
  }
  LiteVampirePact? vampirePact;
  LiteReysercthMod? reysercthMod;
  bool _raysertchScientistVictory = false;
  bool get _hasLegacyRaysertchMod =>
      reysercthMod == LiteReysercthMod.rinforzo ||
      reysercthMod == LiteReysercthMod.propulsore;
  double get _reysercthLifeScale =>
      _hasLegacyRaysertchMod ? LiteReysercthMod.vitality : 1;
  double get _reysercthWeaponScale =>
      _hasLegacyRaysertchMod ? LiteReysercthMod.power : 1;
  double get _raysertchAttackSpeed =>
      reysercthMod == LiteReysercthMod.acceleratore
      ? LiteReysercthMod.acceleratorAttackSpeed
      : 1;
  double get _raysertchDashSpeed =>
      reysercthMod == LiteReysercthMod.acceleratore
      ? LiteReysercthMod.acceleratorDashSpeed
      : 1;
  double get _raysertchWeaponReach =>
      reysercthMod == LiteReysercthMod.estensore
      ? LiteReysercthMod.extenderWeaponReach
      : 1;
  int? _petTradeStage;
  int _briganteGuardHits = 0;
  String? _briganteCaptureFloor;
  int _briganteCaptureCount = 0;
  double _briganteOpen = 0;
  bool _briganteRushing = false;
  final _briganteRushHits = <int>{};
  int _briganteOrbitCycle = -1;
  final _briganteOrbitHits = <int>{};
  double get _vampireLifeScale => vampirePact == null ? 1 : .65;
  double get _vampireMoveScale =>
      vampirePact == LiteVampirePact.passo ? 1.45 : 1;
  int _pistolSpent = 0;
  double _pistolReload = 0;
  int lusierCards = 12;
  double _lusierRecharge = 0;
  LiteLearnedArt? art;
  final _learnedArts = <LiteLearnedArt>{};
  List<LiteGrimoireAction?>? _grimoireSlots;
  Set<LiteLearnedArt> get knownArts => Set.unmodifiable(_learnedArts);
  final _artTraining = <LiteLearnedArt, int>{};
  int artTraining(LiteLearnedArt art) => _artTraining[art] ?? 0;
  int artRank(LiteLearnedArt art, int level) =>
      min(art.maxRank, art.rankAt(level) + artTraining(art));
  double artRecovery(LiteLearnedArt art) =>
      art.cooldown * (1 - .10 * artTraining(art));
  bool hasGrimoire = false;
  bool knowsArt(LiteLearnedArt entry) =>
      _learnedArts.contains(entry) || art == entry;
  static final _maxArtCooldown = LiteLearnedArt.values
      .map((art) => art.cooldown)
      .reduce(max);
  double artCooldown = 0;
  double extraArtCooldown = 0;
  bool emberSpent = false;
  double emberCooldown = 0;
  int emberVolley = 0;
  int forgeRank(LiteWeapon item) => _forgeRanks[item] ?? 0;
  Iterable<LiteRestItem> get receipts => _receipts.keys;
  int rank(LiteRestItem item) => _evolutions[item] ?? 0;
  bool fed(LiteRestItem item, int stage) => stage <= (_foodUntil[item] ?? -1);
  bool token = false;
  int lunarPieces = 0;
  double _spiralTime = 0;
  double _spin = 0;
  LiteRestMemory? promised;
  String? carriedId;
  bool get active =>
      _stareyesSwings > 0 ||
      _inventoryLayout.active ||
      _treasureBuffs.active ||
      token ||
      _revivalTokenPurchases > 0 ||
      lunarPieces > 0 ||
      _foodUntil.isNotEmpty ||
      _evolutions.isNotEmpty ||
      _receipts.isNotEmpty ||
      _ownsFrozenTear ||
      hasSecretRadar ||
      hasPurchasedSoulEye ||
      _forgeRanks.isNotEmpty ||
      _fusion != null ||
      _fusionRevision > 0 ||
      _temperRevision > 0 ||
      vampirePact != null ||
      reysercthMod != null ||
      _raysertchScientistVictory ||
      _petTradeStage != null ||
      _briganteGuardHits > 0 ||
      _briganteCaptureCount > 0 ||
      _briganteOpen > 0 ||
      _briganteRushing ||
      _briganteOrbitCycle >= 0 ||
      _pistolSpent > 0 ||
      _pistolReload > 0 ||
      lusierCards < 12 ||
      hasGrimoire ||
      _grimoireSlots != null ||
      art != null ||
      artCooldown > 0 ||
      extraArtCooldown > 0 ||
      emberSpent ||
      emberCooldown > 0 ||
      emberVolley > 0 ||
      scrolls.isNotEmpty ||
      promised != null ||
      carriedId != null;

  Map<String, Object> get frame => {
    if (_stareyesSwings > 0) 'stareyesSwings': _stareyesSwings,
    if (_inventoryLayout.active) 'inventoryGrid': _inventoryLayout.frame,
    if (_treasureBuffs.active) 'rareFloorBuffs': _treasureBuffs.frame,
    if (_ownsFrozenTear) 'frozenTear': true,
    if (_secretRadar case final radar?) 'secretRadar': radar.frame,
    if (hasPurchasedSoulEye) 'soulEye': true,
    if (soulEyeSpent) 'soulEyeSpent': true,
    if (token) 'token': true,
    if (_revivalTokenPurchases > 0)
      'revivalTokenPurchases': _revivalTokenPurchases,
    if (emberSpent) 'emberSpent': true,
    if (emberCooldown > 0) 'emberCooldown': emberCooldown,
    if (emberVolley > 0) 'emberVolley': emberVolley,
    if (hasGrimoire || art != null) 'grimoire': true,
    if (_learnedArts.isNotEmpty)
      'learnedArts': _learnedArts.map((entry) => entry.name).toList(),
    if (art case final learned?) 'chosenArt': learned.name,
    if (_grimoireSlots case final slots?)
      'grimoireSlots': slots.map((action) => action?.key).toList(),
    if (_artTraining.isNotEmpty)
      'artTraining': _artTraining.map((art, rank) => MapEntry(art.name, rank)),
    if (artCooldown > 0) 'artCooldown': artCooldown,
    if (extraArtCooldown > 0) 'extraArtCooldown': extraArtCooldown,
    if (lunarPieces > 0) 'lunarPieces': lunarPieces,
    if (_foodUntil.isNotEmpty)
      'meals': _foodUntil.map((key, value) => MapEntry(key.name, value)),
    if (_evolutions.isNotEmpty)
      'evolutions': _evolutions.map((key, value) => MapEntry(key.name, value)),
    if (_receipts.isNotEmpty)
      'receipts': _receipts.map((key, value) => MapEntry(key.name, value)),
    if (_fusion case final pair?) 'fusion': pair.frame,
    if (_fusionRevision > 0) 'fusionRevision': _fusionRevision,
    if (_temperRevision > 0) 'temperRevision': _temperRevision,
    if (vampirePact case final pact?) 'vampirePact': pact.name,
    if (reysercthMod case final upgrade?) 'reysercthMod': upgrade.name,
    if (_raysertchScientistVictory) 'raysertchScientistVictory': true,
    if (_petTradeStage case final floor?) 'petTradeStage': floor,
    if (_briganteGuardHits > 0) 'briganteGuardHits': _briganteGuardHits,
    if (_briganteCaptureFloor case final floor? when _briganteCaptureCount > 0)
      'briganteCaptures': [floor, _briganteCaptureCount],
    if (_briganteOpen > 0) 'briganteOpen': _briganteOpen,
    if (_briganteRushing) 'briganteRushHits': _briganteRushHits.toList(),
    if (_briganteOrbitCycle >= 0) 'briganteOrbitCycle': _briganteOrbitCycle,
    if (_briganteOrbitHits.isNotEmpty) 'briganteOrbitHits': _briganteOrbitHits.toList(),
    if (_pistolSpent > 0 || _pistolReload > 0)
      'pistol': [_pistolSpent, _pistolReload],
    if (lusierCards < 12) 'lusierCards': [lusierCards, _lusierRecharge],
    if (_forgeRanks.isNotEmpty)
      'forge': _forgeRanks.map((weapon, rank) => MapEntry(weapon.name, rank)),
    if (scrolls.isNotEmpty)
      'scrolls': scrolls.map((key, value) => MapEntry(key.name, value)),
    if (_spiralTime > 0) 'spiral': [_spiralTime, _spin],
    if (promised case final memory?) 'promised': memory.frame,
    if (carriedId case final id?) 'carriedId': id,
  };

  void restore(Object? data) {
    _briganteCaptureFloor = null;
    _briganteCaptureCount = 0;
    if (data case {'briganteCaptures': [final String floor, final int used]}) {
      _briganteCaptureFloor = floor;
      _briganteCaptureCount = used.clamp(0, LiteCapturedFollowers.captureLimit);
    }
    _inventoryLayout.restore(data is Map ? data['inventoryGrid'] : null);
    _ownsFrozenTear = false;
    _secretRadar = _LiteSecretRadar.read(
      data is Map ? data['secretRadar'] : null,
    );
    _soulEye = switch (data) {
      {'soulEyeSpent': true} => _LiteSoulEyeState.spent,
      {'soulEye': true} => _LiteSoulEyeState.available,
      _ => _LiteSoulEyeState.unpurchased,
    };
    _revivalTokenPurchases =
        data is Map ? max(0, _int(data['revivalTokenPurchases'])) : 0;
    if (data is! Map) return;
    final oldReceipts = data['receipts'];
    _ownsFrozenTear =
        data['frozenTear'] == true ||
        (oldReceipts is Map &&
            _int(oldReceipts[LiteRestItem.lacrimaCongelata.name]) > 0);
    _stareyesSwings = _int(data['stareyesSwings']).clamp(0, 2);
    _treasureBuffs.restore(data['rareFloorBuffs']);
    token = data['token'] == true;
    _raysertchScientistVictory = data['raysertchScientistVictory'] == true;
    reysercthMod = LiteReysercthMod.values
        .where((choice) => choice.name == data['reysercthMod'])
        .firstOrNull;
    _petTradeStage = data['petTradeStage'] is int
        ? data['petTradeStage'] as int
        : null;
    _briganteGuardHits = _int(data['briganteGuardHits']).clamp(0, 8);
    _briganteOpen = _num(data['briganteOpen']).clamp(0.0, LiteBrigante.openSeconds);
    _briganteRushing = data['briganteRushHits'] is List;
    _briganteRushHits..clear()..addAll(_list(data['briganteRushHits']).whereType<int>());
    _briganteOrbitCycle = (data['briganteOrbitCycle'] as num?)?.toInt() ?? -1;
    _briganteOrbitHits..clear()..addAll(_list(data['briganteOrbitHits']).whereType<int>());
    emberSpent = data['emberSpent'] == true;
    emberCooldown = _num(data['emberCooldown']).clamp(0, 1.45);
    emberVolley = _int(data['emberVolley']).clamp(0, 3);
    art = LiteLearnedArt.values
        .where((entry) => entry.name == data['chosenArt'])
        .firstOrNull;
    hasGrimoire = data['grimoire'] == true || art != null;
    _learnedArts.clear();
    final slots = _list(data['grimoireSlots']);
    _grimoireSlots = slots.length == _grimoireSlotCount
        ? slots.map(LiteGrimoireAction.tryRead).toList()
        : null;
    if (hasGrimoire) {
      final names = _list(data['learnedArts']);
      _learnedArts.addAll(
        LiteLearnedArt.values.where(
          (entry) =>
              names.contains(entry.name) &&
              LiteRestItem.values.any((item) => item.art == entry),
        ),
      );
      if (art case final chosen?) _learnedArts.add(chosen);
    }
    _artTraining.clear();
    if (data['artTraining'] case final Map ranks) {
      for (final spell in LiteLearnedArt.values.where(knowsArt)) {
        final rank = _int(ranks[spell.name]).clamp(0, 2);
        if (rank > 0) _artTraining[spell] = rank;
      }
    }
    artCooldown = _num(data['artCooldown']).clamp(0, _maxArtCooldown);
    extraArtCooldown = _num(
      data['extraArtCooldown'],
    ).clamp(0, _maxArtCooldown);
    lunarPieces = _int(data['lunarPieces']).clamp(0, 255);
    void read(String key, Map<LiteRestItem, int> map, int maximum) {
      final values = data[key];
      if (values is! Map) return;
      for (final item in LiteRestItem.values) {
        if (values[item.name] case final int value when value >= 0) {
          map[item] = value.clamp(0, maximum);
        }
      }
    }

    read('meals', _foodUntil, LiteRun.finalStage + 3);
    read('evolutions', _evolutions, 3);
    read('receipts', _receipts, 3);
    _fusion = LiteWeaponFusion.read(data['fusion']);
    _fusionRevision = max(0, _int(data['fusionRevision']));
    _temperRevision = max(0, _int(data['temperRevision']));
    vampirePact = LiteVampirePact.values
        .where((choice) => choice.name == data['vampirePact'])
        .firstOrNull;
    if (data['pistol'] case final List pistol when pistol.length == 2) {
      _pistolSpent = _int(pistol[0]).clamp(0, 12);
      _pistolReload = _num(pistol[1]).clamp(0.0, 1.1);
    }
    if (data['lusierCards'] case final List cards when cards.length == 2) {
      lusierCards = _int(cards[0]).clamp(0, 12);
      _lusierRecharge = _num(cards[1]).clamp(0, 1);
    }
    if (data['forge'] case final Map ranks) {
      for (final weapon in LiteWeapon.values) {
        final rank = _int(ranks[weapon.name]).clamp(0, 12);
        if (rank > 0) _forgeRanks[weapon] = rank;
      }
    }
    if (data['scrolls'] case final Map counts) {
      for (final type in LiteScroll.values) {
        final count = _int(counts[type.name]).clamp(0, _maxScrollStack);
        if (count > 0) scrolls[type] = count;
      }
    }
    if (data['spiral'] case final List phase when phase.length == 2) {
      _spiralTime = _num(phase[0]).clamp(0, 6);
      _spin = _num(phase[1]) % (2 * pi);
    }
    promised = LiteRestMemory.read(data['promised']);
    if (data['carriedId'] case final String id) carriedId = id;
  }
}

extension LiteRestHub on LiteRun {
  static const memoryPrice = 72;
  static const grimoirePrice = 24;
  static const tutorDiscountPercent = 20;

  bool get _inColdResinGallery => secretDepth == 2;

  List<LiteRestStation> get _secretRestStations {
    if (_inColdResinGallery && stageClear && !finished) {
      return const [LiteRestStation.art];
    }
    return secretMarketStations;
  }

  Iterable<LiteRestStation> get restStations =>
      (inSecretAct
          ? _secretRestStations
          : restHub
          ? LiteRestStation.values
          : explorationStations).where(
        (station) => switch (station) {
          LiteRestStation.art => artDealerOpen,
          LiteRestStation.relics => relicMerchantAvailable,
          _ => true,
        },
      );

  bool _canVisitRestStation(LiteCoopFighter? fighter) =>
      !finished &&
      canActAsFighter(fighter) &&
      (fighter == null ||
          fighter.connected && !fighter.hired && coopFighters.contains(fighter));

  bool canUseRestStation(LiteRestStation station, [LiteCoopFighter? fighter]) =>
      _canVisitRestStation(fighter) &&
      restStations.contains(station) &&
      (restHub && !suspendedRoutes || restStationNearby(fighter) == station);

  LiteRestStation? restStationNearby([LiteCoopFighter? fighter]) {
    if (!_canVisitRestStation(fighter)) return null;
    final at = fighter?.position ?? position;
    LiteRestStation? nearest;
    var distance = 2.25;
    for (final station in restStations) {
      final site = restStationPoint(station);
      final remaining = at.distanceTo(site);
      if (remaining >= distance ||
          _lineBlocked(at, site, ignoreAmphorae: true)) {
        continue;
      }
      nearest = station;
      distance = remaining;
    }
    return nearest;
  }

  bool get partyHasSmith =>
      hero == LiteHero.fabbro ||
      coopFighters.any(
        (fighter) => fighter.connected && fighter.hero == LiteHero.fabbro,
      );

  String restStationName(LiteRestStation station) => switch (station) {
    _ when patalpaStationReplaced(station) => '${station.label} · Banco di riserva',
    _ when thirdMarket?.$1 == station && !(station == LiteRestStation.forge && partyHasSmith) =>
      thirdMarket!.$3,
    LiteRestStation.forge when partyHasSmith => 'Forgia',
    LiteRestStation.art when devilArtTutor => 'Istruttore di Art',
    LiteRestStation.art when usesExplorableFloor => 'Pittrice di Art',
    _ => station.label,
  };

  bool get devilArtTutor {
    if (_inColdResinGallery) return false;
    final random = _LiteRandom(seed ^ (stage * 10037) ^ 0x2f861);
    random.nextDouble();
    return random.nextInt(100) < 12;
  }

  bool hasTutorDiscount([LiteCoopFighter? fighter]) =>
      switch (fighter?.hero ?? hero) {
        LiteHero.cavaliereLunare ||
        LiteHero.lupoDiVaitern ||
        LiteHero.demoneMinore ||
        LiteHero.demoneIntermedio ||
        LiteHero.demoneMaggiore ||
        LiteHero.diavolo => true,
        _ => false,
      };
  bool get awaitsRestHub =>
      stageClear && !usesSubArena && stage < lastStage && (stage + 1) % 6 == 0;
  bool get hubGoblin => (seed ^ stage * 7283).isOdd;

  bool enterRestHub() {
    if (!awaitsRestHub || !canHostUsePortal || finished || shopOpen) {
      return false;
    }
    _leaveInventoryDropRoom();
    _noteFaunaCleared();
    _openSupplyRoom();
    return true;
  }

  void _openSupplyRoom() {
    _clearArenaActions();
    _dismissRoomWolves();
    restHub = true;
    fauna.clear();
    obstacles.clear();
    _placeShopAmphorae(restStationPoint(LiteRestStation.merchant));
    groundShots.clear();
    projectiles.clear();
    _combatImpacts.clear();
    position = LiteRun._spawn;
    restUsed = false;
    supply._receipts.clear();
    supply.promised = null;
    for (var i = 0; i < coopFighters.length; i++) {
      final fighter = coopFighters[i];
      fighter.position = _coopSpawn(i);
      fighter.restUsed = false;
      fighter.supply._receipts.clear();
      fighter.supply.promised = null;
    }
    message = 'Sala di ristoro · Botteghe aperte.';
  }

  void _placeShopAmphorae(Point<double> merchant) {
    final random = _LiteRandom(
      seed ^ (stage * 17417) ^ (restHub ? 0x70bc : 0xaec6),
    );
    final quantity = 4 + random.nextInt(3);
    var placed = 0;
    // The nearest ring stays clear for interactions. A second ring handles
    // narrow walkways, other shopkeepers and procedural walls.
    for (final radius in [1.65, 2.7, 3.5, 4.35]) {
      for (var i = 0; i < 16; i++) {
        final angle = i * pi / 8;
        final at = merchant + Point(cos(angle) * radius, sin(angle) * radius);
        if (at.x < .9 ||
            at.y < .9 ||
            at.x > width - .9 ||
            at.y > height - .9 ||
            (usesSuspendedFloor &&
                !_supportedBySuspendedFloor(at.x, at.y, .8)) ||
            portalPosition.distanceTo(at) < 1.6 ||
            restStations.any(
              (station) => restStationPoint(station).distanceTo(at) < 1.25,
            ) ||
            obstacles.any((cover) => cover.visibleAt(at, 1.03))) {
          continue;
        }
        final amount = random.nextInt(100) < 60 ? 21 + random.nextInt(50) : 0;
        obstacles.add(
          LiteObstacle(
            at.x - .32,
            at.y - .28,
            .64,
            .56,
            breakable: true,
            hp: 12,
            amphoraObser: amount,
          ),
        );
        if (++placed == quantity) return;
      }
    }
  }

  int restPrice(LiteRestItem item, {LiteCoopFighter? fighter}) {
    if (isPaidMarketBoost(item)) {
      return LitePaidMarket.priceForRank(item, paidMarketRank(item));
    }
    final kit = fighter?.supply ?? supply;
    if (item == LiteRestItem.token) {
      final own = kit._revivalTokenPurchases;
      return LiteRestItem.revivalTokenPrice(
        own,
        max(0, _partyRevivalTokenPurchases - own),
      );
    }
    if (item.art case final art?) {
      final price = kit.knowsArt(art)
          ? (item.basePrice * .64).ceil() + kit.artTraining(art) * 26
          : item.basePrice + (kit.hasGrimoire ? 0 : grimoirePrice);
      return hasTutorDiscount(fighter)
          ? (price * (100 - tutorDiscountPercent) / 100).round()
          : price;
    }
    if (item == LiteRestItem.tempra) {
      return weaponTemperOffer(fighter)?.price ??
          (item.basePrice + effectiveForgeRank(fighter?.weapon ?? weapon, fighter) * 5);
    }
    return item.basePrice + (item.evolution ? kit.rank(item) * 28 : 0);
  }

  bool canBuyRestItem(LiteRestItem item, {LiteCoopFighter? fighter}) {
    if (thirdMarketOfferLocked(item)) return false;
    final atClassicMerchant =
        (item == LiteRestItem.token ||
            item == LiteRestItem.perdonoMadreNatura ||
            item == LiteRestItem.radarSegreto ||
            item == LiteRestItem.occhioAnima) &&
        fighter == null &&
        shopOpen &&
        canOpenShop;
    if ((!atClassicMerchant && !canUseRestStation(item.station, fighter)) ||
        (fighter?.obser ?? obser) < restPrice(item, fighter: fighter)) {
      return false;
    }
    if (isPaidMarketBoost(item)) return restItemInStock(item) &&
      paidMarketRank(item) < paidMarketRankLimit(item);
    final kit = fighter?.supply ?? supply;
    if (item == LiteRestItem.radarSegreto || item == LiteRestItem.occhioAnima) {
      final ownsItem = item == LiteRestItem.radarSegreto
          ? kit.hasSecretRadar
          : kit.hasPurchasedSoulEye;
      return restItemInStock(item) &&
          !ownsItem &&
          canActAsFighter(fighter) &&
          (fighter == null ||
              fighter.connected &&
                  !fighter.hired &&
                  coopFighters.contains(fighter));
    }
    if (item.art case final art?) {
      return artDealerOpen &&
          (!kit.knowsArt(art) || kit.artTraining(art) < 2) &&
          (art != LiteLearnedArt.corruzione ||
              achievements.contains('baghest-sconfitto'));
    }
    if (item == LiteRestItem.tempra) {
      final offer = weaponTemperOffer(fighter);
      return hasWeaponArt(fighter) &&
          offer != null &&
          _canAffordWeaponTemper(offer, fighter);
    }
    if (item == LiteRestItem.token) {
      return !kit.token &&
          (fighter == null ||
              fighter.connected &&
                  !fighter.hired &&
                  coopFighters.contains(fighter));
    }
    if (item == LiteRestItem.lacrimaCongelata) {
      return tctMatch == null && !kit._ownsFrozenTear;
    }
    if (item == LiteRestItem.perdonoMadreNatura) return faunaAggressiveFor(fighter);
    if (item.evolution) return kit.rank(item) < 3;
    if (item.meal) return !kit._receipts.containsKey(item);
    if (item.weapon case final blade?) {
      final character = fighter?.hero ?? hero;
      final alreadyOwned = tctMatch != null &&
              fighter != null && character != LiteHero.assassino
          ? fighter.weapon == blade
          : forgeInventory(fighter).contains(blade);
      return !character.bodyOnly &&
          character != LiteHero.doppelganger &&
          !alreadyOwned;
    }
    if (item.scroll case final scroll? when tctMatch == null) {
      return _canReceiveInventoryScroll(scroll, 1, fighter);
    }
    return true;
  }

  bool exchangeLunarPiece({LiteCoopFighter? fighter}) {
    final kit = fighter?.supply ?? supply;
    if ((!canUseRestStation(LiteRestStation.merchant, fighter) && !shopOpen) ||
        finished ||
        kit.lunarPieces <= 0)
      return false;
    kit.lunarPieces--;
    if (fighter == null) {
      obser += 60;
    } else {
      fighter.obser += 60;
    }
    message = 'Scambio · un frammento della Luna per 60 Obser.';
    return true;
  }

  bool buyRestItem(LiteRestItem item, {LiteCoopFighter? fighter}) {
    if (item == LiteRestItem.tempra) {
      final quote = weaponTemperOffer(fighter);
      return quote != null && buyWeaponTemper(quote.stamp, fighter);
    }
    if (!canBuyRestItem(item, fighter: fighter)) return false;
    if (!_reserveRestInventoryItem(item, fighter)) return false;
    final kit = fighter?.supply ?? supply;
    final price = restPrice(item, fighter: fighter);
    final firstLesson = item.art != null && !kit.hasGrimoire;
    final studying = item.art != null && kit.knowsArt(item.art!);
    if (item == LiteRestItem.radarSegreto) {
      _grantSecretRadar(kit, fighter?.id ?? 0);
    } else if (item == LiteRestItem.occhioAnima) {
      kit._soulEye = _LiteSoulEyeState.available;
    } else if (item == LiteRestItem.perdonoMadreNatura) {
      _forgiveNature(fighter);
    } else if (isPaidMarketBoost(item)) {
      _grantPaidMarketBoost(item);
    } else if (item.art case final art?) {
      if (studying) {
        kit._artTraining[art] = kit.artTraining(art) + 1;
      } else {
        kit
          ..hasGrimoire = true
          .._learnedArts.add(art)
          ..art = art;
      }
    } else {
      final rank = item.evolution ? kit.rank(item) + 1 : 1;
      _grantRestItem(item, rank, kit, fighter, stage + 3);
      kit._receipts[item] = rank;
    }
    if (item == LiteRestItem.token) {
      kit._revivalTokenPurchases++;
      _partyRevivalTokenPurchases++;
    }
    if (fighter == null) {
      obser -= price;
    } else {
      fighter.obser -= price;
    }
    message = item == LiteRestItem.perdonoMadreNatura
        ? 'Madre Natura ha concesso il Perdono a ${fighter?.name ?? 'te'}.'
        : isPaidMarketBoost(item)
        ? '${item.label} · Rango ${paidMarketRank(item)}/3 per il party.'
        : studying
        ? 'Allenamento completato · Forma anticipata e recupero ridotto.'
        : firstLesson
        ? 'Grimorio aperto · ${item.label} appresa.'
        : '${item.label} acquistato.';
    return true;
  }

  bool _consumeRevivalToken([LiteCoopFighter? fighter]) {
    final kit = fighter?.supply ?? supply;
    if (!kit.token || (fighter?.hp ?? hp) > 0) return false;
    kit.token = false;
    endRescue(fighter);
    if (fighter == null) {
      hp = maxHp * .35;
      _invulnerability = LiteRun.lifeHitProtection;
      _block.held = false;
      message = 'Gettone di Rinascita · sei tornato al 35% della Vita.';
    } else {
      fighter.hp = fighter.maxHp * .35;
      fighter._shadowProtection = max(
        fighter._shadowProtection,
        LiteRun.lifeHitProtection,
      );
      fighter._block.held = false;
      message = 'Il Gettone di Rinascita salva ${fighter.name}.';
    }
    return true;
  }

  bool equipRestArt(LiteRestItem item, {LiteCoopFighter? fighter}) {
    final art = item.art;
    final kit = fighter?.supply ?? supply;
    if (art == null ||
        !canUseRestStation(LiteRestStation.art, fighter) ||
        !kit.hasGrimoire ||
        !kit.knowsArt(art) ||
        kit.art == art) {
      return false;
    }
    kit.art = art;
    message = '${art.label} equipaggiata.';
    return true;
  }

  bool rememberRestItem(LiteRestItem item, {LiteCoopFighter? fighter}) {
    final kit = fighter?.supply ?? supply;
    final purchased = kit._receipts[item];
    final money = fighter?.obser ?? obser;
    if (!canUseRestStation(LiteRestStation.seer, fighter) ||
        purchased == null ||
        money < memoryPrice ||
        kit.promised != null)
      return false;
    final id = '$slimeCreditId-$stage-${fighter?.id ?? 0}-${item.name}';
    kit.promised = LiteRestMemory(id, item, purchased);
    if (fighter == null) {
      obser -= memoryPrice;
    } else {
      fighter.obser -= memoryPrice;
    }
    message = 'La Veggente custodisce ${item.label} per la prossima run.';
    return true;
  }

  bool carryRestMemory(LiteRestMemory memory, {LiteCoopFighter? fighter}) {
    final kit = fighter?.supply ?? supply;
    if (stage != 0 || time != 0 || kit.carriedId != null) return false;
    _grantRestItem(memory.item, memory.rank, kit, fighter, 2);
    kit.carriedId = memory.id;
    if (memory.item == LiteRestItem.bastione) {
      if (fighter == null) {
        shield += memory.rank * 9;
      } else {
        fighter.shield += memory.rank * 9;
      }
    }
    return true;
  }

  void _grantRestItem(
    LiteRestItem item,
    int rank,
    LiteRestLoadout kit,
    LiteCoopFighter? fighter,
    int foodUntil,
  ) {
    if (item.meal) {
      kit._foodUntil[item] = foodUntil;
      for (final ally in clones) {
        if ((ally.companion != null || ally.capturedMonster != null ||
            ally is LiteCoopFighter && ally.hired) &&
            ally.ownerId == (fighter?.id ?? 0) &&
            ally.hp > 0) {
          ally.hp = min(ally.maxHp, ally.hp + ally.maxHp * .20);
        }
      }
    } else if (item.evolution) {
      kit._evolutions[item] = rank;
    } else if (item == LiteRestItem.token) {
      kit.token = true;
    } else if (item == LiteRestItem.lacrimaCongelata) {
      kit._ownsFrozenTear = true;
    } else if (item.weapon case final blade?) {
      if (fighter == null) {
        if (hero == LiteHero.doppelganger) return;
        if (!ownedWeapons.contains(blade)) ownedWeapons.add(blade);
        if (_assassinCanEquip(blade)) _changeForgeWeapon(blade, null);
      } else if (fighter.hero != LiteHero.doppelganger) {
        fighter.ownedWeapons.add(blade);
        if (_assassinCanEquip(blade, fighter)) {
          _changeForgeWeapon(blade, fighter);
        }
      }
    } else if (item.scroll case final scroll?) {
      if (fighter == null) {
        scrolls[scroll.index]++;
      } else {
        kit.scrolls[scroll] = (kit.scrolls[scroll] ?? 0) + 1;
      }
    }
  }

  bool castRestScroll(
    LiteScroll scroll,
    Point<double> target,
    LiteCoopFighter fighter,
  ) {
    final cost = scroll.cost;
    final kit = fighter.supply;
    final count = kit.scrolls[scroll] ?? 0;
    if (finished ||
        restHub ||
        fighter.hero == LiteHero.doppelganger ||
        cost > fighter.oculum ||
        fighter.hp <= 0 ||
        !fighter.connected ||
        fighter.conditions.frozen ||
        fighter.blocking ||
        gripRemaining(fighter) > 0 ||
        banditRopes(fighter) > 0 ||
        fighter._night.stun > 0 ||
        fighter._night.bat > 0 ||
        count <= 0 ||
        fighter._hubCastCooldown > 0 ||
        (scroll == LiteScroll.richiamo && !_scrollSummonAvailable(fighter))) {
      return false;
    }
    final aimed = LiteRun._unit(target - fighter.position);
    final direction = aimed.magnitude > 0 ? aimed : fighter.aim;
    _openAssassinBox(fighter);
    fighter.oculum -= cost;
    kit.scrolls[scroll] = count - 1;
    fighter._hubCastCooldown = .46;
    _applyScrollEffect(scroll, direction, 1.0, fighter);
    return true;
  }

  void _lunarVolley(
    Point<double> origin,
    Point<double> aim,
    double damage, {
    int? owner,
    bool enemy = false,
  }) {
    final heading = atan2(aim.y, aim.x);
    for (final side in [-.23, .23]) {
      final angle = heading + side;
      projectiles.add(
        LiteProjectile(
          position: origin,
          direction: Point(cos(angle), sin(angle)),
          speed: 20,
          remaining: 10,
          damage: damage,
          fromEnemy: enemy,
          magic: true,
          kind: LiteProjectileKind.lunarCrescent,
          ownerCanHeal: owner == null && !enemy,
          sourceCloneId: owner,
        ),
      );
    }
  }

  void _consumeMealForVisit() {
    void use(LiteRestLoadout kit, LiteWeapon weapon, _LiteBlock block) {
      kit._foodUntil.updateAll((item, expiry) => expiry - 1);
      kit._foodUntil.removeWhere((_, expiry) => expiry < stage);
      if (kit.fed(LiteRestItem.spiedino, stage)) block.recover(weapon, 18);
    }

    use(supply, weapon, _block);
    for (final member in coopFighters) {
      use(member.supply, member.weapon, member._block);
    }
  }

  void _tickSupply(double elapsed, {LiteCoopFighter? fighter}) {
    final kit = fighter?.supply ?? supply;
    if (kit._pistolReload > 0) {
      kit._pistolReload = max(0, kit._pistolReload - elapsed);
      if (kit._pistolReload <= 1e-9) {
        kit._pistolReload = 0;
        kit._pistolSpent = 0;
      }
    }
    if (fighter != null)
      fighter._hubCastCooldown = max(0, fighter._hubCastCooldown - elapsed);
    final fighting = _tctMatch?.currentFight != null || !stageClear;
    if (kit.fed(LiteRestItem.tisana, stage) && fighting) {
      if (fighter == null) {
        oculum = min(maxOculum, oculum + elapsed * .5);
      } else {
        fighter.oculum = min(fighter.maxOculum, fighter.oculum + elapsed * .5);
      }
    }
    final rank = kit.rank(LiteRestItem.spirale);
    if (rank == 0 || !fighting) return;
    kit._spiralTime += elapsed;
    if (kit._spiralTime + 1e-9 < 6) return;
    kit._spiralTime = max(0.0, kit._spiralTime - 6);
    kit._spin = (kit._spin + .37) % (2 * pi);
    final count = 4 + 4 * rank;
    final cast = rank >= 3 ? _nextId++ : null;
    final start = fighter?.position ?? position;
    for (var i = 0; i < count; i++) {
      final angle = kit._spin + i * 2 * pi / count;
      projectiles.add(
        LiteProjectile(
          position: start,
          direction: Point(cos(angle), sin(angle)),
          speed: 10 + rank.toDouble(),
          remaining: 9 + rank.toDouble(),
          damage: 3 + rank * 2.0,
          magic: true,
          kind: LiteProjectileKind.spiral,
          ownerCanHeal: fighter == null,
          sourceCloneId: fighter?.id,
        ).._irideCast = cast,
      );
    }
  }
}
