part of '../../main.dart';

/// Tipi base disponibili nell'editor guidato di Skill e Art.
///
/// Le stringhe sono intenzionalmente stabili: fanno parte del JSON additivo e
/// non dipendono dalla lingua visualizzata nell'interfaccia.
const List<String> oculumStructuredEffectTypes = <String>[
  'danno',
  'danno_percentuale',
  'costrutto',
  'evocazione',
  'tiro_sottotratto',
  'difesa',
  'difesa_percentuale',
  'cura',
  'modifica_statistica',
  'modifica_sottotratto',
  'velocita',
  'forza',
  'scudo',
  'hp_temporanei',
  'rimuovi_vita',
  'rimuovi_oculum',
  'rimuovi_azioni',
  'rimuovi_reazioni',
  'rimuovi_reazioni_rapide',
  'aggiungi_reazioni',
  'aggiungi_reazioni_rapide',
  'consumo_risorsa',
  'conversione_risorsa',
  'stato',
  'elemental_resistance',
  'planar',
  'preparazione',
];

// An explicit target, never inferred from a title or a legacy summon.
const _personalCloneTarget = 'clone_personale';

const _structuredSummonNames = <String, (String, String)>{
  'clone_ombra': ('Clone d’ombra', 'Shadow Clone'),
  _personalCloneTarget: ('Clone · 10% Vita', 'Clone · 10% HP'),
  'patalpa_compagno': ('Patalpa compagno', 'Patalpa Companion'),
  'un_vecchio_amore': ('Un vecchio amore', 'An Old Love'),
  oculumMutantRatSummon: ('Topolini dagli occhi verdi', 'Green-Eyed Rat Pups'),
};

int oculumTargetPercentageDamage({
  required int percent,
  required int hp,
  required int temporaryHp,
  required int shield,
  required int oculumShield,
  bool bypassShields = false,
}) =>
    ((max(0, hp) +
                max(0, temporaryHp) +
                (bypassShields ? 0 : max(0, shield) + max(0, oculumShield))) *
            percent.abs() /
            100)
        .floor();

int oculumDamageWithPercentage(int damage, int percent) =>
    max(0, (max(0, damage) * (100 + max(-100, percent)) / 100).round());

/// Solo queste chiavi possono rappresentare un costo strutturato.
///
/// I riferimenti ai sottotratti sono di sola lettura. Il costo Fortuna
/// consuma esclusivamente la riserva di Fortuna magica.
const List<String> oculumEffectConsumableResourceKeys = <String>[
  'ki_mortale',
  'oculum',
  'obser',
  'follia',
  'fortuna',
  'hp',
  'scudo',
  'scudo_oculum',
  'vita',
  'azioni',
  'reazioni',
  'reazioni_rapide',
  'utilizzi_skill',
  'materia',
  'volonta',
  'resilienza',
  'nessuna',
];

int oculumAutomaticAshFreeTurns(int level) {
  return 6 + (max(0, level) ~/ 6) * 2;
}

int oculumAutomaticAshChancePercent({
  required int turn,
  required String difficulty,
  int level = 0,
  bool underStress = false,
}) {
  final freeTurns = oculumAutomaticAshFreeTurns(level);
  if (turn <= freeTurns) return 0;
  final step = turn - freeTurns - 1;
  final normalized = normalizeTemporaryOculumDifficulty(difficulty);
  final (base, increase, cap) = switch (normalized) {
    'facile' => (5, 5, 50),
    'difficile' => (15, 10, 90),
    'oculum' => (20, 12, 100),
    _ => (10, 7, 70),
  };
  return min(100, min(cap, base + step * increase) + (underStress ? 15 : 0));
}

const int oculumUnderStressAshChanceBonus = 15;
const int oculumArtIntegrityBreakAshChancePercent = 50;

class OculumStressConsumptionResult {
  const OculumStressConsumptionResult({
    required this.awards,
    required this.remainder,
  });

  final int awards;
  final int remainder;
}

OculumStressConsumptionResult oculumStressConsumptionProgress({
  required int current,
  required int consumed,
  required int level,
  required bool underStress,
}) {
  if (!underStress || consumed <= 0) {
    return OculumStressConsumptionResult(awards: 0, remainder: max(0, current));
  }
  final threshold = max(1, level + 1);
  final total = max(0, current) + consumed;
  return OculumStressConsumptionResult(
    awards: total ~/ threshold,
    remainder: total % threshold,
  );
}

List<int> oculumCrossedHpQuarterThresholds({
  required int before,
  required int after,
  required int maximum,
}) {
  if (maximum <= 0 || after >= before) return const <int>[];
  final beforePercent = (before.clamp(0, maximum) * 100) / maximum;
  final afterPercent = (after.clamp(0, maximum) * 100) / maximum;
  return <int>[
    for (final threshold in const <int>[75, 50, 25, 0])
      if (beforePercent > threshold && afterPercent <= threshold) threshold,
  ];
}

int oculumHpLossAshChancePercent({
  required int remainingPercent,
  required String difficulty,
  bool underStress = false,
}) {
  final normalized = normalizeTemporaryOculumDifficulty(difficulty);
  final base = switch (normalized) {
    'facile' => 5,
    'difficile' => 20,
    'oculum' => 30,
    _ => 10,
  };
  final safeRemaining = remainingPercent.clamp(0, 75);
  final severityBonus = ((75 - safeRemaining) ~/ 25) * 10;
  return min(
    100,
    base + severityBonus + (underStress ? oculumUnderStressAshChanceBonus : 0),
  );
}

class OculumAbilityCooldown {
  OculumAbilityCooldown({
    this.amount = 0,
    this.unit = 'turni',
    this.startsReady = true,
    this.initialRemaining,
    int? remaining,
    this.outsideReadyAt,
    this.encounterKey = '',
    this.wingFlightActivationId = '',
  }) : _remaining = max(
         0,
         remaining ?? (startsReady ? 0 : (initialRemaining ?? amount)),
       );

  int amount;
  String unit;
  bool startsReady;
  final int? initialRemaining;
  int get openingDelay => startsReady
      ? 0
      : (initialRemaining ?? amount).clamp(0, max(0, amount)).toInt();
  int _remaining;
  DateTime? outsideReadyAt;
  String encounterKey;
  String wingFlightActivationId;

  int secondsRemaining({DateTime? now}) => outsideReadyAt == null
      ? max(0, _remaining) * 6
      : max(
          0,
          (outsideReadyAt!.difference(now ?? DateTime.now()).inMilliseconds /
                  1000)
              .ceil(),
        );

  int get remaining =>
      outsideReadyAt == null ? _remaining : (secondsRemaining() / 6).ceil();
  set remaining(int value) {
    _remaining = max(0, value);
    outsideReadyAt = null;
  }

  bool prepareOutsideCombat({DateTime? now}) {
    if (startsReady ||
        oculumTurnUnit(unit) != 'turni' ||
        amount <= 0 ||
        outsideReadyAt != null) {
      return false;
    }
    outsideReadyAt = (now ?? DateTime.now()).add(
      Duration(seconds: openingDelay * 6),
    );
    return true;
  }

  bool enterCombat(String key) {
    if (amount <= 0 || key.isEmpty || encounterKey == key) return false;
    encounterKey = key;
    if (!startsReady) {
      final prepared = outsideReadyAt;
      remaining = prepared == null ? openingDelay : remaining;
    } else if (outsideReadyAt != null) {
      remaining = remaining;
    }
    return true;
  }

  bool get ready => remaining <= 0;

  bool activate() {
    if (!ready) return false;
    remaining = max(0, amount);
    return true;
  }

