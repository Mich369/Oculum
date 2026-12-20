part of '../../main.dart';

/// Search in scene coordinates so a zoom change cannot shift a summon.
Offset? oculumFallenEyeMapPosition(
  OculumVttScene scene,
  Map<String, dynamic> owner,
  Map<String, dynamic> summon,
  List<Map<String, dynamic>> tokens,
) {
  final custom = scene.bundledMap == null ? scene.lastLocalBoardSize : null;
  final width = custom?.width ?? OculumVttBundledMap.referenceWidth;
  final height = custom?.height ??
      (scene.bundledMap == null ? width : width / OculumVttBundledMap.aspectRatio);
  Offset point(Map t) => Offset(
    _oculumVttDouble(t['x'], .5).clamp(0, 1),
    _oculumVttDouble(t['y'], .5).clamp(0, 1),
  );
  double radius(Map t) => scene.tokenDiameterForViewport(t, width) / 2;
  final origin = point(owner);
  final r = radius(summon);
  if (r * 2 > min(width, height)) return null;
  final cell = scene.gridCellSizeForViewport(width);
  final step = max(r + radius(owner) + 2, cell);
  final occupied = [for (final t in tokens) (point(t), radius(t))];
  if (scene.snapToGrid && scene.gridType == 'hex') {
    final center = oculumVttSnapPoint(
      Offset(origin.dx * width, origin.dy * height),
      gridType: 'hex',
      cellSize: cell,
    );
    final spacing = sqrt(3) * cell / 2;
    // Enumerate complete axial rings. Oversized tokens may need a wider ring.
    final clearance = radius(owner) + r;
    final offset = (center - Offset(origin.dx * width, origin.dy * height)).distance;
    // At most spacing * ring from the snapped centre. Skip rings inside
    // the owner and enumerate only the six edges, even for giant tokens.
    final firstRing = max(1, ((clearance - offset) / spacing).ceil());
    final maxRing = max(2, (clearance / spacing).ceil() + 1);
    for (var ring = firstRing; ring <= maxRing; ring++) {
      for (var row = -ring; row <= ring; row++) {
        final start = max(-ring, -ring - row);
        final stop = min(ring, ring - row);
        final stride = row.abs() == ring ? 1 : stop - start;
        for (var column = start; column <= stop; column += stride) {
          final candidate = center + Offset(
            spacing * (column + row / 2),
            cell * .75 * row,
          );
          if (candidate.dx < r || candidate.dx > width - r ||
              candidate.dy < r || candidate.dy > height - r) {
            continue;
          }
          if (occupied.any((other) =>
              (candidate - Offset(other.$1.dx * width, other.$1.dy * height))
                  .distance < r + other.$2)) {
            continue;
          }
          final next = Offset(candidate.dx / width, candidate.dy / height);
          if (!oculumVttMovementBlocked(origin, next, scene.walls)) return next;
        }
      }
    }
    return null;
  }
  for (final ring in [1, 2]) {
    for (final direction in [0, 4, 2, 6, 1, 3, 5, 7]) {
      final angle = direction * pi / 4;
      final next =
          origin +
          Offset(
            ring * step * cos(angle) / width,
            ring * step * sin(angle) / height,
          );
      if (next.dx < r / width ||
          next.dx > 1 - r / width ||
          next.dy < r / height ||
          next.dy > 1 - r / height) {
        continue;
      }
      if (occupied.any((other) {
        final delta = next - other.$1;
        return Offset(delta.dx * width, delta.dy * height).distance <
            r + other.$2;
      })) {
        continue;
      }
      if (!oculumVttMovementBlocked(origin, next, scene.walls)) return next;
    }
  }
  return null;
}

// Extension methods intentionally invoke the owning State's scoped rebuild.
// ignore_for_file: invalid_use_of_protected_member

/// Regole centrali e serializzabili degli Occhi dei Caduti.  Sono top-level
/// per poter essere testate senza widget e non dipendono dalla UI.
const Map<String, Map<String, int>> oculumFallenEyeReforgeChances = {
  'facile': {'non_comune': 80, 'raro': 70, 'oculum': 45},
  'medio': {'non_comune': 80, 'raro': 60, 'oculum': 35},
  'difficile': {'non_comune': 70, 'raro': 45, 'oculum': 25},
  'oculum': {'non_comune': 60, 'raro': 35, 'oculum': 15},
};

/// Configurazione unica degli EXP flat assegnati da un evento di evocazione.
const Map<String, int> oculumFallenEyeSummonXp = {
  'facile': 150,
  'medio': 100,
  'difficile': 75,
  'oculum': 50,
};

/// Costo per evocare un Occhio aggiuntivo: la prima evocazione è gratuita;
/// dalla seconda la difficoltà più alta richiede una soglia di Oculum maggiore.
/// Se l'Oculum corrente è 0, si può pagare la stessa soglia in Volontà.
const Map<String, int> oculumFallenEyeSummonOculumCost = {
  'facile': 1,
  'medio': 2,
  'difficile': 3,
  'oculum': 4,
};

/// Dal secondo Occhio creato la manifestazione va tenuta con un tiro alto.
/// Dal terzo in poi ogni Occhio aggiuntivo pesa davvero sulla concentrazione;
/// gli insuccessi consecutivi fanno crescere ulteriormente la pressione.
const int oculumFallenEyeMaintenanceBaseDifficulty = 18;
const int oculumFallenEyeMaintenanceExtraEyeDifficulty = 3;
const int oculumFallenEyeMaintenanceFailureDifficulty = 2;

/// Un Occhio appena custodito può risvegliare un solo attributo raro. La
/// scelta è del giocatore dopo il tiro, non viene mai riassegnata ai riavvii.
const int oculumFallenEyeRareAttributeChancePercent = 26;
const int oculumFallenEyeRareDamageBonus = 50;
const int oculumFallenEyeRareDefenseBonus = 35;

bool oculumFallenEyeWinsRareAttributeRoll(int roll) =>
    roll >= 0 && roll < oculumFallenEyeRareAttributeChancePercent;

String oculumFallenEyeRareAttributeLabel(String value) => switch (value) {
  'danno' => 'Danno Aggiuntivo',
  'difesa' => 'Difesa Aggiuntiva',
  _ => '',
};

int oculumFallenEyeRareAttributeBonusFor(String value) => switch (value) {
  'danno' => oculumFallenEyeRareDamageBonus,
  'difesa' => oculumFallenEyeRareDefenseBonus,
  _ => 0,
};

bool oculumFallenEyeNeedsMaintenance(int ownerEyeCount) => ownerEyeCount >= 2;

String oculumFallenEyeSourceClass(Map<String, dynamic> source) {
  final type = '${source['tipoScheda'] ?? source['type'] ?? ''}'
      .trim()
      .toLowerCase();
  if (type.contains('mini') && type.contains('boss')) return 'Mini-Boss';
  if (type.contains('boss')) return 'Boss';
  return 'Mostro';
}

int oculumFallenEyeMaintenanceDifficulty({
  required int ownerEyeCount,
  required int failureStreak,
}) =>
    oculumFallenEyeMaintenanceBaseDifficulty +
    max(0, ownerEyeCount - 2) * oculumFallenEyeMaintenanceExtraEyeDifficulty +
    max(0, failureStreak) * oculumFallenEyeMaintenanceFailureDifficulty;

/// Il primo cedimento è un avvertimento; dal secondo, la pressione intacca il
/// Nucleo. Il danno cresce se la catena di fallimenti continua.
int oculumFallenEyeCoreIntegrityLossForFailure(int failureStreak) =>
    max(0, failureStreak - 1);

int oculumFallenEyeWillChecksDueForHpLoss({
  required int previousHp,
  required int currentHp,
}) => max(0, previousHp - currentHp) ~/ 10;

/// Al grado Oculum (Epico) il Reforge non prova più una nuova rarità: la
/// ricompensa del tentativo Quest si trasforma direttamente in questa EXP.
const int oculumFallenEyeEpicReforgeXp = 100;

/// Ogni fallimento avvicina l'Occhio al Reforge dello stadio che sta tentando.
/// Il bonus è deliberatamente per stadio: un successo azzera la serie prima di
/// poter affrontare la rarità seguente.
const int oculumFallenEyeReforgeFailureBonusPerAttempt = 10;

/// Il Drop del sottotratto Oculus crea un Occhio soltanto con un 20 naturale:
/// bonus e totale non possono attivare la ricompensa.
bool oculumFallenEyeDropCreatesOnNaturalTwenty({
  required String subtraitId,
  required int naturalRoll,
}) => subtraitId == 'drop' && naturalRoll == 20;

/// Una singola curva per i mostri: base leggibile, mini-boss e boss crescono
/// senza salti esponenziali. Il tratto Ombra aggiunge versatilità, non danni
/// infiniti; è ispirato al fantasy d'azione ma resta una regola Oculum.
int oculumMonsterScaledPower({
  required int level,
  required bool miniBoss,
  required bool boss,
  required int slot,
}) {
  final tier = boss
      ? 18
      : miniBoss
      ? 10
      : 4;
  return max(3, level * 2 + tier + slot * 3);
}

const List<String> oculumFallenEyeRarities = [
  'comune',
  'non_comune',
  'raro',
  'oculum',
];

String oculumFallenEyeNormalizedDifficulty(String value) {
  switch (value.trim().toLowerCase()) {
    case 'normale':
    case 'medio':
      return 'medio';
    case 'facile':
      return 'facile';
    case 'difficile':
      return 'difficile';
    case 'oculum':
      return 'oculum';
    default:
      return 'medio';
  }
}

String oculumFallenEyeRollRarity(Random random) {
  final roll = random.nextInt(100);
  if (roll < 60) return 'comune';
  if (roll < 85) return 'non_comune';
  if (roll < 95) return 'raro';
  return 'oculum';
}

int oculumFallenEyeArtLimit(String rarity) => switch (rarity) {
  'non_comune' => 1,
  'raro' => 2,
  'oculum' => 3,
  _ => 0,
};
bool oculumFallenEyeCanRegenerate(String rarity) => rarity != 'comune';

int oculumFallenEyeEffectiveArtLimit(
  Map<String, dynamic>? eye, [
  String fallbackRarity = 'comune',
]) {
  final data = eye?['sheetData'] as Map?;
  final nativeSource =
      '${eye?['sourceMonsterId'] ?? data?['monsterBookSourceId'] ?? ''}';
  return max(
    nativeSource.isNotEmpty ? 1 : 0,
    oculumFallenEyeArtLimit('${eye?['rarity'] ?? fallbackRarity}'),
  );
}

bool oculumFallenEyeCanLevel(String rarity) =>
    rarity == 'raro' || rarity == 'oculum';
bool oculumFallenEyeCanHaveTitles(String rarity) => rarity == 'oculum';
String? oculumFallenEyeNextRarity(String rarity) {
  final index = oculumFallenEyeRarities.indexOf(rarity);
  return index < 0 || index >= oculumFallenEyeRarities.length - 1
      ? null
      : oculumFallenEyeRarities[index + 1];
}

int oculumFallenEyeReforgeChance(String difficulty, String targetRarity) =>
    oculumFallenEyeReforgeChances[oculumFallenEyeNormalizedDifficulty(
      difficulty,
    )]?[targetRarity] ??
    0;
int oculumFallenEyeReforgeFailureBonus(int failureStreak) =>
    max(0, failureStreak) * oculumFallenEyeReforgeFailureBonusPerAttempt;
int oculumFallenEyeReforgeChanceWithFailures({
  required String difficulty,
  required String targetRarity,
  required int failureStreak,
}) => min(
  100,
  oculumFallenEyeReforgeChance(difficulty, targetRarity) +
      oculumFallenEyeReforgeFailureBonus(failureStreak),
);
int oculumFallenEyeSummonXpForDifficulty(String difficulty) =>
    oculumFallenEyeSummonXp[oculumFallenEyeNormalizedDifficulty(difficulty)] ??
    100;

int oculumFallenEyeSummonCostForDifficulty(String difficulty) =>
    oculumFallenEyeSummonOculumCost[oculumFallenEyeNormalizedDifficulty(
      difficulty,
    )] ??
    2;

/// La morte resta persistente fino a una Rinascita valida al Riposo Lungo.
bool oculumFallenEyeIsDead(Map<String, dynamic> eye) =>
    readBoolValue(eye['perdutoPerSempre']) ||
    (readIntValue(eye['deathWounds']) >= 3 &&
        readIntValue(eye['currentHp']) <= 0);

int oculumFallenEyeBond(Map<String, dynamic> eye) =>
    readIntValue(eye['bond']).clamp(0, 1000);

String oculumFallenEyeOriginalRarity(Map<String, dynamic> eye) {
  if (eye['originalRarity'] != null) return '${eye['originalRarity']}';
  final history = eye['reforgeHistory'] as List? ?? const [];
  for (final entry in history) {
    if (entry is Map && entry['from'] != null) return '${entry['from']}';
  }
  return '${eye['rarity'] ?? 'comune'}';
}

bool oculumFallenEyeAwakened(Map<String, dynamic> eye) =>
    oculumFallenEyeOriginalRarity(eye) == 'oculum' &&
    oculumFallenEyeBond(eye) == 1000;

int oculumFallenEyeRebirthsAvailable(Map<String, dynamic> eye) => max(
  0,
  min(3, oculumFallenEyeBond(eye) ~/ 300) - readIntValue(eye['rebirthsUsed']),
);

bool oculumFallenEyeNaturalAwakening(String rarity, int roll) =>
    rarity == 'oculum' && roll == 0;

void oculumFallenEyeGrantSummonBond(Map<String, dynamic> eye) {
  if (oculumFallenEyeIsDead(eye)) return;
  eye.putIfAbsent('originalRarity', () => oculumFallenEyeOriginalRarity(eye));
  final data = eye['sheetData'] as Map? ?? const {};
  eye['bond'] = min(
    1000,
    oculumFallenEyeBond(eye) + 10 + max(0, readIntValue(data['livello'])),
  );
  eye['awakened'] = oculumFallenEyeAwakened(eye);
}

String oculumFallenEyeLifeStatus(Map<String, dynamic> eye) {
  final awakened = oculumFallenEyeAwakened(eye);
  if (!oculumFallenEyeIsDead(eye)) {
    return '${awakened ? 'RISVEGLIATO • ' : ''}${readBoolValue(eye['active']) ? 'EVOCATO' : 'DISEVOCATO'}';
  }
  return '${awakened ? 'RISVEGLIATO\n' : ''}MORTO — ${awakened || oculumFallenEyeRebirthsAvailable(eye) > 0 ? 'RINASCITA AL PROSSIMO RIPOSO LUNGO' : 'NESSUNA RINASCITA DISPONIBILE'}';
}

/// Only this owner-rest transition clears death. The persisted event prevents
/// replay even if another death occurs before an old event is delivered again.
bool oculumFallenEyeRebirthOnOwnerRest(
  Map<String, dynamic> eye, {
  required String ownerSheetId,
  required String restEventId,
  required int maximumHp,
}) {
  if (ownerSheetId.isEmpty ||
      restEventId.isEmpty ||
      eye['ownerSheetId'] != ownerSheetId ||
      eye['lastRebirthRestId'] == restEventId ||
      (eye['processedRebirthRestIds'] as List? ?? const []).contains(
        restEventId,
      ) ||
      !oculumFallenEyeIsDead(eye)) {
    return false;
  }
  final awakened = oculumFallenEyeAwakened(eye);
  if (!awakened && oculumFallenEyeRebirthsAvailable(eye) == 0) return false;
  if (!awakened) eye['rebirthsUsed'] = readIntValue(eye['rebirthsUsed']) + 1;
  eye['lastRebirthRestId'] = restEventId;
  eye['processedRebirthRestIds'] = [
    ...eye['processedRebirthRestIds'] as List? ?? const [],
    restEventId,
  ];
  eye['perdutoPerSempre'] = false;
  eye['perdutoIl'] = '';
  eye['deathWounds'] = 0;
  eye['active'] = false;
  eye['currentHp'] = max(1, (max(1, maximumHp) * .1).ceil());
  final data = Map<String, dynamic>.from(eye['sheetData'] as Map? ?? const {});
  data['currentHp'] = '${eye['currentHp']}';
  data['feriteMorte'] = 0;
  data['personaggioCaduto'] = false;
  eye['sheetData'] = data;
  return true;
}

/// Il salvataggio conserva gli Occhi sia nel blocco attivo sia nello snapshot
/// della campagna. Le versioni precedenti potevano avere lo snapshot più
/// vecchio del blocco attivo: in fase di apertura un elenco vuoto non deve mai
/// cancellare un Occhio valido. La fusione è per ID e conserva anche i campi
/// sconosciuti di entrambi i lati; il blocco attivo vince soltanto sui campi
/// che possiede davvero, perché è la fotografia appena salvata della campagna
/// aperta.
List<Map<String, dynamic>> oculumFallenEyesMergeForCampaignLoad({
  required Object? campaignEyes,
  required Object? activeEyes,
}) {
  List<Map<String, dynamic>> asMaps(Object? value) => value is List
      ? value
            .whereType<Map>()
            .map((eye) => Map<String, dynamic>.from(eye))
            .toList()
      : <Map<String, dynamic>>[];

  final merged = <String, Map<String, dynamic>>{};
  var anonymous = 0;
  void addAll(Iterable<Map<String, dynamic>> eyes) {
    for (final eye in eyes) {
      final rawId = '${eye['id'] ?? ''}'.trim();
      final key = rawId.isEmpty ? '__legacy_${anonymous++}' : rawId;
      final previous = merged[key];
      merged[key] = previous == null
          ? eye
          : <String, dynamic>{...previous, ...eye};
    }
  }

  addAll(asMaps(campaignEyes));
  addAll(asMaps(activeEyes));
  return merged.values.toList(growable: false);
}

/// Una scheda libera può ospitare l'evocazione iniziale senza sovrascrivere
/// una scheda giocata, una copia online o la scheda del proprietario.
bool oculumFallenEyeIsBlankSummonSheet(Map<String, dynamic> sheet) {
  final name = '${sheet['nome'] ?? ''}'.trim();
  final type = '${sheet['tipoScheda'] ?? 'Personaggio'}'.trim();
  return (name.isEmpty || name == '???') &&
      type == 'Personaggio' &&
      readIntValue(sheet['livello']) == 0 &&
      !readBoolValue(sheet['occhioCaduto']) &&
      !readBoolValue(sheet['realtimeSharedSheet']);
}

int oculumFallenEyeRestIntegrityRecoveredValue({
  required int current,
  required int maximum,
  required bool longRest,
  String rarity = 'raro',
}) {
  final safeMaximum = max(1, maximum);
  final safeCurrent = current.clamp(0, safeMaximum).toInt();
  if (safeCurrent >= safeMaximum) return safeCurrent;
  var recovered = longRest ? safeMaximum : max(1, (safeMaximum * .25).ceil());
  // Non comune è il primo vero risveglio: recupera, ma a metà ritmo.
  if (rarity == 'non_comune') recovered = max(1, recovered ~/ 2);
  return min(safeMaximum, safeCurrent + recovered);
}

const List<String> oculumFallenEyeCommonStatKeys = [
  'resilienza',
  'volonta',
  'materia',
  'oculum',
];

int? oculumFallenEyeOwnerStatAllowance(String rarity) => switch (rarity) {
  'comune' => 3,
  'non_comune' => 6,
  'raro' => 9,
  _ => null,
};

