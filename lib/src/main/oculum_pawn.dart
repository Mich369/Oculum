part of '../../main.dart';

// ignore_for_file: invalid_use_of_protected_member

const oculumPawnPrice = 100;
const oculumPawnExperiencePerTurn = 25;
const oculumPawnStatPointsPerLevel = 6;
const oculumPawnV2Price = 300;
const oculumPawnV2ExperiencePerTurn = 50;
const oculumPosteaPawnPrice = 250;
const oculumArmoredPawnHealing = 50;
const oculumArmoredPawnTemporaryHp = 25;

int oculumPawnExperienceForLevel(String difficulty) {
  final standard = difficulty.trim().toLowerCase() == 'oculum' ? 1369 : 1000;
  return (standard / 2).ceil();
}

Map<String, int> oculumPawnProportionalStatAllocation(int points) {
  final result = <String, int>{
    'resilienza': 0,
    'volonta': 0,
    'materia': 0,
    'oculum': 0,
  };
  const weights = <String, int>{'resilienza': 3, 'volonta': 3, 'materia': 5};
  final safePoints = max(0, points);
  final fullCycles = safePoints ~/ 11;
  for (final entry in weights.entries) {
    result[entry.key] = entry.value * fullCycles;
  }
  var remainder = safePoints % 11;
  while (remainder > 0) {
    final next = weights.keys.reduce(
      (best, key) =>
          result[best]! / weights[best]! <= result[key]! / weights[key]!
          ? best
          : key,
    );
    result[next] = result[next]! + 1;
    remainder--;
  }
  return result;
}

Map<String, int> oculumPawnStats([Map<String, int>? values]) {
  final stats = <String, int>{
    'resilienza': 3,
    'volonta': 3,
    'materia': 5,
    'oculum': 0,
  };
  if (values != null) {
    for (final key in stats.keys) {
      if (values.containsKey(key)) stats[key] = max(0, values[key]!);
    }
  }
  return stats;
}

String get oculumPawnDescription =>
    'Livello 0 · Resilienza 3 · Volontà 3 · Materia 5 · Oculum 0 · ${3 * oculumHpMultiplierForGrade(0, level: 0)} HP iniziali. '
    'Protegge una o più schede selezionate, intercettando solo il danno che raggiungerebbe gli HP. '
    'Gli scudi dei bersagli si consumano normalmente; poi si applicano Difesa e Scudo del Pawn. Alla fine del proprio turno: cura 10 HP oppure, '
    'se già a vita piena, +5 Scudo. Da 20 Scudo ottiene Scudo di Salvataggio.';

Map<String, dynamic> oculumPawnMerchantOffer() => {
  'id': 'pawn',
  'name': 'Pawn',
  'kind': 'pawn',
  'cost': oculumPawnPrice,
  'desc': oculumPawnDescription,
};

const oculumPawnV2Description =
    'Statistiche iniziali pari alla metà di quelle della scheda che lo attiva. '
    'Cresce con il livello e il grado del proprietario; guadagna anche livelli '
    'propri al doppio dell esperienza per turno e offre 6 punti statistica '
    'assegnabili a ogni livello e grado. Distribuzione di riferimento del Pawn: '
    '3 Resilienza : 3 Volontà : 5 Materia : 0 Oculum.';

Map<String, dynamic> oculumPawnV2MerchantOffer() => {
  'id': 'pawn_v2',
  'name': 'Pawn V2',
  'kind': 'pawn_v2',
  'cost': oculumPawnV2Price,
  'desc': oculumPawnV2Description,
};

String oculumArmoredPawnName(bool postea) =>
    postea ? 'Pawn Postea Corazzato' : 'Pawn Corazzato';

String _oculumArmoredPawnDescription(bool postea) =>
    '${postea ? 150 : 100} Vita iniziale e protezioni rinforzate. '
    'A fine turno recupera $oculumArmoredPawnHealing Vita oppure, se è già '
    'al massimo, accumula $oculumArmoredPawnTemporaryHp Vita temporanea. '
    'La Vita temporanea scade al Riposo Lungo o dopo due Riposi Brevi '
    'del proprietario.';

Map<String, dynamic> oculumArmoredPawnMerchantOffer({required bool postea}) => {
  'id': postea ? 'postea_pawn_armored' : 'pawn_armored',
  'name': oculumArmoredPawnName(postea),
  'kind': postea ? 'postea_companion' : 'pawn',
  if (postea) 'companion': 'pawn',
  'pawnArmored': true,
  'cost': (postea ? oculumPosteaPawnPrice : oculumPawnPrice) * 190 ~/ 100,
  'desc': _oculumArmoredPawnDescription(postea),
};

InventoryItem oculumPawnInventoryItem({bool armored = false}) => InventoryItem(
  nome: armored ? oculumArmoredPawnName(false) : 'Pawn',
  peso: 0,
  quantita: 1,
  note: armored ? _oculumArmoredPawnDescription(false) : oculumPawnDescription,
  craftData: {'pawn': true, if (armored) 'pawnArmored': true},
);

InventoryItem oculumPawnV2InventoryItem() => InventoryItem(
  nome: 'Pawn V2',
  peso: 0,
  quantita: 1,
  note: oculumPawnV2Description,
  craftData: {'pawn': true, 'pawnV2': true},
);

class OculumPawnGuardian {
  OculumPawnGuardian({
    required this.id,
    required this.ownerTag,
    this.creatureSheetTag = '',
    this.creatureMaxHp = 0,
    this.creatureDefenseBonus = 0,
    this.hp = 30,
    this.shield = 0,
    this.savingShield = false,
    this.turn = 0,
    this.level = 0,
    this.experience = 0,
    this.unspentStatPoints = 0,
    this.isV2 = false,
    this.armored = false,
    this.armoredHpBonus = 0,
    this.armoredTemporaryHp = 0,
    this.armoredOlderTemporaryHp = 0,
    this.posteaType = '',
    this.posteaMedicine = 0,
    this.posteaTemporaryResilience = 0,
    this.posteaCompletedFightIds = const [],
    this.posteaLastFight = '',
    this.grade = 0,
    this.ownerLevel = 0,
    this.ownerGrade = 0,
    this.pendingRegistration = false,
    this.conscious = false,
    Map<String, dynamic>? summoningEmblem,
    Map<String, int>? stats,
    Map<String, int>? baseStats,
    Map<String, int>? allocatedStats,
    List<String>? targets,
  }) : summoningEmblem = Map.of(summoningEmblem ?? const {}),
       stats = oculumPawnStats(stats),
       baseStats = oculumPawnStats(baseStats ?? stats),
       allocatedStats = {
         for (final key in const ['resilienza', 'volonta', 'materia', 'oculum'])
           key: max(0, allocatedStats?[key] ?? 0),
       },
       targets = List.of(targets ?? const []) {
    hp = hp.clamp(0, maxHp);
    armoredTemporaryHp = armored && alive ? max(0, armoredTemporaryHp) : 0;
    armoredOlderTemporaryHp = armoredOlderTemporaryHp.clamp(
      0,
      armoredTemporaryHp,
    );
    shield = max(0, shield);
    turn = max(0, turn);
    level = max(0, level);
    experience = max(0, experience);
    unspentStatPoints = max(0, unspentStatPoints);
    if (isSummoningSlime) {
      this.targets = this.targets.take(maximumTargets).toList();
    }
  }
  final String id;
  final String ownerTag;
  final String creatureSheetTag;
  int creatureMaxHp;
  int creatureDefenseBonus;
  int hp;
  int shield;
  bool savingShield;
  int turn;
  int level;
  int experience;
  int unspentStatPoints;
  bool isV2;
  final bool armored;
  final int armoredHpBonus;
  int armoredTemporaryHp;
  int armoredOlderTemporaryHp;
  String posteaType;
  int posteaMedicine;
  int posteaTemporaryResilience;
  List<String> posteaCompletedFightIds;
  String posteaLastFight;
  int grade;
  int ownerLevel;
  int ownerGrade;
  final Map<String, int> stats;
  final Map<String, int> baseStats;
  final Map<String, int> allocatedStats;
  bool pendingRegistration;
  bool conscious;
  final Map<String, dynamic> summoningEmblem;
  bool get isSummoningSlime => summoningEmblem.isNotEmpty;
  int get maximumTargets => isSummoningSlime
      ? readIntValue(
          summoningEmblem['maximumTargets'],
          fallback: 3,
        ).clamp(1, 100)
      : 1000000;
  List<String> targets;
  bool get alive => hp > 0;
  int get maxHp => posteaType == 'healer'
      ? 100
      : isSummoningSlime
      ? max(1, readIntValue(summoningEmblem['hp'], fallback: 120))
      : creatureSheetTag.isNotEmpty && creatureMaxHp > 0
      ? creatureMaxHp
      : max(
          1,
          max(1, stats['resilienza'] ?? 3) *
                  oculumHpMultiplierForGrade(
                    grade,
                    level: isV2 ? ownerLevel : level,
                  ) +
              (armored ? armoredHpBonus : 0),
        );
  int get experiencePerTurn =>
      isV2 ? oculumPawnV2ExperiencePerTurn : oculumPawnExperiencePerTurn;
  int get statPointsPerLevel => oculumPawnStatPointsPerLevel;
  String get displayName => armored
      ? oculumArmoredPawnName(posteaType == 'pawn')
      : posteaType == 'pawn'
      ? 'Pawn Postea'
      : posteaType == 'healer'
      ? 'Curatore vivente'
      : posteaType == 'core'
      ? 'Costrutto del Core autoriparabile'
      : isSummoningSlime
      ? 'Slime dell’Emblema'
      : isV2
      ? 'Pawn V2'
      : 'Pawn';
  int get baseDefense =>
      ((stats['volonta']! + stats['materia']!) ~/ 2) + level + grade * 6;
  int get defense =>
      isSummoningSlime ? 0 : max(0, baseDefense + creatureDefenseBonus);