  bool tick(String eventUnit) {
    if (remaining <= 0 ||
        oculumNormalizeText(eventUnit) != oculumNormalizeText(unit)) {
      return false;
    }
    remaining = max(0, remaining - 1);
    return true;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'amount': amount,
    'unit': unit,
    'startsReady': startsReady,
    if (initialRemaining != null) 'initialRemaining': openingDelay,
    'remaining': remaining,
    if (outsideReadyAt != null)
      'outsideReadyAt': outsideReadyAt!.toIso8601String(),
    if (encounterKey.isNotEmpty) 'encounterKey': encounterKey,
    if (wingFlightActivationId.isNotEmpty)
      'wingFlightActivationId': wingFlightActivationId,
  };

  factory OculumAbilityCooldown.fromJson(Map<String, dynamic> json) {
    return OculumAbilityCooldown(
      amount: max(0, readIntValue(json['amount'] ?? json['durata'])),
      unit: '${json['unit'] ?? json['unita'] ?? 'turni'}',
      startsReady: readBoolValue(
        json['startsReady'] ?? json['parteCarico'],
        fallback: true,
      ),
      initialRemaining: json.containsKey('initialRemaining')
          ? max(0, readIntValue(json['initialRemaining']))
          : null,
      remaining: json.containsKey('remaining') || json.containsKey('rimanente')
          ? max(0, readIntValue(json['remaining'] ?? json['rimanente']))
          : null,
      outsideReadyAt: DateTime.tryParse('${json['outsideReadyAt'] ?? ''}'),
      encounterKey: '${json['encounterKey'] ?? ''}',
      wingFlightActivationId: '${json['wingFlightActivationId'] ?? ''}',
    );
  }
}

List<OculumAbilityCooldown> oculumNormalizeCooldownsPerLevel(
  Iterable<OculumAbilityCooldown>? values,
) {
  final source = values?.toList(growable: false) ?? const [];
  return List<OculumAbilityCooldown>.generate(
    5,
    (index) => index < source.length
        ? OculumAbilityCooldown.fromJson(source[index].toJson())
        : OculumAbilityCooldown(),
  );
}

List<OculumAbilityCooldown> oculumReadCooldownsPerLevel(dynamic raw) {
  if (raw is! List) return oculumNormalizeCooldownsPerLevel(null);
  return oculumNormalizeCooldownsPerLevel(<OculumAbilityCooldown>[
    for (final value in raw)
      if (value is Map)
        OculumAbilityCooldown.fromJson(Map<String, dynamic>.from(value)),
  ]);
}

String oculumNormalizeEffectResource(dynamic raw) {
  final text = '$raw'.trim();
  if (text.contains('+') ||
      RegExp(r'^(item|material)\s*:', caseSensitive: false).hasMatch(text)) {
    return oculumNormalizeArtSkillCostResource(text);
  }
  final normalized = oculumNormalizeText('$raw').replaceAll(' ', '');
  switch (normalized) {
    case 'hp':
    case 'vita':
      return 'vita';
    case 'obser':
      return 'obser';
    case 'follia':
      return 'follia';
    case 'fortuna':
    case 'fortunamagica':
    case 'magicalluck':
      return 'fortuna';
    case 'scudo':
    case 'shield':
      return 'scudo';
    case 'scudooculum':
    case 'scudo_oculum':
    case 'oculumshield':
      return 'scudo_oculum';
    case 'azione':
    case 'azioni':
      return 'azioni';
    case 'reazione':
    case 'reazioni':
      return 'reazioni';
    case 'reazionerapida':
    case 'reazionirapide':
      return 'reazioni_rapide';
    case 'utilizzo':
    case 'utilizzi':
    case 'utilizziskill':
      return 'utilizzi_skill';
    case 'materia':
    case 'mat':
      return 'materia';
    case 'volonta':
    case 'vol':
    case 'volontà':
      return 'volonta';
    case 'resilienza':
    case 'res':
      return 'resilienza';
    case 'nessuna':
    case 'nessuno':
    case 'gratis':
      return 'nessuna';
    case 'oculum':
    case 'ocu':
      return 'oculum';
    case 'ki_mortale':
    case 'kimortale':
      return 'ki_mortale';
    default:
      return 'oculum';
  }
}

bool oculumIsConsumableEffectResource(
  String resource, {
  Iterable<HiddenEyeStat> subtraits = const <HiddenEyeStat>[],
}) {
  // The canonical cost draws only from the optional Fortune pool.
  // @Fortuna remains a read-only reference to the derived subtrait.
  if (resource.trim().toLowerCase() == 'fortuna') return true;
  if (resource.contains('@')) return false;
  final dynamicKey = oculumDynamicFormulaKey(resource);
  for (final stat in subtraits) {
    if (dynamicKey == oculumDynamicFormulaKey(stat.id) ||
        dynamicKey == oculumDynamicFormulaKey(stat.nome)) {
      return false;
    }
  }
  final normalized = oculumNormalizeArtSkillCostResource(resource);
  if (normalized.contains('+')) {
    return normalized
        .split('+')
        .every(
          (part) =>
              oculumIsConsumableEffectResource(part, subtraits: subtraits),
        );
  }
  if (normalized.startsWith('item:') || normalized.startsWith('material:')) {
    return normalized.substring(normalized.indexOf(':') + 1).isNotEmpty;
  }
  return oculumEffectConsumableResourceKeys.contains(normalized);
}

class OculumSkillCost {
  OculumSkillCost({
    String resource = 'oculum',
    this.amountExpression = '0',
    this.variable = false,
    this.minimum = 0,
    this.maximum = 0,
    this.perTurn = false,
    List<OculumSkillCost>? additionalCosts,
  }) : additionalCosts = List.of(additionalCosts ?? const []),
       resource = _oculumKnownConsumableResource(resource)
           ? oculumNormalizeEffectResource(resource)
           : resource.trim();

  final List<OculumSkillCost> additionalCosts;
  String resource;
  String amountExpression;
  bool variable;
  int minimum;
  int maximum;
  bool perTurn;

  bool isValid({Iterable<HiddenEyeStat> subtraits = const <HiddenEyeStat>[]}) {
    if (!oculumIsConsumableEffectResource(resource, subtraits: subtraits)) {
      return false;
    }
    if (additionalCosts.length > (resource == 'nessuna' ? 4 : 3) ||
        additionalCosts.any(
          (cost) =>
              cost.additionalCosts.isNotEmpty ||
              !cost.isValid(subtraits: subtraits),
        )) {
      return false;
    }
    final resources = [
      if (resource != 'nessuna') oculumNormalizeEffectResource(resource),
      ...additionalCosts
          .where((cost) => cost.resource != 'nessuna')
          .map((cost) => oculumNormalizeEffectResource(cost.resource)),
    ];
    if (resources.toSet().length != resources.length) return false;
    if (resource == 'nessuna') return true;
    if (variable && maximum > 0 && maximum < max(0, minimum)) return false;
    return amountExpression.trim().isNotEmpty || variable;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'resource': resource,
    'amountExpression': amountExpression,
    'variable': variable,
    'minimum': minimum,
    'maximum': maximum,
    'perTurn': perTurn,
    if (additionalCosts.isNotEmpty)
      'additionalCosts': additionalCosts.map((cost) => cost.toJson()).toList(),
  };

  factory OculumSkillCost.fromJson(Map<String, dynamic> json) {
    return OculumSkillCost(
      resource: '${json['resource'] ?? json['risorsa'] ?? 'oculum'}',
      amountExpression: '${json['amountExpression'] ?? json['valore'] ?? '0'}',
      variable: readBoolValue(json['variable'] ?? json['variabile']),
      minimum: max(0, readIntValue(json['minimum'] ?? json['minimo'])),
      maximum: max(0, readIntValue(json['maximum'] ?? json['massimo'])),
      perTurn: readBoolValue(json['perTurn'] ?? json['perTurno']),
      additionalCosts: [
        for (final cost
            in (json['additionalCosts'] as List? ?? const []).whereType<Map>())
          OculumSkillCost.fromJson({
            ...Map<String, dynamic>.from(cost),
            'additionalCosts': const [],
          }),
      ],
    );
  }
}