const _fallenEyeStatFields = <String, (String, String)>{
  'resilienza': ('currentResilienza', 'derivedResilienzaTotal'),
  'volonta': ('currentVolonta', 'derivedVolontaTotal'),
  'materia': ('currentMateria', 'derivedMateriaTotal'),
  'oculum': ('currentOculum', 'derivedOculumTotal'),
};

Map<String, int> _oculumFallenEyeReadBaseStats(Map sheet) => {
  for (final stat in oculumFallenEyeCommonStatKeys)
    if (sheet.containsKey(stat)) stat: readIntValue(sheet[stat]),
};

int _oculumFallenEyeCommonStatMalus(Map eye, String stat) {
  if (eye['rarity'] != 'comune' || !readBoolValue(eye['commonMalusApplied'])) {
    return 0;
  }
  final effect = '${eye['commonMalusEffect'] ?? ''}'.split(':');
  return effect.length == 3 && effect.first == 'stat' && effect[1] == stat
      ? readIntValue(effect[2])
      : 0;
}

int _oculumFallenEyeRarityStatAdjustment(Map eye, String stat) {
  final bonuses = eye['oculumRarityStatBonuses'];
  if (eye['rarity'] == 'oculum' && bonuses is Map) {
    return readIntValue(bonuses[stat]);
  }
  return _oculumFallenEyeCommonStatMalus(eye, stat);
}

Map<String, int> _oculumFallenEyeUncappedBaseStats(Map eye, Map sheet) {
  final saved = eye['uncappedBaseStats'];
  if (saved is Map) return _oculumFallenEyeReadBaseStats(saved);
  // Legacy saves keep their own authored stats. Recover a known penalty only.
  return {
    for (final entry in _oculumFallenEyeReadBaseStats(sheet).entries)
      entry.key:
          entry.value - _oculumFallenEyeRarityStatAdjustment(eye, entry.key),
  };
}

/// Update only the effective body. The lossless source lives on the Eye
/// record, independently of the projected or shared character sheet.
bool oculumFallenEyeProjectOwnerStats(
  Map<String, dynamic> eye,
  Map<String, dynamic> sheet,
  Map<String, int>? ownerStats, {
  bool restoreUncapped = false,
  bool captureEdits = false,
}) {
  final allowance = oculumFallenEyeOwnerStatAllowance('${eye['rarity'] ?? ''}');
  if (!restoreUncapped && (allowance == null || ownerStats == null)) {
    if (allowance == null && captureEdits) {
      eye['uncappedBaseStats'] = {
        for (final entry in _oculumFallenEyeReadBaseStats(sheet).entries)
          entry.key:
              entry.value -
              _oculumFallenEyeRarityStatAdjustment(eye, entry.key),
      };
    }
    return false;
  }
  final previouslyProjected = eye['projectedBaseStats'];
  final uncapped = _oculumFallenEyeUncappedBaseStats(eye, sheet);
  final before = _oculumFallenEyeReadBaseStats(sheet);
  if (captureEdits && previouslyProjected is Map) {
    // Attribute a real sheet edit to the source without turning the previous
    // ceiling into the new source. Owner changes never enter this branch.
    for (final entry in before.entries) {
      if (!previouslyProjected.containsKey(entry.key)) continue;
      final delta = entry.value - readIntValue(previouslyProjected[entry.key]);
      if (delta == 0) continue;
      uncapped[entry.key] = max(
        0,
        (uncapped[entry.key] ?? entry.value) + delta,
      );
    }
  }
  if (uncapped.isEmpty) return false;
  eye['uncappedBaseStats'] = uncapped;
  final projected = <String, int>{};
  final oldResilience = readIntValue(
    sheet['derivedResilienzaTotal'],
    fallback: readIntValue(
      sheet['currentResilienza'],
      fallback: before['resilienza'] ?? 1,
    ),
  );
  var changed = false;
  for (final entry in uncapped.entries) {
    final stat = entry.key;
    final ownerStat = ownerStats?[stat];
    if (!restoreUncapped && ownerStat == null) {
      if (before[stat] != null) projected[stat] = before[stat]!;
      continue;
    }
    final capped = restoreUncapped
        ? entry.value
        : min(entry.value, max(0, ownerStat!) + allowance!);
    final effective = capped + _oculumFallenEyeRarityStatAdjustment(eye, stat);
    projected[stat] = effective;
    final previous = before[stat];
    if (previous == null || previous == effective) continue;
    changed = true;
    sheet[stat] = '$effective';
    final (currentKey, derivedKey) = _fallenEyeStatFields[stat]!;
    final current = readIntValue(sheet[currentKey], fallback: previous);
    final nextCurrent = max(0, current + effective - previous);
    sheet[currentKey] = '$nextCurrent';
    if (sheet.containsKey(derivedKey)) {
      sheet[derivedKey] =
          readIntValue(sheet[derivedKey]) + nextCurrent - current;
    }
    if (stat == 'oculum' && sheet.containsKey('maxOculum')) {
      sheet['maxOculum'] = max(
        0,
        readIntValue(sheet['maxOculum']) + effective - previous,
      );
    }
    if (stat == 'resilienza' && readIntValue(sheet['derivedMaxHp']) > 0) {
      final newResilience = readIntValue(
        sheet['derivedResilienzaTotal'],
        fallback: nextCurrent,
      );
      final multiplier = readIntValue(
        sheet['hpGradeMultiplier'],
        // Same legacy baseline used by oculumSheetHpMaximum. Its later
        // conversion still applies the current Grade and level multiplier.
        fallback: 10,
      );
      final monsterId = '${sheet['monsterBookSourceId'] ?? ''}';
      sheet['derivedMaxHp'] = max(
        1,
        readIntValue(sheet['derivedMaxHp']) +
            oculumOculiathHealthFromResilience(
              monsterId,
              max(1, newResilience) * multiplier,
            ) -
            oculumOculiathHealthFromResilience(
              monsterId,
              max(1, oldResilience) * multiplier,
            ),
      );
      sheet['hpGradeMultiplier'] = multiplier;
    }
  }
  if (restoreUncapped) {
    eye.remove('projectedBaseStats');
  } else {
    eye['projectedBaseStats'] = projected;
  }
  if (changed && sheet.containsKey('currentHp')) {
    sheet['currentHp'] =
        '${min(readIntValue(sheet['currentHp']), oculumSheetHpMaximum(sheet))}';
  }
  return changed;
}

/// Bonus granted only while an Eye of the Fallen is actually summoned.
/// Ties are resolved in the stable order used by the character sheet.
const List<String> oculumFallenEyeSummonStatKeys = [
  'resilienza',
  'volonta',
  'materia',
  'oculum',
];

Map<String, int> oculumFallenEyeSummonStatBonuses(Map<String, dynamic> sheet) {
  final ranked =
      oculumFallenEyeSummonStatKeys
          .asMap()
          .entries
          .map((entry) => MapEntry(entry.key, readIntValue(sheet[entry.value])))
          .toList()
        ..sort((a, b) => b.value.compareTo(a.value));
  final bonuses = <String, int>{};
  if (ranked.isNotEmpty) {
    bonuses[oculumFallenEyeSummonStatKeys[ranked[0].key]] = 3;
  }
  if (ranked.length > 1) {
    bonuses[oculumFallenEyeSummonStatKeys[ranked[1].key]] = 2;
  }
  return bonuses;
}

void oculumFallenEyeApplySummonStatBonuses(
  Map<String, dynamic> sheet,
  Map<String, int> bonuses, {
  int multiplier = 1,
}) {
  for (final entry in bonuses.entries) {
    sheet[entry.key] =
        (readIntValue(sheet[entry.key]) + entry.value * multiplier).toString();
  }
}

/// Gli Occhi Oculum hanno un solo risveglio percentuale, volutamente basso:
/// dal 3% al 7%. L'effetto è memorizzato per non riassegnarlo a ogni evocazione.
const List<String> oculumFallenEyeOculumBuffTargets = [
  'hp',
  'oculum',
  'stat:resilienza',
  'stat:volonta',
  'stat:materia',
];

String oculumFallenEyeOculumBuffEffectForRoll({
  required int targetRoll,
  required int percentageRoll,
}) =>
    '${oculumFallenEyeOculumBuffTargets[targetRoll % oculumFallenEyeOculumBuffTargets.length]}:${3 + percentageRoll.clamp(0, 4)}';

int oculumFallenEyePercentageIncrease(int value, int percentage) =>
    value <= 0 || percentage <= 0
    ? 0
    : max(1, (value * percentage / 100).ceil());

String oculumFallenEyeOculumBuffLabel(String effect) {
  final pieces = effect.split(':');
  if (pieces.length == 2) {
    final label = switch (pieces.first) {
      'hp' => 'Vita',
      'oculum' => 'Oculum',
      _ => '',
    };
    return label.isEmpty ? '' : '+${pieces[1]}% $label';
  }
  if (pieces.length == 3 && pieces.first == 'stat') {
    final label = switch (pieces[1]) {
      'resilienza' => 'Resilienza',
      'volonta' => 'Volontà',
      'materia' => 'Materia',
      _ => '',
    };
    return label.isEmpty ? '' : '+${pieces[2]}% $label';
  }
  return '';
}

/// Applies the saved Oculum-rarity percentage bonus to values actually used by
/// the summoned creature. It is intentionally one-shot and save-compatible.
void oculumFallenEyeApplyOculumBuff(Map<String, dynamic> sheet, String effect) {
  final pieces = effect.split(':');
  if (pieces.length == 2) {
    final percentage = readIntValue(pieces[1]);
    final fields = switch (pieces[0]) {
      'hp' => const ['currentHp', 'maxHp'],
      'oculum' => const ['oculum', 'currentOculum', 'maxOculum'],
      _ => const <String>[],
    };
    for (final field in fields) {
      if (!sheet.containsKey(field)) continue;
      final value = readIntValue(sheet[field]);
      sheet[field] =
          (value + oculumFallenEyePercentageIncrease(value, percentage))
              .toString();
    }
    return;
  }
  if (pieces.length == 3 &&
      pieces.first == 'stat' &&
      oculumFallenEyeCommonStatKeys.contains(pieces[1])) {
    final value = readIntValue(sheet[pieces[1]]);
    final percentage = readIntValue(pieces[2]);
    sheet[pieces[1]] =
        (value + oculumFallenEyePercentageIncrease(value, percentage))
            .toString();
  }
}

Map<String, int> _oculumFallenEyeOculumStatBonus(
  Map<String, int> base,
  Map<String, dynamic> sheet,
) => {
  for (final entry in base.entries)
    if (readIntValue(sheet[entry.key]) > entry.value)
      entry.key: readIntValue(sheet[entry.key]) - entry.value,
};

/// The stored effect, rather than its display label, is the authoritative
/// record. This makes a common Eye's penalty survive summon, save/load, and
/// Reforge without being applied twice.
String oculumFallenEyeCommonMalusEffectForRoll({
  required int malusRoll,
  required int statRoll,
}) {
  switch (malusRoll.clamp(0, 4)) {
    case 0:
      return 'cm:-2';
    case 1:
      return 'vc:-1';
    case 2:
      return 'cm:-1';
    case 3:
      return 'vc:-2';
    default:
      return 'stat:${oculumFallenEyeCommonStatKeys[statRoll % oculumFallenEyeCommonStatKeys.length]}:-1';
  }
}

String oculumFallenEyeCommonMalusLabel(String effect) {
  switch (effect) {
    case 'cm:-2':
      return '-2 CM';
    case 'cm:-1':
      return '-1 CM';
    case 'vc:-2':
      return '-2 VC';
    case 'vc:-1':
      return '-1 VC';
  }
  final pieces = effect.split(':');
  if (pieces.length == 3 && pieces.first == 'stat') {
    final label = switch (pieces[1]) {
      'resilienza' => 'Resilienza',
      'volonta' => 'Volontà',
      'materia' => 'Materia',
      'oculum' => 'Oculum',
      _ => 'statistica',
    };
    return '${pieces[2]} $label';
  }
  return '';
}

/// Applies (or reverts with [multiplier] = -1) a saved Common-Eye penalty to
/// the real sheet values used by combat calculations.
void oculumFallenEyeApplyCommonMalus(
  Map<String, dynamic> sheet,
  String effect, {
  int multiplier = 1,
}) {
  final pieces = effect.split(':');
  if (pieces.length == 2 && (pieces[0] == 'cm' || pieces[0] == 'vc')) {
    final field = pieces[0] == 'cm' ? 'cmRapido' : 'attaccoRapido';
    sheet[field] =
        (readIntValue(sheet[field]) + readIntValue(pieces[1]) * multiplier)
            .toString();
    return;
  }
  if (pieces.length == 3 &&
      pieces[0] == 'stat' &&
      oculumFallenEyeCommonStatKeys.contains(pieces[1])) {
    sheet[pieces[1]] =
        (readIntValue(sheet[pieces[1]]) + readIntValue(pieces[2]) * multiplier)
            .toString();
  }
}

Color oculumFallenEyeColor(String rarity) => switch (rarity) {
  'comune' => const Color(0xFF8EEA89),
  'non_comune' => const Color(0xFF27853B),
  'raro' => const Color(0xFFFF8A32),
  _ => const Color(0xFF9B63E8),
};

String oculumFallenEyeLabel(String rarity) => switch (rarity) {
  'non_comune' => 'Non Comune',
  'raro' => 'Raro',
  'oculum' => 'Oculum',
  _ => 'Comune',
};

dynamic oculumCopyJsonTree(dynamic value) {
  if (value is Map) {
    return value.map(
      (key, child) => MapEntry('$key', oculumCopyJsonTree(child)),
    );
  }
  if (value is List) return value.map(oculumCopyJsonTree).toList();
  // Strings, including original portraits, are immutable and can be shared.
  return value;
}

Map<String, dynamic> oculumFallenEyeInheritedSkill(Map skill) {
  final raw = Map<String, dynamic>.from(oculumCopyJsonTree(skill) as Map);
  if ((raw['forme'] as List? ?? const []).isNotEmpty ||
      (raw['forms'] as List? ?? const []).isNotEmpty) {
    return raw;
  }
  // ArtSkill and CharacterSkill have different JSON schemas. Passing an Art
  // directly to CharacterSkill.fromJson silently creates one empty form.
  if (!raw.containsKey('evo1') && !raw.containsKey('effettiPerLivello')) {
    return raw;
  }
  final adapted = oculumEquipmentAbilityFromArt(ArtSkill.fromJson(raw));
  return {
    ...raw,
    ...adapted.toJson(),
    if ('${raw['id'] ?? ''}'.isNotEmpty) 'id': raw['id'],
    'fallenEyeArtSkill': true,
  };
}

void oculumFallenEyeApplyInheritedPowers(Map<String, dynamic> eye) {
  final data = eye['sheetData'] as Map<String, dynamic>;
  final nativeMonster =
      '${eye['sourceMonsterId'] ?? data['monsterBookSourceId'] ?? ''}'
          .isNotEmpty;
  final limit = oculumFallenEyeEffectiveArtLimit(eye);
  final previousLimit = oculumFallenEyeArtLimit(
    '${data['fallenEyeRarity'] ?? 'comune'}',
  );
  final original = (eye['originalArts'] as List? ?? const [])
      .whereType<Map>()
      .toList();
  final existing = (data['arti'] as List? ?? const [])
      .whereType<Map>()
      .toList();
  final hasTechniques = existing.any(
    (art) => (art['skills'] as List? ?? const []).whereType<Map>().any(
      (skill) =>
          '${skill['evo1'] ?? ''}${skill['evo2'] ?? ''}${skill['evo3'] ?? ''}'
              .trim()
              .isNotEmpty,
    ),
  );
  if (!hasTechniques && original.isNotEmpty) {
    eye['artsBeforeInheritance'] ??= oculumCopyJsonTree(existing);
    final custom = existing.where(
      (art) => !RegExp(
        r'^(Prima Art|Seconda Art|Terza Art|Art [123])?$',
      ).hasMatch('${art['nome'] ?? ''}'),
    );
    data['arti'] = oculumCopyJsonTree([...original, ...custom]);
    for (final art in data['arti'] as List) {
      art['openAttiva'] = false;
      for (final skill in art['skills'] as List? ?? const []) {
        if (skill is Map) skill['livello'] = 0;
      }
    }
  }
  final arts = data['arti'] as List? ?? const [];
  for (var i = 0; i < arts.length; i++) {
    if (arts[i] is! Map) continue;
    final art = arts[i] as Map;
    if (i >= limit) {
      art['sbloccata'] = false;
    } else if (i >= previousLimit || !art.containsKey('sbloccata')) {
      art['sbloccata'] = true;
    }
    if (i >= limit) art['openAttiva'] = false;
  }
  eye['activeArts'] = arts.take(limit).map(oculumCopyJsonTree).toList();
  final known = <String, dynamic>{};
  String skillKey(Map skill) {
    final id = '${skill['id'] ?? ''}'.trim();
    if (id.isNotEmpty) return 'id:$id';
    final name = '${skill['nome'] ?? ''}'.trim();
    return name.isNotEmpty ? 'name:$name' : 'json:${jsonEncode(skill)}';
  }

  for (final skill in eye['originalSkills'] as List? ?? const []) {
    if (skill is Map) {
      final inherited = oculumFallenEyeInheritedSkill(skill);
      known[skillKey(inherited)] = inherited;
    }
  }
  for (final skill in data['skills'] as List? ?? const []) {
    if (skill is Map) {
      final inherited = oculumFallenEyeInheritedSkill(skill);
      known[skillKey(inherited)] = inherited;
    }
  }
  // Monster Book creatures define their real techniques inside the first
  // monster Art. Keep those same Skill objects in the sheet Skill list too,
  // so an Eye learns exactly the monster's opening techniques.
  for (final art in original) {
    for (final skill in (art['skills'] as List? ?? const [])) {
      if (skill is Map) {
        final inherited = oculumFallenEyeInheritedSkill(skill);
        known.putIfAbsent(skillKey(inherited), () => inherited);
      }
    }
  }
  eye['originalSkills'] = oculumCopyJsonTree(known.values.toList());
  final nativeSkillCount = nativeMonster && original.isNotEmpty
      ? (original.first['skills'] as List? ?? const []).length
      : 0;
  data['skills'] = oculumCopyJsonTree(
    known.values.take(max(limit, nativeSkillCount)).toList(),
  );
  data['fallenEyeRarity'] = eye['rarity'];
  eye['inheritedPowersVersion'] = 1;
}

extension _OculumFallenEyes on _OculumHomePageState {
  void _restoreFallenEyeMonsterPowers(Map<String, dynamic> eye) {
    final body = eye['sheetData'];
    if (body is Map && '${eye['sourceMonsterId'] ?? ''}'.isNotEmpty) {
      body['monsterBookSourceId'] ??= eye['sourceMonsterId'];
    }
    if (readIntValue(eye['inheritedPowersVersion']) >= 1) return;
    final sourceId = '${eye['sourceMonsterId'] ?? ''}';
    if (sourceId.isEmpty) return;
    final monster = monsterBookEntryById(sourceId);
    if (monster != null) {
      final data = eye['sheetData'] as Map;
      final importedArt = oculumMonsterBookImportArt(monster);
      final art = importedArt == null
          ? null
          : oculumCompleteMonsterOpen(
              importedArt,
              name: monster.nameIt,
              level: readIntValue(data['livello']),
              grade: readIntValue(data['grado']),
            );
      final originals = eye['originalArts'] as List? ?? const [];
      if (art != null &&
          !originals.whereType<Map>().any(
            (item) => (item['skills'] as List? ?? const []).isNotEmpty,
          )) {
        eye['originalArts'] = [art.toJson()];
      }
      final natural = oculumMonsterBookSkills(monster);
      final originalSkills = (eye['originalSkills'] as List? ?? const [])
          .whereType<Map>()
          .map((skill) => Map<String, dynamic>.from(skill))
          .toList();
      final names = originalSkills.map((skill) => '${skill['nome']}').toSet();
      for (final skill in natural) {
        if (names.add(skill.nome)) originalSkills.add(skill.toJson());
      }
      eye['originalSkills'] = originalSkills;
    }
  }