  void syncOwnerProgress({
    required int level,
    required int grade,
    required Map<String, int> ownerStats,
  }) {
    if (!isV2) return;
    final nextLevel = max(ownerLevel, level);
    final nextGrade = max(ownerGrade, grade);
    final gainedOwnerLevels = nextLevel - ownerLevel;
    final gainedGrades = nextGrade - ownerGrade;
    if (gainedOwnerLevels > 0 || gainedGrades > 0) {
      unspentStatPoints +=
          (gainedOwnerLevels + gainedGrades) * oculumPawnStatPointsPerLevel;
    }
    ownerLevel = nextLevel;
    ownerGrade = nextGrade;
    this.grade = max(this.grade, nextGrade);
    for (final key in baseStats.keys) {
      baseStats[key] = max(0, ownerStats[key] ?? 0) ~/ 2;
      stats[key] = baseStats[key]! + allocatedStats[key]!;
    }
    hp = hp.clamp(0, maxHp);
  }

  int gainTurnExperience(String difficulty) {
    final threshold = oculumPawnExperienceForLevel(difficulty);
    experience += experiencePerTurn;
    var gainedLevels = 0;
    while (experience >= threshold) {
      experience -= threshold;
      level++;
      unspentStatPoints += statPointsPerLevel;
      gainedLevels++;
    }
    return gainedLevels;
  }

  bool allocateStatPoints(Map<String, int> allocation) {
    const keys = <String>{'resilienza', 'volonta', 'materia', 'oculum'};
    if (allocation.keys.any((key) => !keys.contains(key)) ||
        allocation.values.any((value) => value < 0)) {
      return false;
    }
    final spent = allocation.values.fold<int>(0, (sum, value) => sum + value);
    if (spent <= 0 || spent > unspentStatPoints) return false;
    final resilience = allocation['resilienza'] ?? 0;
    final maximumBefore = maxHp;
    stats.updateAll((key, value) => value + (allocation[key] ?? 0));
    allocatedStats.updateAll((key, value) => value + (allocation[key] ?? 0));
    unspentStatPoints -= spent;
    if (creatureSheetTag.isNotEmpty && creatureMaxHp > 0) {
      creatureMaxHp +=
          resilience *
          oculumHpMultiplierForGrade(grade, level: isV2 ? ownerLevel : level);
    }
    if (resilience > 0 && alive) {
      final maximumAfter = maxHp;
      final growth = max(0, maximumAfter - maximumBefore);
      // Preserve wounds; an already permitted excess keeps the same surplus.
      hp = hp > maximumBefore ? hp + growth : min(maximumAfter, hp + growth);
    }
    return true;
  }

  /// Returns HP damage still reaching the protected target. This amount has
  /// already passed the target's defense and shields. Apply the Pawn's own
  /// defense once, followed by its shield and HP.
  int intercept(int damage) {
    final incoming = max(0, damage);
    if (!alive || pendingRegistration || incoming == 0) return incoming;
    final shieldBefore = shield;
    final afterDefense = max(0, incoming - defense);
    final absorbedShield = min(shield, afterDefense);
    shield -= absorbedShield;
    var remaining = afterDefense - absorbedShield;
    if (savingShield && shieldBefore > 0 && shield == 0) {
      savingShield = false;
      return 0;
    }
    final absorbedTemporaryHp = min(armoredTemporaryHp, remaining);
    armoredTemporaryHp -= absorbedTemporaryHp;
    armoredOlderTemporaryHp = max(
      0,
      armoredOlderTemporaryHp - absorbedTemporaryHp,
    );
    remaining -= absorbedTemporaryHp;
    final absorbedHp = min(hp, remaining);
    hp -= absorbedHp;
    remaining -= absorbedHp;
    return posteaType == 'pawn' ? 0 : remaining;
  }

  void _recoverArmoredTurn() {
    if (hp < maxHp) {
      hp = min(maxHp, hp + oculumArmoredPawnHealing);
    } else {
      armoredTemporaryHp += oculumArmoredPawnTemporaryHp;
    }
  }

  bool restArmoredTemporaryHp({required bool longRest}) {
    if (!armored || armoredTemporaryHp == 0) return false;
    armoredTemporaryHp = longRest
        ? 0
        : armoredTemporaryHp - armoredOlderTemporaryHp;
    armoredOlderTemporaryHp = armoredTemporaryHp;
    return true;
  }

  bool advanceTo(int nextTurn, {String difficulty = 'normale'}) {
    if (nextTurn <= turn || !alive || pendingRegistration) return false;
    if (posteaType.isNotEmpty) {
      while (turn < nextTurn) {
        if (posteaType == 'pawn') {
          final wasFull = hp >= maxHp;
          stats['resilienza'] = stats['resilienza']! + 3;
          posteaTemporaryResilience += 3;
          if (armored) {
            if (wasFull) hp = maxHp;
            _recoverArmoredTurn();
          }
        }
        turn++;
      }
      return true;
    }
    if (isSummoningSlime) {
      turn = nextTurn;
      final duration = readIntValue(summoningEmblem['turns']);
      if (duration > 0 && turn >= duration) hp = 0;
      return true;
    }
    while (turn < nextTurn) {
      gainTurnExperience(difficulty);
      if (armored) {
        _recoverArmoredTurn();
      } else if (hp < maxHp) {
        hp = min(maxHp, hp + 10);
      } else {
        shield += 5;
        if (shield >= 20) savingShield = true;
      }
      turn++;
    }
    return true;
  }

  void finishPosteaFight(String encounterId, {required bool won}) {
    if (posteaType.isEmpty ||
        encounterId.isEmpty ||
        posteaCompletedFightIds.contains(encounterId)) {
      return;
    }
    posteaCompletedFightIds = [...posteaCompletedFightIds, encounterId];
    posteaLastFight = encounterId;
    if (posteaType == 'pawn') {
      stats['resilienza'] = max(
        0,
        stats['resilienza']! - posteaTemporaryResilience,
      );
      posteaTemporaryResilience = 0;
      if (!alive && won) {
        stats.updateAll((key, value) => value + 1);
        baseStats.updateAll((key, value) => value + 1);
        hp = maxHp;
      }
      hp = min(hp, maxHp);
    }
    turn = 0;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'ownerTag': ownerTag,
    if (creatureSheetTag.isNotEmpty) 'creatureSheetTag': creatureSheetTag,
    if (creatureSheetTag.isNotEmpty) 'creatureMaxHp': creatureMaxHp,
    if (creatureSheetTag.isNotEmpty)
      'creatureDefenseBonus': creatureDefenseBonus,
    'hp': hp,
    'shield': shield,
    'savingShield': savingShield,
    'turn': turn,
    'level': level,
    'experience': experience,
    'unspentStatPoints': unspentStatPoints,
    'isV2': isV2,
    if (armored) 'armored': true,
    if (armored) 'armoredHpBonus': armoredHpBonus,
    if (armored) 'armoredTemporaryHp': armoredTemporaryHp,
    if (armored) 'armoredOlderTemporaryHp': armoredOlderTemporaryHp,
    'posteaType': posteaType,
    'posteaMedicine': posteaMedicine,
    'posteaTemporaryResilience': posteaTemporaryResilience,
    'posteaCompletedFightIds': posteaCompletedFightIds,
    'posteaLastFight': posteaLastFight,
    'grade': grade,
    'ownerLevel': ownerLevel,
    'ownerGrade': ownerGrade,
    'stats': Map<String, int>.from(stats),
    'baseStats': Map<String, int>.from(baseStats),
    'allocatedStats': Map<String, int>.from(allocatedStats),
    'targets': targets.toList(),
    'pendingRegistration': pendingRegistration,
    'conscious': conscious,
    if (isSummoningSlime) 'summoningEmblem': Map.of(summoningEmblem),
  };
  factory OculumPawnGuardian.fromJson(
    Map<String, dynamic> data,
  ) => OculumPawnGuardian(
    id: '${data['id'] ?? ''}',
    ownerTag: '${data['ownerTag'] ?? ''}',
    creatureSheetTag: '${data['creatureSheetTag'] ?? ''}',
    creatureMaxHp: readIntValue(data['creatureMaxHp']),
    creatureDefenseBonus: readIntValue(data['creatureDefenseBonus']),
    hp: readIntValue(data['hp'], fallback: 30),
    shield: readIntValue(data['shield']),
    savingShield: readBoolValue(data['savingShield']),
    turn: readIntValue(data['turn']),
    level: readIntValue(data['level']),
    experience: readIntValue(data['experience']),
    unspentStatPoints: readIntValue(data['unspentStatPoints']),
    isV2: readBoolValue(data['isV2']),
    armored: readBoolValue(data['armored']),
    armoredHpBonus: readIntValue(data['armoredHpBonus']),
    armoredTemporaryHp: readIntValue(data['armoredTemporaryHp']),
    armoredOlderTemporaryHp: readIntValue(data['armoredOlderTemporaryHp']),
    posteaType: '${data['posteaType'] ?? ''}',
    posteaCompletedFightIds: (data['posteaCompletedFightIds'] as List? ?? [])
        .map((v) => '$v')
        .toList(),
    posteaMedicine: readIntValue(data['posteaMedicine']),
    posteaTemporaryResilience: readIntValue(data['posteaTemporaryResilience']),
    posteaLastFight: '${data['posteaLastFight'] ?? ''}',
    grade: readIntValue(data['grade']),
    ownerLevel: readIntValue(data['ownerLevel']),
    ownerGrade: readIntValue(data['ownerGrade']),
    stats: data['stats'] is Map
        ? oculumPawnStats(
            (data['stats'] as Map).map(
              (key, value) => MapEntry('$key', readIntValue(value)),
            ),
          )
        : null,
    pendingRegistration: readBoolValue(data['pendingRegistration']),
    conscious: readBoolValue(data['conscious']),
    summoningEmblem: data['summoningEmblem'] is Map
        ? Map<String, dynamic>.from(data['summoningEmblem'] as Map)
        : null,
    baseStats: data['baseStats'] is Map
        ? (data['baseStats'] as Map).map(
            (key, value) => MapEntry('$key', readIntValue(value)),
          )
        : null,
    allocatedStats: data['allocatedStats'] is Map
        ? (data['allocatedStats'] as Map).map(
            (key, value) => MapEntry('$key', readIntValue(value)),
          )
        : null,
    targets: (data['targets'] is List ? data['targets'] as List : const [])
        .whereType<String>()
        .where((tag) => tag.isNotEmpty)
        .toSet()
        .toList(),
  );
}