bool _oculumKnownConsumableResource(String raw) {
  final key = oculumNormalizeText(raw).replaceAll(' ', '');
  return <String>{
    'oculum',
    'fortuna',
    'hp',
    'scudo',
    'scudo_oculum',
    'vita',
    'azione',
    'azioni',
    'reazione',
    'reazioni',
    'reazionerapida',
    'reazionirapide',
    'utilizzo',
    'utilizzi',
    'utilizziskill',
    'materia',
    'scudooculum',
    'mat',
    'volonta',
    'vol',
    'resilienza',
    'res',
    'ocu',
    'nessuna',
    'nessuno',
    'gratis',
  }.contains(key);
}

class OculumStructuredEffect {
  OculumStructuredEffect({
    String? id,
    this.type = 'danno',
    this.sourceScrollGrade = 0,
    this.chargeOculumPerTurn = 0,
    this.chargeDamageSteps = const <int>[40, 80, 120, 180],
    this.target = '',
    this.resource = '',
    this.valueExpression = '0',
    this.mode = 'immediato',
    this.duration = '',
    this.durationUnit = 'turni',
    this.frequency = '',
    this.recipient = 'se_stesso',
    this.minimumTargets = 0,
    this.maximumTargets = 0,
    this.diceExpression = '',
    this.diceDestination = 'valore',
    this.includeLevel = false,
    this.includeGrade = false,
    this.gradeValue = 1,
    this.enabled = true,
    this.stackable = false,
    this.minimum,
    this.maximum,
    this.narrativeText = '',
    this.customDisplayText = '',
    this.activationOption = '',
    this.elementType = '',
    this.appliedState = '',
    this.bypassDefense = false,
    this.bypassShields = false,
    this.bypassResistance = false,
    this.shieldDamageBonusPercent = 0,
    this.damagePerTarget = false,
    this.killSource = false,
    this.allOpponents = false,
    this.criticalOnly = false,
    this.requiresHpDamage = false,
    this.minimumNaturalD20,
    this.scaleMonsterWeakOpen = false,
  }) : id = id?.trim().isNotEmpty == true
           ? id!.trim()
           : 'effect_${DateTime.now().microsecondsSinceEpoch}';

  String id;
  bool damagePerTarget;
  bool killSource;
  bool allOpponents;
  bool criticalOnly;
  bool requiresHpDamage;

  /// Optional attack die threshold for a target condition, independent of crits.
  int? minimumNaturalD20;
  bool scaleMonsterWeakOpen;
  String type;
  int sourceScrollGrade;
  int chargeOculumPerTurn;
  List<int> chargeDamageSteps;
  String target;
  String resource;
  String valueExpression;
  String mode;
  String duration;
  String durationUnit;
  String frequency;
  String recipient;
  int minimumTargets;
  int maximumTargets;
  String diceExpression;
  String diceDestination;
  bool includeLevel;
  bool includeGrade;
  double gradeValue;
  bool enabled;
  bool stackable;
  int? minimum;
  int? maximum;
  String narrativeText;
  String customDisplayText;
  String activationOption;
  String elementType;
  String appliedState;
  bool bypassDefense;
  bool bypassShields;
  bool bypassResistance;
  int shieldDamageBonusPercent;

  OculumStructuredEffect copyWithNewId() {
    return OculumStructuredEffect.fromJson(toJson())
      ..id = 'effect_${DateTime.now().microsecondsSinceEpoch}';
  }

  OculumStructuredEffect copyForNextForm() {
    return OculumStructuredEffect.fromJson(toJson());
  }

  bool get isEmpty =>
      type.trim().isEmpty ||
      (valueExpression.trim().isEmpty &&
          narrativeText.trim().isEmpty &&
          customDisplayText.trim().isEmpty);

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'type': type,
    if (sourceScrollGrade > 0) 'sourceScrollGrade': sourceScrollGrade,
    if (chargeOculumPerTurn > 0) 'chargeOculumPerTurn': chargeOculumPerTurn,
    if (chargeOculumPerTurn > 0) 'chargeDamageSteps': chargeDamageSteps,
    'target': target,
    'resource': resource,
    'valueExpression': valueExpression,
    'mode': mode,
    'duration': duration,
    'durationUnit': durationUnit,
    'frequency': frequency,
    'recipient': recipient,
    'minimumTargets': minimumTargets,
    'maximumTargets': maximumTargets,
    'diceExpression': diceExpression,
    'diceDestination': diceDestination,
    'includeLevel': includeLevel,
    'includeGrade': includeGrade,
    'gradeValue': gradeValue,
    'enabled': enabled,
    'stackable': stackable,
    if (minimum != null) 'minimum': minimum,
    if (maximum != null) 'maximum': maximum,
    'narrativeText': narrativeText,
    'customDisplayText': customDisplayText,
    'activationOption': activationOption,
    'elementType': elementType,
    'appliedState': appliedState,
    'bypassDefense': bypassDefense,
    'bypassShields': bypassShields,
    'bypassResistance': bypassResistance,
    if (criticalOnly) 'criticalOnly': true,
    if (requiresHpDamage) 'requiresHpDamage': true,
    if (minimumNaturalD20 != null) 'minimumNaturalD20': minimumNaturalD20,
    if (scaleMonsterWeakOpen) 'scaleMonsterWeakOpen': true,
    'shieldDamageBonusPercent': shieldDamageBonusPercent,
    'damagePerTarget': damagePerTarget,
    'killSource': killSource,
    'allOpponents': allOpponents,
  };

  factory OculumStructuredEffect.fromJson(Map<String, dynamic> json) {
    return OculumStructuredEffect(
      id: '${json['id'] ?? ''}',
      type: '${json['type'] ?? json['tipo'] ?? 'danno'}',
      sourceScrollGrade: readIntValue(json['sourceScrollGrade']).clamp(0, 12),
      chargeOculumPerTurn: readIntValue(
        json['chargeOculumPerTurn'],
      ).clamp(0, 100),
      chargeDamageSteps: json['chargeDamageSteps'] is List
          ? (json['chargeDamageSteps'] as List)
                .map((v) => max(0, readIntValue(v)))
                .take(10)
                .toList()
          : const [40, 80, 120, 180],
      target: '${json['target'] ?? json['bersaglioValore'] ?? ''}',
      resource: '${json['resource'] ?? json['risorsa'] ?? ''}',
      valueExpression: '${json['valueExpression'] ?? json['valore'] ?? '0'}',
      mode: '${json['mode'] ?? json['modalita'] ?? 'immediato'}',
      duration: '${json['duration'] ?? json['durata'] ?? ''}',
      durationUnit: '${json['durationUnit'] ?? json['unitaDurata'] ?? 'turni'}',
      frequency: '${json['frequency'] ?? json['frequenza'] ?? ''}',
      recipient: '${json['recipient'] ?? json['bersaglio'] ?? 'se_stesso'}',
      minimumTargets: readIntValue(json['minimumTargets']).clamp(0, 100),
      maximumTargets: readIntValue(json['maximumTargets']).clamp(0, 100),
      diceExpression:
          '${json['diceExpression'] ?? json['dadiAttivazione'] ?? ''}',
      diceDestination:
          '${json['diceDestination'] ?? json['destinazioneDadi'] ?? 'valore'}',
      includeLevel: readBoolValue(
        json['includeLevel'] ?? json['aggiungiLivello'],
      ),
      includeGrade: readBoolValue(
        json['includeGrade'] ?? json['aggiungiGrado'],
      ),
      gradeValue: readDoubleValue(
        json['gradeValue'] ?? json['valoreGrado'],
        fallback: 1,
      ),
      enabled: readBoolValue(json['enabled'] ?? json['attivo'], fallback: true),
      stackable: readBoolValue(json['stackable'] ?? json['accumulabile']),
      minimum: json.containsKey('minimum') || json.containsKey('minimo')
          ? readIntValue(json['minimum'] ?? json['minimo'])
          : null,
      maximum: json.containsKey('maximum') || json.containsKey('massimo')
          ? readIntValue(json['maximum'] ?? json['massimo'])
          : null,
      narrativeText: '${json['narrativeText'] ?? json['testoNarrativo'] ?? ''}',
      customDisplayText:
          '${json['customDisplayText'] ?? json['testoPersonalizzato'] ?? ''}',
      activationOption: '${json['activationOption'] ?? ''}',
      elementType: '${json['elementType'] ?? json['tipoElemento'] ?? ''}',
      appliedState: '${json['appliedState'] ?? json['statoApplicato'] ?? ''}',
      bypassDefense: readBoolValue(
        json['bypassDefense'] ?? json['oltreDifesa'],
      ),
      bypassShields: readBoolValue(json['bypassShields'] ?? json['oltreScudi']),
      bypassResistance: readBoolValue(json['bypassResistance']),
      shieldDamageBonusPercent: readIntValue(
        json['shieldDamageBonusPercent'],
      ).clamp(0, 1000),
      damagePerTarget: readBoolValue(json['damagePerTarget']),
      killSource: readBoolValue(json['killSource']),
      allOpponents: readBoolValue(json['allOpponents']),
      criticalOnly: readBoolValue(json['criticalOnly']),
      requiresHpDamage: readBoolValue(json['requiresHpDamage']),
      minimumNaturalD20: json['minimumNaturalD20'] == null
          ? null
          : int.tryParse('${json['minimumNaturalD20']}') ?? 0,
      scaleMonsterWeakOpen: readBoolValue(json['scaleMonsterWeakOpen']),
    );
  }
}

