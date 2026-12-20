part of '../../main.dart';

const _ritePending = 'creationRitePending';
const _riteReceipt = 'creationRiteEquipment';
const _ritePieceKey = 'riteEquipment';
const _riteFormKey = 'riteEquipmentForm';
const _riteUseTargets = [0, 5, 15];
const _riteLevelSteps = [0, 3, 8];

/// The extra amount is separate from the existing origin die.
int oculumRiteStartingObser(int level) =>
    5 + max<int>(0, level) + 3 * oculumGradeForLevel(level);

int _riteOriginObser(OculumStarterChoice? background, Random random) =>
    switch (background?.id) {
      'povero_citta' => random.nextInt(4) + 1,
      'benestante' => random.nextInt(50) + 21,
      _ => max(0, background?.obser ?? 0),
    };

/// A story affects the aptitude, not the amount of money or the magnitude of
/// a buff. Only the aptitude and the catalogue ids travel with a gifted item.
String _riteAptitude(String text) {
  final s = oculumNormalizeText(text);
  for (final (pattern, trait) in _riteAptitudes) {
    if (pattern.hasMatch(s)) return trait;
  }
  return '';
}

final _riteAptitudes = [
  (
    RegExp('guarit|erbor|medic|levatric|ferit|inferm|soccor|sutur|bende|curar'),
    'Medicina',
  ),
  (
    RegExp(
      'fabbro|forgia|ripara|automi|tecnic|innest|conciator|artigian|bottega|scultor|fonditor',
    ),
    'Crafting',
  ),
  (
    RegExp(
      'nascon|sotterr|furtiv|bors[ea]gg|prigion|contrabband|ladro|vicoli|criminal',
    ),
    'Velo',
  ),
  (
    RegExp(
      'pist[ae]|cacci|arcier|sguardo|cartograf|esplor|gemm|ricogn|osserv|rumor|occhi',
    ),
    'Percezione',
  ),
  (
    RegExp(
      'corrie|messagg|fugg|salt[oa]|evit|schiv|staffetta|mazzier|giocator|attor|veloc',
    ),
    'Riflessi',
  ),
  (
    RegExp(
      'scav|guerra|combat|cella|martell|battaglia|guerr|scud|difend|guardi|fatic',
    ),
    'Forza',
  ),
  (
    RegExp(
      'pregher|pellegr|rune|stud|sigill|lettor|iscriz|anima|cantor|sacerd|silenz|libro',
    ),
    'Concentrazione',
  ),
  (
    RegExp(
      'sopravv|gelo|foresta|bosco|viagg|terren|desert|freddo|sentier|guid|radici',
    ),
    'Sopravvivenza',
  ),
];

int _riteUnlockLevel(int initial, int index) =>
    max(initial, min(200, initial + _riteLevelSteps[index]));

class OculumRiteOutfit {
  OculumRiteOutfit._(this.kit, this._pieces, this.aptitude, this.backgroundId);
  final OculumRiteKit kit;
  final List<(OculumRiteKit, _RiteSlot)> _pieces;
  final String aptitude;
  final String backgroundId;
  int get levelObser => oculumRiteStartingObser(kit.level);
  List<InventoryItem> _make(String bond) => [
    for (final (pattern, slot) in _pieces)
      _ritePiece(pattern, slot, bond: bond, aptitude: aptitude),
  ];
  List<InventoryItem> get items => _make('');
}

OculumRiteOutfit oculumRiteOutfit(
  int level, {
  String kitId = '',
  String backgroundId = '',
  String backgroundPath = '',
  String origin = '',
  String specialty = '',
  String story = '',
  String firstPiece = '',
  Iterable<String> weapons = const [],
}) {
  final selectedWeapons = _riteWeapons(weapons);
  final catalog = oculumRiteEquipmentCatalog(
    level,
    postea: oculumRiteUsesPostea(backgroundId: backgroundId, origin: origin),
  );
  final suggested = oculumSuggestRiteKitId(
    level,
    backgroundId: backgroundId,
    backgroundPath: backgroundPath,
    origin: origin,
    specialty: specialty,
    weapons: selectedWeapons,
  );
  final kit =
      catalog.where((kit) => kit.id == kitId).firstOrNull ??
      catalog.firstWhere((kit) => kit.id == suggested);
  final background = _riteOrigin(backgroundId);
  final career = '$backgroundPath ${background?.nome ?? ''}';
  final aptitude = [
    _riteAptitude(story),
    _riteAptitude(career),
    _riteAptitude(specialty),
    'Percezione',
  ].firstWhere((s) => s.isNotEmpty);
  final suggestedPiece = selectedWeapons.isNotEmpty
      ? _RiteSlot.weapon
      : switch (aptitude) {
          'Medicina' || 'Concentrazione' || 'Sopravvivenza' => _RiteSlot.coat,
          'Forza' || 'Crafting' => _RiteSlot.shield,
          _ => _RiteSlot.weapon,
        };
  final preferred =
      _RiteSlot.values.where((slot) => slot.name == firstPiece).firstOrNull ??
      suggestedPiece;
  final pieces = <(OculumRiteKit, _RiteSlot)>[(kit, preferred)];
  final secondary = selectedWeapons
      .where((name) => name != kit.weapon)
      .firstOrNull;
  if (level >= 2 && secondary != null && selectedWeapons.length == 2) {
    pieces
      ..clear()
      ..add((kit, _RiteSlot.weapon))
      ..add((
        catalog.firstWhere((model) => model.weapon == secondary),
        _RiteSlot.weapon,
      ));
  }
  final target = level < 2
      ? 1
      : level < 10
      ? 2
      : 3;
  for (final slot in <_RiteSlot>{
    _RiteSlot.weapon,
    suggestedPiece,
    _RiteSlot.shield,
    _RiteSlot.coat,
  }) {
    if (pieces.where((p) => p.$1 == kit).length >= target ||
        level < 10 && pieces.length >= target) {
      break;
    }
    if (!pieces.contains((kit, slot))) pieces.add((kit, slot));
  }
  return OculumRiteOutfit._(
    kit,
    List.unmodifiable(pieces),
    aptitude,
    backgroundId,
  );
}