extension _OculumPawnRuntime on _OculumHomePageState {
  bool pawnControlledBy(OculumPawnGuardian pawn, String tag) =>
      pawn.ownerTag == tag ||
      (pawn.creatureSheetTag.isNotEmpty && pawn.creatureSheetTag == tag);
  void registerPawnCreature(String ownerTag) {
    final tag = pawnSenderTag;
    if (pawnGuardians.any((pawn) => pawn.creatureSheetTag == tag)) return;
    final pawn = OculumPawnGuardian(
      id: 'pawn_creature_${DateTime.now().microsecondsSinceEpoch}',
      ownerTag: ownerTag,
      creatureSheetTag: tag,
      creatureMaxHp: maxHp(),
      hp: hpCorrenti(),
      shield: leggiNumero(scudoController),
      savingShield: scudoSalvataggioAttivo,
      level: leggiNumero(livelloController),
      grade: leggiNumero(gradoController),
      stats: {
        'resilienza': resilienzaBase(),
        'volonta': volontaBase(),
        'materia': materiaBase(),
        'oculum': oculumBase(),
      },
      pendingRegistration: pawnRemoteAuthority,
    );
    pawnGuardians.add(pawn);
    pawn.creatureDefenseBonus = difesa() - pawn.baseDefense;
    aggiungiLog(
      'Pawn creatura collegato alla scheda $tag. Seleziona le schede da proteggere nel pannello Pawn · Guardiani.',
    );
    if (pawn.pendingRegistration) {
      unawaited(
        sendPawnMessage('pawn_command', {
          'action': 'create',
          'pawnId': pawn.id,
          'targets': pawn.targets,
          'pawnData': pawn.toJson(),
        }),
      );
    } else {
      sendPawnSnapshot();
    }
    notifyActiveSheetSummaryChanged();
  }

  void syncPawnCreatureFromCurrentSheet() {
    if (schedePersonaggio.isEmpty) return;
    for (final pawn in pawnGuardians.where(
      (p) =>
          p.creatureSheetTag.isNotEmpty && p.creatureSheetTag != pawnSenderTag,
    )) {
      final index = List.generate(
        schedePersonaggio.length,
        (i) => i,
      ).where((i) => sheetTagAt(i) == pawn.creatureSheetTag).firstOrNull;
      if (index == null) continue;
      final sheet = schedePersonaggio[index];
      final resilience = readIntValue(
        sheet['resilienza'],
        fallback: pawn.stats['resilienza']!,
      );
      if (pawn.creatureMaxHp > 0) {
        pawn.creatureMaxHp = max(
          1,
          pawn.creatureMaxHp +
              (resilience - pawn.stats['resilienza']!) *
                  oculumHpMultiplierForGrade(
                    pawn.grade,
                    level: pawn.isV2 ? pawn.ownerLevel : pawn.level,
                  ),
        );
      }
      for (final key in pawn.stats.keys.toList()) {
        pawn.stats[key] = readIntValue(sheet[key], fallback: pawn.stats[key]!);
      }
      pawn.hp = readIntValue(
        sheet['currentHp'],
        fallback: pawn.hp,
      ).clamp(0, pawn.maxHp);
      pawn.shield = max(0, readIntValue(sheet['scudo'], fallback: pawn.shield));
      pawn.savingShield = readBoolValue(sheet['scudoSalvataggioAttivo']);
      pawn.level = readIntValue(sheet['livello'], fallback: pawn.level);
      pawn.grade = readIntValue(sheet['grado'], fallback: pawn.grade);
      claimBrokenPawnCore(pawn);
    }
    for (final pawn in pawnGuardians.where(
      (p) => p.creatureSheetTag == pawnSenderTag,
    )) {
      pawn.creatureMaxHp = maxHp();
      pawn.hp = hpCorrenti().clamp(0, pawn.maxHp);
      pawn.shield = max(0, leggiNumero(scudoController));
      pawn.savingShield = scudoSalvataggioAttivo;
      pawn.level = leggiNumero(livelloController);
      pawn.grade = leggiNumero(gradoController);
      pawn.stats.addAll({
        'resilienza': resilienzaBase(),
        'volonta': volontaBase(),
        'materia': materiaBase(),
        'oculum': oculumBase(),
      });
      pawn.creatureDefenseBonus = difesa() - pawn.baseDefense;
      claimBrokenPawnCore(pawn);
    }
  }

  void syncPawnCreatureToSheet(OculumPawnGuardian pawn) {
    if (pawn.creatureSheetTag.isEmpty) return;
    final index = List.generate(
      schedePersonaggio.length,
      (i) => i,
    ).where((i) => sheetTagAt(i) == pawn.creatureSheetTag).firstOrNull;
    if (index == null) return;
    final sheet = schedePersonaggio[index];
    sheet['currentHp'] = '${pawn.hp}';
    sheet['scudo'] = '${pawn.shield}';
    sheet['scudoSalvataggioAttivo'] = pawn.savingShield;
    sheet['livello'] = '${pawn.level}';
    sheet['grado'] = '${pawn.grade}';
    for (final entry in pawn.stats.entries) {
      final previous = readIntValue(sheet[entry.key]);
      final currentKey = switch (entry.key) {
        'resilienza' => 'currentResilienza',
        'volonta' => 'currentVolonta',
        'materia' => 'currentMateria',
        _ => 'currentOculum',
      };
      final current = readIntValue(sheet[currentKey]);
      sheet[entry.key] = '${entry.value}';
      sheet[currentKey] = '${max(0, current + entry.value - previous)}';
    }
    if (index == schedaCorrente) {
      currentHpController.text = '${pawn.hp}';
      scudoController.text = '${pawn.shield}';
      scudoSalvataggioAttivo = pawn.savingShield;
      livelloController.text = '${pawn.level}';
      gradoController.text = '${pawn.grade}';
      for (final (key, base, current) in [
        ('resilienza', resilienzaController, currentResilienzaController),
        ('volonta', volontaController, currentVolontaController),
        ('materia', materiaController, currentMateriaController),
      ]) {
        final delta = pawn.stats[key]! - leggiNumero(base);
        base.text = '${pawn.stats[key]}';
        current.text = '${max(0, leggiNumero(current) + delta)}';
      }
      final oculumDelta = pawn.stats['oculum']! - oculumBase();
      oculumController.text = '${pawn.stats['oculum']}';
      currentOculumController.text = '${max(0, currentOculum() + oculumDelta)}';
      invalidateDerivedDataCaches();
      pawn.creatureDefenseBonus = difesa() - pawn.baseDefense;
    }
  }

  bool get pawnRemoteAuthority =>
      realtimeService?.isConnected == true && !realtimeIsMasterRole;
  String get pawnSenderTag => sheetTagAt(schedaCorrente);
  String get pawnSenderRole => realtimeIsMasterRole
      ? 'master'
      : realtimeIsCoMasterRole
      ? 'coMaster'
      : 'player';

  void loadPawnCampaignState(Map<String, dynamic> data) {
    for (final timer in pawnDamageRetryTimers.values) {
      timer.cancel();
    }
    pawnDamageRetryTimers.clear();
    for (final waiter in pawnDamageWaiters.values) {
      // Restoration replaces the pending map even when its ID is unchanged.
      // Resume the old call without applying anything to the new sheet.
      if (!waiter.isCompleted) waiter.complete(0);
    }
    pawnDamageWaiters.clear();
    pawnGuardians
      ..clear()
      ..addAll(
        (data['pawnGuardians'] is List
                ? data['pawnGuardians'] as List
                : const [])
            .whereType<Map>()
            .map(
              (raw) =>
                  OculumPawnGuardian.fromJson(Map<String, dynamic>.from(raw)),
            ),
      );
    pawnDamageReceipts.clear();
    if (data['pawnDamageReceipts'] is Map) {
      for (final entry in (data['pawnDamageReceipts'] as Map).entries) {
        if (entry.value is Map) {
          pawnDamageReceipts['${entry.key}'] = Map<String, dynamic>.from(
            entry.value,
          );
        }
      }
    }
    pawnPendingDamage = data['pawnPendingDamage'] is Map
        ? Map<String, dynamic>.from(data['pawnPendingDamage'])
        : {};
  }