int oculumStructuredEffectFrequency(dynamic raw) {
  return max(0, readIntValue(raw));
}

/// Avanza il contatore persistente di un effetto periodico.
///
/// Ritorna `true` soltanto sul tick in cui l'effetto deve agire. Le vecchie
/// mappe senza frequenza restano inalterate e non diventano periodiche.
bool oculumAdvanceStructuredEffectFrequency(
  Map<String, dynamic> state,
  String eventUnit,
) {
  final frequency = oculumStructuredEffectFrequency(state['frequency']);
  if (frequency <= 0 ||
      oculumNormalizeText('${state['unit'] ?? 'turni'}') !=
          oculumNormalizeText(eventUnit)) {
    return false;
  }
  final elapsed = max(0, readIntValue(state['frequencyElapsed'])) + 1;
  final due = elapsed >= frequency;
  state['frequencyElapsed'] = due ? 0 : elapsed;
  state['periodicActive'] = due;
  return due;
}

bool oculumShouldRestoreActiveStructuredEffect(Map<String, dynamic> state) {
  final remaining = readIntValue(state['remaining']);
  return remaining > 0 ||
      (remaining < 0 &&
          (oculumStructuredEffectFrequency(state['frequency']) > 0 ||
              state['mode'] == 'prossima_azione' ||
              state['type'] == 'pending_target'));
}

List<OculumStructuredEffect> oculumReadStructuredEffects(dynamic raw) {
  if (raw is! List) return <OculumStructuredEffect>[];
  return <OculumStructuredEffect>[
    for (final value in raw)
      if (value is Map)
        OculumStructuredEffect.fromJson(Map<String, dynamic>.from(value)),
  ];
}

List<List<OculumStructuredEffect>> oculumNormalizeArtEffectsPerLevel(
  Iterable<Iterable<OculumStructuredEffect>>? values,
) {
  final source = values?.toList(growable: false) ?? const [];
  return List<List<OculumStructuredEffect>>.generate(
    5,
    (index) => index < source.length
        ? source[index]
              .map((effect) => OculumStructuredEffect.fromJson(effect.toJson()))
              .toList()
        : <OculumStructuredEffect>[],
  );
}

List<List<OculumStructuredEffect>> oculumReadArtEffectsPerLevel(dynamic raw) {
  if (raw is! List) return oculumNormalizeArtEffectsPerLevel(null);
  return oculumNormalizeArtEffectsPerLevel(<List<OculumStructuredEffect>>[
    for (final level in raw) oculumReadStructuredEffects(level),
  ]);
}

String oculumOfficialSubtraitName(
  String raw,
  Iterable<HiddenEyeStat> subtraits,
) {
  final needle = oculumDynamicFormulaKey(raw);
  if (needle.isEmpty) return '';
  for (final stat in subtraits) {
    if (needle == oculumDynamicFormulaKey(stat.id) ||
        needle == oculumDynamicFormulaKey(stat.nome)) {
      return stat.nome.trim().isEmpty ? stat.id : stat.nome.trim();
    }
  }
  return '';
}

/// Normalizza esclusivamente riferimenti a sottotratti conosciuti.
///
/// Esempi: `@ Res + 1`, `@res +1` e `@Res+1` diventano `@Res+1`
/// quando il nome ufficiale è `Res`.
String oculumNormalizeSubtraitReferences(
  String raw,
  Iterable<HiddenEyeStat> subtraits,
) {
  var text = raw;
  const statAliases = <String, String>{
    'res': 'Res',
    'resilienza': 'Resilienza',
    'vol': 'Vol',
    'volonta': 'Volonta',
    'mat': 'Mat',
    'materia': 'Materia',
    'ocu': 'Ocu',
    'oculum': 'Oculum',
  };
  for (final entry in statAliases.entries) {
    text = text.replaceAllMapped(
      RegExp(
        '@\\s*${RegExp.escape(entry.key)}(?![A-Za-z0-9_])\\s*(?:([+-])\\s*(\\d+))?',
        caseSensitive: false,
      ),
      (match) =>
          '@${entry.value}${match.group(1) ?? ''}${match.group(2) ?? ''}',
    );
  }
  text = text.replaceAllMapped(
    RegExp(
      r'\b(Resilienza|Volonta|Materia|Oculum)\s+(Speso|Spesa|Immesso|Immessa|Utilizzato|Utilizzata|Skill)\b',
      caseSensitive: false,
    ),
    (match) => oculumStatKey('${match.group(1)}${match.group(2)}'),
  );

  final ordered = subtraits.toList(growable: false)
    ..sort((a, b) {
      final aLength = max(a.nome.length, a.id.length);
      final bLength = max(b.nome.length, b.id.length);
      return bLength.compareTo(aLength);
    });
  for (final stat in ordered) {
    final official = stat.nome.trim().isEmpty
        ? stat.id.trim()
        : stat.nome.trim();
    if (official.isEmpty) continue;
    final aliases = <String>{stat.id.trim(), stat.nome.trim()}
      ..removeWhere((value) => value.isEmpty);
    for (final alias in aliases) {
      final words = alias
          .split(RegExp(r'[\s_]+'))
          .where((word) => word.isNotEmpty)
          .map(RegExp.escape)
          .join(r'[\s_]*');
      if (words.isEmpty) continue;
      text = text.replaceAllMapped(
        RegExp('@\\s*$words\\s*(?:([+-])\\s*(\\d+))?', caseSensitive: false),
        (match) {
          final sign = match.group(1) ?? '';
          final amount = match.group(2) ?? '';
          return '@$official$sign$amount';
        },
      );
    }
  }
  return text;
}