  void prepareFallenEyeSheet(Map<String, dynamic> sheet) {
    final id = '${sheet['occhioCadutoId'] ?? ''}';
    if (id.isEmpty) return;
    final eye = fallenEyeForId(id);
    if (eye == null) return;
    oculumFallenEyeProjectOwnerStats(eye, sheet, _fallenEyeOwnerBaseStats(eye));
    _restoreFallenEyeMonsterPowers(eye);
    eye['sheetData'] = sheet;
    oculumFallenEyeApplyInheritedPowers(eye);
  }

  bool fallenEyeArtAllowed(int artIndex) {
    final sheet = schedePersonaggio[schedaCorrente];
    final id = '${sheet['occhioCadutoId'] ?? ''}';
    if (id.isEmpty) return true;
    final eye = fallenEyeForId(id);
    return artIndex <
        oculumFallenEyeEffectiveArtLimit(
          eye ??
              {
                'sheetData': sheet,
                'rarity': sheet['fallenEyeRarity'] ?? 'comune',
              },
        );
  }

  void _touchFallenEyes() => fallenEyesRevision.value++;
  Map<String, dynamic>? fallenEyeForId(String id) {
    for (final eye in occhiCaduti) {
      if ('${eye['id']}' == id) return eye;
    }
    return null;
  }

  String fallenEyeDifficulty(Map<String, dynamic> eye) {
    final owner = '${eye['ownerSheetId'] ?? ''}';
    Map<String, dynamic>? sheet;
    for (final candidate in schedePersonaggio) {
      if ('${candidate['sheetTag']}' == owner) {
        sheet = candidate;
        break;
      }
    }
    return oculumFallenEyeNormalizedDifficulty(
      '${sheet?['campaignDifficulty'] ?? campaignDifficulty}',
    );
  }

  Map<String, dynamic> _cloneJsonMap(Map<String, dynamic> value) =>
      oculumCopyJsonTree(value) as Map<String, dynamic>;

  Map<String, int>? _fallenEyeOwnerBaseStats(Map<String, dynamic> eye) {
    final ownerId = '${eye['ownerSheetId'] ?? ''}';
    final ownerIndex = localSheetIndexForOculumTag(ownerId);
    if (ownerIndex < 0) return null;
    final owner = schedePersonaggio[ownerIndex];
    if (readBoolValue(owner['realtimeSharedSheet'])) return null;
    final stats = _oculumFallenEyeReadBaseStats(owner);
    final tag = normalizeOculumFriendTag(ownerId).toUpperCase();
    for (final other in occhiCaduti) {
      // Prior releases left the known bonuses in the owner's base when a
      // summoned Eye died. Copies clear the summon tag and can be ignored.
      final legacyDeadSummon =
          oculumFallenEyeIsDead(other) &&
          '${other['summonedSheetTag'] ?? ''}'.isNotEmpty;
      if ((!readBoolValue(other['active']) && !legacyDeadSummon) ||
          normalizeOculumFriendTag(
                '${other['ownerSheetId'] ?? ''}',
              ).toUpperCase() !=
              tag) {
        continue;
      }
      final bonuses = other['summonStatBonuses'];
      if (bonuses is! Map) continue;
      for (final stat in stats.keys.toList()) {
        stats[stat] = stats[stat]! - readIntValue(bonuses[stat]);
      }
    }
    return stats;
  }

  bool _refreshFallenEyeStats(
    Map<String, dynamic> eye, {
    bool includeActiveSheet = true,
    bool updateVisible = false,
  }) {
    final data = eye['sheetData'];
    if (data is! Map) return false;
    final id = '${eye['id'] ?? ''}';
    final activeIndex =
        includeActiveSheet && id.isNotEmpty && readBoolValue(eye['active'])
        ? schedePersonaggio.indexWhere((sheet) => sheet['occhioCadutoId'] == id)
        : -1;
    final visible = updateVisible && activeIndex == schedaCorrente;
    final sheet = activeIndex < 0
        ? Map<String, dynamic>.from(data)
        : visible
        ? {...schedePersonaggio[activeIndex], ...statoCorrenteJson()}
        : schedePersonaggio[activeIndex];
    final changed = oculumFallenEyeProjectOwnerStats(
      eye,
      sheet,
      _fallenEyeOwnerBaseStats(eye),
      captureEdits: visible,
    );
    if (changed) {
      if (activeIndex >= 0) schedePersonaggio[activeIndex] = sheet;
      if (visible) _applyFallenEyeStatsToCurrentControllers(sheet);
      eye['sheetData'] = activeIndex >= 0 ? _cloneJsonMap(sheet) : sheet;
    }
    return changed;
  }

  void _applyFallenEyeStatsToCurrentControllers(Map<String, dynamic> sheet) {
    final wasLoading = loadingThresholdSheet;
    loadingThresholdSheet = true;
    try {
      for (final entry in _fallenEyeStatFields.entries) {
        final stat = entry.key;
        final currentKey = entry.value.$1;
        if (sheet.containsKey(stat)) {
          baseStatController(stat).text = '${sheet[stat]}';
        }
        if (sheet.containsKey(currentKey)) {
          currentStatController(stat).text = '${sheet[currentKey]}';
        }
        syncVisibleCurrentStatEditor(stat);
      }
      if (sheet.containsKey('currentHp')) {
        currentHpController.text = '${sheet['currentHp']}';
      }
    } finally {
      loadingThresholdSheet = wasLoading;
    }
    invalidateDerivedDataCaches();
  }

  void refreshFallenEyesForOwner(
    Map<String, dynamic> sheet, {
    bool updateVisible = false,
    bool shareChanges = false,
  }) {
    if (occhiCaduti.isEmpty) return;
    final tag = normalizeOculumFriendTag(
      '${sheet['sheetTag'] ?? sheet['id'] ?? ''}',
    ).toUpperCase();
    if (tag.isEmpty) return;
    var changed = false;
    final changedSummons = <String>{};
    for (final eye in occhiCaduti) {
      if (normalizeOculumFriendTag(
            '${eye['ownerSheetId'] ?? ''}',
          ).toUpperCase() !=
          tag) {
        continue;
      }
      if (_refreshFallenEyeStats(eye, updateVisible: updateVisible)) {
        changed = true;
        if (shareChanges && readBoolValue(eye['active'])) {
          final summon = '${eye['summonedSheetTag'] ?? ''}';
          if (summon.isNotEmpty) changedSummons.add(summon);
        }
      }
    }
    if (changed) _touchFallenEyes();
    if (changedSummons.isEmpty || !canShareRealtimeSheetToStaff) return;
    final service = realtimeService;
    final campaign = activeCampaignId;
    // Delivery can save the selected sheet. Run it after this save completes
    // its synchronous update, and only for summons with changed stats.
    unawaited(
      Future<void>.microtask(() async {
        for (final summon in changedSummons) {
          if (!mounted ||
              realtimeService != service ||
              activeCampaignId != campaign) {
            return;
          }
          final index = localSheetIndexForOculumTag(summon);
          if (index >= 0 &&
              readBoolValue(schedePersonaggio[index]['occhioCaduto'])) {
            await sendRealtimeSheetToStaffAt(index);
          }
        }
      }),
    );
  }

  /// Un Occhio conserva soltanto il corpo della fonte. Inventario, quest,
  /// condizioni, Titoli, note e dati online restano separati. Le tecniche
  /// vengono ereditate a parte e rese disponibili secondo la rarità.
  Map<String, dynamic> _fallenEyeBodyFromSource(Map<String, dynamic> source) {
    final level = max(0, readIntValue(source['livello']));
    final grade = max(0, readIntValue(source['grado']));
    final body = statoVuotoPersonaggio(
      nome: '${source['nome'] ?? 'Occhio Caduto'}',
      tipo: 'Mostro',
      livello: level,
      grado: grade,
      fortunaIniziale: 0,
    );
    for (final key in const <String>[
      'currentHp',
      'monsterBookSourceId',
      'monsterBaseStats',
      'fallenEyeLevelStatBonuses',
      'derivedMaxHp',
      'hpGradeMultiplier',
      'manualHpMaximumAdjustment',
      'conditionImmunities',
      'hiddenEyeStats',
      'resilienza',
      'currentResilienza',
      'volonta',
      'currentVolonta',
      'materia',
      'currentMateria',
      'oculum',
      'currentOculum',
      'maxOculum',
      'cmRapido',
      'attaccoRapido',
      'difesaRapida',
      'vcRapido',
      'movimentoRapido',
      'fortuna',
      'immaginePersonaggioBase64',
      'spriteAssetPath',
      'monsterAppearance',
      'relicArtPackId',
      'primaryColor',
      'secondaryColor',
      'tertiaryColor',
      'eyePupilGlowColor',
      'colorPreset',
      'colorDecorationPresetId',
      'colorGuiPresetId',
      'themeDecorationIntensityScale',
    ]) {
      if (source.containsKey(key)) body[key] = oculumCopyJsonTree(source[key]);
    }
    if ('${body['relicArtPackId'] ?? ''}'.isEmpty) {
      final creature = monsterBookEntryById(
        '${source['monsterBookSourceId'] ?? ''}',
      );
      if (creature != null) {
        body['relicArtPackId'] = oculumCreatureRecognitionTheme(creature).id;
      }
    }
    body['arti'] = <dynamic>[];
    body['skills'] = <dynamic>[];
    if (readIntValue(source['currentHp']) > 0 &&
        readBoolValue(source['packLeaderPhaseTriggered'])) {
      body['packLeaderPhaseTriggered'] = true;
      body['packLeaderPhaseBaseMaxHp'] = source['packLeaderPhaseBaseMaxHp'];
      body['activeStructuredEffects'] = [
        for (final effect
            in source['activeStructuredEffects'] as List? ?? const [])
          if (effect is Map && '${effect['source']}'.startsWith('Capobranco:'))
            oculumCopyJsonTree(effect),
      ];
      body['conditions'] = [
        for (final condition in source['conditions'] as List? ?? const [])
          if (condition is Map &&
              '${condition['source']}'.startsWith('Capobranco:'))
            oculumCopyJsonTree(condition),
      ];
    }
    body['titoli'] = <dynamic>[];
    body['fallenEyeOriginalArts'] = <dynamic>[];
    return body;
  }

  Map<String, dynamic> _newFallenEye(
    Map<String, dynamic> source, {
    String? name,
    String? rarity,
  }) {
    final selectedRarity = oculumFallenEyeRarities.contains(rarity)
        ? rarity!
        : oculumFallenEyeRollRarity(Random.secure());
    final naturalAwakening =
        selectedRarity == 'oculum' &&
        oculumFallenEyeNaturalAwakening(
          selectedRarity,
          Random.secure().nextInt(1000),
        );
    final id =
        'fallen_eye_${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(999999)}';
    final current = _fallenEyeBodyFromSource(source);
    final uncappedStats = _oculumFallenEyeReadBaseStats(current);
    current['currentHp'] = max(
      readIntValue(current['currentHp'], fallback: 0),
      oculumSheetHpMaximum(current),
    ).toString();
    // La creatura eredita il corpo e le tecniche, con i limiti della rarità.
    final commonEffect = selectedRarity == 'comune'
        ? oculumFallenEyeCommonMalusEffectForRoll(
            malusRoll: Random.secure().nextInt(5),
            statRoll: Random.secure().nextInt(
              oculumFallenEyeCommonStatKeys.length,
            ),
          )
        : '';
    final malus = oculumFallenEyeCommonMalusLabel(commonEffect);
    if (commonEffect.isNotEmpty) {
      oculumFallenEyeApplyCommonMalus(current, commonEffect);
    }
    final oculumBuffEffect = selectedRarity == 'oculum'
        ? oculumFallenEyeOculumBuffEffectForRoll(
            targetRoll: Random.secure().nextInt(
              oculumFallenEyeOculumBuffTargets.length,
            ),
            percentageRoll: Random.secure().nextInt(5),
          )
        : '';
    if (oculumBuffEffect.isNotEmpty) {
      oculumFallenEyeApplyOculumBuff(current, oculumBuffEffect);
    }
    if (name != null && name.trim().isNotEmpty) current['nome'] = name.trim();
    current['occhioCadutoId'] = id;
    current['occhioCaduto'] = true;
    current['tipoScheda'] = 'Mostro';
    return <String, dynamic>{
      'id': id,
      'ownerSheetId': sheetTagAt(schedaCorrente),
      'originalCreatureId': '${source['sheetTag'] ?? ''}',
      'sourceMonsterId': '${source['monsterBookSourceId'] ?? ''}',
      'sourceClass': oculumFallenEyeSourceClass(source),
      'name': '${current['nome'] ?? 'Occhio Caduto'}',
      'rarity': selectedRarity,
      'originalRarity': selectedRarity,
      'uncappedBaseStats': uncappedStats,
      if (oculumBuffEffect.isNotEmpty)
        'oculumRarityStatBonuses': _oculumFallenEyeOculumStatBonus(
          uncappedStats,
          current,
        ),
      'bond': naturalAwakening ? 1000 : 0,
      'awakened': naturalAwakening,
      'rebirthsUsed': 0,
      'commonMalus': malus,
      'commonMalusHistorical': malus,
      'commonMalusEffect': commonEffect,
      'commonMalusApplied': commonEffect.isNotEmpty,
      'oculumBuffEffect': oculumBuffEffect,
      'oculumBuffApplied': oculumBuffEffect.isNotEmpty,
      'originalArts': oculumCopyJsonTree(
        source['fallenEyeOriginalArts'] ?? source['arti'] ?? const [],
      ),
      'originalSkills': oculumCopyJsonTree([
        ...(source['skills'] as List? ?? const []),
        for (final art
            in (source['fallenEyeOriginalArts'] ?? source['arti'] ?? const [])
                as List)
          ...(art is Map ? (art['skills'] as List? ?? const []) : const []),
      ]),
      'activeArts': <dynamic>[],
      'integrityCurrent': max(
        1,
        (readIntValue(current['currentHp'], fallback: 1) * .35).round(),
      ),
      'integrityMax': max(
        1,
        (readIntValue(current['currentHp'], fallback: 1) * .35).round(),
      ),
      'active': false,
      // L'Occhio viene creato integro e con il suo corpo già al massimo.
      'createdFull': true,
      'perdutoPerSempre': false,
      'perdutoIl': '',
      'reforgeHistory': <Map<String, dynamic>>[],
      'reforgeQuestCredits': 0,
      'reforgeQuestNote': '',
      'reforgeFailureStreak': 0,
      // Riusa i token/preset già presenti nella normale scheda; il badge di
      // rarità resta indipendente e non viene mai sovrascritto da un Reforge.
      'theme': <String, dynamic>{
        'primaryColor': current['primaryColor'],
        'secondaryColor': current['secondaryColor'],
        'tertiaryColor': current['tertiaryColor'],
        'eyePupilGlowColor': current['eyePupilGlowColor'],
        'colorPreset': current['colorPreset'],
        'colorDecorationPresetId': current['colorDecorationPresetId'],
        'colorGuiPresetId': current['colorGuiPresetId'],
        'themeDecorationIntensityScale':
            current['themeDecorationIntensityScale'],
      },
      'xpBySource': <String, int>{'summon_flat': 0, 'owner': 0, 'other': 0},
      'lastSummonXp': 0,
      'lastSummonAt': '',
      'rareAttributeEligible':
          selectedRarity == 'raro' &&
          oculumFallenEyeWinsRareAttributeRoll(Random.secure().nextInt(100)),
      'rareAttribute': '',
      'rareAttributeBonus': 0,
      'createdAt': DateTime.now().toIso8601String(),
      'sheetData': current,
    };
  }

  Map<String, dynamic> _fallenEyeSourceFromMonsterBook(
    MonsterBookEntry monster, {
    required String name,
    required int level,
  }) {
    final source = statoVuotoPersonaggio(
      nome: name.trim().isEmpty ? monster.nameIt : name.trim(),
      tipo: monster.presetType,
      livello: max(0, level),
      grado: oculumGradeForLevel(level),
    );
    final baseStats = oculumMonsterCreationStats(monster, 0);
    final growth = oculumFallenEyeGrowthStats(level, baseStats);
    final stats = {
      for (final key in baseStats.keys) key: baseStats[key]! + growth[key]!,
    };
    final res = max(1, stats['resilienza'] ?? 6);
    final vol = max(0, stats['volonta'] ?? 3);
    final mat = max(0, stats['materia'] ?? 3);
    final ocu = max(0, stats['oculum'] ?? 2);
    source.addAll({
      'scudoCritico': '${_criticalCount(monster.encounterRules['criticalShields'])}',
      'schivateOculumBonus': readIntValue(
        monster.encounterRules['oculumDodges'],
      ),
      'monsterBaseStats': baseStats,
      'fallenEyeLevelStatBonuses': growth,
      'resilienza': '$res',
      'currentResilienza': '$res',
      'volonta': '$vol',
      'currentVolonta': '$vol',
      'materia': '$mat',
      'currentMateria': '$mat',
      'oculum': '$ocu',
      'currentOculum': '$ocu',
      'maxOculum': ocu,
      'currentHp':
          '${max(1, res * oculumHpMultiplierForGrade(oculumGradeForLevel(level), level: level))}',
      'spriteAssetPath': monster.spriteAssetPath,
      'immaginePersonaggioBase64': monster.imageBase64,
      'background': monster.descIt,
      'notePersonaggio':
          'Monster Book: ${monster.nameIt} • Elemento: ${monster.elementId}',
      'monsterBookSourceId': monster.id,
      'relicArtPackId': oculumCreatureRecognitionTheme(monster).id,
      if (monster.id == 'legno_marcio' ||
          monster.id.startsWith('legno_marcio_variante_'))
        'conditionImmunities': ['rinsecchito'],
      'shadowScaling': monster.elementId.toLowerCase() == 'shadow',
    });
    source['titoli'] = [
      for (final title in oculumMonsterBookTitles(monster)) title.toJson(),
    ];
    source['skills'] = [
      for (final skill in oculumMonsterBookSkills(monster)) skill.toJson(),
    ];
    final importedArt = oculumMonsterBookImportArt(monster);
    source['arti'] = [
      if (importedArt != null)
        oculumCompleteMonsterOpen(
          importedArt,
          name: monster.nameIt,
          level: level,
          grade: oculumGradeForLevel(level),
        ).toJson(),
    ];
    source['fallenEyeOriginalArts'] = source['arti'];
    return source;
  }