  Map<String, int> pawnOwnerStats(String ownerTag) {
    final index = schedePersonaggio.indexWhere(
      (sheet) =>
          '${sheet['sheetTag'] ?? sheet['id'] ?? ''}' == ownerTag ||
          sheetTagAt(schedePersonaggio.indexOf(sheet)) == ownerTag,
    );
    if (index < 0) {
      return {
        'resilienza': resilienzaBase(),
        'volonta': volontaBase(),
        'materia': materiaBase(),
        'oculum': oculumBase(),
      };
    }
    final sheet = schedePersonaggio[index];
    final active = ownerTag == pawnSenderTag && index == schedaCorrente;
    return {
      'resilienza': max(
        0,
        active ? resilienzaBase() : readIntValue(sheet['resilienza']),
      ),
      'volonta': max(
        0,
        active ? volontaBase() : readIntValue(sheet['volonta']),
      ),
      'materia': max(
        0,
        active ? materiaBase() : readIntValue(sheet['materia']),
      ),
      'oculum': max(0, active ? oculumBase() : readIntValue(sheet['oculum'])),
    };
  }

  int pawnOwnerValue(String ownerTag, String key, int currentValue) {
    if (ownerTag == pawnSenderTag) {
      return switch (key) {
        'livello' => leggiNumero(livelloController),
        'grado' => leggiNumero(gradoController),
        'resilienza' => resilienzaBase(),
        'volonta' => volontaBase(),
        'materia' => materiaBase(),
        'oculum' => oculumBase(),
        _ => currentValue,
      };
    }
    final index = schedePersonaggio.indexWhere(
      (sheet) =>
          '${sheet['sheetTag'] ?? sheet['id'] ?? ''}' == ownerTag ||
          sheetTagAt(schedePersonaggio.indexOf(sheet)) == ownerTag,
    );
    if (index < 0) return 0;
    final sheet = schedePersonaggio[index];
    return switch (key) {
      'livello' => readIntValue(sheet['livello'] ?? sheet['level']),
      'grado' => readIntValue(sheet['grado'] ?? sheet['grade']),
      'resilienza' => readIntValue(sheet['resilienza']),
      'volonta' => readIntValue(sheet['volonta']),
      'materia' => readIntValue(sheet['materia']),
      'oculum' => readIntValue(sheet['oculum']),
      _ => currentValue,
    };
  }

  Map<String, dynamic> pawnEnvelope(Map<String, dynamic> payload) => {
    ...payload,
    'campaignId': activeCampaignId,
    'senderTag': pawnSenderTag,
    'senderRole': pawnSenderRole,
  };

  Future<void> sendPawnMessage(
    String event,
    Map<String, dynamic> payload,
  ) async {
    final service = realtimeService;
    if (service?.isConnected != true) return;
    try {
      await service!.sendPawnEvent(event, pawnEnvelope(payload));
    } catch (error) {
      debugPrint('Invio Pawn in attesa: $error');
    }
  }

  void sendPawnSnapshot() {
    if (realtimeIsMasterRole) {
      unawaited(
        sendPawnMessage('pawn_snapshot', {
          'pawns': pawnGuardians
              .where((pawn) => !pawn.pendingRegistration)
              .map((pawn) => pawn.toJson())
              .toList(),
        }),
      );
    }
  }

  void restArmoredPawns(Iterable<String> ownerTags, {required bool longRest}) {
    final owners = ownerTags.map(normalizeOculumFriendTag).toSet();
    var changed = false;
    for (final pawn in pawnGuardians) {
      if (pawn.pendingRegistration ||
          !owners.contains(normalizeOculumFriendTag(pawn.ownerTag))) {
        continue;
      }
      if (!pawn.restArmoredTemporaryHp(longRest: longRest)) continue;
      changed = true;
      updatePawnInitiativeToken(pawn);
    }
    if (!changed) return;
    notifyActiveSheetSummaryChanged();
    programmaSalvataggio();
    sendPawnSnapshot();
  }

  void syncPawnPresence() {
    scheduleWingEscapeFallDrain();
    scheduleOculiathDamageDrain();
    if (realtimeIsMasterRole) {
      sendPawnSnapshot();
      return;
    }
    for (final pawn in pawnGuardians.where(
      (pawn) =>
          pawn.pendingRegistration && pawnControlledBy(pawn, pawnSenderTag),
    )) {
      unawaited(
        sendPawnMessage('pawn_command', {
          'action': 'create',
          'pawnId': pawn.id,
          'targets': pawn.targets,
          'pawnData': pawn.toJson(),
        }),
      );
    }
    if (pawnPendingDamage.isNotEmpty) retryPawnDamage(pawnPendingDamage);
    unawaited(sendPawnMessage('pawn_command', {'action': 'snapshot'}));
  }

  Future<void> activatePawnItem(InventoryItem item) async {
    if (!inventario.contains(item) || item.quantita <= 0) return;
    final posteaType = '${item.craftData['posteaCompanion'] ?? ''}';
    final armored =
        item.craftData['pawnArmored'] == true &&
        (posteaType.isEmpty || posteaType == 'pawn');
    final armoredStartingHp = posteaType == 'pawn' ? 150 : 100;
    final armoredStats = posteaType == 'pawn'
        ? {'resilienza': 20, 'volonta': 20, 'materia': 32, 'oculum': 0}
        : {'resilienza': 10, 'volonta': 7, 'materia': 13, 'oculum': 0};
    final isV2 = !armored && item.craftData['pawnV2'] == true;
    final recoveryLevel = max(0, readIntValue(item.craftData['recoveryLevel']));
    final recoveryGrade = oculumGradeForLevel(recoveryLevel);
    final recoveryAllocation = oculumPawnProportionalStatAllocation(
      (recoveryLevel + recoveryGrade) * oculumPawnStatPointsPerLevel,
    );
    final recoveryStats = {
      for (final entry in oculumPawnStats(null).entries)
        entry.key: entry.value + (recoveryAllocation[entry.key] ?? 0),
    };
    final ownerLevel = pawnOwnerValue(
      pawnSenderTag,
      'livello',
      leggiNumero(livelloController),
    );
    final ownerGrade = pawnOwnerValue(
      pawnSenderTag,
      'grado',
      leggiNumero(gradoController),
    );
    final ownerStats = pawnOwnerStats(pawnSenderTag);
    final inherited = <String, int>{
      for (final entry in ownerStats.entries) entry.key: entry.value ~/ 2,
    };
    final pawn = OculumPawnGuardian(
      id: 'pawn_${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(1000000)}',
      ownerTag: pawnSenderTag,
      armored: armored,
      armoredHpBonus: armored
          ? armoredStartingHp -
                armoredStats['resilienza']! *
                    oculumHpMultiplierForGrade(
                      recoveryGrade,
                      level: recoveryLevel,
                    )
          : 0,
      posteaType: posteaType,
      posteaMedicine: readIntValue(item.craftData['medicine']),
      targets: posteaType == 'pawn' ? [pawnSenderTag] : null,
      hp: armored
          ? armoredStartingHp
          : posteaType == 'pawn' || posteaType == 'healer'
          ? 100
          : isV2
          ? max(1, inherited['resilienza'] ?? 0) *
                oculumHpMultiplierForGrade(ownerGrade, level: ownerLevel)
          : recoveryLevel > 0
          ? recoveryStats['resilienza']! *
                oculumHpMultiplierForGrade(recoveryGrade, level: recoveryLevel)
          : 30,
      level: recoveryLevel,
      conscious: item.craftData['conscious'] == true,
      isV2: isV2,
      grade: isV2 ? ownerGrade : recoveryGrade,
      ownerLevel: isV2 ? ownerLevel : 0,
      ownerGrade: isV2 ? ownerGrade : 0,
      stats: armored
          ? armoredStats
          : posteaType == 'pawn'
          ? {'resilienza': 10, 'volonta': 15, 'materia': 25, 'oculum': 0}
          : isV2
          ? inherited
          : recoveryLevel > 0
          ? recoveryStats
          : null,
      baseStats: isV2 ? inherited : null,
      allocatedStats: !armored && recoveryLevel > 0 ? recoveryAllocation : null,
      unspentStatPoints: isV2
          ? (ownerLevel + ownerGrade) * oculumPawnStatPointsPerLevel
          : 0,
      pendingRegistration: pawnRemoteAuthority,
    );
    setState(() {
      item.quantita--;
      if (item.quantita == 0) inventario.remove(item);
      pawnGuardians.add(pawn);
      risultato =
          '${pawn.displayName} attivato: ${pawn.hp} HP, livello ${pawn.level}${isV2 ? ' · grado ${pawn.grade} · statistiche pari alla metà della scheda proprietaria' : ''}${pawn.conscious ? ' · coscienza originale conservata' : ''}. Seleziona le schede da proteggere.';
      aggiungiLog(risultato);
    });
    notifyActiveSheetSummaryChanged();
    programmaSalvataggio();
    if (pawn.pendingRegistration) {
      unawaited(
        sendPawnMessage('pawn_command', {
          'action': 'create',
          'pawnId': pawn.id,
          'targets': pawn.targets,
          'pawnData': pawn.toJson(),
        }),
      );
    } else {
      sendPawnSnapshot();
    }
    if (masterInitiativeTokens.any(
      (token) => publicInitiativeSourceTag(token) == pawn.ownerTag,
    )) {
      addPawnToInitiative(pawn);
    }
    if (posteaType.isEmpty) await choosePawnTargets(pawn);
  }