String oculumEffectFormulaExpression(
  String raw,
  Iterable<HiddenEyeStat> subtraits,
) {
  var text = oculumNormalizeSubtraitReferences(
    oculumCleanMojibakeText(raw),
    subtraits,
  ).trim();
  text = text
      .replaceAll('\u00D7', '*')
      .replaceAll('Ã—', '*')
      .replaceAll(RegExp(r'[xX](?=\s*\d)'), '*');
  text = text.replaceAllMapped(
    RegExp(
      r'([0-9]+(?:[,.][0-9]+)?)\s*%\s*([A-Za-zÀ-ÖØ-öø-ÿ_]+)',
      caseSensitive: false,
    ),
    (match) => '${match.group(2)}*${match.group(1)}%',
  );
  text = text.replaceAllMapped(
    RegExp(r'\b[A-Za-z_]+\b', caseSensitive: false),
    (match) {
      final rawKey = match.group(0) ?? '';
      if (oculumNormalizeText(rawKey).replaceAll(' ', '') == 'statsskill') {
        return 'stats_skill_spent';
      }
      final builtIn = oculumStatKey(rawKey);
      return builtIn.endsWith('_spent') ? builtIn : rawKey;
    },
  );

  final ordered = subtraits.toList(growable: false)
    ..sort((a, b) => b.nome.length.compareTo(a.nome.length));
  for (final stat in ordered) {
    final official = stat.nome.trim().isEmpty
        ? stat.id.trim()
        : stat.nome.trim();
    if (official.isEmpty) continue;
    final key = oculumDynamicFormulaKey(stat.id);
    text = text.replaceAllMapped(
      RegExp('@${RegExp.escape(official)}', caseSensitive: false),
      (_) => key,
    );
  }
  text = text.replaceAllMapped(RegExp(r'@([A-Za-zÀ-ÖØ-öø-ÿ_]+)'), (match) {
    final rawKey = match.group(1) ?? '';
    final builtIn = oculumStatKey(rawKey);
    return builtIn.isNotEmpty ? builtIn : oculumDynamicFormulaKey(rawKey);
  });
  return text.replaceAll(',', '.');
}

int oculumEvaluateStructuredEffectValue(
  OculumStructuredEffect effect, {
  required Map<String, num> variables,
  Iterable<HiddenEyeStat> subtraits = const <HiddenEyeStat>[],
  Map<String, num> spentResources = const <String, num>{},
}) {
  final vars = <String, num>{...variables};
  for (final entry in spentResources.entries) {
    final key = oculumDynamicFormulaKey(entry.key);
    vars['${key}_spent'] = entry.value;
    if (key == 'oculum') vars['oculum_spent'] = entry.value;
  }
  vars['stats_skill_spent'] = <String>[
    'resilienza_spent',
    'volonta_spent',
    'materia_spent',
    'oculum_spent',
  ].fold<num>(0, (sum, key) => sum + (vars[key] ?? 0));
  final expression = oculumEffectFormulaExpression(
    effect.valueExpression,
    subtraits,
  );
  var value = oculumRoundFormulaResult(oculumEvaluateFormula(expression, vars));
  if (effect.minimum != null) value = max(effect.minimum!, value);
  if (effect.maximum != null) value = min(effect.maximum!, value);
  return value;
}

class OculumDiceRollResult {
  const OculumDiceRollResult({
    required this.expression,
    required this.rolls,
    required this.modifier,
  });

  final String expression;
  final List<int> rolls;
  final int modifier;

  int get total => rolls.fold<int>(modifier, (sum, roll) => sum + roll);
}

OculumDiceRollResult oculumRollEffectDice(String raw, {Random? random}) {
  final text = raw.trim().toLowerCase().replaceAll(' ', '');
  if (text.isEmpty) {
    return const OculumDiceRollResult(
      expression: '',
      rolls: <int>[],
      modifier: 0,
    );
  }
  final match = RegExp(r'^(\d*)d(\d+)([+-]\d+)?$').firstMatch(text);
  if (match == null) {
    throw const FormatException('Dado non valido. Usa una forma come 1d6+2.');
  }
  final count = int.tryParse(match.group(1) ?? '') ?? 1;
  final faces = int.tryParse(match.group(2) ?? '') ?? 0;
  final modifier = int.tryParse(match.group(3) ?? '') ?? 0;
  if (count < 1 || count > 20 || faces < 2 || faces > 1000) {
    throw const FormatException('Dado fuori dai limiti consentiti.');
  }
  final rng = random ?? Random.secure();
  return OculumDiceRollResult(
    expression: text,
    rolls: <int>[for (var i = 0; i < count; i++) rng.nextInt(faces) + 1],
    modifier: modifier,
  );
}

class OculumStructuredEffectRoll {
  const OculumStructuredEffectRoll({
    required this.baseValue,
    required this.dice,
    required this.levelBonus,
    required this.gradeBonus,
    required this.value,
    required this.durationBonus,
    this.baseDuration = 0,
  });

  final int baseValue;
  final OculumDiceRollResult dice;
  final int levelBonus;
  final int gradeBonus;
  final int value;
  final int durationBonus;
  final int baseDuration;
}

String _oculumResolveEffectFormulaDice(
  String expression, {
  required List<OculumDiceRollResult> rolls,
  required bool isTick,
  Random? random,
}) {
  return expression.replaceAllMapped(RegExp(r'\b(\d*)\s*[dD]\s*(\d+)\b'), (
    match,
  ) {
    final term = '${match.group(1)}d${match.group(2)}';
    if (isTick) return '0';
    final result = oculumRollEffectDice(term, random: random);
    rolls.add(result);
    return '(${result.total})';
  });
}

OculumStructuredEffectRoll oculumResolveStructuredEffectRoll(
  OculumStructuredEffect effect, {
  required Map<String, num> variables,
  Iterable<HiddenEyeStat> subtraits = const <HiddenEyeStat>[],
  Map<String, num> spentResources = const <String, num>{},
  int level = 0,
  int grade = 0,
  bool isTick = false,
  Random? random,
}) {
  final valueDice = <OculumDiceRollResult>[];
  final durationDice = <OculumDiceRollResult>[];
  final valueExpression = _oculumResolveEffectFormulaDice(
    oculumEffectFormulaExpression(effect.valueExpression, subtraits),
    rolls: valueDice,
    isTick: isTick,
    random: random,
  );
  final baseValue = oculumEvaluateStructuredEffectValue(
    OculumStructuredEffect(
      valueExpression:
          valueExpression.trim().isEmpty &&
              effect.diceExpression.trim().isNotEmpty
          ? '0'
          : valueExpression,
      minimum: effect.minimum,
      maximum: effect.maximum,
    ),
    variables: variables,
    subtraits: subtraits,
    spentResources: spentResources,
  );
  final additionalDice = isTick
      ? const OculumDiceRollResult(expression: '', rolls: <int>[], modifier: 0)
      : oculumRollEffectDice(effect.diceExpression, random: random);
  final durationExpression = _oculumResolveEffectFormulaDice(
    oculumEffectFormulaExpression(effect.duration, subtraits),
    rolls: durationDice,
    isTick: isTick,
    random: random,
  );
  final baseDuration = durationExpression.trim().isEmpty
      ? 0
      : oculumEvaluateStructuredEffectValue(
          OculumStructuredEffect(valueExpression: durationExpression),
          variables: variables,
          subtraits: subtraits,
          spentResources: spentResources,
        );
  final allDice = [
    ...valueDice,
    additionalDice,
    ...durationDice,
  ].where((roll) => roll.rolls.isNotEmpty).toList(growable: false);
  final dice = OculumDiceRollResult(
    expression: allDice.map((roll) => roll.expression).join('; '),
    rolls: [for (final roll in allDice) ...roll.rolls],
    modifier: allDice.fold<int>(0, (total, roll) => total + roll.modifier),
  );
  final levelBonus = effect.includeLevel ? max(0, level) : 0;
  final gradeBonus = effect.includeGrade
      ? oculumRoundFormulaResult(max(0, grade) * effect.gradeValue)
      : 0;
  final sharedBonus = levelBonus + gradeBonus;
  final diceForDuration = effect.diceDestination == 'durata';
  final resolvedValue = effect.diceDestination == 'moltiplicatore'
      ? (baseValue + sharedBonus) * (isTick ? 1 : additionalDice.total)
      : baseValue + sharedBonus + (diceForDuration ? 0 : additionalDice.total);
  return OculumStructuredEffectRoll(
    baseValue: baseValue,
    dice: dice,
    levelBonus: levelBonus,
    gradeBonus: gradeBonus,
    value: effect.scaleMonsterWeakOpen
        ? _oculumScaleMonsterWeakOpenValue(resolvedValue, grade)
        : resolvedValue,
    durationBonus: diceForDuration ? additionalDice.total : 0,
    baseDuration: baseDuration,
  );
}