class OculumRiteGrant {
  const OculumRiteGrant._({
    this.items = const [],
    this.levelObser = 0,
    this.backgroundObser = 0,
    this.kitId = '',
  });
  final List<InventoryItem> items;
  final int levelObser;
  final int backgroundObser;
  final String kitId;
  int get obser => levelObser + backgroundObser;
  bool get granted => items.isNotEmpty;
}

/// Only called when confirming creation. No inventory migration or load hook.
/// An empty purse and an empty inventory do not imply a new character.
OculumRiteGrant oculumGrantRiteEquipment({
  required Map<String, dynamic> planarState,
  required List<InventoryItem> inventory,
  required bool newCharacter,
  required OculumRiteOutfit outfit,
  Random? random,
}) {
  if (!newCharacter || planarState.containsKey(_riteReceipt)) {
    return const OculumRiteGrant._();
  }
  final rng = random ?? Random.secure();
  final background = _riteOrigin(outfit.backgroundId);
  final firstOrigin = !planarState.containsKey('creationStartingObser');
  final initial = firstOrigin ? _riteOriginObser(background, rng) : 0;
  final bond = List.generate(
    4,
    (_) => rng.nextInt(1 << 30).toRadixString(36).padLeft(6, '0'),
  ).join();
  final items = outfit._make(bond);
  final receipt = <String, dynamic>{
    'version': 1,
    'bond': bond,
    'kit': outfit.kit.id,
    'backgroundId': outfit.backgroundId,
    'level': outfit.kit.level,
    'obser': outfit.levelObser,
    'pieces': <String, dynamic>{
      for (final item in items)
        item.craftData[_ritePieceKey]['id'] as String: <String, dynamic>{
          'uses': 0,
        },
    },
  };
  inventory.addAll(items);
  if (firstOrigin) {
    planarState['creationStartingObser'] = {
      'backgroundId': outfit.backgroundId,
      'amount': initial,
    };
  }
  planarState[_riteReceipt] = receipt;
  planarState.remove(_ritePending);
  return OculumRiteGrant._(
    items: items,
    levelObser: outfit.levelObser,
    backgroundObser: initial,
    kitId: outfit.kit.id,
  );
}

InventoryItem _ritePiece(
  OculumRiteKit kit,
  _RiteSlot slot, {
  required String bond,
  String aptitude = 'Percezione',
}) {
  final weapon = slot == _RiteSlot.weapon;
  final shield = slot == _RiteSlot.shield;
  final coat = slot == _RiteSlot.coat;
  final name = switch (slot) {
    _RiteSlot.weapon => kit._cut.weapon,
    _RiteSlot.shield => kit._cut.shield,
    _RiteSlot.coat => kit._cut.coat,
  };
  final level = kit.level;
  final grade = kit.grade;
  final shieldBonus = shield
      ? 5 + level ~/ 2
      : coat
      ? 2 + level ~/ 10
      : 0;
  final id = '${kit.id}_${slot.name}';
  final piece = InventoryItem(
    nome: '$name · ${kit.series}',
    peso: weapon
        ? kit._model.weight
        : shield
        ? (kit.postea ? 1.1 : 1.4)
        : (kit.postea ? 1.2 : 1.6),
    quantita: 1,
    note: '${kit.name} · ${kit.description}\nLegame personale · $aptitude.',
    arma: weapon,
    protegge: !weapon,
    equipaggiata: true,
    bonusDanno: weapon ? 2 + level ~/ 4 : 0,
    bonusDifesa: coat ? 2 + level ~/ 5 : 0,
    bonusScudo: shieldBonus,
    bonusScudoIncludeGrado: !shield,
    gradoOggetto: grade,
    gradoRichiesto: grade,
    livelloOggetto: level,
    statCrescita: weapon
        ? 'volonta'
        : shield
        ? 'materia'
        : 'resilienza',
    elementoDanno: weapon ? oculumElementDisplayIt(kit.element) : 'Fisico',
    craftData: {
      if (weapon) 'creationStarterWeapon': kit.weapon,
      if (!weapon) 'wearProtectionKind': shield ? 'shield' : 'armor',
      if (coat) ...{'clothing': true, 'growthEvery': 3},
      _ritePieceKey: {
        'id': id,
        'bond': bond,
        'aptitude': aptitude,
        'postea': kit.postea,
        'slot': slot.name,
      },
    },
    ability: _riteAbility(kit, slot, id, aptitude),
  );
  return piece;
}