  Future<MonsterBookEntry?> _pickMonsterBookForFallenEye() async {
    final search = TextEditingController();
    MonsterBookEntry? result;
    var selectedCategory = 'Tutti';
    var selectedHabitat = '';
    await showDialog<void>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, setDialogState) {
          final query = oculumNormalizeText(search.text);
          final entries = monsterBookEntries
              .where((entry) {
                if (!oculumMonsterMatchesHabitatFilter(
                  entry,
                  selectedHabitat,
                )) {
                  return false;
                }
                final category = entry.isBoss
                    ? 'Boss'
                    : entry.isMiniBoss
                    ? 'Mini Boss'
                    : 'Mostro';
                if (selectedCategory != 'Tutti' &&
                    category != selectedCategory) {
                  return false;
                }
                if (query.isEmpty) return true;
                return oculumMonsterNameSearchAliases(entry).any(
                      (alias) => oculumNormalizeText(alias).contains(query),
                    ) ||
                    oculumNormalizeText(
                      '${entry.nameIt} ${entry.nameEn} ${entry.id} ${entry.presetType} ${entry.elementId} ${entry.descIt} ${monsterBookUsableSkillIds(entry).join(' ')} ${entry.dropIds.join(' ')} ${entry.weaponTags.join(' ')} ${entry.armorTags.join(' ')}',
                    ).contains(query);
              })
              .toList(growable: false);
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.menu_book),
                SizedBox(width: 8),
                Text('Monster Book'),
              ],
            ),
            content: SizedBox(
              width: 560,
              height: 520,
              child: Column(
                children: [
                  TextField(
                    controller: search,
                    autofocus: true,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Cerca per nome, tipo o elemento',
                    ),
                  ),
                  const SizedBox(height: 8),
                  monsterHabitatFilter(
                    selectedHabitat,
                    (value) => setDialogState(() => selectedHabitat = value),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final category in const [
                          'Tutti',
                          'Mostro',
                          'Mini Boss',
                          'Boss',
                        ]) ...[
                          ChoiceChip(
                            label: Text(category),
                            selected: selectedCategory == category,
                            onSelected: (_) => setDialogState(
                              () => selectedCategory = category,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: entries.length,
                      itemExtent: 70,
                      itemBuilder: (_, index) {
                        final entry = entries[index];
                        return ListTile(
                          leading: creatureRecognitionPreview(entry),
                          title: Text(
                            entry.nameIt,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${entry.presetType} • ${elementDisplayName(entry.elementId)} • HP ${entry.stats['hp'] ?? 0} • Skill ${monsterBookUsableSkillIds(entry).length}',
                          ),
                          onTap: () {
                            result = entry;
                            Navigator.pop(dialog);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Indietro'),
              ),
            ],
          );
        },
      ),
    );
    search.dispose();
    return result;
  }

  Future<void> createFallenEyeFromSource(
    Map<String, dynamic> source, {
    String? name,
    String? rarity,
  }) async {
    salvaSchedaCorrenteInMemoria();
    final eye = _newFallenEye(source, name: name, rarity: rarity);
    _refreshFallenEyeStats(eye);
    oculumFallenEyeApplyInheritedPowers(eye);
    setState(() {
      occhiCaduti.add(eye);
      _touchFallenEyes();
    });
    await salvaDati();
    await _chooseFallenEyeRareAttributeIfAvailable(eye);
    if (mounted) _showFallenEyeReveal(eye);
  }

  /// Crea una nuova custodia senza modificare la scheda sorgente. Art, Skill
  /// e Titoli vengono già rimossi da _newFallenEye secondo le regole Oculum.
  Future<void> copyCurrentSheetAsFallenEye() async {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return;
    }
    final source = _cloneJsonMap(schedePersonaggio[schedaCorrente]);
    await createFallenEyeFromSource(
      source,
      name: '${source['nome'] ?? 'Creatura'} — Occhio Caduto',
    );
  }

  Future<bool> _chooseFallenEyeRecipients(
    _ContentRecipients targets, {
    required bool online,
  }) async {
    final chosen = await oculumShowDialogUntilClosed<bool>(
      context: context,
      builder: (context) => _RecipientDialog(
        recipients: targets,
        builder: (context, update) => AlertDialog(
          title: Text(online ? 'Invia Occhio Caduto' : 'Copia Occhio Caduto'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: _sheetTargetSelector(
                targets,
                update,
                heading: online
                    ? 'Chi può vedere una copia in sola lettura?'
                    : 'Quali schede personali riceveranno una copia?',
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annulla'),
            ),
            FilledButton(
              key: const ValueKey('content-send'),
              onPressed: targets.selected.isEmpty
                  ? null
                  : () {
                      if (targets.confirm(context, update)) {
                        Navigator.pop(context, true);
                      }
                    },
              child: Text(online ? 'Invia copia' : 'Copia selezionate'),
            ),
          ],
        ),
      ),
    );
    return chosen == true && targets.verify();
  }

  bool _canShareFallenEye(Map<String, dynamic> eye) =>
      occhiCaduti.contains(eye) &&
      '${eye['ownerSheetId']}' ==
          '${schedePersonaggio[schedaCorrente]['sheetTag']}';

  Future<void> copyFallenEyeToAllOwnSheets(Map<String, dynamic> eye) async {
    final targets = _sheetRecipients(
      ownCharactersOnly: true,
      allowed: () => _canShareFallenEye(eye),
    );
    if (targets.rows.isEmpty) {
      _fallenEyeMessage('Non ci sono schede personali a cui copiare l’Occhio.');
      return;
    }
    if (!await _chooseFallenEyeRecipients(targets, online: false)) return;
    final created = <Map<String, dynamic>>[];
    setState(() {
      for (final index in targets.indexes) {
        final target = schedePersonaggio[index];
        final copy = _cloneJsonMap(eye);
        final id =
            'fallen_eye_${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(999999)}';
        copy['id'] = id;
        copy['ownerSheetId'] = '${target['sheetTag']}';
        copy['active'] = false;
        copy.remove('summonStatBonuses');
        copy['summonedSheetTag'] = '';
        // Copy preserves death, bond and spent rebirths.
        copy['createdAt'] = DateTime.now().toIso8601String();
        final data = _fallenEyeBodyFromSource(
          Map<String, dynamic>.from(copy['sheetData'] as Map? ?? const {}),
        );
        data['nome'] = '${copy['name'] ?? 'Occhio Caduto'}';
        data['occhioCadutoId'] = id;
        data['occhioCaduto'] = true;
        data['fallenEyeRareAttribute'] = '${copy['rareAttribute'] ?? ''}';
        data['fallenEyeRareAttributeBonus'] = readIntValue(
          copy['rareAttributeBonus'],
        );
        copy['sheetData'] = data;
        _refreshFallenEyeStats(copy);
        created.add(copy);
      }
      occhiCaduti.addAll(created);
      _touchFallenEyes();
    });
    await salvaDati();
    _fallenEyeMessage(
      'Occhio copiato come Occhio Caduto in ${created.length} schede personali, senza modificare l’originale.',
    );
  }

  /// Invia una fotografia dell'Occhio a amici e Master/Co-Master RealTime.
  /// È sempre una copia in sola visualizzazione: non trasferisce proprietà,
  /// non evoca l'Occhio e non può rimuoverlo dalla collezione locale.
  Future<bool> sendFallenEyeToRealtime(Map<String, dynamic> eye) async {
    final service = realtimeService;
    if (service?.isConnected != true) {
      _fallenEyeMessage('Realtime non connesso: Occhio non inviato.');
      return false;
    }
    final choices = _contentRecipients(
      () => {
        for (final tag in realtimeFullSheetTargetTags())
          if (!currentSheetAccessRevokedForTag(tag))
            tag: (index: -1, title: tag, subtitle: ''),
      },
      allowed: () =>
          service!.isConnected &&
          _canShareFallenEye(eye) &&
          !masterOnlyDraftSheetAt(schedaCorrente) &&
          !readBoolValue(
            schedePersonaggio[schedaCorrente]['realtimeSharedSheet'],
          ),
    );
    if (choices.rows.isEmpty) {
      _fallenEyeMessage('Nessun amico o partecipante RealTime disponibile.');
      return false;
    }
    if (!await _chooseFallenEyeRecipients(choices, online: true)) return false;
    final targets = choices.selected.toList(growable: false);
    final ownerTag = normalizeOculumFriendTag('${eye['ownerSheetId'] ?? ''}');
    final eyeId = '${eye['id'] ?? ''}'.trim();
    final source = eye['sheetData'];
    if (ownerTag.isEmpty || eyeId.isEmpty || source is! Map) {
      _fallenEyeMessage('Occhio non inviabile: dati incompleti.');
      return false;
    }
    final shareId = '${ownerTag}_fallen_$eyeId';
    final sheet =
        realtimeSafeSheetJson(
            Map<String, dynamic>.from(source),
            includeImage: true,
          )
          ..['id'] = shareId
          ..['sheetTag'] = shareId
          ..['occhioCaduto'] = true
          ..['occhioCadutoId'] = eyeId
          ..['occhioCadutoCondiviso'] = true
          ..['occhioCadutoRarita'] = '${eye['rarity'] ?? 'comune'}'
          ..['occhioCadutoClasseFonte'] = '${eye['sourceClass'] ?? 'Mostro'}'
          ..['occhioCadutoEvocato'] = readBoolValue(eye['active'])
          ..['occhioCadutoProprietario'] = ownerTag
          ..['publicVisibleTitleName'] = ''
          ..['publicVisibleTitleLegend'] = '';
    final sent = await service!.sendSharedSheetConfirmed(
      sheet: sheet,
      campaignId: activeCampaignId,
      campaignName: activeCampaignName(),
      sheetId: shareId,
      sheetName: '${eye['name'] ?? 'Occhio Caduto'} — Occhio Caduto',
      ownerTag: ownerTag,
      senderRole: 'fullShare',
      targetAudience: 'friends_party_full',
      fromMaster: realtimeIsMasterRole,
      masterParty: false,
      targetTags: targets,
    );
    _fallenEyeMessage(
      sent
          ? 'Occhio inviato a ${targets.length} destinatario/i. La custodia locale resta invariata.'
          : 'Invio Occhio non confermato: controlla stanza e connessione RealTime.',
    );
    return sent;
  }

  int fallenEyeRareAttributeBonusFor(String target) {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return 0;
    }
    final sheet = schedePersonaggio[schedaCorrente];
    if (!readBoolValue(sheet['occhioCaduto']) ||
        '${sheet['fallenEyeRareAttribute'] ?? ''}' != target) {
      return 0;
    }
    return max(
      0,
      readIntValue(
        sheet['fallenEyeRareAttributeBonus'],
        fallback: oculumFallenEyeRareAttributeBonusFor(target),
      ),
    );
  }

  Future<void> _chooseFallenEyeRareAttributeIfAvailable(
    Map<String, dynamic> eye,
  ) async {
    if (!readBoolValue(eye['rareAttributeEligible']) ||
        '${eye['rareAttribute'] ?? ''}'.trim().isNotEmpty ||
        !mounted) {
      return;
    }
    final selected = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => AlertDialog(
        title: const Text('ATTRIBUTO RARO RISVEGLIATO'),
        content: const Text(
          'Questo Occhio ha superato il tiro raro del 26%. Scegli un solo attributo permanente.',
        ),
        actions: [
          OutlinedButton.icon(
            onPressed: () => Navigator.pop(dialog, 'difesa'),
            icon: const Icon(Icons.shield_outlined),
            label: const Text('Difesa Aggiuntiva +35'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialog, 'danno'),
            icon: const Icon(Icons.flash_on_outlined),
            label: const Text('Danno Aggiuntivo +50'),
          ),
        ],
      ),
    );
    if (selected == null) return;
    setState(() {
      eye['rareAttribute'] = selected;
      eye['rareAttributeChosenAt'] = DateTime.now().toIso8601String();
      final bonus = oculumFallenEyeRareAttributeBonusFor(selected);
      eye['rareAttributeBonus'] = bonus;
      final data = Map<String, dynamic>.from(eye['sheetData'] as Map? ?? {});
      data['fallenEyeRareAttribute'] = selected;
      data['fallenEyeRareAttributeBonus'] = bonus;
      eye['sheetData'] = data;
      final activeIndex = schedePersonaggio.indexWhere(
        (sheet) => '${sheet['occhioCadutoId'] ?? ''}' == '${eye['id']}',
      );
      if (activeIndex >= 0) {
        schedePersonaggio[activeIndex] = _cloneJsonMap(data);
      }
      _touchFallenEyes();
    });
    await salvaDati();
  }

  void _showFallenEyeReveal(Map<String, dynamic> eye) {
    final color = oculumFallenEyeColor('${eye['rarity']}');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: color.withValues(alpha: .92),
        content: Text(
          'OCCHIO CADUTO — ${oculumFallenEyeLabel('${eye['rarity']}').toUpperCase()}',
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            color: Colors.black,
          ),
        ),
      ),
    );
  }

  /// L'evocazione non è bloccata dalla turnistica: se il proprietario ha il
  /// turno attivo con un'azione pronta, quell'azione viene usata; altrimenti
  /// l'Occhio può essere evocato o disevocato lo stesso.
  bool _spendFallenEyeSummonAction(Map<String, dynamic> eye, String verb) {
    if (masterInitiativeTokens.isEmpty) return true;
    final activeIndex = masterInitiativeActiveIndex
        .clamp(0, masterInitiativeTokens.length - 1)
        .toInt();
    final token = masterInitiativeTokens[activeIndex];
    if ('${token['sheetTag'] ?? ''}' != '${eye['ownerSheetId'] ?? ''}' ||
        !masterInitiativeTokenCanAct(token) ||
        masterInitiativeActionUsed(token)) {
      return true;
    }
    setState(() {
      token['actionUsed'] = true;
      token['updatedAt'] = DateTime.now().toIso8601String();
      risultato = 'Azione usata: ${token['name']}. $verb Occhio Caduto.';
      aggiungiLog(risultato);
    });
    sendRealtimeInitiativeSnapshotIfPublished();
    return true;
  }

  bool _spendFallenEyeSummonResource(Map<String, dynamic> eye) {
    salvaSchedaCorrenteInMemoria();
    final ownerIndex = schedePersonaggio.indexWhere(
      (sheet) => '${sheet['sheetTag'] ?? ''}' == '${eye['ownerSheetId'] ?? ''}',
    );
    if (ownerIndex < 0) {
      _fallenEyeMessage(
        'Scheda proprietaria non disponibile per l’evocazione.',
      );
      return false;
    }
    final owner = schedePersonaggio[ownerIndex];
    final cost = oculumFallenEyeSummonCostForDifficulty(
      fallenEyeDifficulty(eye),
    );
    final currentOculum = ownerIndex == schedaCorrente
        ? oculumTotale()
        : readIntValue(owner['currentOculum']);
    final currentWill = readIntValue(owner['currentVolonta']);
    if (currentOculum >= cost) {
      if (ownerIndex == schedaCorrente) {
        if (spendOculum(cost, scheduleSave: false) != cost) return false;
        owner['currentOculum'] = currentOculumController.text;
        owner['normalCurrentOculum'] = normalCurrentOculum();
        owner['temporaryOculum'] = temporaryOculum;
      } else {
        owner['currentOculum'] = '${currentOculum - cost}';
        recordCombatOculumSpent(
          cost,
          ownerTag: '${owner['sheetTag'] ?? owner['id']}',
        );
      }
      eye['summonPayment'] = 'oculum';
      eye['willMaintenanceDebt'] = 0;
      return true;
    }
    if (currentOculum == 0 && currentWill >= cost) {
      owner['currentVolonta'] = '${currentWill - cost}';
      eye['summonPayment'] = 'volonta';
      eye['willMaintenanceDebt'] = 0;
      eye['willMaintenanceLastHp'] = readIntValue(owner['currentHp']);
      if (ownerIndex == schedaCorrente) {
        currentVolontaController.text = '${currentWill - cost}';
      }
      return true;
    }
    _fallenEyeMessage(
      currentOculum == 0
          ? 'Evocazione bloccata: servono $cost Volontà (Oculum a 0).'
          : 'Evocazione bloccata: servono $cost Oculum alla difficoltà ${fallenEyeDifficulty(eye)}.',
    );
    return false;
  }

  /// Il mantenimento dipende soltanto dagli Occhi effettivamente evocati.
  /// Quelli custoditi ma disevocati non impongono né spese né tiri.
  int _activeFallenEyeOwnerCount(Map<String, dynamic> eye) => occhiCaduti
      .where(
        (candidate) =>
            '${candidate['ownerSheetId'] ?? ''}' ==
                '${eye['ownerSheetId'] ?? ''}' &&
            readBoolValue(candidate['active']) &&
            !oculumFallenEyeIsDead(candidate),
      )
      .length;

  Map<String, dynamic>? _activeFallenEyeForCurrentOwner() {
    final ownerId = sheetTagAt(schedaCorrente);
    for (final eye in occhiCaduti) {
      if ('${eye['ownerSheetId'] ?? ''}' == ownerId &&
          readBoolValue(eye['active']) &&
          !oculumFallenEyeIsDead(eye)) {
        return eye;
      }
    }
    return null;
  }

  /// Osserva i danni reali alla Vita della scheda. Per un Occhio pagato con
  /// Volontà crea un debito persistente di un tiro ogni 10 Vita persi: non è
  /// legato a una singola schermata o a un particolare pulsante di danno.
  void registraPerditaVitaMantenimentoOcchiCaduti({
    required String ownerSheetId,
    required int previousHp,
    required int currentHp,
  }) {
    if (currentHp >= previousHp) return;
    for (final eye in occhiCaduti) {
      if ('${eye['ownerSheetId'] ?? ''}' != ownerSheetId ||
          !readBoolValue(eye['active']) ||
          '${eye['summonPayment'] ?? 'oculum'}' != 'volonta') {
        continue;
      }
      final due = oculumFallenEyeWillChecksDueForHpLoss(
        previousHp: previousHp,
        currentHp: currentHp,
      );
      if (due <= 0) continue;
      eye['willMaintenanceDebt'] =
          readIntValue(eye['willMaintenanceDebt']) + due;
      eye['willMaintenanceLastHp'] = currentHp;
      _touchFallenEyes();
    }
  }

  Future<void> processFallenEyeMaintenanceRoll({
    required String subtraitId,
    required int naturalRoll,
    required int total,
  }) async {
    final eye = _activeFallenEyeForCurrentOwner();
    if (eye == null ||
        !oculumFallenEyeNeedsMaintenance(_activeFallenEyeOwnerCount(eye))) {
      return;
    }
    final paidWithWill = '${eye['summonPayment'] ?? 'oculum'}' == 'volonta';
    final isOculumHold =
        subtraitId == 'manifestazione_potere' ||
        hiddenEyeStatGroup(subtraitId) == 'oculum';
    final isWillHold =
        subtraitId == 'resistenza' ||
        subtraitId == 'eco' ||
        subtraitId == 'volonta_mantenimento_occhio';
    if ((!paidWithWill && !isOculumHold) ||
        (paidWithWill &&
            (readIntValue(eye['willMaintenanceDebt']) <= 0 || !isWillHold))) {
      return;
    }

    final failures = readIntValue(eye['maintenanceFailureStreak']);
    final difficulty = oculumFallenEyeMaintenanceDifficulty(
      ownerEyeCount: _activeFallenEyeOwnerCount(eye),
      failureStreak: failures,
    );
    final success =
        naturalRoll == 20 || (naturalRoll != 1 && total >= difficulty);
    final nextStreak = success ? 0 : failures + 1;
    final integrityLoss = success
        ? 0
        : oculumFallenEyeCoreIntegrityLossForFailure(nextStreak);
    var dismiss = false;

    setState(() {
      eye['maintenanceChecks'] = readIntValue(eye['maintenanceChecks']) + 1;
      eye['maintenanceLastAt'] = DateTime.now().toIso8601String();
      eye['maintenanceLastDifficulty'] = difficulty;
      eye['maintenanceFailureStreak'] = nextStreak;
      if (success) {
        if (paidWithWill) {
          eye['willMaintenanceDebt'] = max(
            0,
            readIntValue(eye['willMaintenanceDebt']) - 1,
          );
        }
      } else {
        eye['maintenanceFailures'] =
            readIntValue(eye['maintenanceFailures']) + 1;
        if (paidWithWill) {
          // Il tiro richiesto dalla Vita persa fallisce: l'evocazione cede.
          dismiss = true;
        } else {
          final lost = spendOculum(1, scheduleSave: false);
          schedePersonaggio[schedaCorrente]['currentOculum'] =
              currentOculumController.text;
          eye['maintenanceOculumLost'] =
              readIntValue(eye['maintenanceOculumLost']) + lost;
          // La perdita di controllo non è certa, ma resta davvero pericolosa.
          dismiss = Random.secure().nextBool();
        }
      }
      _touchFallenEyes();
    });

    if (integrityLoss > 0) {
      final candidates = <int>[];
      for (var i = 0; i < arti.length; i++) {
        ensureArtIntegrityValue(i);
        if (arti[i].integritaCorrente > 0) candidates.add(i);
      }
      if (candidates.isNotEmpty) {
        candidates.sort(
          (a, b) =>
              arti[a].integritaCorrente.compareTo(arti[b].integritaCorrente),
        );
        setArtIntegrityValue(
          candidates.first,
          max(0, arti[candidates.first].integritaCorrente - integrityLoss),
          immediateSave: true,
        );
      }
    }

    final source = paidWithWill ? 'Resistenza/Eco' : 'Oculum/Manifestazione';
    final outcome = success ? 'riuscito' : 'FALLITO';
    final coreText = integrityLoss > 0
        ? ' Nucleo: -$integrityLoss Integrità.'
        : '';
    final dismissText = dismiss
        ? paidWithWill
              ? ' L’Occhio svanisce per il cedimento della Volontà.'
              : ' Il controllo si spezza: l’Occhio è disevocato.'
        : '';
    final text =
        'Mantenimento Occhio ($source): $total contro DT $difficulty — $outcome.$coreText$dismissText';
    aggiungiLog(text);
    _fallenEyeMessage(text);
    if (dismiss) await deactivateFallenEye(eye);
    await salvaDati();
  }

  Future<void> tiraMantenimentoOcchioConVolonta(
    Map<String, dynamic> eye,
  ) async {
    if (!readBoolValue(eye['active']) ||
        '${eye['ownerSheetId'] ?? ''}' != sheetTagAt(schedaCorrente)) {
      _fallenEyeMessage(
        'Apri la scheda proprietaria mentre l’Occhio è evocato.',
      );
      return;
    }
    if ('${eye['summonPayment'] ?? 'oculum'}' != 'volonta' ||
        readIntValue(eye['willMaintenanceDebt']) <= 0) {
      _fallenEyeMessage(
        'Non c’è alcun tiro di Volontà richiesto in questo momento.',
      );
      return;
    }
    final roll = tiraD20();
    final total = roll + volontaTotale() ~/ 2 + tiroGlobaleBonus();
    await processFallenEyeMaintenanceRoll(
      subtraitId: 'volonta_mantenimento_occhio',
      naturalRoll: roll,
      total: total,
    );
  }

  /// Repair an interrupted/legacy summon without paying or granting XP again.
  int repairMissingFallenEyeSheets() {
    var restored = 0;
    for (final eye in occhiCaduti) {
      _refreshFallenEyeStats(eye);
      if (!readBoolValue(eye['active']) || oculumFallenEyeIsDead(eye)) continue;
      final id = '${eye['id'] ?? ''}';
      final owner = '${eye['ownerSheetId'] ?? ''}';
      if (id.isEmpty || owner.isEmpty || eye['sheetData'] is! Map) continue;
      if (!schedePersonaggio.any(
        (sheet) => '${sheet['sheetTag'] ?? ''}' == owner,
      )) {
        continue;
      }
      if (schedePersonaggio.any(
        (sheet) => '${sheet['occhioCadutoId'] ?? ''}' == id,
      )) {
        continue;
      }
      _restoreFallenEyeMonsterPowers(eye);
      oculumFallenEyeApplyInheritedPowers(eye);
      final sheet = _cloneJsonMap(
        Map<String, dynamic>.from(eye['sheetData'] as Map),
      );
      final savedTag = '${eye['summonedSheetTag'] ?? ''}';
      final tagAvailable =
          savedTag.isNotEmpty &&
          !schedePersonaggio.any(
            (sheet) => '${sheet['sheetTag'] ?? ''}' == savedTag,
          );
      sheet['sheetTag'] = tagAvailable ? savedTag : '';
      sheet['id'] = tagAvailable ? savedTag : '';
      sheet['occhioCaduto'] = true;
      sheet['occhioCadutoId'] = id;
      if ('${sheet['nome'] ?? ''}'.trim().isEmpty) {
        sheet['nome'] = '${eye['name'] ?? 'Occhio dei Caduti'}';
      }
      final summonedIndex = schedePersonaggio.length;
      schedePersonaggio.add(sheet);
      assicuraTagSchede();
      registerSummonSheetPlacement(summonedIndex, owner);
      eye['summonedSheetTag'] = sheetTagAt(summonedIndex);
      eye['sheetData'] = _cloneJsonMap(schedePersonaggio[summonedIndex]);
      eye['usesBlankSummonSlot'] = true;
      eye.putIfAbsent('summonSlotPlacementBefore', () => <String, dynamic>{});
      restored++;
    }
    return restored;
  }

  /// Keep controllers and saved owner data in agreement before autosave.
  void applyFallenEyeOwnerBonuses(
    int ownerIndex,
    Map<String, int> bonuses, {
    int multiplier = 1,
  }) {
    if (ownerIndex != schedaCorrente) {
      oculumFallenEyeApplySummonStatBonuses(
        schedePersonaggio[ownerIndex],
        bonuses,
        multiplier: multiplier,
      );
      refreshFallenEyesForOwner(
        schedePersonaggio[ownerIndex],
        updateVisible: true,
      );
      return;
    }
    final wasLoading = loadingThresholdSheet;
    loadingThresholdSheet = true;
    try {
      for (final bonus in bonuses.entries) {
        aumentaStatBaseEAttuale(bonus.key, bonus.value * multiplier);
      }
    } finally {
      loadingThresholdSheet = wasLoading;
    }
    invalidateDerivedDataCaches();
    salvaSchedaCorrenteInMemoria();
  }

  void _placeFallenEyeToken(int owner, int summon, String eyeId) {
    if (eyeId.isEmpty ||
        vttShowingRemoteScene ||
        (!canUseSharedSheetsForMasterInitiative() &&
            !mapPlayersCanManageOwnToken) ||
        localMapTokenIndexForSheet(summon) >= 0) {
      return;
    }
    final index = localMapTokenIndexForSheet(owner);
    if (index < 0) return;
    final parent = localMapTokens[index];
    final scene = activeVttScene;
    final token = localMapTokenFromSheet(summon);
    final position = oculumFallenEyeMapPosition(
      scene,
      parent,
      token,
      localMapTokens,
    );
    if (position == null) return;
    token
      ..['x'] = position.dx
      ..['y'] = position.dy
      ..['side'] = parent['side'] ?? sheetSideAt(owner)
      ..['hidden'] = parent['hidden'] == true
      ..['visible'] = parent['visible'] != false
      ..['fallenEyeTokenId'] = eyeId;
    for (final key in ['fightTeamId', 'fightTeamColorArgb', 'colorArgb']) {
      if (parent.containsKey(key)) token[key] = parent[key];
    }
    localMapTokens.add(token);
    markVttLegacyMapChanged();
  }

  void _removeFallenEyeToken(String id) {
    if (id.isEmpty) return;
    bool matches(Map token) => token['fallenEyeTokenId'] == id;
    for (final scene in vttState.scenes) {
      if (scene == activeVttScene || !scene.tokens.any(matches)) continue;
      scene.tokens = scene.tokens.where((t) => !matches(t)).toList();
      scene.touch();
    }
    if (!localMapTokens.any(matches)) return;
    for (final token in localMapTokens.where(matches)) {
      vttSelectedTokenIds.remove(localMapTokenStableId(token));
    }
    localMapTokens.removeWhere(matches);
    markVttLegacyMapChanged();
  }

  Future<void> activateFallenEye(Map<String, dynamic> eye) async {
    if (readBoolValue(eye['active'])) {
      if (repairMissingFallenEyeSheets() > 0) {
        setState(() {
          aggiungiLog(
            'Ripristinata la scheda di un Occhio dei Caduti già evocato, senza nuovi costi o ricompense.',
          );
          _touchFallenEyes();
        });
        await salvaDati();
      }
      return;
    }
    if (oculumFallenEyeIsDead(eye)) {
      _fallenEyeMessage(oculumFallenEyeLifeStatus(eye));
      return;
    }
    salvaSchedaCorrenteInMemoria();
    _restoreFallenEyeMonsterPowers(eye);
    oculumFallenEyeApplyInheritedPowers(eye);
    _ensureCommonEyeMalusApplied(eye);
    _ensureOculumEyeBuffApplied(eye);
    final ownerIndex = schedePersonaggio.indexWhere(
      (candidate) =>
          '${candidate['sheetTag'] ?? ''}' == '${eye['ownerSheetId'] ?? ''}',
    );
    if (ownerIndex < 0) {
      _fallenEyeMessage(
        'Scheda proprietaria non trovata: evocazione annullata senza perdere l’Occhio.',
      );
      return;
    }
    _refreshFallenEyeStats(eye);
    final sheet = _cloneJsonMap(
      Map<String, dynamic>.from(eye['sheetData'] as Map),
    );
    final ownerBonuses = ownerIndex >= 0
        ? oculumFallenEyeSummonStatBonuses(schedePersonaggio[ownerIndex])
        : <String, int>{};
    eye['summonStatBonuses'] = ownerBonuses;
    sheet['occhioCadutoId'] = eye['id'];
    sheet['occhioCaduto'] = true;
    final ownerId = '${eye['ownerSheetId'] ?? ''}';
    final existingIndex = schedePersonaggio.indexWhere(
      (candidate) => candidate['occhioCadutoId'] == eye['id'],
    );
    final blankIndex = existingIndex >= 0
        ? existingIndex
        : schedePersonaggio.indexWhere(
            (candidate) =>
                !identical(candidate, schedePersonaggio[ownerIndex]) &&
                '${candidate['sheetTag'] ?? ''}' != ownerId &&
                oculumFallenEyeIsBlankSummonSheet(candidate),
          );
    setState(() {
      // La prima evocazione occupa una scheda vuota; se l'utente non ne ha
      // lasciata una, ne creiamo una vuota e la riempiamo nello stesso gesto.
      // In entrambi i casi le statistiche sono quelle scelte in creazione.
      final slot = blankIndex >= 0
          ? Map<String, dynamic>.from(schedePersonaggio[blankIndex])
          : statoVuotoPersonaggio();
      final slotTag = '${slot['sheetTag'] ?? slot['id'] ?? ''}';
      if (slotTag.isNotEmpty) {
        sheet['id'] = slotTag;
        sheet['sheetTag'] = slotTag;
      }
      final previousPlacement = sheetSidebarPlacements[slotTag];
      eye['summonSlotPlacementBefore'] = {
        'tag': slotTag,
        if (previousPlacement != null)
          'placement': Map<String, dynamic>.from(previousPlacement),
      };
      final summonedIndex = blankIndex >= 0
          ? blankIndex
          : schedePersonaggio.length;
      if (blankIndex >= 0) {
        schedePersonaggio[blankIndex] = sheet;
      } else {
        schedePersonaggio.add(sheet);
      }
      assicuraTagSchede();
      registerSummonSheetPlacement(summonedIndex, ownerId);
      eye['sheetData'] = _cloneJsonMap(schedePersonaggio[summonedIndex]);
      eye['summonedSheetTag'] =
          '${schedePersonaggio[summonedIndex]['sheetTag'] ?? ''}';
      eye['usesBlankSummonSlot'] = true;
      eye['active'] = true;
      applyFallenEyeOwnerBonuses(ownerIndex, ownerBonuses);
      // During a combat, the summoned Fallen Eye joins its owner's current
      // local or Master-hosted initiative automatically. Outside combat the
      // existing summon flow remains unchanged.
      if (currentCombatIsActive()) {
        final ownerTag = '${eye['ownerSheetId'] ?? ''}';
        final ownerInTurnOrder = masterInitiativeTokens.any(
          (token) => '${token['sheetTag'] ?? token['id'] ?? ''}' == ownerTag,
        );
        final alreadyInTurnOrder = masterInitiativeTokens.any(
          (token) =>
              '${token['sheetTag'] ?? token['id'] ?? ''}' ==
              '${schedePersonaggio[summonedIndex]['sheetTag'] ?? ''}',
        );
        if (ownerInTurnOrder && !alreadyInTurnOrder) {
          addSheetToMasterInitiative(summonedIndex, rollInitiative: true);
        }
      }
      _placeFallenEyeToken(ownerIndex, summonedIndex, '${eye['id'] ?? ''}');
      aggiungiLog(
        'Occhio dei Caduti evocato: ${eye['name']}. Scheda disponibile nell’elenco: ${sheet['nome'] ?? eye['name']}.',
      );
      inputUiRevision.value++;
      _touchFallenEyes();
    });
    await salvaDati();
    unawaited(sendRealtimeActiveSheetToStaff());
  }

  /// Evento di gioco esplicito. L'attivazione della scheda e i rebuild non lo
  /// chiamano: ogni invocazione reale può assegnare una sola volta il premio.
  Future<void> summonFallenEye(Map<String, dynamic> eye) async {
    if (readBoolValue(eye['active'])) {
      await activateFallenEye(eye);
      return;
    }
    if (oculumFallenEyeIsDead(eye)) {
      _fallenEyeMessage(oculumFallenEyeLifeStatus(eye));
      return;
    }
    // Puoi evocare più Occhi. Il primo non costa nulla; una spesa e il
    // mantenimento iniziano soltanto quando ne chiami un altro mentre uno è
    // già presente.
    final hasAnotherActiveEye = _activeFallenEyeOwnerCount(eye) > 0;
    if (hasAnotherActiveEye && !_spendFallenEyeSummonResource(eye)) return;
    if (!hasAnotherActiveEye) eye['summonPayment'] = 'nessuno';
    if (!_spendFallenEyeSummonAction(eye, 'evocare')) return;
    await activateFallenEye(eye);
    if (!readBoolValue(eye['active'])) return;
    final bondBefore = oculumFallenEyeBond(eye);
    oculumFallenEyeGrantSummonBond(eye);
    if (oculumFallenEyeOriginalRarity(eye) == 'oculum') {
      final previousMilestone = max(
        bondBefore ~/ 30,
        readIntValue(eye['bondXpMilestone']),
      );
      final milestone = oculumFallenEyeBond(eye) ~/ 30;
      final reward = max(0, milestone - previousMilestone) * 10;
      eye['bondXpMilestone'] = max(previousMilestone, milestone);
      if (reward > 0) {
        final ownerIndex = schedePersonaggio.indexWhere(
          (sheet) =>
              '${sheet['sheetTag'] ?? ''}' == '${eye['ownerSheetId'] ?? ''}',
        );
        if (ownerIndex == schedaCorrente) {
          aggiungiLog(
            applicaEsperienzaFlat(reward, motivo: 'Legame Occhio Oculum'),
          );
        } else if (ownerIndex >= 0) {
          final owner = schedePersonaggio[ownerIndex];
          owner['exp'] = '${readIntValue(owner['exp']) + reward}';
        }
      }
    }
    _touchFallenEyes();
    await salvaDati();
    if (currentCombatIsActive()) {
      final ownerTag = '${eye['ownerSheetId'] ?? ''}';
      final summonedTag = '${eye['summonedSheetTag'] ?? ''}';
      final normalizedOwnerTag = normalizeOculumFriendTag(
        ownerTag,
      ).toUpperCase();
      final localOwnerInTurnOrder = masterInitiativeTokens.any(
        (token) =>
            normalizeOculumFriendTag(
              '${token['sheetTag'] ?? token['id'] ?? ''}',
            ).toUpperCase() ==
            normalizedOwnerTag,
      );
      final sharedEncounter = oculumSelectSharedEncounter(
        realtimeEncounterSnapshots,
        sheetTag: ownerTag,
        selectedId: realtimeSelectedEncounterId,
      );
      final hasSharedEncounter =
          '${sharedEncounter['encounterId'] ?? ''}'.isNotEmpty;
      final summonedIndex = schedePersonaggio.indexWhere(
        (sheet) => '${sheet['sheetTag'] ?? ''}' == summonedTag,
      );
      if (summonedIndex >= 0 && localOwnerInTurnOrder) {
        if (realtimeIsMasterRole || realtimeService?.isConnected != true) {
          addSheetToMasterInitiative(summonedIndex, rollInitiative: true);
        } else if (hasSharedEncounter) {
          await joinSharedMasterEncounter(
            Map<String, dynamic>.from(sharedEncounter),
            sheetIndex: summonedIndex,
          );
        }
      } else if (summonedIndex >= 0 &&
          !realtimeIsMasterRole &&
          realtimeService?.isConnected == true &&
          hasSharedEncounter) {
        await joinSharedMasterEncounter(
          Map<String, dynamic>.from(sharedEncounter),
          sheetIndex: summonedIndex,
        );
      }
    }
    final rarity = '${eye['rarity'] ?? 'comune'}';
    if (!oculumFallenEyeCanLevel(rarity)) {
      _showFallenEyeSummonNotice(
        eye,
        summoned: true,
        detail: '${oculumFallenEyeLabel(rarity)} — EXP non disponibile.',
      );
      return;
    }
    final amount = oculumFallenEyeSummonXpForDifficulty(
      fallenEyeDifficulty(eye),
    );
    await grantFallenEyeXp(eye, amount: amount, source: 'summon_flat');
    setState(() {
      eye['lastSummonXp'] = amount;
      eye['lastSummonAt'] = DateTime.now().toIso8601String();
      _touchFallenEyes();
    });
    await salvaDati();
    _showFallenEyeSummonNotice(
      eye,
      summoned: true,
      detail: '+$amount EXP • ${oculumFallenEyeLabel(rarity)}',
    );
  }

  /// Punto unico per l'EXP dell'Occhio. La sorgente rimane nel salvataggio per
  /// audit e non viene usata dalla UI per riassegnare premi al riavvio.
  Future<void> grantFallenEyeXp(
    Map<String, dynamic> eye, {
    required int amount,
    required String source,
  }) async {
    if (amount <= 0 || !oculumFallenEyeCanLevel('${eye['rarity'] ?? ''}')) {
      return;
    }
    final data = Map<String, dynamic>.from(
      eye['sheetData'] as Map? ?? const {},
    );
    final nextXp = readIntValue(data['exp']) + amount;
    data['exp'] = '$nextXp';
    eye['sheetData'] = data;
    final sources = Map<String, dynamic>.from(
      eye['xpBySource'] as Map? ?? const {},
    );
    sources[source] = readIntValue(sources[source]) + amount;
    eye['xpBySource'] = sources;
    final activeIndex = schedePersonaggio.indexWhere(
      (x) => '${x['occhioCadutoId'] ?? ''}' == '${eye['id']}',
    );
    if (activeIndex >= 0) schedePersonaggio[activeIndex]['exp'] = '$nextXp';
    _touchFallenEyes();
  }

  /// Trasferimento esplicito fuori o dentro combattimento. La fonte proprietaria
  /// viene scalata una sola volta, mentre l'EXP flat non passa mai da qui.
  Future<void> grantFallenEyeOwnerXp(
    Map<String, dynamic> eye,
    int amount,
  ) async {
    if (amount <= 0 || !oculumFallenEyeCanLevel('${eye['rarity'] ?? ''}')) {
      return;
    }
    final owner = schedePersonaggio
        .where((x) => '${x['sheetTag']}' == '${eye['ownerSheetId']}')
        .toList();
    if (owner.isEmpty) {
      _fallenEyeMessage('Scheda proprietaria non disponibile.');
      return;
    }
    final ownerSheet = owner.first;
    final available = readIntValue(ownerSheet['exp']);
    final transfer = min(amount, available);
    if (transfer <= 0) {
      _fallenEyeMessage('Il proprietario non ha EXP trasferibile.');
      return;
    }
    ownerSheet['exp'] = '${available - transfer}';
    await grantFallenEyeXp(eye, amount: transfer, source: 'owner');
    await salvaDati();
  }

  Future<void> cycleFallenEyeTheme(Map<String, dynamic> eye) async {
    final theme = Map<String, dynamic>.from(eye['theme'] as Map? ?? const {});
    final options = <Map<String, dynamic>>[
      {
        'primaryColor': const Color(0xFF3B82F6).toARGB32(),
        'secondaryColor': const Color(0xFF080B14).toARGB32(),
        'colorPreset': 'fallen_blue',
      },
      {
        'primaryColor': const Color(0xFFE03A3A).toARGB32(),
        'secondaryColor': const Color(0xFF160707).toARGB32(),
        'colorPreset': 'fallen_red',
      },
      {
        'primaryColor': const Color(0xFFE6D8BD).toARGB32(),
        'secondaryColor': const Color(0xFF08050B).toARGB32(),
        'colorPreset': 'classic_reliquary',
      },
    ];
    final current = '${theme['colorPreset'] ?? ''}';
    final index = options.indexWhere((x) => x['colorPreset'] == current);
    eye['theme'] = options[(index + 1) % options.length];
    _touchFallenEyes();
    await salvaDati();
  }

  Future<void> scegliImmagineOcchioCaduto(Map<String, dynamic> eye) async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      imageQuality: 90,
    );
    if (picked == null) return;
    final cropped = await mostraEditorCropEsagono(await picked.readAsBytes());
    if (cropped == null || cropped.isEmpty || !mounted) return;
    final encoded = base64Encode(cropped);
    setState(() {
      eye['portraitBase64'] = encoded;
      eye['portraitUpdatedAt'] = DateTime.now().toIso8601String();
      final data = Map<String, dynamic>.from(
        eye['sheetData'] as Map? ?? const {},
      );
      data['immaginePersonaggioBase64'] = encoded;
      eye['sheetData'] = data;
      final activeIndex = schedePersonaggio.indexWhere(
        (sheet) => '${sheet['occhioCadutoId'] ?? ''}' == '${eye['id']}',
      );
      if (activeIndex >= 0) {
        schedePersonaggio[activeIndex]['immaginePersonaggioBase64'] = encoded;
      }
      _touchFallenEyes();
    });
    await salvaDati();
  }

  Future<void> rimuoviImmagineOcchioCaduto(Map<String, dynamic> eye) async {
    setState(() {
      eye.remove('portraitBase64');
      eye.remove('portraitUpdatedAt');
      _touchFallenEyes();
    });
    await salvaDati();
  }

  Future<void> eliminaOcchioCaduto(Map<String, dynamic> eye) async {
    final name = '${eye['name'] ?? 'Occhio Caduto'}';
    setState(() {
      occhiCaduti.remove(eye);
      _touchFallenEyes();
      risultato = 'Occhio Caduto rimosso: $name.';
      aggiungiLog(risultato);
    });
    await salvaDati();
  }

  Future<void> deactivateFallenEye(Map<String, dynamic> eye) async {
    salvaSchedaCorrenteInMemoria();
    final id = '${eye['id']}';
    var index = schedePersonaggio.indexWhere(
      (x) => '${x['occhioCadutoId'] ?? ''}' == id,
    );
    // Alcuni salvataggi precedenti possiedono solo il tag evocato: usalo come
    // secondo riferimento, così Disevoca resta affidabile anche dopo riordini
    // o una sincronizzazione RealTime.
    if (index < 0) {
      final summonedTag = '${eye['summonedSheetTag'] ?? ''}'.trim();
      if (summonedTag.isNotEmpty) {
        index = schedePersonaggio.indexWhere(
          (sheet) =>
              '${sheet['sheetTag'] ?? ''}' == summonedTag &&
              readBoolValue(sheet['occhioCaduto']),
        );
      }
    }
    if (index >= 0) {
      if (index == schedaCorrente && schedePersonaggio.length > 1) {
        await cambiaSchedaPersonaggio(index == 0 ? 1 : 0);
      }
      setState(() {
        // Conserva ogni modifica fatta all'Occhio prima di liberare lo slot.
        final releasedSheet = _cloneJsonMap(schedePersonaggio[index]);
        eye['sheetData'] = releasedSheet;
        final tag = sheetTagAt(index);
        if (readBoolValue(eye['usesBlankSummonSlot'])) {
          final previous = schedePersonaggio[index];
          final blank = statoVuotoPersonaggio();
          blank['id'] = previous['id'] ?? '';
          blank['sheetTag'] = previous['sheetTag'] ?? '';
          schedePersonaggio[index] = blank;
        } else {
          schedePersonaggio.removeAt(index);
        }
        final before = eye['summonSlotPlacementBefore'];
        if (before is Map) {
          final placement = before['placement'];
          if (before['tag'] == tag && placement is Map) {
            sheetSidebarPlacements[tag] = Map<String, dynamic>.from(placement);
          } else {
            sheetSidebarPlacements.remove(tag);
          }
          sheetSidebarRevision.value++;
        }
      });
    }
    // Anche se lo slot è stato già rimosso (vecchio salvataggio/sync), lo
    // stato persistente deve sempre passare a disevocato.
    setState(() {
      eye['active'] = false;
      _removeFallenEyeToken(id);
      _releaseFallenEyeOwnerBonuses(eye);
      eye.remove('summonSlotPlacementBefore');
      eye['summonedSheetTag'] = '';
      _touchFallenEyes();
    });
    await salvaDati();
  }

  void _releaseFallenEyeOwnerBonuses(Map<String, dynamic> eye) {
    final bonuses = eye.remove('summonStatBonuses');
    if (bonuses is! Map || bonuses.isEmpty) return;
    final ownerIndex = localSheetIndexForOculumTag(
      '${eye['ownerSheetId'] ?? ''}',
    );
    if (ownerIndex < 0 ||
        readBoolValue(schedePersonaggio[ownerIndex]['realtimeSharedSheet'])) {
      return;
    }
    applyFallenEyeOwnerBonuses(
      ownerIndex,
      bonuses.map((key, value) => MapEntry('$key', readIntValue(value))),
      multiplier: -1,
    );
  }

  Future<void> dismissFallenEye(Map<String, dynamic> eye) async {
    if (!readBoolValue(eye['active'])) return;
    if (!_spendFallenEyeSummonAction(eye, 'disevocare')) return;
    await deactivateFallenEye(eye);
    _showFallenEyeSummonNotice(
      eye,
      summoned: false,
      detail: 'L’Occhio torna nell’ombra.',
    );
  }

  /// Il riposo appartiene alla scheda del proprietario: l'Occhio recupera
  /// soltanto fuori evocazione e soltanto se la rarità glielo permette.
  String rigeneraOcchiCadutiDelProprietarioDaRiposo({required bool lungo}) {
    final ownerId = sheetTagAt(schedaCorrente);
    final recovered = <String>[];
    final restId = '${ownerId}_${DateTime.now().microsecondsSinceEpoch}';
    for (final eye in occhiCaduti) {
      if (lungo &&
          eye['ownerSheetId'] == ownerId &&
          oculumFallenEyeIsDead(eye)) {
        final data = eye['sheetData'] as Map? ?? const {};
        final maximumHp = data.isEmpty
            ? max(1, readIntValue(eye['deathMaxHp'], fallback: 1))
            : oculumSheetHpMaximum(Map<String, dynamic>.from(data));
        if (oculumFallenEyeRebirthOnOwnerRest(
          eye,
          ownerSheetId: ownerId,
          restEventId: restId,
          maximumHp: maximumHp,
        )) {
          for (var index = 0; index < schedePersonaggio.length; index++) {
            if (schedePersonaggio[index]['occhioCadutoId'] == eye['id']) {
              schedePersonaggio[index] = {
                ...schedePersonaggio[index],
                'currentHp': '${eye['currentHp']}',
                'feriteMorte': 0,
                'personaggioCaduto': false,
              };
            }
          }
          recovered.add('${eye['name']}: Rinascita al 10% Vita');
        }
        continue;
      }
      if ('${eye['ownerSheetId'] ?? ''}' != ownerId ||
          readBoolValue(eye['active']) ||
          oculumFallenEyeIsDead(eye) ||
          !oculumFallenEyeCanRegenerate('${eye['rarity'] ?? 'comune'}')) {
        continue;
      }
      final maximum = max(
        1,
        readIntValue(
          eye['integrityMax'],
          fallback: readIntValue(eye['integrityCurrent'], fallback: 1),
        ),
      );
      final current = readIntValue(eye['integrityCurrent']).clamp(0, maximum);
      final next = oculumFallenEyeRestIntegrityRecoveredValue(
        current: current.toInt(),
        maximum: maximum,
        longRest: lungo,
        rarity: '${eye['rarity'] ?? 'comune'}',
      );
      if (next == current) continue;
      eye['integrityCurrent'] = next;
      eye['integrityMax'] = maximum;
      recovered.add('${eye['name']} +${next - current}');
    }
    if (recovered.isNotEmpty) _touchFallenEyes();
    return recovered.isEmpty
        ? ''
        : 'Occhi dei Caduti disevocati: ${recovered.join(', ')} Integrità.';
  }

  /// Viene chiamato dalle regole di morte, non dalla UI: la perdita resta
  /// scritta nella collezione anche se la scheda evocata viene poi rimossa.
  void segnaFallenEyeMortoDaScheda(Map<String, dynamic> sheet) {
    final id = '${sheet['occhioCadutoId'] ?? ''}'.trim();
    if (id.isEmpty) return;
    final eye = fallenEyeForId(id);
    if (eye == null || oculumFallenEyeIsDead(eye)) return;
    final sheetIndex = schedePersonaggio.indexWhere(
      (item) => item['occhioCadutoId'] == id,
    );
    eye['deathMaxHp'] = sheetIndex >= 0
        ? sheetMaxHpForDeathAt(sheetIndex)
        : oculumSheetHpMaximum(sheet);
    eye['perdutoPerSempre'] = true;
    eye['perdutoIl'] = DateTime.now().toIso8601String();
    eye['deathWounds'] = 3;
    eye['currentHp'] = 0;
    eye['active'] = false;
    final data = Map<String, dynamic>.from(eye['sheetData'] as Map? ?? sheet);
    data['currentHp'] = '0';
    data['feriteMorte'] = 3;
    data['personaggioCaduto'] = false;
    eye['sheetData'] = data;
    _releaseFallenEyeOwnerBonuses(eye);
    _touchFallenEyes();
    programmaSalvataggio();
  }

  /// Chiamato dal salvataggio della scheda: la collezione legge sempre lo stesso
  /// ID e riceve l'ultimo snapshot, senza salvare tutte le altre schede.
  bool syncFallenEyeFromSheet(
    Map<String, dynamic> sheet, {
    Map<String, dynamic>? previous,
    bool updateControllers = true,
  }) {
    final id = '${sheet['occhioCadutoId'] ?? ''}';
    if (id.isEmpty) {
      if (previous == null ||
          _fallenEyeStatFields.keys.any(
            (stat) => readIntValue(previous[stat]) != readIntValue(sheet[stat]),
          )) {
        refreshFallenEyesForOwner(
          sheet,
          updateVisible: !updateControllers,
          shareChanges: true,
        );
      }
      return false;
    }
    final eye = fallenEyeForId(id);
    if (eye == null) return false;
    if (oculumFallenEyeIsDead(eye)) {
      sheet['currentHp'] = '0';
      sheet['feriteMorte'] = 3;
    }
    final changed = oculumFallenEyeProjectOwnerStats(
      eye,
      sheet,
      _fallenEyeOwnerBaseStats(eye),
      captureEdits: true,
    );
    if (changed && updateControllers) {
      _applyFallenEyeStatsToCurrentControllers(sheet);
    }
    eye['sheetData'] = _cloneJsonMap(sheet);
    eye['name'] = '${sheet['nome'] ?? eye['name']}';
    if (readIntValue(sheet['feriteMorte']) >= 3 &&
        readIntValue(sheet['currentHp']) <= 0) {
      segnaFallenEyeMortoDaScheda(sheet);
    }
    _touchFallenEyes();
    return changed;
  }

  /// Older saves only kept the Common penalty as text. On their first summon,
  /// give that text a concrete, persistent effect before copying the sheet.
  void _ensureCommonEyeMalusApplied(Map<String, dynamic> eye) {
    if ('${eye['rarity'] ?? 'comune'}' != 'comune' ||
        readBoolValue(eye['commonMalusApplied'])) {
      return;
    }
    var effect = '${eye['commonMalusEffect'] ?? ''}';
    if (effect.isEmpty) {
      final legacy = '${eye['commonMalus'] ?? ''}';
      effect = switch (legacy) {
        '-2 CM' => 'cm:-2',
        '-1 CM' => 'cm:-1',
        '-2 VC' => 'vc:-2',
        '-1 VC' => 'vc:-1',
        _ => oculumFallenEyeCommonMalusEffectForRoll(
          malusRoll: 4,
          statRoll: Random.secure().nextInt(
            oculumFallenEyeCommonStatKeys.length,
          ),
        ),
      };
    }
    final data = _cloneJsonMap(
      Map<String, dynamic>.from(eye['sheetData'] as Map? ?? const {}),
    );
    oculumFallenEyeApplyCommonMalus(data, effect);
    eye['sheetData'] = data;
    eye['commonMalusEffect'] = effect;
    eye['commonMalus'] = oculumFallenEyeCommonMalusLabel(effect);
    eye['commonMalusApplied'] = true;
  }

  /// Older Epic/Oculum Eyes receive their one low-percentage buff on the first
  /// summon. Reforged Eyes receive it immediately through the same path.
  void _ensureOculumEyeBuffApplied(Map<String, dynamic> eye) {
    if ('${eye['rarity'] ?? ''}' != 'oculum' ||
        readBoolValue(eye['oculumBuffApplied'])) {
      return;
    }
    var effect = '${eye['oculumBuffEffect'] ?? ''}';
    if (effect.isEmpty) {
      effect = oculumFallenEyeOculumBuffEffectForRoll(
        targetRoll: Random.secure().nextInt(
          oculumFallenEyeOculumBuffTargets.length,
        ),
        percentageRoll: Random.secure().nextInt(5),
      );
    }
    final data = _cloneJsonMap(
      Map<String, dynamic>.from(eye['sheetData'] as Map? ?? const {}),
    );
    final base = _oculumFallenEyeReadBaseStats(data);
    oculumFallenEyeApplyOculumBuff(data, effect);
    eye['sheetData'] = data;
    eye['oculumBuffEffect'] = effect;
    eye['oculumBuffApplied'] = true;
    eye['oculumRarityStatBonuses'] = _oculumFallenEyeOculumStatBonus(
      base,
      data,
    );
    final activeIndex = schedePersonaggio.indexWhere(
      (sheet) => '${sheet['occhioCadutoId'] ?? ''}' == '${eye['id']}',
    );
    if (activeIndex >= 0) schedePersonaggio[activeIndex] = _cloneJsonMap(data);
  }

  Future<void> reforgeFallenEye(Map<String, dynamic> eye) async {
    salvaSchedaCorrenteInMemoria();
    final current = '${eye['rarity'] ?? 'comune'}';
    final target = oculumFallenEyeNextRarity(current);
    final credits = readIntValue(eye['reforgeQuestCredits']);
    if (credits <= 0) {
      _fallenEyeMessage(
        'Reforge bloccato: serve una ricompensa Quest “tentativo di Reforge”.',
      );
      return;
    }
    if (target == null) {
      await grantFallenEyeXp(
        eye,
        amount: oculumFallenEyeEpicReforgeXp,
        source: 'epic_reforge',
      );
      setState(() {
        eye['reforgeQuestCredits'] = credits - 1;
        (eye['reforgeHistory'] as List).add({
          'at': DateTime.now().toIso8601String(),
          'from': current,
          'to': current,
          'kind': 'epic_xp',
          'xp': oculumFallenEyeEpicReforgeXp,
          'success': true,
        });
        _touchFallenEyes();
      });
      await salvaDati();
      _fallenEyeMessage(
        'REFORGE OCULUM (EPICO): +$oculumFallenEyeEpicReforgeXp EXP',
      );
      return;
    }
    final difficulty = fallenEyeDifficulty(eye);
    final failureStreak = readIntValue(eye['reforgeFailureStreak']);
    final baseChance = oculumFallenEyeReforgeChance(difficulty, target);
    final failureBonus = oculumFallenEyeReforgeFailureBonus(failureStreak);
    final chance = oculumFallenEyeReforgeChanceWithFailures(
      difficulty: difficulty,
      targetRarity: target,
      failureStreak: failureStreak,
    );
    final success = Random.secure().nextInt(100) < chance;
    setState(() {
      eye['reforgeQuestCredits'] = credits - 1;
      (eye['reforgeHistory'] as List).add({
        'at': DateTime.now().toIso8601String(),
        'from': current,
        'to': target,
        'difficulty': difficulty,
        'baseChance': baseChance,
        'failureBonus': failureBonus,
        'chance': chance,
        'failureStreakBefore': failureStreak,
        'success': success,
      });
      if (success) {
        eye.putIfAbsent(
          'originalRarity',
          () => oculumFallenEyeOriginalRarity(eye),
        );
        final previousData = eye['sheetData'] as Map;
        eye['uncappedBaseStats'] = _oculumFallenEyeUncappedBaseStats(
          eye,
          previousData,
        );
        eye['rarity'] = target;
        _restoreFallenEyeMonsterPowers(eye);
        oculumFallenEyeApplyInheritedPowers(eye);
        eye['reforgeFailureStreak'] = 0;
        if (current == 'comune') {
          final effect = '${eye['commonMalusEffect'] ?? ''}';
          if (readBoolValue(eye['commonMalusApplied']) && effect.isNotEmpty) {
            final data = _cloneJsonMap(
              Map<String, dynamic>.from(eye['sheetData'] as Map? ?? const {}),
            );
            if (!effect.startsWith('stat:') ||
                _fallenEyeOwnerBaseStats(eye) == null) {
              oculumFallenEyeApplyCommonMalus(data, effect, multiplier: -1);
            }
            eye['sheetData'] = data;
            final activeIndex = schedePersonaggio.indexWhere(
              (sheet) => '${sheet['occhioCadutoId'] ?? ''}' == '${eye['id']}',
            );
            if (activeIndex >= 0) {
              schedePersonaggio[activeIndex] = _cloneJsonMap(data);
            }
          }
          eye['commonMalusApplied'] = false;
          eye['commonMalusRemovedAt'] = DateTime.now().toIso8601String();
        }
        if (target == 'raro' && !readBoolValue(eye['rareAttributeEligible'])) {
          eye['rareAttributeEligible'] = oculumFallenEyeWinsRareAttributeRoll(
            Random.secure().nextInt(100),
          );
        }
        if (target == 'oculum') {
          final data = eye['sheetData'] as Map<String, dynamic>;
          oculumFallenEyeProjectOwnerStats(
            eye,
            data,
            null,
            restoreUncapped: true,
          );
          _ensureOculumEyeBuffApplied(eye);
        } else {
          _refreshFallenEyeStats(eye, includeActiveSheet: false);
        }
        final activeIndex = schedePersonaggio.indexWhere(
          (sheet) => '${sheet['occhioCadutoId'] ?? ''}' == '${eye['id']}',
        );
        if (activeIndex >= 0) {
          final data = _cloneJsonMap(eye['sheetData'] as Map<String, dynamic>);
          schedePersonaggio[activeIndex] = data;
          if (activeIndex == schedaCorrente) caricaStatoDaJson(data);
        }
      } else {
        eye['reforgeFailureStreak'] = failureStreak + 1;
      }
      _touchFallenEyes();
    });
    await salvaDati();
    if (success && target == 'raro') {
      await _chooseFallenEyeRareAttributeIfAvailable(eye);
    }
    _fallenEyeMessage(
      success
          ? 'REFORGE RIUSCITO: ${oculumFallenEyeLabel(target)}'
          : 'REFORGE FALLITO: il prossimo tentativo ha +$oculumFallenEyeReforgeFailureBonusPerAttempt% (serie ${failureStreak + 1}).',
    );
  }

  void _showFallenEyeSummonNotice(
    Map<String, dynamic> eye, {
    required bool summoned,
    required String detail,
  }) {
    final color = oculumFallenEyeColor('${eye['rarity'] ?? 'comune'}');
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: Colors.transparent,
        duration: const Duration(seconds: 4),
        action: summoned
            ? SnackBarAction(
                label: 'Apri scheda',
                onPressed: () {
                  final index = schedePersonaggio.indexWhere(
                    (sheet) => sheet['occhioCadutoId'] == eye['id'],
                  );
                  if (index >= 0) cambiaSchedaPersonaggio(index);
                },
              )
            : null,
        content: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: messenger.hideCurrentSnackBar,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF10121A),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: color.withValues(alpha: .9),
                width: 1.4,
              ),
              boxShadow: [
                BoxShadow(color: color.withValues(alpha: .22), blurRadius: 16),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    summoned ? Icons.visibility : Icons.visibility_off,
                    color: color,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        summoned
                            ? 'OCCHIO CADUTO EVOCATO'
                            : 'OCCHIO CADUTO DISEVOCATO',
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w900,
                          letterSpacing: .5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${eye['name'] ?? 'Occhio Caduto'} • $detail',
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _fallenEyeMessage(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  Widget fallenEyesPage() => ValueListenableBuilder<int>(
    valueListenable: fallenEyesRevision,
    builder: (context, _, _) {
      final owner = sheetTagAt(schedaCorrente);
      final ownerEyes = occhiCaduti
          .where((eye) => '${eye['ownerSheetId'] ?? ''}' == owner)
          .toList();
      final activeOwnerCount = ownerEyes
          .where(
            (eye) =>
                readBoolValue(eye['active']) && !oculumFallenEyeIsDead(eye),
          )
          .length;
      final eyes = ownerEyes.where((eye) {
        final name =
            '${eye['name'] ?? ''} ${eye['rarity'] ?? ''} ${eye['sourceClass'] ?? ''} ${oculumFallenEyeLifeStatus(eye)}'
                .toLowerCase();
        final dead = oculumFallenEyeIsDead(eye);
        final waiting =
            dead &&
            (oculumFallenEyeAwakened(eye) ||
                oculumFallenEyeRebirthsAvailable(eye) > 0);
        final lifeMatches = switch (fallenEyesLifeFilter) {
          'vivi' => !dead,
          'morti' => dead,
          'attesa' => waiting,
          'risvegliati' => oculumFallenEyeAwakened(eye),
          _ => true,
        };
        return lifeMatches &&
            (fallenEyesSearch.isEmpty ||
                name.contains(fallenEyesSearch.toLowerCase())) &&
            (fallenEyesRarityFilter == 'tutte' ||
                eye['rarity'] == fallenEyesRarityFilter) &&
            (fallenEyesActiveFilter == null ||
                readBoolValue(eye['active']) == fallenEyesActiveFilter);
      }).toList();
      if (fallenEyesBondSort) {
        eyes.sort(
          (a, b) => oculumFallenEyeBond(b).compareTo(oculumFallenEyeBond(a)),
        );
      }
      final deadCount = ownerEyes.where(oculumFallenEyeIsDead).length;
      return CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 220,
                        child: Text(
                          'Occhi dei Caduti',
                          style: TextStyle(
                            color: primaryColor,
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => _showCreateFallenEyeDialog(),
                        icon: const Icon(Icons.add),
                        label: const Text('Crea Occhio Caduto'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: copyCurrentSheetAsFallenEye,
                        icon: const Icon(Icons.copy_outlined),
                        label: const Text('Copia come Occhio'),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SizedBox(
                        width: 250,
                        child: TextField(
                          onChanged: (v) {
                            fallenEyesSearch = v;
                            _touchFallenEyes();
                          },
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.search),
                            hintText: 'Nome, rarità o stato',
                          ),
                        ),
                      ),
                      DropdownButton<String>(
                        value: fallenEyesRarityFilter,
                        items: ['tutte', ...oculumFallenEyeRarities]
                            .map(
                              (x) => DropdownMenuItem(
                                value: x,
                                child: Text(
                                  x == 'tutte'
                                      ? 'Tutte le rarità'
                                      : oculumFallenEyeLabel(x),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() {
                          fallenEyesRarityFilter = v ?? 'tutte';
                        }),
                      ),
                      FilterChip(
                        label: const Text('Attivi'),
                        selected: fallenEyesActiveFilter == true,
                        onSelected: (v) => setState(() {
                          fallenEyesActiveFilter = v ? true : null;
                        }),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${ownerEyes.length} Occhi · $activeOwnerCount evocati · $deadCount morti',
                      style: TextStyle(
                        color: primaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final entry in const {
                        'tutti': 'Tutti',
                        'vivi': 'Vivi',
                        'attesa': 'In attesa di Rinascita',
                        'morti': 'Morti',
                        'risvegliati': 'Risvegliati',
                      }.entries)
                        ChoiceChip(
                          label: Text(entry.value),
                          selected: fallenEyesLifeFilter == entry.key,
                          onSelected: (_) {
                            fallenEyesLifeFilter = entry.key;
                            _touchFallenEyes();
                          },
                        ),
                      FilterChip(
                        label: const Text('Legame più alto'),
                        selected: fallenEyesBondSort,
                        onSelected: (value) {
                          fallenEyesBondSort = value;
                          _touchFallenEyes();
                        },
                      ),
                    ],
                  ),
                ),
                if (eyes.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Nessun Occhio corrisponde ai filtri. Cambia ricerca o crea un nuovo Occhio.',
                    ),
                  ),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(12),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 440,
                mainAxisExtent: 430,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              delegate: SliverChildBuilderDelegate(
                (_, i) =>
                    _fallenEyeCard(eyes[i], activeOwnerEyes: activeOwnerCount),
                childCount: eyes.length,
                // Keep the editable Quest cards lazy, including on mobile.
                addAutomaticKeepAlives: false,
              ),
            ),
          ),
        ],
      );
    },
  );

  Future<void> _showCreateFallenEyeDialog({
    Map<String, dynamic>? editingEye,
  }) async {
    if (editingEye != null) salvaSchedaCorrenteInMemoria();
    var draft = _cloneJsonMap(
      editingEye == null
          ? schedePersonaggio[schedaCorrente]
          : Map<String, dynamic>.from(editingEye['sheetData'] as Map),
    );
    if (editingEye != null) {
      for (final entry in _oculumFallenEyeUncappedBaseStats(
        editingEye,
        draft,
      ).entries) {
        draft[entry.key] = '${entry.value}';
      }
    }
    final name = TextEditingController(text: '${draft['nome'] ?? ''}');
    final level = TextEditingController(text: '${draft['livello'] ?? '1'}');
    final hp = TextEditingController(text: '${draft['currentHp'] ?? ''}');
    final res = TextEditingController(text: '${draft['resilienza'] ?? ''}');
    final vol = TextEditingController(text: '${draft['volonta'] ?? ''}');
    final mat = TextEditingController(text: '${draft['materia'] ?? ''}');
    final ocu = TextEditingController(text: '${draft['oculum'] ?? ''}');
    final cm = TextEditingController(text: '${draft['cmRapido'] ?? ''}');
    final vc = TextEditingController(text: '${draft['attaccoRapido'] ?? ''}');
    String? selectedRarity = editingEye == null
        ? null
        : '${editingEye['rarity'] ?? 'comune'}';
    final artNames = <TextEditingController>[
      TextEditingController(),
      TextEditingController(),
      TextEditingController(),
    ];
    void loadDraft(Map<String, dynamic> source) {
      draft = _cloneJsonMap(source);
      name.text = '${draft['nome'] ?? ''}';
      level.text = '${draft['livello'] ?? '1'}';
      hp.text = '${draft['currentHp'] ?? ''}';
      res.text = '${draft['resilienza'] ?? ''}';
      vol.text = '${draft['volonta'] ?? ''}';
      mat.text = '${draft['materia'] ?? ''}';
      ocu.text = '${draft['oculum'] ?? ''}';
      cm.text = '${draft['cmRapido'] ?? ''}';
      vc.text = '${draft['attaccoRapido'] ?? ''}';
      final arts =
          (draft['fallenEyeOriginalArts'] ?? draft['arti'] ?? []) as List;
      for (var i = 0; i < artNames.length; i++) {
        artNames[i].text = i < arts.length && arts[i] is Map
            ? '${(arts[i] as Map)['nome'] ?? ''}'
            : '';
      }
    }

    loadDraft(draft);
    MonsterBookEntry? selectedMonster = oculumSavedMonsterBookEntryById(
      '${draft['monsterBookSourceId'] ?? editingEye?['sourceMonsterId'] ?? ''}',
    );
    Map<String, int> creationBaseStats() {
      if (selectedMonster != null) {
        return oculumMonsterCreationStats(selectedMonster!, 0);
      }
      final saved = draft['monsterBaseStats'];
      if (saved is Map) {
        return {
          for (final key in ['resilienza', 'volonta', 'materia', 'oculum'])
            key: readIntValue(saved[key]),
        };
      }
      // A manual source without base metadata supplies its own explicit base.
      return {
        for (final key in ['resilienza', 'volonta', 'materia', 'oculum'])
          key: readIntValue(draft[key]),
      };
    }

    final statControllers = <String, TextEditingController>{
      'resilienza': res,
      'volonta': vol,
      'materia': mat,
      'oculum': ocu,
    };
    var growthLevel = max(0, int.tryParse(level.text) ?? 0);
    Map<String, int> readSavedGrowth() {
      final saved = draft['fallenEyeLevelStatBonuses'];
      if (saved is Map) {
        return {
          for (final key in statControllers.keys)
            key: max(0, readIntValue(saved[key])),
        };
      }
      final base = creationBaseStats();
      // Existing manually allocated growth must not be awarded a second time.
      final target = oculumFallenEyeGrowthStats(growthLevel, base);
      final budget = target.values.fold<int>(0, (sum, value) => sum + value);
      final currentTotal = statControllers.values.fold<int>(
        0,
        (sum, controller) => sum + (int.tryParse(controller.text) ?? 0),
      );
      final baseTotal = base.values.fold<int>(0, (sum, value) => sum + value);
      var earned = (currentTotal - baseTotal).clamp(0, budget);
      if (earned == budget) return target;
      final inferred = <String, int>{};
      for (final key in statControllers.keys) {
        final value = min(
          earned,
          max(0, readIntValue(draft[key]) - (base[key] ?? 0)),
        );
        inferred[key] = value;
        earned -= value;
      }
      return inferred;
    }

    var appliedGrowth = readSavedGrowth();
    void updateLevelGrowth() {
      final nextLevel = int.tryParse(level.text);
      if (nextLevel == null || nextLevel < 0) return;
      final base = creationBaseStats();
      if (base.isEmpty) return;
      final nextGrowth = oculumFallenEyeGrowthStats(nextLevel, base);
      final oldRes = max(1, int.tryParse(res.text) ?? 1);
      for (final entry in statControllers.entries) {
        final current = int.tryParse(entry.value.text) ?? 0;
        entry.value.text =
            '${max(entry.key == 'resilienza' ? 1 : 0, current - (appliedGrowth[entry.key] ?? 0) + nextGrowth[entry.key]!)}';
      }
      final newRes = max(1, int.tryParse(res.text) ?? 1);
      // Preserve wounds and manual HP adjustments while updating the maximum.
      final oldMax =
          oldRes *
          oculumHpMultiplierForGrade(
            oculumGradeForLevel(growthLevel),
            level: growthLevel,
          );
      final newMax =
          newRes *
          oculumHpMultiplierForGrade(
            oculumGradeForLevel(nextLevel),
            level: nextLevel,
          );
      hp.text =
          '${max(0, (int.tryParse(hp.text) ?? oldMax) + newMax - oldMax)}';
      growthLevel = nextLevel;
      appliedGrowth = nextGrowth;
    }

    updateLevelGrowth();

    final accepted = await oculumShowDialogUntilClosed<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, dialogSetState) => AlertDialog(
          title: Text(
            editingEye == null
                ? 'Crea Occhio Caduto'
                : 'Modifica Occhio Caduto',
          ),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Compila liberamente oppure parti da una creatura già salvata. Il Monster Book non verrà mai modificato.',
                        ),
                      ),
                      IconButton.filled(
                        tooltip: 'Apri Monster Book',
                        icon: const Icon(Icons.menu_book),
                        onPressed: () async {
                          final picked = await _pickMonsterBookForFallenEye();
                          if (picked == null) return;
                          dialogSetState(() {
                            selectedMonster = picked;
                            loadDraft(
                              _fallenEyeSourceFromMonsterBook(
                                picked,
                                name: picked.nameIt,
                                level: max(0, int.tryParse(level.text) ?? 0),
                              ),
                            );
                            growthLevel = max(0, int.tryParse(level.text) ?? 0);
                            appliedGrowth = readSavedGrowth();
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    selectedMonster == null
                        ? 'Creazione manuale'
                        : 'Dal Monster Book: ${selectedMonster!.nameIt}',
                    style: TextStyle(
                      color: tertiaryColor,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(
                      labelText: 'Nome del mostro',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: level,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => dialogSetState(updateLevelGrowth),
                    decoration: InputDecoration(
                      labelText: 'Livello',
                      helperText:
                          'Grado automatico: ${gradoAutomaticoDaLivello(max(0, int.tryParse(level.text) ?? 0), false)}',
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String?>(
                    initialValue: selectedRarity,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Rarità',
                      helperText:
                          'Lascia “Casuale” per estrarla alla creazione.',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Casuale'),
                      ),
                      ...oculumFallenEyeRarities.map(
                        (rarity) => DropdownMenuItem<String?>(
                          value: rarity,
                          child: Text(oculumFallenEyeLabel(rarity)),
                        ),
                      ),
                    ],
                    onChanged: (value) =>
                        dialogSetState(() => selectedRarity = value),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    editingEye == null
                        ? 'Statistiche'
                        : 'Statistiche di origine',
                    style: TextStyle(
                      color: primaryColor,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 16,
                    children: [
                      SizedBox(
                        width: 130,
                        child: TextField(
                          controller: hp,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Vita'),
                        ),
                      ),
                      SizedBox(
                        width: 100,
                        child: TextField(
                          controller: res,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => dialogSetState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Resilienza',
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 100,
                        child: TextField(
                          controller: vol,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => dialogSetState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Volontà',
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 100,
                        child: TextField(
                          controller: mat,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => dialogSetState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Materia',
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 100,
                        child: TextField(
                          controller: ocu,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => dialogSetState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Oculum',
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 100,
                        child: TextField(
                          controller: cm,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'CM'),
                        ),
                      ),
                      SizedBox(
                        width: 100,
                        child: TextField(
                          controller: vc,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'VC'),
                        ),
                      ),
                    ],
                  ),
                  Builder(
                    builder: (_) {
                      final levelValue = max(0, int.tryParse(level.text) ?? 0);
                      final gradeValue = gradoAutomaticoDaLivello(
                        levelValue,
                        false,
                      );
                      final missing = oculumMonsterMissingStatPoints(
                        type: 'Mostro',
                        level: levelValue,
                        grade: gradeValue,
                        resilienza: int.tryParse(res.text) ?? 0,
                        volonta: int.tryParse(vol.text) ?? 0,
                        materia: int.tryParse(mat.text) ?? 0,
                        oculum: int.tryParse(ocu.text) ?? 0,
                        baseStats: creationBaseStats(),
                      );
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Crescita automatica: ${levelValue * 9} punti livello + ${gradeValue * 10} punti grado — mancano $missing punti. Le statistiche base (${creationBaseStats().values.fold<int>(0, (a, b) => a + b)} punti) non vengono conteggiate come crescita.',
                          style: TextStyle(
                            color: missing == 0
                                ? Colors.lightGreen
                                : Colors.amberAccent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Art originali',
                    style: TextStyle(
                      color: primaryColor,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < artNames.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: TextField(
                        controller: artNames[i],
                        decoration: InputDecoration(
                          labelText: 'Art ${i + 1}',
                          hintText: '???',
                        ),
                      ),
                    ),
                  Text(
                    'Lascia vuoto un campo per salvare un Art ancora sconosciuta: verrà mostrata come ???.',
                    style: TextStyle(color: Colors.grey.shade400),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(editingEye == null ? 'CREA' : 'SALVA MODIFICHE'),
            ),
          ],
        ),
      ),
    );
    if (accepted == true) {
      final parsedLevel = max(0, int.tryParse(level.text) ?? 1);
      draft.addAll({
        'monsterBaseStats': creationBaseStats(),
        'fallenEyeLevelStatBonuses': appliedGrowth,
        'nome': name.text.trim(),
        'livello': '$parsedLevel',
        'grado': '${gradoAutomaticoDaLivello(parsedLevel, false)}',
        'currentHp': '${max(1, int.tryParse(hp.text) ?? 1)}',
        'resilienza': '${max(1, int.tryParse(res.text) ?? 1)}',
        'currentResilienza': '${max(1, int.tryParse(res.text) ?? 1)}',
        'volonta': '${max(0, int.tryParse(vol.text) ?? 0)}',
        'currentVolonta': '${max(0, int.tryParse(vol.text) ?? 0)}',
        'materia': '${max(0, int.tryParse(mat.text) ?? 0)}',
        'currentMateria': '${max(0, int.tryParse(mat.text) ?? 0)}',
        'oculum': '${max(0, int.tryParse(ocu.text) ?? 0)}',
        'currentOculum': '${max(0, int.tryParse(ocu.text) ?? 0)}',
        'maxOculum': max(0, int.tryParse(ocu.text) ?? 0),
        'cmRapido': cm.text,
        'attaccoRapido': vc.text,
        'fallenEyeOriginalArts': [
          for (var i = 0; i < artNames.length; i++)
            {
              if (i < (draft['arti'] as List? ?? const []).length)
                ...Map<String, dynamic>.from((draft['arti'] as List)[i] as Map),
              'nome': artNames[i].text.trim(),
              'known': artNames[i].text.trim().isNotEmpty,
            },
        ],
      });
      if (editingEye == null) {
        await createFallenEyeFromSource(
          draft,
          name: name.text,
          rarity: selectedRarity,
        );
      } else {
        final rarity = selectedRarity ?? '${editingEye['rarity'] ?? 'comune'}';
        final originalStats = _oculumFallenEyeReadBaseStats(draft);
        final previous = editingEye['sheetData'] as Map;
        for (final entry in _fallenEyeStatFields.entries) {
          for (final key in [entry.key, entry.value.$1]) {
            if (previous.containsKey(key)) draft[key] = previous[key];
          }
        }
        if (previous.containsKey('maxOculum')) {
          draft['maxOculum'] = previous['maxOculum'];
        }
        final originalArts = (draft['fallenEyeOriginalArts'] as List)
            .whereType<Map>()
            .map((art) => Map<String, dynamic>.from(art))
            .toList();
        draft['arti'] = originalArts;
        draft['occhioCadutoId'] = editingEye['id'];
        draft['occhioCaduto'] = true;
        setState(() {
          editingEye['name'] = draft['nome'];
          editingEye['rarity'] = rarity;
          editingEye['uncappedBaseStats'] = originalStats;
          editingEye['originalArts'] = originalArts;
          editingEye['activeArts'] = originalArts
              .take(oculumFallenEyeEffectiveArtLimit(editingEye, rarity))
              .toList();
          editingEye['sheetData'] = _cloneJsonMap(draft);
          oculumFallenEyeApplyInheritedPowers(editingEye);
          final data = editingEye['sheetData'] as Map<String, dynamic>;
          oculumFallenEyeProjectOwnerStats(
            editingEye,
            data,
            _fallenEyeOwnerBaseStats(editingEye),
            restoreUncapped: oculumFallenEyeOwnerStatAllowance(rarity) == null,
          );
          final activeIndex = schedePersonaggio.indexWhere(
            (sheet) =>
                '${sheet['occhioCadutoId'] ?? ''}' == '${editingEye['id']}',
          );
          if (activeIndex >= 0) {
            final current = _cloneJsonMap(data);
            schedePersonaggio[activeIndex] = current;
            if (activeIndex == schedaCorrente) caricaStatoDaJson(current);
          }
          _touchFallenEyes();
        });
        await salvaDati();
        _fallenEyeMessage('Occhio Caduto modificato.');
      }
    }
    name.dispose();
    level.dispose();
    hp.dispose();
    res.dispose();
    vol.dispose();
    mat.dispose();
    ocu.dispose();
    cm.dispose();
    vc.dispose();
    for (final controller in artNames) {
      controller.dispose();
    }
  }

  Widget _fallenEyeCard(
    Map<String, dynamic> eye, {
    required int activeOwnerEyes,
  }) {
    final rarity = '${eye['rarity'] ?? 'comune'}';
    final color = oculumFallenEyeColor(rarity);
    final needsMaintenance = oculumFallenEyeNeedsMaintenance(activeOwnerEyes);
    final maintenanceDifficulty = oculumFallenEyeMaintenanceDifficulty(
      ownerEyeCount: activeOwnerEyes,
      failureStreak: readIntValue(eye['maintenanceFailureStreak']),
    );
    final paidWithWill = '${eye['summonPayment'] ?? 'oculum'}' == 'volonta';
    final data = Map<String, dynamic>.from(
      eye['sheetData'] as Map? ?? const {},
    );
    final image = decodedBase64ImageCached(
      '${eye['portraitBase64'] ?? data['immaginePersonaggioBase64'] ?? ''}',
    );
    final dead = oculumFallenEyeIsDead(eye);
    return GestureDetector(
      onTap: () => _showFallenEyeDetail(eye),
      onSecondaryTap: () => _showFallenEyeMenu(eye),
      onLongPress: () => _showFallenEyeMenu(eye),
      child: Card(
        color: dead ? const Color(0xFF25262B) : const Color(0xFF12141C),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: color, width: 1.5),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Stack(
                      children: [
                        // Il ritratto è la pupilla: l'Occhio Oculum rimane
                        // disegnato dietro e la foto resta esagonale, come nella
                        // scheda principale, senza creare una miniatura quadrata.
                        SizedBox(
                          width: 76,
                          height: 76,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Image.asset(
                                'assets/icon/oculum_eye.png',
                                width: 76,
                                height: 76,
                                fit: BoxFit.contain,
                              ),
                              if (image != null)
                                ClipPath(
                                  clipper: const HexagonClipper(),
                                  child: Image.memory(
                                    image,
                                    width: 54,
                                    height: 54,
                                    // Mostra tutto il ritratto senza zoomarlo o
                                    // degradarlo dopo il salvataggio.
                                    fit: BoxFit.contain,
                                    filterQuality: FilterQuality.high,
                                    cacheWidth: 152,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Positioned(
                          right: -4,
                          bottom: -4,
                          child: IconButton.filledTonal(
                            tooltip: 'Sostituisci immagine',
                            icon: const Icon(Icons.add_a_photo, size: 17),
                            onPressed: () => scegliImmagineOcchioCaduto(eye),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${eye['name']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            oculumFallenEyeLabel(rarity),
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Origine: ${eye['sourceClass'] ?? oculumFallenEyeSourceClass(data)}',
                          ),
                          Text('Difficoltà: ${fallenEyeDifficulty(eye)}'),
                          Text(
                            'Vita ${data['currentHp'] ?? 0}  •  Integrità ${eye['integrityCurrent']}/${eye['integrityMax']}',
                          ),
                          if ('${eye['oculumBuffEffect'] ?? ''}'.isNotEmpty)
                            Text(
                              'RISVEGLIO OCULUM: ${oculumFallenEyeOculumBuffLabel('${eye['oculumBuffEffect']}')}',
                              style: const TextStyle(
                                color: Color(0xFFB58CFF),
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          if ('${eye['rareAttribute'] ?? ''}'.isNotEmpty)
                            Text(
                              'ATTRIBUTO RARO: ${oculumFallenEyeRareAttributeLabel('${eye['rareAttribute']}')} +${readIntValue(eye['rareAttributeBonus'])}',
                              style: const TextStyle(
                                color: Colors.amberAccent,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          Text(
                            dead
                                ? 'MORTO${oculumFallenEyeAwakened(eye) ? ' · RISVEGLIATO' : ''}'
                                : readBoolValue(eye['active'])
                                ? 'EVOCATO'
                                : 'DISEVOCATO',
                            style: TextStyle(
                              color: oculumFallenEyeIsDead(eye)
                                  ? Colors.redAccent
                                  : readBoolValue(eye['active'])
                                  ? Colors.lightGreen
                                  : Colors.grey,
                            ),
                          ),
                          if (needsMaintenance)
                            Text(
                              paidWithWill
                                  ? 'TENUTA: ${readIntValue(eye['willMaintenanceDebt'])} tiro Vita • DT $maintenanceDifficulty'
                                  : 'TENUTA: Oculum/Manifestazione • DT $maintenanceDifficulty',
                              style: TextStyle(
                                color: readBoolValue(eye['active'])
                                    ? Colors.amberAccent
                                    : Colors.grey,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            )
                          else
                            const Text(
                              'TENUTA STABILE — un solo Occhio',
                              style: TextStyle(
                                color: Colors.lightGreen,
                                fontSize: 12,
                              ),
                            ),
                          const SizedBox(height: 6),
                          Text(
                            'Art ${(eye['activeArts'] as List? ?? []).length}/${oculumFallenEyeEffectiveArtLimit(eye, rarity)}',
                          ),
                          if (oculumFallenEyeCanLevel(rarity))
                            Text(
                              'Lv ${data['livello'] ?? 0} • EXP ${data['exp'] ?? 0}',
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Legame ${oculumFallenEyeBond(eye)} / 1000',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: oculumFallenEyeBond(eye) / 1000,
                  color: color,
                  backgroundColor: color.withValues(alpha: .12),
                  minHeight: 6,
                ),
                const SizedBox(height: 6),
                Text(
                  dead
                      ? (oculumFallenEyeAwakened(eye) ||
                                oculumFallenEyeRebirthsAvailable(eye) > 0
                            ? 'RINASCITA AL PROSSIMO RIPOSO LUNGO'
                            : 'NESSUNA RINASCITA DISPONIBILE')
                      : oculumFallenEyeAwakened(eye)
                      ? 'Rinascite illimitate · al Riposo Lungo del proprietario'
                      : 'Soglie Legame 300 / 600 / 900 · Rinascite disponibili: ${oculumFallenEyeRebirthsAvailable(eye)}',
                  style: const TextStyle(fontSize: 12),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    if (!dead)
                      OutlinedButton.icon(
                        onPressed: () => readBoolValue(eye['active'])
                            ? dismissFallenEye(eye)
                            : summonFallenEye(eye),
                        icon: Icon(
                          readBoolValue(eye['active'])
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        label: Text(
                          readBoolValue(eye['active']) ? 'Disevoca' : 'Evoca',
                        ),
                      ),
                    TextButton.icon(
                      onPressed: () => _showFallenEyeMenu(eye),
                      icon: const Icon(Icons.more_horiz),
                      label: const Text('Gestisci'),
                    ),
                  ],
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(10, 7, 10, 9),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .10),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: color.withValues(alpha: .55)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.auto_awesome, size: 17, color: color),
                          const SizedBox(width: 6),
                          const Expanded(
                            child: Text(
                              'QUEST REFORGE',
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                          ),
                          Text(
                            'Tentativi: ${readIntValue(eye['reforgeQuestCredits'])}',
                            style: TextStyle(color: color, fontSize: 12),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      TextFormField(
                        key: ValueKey('fallen_eye_reforge_quest_${eye['id']}'),
                        initialValue: '${eye['reforgeQuestNote'] ?? ''}',
                        minLines: 1,
                        maxLines: 2,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText:
                              'Scrivi qui cosa serve per tentare il Reforge',
                        ),
                        onChanged: (value) {
                          eye['reforgeQuestNote'] = value;
                          programmaSalvataggio();
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showFallenEyeMenu(Map<String, dynamic> eye) => showModalBottomSheet(
    context: context,
    builder: (_) => SafeArea(
      child: Wrap(
        children: [
          ListTile(
            leading: const Icon(Icons.edit),
            title: const Text('Modifica'),
            onTap: () {
              Navigator.pop(context);
              _showCreateFallenEyeDialog(editingEye: eye);
            },
          ),
          ListTile(
            leading: const Icon(Icons.send_outlined),
            title: const Text('Invia Occhio Caduto'),
            subtitle: const Text(
              'Condivide una copia ad amici e Master RealTime senza trasferire né eliminare l’Occhio.',
            ),
            onTap: () {
              Navigator.pop(context);
              sendFallenEyeToRealtime(eye);
            },
          ),
          ListTile(
            leading: const Icon(Icons.copy_all_outlined),
            title: const Text('Copia nelle mie schede'),
            subtitle: const Text(
              'Crea una custodia separata nelle schede che scegli. Gli Occhi restano indipendenti e disevocati.',
            ),
            onTap: () {
              Navigator.pop(context);
              copyFallenEyeToAllOwnSheets(eye);
            },
          ),
          ListTile(
            leading: Icon(
              readBoolValue(eye['active'])
                  ? Icons.visibility_off
                  : Icons.visibility,
            ),
            title: Text(
              oculumFallenEyeIsDead(eye)
                  ? 'Morto — non evocabile'
                  : readBoolValue(eye['active'])
                  ? 'Disevoca Occhio Caduto'
                  : 'Evoca Occhio Caduto',
            ),
            subtitle: Text(
              oculumFallenEyeIsDead(eye)
                  ? 'La perdita è definitiva.'
                  : 'Usa 1 azione se il turno del proprietario è attivo; funziona anche senza.',
            ),
            onTap: () {
              Navigator.pop(context);
              if (oculumFallenEyeIsDead(eye)) return;
              readBoolValue(eye['active'])
                  ? dismissFallenEye(eye)
                  : summonFallenEye(eye);
            },
          ),
          if (readBoolValue(eye['active']) &&
              '${eye['summonPayment'] ?? 'oculum'}' == 'volonta' &&
              readIntValue(eye['willMaintenanceDebt']) > 0)
            ListTile(
              leading: const Icon(Icons.favorite_border),
              title: const Text('Tiro tenuta — Volontà'),
              subtitle: Text(
                '${readIntValue(eye['willMaintenanceDebt'])} debito/i da Vita persa • puoi usare anche Resistenza o Eco dalla scheda',
              ),
              onTap: () {
                Navigator.pop(context);
                tiraMantenimentoOcchioConVolonta(eye);
              },
            ),
          if (readBoolValue(eye['active']) &&
              oculumFallenEyeNeedsMaintenance(
                _activeFallenEyeOwnerCount(eye),
              ) &&
              '${eye['summonPayment'] ?? 'oculum'}' != 'volonta')
            ListTile(
              leading: const Icon(Icons.psychology_alt_outlined),
              title: const Text('Tenuta tramite Oculum / Manifestazione'),
              subtitle: Text(
                'Fai il tiro nella scheda proprietaria. DT ${oculumFallenEyeMaintenanceDifficulty(ownerEyeCount: _activeFallenEyeOwnerCount(eye), failureStreak: readIntValue(eye['maintenanceFailureStreak']))}; con un fallimento perdi 1 Oculum e hai il 50% di disevocazione.',
              ),
              onTap: () => Navigator.pop(context),
            ),
          ListTile(
            leading: const Icon(Icons.upgrade),
            title: Text(
              oculumFallenEyeNextRarity('${eye['rarity']}') == null
                  ? 'Reforge Oculum (Epico) — EXP'
                  : 'Reforge → ${oculumFallenEyeLabel(oculumFallenEyeNextRarity('${eye['rarity']}')!)}',
            ),
            subtitle: Text(
              oculumFallenEyeNextRarity('${eye['rarity']}') == null
                  ? 'Quest: ${readIntValue(eye['reforgeQuestCredits'])} tentativi • +$oculumFallenEyeEpicReforgeXp EXP'
                  : 'Quest: ${readIntValue(eye['reforgeQuestCredits'])} tentativi • Reforge ${oculumFallenEyeReforgeChanceWithFailures(difficulty: fallenEyeDifficulty(eye), targetRarity: oculumFallenEyeNextRarity('${eye['rarity']}')!, failureStreak: readIntValue(eye['reforgeFailureStreak']))}% (+${oculumFallenEyeReforgeFailureBonus(readIntValue(eye['reforgeFailureStreak']))}% dai fallimenti)',
            ),
            onTap: () {
              Navigator.pop(context);
              reforgeFallenEye(eye);
            },
          ),
          if (!readBoolValue(eye['active']) && !oculumFallenEyeIsDead(eye))
            ListTile(
              leading: const Icon(Icons.flash_on),
              title: const Text('Evoca e assegna EXP'),
              subtitle: Text(
                'Usa 1 azione solo se disponibile. ${oculumFallenEyeCanLevel('${eye['rarity']}') ? '+${oculumFallenEyeSummonXpForDifficulty(fallenEyeDifficulty(eye))} EXP flat' : 'Level Up bloccato dalla rarità'}',
              ),
              onTap: () {
                Navigator.pop(context);
                summonFallenEye(eye);
              },
            ),
          if (oculumFallenEyeCanLevel('${eye['rarity']}'))
            ListTile(
              leading: const Icon(Icons.account_balance),
              title: const Text('Usa 100 EXP del proprietario'),
              subtitle: const Text('Trasferimento esplicito con fonte OWNER'),
              onTap: () {
                Navigator.pop(context);
                grantFallenEyeOwnerXp(eye, 100);
              },
            ),
          ListTile(
            leading: const Icon(Icons.palette),
            title: const Text('Personalizza tema'),
            subtitle: Text(
              '${(eye['theme'] as Map?)?['colorPreset'] ?? 'tema scheda'}',
            ),
            onTap: () {
              Navigator.pop(context);
              cycleFallenEyeTheme(eye);
            },
          ),
          ListTile(
            leading: const Icon(Icons.add_a_photo),
            title: const Text('Sostituisci immagine'),
            subtitle: const Text('Prende il posto dell’occhio sulla carta.'),
            onTap: () {
              Navigator.pop(context);
              scegliImmagineOcchioCaduto(eye);
            },
          ),
          if ('${eye['portraitBase64'] ?? ''}'.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.hide_image_outlined),
              title: const Text('Ripristina occhio standard'),
              onTap: () {
                Navigator.pop(context);
                rimuoviImmagineOcchioCaduto(eye);
              },
            ),
          ListTile(
            leading: const Icon(Icons.delete_forever, color: Colors.redAccent),
            title: Text(
              oculumFallenEyeIsDead(eye)
                  ? 'Rimuovi Occhio morto'
                  : 'Elimina Occhio Caduto',
            ),
            subtitle: const Text(
              'Rimuove soltanto questo Occhio, non la scheda sorgente.',
            ),
            onTap: () {
              Navigator.pop(context);
              eliminaOcchioCaduto(eye);
            },
          ),
        ],
      ),
    ),
  );

  void _showFallenEyeDetail(Map<String, dynamic> eye) => showDialog<void>(
    context: context,
    builder: (dialog) {
      final rarity = '${eye['rarity']}';
      final target = oculumFallenEyeNextRarity(rarity);
      return AlertDialog(
        title: Text('${eye['name']} — OCCHIO CADUTO'),
        content: Text(
          'Origine: ${eye['sourceClass'] ?? oculumFallenEyeSourceClass(Map<String, dynamic>.from(eye['sheetData'] as Map? ?? const {}))}\nRarità: ${oculumFallenEyeLabel(rarity)}\nStato: ${oculumFallenEyeLifeStatus(eye)}\nLegame: ${oculumFallenEyeBond(eye)}/1000\nRinascite: ${oculumFallenEyeAwakened(eye) ? 'illimitate' : oculumFallenEyeRebirthsAvailable(eye)}\nEvoca/Disevoca: usa 1 azione solo se disponibile\nDifficoltà proprietaria: ${fallenEyeDifficulty(eye)}\nRigenerazione: ${oculumFallenEyeCanRegenerate(rarity) ? '✓' : '🔒'}\nArt: ${(eye['activeArts'] as List? ?? []).length}/${oculumFallenEyeEffectiveArtLimit(eye, rarity)}\nArt originali: ${((eye['originalArts'] as List? ?? []).map((art) {
            final item = art is Map ? art : const <String, dynamic>{};
            return item['known'] == false || '${item['nome'] ?? ''}'.trim().isEmpty ? '???' : '${item['nome']}';
          }).join(', '))}\nTecniche ereditate dal mostro: la rarità sblocca 0/1/2/3 Art. I Titoli del proprietario restano separati.\nLivelli: ${oculumFallenEyeCanLevel(rarity) ? '✓' : '🔒'}\nTitoli: ${oculumFallenEyeCanHaveTitles(rarity) ? '✓' : '🔒'}\nTema: ${(eye['theme'] as Map?)?['colorPreset'] ?? 'tema scheda'}${oculumFallenEyeCanLevel(rarity) ? '\nEXP: ${(eye['sheetData'] as Map?)?['exp'] ?? 0} • ultima evocazione +${eye['lastSummonXp'] ?? 0}' : ''}${target == null ? '\nReforge Oculum (Epico): +$oculumFallenEyeEpicReforgeXp EXP per tentativo Quest.' : '\nReforge $rarity → $target: ${oculumFallenEyeReforgeChanceWithFailures(difficulty: fallenEyeDifficulty(eye), targetRarity: target, failureStreak: readIntValue(eye['reforgeFailureStreak']))}% (base ${oculumFallenEyeReforgeChance(fallenEyeDifficulty(eye), target)}% + ${oculumFallenEyeReforgeFailureBonus(readIntValue(eye['reforgeFailureStreak']))}% fallimenti)'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Chiudi'),
          ),
        ],
      );
    },
  );
}