String oculumStructuredEffectTargetKey(OculumStructuredEffect effect) {
  switch (effect.type) {
    case 'danno':
      return 'danni';
    case 'danno_percentuale':
      return 'danni_percentuale';
    case 'difesa':
      return 'difesa';
    case 'difesa_percentuale':
      return 'difesa_percentuale';
    case 'scudo':
      return 'scudo';
    case 'hp_temporanei':
      return 'hp_temp';
    case 'cura':
      return oculumNormalizeEffectResource(effect.resource) == 'oculum'
          ? 'oculum'
          : 'hp';
    case 'velocita':
    case 'forza':
    case 'modifica_statistica':
    case 'modifica_sottotratto':
      return oculumDynamicFormulaKey(effect.target);
    case 'rimuovi_reazioni':
    case 'aggiungi_reazioni':
      return 'reazioni';
    case 'rimuovi_reazioni_rapide':
    case 'aggiungi_reazioni_rapide':
      return 'reazioni_veloci';
    default:
      return '';
  }
}

String oculumStructuredEffectQuickCommand(
  OculumStructuredEffect effect, {
  Iterable<HiddenEyeStat> subtraits = const <HiddenEyeStat>[],
}) {
  if (!effect.enabled) return '';
  if (const {'danno_percentuale', 'difesa_percentuale'}.contains(effect.type)) {
    return '';
  }
  final key = oculumStructuredEffectTargetKey(effect);
  if (key.isEmpty) return '';
  final expression = oculumEffectFormulaExpression(
    effect.valueExpression,
    subtraits,
  );
  if (expression.trim().isEmpty) return '';
  final negative =
      effect.type.startsWith('rimuovi_') || effect.mode == 'diminuzione';
  return '@$key${negative ? '-' : '+'}$expression';
}

String oculumStructuredEffectDescription(
  OculumStructuredEffect effect, {
  Iterable<HiddenEyeStat> subtraits = const <HiddenEyeStat>[],
  bool english = false,
}) {
  final custom = effect.customDisplayText.trim();
  final frequency = oculumStructuredEffectFrequency(effect.frequency);
  final periodicText = frequency <= 0
      ? ''
      : ' ogni $frequency ${effect.durationUnit.trim().isEmpty ? 'turni' : effect.durationUnit}';
  String withPeriod(String text) {
    if (periodicText.isEmpty ||
        RegExp(r'\bogni\s+\d+', caseSensitive: false).hasMatch(text)) {
      return text;
    }
    return '$text$periodicText';
  }

  if (custom.isNotEmpty) return withPeriod(custom);
  final value = oculumNormalizeSubtraitReferences(
    effect.valueExpression,
    subtraits,
  );
  final target = effect.target.trim();
  final resource = oculumNormalizeEffectResource(effect.resource);
  final dice = effect.diceExpression.trim().isEmpty
      ? ''
      : ' + ${effect.diceExpression.trim()}';
  final progression = <String>[
    if (effect.includeLevel) 'Livello',
    if (effect.includeGrade) 'Grado×${effect.gradeValue}',
  ].join(' + ');
  final progressionText = progression.isEmpty ? '' : ' + $progression';
  final elementText = effect.elementType.trim().isEmpty
      ? ''
      : ' ${effect.elementType.trim()}';
  final bypassText = <String>[
    if (effect.criticalOnly) 'solo su critico',
    if (effect.requiresHpDamage) 'solo con Danni alla Vita',
    if (effect.bypassDefense) 'oltre Difesa',
    if (effect.bypassShields) 'oltre Scudi',
    if (effect.bypassResistance) 'ignora le resistenze solo per questo danno',
    if (effect.shieldDamageBonusPercent > 0)
      '+${effect.shieldDamageBonusPercent}% danni agli Scudi',
    if (effect.damagePerTarget) 'danno intero per bersaglio',
    if (effect.allOpponents) 'tutti gli avversari',
    if (effect.killSource) 'sacrificio della fonte',
  ].join(', ');
  final damageBypassText = effect.type == 'danno' && bypassText.isNotEmpty
      ? ' ($bypassText)'
      : '';
  final displayedValue =
      '$value$dice$progressionText$elementText$damageBypassText';
  switch (effect.type) {
    case 'planar' when oculumWeldSpiderSustainNames.containsKey(target):
      return '${oculumWeldSpiderSustainNames[target]} · $value';
    case 'planar':
    case 'meccanio':
    case 'preparazione':
      return effect.narrativeText.trim().isNotEmpty
          ? withPeriod(effect.narrativeText.trim())
          : 'Effetto speciale della tecnica: segui la descrizione della forma.';
    case 'tiro_sottotratto':
      return 'Tira ${target.isEmpty ? 'un sottotratto' : target}${effect.activationOption.isEmpty ? '' : ' · ${effect.activationOption}'}';
    case 'danno':
      return withPeriod(
        effect.mode == 'finche_attivo'
            ? 'Danni + $displayedValue finché l’effetto è attivo'
            : 'Infligge $displayedValue danni',
      );
    case 'danno_percentuale':
      return withPeriod(
        'Danni ${effect.mode == 'diminuzione' ? '-' : '+'}$displayedValue%'
        '${effect.mode == 'prossima_azione' ? ' al prossimo attacco' : ''}',
      );
    case 'difesa_percentuale':
      return withPeriod(
        'Difesa ${effect.mode == 'diminuzione' ? '-' : '+'}$displayedValue%',
      );
    case 'costrutto':
      return withPeriod(
        '${effect.target.isEmpty ? 'Costrutto' : effect.target}: $displayedValue Vita',
      );
    case 'evocazione':
      final key = oculumDynamicFormulaKey(target);
      if (key == _posteaPack) {
        return english
            ? 'Two mechanical wolves · 2 personal turns · nonlethal bite'
            : 'Due lupi meccanici · 2 turni personali · morso non letale';
      }
      final labels = _structuredSummonNames[key];
      if (labels == null) {
        return target.isEmpty
            ? (english ? 'Choose a companion' : 'Scegli un compagno')
            : (english
                  ? 'Unsupported summon · $target'
                  : 'Evocazione non riconosciuta · $target');
      }
      final name = english ? labels.$2 : labels.$1;
      if (key == oculumMutantRatSummon) {
        return withPeriod(
          '$name · $displayedValue · ${english ? 'vanish after biting' : 'scompaiono dopo il morso'}',
        );
      }
      if (key == _personalCloneTarget) {
        final turns = effect.duration.trim();
        final stats = english
            ? 'half the four stats'
            : 'metà delle quattro statistiche';
        return withPeriod(
          '$name · $stats${turns.isEmpty ? '' : ' · $turns ${english ? 'turns' : 'turni'}'}',
        );
      }
      if (key == 'clone_ombra') {
        final duration = effect.duration.trim();
        return withPeriod(
          '$name · $displayedValue ${english ? 'HP' : 'Vita'}'
          '${duration.isEmpty ? '' : ' · $duration ${english ? 'turns' : 'turni'}'}',
        );
      }
      return withPeriod(
        '$name · ${english ? 'until the fight ends' : 'fino a fine Fight'}',
      );
    case 'difesa':
      return withPeriod('Difesa + $displayedValue');
    case 'cura':
      final verb = effect.mode == 'rigenerazione' ? 'Rigenera' : 'Cura';
      return withPeriod(
        '$verb $displayedValue ${resource == 'oculum' ? 'Oculum' : 'Vita'}',
      );
    case 'scudo':
      return withPeriod('Scudo + $displayedValue');
    case 'hp_temporanei':
      return withPeriod('HP temporanei + $displayedValue');
    case 'modifica_statistica':
    case 'modifica_sottotratto':
      return withPeriod(
        '$target ${effect.mode == 'diminuzione' ? '-' : '+'}$displayedValue',
      );
    case 'velocita':
      return withPeriod(
        '${target.isEmpty ? 'Velocità' : target} + $displayedValue',
      );
    case 'forza':
      return withPeriod(
        '${target.isEmpty ? 'Forza' : target} + $displayedValue',
      );
    case 'rimuovi_vita':
      return 'Rimuove $value Vita';
    case 'rimuovi_oculum':
      return 'Rimuove $value Oculum';
    case 'rimuovi_azioni':
      return 'Rimuove $value azioni';
    case 'rimuovi_reazioni':
      return 'Rimuove $value reazioni';
    case 'rimuovi_reazioni_rapide':
      return 'Rimuove $value reazioni rapide';
    case 'aggiungi_reazioni':
      return 'Aggiunge $value reazioni';
    case 'aggiungi_reazioni_rapide':
      return 'Aggiunge $value reazioni rapide';
    case 'consumo_risorsa':
      return 'Consuma $value $resource';
    case 'conversione_risorsa':
      return withPeriod('Trasforma $displayedValue $resource in $target');
    case 'stato':
      final minimum = effect.minimumNaturalD20;
      final die = english ? 'natural d20' : 'd20 naturale';
      return 'Applica lo stato ${effect.appliedState.isEmpty ? target : effect.appliedState}'
          '${effect.elementType.isEmpty ? '' : ' (${effect.elementType})'}'
          '${minimum == null ? '' : ' · $die ≥ $minimum'}';
    default:
      return value;
  }
}