  Future<void> choosePawnTargets(OculumPawnGuardian pawn) async {
    final choices = <String, String>{};
    for (var i = 0; i < schedePersonaggio.length; i++) {
      choices[sheetTagAt(i)] =
          '${schedePersonaggio[i]['nome'] ?? 'Scheda ${i + 1}'} (locale)';
    }
    for (final user in realtimeUsers) {
      if ('${user['campaignId']}' != activeCampaignId) continue;
      final tag = '${user['activeSheetTag'] ?? ''}';
      if (tag.isNotEmpty) {
        choices[tag] =
            '${user['activeSheetName'] ?? user['playerName'] ?? tag} (online)';
      }
    }
    for (final tag in pawn.targets) {
      choices.putIfAbsent(tag, () => '$tag (salvato)');
    }
    choices.remove(pawn.creatureSheetTag);
    if (pawn.isSummoningSlime) {
      final allowed = validSummoningSlimeTargets(
        pawn,
        choices.keys,
        limit: false,
      );
      choices.removeWhere((tag, _) => !allowed.contains(tag));
    }
    final selected = pawn.targets.toSet();
    final result = await showDialog<List<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, refresh) => AlertDialog(
          title: Text('Schede protette da ${pawn.displayName}'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final choice in choices.entries)
                    CheckboxListTile(
                      value: selected.contains(choice.key),
                      title: Text(choice.value),
                      onChanged: (value) => refresh(() {
                        if (value == true &&
                            selected.length < pawn.maximumTargets) {
                          selected.add(choice.key);
                        } else {
                          selected.remove(choice.key);
                        }
                      }),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, selected.toList()),
              child: const Text('Proteggi'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    if (pawnRemoteAuthority) {
      unawaited(
        sendPawnMessage('pawn_command', {
          'action': 'targets',
          'pawnId': pawn.id,
          'targets': result,
        }),
      );
      if (pawn.pendingRegistration) pawn.targets = result;
    } else {
      setState(() => pawn.targets = result);
      sendPawnSnapshot();
    }
    notifyActiveSheetSummaryChanged();
    programmaSalvataggio();
  }

  void updatePawnInitiativeToken(OculumPawnGuardian pawn) {
    syncPawnCreatureToSheet(pawn);
    for (final token in masterInitiativeTokens.where(
      (token) => token['pawnId'] == pawn.id,
    )) {
      token['hp'] = pawn.hp;
      token['maxHp'] = pawn.maxHp;
      token['resilienza'] = pawn.stats['resilienza'];
      token['volonta'] = pawn.stats['volonta'];
      token['materia'] = pawn.stats['materia'];
      token['oculum'] = pawn.stats['oculum'];
      token['level'] = pawn.level;
      token['grade'] = pawn.grade;
      token['reportedTurn'] = pawn.turn;
      token['status'] = pawn.alive ? 'ready' : 'dead';
      token['dead'] = !pawn.alive;
    }
  }

  void addPawnToInitiative(
    OculumPawnGuardian pawn, {
    bool rollInitiative = true,
  }) {
    if (pawnRemoteAuthority) {
      if (pawnControlledBy(pawn, pawnSenderTag) || realtimeIsCoMasterRole) {
        unawaited(
          sendPawnMessage('pawn_command', {
            'action': 'initiative',
            'pawnId': pawn.id,
          }),
        );
      }
      return;
    }
    final encounter = '${pawn.summoningEmblem['encounterId'] ?? ''}';
    if (pawn.isSummoningSlime && encounter != selectedMasterInitiativeGroupId) {
      if (!masterInitiativeGroups.any((group) => group['id'] == encounter)) {
        return;
      }
      final previous = selectedMasterInitiativeGroupId;
      selectMasterInitiativeGroup(encounter);
      try {
        addPawnToInitiative(pawn, rollInitiative: rollInitiative);
      } finally {
        selectMasterInitiativeGroup(previous);
      }
      return;
    }
    if (masterInitiativeTokens.any((token) => token['pawnId'] == pawn.id)) {
      return;
    }
    final existing = pawn.creatureSheetTag.isEmpty
        ? null
        : masterInitiativeTokens
              .where((token) => token['sheetTag'] == pawn.creatureSheetTag)
              .firstOrNull;
    if (existing != null) {
      existing['pawnId'] = pawn.id;
      existing['role'] = 'pawn';
      updatePawnInitiativeToken(pawn);
      notifyActiveSheetSummaryChanged();
      programmaSalvataggio();
      sendRealtimeInitiativeSnapshotIfPublished();
      return;
    }
    final baseInitiative = oculumHiddenEyeDerivedBonusFor(
      level: pawn.level,
      id: 'iniziativa',
      resilienza: pawn.stats['resilienza']!,
      volonta: pawn.stats['volonta']!,
      materia: pawn.stats['materia']!,
      oculum: pawn.stats['oculum']!,
      karma: 0,
    );
    final natural = rollInitiative ? tiraD20(countsAsCooldownRoll: false) : 0;
    final initiative = !rollInitiative
        ? baseInitiative
        : rollTotalWithCritical(
            natural,
            20,
            [baseInitiative],
            level: pawn.level,
            grade: pawn.grade,
          );
    setState(
      () => masterInitiativeTokens.add({
        'id': pawn.id,
        'sheetTag': pawn.creatureSheetTag.isNotEmpty
            ? pawn.creatureSheetTag
            : pawn.id,
        'pawnId': pawn.id,
        'name': pawn.displayName,
        'role': 'pawn',
        if (pawn.posteaType == 'pawn') 'posteaFirstRoundReactionOnly': true,
        'hp': pawn.hp,
        'maxHp': pawn.maxHp,
        'volonta': pawn.stats['volonta'],
        'materia': pawn.stats['materia'],
        'oculum': pawn.stats['oculum'],
        'resilienza': pawn.stats['resilienza'],
        'level': pawn.level,
        'grade': pawn.grade,
        'initiativeTotal': initiative,
        'initiativeRoll': natural,
        'initiativeBase': baseInitiative,
        'reportedTurn': pawn.turn,
        'status': pawn.alive ? 'ready' : 'dead',
        'dead': !pawn.alive,
      }),
    );
    programmaSalvataggio();
    notifyActiveSheetSummaryChanged();
    sendRealtimeInitiativeSnapshotIfPublished();
  }

  Future<void> advancePawnTurn(String id, int turn) async {
    syncPawnCreatureFromCurrentSheet();
    final pawn = pawnGuardians.where((pawn) => pawn.id == id).firstOrNull;
    if (pawn == null) return;
    if (pawnRemoteAuthority) {
      if ((pawnControlledBy(pawn, pawnSenderTag) || realtimeIsCoMasterRole) &&
          pawn.alive) {
        unawaited(
          sendPawnMessage('pawn_command', {
            'action': 'advance',
            'pawnId': pawn.id,
            'turn': turn,
          }),
        );
      }
      return;
    }
    if (turn <= pawn.turn) return;
    final pointsBefore = pawn.unspentStatPoints;
    final gradeBefore = pawn.grade;
    if (pawn.isV2) {
      pawn.syncOwnerProgress(
        level: pawnOwnerValue(pawn.ownerTag, 'livello', 0),
        grade: pawnOwnerValue(pawn.ownerTag, 'grado', 0),
        ownerStats: pawnOwnerStats(pawn.ownerTag),
      );
    }
    final previousLevel = pawn.level;
    final threshold = oculumPawnExperienceForLevel(
      normalizedCampaignDifficulty(),
    );
    if (!pawn.advanceTo(turn, difficulty: normalizedCampaignDifficulty())) {
      return;
    }
    healPosteaOwner(pawn);
    updatePawnInitiativeToken(pawn);
    aggiungiLog(
      '${pawn.displayName}: turno ${pawn.turn}, ${pawn.hp}/${pawn.maxHp} HP, ${pawn.shield} Scudo. EXP ${pawn.experience}/$threshold, livello ${pawn.level}, grado ${pawn.grade}${pawn.level > previousLevel || pawn.grade > gradeBefore || pawn.unspentStatPoints > pointsBefore ? ', ${pawn.unspentStatPoints} punti statistica disponibili' : ''}${pawn.savingShield ? ', Scudo di Salvataggio pronto' : ''}.',
    );
    notifyActiveSheetSummaryChanged();
    programmaSalvataggio();
    sendPawnSnapshot();
    if (pawn.level > previousLevel ||
        pawn.grade > gradeBefore ||
        pawn.unspentStatPoints > pointsBefore) {
      await showPawnStatAllocationIfNeeded(pawn);
    }
  }

  Future<void> showPawnStatAllocationIfNeeded(OculumPawnGuardian pawn) async {
    if (pawn.unspentStatPoints <= 0 || !mounted) return;
    final controllers = <String, TextEditingController>{
      for (final stat in const ['resilienza', 'volonta', 'materia', 'oculum'])
        stat: TextEditingController(text: '0'),
    };
    try {
      final allocation = await oculumShowDialogUntilClosed<Map<String, int>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            '${pawn.displayName} · Lv ${pawn.level} · Gr ${pawn.grade}: assegna punti',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Punti disponibili: ${pawn.unspentStatPoints}'),
              const Text(
                'Profilo Pawn base: 3 Resilienza : 3 Volontà : 5 Materia : 0 Oculum.',
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () {
                    final suggested = oculumPawnProportionalStatAllocation(
                      pawn.unspentStatPoints,
                    );
                    for (final entry in suggested.entries) {
                      controllers[entry.key]!.text = '${entry.value}';
                    }
                  },
                  icon: const Icon(Icons.balance),
                  label: const Text('Usa proporzione Pawn base'),
                ),
              ),
              for (final entry in controllers.entries)
                TextField(
                  controller: entry.value,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: switch (entry.key) {
                      'resilienza' => 'Resilienza',
                      'volonta' => 'Volontà',
                      'materia' => 'Materia',
                      _ => 'Oculum',
                    },
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Dopo'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                controllers.map(
                  (key, controller) => MapEntry(
                    key,
                    max(0, int.tryParse(controller.text.trim()) ?? 0),
                  ),
                ),
              ),
              child: const Text('Assegna'),
            ),
          ],
        ),
      );
      if (allocation == null || !mounted) return;
      if (pawnRemoteAuthority) {
        if (!pawnControlledBy(pawn, pawnSenderTag) && !realtimeIsCoMasterRole) {
          return;
        }
        final requested = allocation.values.fold<int>(
          0,
          (sum, value) => sum + value,
        );
        if (allocation.values.any((value) => value < 0) ||
            requested <= 0 ||
            requested > pawn.unspentStatPoints) {
          risultato =
              'Punti Pawn non assegnati: distribuisci al massimo ${pawn.unspentStatPoints} punti disponibili.';
          notifyDiceResultChanged();
          return;
        }
        unawaited(
          sendPawnMessage('pawn_command', {
            'action': 'allocate',
            'pawnId': pawn.id,
            'allocation': allocation,
          }),
        );
        return;
      }
      if (!pawn.allocateStatPoints(allocation)) {
        risultato =
            'Punti Pawn non assegnati: distribuisci al massimo ${pawn.unspentStatPoints} punti disponibili.';
        notifyDiceResultChanged();
        return;
      }
      updatePawnInitiativeToken(pawn);
      aggiungiLog(
        'Pawn livello ${pawn.level}: statistiche ${pawn.stats.entries.map((entry) => '${entry.key} ${entry.value}').join(', ')}; ${pawn.unspentStatPoints} punti restanti.',
      );
      programmaSalvataggio();
      sendPawnSnapshot();
      notifyActiveSheetSummaryChanged();
    } finally {
      for (final controller in controllers.values) {
        controller.dispose();
      }
    }
  }

  int redirectPawnHpDamage(String tag, int damage) {
    syncPawnCreatureFromCurrentSheet();
    var remaining = max(0, damage);
    for (final pawn in pawnGuardians.where(
      (pawn) =>
          pawn.alive &&
          !pawn.pendingRegistration &&
          pawn.creatureSheetTag != tag &&
          (!pawn.isSummoningSlime ||
              oculumSummoningSlimeApplies(
                pawn,
                tag,
                onlineCombatEncounterId,
              )) &&
          pawn.targets.contains(tag) &&
          pawn.posteaType != 'healer',
    )) {
      if (remaining == 0) break;
      final before = remaining;
      final hpBefore = pawn.hp;
      final shieldBefore = pawn.shield;
      final temporaryHpBefore = pawn.armoredTemporaryHp;
      final savingShieldBefore = pawn.savingShield;
      final absorbedDefense = min(before, pawn.defense);
      remaining = pawn.intercept(remaining);
      claimBrokenPawnCore(pawn);
      updatePawnInitiativeToken(pawn);
      aggiungiLog(
        '${pawn.displayName} intercetta al posto di $tag ${before - remaining} danni destinati alla Vita: la sua Difesa assorbe $absorbedDefense danni; perde ${hpBefore - pawn.hp} HP ($hpBefore → ${pawn.hp}/${pawn.maxHp}) e ${shieldBefore - pawn.shield} Scudo ($shieldBefore → ${pawn.shield}).${savingShieldBefore && !pawn.savingShield ? " Scudo di Salvataggio consumato: la Vita è protetta dal colpo che esaurisce lo Scudo." : ""}',
      );
      if (temporaryHpBefore > pawn.armoredTemporaryHp) {
        aggiungiLog(
          '${pawn.displayName}: −${temporaryHpBefore - pawn.armoredTemporaryHp} Vita temporanea.',
        );
      }
    }
    if (remaining != damage) {
      invalidateDerivedDataCaches();
      notifyActiveSheetSummaryChanged();
      programmaSalvataggio();
      sendPawnSnapshot();
    }
    return remaining;
  }

  bool pawnProtects(String tag) => pawnGuardians.any(
    (pawn) =>
        pawn.alive &&
        !pawn.pendingRegistration &&
        pawn.creatureSheetTag != tag &&
        (!pawn.isSummoningSlime ||
            oculumSummoningSlimeApplies(pawn, tag, onlineCombatEncounterId)) &&
        pawn.targets.contains(tag) &&
        pawn.posteaType != 'healer',
  );

  bool _pawnDamageFightIsCurrent(Map<String, dynamic> request) {
    final raw = request['combatFightContext'] ?? request['_victimFight'];
    if (raw is! Map) return true; // Manual damage and older persisted requests.
    final context = Map<String, dynamic>.from(raw);
    final original = onlineCombatRequests['${context['id'] ?? ''}'];
    return _onlineCombatFightIsCurrent(context) &&
        (original == null || _onlineCombatFightIsCurrent(original));
  }

  void _discardStalePawnDamage(Map<String, dynamic> request) {
    if (!identical(request, pawnPendingDamage)) return;
    final id = '${request['requestId']}';
    final waiter = pawnDamageWaiters[id];
    if (waiter != null && !waiter.isCompleted) waiter.complete(0);
    _finishPawnDamage(request);
  }

  void _finishPawnDamage(Map<String, dynamic> request) {
    if (!identical(request, pawnPendingDamage)) return;
    final id = '${request['requestId']}';
    pawnDamageRetryTimers.remove(id)?.cancel();
    pawnDamageWaiters.remove(id);
    final next = (request['_following'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    pawnPendingDamage = next.isEmpty ? {} : next.removeAt(0);
    if (!mounted) return;
    if (pawnPendingDamage.isNotEmpty) {
      final queued = pawnPendingDamage;
      if (next.isNotEmpty) queued['_following'] = next;
      // The next hit may be a second condition ticking on this same turn.
      // Wait for this HP remainder to be applied before persisting its successor.
      scheduleMicrotask(() async {
        if (!mounted || !identical(pawnPendingDamage, queued)) return;
        await forzaSalvataggioImmediato(soloLocale: true);
        if (mounted && identical(pawnPendingDamage, queued)) {
          retryPawnDamage(queued);
        }
      });
    }
    notifyActiveSheetSummaryChanged();
    programmaSalvataggio();
    scheduleWingEscapeFallDrain();
    scheduleOculiathDamageDrain();
  }

  Map<String, dynamic> _pawnFightContext(Map raw) => {
    for (final key in const [
      'id',
      'encounterId',
      'sourceTag',
      'targetTag',
      'sourceFightInstance',
      'targetFightInstance',
    ])
      if (raw.containsKey(key)) key: raw[key],
  };

  // The guest may reconnect before the Master restores initiative. An
  // absent roster is not evidence that the fight was restarted.
  bool _pawnWaitingForBoard(Map<String, dynamic> request) =>
      (request['combatFightContext'] is Map ||
          request['_victimFight'] is Map) &&
      realtimeEncounterSnapshots.isEmpty &&
      realtimeVisibleInitiativeSnapshot['tokens'] is! List;

  void retryPawnDamage(Map<String, dynamic> request) {
    final id = '${request['requestId']}';
    if (!identical(pawnPendingDamage, request) ||
        '${request['campaignId']}' != activeCampaignId) {
      return;
    }
    void send() {
      if (!mounted || !identical(pawnPendingDamage, request)) {
        pawnDamageRetryTimers.remove(id)?.cancel();
        return;
      }
      if (!pawnRemoteAuthority ||
          _pawnWaitingForBoard(request) ||
          pawnSenderTag != request['sheetTag'] ||
          pawnDamageWaiters[id]?.isCompleted == true) {
        return;
      }
      if (!_pawnDamageFightIsCurrent(request)) {
        _discardStalePawnDamage(request);
        return;
      }
      // Local intent, queued ticks and packet IDs never leave the victim.
      unawaited(
        sendPawnMessage('pawn_intercept_request', {
          'requestId': id,
          'sheetTag': request['sheetTag'],
          'amount': request['amount'],
          if (request['combatFightContext'] case final Map context)
            'combatFightContext': _pawnFightContext(context),
        }),
      );
    }

    pawnDamageRetryTimers.putIfAbsent(
      id,
      () => Timer.periodic(const Duration(seconds: 3), (_) => send()),
    );
    send();
  }

  Future<int?> requestPawnHpInterception(
    int amount, {
    required OculumHitIntent intent,
    String? packetId,
    Map<String, dynamic>? combatFightContext,
  }) async {
    final id =
        'pawn_hit_${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(1000000)}';
    final tag = pawnSenderTag;
    final victimFight = combatFightContext == null && currentCombatIsActive()
        ? (onlineCombatTokens()
              .where((t) => combatTokenMatchesSheet(t, tag))
              .firstOrNull?['fightInstanceId'])
        : null;
    final pending = <String, dynamic>{
      'requestId': id,
      'campaignId': activeCampaignId,
      'sheetTag': tag,
      'amount': amount,
      _delayedIntentKey: intent.delayedFlags,
      '_victimLevel': ?intent.victimLevel,
      '_packet':
          combatFightContext?['attackGroupId'] ??
          combatFightContext?['id'] ??
          packetId ??
          id,
      if (combatFightContext != null)
        'combatFightContext': _pawnFightContext(combatFightContext),
      if (victimFight is String && victimFight.isNotEmpty)
        '_victimFight': {
          'encounterId': onlineCombatEncounterId,
          'targetTag': tag,
          'targetFightInstance': victimFight,
        },
    };
    if (pawnPendingDamage.isNotEmpty) {
      // Conditions tick synchronously. Do not overwrite another hit's proof.
      pawnPendingDamage['_following'] = [
        ...(pawnPendingDamage['_following'] as List? ?? const []),
        pending,
      ];
      programmaSalvataggio();
      return null;
    }
    final waiter = Completer<int>();
    pawnDamageWaiters[id] = waiter;
    pawnPendingDamage = pending;
    await forzaSalvataggioImmediato(soloLocale: true);
    if (!mounted || !identical(pending, pawnPendingDamage)) return null;
    retryPawnDamage(pending);
    notifyActiveSheetSummaryChanged();
    aggiungiLog(
      'Danno alla Vita in attesa del Master: $amount HP, protezione Pawn da risolvere.',
    );
    final remaining = await waiter.future.timeout(
      const Duration(seconds: 12),
      onTimeout: () {
        pawnDamageWaiters.remove(id);
        return -1;
      },
    );
    if (!mounted || !identical(pending, pawnPendingDamage)) return null;
    if (remaining < 0) {
      risultato =
          'Il Master non ha ancora confermato il danno. La richiesta resta in attesa e verrà applicata alla risposta.';
      notifyDiceResultChanged();
      return null;
    }
    if (!_pawnDamageFightIsCurrent(pending)) {
      _discardStalePawnDamage(pending);
      return null;
    }
    if (tag != pawnSenderTag || !controlsOnlineCombatSheet(tag)) {
      _recoverPawnDamage(pending, remaining);
      return null;
    }
    _finishPawnDamage(pending);
    return remaining;
  }

  OculumHitIntent _pawnDamageIntent(
    Map<String, dynamic> pending,
    Map? original,
  ) {
    // Older saves only retained the fight ID. Recover a matching attack
    // declaration, not a preference on either sheet that may have changed.
    final context = pending['combatFightContext'];
    if (pending[_delayedIntentKey] is! Map &&
        context is Map &&
        context['targetTag'] == pending['sheetTag'] &&
        context['sourceTag'] != pending['sheetTag']) {
      final match =
          original != null &&
          original['targetTag'] == context['targetTag'] &&
          original['sourceTag'] == context['sourceTag'] &&
          original['encounterId'] == context['encounterId'] &&
          (original['campaignId'] == null ||
              original['campaignId'] == activeCampaignId);
      return _delayedDamageIntent({
        _delayedIntentKey: {
          _nonLethalAttackKey: false,
          if (match) ...original else ..._pawnFightContext(context),
        },
      });
    }
    final intent = _delayedDamageIntent(pending);
    final level = pending['_victimLevel'];
    if (level is! int || !intent.accidentPossible) return intent;
    return OculumHitIntent(
      monsterId: intent.monsterId,
      attackerLevel: intent.attackerLevel,
      victimLevel: level,
      nonLethal: intent.nonLethal,
      friendly: intent.friendly,
      training: intent.training,
    );
  }

  void _recoverPawnDamage(Map<String, dynamic> pending, int remaining) {
    final tag = '${pending['sheetTag']}';
    final id = '${pending['requestId']}';
    pawnDamageWaiters.remove(id);
    if (!controlsOnlineCombatSheet(tag)) return;
    if (remaining > 0) {
      final context = pending['combatFightContext'];
      final original = context is Map
          ? onlineCombatRequests['${context['id']}']
          : null;
      final other = tag != pawnSenderTag;
      final review = sheetRollReview;
      final requests = other ? Map.of(onlineCombatRequests) : null;
      if (other) sheetRollReview = null;
      try {
        faunaForOwnedSheet(tag, () {
          final before = hpCorrenti();
          if (before <= 0 || _ventusBodyProtectedNow) return;
          final intent = _pawnDamageIntent(pending, original);
          final after = max(0, before - remaining);
          if (after == 0 &&
              context is Map &&
              intent.accidentPossible &&
              hasSafeHpParserCommand()) {
            currentHpController.text = '1';
            consumeOneShotParserCommand('safehp');
            return;
          }
          currentHpController.text = '$after';
          _resolveDirectLifeLoss(
            before,
            intent,
            packetId:
                '${pending['_packet'] ?? original?['attackGroupId'] ?? original?['id'] ?? id}',
          );
        });
      } finally {
        if (requests != null) {
          sheetRollReview = review;
          onlineCombatRequests
            ..clear()
            ..addAll(requests);
        }
      }
    }
    _finishPawnDamage(pending);
  }

  bool validPawnSender(
    Map<String, dynamic> payload, {
    bool masterOnly = false,
  }) =>
      '${payload['campaignId']}' == activeCampaignId &&
      (!masterOnly || payload['senderRole'] == 'master') &&
      realtimeUsers.any(
        (user) =>
            '${user['campaignId']}' == activeCampaignId &&
            '${user['activeSheetTag']}' == '${payload['senderTag']}' &&
            '${user['role']}'.toLowerCase() ==
                '${payload['senderRole']}'.toLowerCase(),
      );

  void receivePawnEvent(String event, Map<String, dynamic> payload) {
    if (!validPawnSender(
      payload,
      masterOnly: event == 'pawn_snapshot' || event == 'pawn_intercept_result',
    )) {
      return;
    }
    if (event == 'pawn_snapshot' &&
        !realtimeIsMasterRole &&
        payload['pawns'] is List) {
      final received = (payload['pawns'] as List)
          .whereType<Map>()
          .map(
            (raw) =>
                OculumPawnGuardian.fromJson(Map<String, dynamic>.from(raw)),
          )
          .toList();
      final pending = pawnGuardians
          .where(
            (pawn) =>
                pawn.pendingRegistration &&
                !received.any((other) => other.id == pawn.id),
          )
          .toList();
      setState(() {
        pawnGuardians
          ..clear()
          ..addAll(received)
          ..addAll(pending);
        invalidateDerivedDataCaches();
        for (final pawn in received) {
          syncPawnCreatureToSheet(pawn);
        }
        for (final pawn in received.where(
          (p) => p.ownerTag == pawnSenderTag && !p.alive,
        )) {
          claimBrokenPawnCore(pawn);
        }
      });
      notifyActiveSheetSummaryChanged();
      programmaSalvataggio();
    } else if (event == 'pawn_command' && realtimeIsMasterRole) {
      final sender = '${payload['senderTag']}';
      final id = '${payload['pawnId'] ?? ''}';
      final action = '${payload['action']}';
      final targets =
          (payload['targets'] is List ? payload['targets'] as List : const [])
              .whereType<String>()
              .toSet()
              .toList();
      final pawn = pawnGuardians.where((pawn) => pawn.id == id).firstOrNull;
      if (action == 'create' && id.startsWith('pawn_') && pawn == null) {
        final raw = payload['pawnData'] is Map
            ? Map<String, dynamic>.from(payload['pawnData'] as Map)
            : <String, dynamic>{};
        raw['id'] = id;
        raw['ownerTag'] = sender;
        // A player's request may link only its authenticated active sheet.
        // Staff permissions are validated by validPawnSender above.
        if (payload['senderRole'] != 'coMaster' &&
            '${raw['creatureSheetTag'] ?? ''}' != sender) {
          raw.remove('creatureSheetTag');
          raw.remove('creatureMaxHp');
          raw.remove('creatureDefenseBonus');
        }
        raw['targets'] = targets;
        raw['pendingRegistration'] = false;
        final created = OculumPawnGuardian.fromJson(raw);
        if (created.isSummoningSlime) {
          final approved = validSummoningSlimeTargets(created, created.targets);
          if (approved.isEmpty || approved.length != created.targets.length) {
            return;
          }
        }
        if (created.isV2) {
          created.level = 0;
          created.experience = 0;
          created.turn = 0;
          created.ownerLevel = 0;
          created.ownerGrade = 0;
          created.grade = 0;
          created.unspentStatPoints = 0;
          created.allocatedStats.updateAll((key, _) => 0);
          created.baseStats.updateAll((key, _) => 0);
          created.stats.updateAll((key, _) => created.allocatedStats[key] ?? 0);
          created.hp = 1;
          created.shield = 0;
          created.savingShield = false;
          created.syncOwnerProgress(
            level: pawnOwnerValue(sender, 'livello', 0),
            grade: pawnOwnerValue(sender, 'grado', 0),
            ownerStats: pawnOwnerStats(sender),
          );
          created.hp = created.maxHp;
        }
        pawnGuardians.add(created);
        if (masterInitiativeTokens.any(
          (token) => publicInitiativeSourceTag(token) == created.ownerTag,
        )) {
          addPawnToInitiative(created);
        }
      } else if (action == 'targets' &&
          pawn != null &&
          (pawnControlledBy(pawn, sender) ||
              payload['senderRole'] == 'coMaster')) {
        pawn.targets = pawn.isSummoningSlime
            ? validSummoningSlimeTargets(pawn, targets)
            : targets.take(pawn.maximumTargets).toList();
      } else if (action == 'allocate' &&
          pawn != null &&
          (pawnControlledBy(pawn, sender) ||
              payload['senderRole'] == 'coMaster') &&
          payload['allocation'] is Map) {
        final allocation = (payload['allocation'] as Map).map(
          (key, value) => MapEntry('$key', readIntValue(value)),
        );
        if (pawn.allocateStatPoints(allocation)) {
          updatePawnInitiativeToken(pawn);
        }
      } else if (action == 'advance' &&
          pawn != null &&
          (pawnControlledBy(pawn, sender) ||
              payload['senderRole'] == 'coMaster') &&
          pawn.alive) {
        if (pawn.isV2) {
          pawn.syncOwnerProgress(
            level: pawnOwnerValue(pawn.ownerTag, 'livello', 0),
            grade: pawnOwnerValue(pawn.ownerTag, 'grado', 0),
            ownerStats: pawnOwnerStats(pawn.ownerTag),
          );
        }
        final requestedTurn = readIntValue(payload['turn']);
        if (requestedTurn > pawn.turn) {
          pawn.advanceTo(
            requestedTurn,
            difficulty: normalizedCampaignDifficulty(),
          );
          healPosteaOwner(pawn);
          updatePawnInitiativeToken(pawn);
        }
      } else if (action == 'initiative' &&
          pawn != null &&
          (pawnControlledBy(pawn, sender) ||
              payload['senderRole'] == 'coMaster')) {
        addPawnToInitiative(pawn);
      }
      notifyActiveSheetSummaryChanged();
      programmaSalvataggio();
      sendPawnSnapshot();
    } else if (event == 'pawn_intercept_request' &&
        realtimeIsMasterRole &&
        payload['sheetTag'] == payload['senderTag']) {
      unawaited(answerPawnInterception(payload));
    } else if (event == 'pawn_intercept_result' &&
        pawnPendingDamage.isNotEmpty &&
        pawnPendingDamage['campaignId'] == activeCampaignId &&
        pawnPendingDamage['requestId'] == payload['requestId'] &&
        pawnPendingDamage['sheetTag'] == payload['sheetTag']) {
      if (!pawnRemoteAuthority || _pawnWaitingForBoard(pawnPendingDamage)) {
        return;
      }
      if (!_pawnDamageFightIsCurrent(pawnPendingDamage)) {
        _discardStalePawnDamage(pawnPendingDamage);
        return;
      }
      final id = '${payload['requestId']}';
      final amount = readIntValue(pawnPendingDamage['amount']);
      final remaining = int.tryParse('${payload['remaining']}');
      if (amount <= 0 ||
          remaining == null ||
          remaining < 0 ||
          remaining > amount ||
          payload['amount'] != null &&
              readIntValue(payload['amount']) != amount) {
        return;
      }
      pawnDamageRetryTimers.remove(id)?.cancel();
      final waiter = pawnDamageWaiters[id];
      if (waiter != null) {
        // Keep the completed waiter until its continuation takes the hit.
        // Another ACK in this frame is not a restart or timeout.
        if (!waiter.isCompleted) waiter.complete(remaining);
      } else {
        _recoverPawnDamage(pawnPendingDamage, remaining);
      }
    }
  }

  Future<void> answerPawnInterception(Map<String, dynamic> payload) async {
    final id = '${payload['requestId']}';
    final tag = '${payload['sheetTag']}';
    final amount = max(0, readIntValue(payload['amount']));
    if (id.isEmpty || amount == 0) {
      return;
    }
    if (!_pawnDamageFightIsCurrent(payload)) {
      await sendPawnMessage('pawn_intercept_result', {
        'requestId': id,
        'sheetTag': tag,
        'amount': amount,
        'remaining': 0,
      });
      return;
    }
    var receipt = pawnDamageReceipts[id];
    if (receipt != null &&
        (receipt['sheetTag'] != tag || receipt['amount'] != amount)) {
      return;
    }
    receipt ??= {
      'sheetTag': tag,
      'amount': amount,
      'remaining': redirectPawnHpDamage(tag, amount),
    };
    pawnDamageReceipts[id] = receipt;
    final service = realtimeService;
    final campaign = _campaignTransitionToken;
    await forzaSalvataggioImmediato(soloLocale: true);
    if (!mounted ||
        !realtimeIsMasterRole ||
        !identical(campaign, _campaignTransitionToken) ||
        !identical(service, realtimeService) ||
        !identical(receipt, pawnDamageReceipts[id])) {
      return;
    }
    await sendPawnMessage('pawn_intercept_result', {
      'requestId': id,
      'sheetTag': tag,
      'amount': amount,
      'remaining': receipt['remaining'],
    });
  }

  Widget pawnGuardiansPanel() => ValueListenableBuilder<int>(
    valueListenable: activeSheetSummaryRevision,
    builder: (_, revision, child) =>
        pawnGuardians.isEmpty && pawnPendingDamage.isEmpty
        ? const SizedBox.shrink()
        : gothicPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                sectionTitle('Pawn · Guardiani'),
                if (pawnPendingDamage.isNotEmpty)
                  Text(
                    'Danno agli HP in attesa del Master. Richiesta salvata: viene ritentata senza duplicare il danno.',
                  ),
                for (final pawn in pawnGuardians)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${pawn.displayName} · Lv ${pawn.level} · Gr ${pawn.grade} · ${pawn.stats['resilienza']} Res · ${pawn.stats['volonta']} Vol · ${pawn.stats['materia']} Mat · ${pawn.stats['oculum']} Ocu\n${pawn.hp}/${pawn.maxHp} HP · ${pawn.shield} Scudo · ${pawn.defense} Difesa · EXP ${pawn.experience}/${oculumPawnExperienceForLevel(normalizedCampaignDifficulty())} · +${pawn.experiencePerTurn} EXP/turno · Turno ${pawn.turn}${pawn.isV2 ? ' · Proprietario Lv ${pawn.ownerLevel} / Gr ${pawn.ownerGrade}' : ''}${pawn.unspentStatPoints > 0 ? ' · ${pawn.unspentStatPoints} punti da assegnare' : ''}${pawn.savingShield ? ' · Scudo di Salvataggio' : ''}${pawn.pendingRegistration ? ' · Registrazione in attesa del Master' : ''}',
                        ),
                        if (pawn.isV2)
                          Text(
                            'Pawn V2: statistiche base pari alla metà della scheda proprietaria; ogni livello proprio, livello del proprietario e grado assegna 6 punti. Profilo guida 3:3:5:0.',
                          ),
                        if (pawn.armored)
                          Text(
                            '${pawn.armoredTemporaryHp} Vita temporanea · ogni turno: +$oculumArmoredPawnHealing Vita o +$oculumArmoredPawnTemporaryHp Vita temporanea a Vita piena.',
                          ),
                        Text(
                          '${pawn.targets.length} schede protette${pawn.alive ? '' : ' · Inattivo a 0 HP'}',
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            if (!pawnRemoteAuthority ||
                                haPermessiMaster ||
                                pawnControlledBy(pawn, pawnSenderTag))
                              OutlinedButton.icon(
                                onPressed: () => choosePawnTargets(pawn),
                                icon: const Icon(Icons.shield_outlined),
                                label: const Text('Scegli bersagli'),
                              ),
                            if (pawn.unspentStatPoints > 0 &&
                                (!pawnRemoteAuthority ||
                                    pawnControlledBy(pawn, pawnSenderTag) ||
                                    haPermessiMaster ||
                                    realtimeIsCoMasterRole))
                              OutlinedButton.icon(
                                onPressed: () =>
                                    showPawnStatAllocationIfNeeded(pawn),
                                icon: const Icon(Icons.upgrade),
                                label: const Text('Assegna punti Pawn'),
                              ),
                            OutlinedButton(
                              onPressed:
                                  !pawn.alive ||
                                      (pawnRemoteAuthority &&
                                          !pawnControlledBy(
                                            pawn,
                                            pawnSenderTag,
                                          ) &&
                                          !haPermessiMaster &&
                                          !realtimeIsCoMasterRole)
                                  ? null
                                  : () =>
                                        advancePawnTurn(pawn.id, pawn.turn + 1),
                              child: Text('Termina turno ${pawn.displayName}'),
                            ),
                            if (!pawnRemoteAuthority ||
                                pawnControlledBy(pawn, pawnSenderTag) ||
                                haPermessiMaster ||
                                realtimeIsCoMasterRole)
                              OutlinedButton(
                                onPressed: () => addPawnToInitiative(pawn),
                                child: const Text('Aggiungi all’iniziativa'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
  );
}