class OculumFreeTextEffectParseResult {
  const OculumFreeTextEffectParseResult({
    required this.effects,
    required this.unrecognizedText,
  });

  final List<OculumStructuredEffect> effects;
  final String unrecognizedText;
}

OculumFreeTextEffectParseResult oculumParseStructuredEffectsFromText(
  String raw, {
  Iterable<HiddenEyeStat> subtraits = const <HiddenEyeStat>[],
}) {
  final effects = <OculumStructuredEffect>[];
  final leftovers = <String>[];
  final normalized = oculumNormalizeSubtraitReferences(
    oculumCleanMojibakeText(raw),
    subtraits,
  );
  // Passive elemental protections are kept as structured, always-on effects.
  // They are parsed before the prose splitter so a list such as
  // "fuoco, cenere e magma" remains one declaration.
  final passiveResistance = RegExp(
    r'((?:resistenza\s+alta|alta\s+resistenza|resistenza\s+leggera|resistenza))\s+(?:a|agli|ai)\s+([^.;\n]+)',
    caseSensitive: false,
  ).firstMatch(normalized);
  if (passiveResistance != null) {
    final preset = passiveResistance.group(1)!.trim();
    final elements = passiveResistance
        .group(2)!
        .replaceAll(RegExp(r'\s+e\s+', caseSensitive: false), ',')
        .split(',')
        .map((value) => oculumNormalizeElementId(value.trim()))
        .where((value) => value.isNotEmpty)
        .toSet();
    for (final element in elements) {
      effects.add(
        OculumStructuredEffect(
          id: 'passive_resistance_${element}_${preset.hashCode}',
          type: 'elemental_resistance',
          elementType: element,
          valueExpression: '0',
          mode: 'finche_attivo',
          duration: '-1',
          narrativeText: normalized,
          customDisplayText: preset,
        ),
      );
    }
  }
  final pieces = normalized
      .split(RegExp(r'\s+(?:e|and)\s+|[;\n]+', caseSensitive: false))
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty);
  final effectPattern = RegExp(
    r'(Danni|Danno|Difesa|Scudo|Cura|Rigenera|HP\s*temporanei?)\s*(?:\+|di)?\s*(.+)$',
    caseSensitive: false,
  );
  for (final piece in pieces) {
    final lower = oculumNormalizeText(piece);
    var recognized = false;
    final hpDamage = RegExp(
      r'(?:danni?[^.;]*vita\s+(massima|attuale)|vita\s+(massima|attuale)[^.;]*danni?)',
      caseSensitive: false,
    ).firstMatch(piece);
    if (hpDamage != null) {
      effects.add(
        OculumStructuredEffect(
          type: 'danno',
          valueExpression:
              (hpDamage.group(1) ?? hpDamage.group(2))!.toLowerCase() ==
                  'massima'
              ? 'hp_max'
              : 'hp_current',
          recipient: 'nemico',
          damagePerTarget: true,
          allOpponents: RegExp(
            r'tutti gli avversari',
            caseSensitive: false,
          ).hasMatch(piece),
          killSource: RegExp(
            r'suicid|sacrific|muore|esplodendo',
            caseSensitive: false,
          ).hasMatch(piece),
          minimumTargets: 1,
          maximumTargets:
              RegExp(r'tutti|ogni', caseSensitive: false).hasMatch(piece)
              ? 100
              : 1,
          narrativeText: piece,
        ),
      );
      continue;
    }
    final reflection = RegExp(
      r'riflett\w*\s+(\d+)\s*%',
      caseSensitive: false,
    ).firstMatch(piece);
    final wound = RegExp(
      r'(?:vita effettiva|danno alla vita).*?-\s*(\d+)\s*difesa',
      caseSensitive: false,
    ).firstMatch(piece);
    final acid = RegExp(
      r'corrosione acida\s*(\d+)(?:\s*(?:danni|hp|vita))?(?:\s*(?:per|/))?\s*(\d+)?\s*turn',
      caseSensitive: false,
    ).firstMatch(piece);
    if (reflection != null || wound != null) {
      effects.add(
        OculumStructuredEffect(
          type: 'modifica_statistica',
          target: reflection != null
              ? 'runic_reflection_percent'
              : 'runic_wound_penalty',
          valueExpression: (reflection ?? wound)!.group(1)!,
          mode: 'finche_attivo',
          duration: '-1',
          narrativeText: piece,
        ),
      );
      continue;
    }
    if (acid != null) {
      effects.add(
        OculumStructuredEffect(
          type: 'stato',
          appliedState: 'corrosione_acida',
          target: 'corrosione_acida',
          elementType: 'acido',
          valueExpression: acid.group(1)!,
          duration: acid.group(2) ?? '3',
          recipient: 'bersaglio',
          bypassDefense: true,
          bypassShields: true,
          narrativeText: piece,
        ),
      );
      continue;
    }

    final isWall =
        RegExp(r'\b(muro|barriera)\b', caseSensitive: false).hasMatch(piece) &&
        (lower.contains('assorb') ||
            lower.contains('sottrae ai danni') ||
            lower.contains('riduce i danni'));
    final wallFormula = RegExp(
      r'(?:oculum\s*(?:immess\w*|spes\w*|utilizzat\w*)|oculum_spent)\s*(?:x|\*|\u00D7)\s*(\d+)\s*(?:([+-])\s*(\d+))?',
      caseSensitive: false,
    ).firstMatch(piece);
    if (isWall && wallFormula != null) {
      final multiplier = wallFormula.group(1) ?? '1';
      final sign = wallFormula.group(2) ?? '';
      final bonus = wallFormula.group(3) ?? '';
      final expression =
          'OculumSpeso*$multiplier${sign.isEmpty || bonus.isEmpty ? '' : '$sign$bonus'}';
      effects.add(
        OculumStructuredEffect(
          type: 'scudo',
          valueExpression: expression,
          narrativeText: piece,
          customDisplayText:
              'Muro: assorbe $expression danni e crolla quando esaurito',
        ),
      );
      recognized = true;
    } else if (RegExp(
      r'\b(muro|barriera)\b.*\b(crolla|svanisce|si rompe)\b',
      caseSensitive: false,
    ).hasMatch(piece)) {
      // Continuazione narrativa di un muro già riconosciuto.
      recognized = true;
    }

    final periodicDamage = RegExp(
      r'(?:\+|aument\w*\s+(?:il\s+)?(?:tuo\s+)?)?(\d+)\s*(?:a\s+)?dann\w*\s+ogni\s+(\d+)\s*turn',
      caseSensitive: false,
    ).firstMatch(piece);
    if (periodicDamage != null) {
      effects.add(
        OculumStructuredEffect(
          type: 'danno',
          valueExpression: periodicDamage.group(1) ?? '0',
          mode: 'finche_attivo',
          frequency: periodicDamage.group(2) ?? '',
          narrativeText: piece,
          customDisplayText:
              '+${periodicDamage.group(1)} danni ogni ${periodicDamage.group(2)} turni',
        ),
      );
      recognized = true;
    }

    final allStats = RegExp(
      r'\+?\s*(\d+)\s+(?:a\s+)?tutt\w*\s+(?:le\s+)?stat',
      caseSensitive: false,
    ).firstMatch(piece);
    if (allStats != null) {
      for (final target in const <String>[
        'Resilienza',
        'Volontà',
        'Materia',
        'Oculum',
      ]) {
        effects.add(
          OculumStructuredEffect(
            type: 'modifica_statistica',
            target: target,
            valueExpression: allStats.group(1) ?? '0',
            mode: 'finche_attivo',
            narrativeText: piece,
          ),
        );
      }
      recognized = true;
    }

    if (RegExp(
      r'(?:stats?|statistiche)\s*\+\s*(?:oculum\s*spes|oculum_spent)',
      caseSensitive: false,
    ).hasMatch(piece)) {
      for (final target in const <String>[
        'Resilienza',
        'Volontà',
        'Materia',
        'Oculum',
      ]) {
        effects.add(
          OculumStructuredEffect(
            type: 'modifica_statistica',
            target: target,
            valueExpression: 'OculumSpeso',
            mode: 'finche_attivo',
            narrativeText: piece,
            customDisplayText: '$target + Oculum speso',
          ),
        );
      }
      recognized = true;
    }

    final temporaryDamage = RegExp(
      r'(?:aument\w*\s+(?:il\s+)?(?:tuo\s+)?dann\w*\s+di|dann\w*\s*\+)\s*(\d+)(?:\s+per\s+(\d+|un|uno)\s+turn\w*)?',
      caseSensitive: false,
    ).firstMatch(piece);
    if (temporaryDamage != null && periodicDamage == null) {
      final rawDuration = oculumNormalizeText(temporaryDamage.group(2) ?? '');
      final duration = rawDuration == 'un' || rawDuration == 'uno'
          ? '1'
          : rawDuration;
      effects.add(
        OculumStructuredEffect(
          type: 'danno',
          valueExpression: temporaryDamage.group(1) ?? '0',
          mode: duration.isEmpty ? 'immediato' : 'finche_attivo',
          duration: duration,
          durationUnit: 'turni',
          narrativeText: piece,
        ),
      );
      recognized = true;
    }

    final nextHits = RegExp(
      r'(?:prossim\w*\s+)?(\d+)\s+colp\w*',
      caseSensitive: false,
    ).firstMatch(piece);
    if (nextHits != null &&
        (lower.contains('letale') || lower.contains('lethal'))) {
      effects.add(
        OculumStructuredEffect(
          type: 'stato',
          target: 'Danno letale',
          valueExpression: '1',
          mode: 'finche_attivo',
          duration: nextHits.group(1) ?? '',
          durationUnit: 'tiri',
          appliedState: lower.contains('anti fato')
              ? 'Danno letale contro anti-Fato'
              : 'Danno letale',
          narrativeText: piece,
          customDisplayText: piece,
        ),
      );
      recognized = true;
    }

    if (lower.contains('trasform')) {
      effects.add(
        OculumStructuredEffect(
          type: 'stato',
          target: 'Trasformazione',
          valueExpression: '1',
          mode: 'finche_attivo',
          appliedState: 'Trasformazione',
          narrativeText: piece,
          customDisplayText: piece,
        ),
      );
      recognized = true;
    }

    for (final match in effectPattern.allMatches(piece)) {
      if (isWall) continue;
      final rawType = oculumNormalizeText(match.group(1) ?? '');
      final rawValue = (match.group(2) ?? '').trim();
      final periodic = RegExp(
        r'\s+ogni\s+(\d+)\s*(turn\w*|tir\w*)\s*$',
        caseSensitive: false,
      ).firstMatch(rawValue);
      final value = periodic == null
          ? rawValue
          : rawValue.substring(0, periodic.start).trim();
      if (value.isEmpty ||
          (periodicDamage != null &&
              (rawType == 'danno' || rawType == 'danni')) ||
          (temporaryDamage != null &&
              (rawType == 'danno' || rawType == 'danni'))) {
        continue;
      }
      final type = switch (rawType.replaceAll(' ', '')) {
        'danno' || 'danni' => 'danno',
        'difesa' => 'difesa',
        'scudo' => 'scudo',
        'cura' || 'rigenera' => 'cura',
        _ => 'hp_temporanei',
      };
      effects.add(
        OculumStructuredEffect(
          type: type,
          valueExpression: value,
          mode: rawType == 'rigenera' ? 'rigenerazione' : 'immediato',
          resource: type == 'cura' ? 'vita' : '',
          frequency: periodic?.group(1) ?? '',
          durationUnit:
              oculumNormalizeText(periodic?.group(2) ?? '').startsWith('tir')
              ? 'tiri'
              : 'turni',
          narrativeText: piece,
        ),
      );
      recognized = true;
    }

    if (!recognized) {
      leftovers.add(piece);
    }
  }
  return OculumFreeTextEffectParseResult(
    effects: effects,
    unrecognizedText: leftovers.join(' e '),
  );
}

class OculumEffectApplicationGuard {
  final Set<String> _applied = <String>{};

  bool tryApply(String activationId, OculumStructuredEffect effect) {
    return _applied.add('$activationId:${effect.id}');
  }

  void clearActivation(String activationId) {
    _applied.removeWhere((key) => key.startsWith('$activationId:'));
  }
}
