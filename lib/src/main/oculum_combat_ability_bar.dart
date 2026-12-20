part of '../../main.dart';

// ignore_for_file: invalid_use_of_protected_member

enum OculumCombatAbilityRole { attack, defense, support }

const _meditationUseKey = 'meditationUsedSinceLongRest';

final _oculumAbilityPlacementPattern = RegExp(
  r'\[pannello:(attacco|difesa|supporto)\]\s*',
  caseSensitive: false,
);
String oculumAbilityPlacement(String type) =>
    _oculumAbilityPlacementPattern.firstMatch(type)?.group(1)?.toLowerCase() ??
    '';
String oculumAbilityTypeWithPlacement(String type, String placement) {
  final content = type.replaceAll(_oculumAbilityPlacementPattern, '').trim();
  return placement.isEmpty ? content : '[pannello:$placement] $content'.trim();
}

bool oculumCombatTextHasUnresolvedRequirement(String text) =>
    RegExp(r'\[\s*Richiede\b[^\]]*\]', caseSensitive: false).hasMatch(text);

({String expression, int minimum, int maximum}) _combatFormulaDiceBounds(
  String raw,
) {
  var minimum = 0;
  var maximum = 0;
  final expression = raw.replaceAllMapped(RegExp(r'\b(\d*)\s*[dD]\s*(\d+)\b'), (
    match,
  ) {
    final count = int.tryParse(match.group(1) ?? '') ?? 1;
    final faces = int.tryParse(match.group(2) ?? '') ?? 1;
    minimum += count;
    maximum += count * faces;
    return '0';
  });
  return (expression: expression, minimum: minimum, maximum: maximum);
}

String _combatEffectPreview(
  OculumStructuredEffect effect, {
  required Map<String, num> variables,
  required Iterable<HiddenEyeStat> subtraits,
  required int level,
  required int grade,
}) {
  if (effect.target == 'total_power_burst' &&
      (variables['lettura_aura'] ?? 0) < 20) {
    return 'Potenza totale ai Danni di un solo colpo · Sfinimento 1d3 + Potenza/160';
  }
  final normalized = OculumStructuredEffect.fromJson(effect.toJson());
  final valueDice = _combatFormulaDiceBounds(
    oculumEffectFormulaExpression(effect.valueExpression, subtraits),
  );
  final extraDice = _combatFormulaDiceBounds(effect.diceExpression);
  normalized.valueExpression = valueDice.expression;
  normalized.diceExpression = '';
  normalized.includeLevel = false;
  normalized.includeGrade = false;
  final base = oculumEvaluateStructuredEffectValue(
    normalized,
    variables: variables,
    subtraits: subtraits,
  );
  final fixedBonus =
      (effect.includeLevel ? max(0, level) : 0) +
      (effect.includeGrade
          ? oculumRoundFormulaResult(max(0, grade) * effect.gradeValue)
          : 0);
  final diceMin =
      valueDice.minimum +
      (effect.diceDestination == 'durata' ? 0 : extraDice.minimum);
  final diceMax =
      valueDice.maximum +
      (effect.diceDestination == 'durata' ? 0 : extraDice.maximum);
  var low = base + fixedBonus + diceMin;
  var high = base + fixedBonus + diceMax;
  if (effect.diceDestination == 'moltiplicatore') {
    low = (base + fixedBonus) * extraDice.minimum;
    high = (base + fixedBonus) * extraDice.maximum;
  }
  if (effect.scaleMonsterWeakOpen) {
    low = _oculumScaleMonsterWeakOpenValue(low, grade);
    high = _oculumScaleMonsterWeakOpenValue(high, grade);
  }
  final amount = low == high ? '$low' : '$low–$high';
  final duration = _combatFormulaDiceBounds(
    oculumEffectFormulaExpression(effect.duration, subtraits),
  );
  final durationBase = duration.expression.trim().isEmpty
      ? 0
      : oculumEvaluateStructuredEffectValue(
          OculumStructuredEffect(valueExpression: duration.expression),
          variables: variables,
          subtraits: subtraits,
        );
  final durationTotal =
      durationBase +
      (effect.diceDestination == 'durata'
          ? extraDice.minimum
          : duration.minimum);
  final durationMax =
      durationBase +
      (effect.diceDestination == 'durata'
          ? extraDice.maximum
          : duration.maximum);
  final durationText = durationTotal <= 0
      ? ''
      : ' · durata ${durationTotal == durationMax ? durationTotal : '$durationTotal–$durationMax'} ${effect.durationUnit}';
  final targetCount = effect.maximumTargets > 1
      ? ' · fino a ${effect.maximumTargets} bersagli'
      : '';
  final label = switch (effect.type) {
    'danno' => 'Danni',
    'danno_percentuale' => 'Danni',
    'cura' => 'Cura ${effect.resource}'.trim(),
    'scudo' => 'Scudo',
    'scudo_oculum' => 'Scudo Oculum',
    'hp_temporanei' => 'HP temporanei',
    'difesa' => 'Difesa',
    'modifica_statistica' || 'modifica_sottotratto' =>
      '${effect.mode == 'diminuzione' ? 'Malus' : 'Bonus'} ${effect.target}',
    'stato' => 'Condizione ${effect.appliedState}',
    'elemental_resistance' => 'Resistenza ${effect.elementType}',
    'evocazione' || 'costrutto' => 'Evocazione',
    _ =>
      effect.customDisplayText.trim().isEmpty
          ? effect.type
          : effect.customDisplayText,
  };
  final diceNote = [
    if (valueDice.minimum != 0 || valueDice.maximum != 0)
      valueDice.expression.trim(),
    if (extraDice.expression.trim().isNotEmpty) effect.diceExpression,
  ].where((value) => value.trim().isNotEmpty).join(' + ');
  final conditions =
      '${effect.criticalOnly ? ' · su critico' : ''}${effect.requiresHpDamage ? ' · con Danni alla Vita' : ''}';
  return '$label: $amount${diceNote.isEmpty ? '' : ' · dadi $diceNote'}$durationText$targetCount$conditions';
}

Set<OculumCombatAbilityRole> oculumCombatAbilityRoles(
  Iterable<OculumStructuredEffect> effects, {
  String explicitType = '',
  Map<String, num> variables = const {},
}) {
  final active = effects.where((effect) => effect.enabled).toList();
  if (active.any(
    (e) =>
        e.target == oculumGoblinVanishEffect ||
        e.target == oculumGoblinRegalStrikeEffect,
  )) {
    return {OculumCombatAbilityRole.attack};
  }
  if (active.any(
    (e) =>
        e.type == 'planar' &&
        const {
          'mask_serious_punch',
          'mask_blue_volley',
          'mask_angelic_arrows',
          'mask_solar_arrows',
          'cycle_bear_spines',
          'cycle_lunar_stomp',
          'cycle_lunar_bite',
          oculumBiterBiteEffect,
          oculumFrutibushLeafSkill,
          'skeleton_giant_throw',
          'total_power_burst',
          'total_power_accuracy',
          'sand_tail_attack',
          'bottled_cloud_stop',
          'bottled_cloud_open',
          'oblivion_forget_next',
        }.contains(e.target),
  )) {
    return {OculumCombatAbilityRole.attack};
  }
  if (active.any((e) => e.target == 'mask_shadow_teleport')) {
    return {OculumCombatAbilityRole.attack, OculumCombatAbilityRole.defense};
  }
  final roles = <OculumCombatAbilityRole>{};
  final scores = <OculumCombatAbilityRole, int>{};
  for (final effect in active) {
    final target = oculumNormalizeText(effect.target);
    // Classification also runs before a target or spend amount exists. A
    // dynamic formula must not break the catalogue; execution still uses the
    // complete value context and validates its real result separately.
    var score = 1;
    try {
      score = max(
        1,
        oculumEvaluateStructuredEffectValue(effect, variables: variables).abs(),
      );
    } on FormatException {
      score = 1;
    }
    OculumCombatAbilityRole? role;
    if ((effect.criticalOnly || effect.requiresHpDamage) &&
            const {'nemico', 'bersaglio'}.contains(effect.recipient) ||
        effect.target == 'oblivion_forget_next' ||
        const {'danno', 'danno_percentuale'}.contains(effect.type) ||
        const {'vc', 'attacco', 'danni'}.contains(target)) {
      role = OculumCombatAbilityRole.attack;
    } else if (const {
          'difesa',
          'scudo',
          'hp_temporanei',
          'costrutto',
          'elemental_resistance',
        }.contains(effect.type) ||
        oculumIsPredoneOrbitTarget(effect.target) ||
        const {
          'cm',
          'difesa',
          'scudo',
          'scudo_oculum',
          'hp_temp',
          'schivata_oculum',
        }.contains(target)) {
      role = OculumCombatAbilityRole.defense;
    }
    if (role != null) scores[role] = (scores[role] ?? 0) + score;
    final utility =
        !const {'danno', 'danno_percentuale'}.contains(effect.type) ||
        effect.recipient == 'se_stesso';
    if (utility) roles.add(OculumCombatAbilityRole.support);
  }
  final declared = oculumNormalizeText(explicitType);
  final manual = oculumAbilityPlacement(explicitType).isNotEmpty
      ? oculumAbilityPlacement(explicitType)
      : explicitType.trim().toLowerCase();
  final manualRole = switch (manual) {
    'attacco' => OculumCombatAbilityRole.attack,
    'difesa' => OculumCombatAbilityRole.defense,
    'supporto' => OculumCombatAbilityRole.support,
    _ => null,
  };
  if (manualRole != null) {
    return {
      manualRole,
      if (roles.contains(OculumCombatAbilityRole.support))
        OculumCombatAbilityRole.support,
    };
  }
  if (scores.isNotEmpty) {
    final strongest = scores.values.reduce(max);
    roles.addAll(
      scores.entries
          .where((entry) => entry.value == strongest)
          .map((entry) => entry.key),
    );
  } else if (declared.contains('attacc') ||
      active.any(
        (effect) =>
            effect.type == 'stato' &&
            effect.recipient != 'se_stesso' &&
            effect.recipient != 'alleato',
      )) {
    roles.add(OculumCombatAbilityRole.attack);
  } else if (declared.contains('difes')) {
    roles.add(OculumCombatAbilityRole.defense);
  }
  if (roles.isEmpty ||
      declared.contains('support') ||
      declared.contains('utilit') ||
      declared.contains('cura')) {
    roles.add(OculumCombatAbilityRole.support);
  }
  return roles;
}

OculumCombatAbilityRole oculumCombatAbilityRole(
  Iterable<OculumStructuredEffect> effects, {
  String explicitType = '',
}) {
  final declared = oculumNormalizeText(explicitType);
  if (declared.contains('support') || declared.contains('cura')) {
    return OculumCombatAbilityRole.support;
  }
  if (declared.contains('difes')) return OculumCombatAbilityRole.defense;
  if (declared.contains('attacc')) return OculumCombatAbilityRole.attack;
  final active = effects.where((e) => e.enabled).toList();
  if (active.any(
    (e) =>
        e.type == 'planar' &&
        const {
          'mask_serious_punch',
          'mask_blue_volley',
          'mask_angelic_arrows',
          'mask_solar_arrows',
          'cycle_bear_spines',
          'cycle_lunar_stomp',
          'cycle_lunar_bite',
          'skeleton_giant_throw',
          'total_power_burst',
          'total_power_accuracy',
          'sand_tail_attack',
          'bottled_cloud_stop',
          'bottled_cloud_open',
          'oblivion_forget_next',
        }.contains(e.target),
  )) {
    return OculumCombatAbilityRole.attack;
  }
  if (active.any((e) => e.recipient == 'alleato') &&
      active.every(
        (e) => e.recipient == 'alleato' || e.recipient == 'se_stesso',
      )) {
    return OculumCombatAbilityRole.support;
  }
  if (active.any(
    (e) =>
        const {'danno', 'danno_percentuale'}.contains(e.type) ||
        e.recipient != 'se_stesso' &&
            (e.type == 'stato' || e.mode == 'diminuzione'),
  )) {
    return OculumCombatAbilityRole.attack;
  }
  if (active.any(
    (e) =>
        const {'cura', 'hp_temporanei'}.contains(e.type) ||
        e.recipient == 'alleato',
  )) {
    return OculumCombatAbilityRole.support;
  }
  if (active.any((e) => e.type == 'evocazione')) {
    return OculumCombatAbilityRole.support;
  }
  return OculumCombatAbilityRole.defense;
}

Set<OculumCombatAbilityRole> oculumInventoryItemCombatRoles(
  InventoryItem item,
) {
  final scroll = item.craftData['scroll'];
  if (scroll is Map) {
    final data = Map<String, dynamic>.from(scroll);
    return oculumScrollCombatRoles(data, oculumScrollCombatEffects(data));
  }
  if (item.ability != null) {
    final effects = item.ability!.forme.expand((form) {
      return form.effettiStrutturati.isNotEmpty
          ? form.effettiStrutturati
          : oculumParseStructuredEffectsFromText(form.descrizione).effects;
    });
    return oculumCombatAbilityRoles(effects);
  }
  final description = oculumNormalizeText('${item.nome} ${item.note}');
  if (item.craftData['bomb'] != null ||
      item.craftData['bomba'] != null ||
      description.contains('bomba') ||
      description.contains('bomb')) {
    return {OculumCombatAbilityRole.attack};
  }
  if (item.protegge ||
      item.craftData['protective'] == true ||
      description.contains('scudo') ||
      description.contains('difesa') ||
      description.contains('barriera') ||
      description.contains('protezione')) {
    return {OculumCombatAbilityRole.defense};
  }
  return {OculumCombatAbilityRole.support};
}

extension _OculumCombatAbilityBar on _OculumHomePageState {
  bool singleAttackSkillForm(
    CharacterSkillForm form,
    Iterable<OculumStructuredEffect> effects,
  ) {
    if (!oculumCombatAbilityRoles(
      effects,
      explicitType: form.tipo,
    ).contains(OculumCombatAbilityRole.attack)) {
      return false;
    }
    if (effects.any(
      (e) =>
          e.enabled &&
          e.mode != 'prossima_azione' &&
          (oculumStructuredEffectFrequency(e.frequency) > 0 ||
              (e.duration.trim().isNotEmpty && e.duration.trim() != '0') ||
              e.diceDestination == 'durata' &&
                  e.diceExpression.trim().isNotEmpty),
    )) {
      return false;
    }
    final text = oculumNormalizeText(
      '${form.descrizione}\n${form.effetto}\n${form.buff}\n${form.danni}\n${form.note}',
    );
    return !RegExp(
      r'\b(?:fino\s+a\w*|finche|until|permanent\w*)\b'
      r'|\b(?:durata|dura|duration|lasts|per|for)[\s:]+'
      r'(?:\d+(?:d\d+(?:\s*\+\s*\d+)?)?|un[ao]?|due|tre|one|two|three)\s+'
      r'(?:turn\w*|round\w*|azion\w*|action\w*|ripos\w*|rest|fight|combattiment\w*|combat)\b',
    ).hasMatch(text);
  }

  bool deactivateUsedSingleAttackSkill(
    CharacterSkill skill,
    CharacterSkillForm form,
    List<OculumStructuredEffect> effects,
  ) {
    if (!mounted ||
        !skills.contains(skill) ||
        !skill.equipaggiata ||
        skill.passiva ||
        skill.thresholdData.isNotEmpty ||
        (skill.id == _posteaBite && _posteaWolfActiveSheet) ||
        !singleAttackSkillForm(form, effects)) {
      return false;
    }
    setState(() => skill.equipaggiata = false);
    return true;
  }

  Future<void> finishParsedAbilityTargets(
    String text, {
    int? attackTotal,
    int? natural,
  }) async {
    final origin = currentSheetScrollId();
    final limits = oculumAttackTargetLimits(text, oculumTotale());
    if (activeStructuredEffects.any(
      (effect) =>
          effect['type'] == 'pending_target' &&
          effect['effect'] is Map &&
          (effect['effect'] as Map)['recipient'] == 'alleato',
    )) {
      await deliverPendingSupport(
        minimum: limits.minimum,
        maximum: limits.maximum,
      );
    }
    if (!mounted || currentSheetScrollId() != origin) return;
    if (activeStructuredEffects.any(
          (effect) =>
              effect['type'] == 'pending_target' &&
              effect['effect'] is Map &&
              (effect['effect'] as Map)['recipient'] != 'alleato',
        ) &&
        onlineAttackTokens().isNotEmpty) {
      await planOnlineAttack(
        minimumTargets: limits.minimum,
        maximumTargets: limits.maximum,
        preparedAttackTotal: attackTotal,
        preparedAttackNatural: natural,
      );
    }
  }

  Future<bool> defendPendingCombat(String choice) async {
    final onlyLocalTheft =
        realtimeService?.isConnected != true && !localMeccanioCombat;
    final tag = sheetTagAt(schedaCorrente);
    final pending = onlineCombatRequests.values
        .where(
          (request) =>
              request['targetTag'] == tag &&
              request['status'] == 'pending' &&
              (!onlyLocalTheft || request['kind'] == oculumOculumTheftKind) &&
              request['kind'] != 'help' &&
              request['kind'] != 'scout' &&
              request['scope'] == permissionScope &&
              request['encounterId'] == onlineCombatEncounterId,
        )
        .toList();
    if (pending.isEmpty) return false;
    Map<String, dynamic>? selected = pending.first;
    if (pending.length > 1) {
      selected = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (dialog) => SimpleDialog(
          title: const Text('Quale attacco vuoi difendere?'),
          children: [
            for (final request in pending)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(dialog, request),
                child: Text('${request['sourceName']} · ${request['attack']}'),
              ),
          ],
        ),
      );
    }
    if (mounted && selected != null && sheetTagAt(schedaCorrente) == tag) {
      await defendOnlineAttack(
        selected,
        selected['kind'] == oculumOculumTheftKind ? 'canalizzazione' : choice,
      );
    }
    return true;
  }

  Future<void> useCombatRoll(
    OculumCombatAbilityRole role, {
    HiddenEyeStat? stat,
  }) async {
    if (sheetRollReview != null) return;
    alignCombatEncounterForRoll();
    final origin = currentSheetScrollId();
    if (outsideFight && role != OculumCombatAbilityRole.support) {
      aggiungiLog('[FUORI FIGHT] Rientra in battaglia dalle Utility.');
      return;
    }
    if (role == OculumCombatAbilityRole.support && stat?.id == 'meccanica') {
      await repairMeccanio(stat!);
      return;
    }
    if (role == OculumCombatAbilityRole.support && stat?.id == 'medicina') {
      if (!await spendCombatRollResource()) return;
      await tiraSottotrattoOcchio(
        stat!,
        actionLabel: 'Medicina · cura',
        reviewFailure: true,
        onResolved: (natural, total) {
          if (!mounted || currentSheetScrollId() != origin) return;
          final amount = max(0, total) * (natural == 20 ? 2 : 1);
          applyStructuredEffectsOnActivation([
            OculumStructuredEffect(
              type: 'cura',
              resource: 'vita',
              valueExpression: '$amount',
              recipient: 'alleato',
              duration: '0',
            ),
          ], source: 'Medicina${natural == 20 ? ' · cura doppia' : ''}');
        },
      );
      if (mounted && currentSheetScrollId() == origin) {
        await deliverPendingSupport();
        // Cancelling the target picker leaves the completed Medicine roll.
        // A delivered support packet already carries the spend.
        if (mounted && currentSheetScrollId() == origin) {
          await flushPendingCombatTurnResources();
        }
      }
      return;
    }
    if (role == OculumCombatAbilityRole.attack &&
        (onlineCombatTokens().isNotEmpty || currentCombatIsActive())) {
      await planOnlineAttack(initialChoice: stat?.id ?? 'vc');
      return;
    }
    if (role == OculumCombatAbilityRole.defense &&
        await defendPendingCombat(stat?.id ?? 'cm')) {
      return;
    }
    if (!mounted || currentSheetScrollId() != origin) return;
    if (!await spendCombatRollResource()) return;
    if (stat != null) {
      await tiraSottotrattoOcchio(
        stat,
        resourceAlreadySpent: true,
        reviewFailure: true,
        defenseRoll: role == OculumCombatAbilityRole.defense,
        appliesAttackDamageBonus: role == OculumCombatAbilityRole.attack,
      );
    } else {
      await tiraValoreSpeciale(
        role == OculumCombatAbilityRole.attack ? 'VC' : 'CM',
        role == OculumCombatAbilityRole.attack ? vc() : cm(),
        applyGlobalRollModifier: false,
        resourceAlreadySpent: true,
        reviewFailure: true,
      );
    }
  }

  Widget titleCombatRoleEditor(
    String value,
    ValueChanged<String> changed,
  ) => DropdownButtonFormField<String>(
    isExpanded: true,
    initialValue: const ['', 'attacco', 'difesa', 'supporto'].contains(value)
        ? value
        : '',
    decoration: const InputDecoration(
      labelText: 'Gruppo nella barra combattimento',
    ),
    items: const [
      DropdownMenuItem(value: '', child: Text('Automatico dagli effetti')),
      DropdownMenuItem(value: 'attacco', child: Text('Attacco')),
      DropdownMenuItem(value: 'difesa', child: Text('Difesa')),
      DropdownMenuItem(value: 'supporto', child: Text('Supporto e utilità')),
    ],
    onChanged: (value) {
      if (value != null) {
        setState(() => changed(value));
        programmaSalvataggio();
      }
    },
  );

  Widget combatPlacementTypeEditor({
    Key? fieldKey,
    required String label,
    required String initialValue,
    required ValueChanged<String> onChanged,
    String? helper,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      titleCombatRoleEditor(
        oculumAbilityPlacement(initialValue),
        (role) => onChanged(oculumAbilityTypeWithPlacement(initialValue, role)),
      ),
      ExpansionTile(
        title: Text('$label · dettagli avanzati'),
        children: [
          campoModello(
            fieldKey: fieldKey,
            label: label,
            initialValue: initialValue,
            onChanged: onChanged,
            helper: helper,
          ),
        ],
      ),
    ],
  );

  Color combatAbilityResourceColor(Iterable<String> resources) {
    final values = resources.map(oculumNormalizeText).toList();
    if (values.any((v) => v.contains('oculum'))) {
      return statFormulaColor('oculum');
    }
    if (values.any((v) => v.contains('vol'))) {
      return statFormulaColor('volonta');
    }
    if (values.any((v) => v.contains('materia'))) {
      return statFormulaColor('materia');
    }
    if (values.any((v) => v.contains('resilienza') || v.contains('hp'))) {
      return statFormulaColor('resilienza');
    }
    return Theme.of(context).colorScheme.onSurface;
  }

  bool combatAbilityCostAvailable(
    OculumSkillCost? cost,
    String text, {
    CharacterArt? art,
    bool tearSplit = false,
  }) {
    final resolved = cost ?? oculumStructuredCostFromText(text);
    if (resolved == null) return true;
    if (!resolved.isValid(subtraits: hiddenEyeStats)) return false;
    final payments = <String, int>{};
    try {
      for (final item in [resolved, ...resolved.additionalCosts]) {
        final resource = oculumNormalizeEffectResource(item.resource);
        if (resource == 'nessuna') continue;
        final minimum = item.variable
            ? item.minimum
            : oculumEvaluateStructuredEffectValue(
                OculumStructuredEffect(valueExpression: item.amountExpression),
                variables: formulaValueContext(),
                subtraits: hiddenEyeStats,
              );
        payments[resource] = (payments[resource] ?? 0) + max(0, minimum);
      }
    } on FormatException {
      return false;
    }
    bool canPay(Map<String, int> costs) =>
        _artSkillBalancesCover(normalizedArtSkillPayments(costs));
    if (art != null && oculumRiteIsIllness(art)) {
      if (_illnessAffordable(payments, resolved, tearSplit: tearSplit)) {
        return true;
      }
    } else if (canPay(payments)) {
      return true;
    }
    if (resolved.resource != 'oculum' || mortalKi <= 0) return false;
    final ki = payments.remove('oculum') ?? 0;
    payments['ki_mortale'] = (payments['ki_mortale'] ?? 0) + ki;
    return canPay(payments);
  }

  bool combatTextRequirementsMet(String text) =>
      !oculumCombatTextHasUnresolvedRequirement(text) &&
      !RegExp(r'^\s*passiv[ao]\b', caseSensitive: false).hasMatch(text) &&
      RegExp(r'\bRichiede livello\s+(\d+)', caseSensitive: false)
          .allMatches(text)
          .every(
            (m) => leggiNumero(livelloController) >= readIntValue(m.group(1)),
          );

  String titleAbilityText(
    OculumTitle title,
    TitleExtraSkillEntry? config, {
    required bool openSkill,
    TitleOpenEntry? openExtra,
  }) {
    if (openSkill) {
      final original = openExtra?.openSkill ?? title.openSkill;
      if (original.trim().isNotEmpty) return original;
    }
    return config?.descrizione ?? title.skill;
  }

  bool _combatNaturalUnlocked(CharacterSkillForm form) =>
      progressionRequirementsMet(form.unlockRequirements) &&
      leggiNumero(livelloController) >= (int.tryParse(form.livello) ?? 0) &&
      !form.tipo.toLowerCase().contains('passiv') &&
      combatTextRequirementsMet(
        '${form.descrizione}\n${form.effetto}\n${form.buff}\n${form.danni}\n${form.cura}\n${form.difesa}',
      );

  bool combatNaturalFormAvailable(CharacterSkillForm form) =>
      _combatNaturalUnlocked(form) &&
      (form.cooldownStrutturato?.ready ?? true) &&
      (form.effettiStrutturati.any((e) => e.id.startsWith('tear_')) &&
              oculumNormalizeEffectResource(form.costoStrutturato?.resource) ==
                  'obser'
          ? artSkillCostResourceAvailable('obser') + currentOculum() >=
                (form.costoStrutturato!.variable
                    ? form.costoStrutturato!.minimum
                    : readIntValue(form.costoStrutturato!.amountExpression))
          : combatAbilityCostAvailable(
              oculumIsElementalSphereForm(form)
                  ? effectiveElementalSphereCost(form)
                  : form.costoStrutturato,
              form.costo,
            )) &&
      (!form.usaOculumConfigurabile ||
          currentOculum() >= form.oculumMinimoUtilizzabile);

  bool _combatArtUnlocked(
    CharacterArt art,
    ArtSkill skill,
    int form, {
    bool fromGrimoire = false,
  }) =>
      art.sbloccata &&
      (art.inUso || (fromGrimoire && art.incorporata)) &&
      progressionRequirementsMet(skill.unlockRequirementsPerLevel[form - 1]) &&
      !skill.tipoPerLivello(form).toLowerCase().contains('passiv') &&
      combatTextRequirementsMet(skill.testoEvoluzione(form));

  bool combatArtFormAvailable(
    CharacterArt art,
    ArtSkill skill,
    int form, {
    bool fromGrimoire = false,
  }) {
    if (!_combatArtUnlocked(art, skill, form, fromGrimoire: fromGrimoire) ||
        !skill.cooldownPerLivello[form - 1].ready) {
      return false;
    }
    final effects = skill.effettiEvoluzione(form);
    if (effects.any(_callsPosteaPack) &&
        summonAvailabilityIssue(effects.where(_callsPosteaPack)) != null) {
      return false;
    }
    final resource = effectiveArtCostResource(art, skill, form);
    final paid = skill.oculumMinimoPerLivello(form);
    final mix =
        resource == 'obser' &&
        skill.effettiEvoluzione(form).any((e) => e.id.startsWith('tear_'));
    if (mix &&
        !oculumRiteIsIllness(art) &&
        artSkillCostResourceAvailable(resource) + currentOculum() < paid) {
      return false;
    }
    return combatAbilityCostAvailable(
      OculumSkillCost(
        resource: resource,
        amountExpression: mix ? '0' : '$paid',
        minimum: paid,
        maximum: skill.oculumMassimoPerLivello(form),
        variable:
            !mix &&
            oculumRiteIsIllness(art) &&
            skill.oculumMassimoPerLivello(form) > paid,
        additionalCosts: skill.additionalCostsPerLevel[form - 1],
      ),
      '',
      art: art,
      tearSplit: mix,
    );
  }

  Future<void> chooseCombatAbilityForm({
    CharacterSkill? natural,
    CharacterArt? art,
    ArtSkill? artSkill,
    bool Function(CharacterSkillForm)? naturalFormFilter,
    bool Function(int)? artFormFilter,
    bool Function(int)? grimoirePage,
  }) async {
    final origin = currentSheetScrollId();
    final threshold = _thresholdAttacks.containsKey(
      natural?.thresholdData['kind'],
    );
    final thresholdFight = threshold
        ? _eivaAnchor(onlineCombatEncounterId)
        : null;
    final count = natural?.forme.length ?? (art == null ? 0 : artMaxLevel(art));
    final chosen = await showDialog<int>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: Text(natural?.nome ?? artSkill?.nome ?? 'Abilità'),
        children: [
          for (var form = 0; form < count; form++)
            Builder(
              builder: (_) {
                if (artFormFilter?.call(form + 1) == false) {
                  return const SizedBox.shrink();
                }
                final effectForm = natural?.forme[form];
                if (effectForm != null &&
                    naturalFormFilter != null &&
                    !naturalFormFilter(effectForm)) {
                  return const SizedBox.shrink();
                }
                final available = natural != null
                    ? combatNaturalFormAvailable(effectForm!)
                    : grimoirePage?.call(form + 1) ??
                          combatArtFormAvailable(art!, artSkill!, form + 1);
                final mastery = effectForm == null
                    ? ''
                    : oculumTheftMasteryProgress(effectForm.unlockRequirements);
                if (!available && mastery.isEmpty) {
                  return const SizedBox.shrink();
                }
                final description = effectForm == null
                    ? artSkill!.testoEvoluzione(form + 1)
                    : '${effectForm.descrizione}\n${effectForm.effetto}\n${effectForm.buff}\n${effectForm.danni}\n${effectForm.cura}\n${effectForm.difesa}';
                final requirementLocked =
                    !available ||
                    oculumCombatTextHasUnresolvedRequirement(description);
                final structured =
                    effectForm?.effettiStrutturati ??
                    artSkill?.effettiEvoluzione(form + 1) ??
                    const <OculumStructuredEffect>[];
                final cost =
                    effectForm?.costo ??
                    '${artSkill!.oculumMinimoPerLivello(form + 1)}/${artSkill.oculumMassimoPerLivello(form + 1)} ${artSkill.risorsaCostoPerLivello(form + 1)}';
                final timer =
                    effectForm?.cooldownStrutturato ??
                    artSkill?.cooldownPerLivello[form];
                return SimpleDialogOption(
                  onPressed: timer?.ready == false || requirementLocked
                      ? null
                      : () => Navigator.pop(dialog, form),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${artLevelRoman(form + 1)} · $cost${timer?.ready == false ? ' · recupero ${timer!.remaining} ${timer.unit}' : ''}${requirementLocked ? ' · requisito non soddisfatto' : ''}',
                            ),
                            if (mastery.isNotEmpty) Text(mastery),
                            Text(
                              description,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Dettagli con i tuoi valori attuali',
                        icon: const Icon(Icons.info_outline),
                        onPressed: () => showCombatAbilityDetails(
                          name:
                              '${natural?.nome ?? artSkill?.nome ?? 'Abilità'} ${artLevelRoman(form + 1)}',
                          description: description,
                          color: eyePupilGlowColor,
                          effects: structured.isNotEmpty
                              ? structured
                              : oculumResolveAbilityEffects(
                                  const [],
                                  description,
                                  subtraits: hiddenEyeStats,
                                  investedOculum: true,
                                ),
                          cost: cost,
                          cooldown: timer?.ready == false
                              ? '${timer!.remaining} ${timer.unit}'
                              : '',
                          locked: requirementLocked,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
    if (!mounted ||
        chosen == null ||
        currentSheetScrollId() != origin ||
        !_eivaAimValid(_eivaAim)) {
      return;
    }
    if (thresholdFight != null &&
        _eivaAnchor(onlineCombatEncounterId) != thresholdFight) {
      return;
    }
    if (natural != null &&
        (!skills.contains(natural) ||
            chosen >= natural.forme.length ||
            !combatNaturalFormAvailable(natural.forme[chosen]) ||
            naturalFormFilter?.call(natural.forme[chosen]) == false)) {
      return;
    }
    if (art != null &&
        artSkill != null &&
        (!(grimoirePage?.call(chosen + 1) ??
                combatArtFormAvailable(art, artSkill, chosen + 1)) ||
            artFormFilter?.call(chosen + 1) == false)) {
      return;
    }
    final description =
        natural?.forme[chosen].descrizione ??
        artSkill!.testoEvoluzione(chosen + 1);
    final oculumBefore = currentOculum();
    int? riteInvestment;
    final beforeEffects = jsonEncode(activeStructuredEffects);
    final beforeMasked = jsonEncode(pendingMaskedAttack);
    final beforeSandTail = jsonEncode(pendingSandTailAttack);
    final beforeCycleAttack = cyclePreparedAttackSignature;
    final beforeGoblinAttack = (pendingGoblinVanish, pendingGoblinRegalStrike);
    final declaredEffects =
        natural?.forme[chosen].effettiStrutturati ??
        artSkill!.effettiEvoluzione(chosen + 1);
    final recognizedEffects = declaredEffects.isNotEmpty
        ? declaredEffects
        : oculumParseAbilityMechanics(
            description,
            subtraits: hiddenEyeStats,
            investedOculum: true,
          ).effects;
    combatSupportTargeting =
        oculumCombatAbilityRole(recognizedEffects) ==
        OculumCombatAbilityRole.support;
    try {
      if (natural != null && skills.contains(natural)) {
        await usaFormaSkill(natural, skills.indexOf(natural), chosen);
        // The threshold attack already handled its complete declaration.
        if (threshold) return;
      } else if (art != null &&
          artSkill != null &&
          arti.contains(art) &&
          art.skills.contains(artSkill)) {
        await impostaLivelloSkillArt(
          artIndex: arti.indexOf(art),
          skillIndex: art.skills.indexOf(artSkill),
          nuovoLivello: chosen + 1,
          riutilizza: artSkill.livello == chosen + 1,
          grimoirePage: grimoirePage,
          onIllnessInvestment: (amount) => riteInvestment = amount,
        );
      }
    } finally {
      combatSupportTargeting = false;
    }
    final spentOculum =
        riteInvestment ?? max(0, oculumBefore - currentOculum());
    final oculumPowered = spentOculum > 0;

    if (mounted &&
        currentSheetScrollId() == origin &&
        beforeGoblinAttack != (pendingGoblinVanish, pendingGoblinRegalStrike) &&
        onlineAttackTokens().isNotEmpty) {
      await planOnlineAttack(oculumPowered: oculumPowered);
      return;
    }

    if (mounted &&
        currentSheetScrollId() == origin &&
        pendingSandTailAttack.isNotEmpty &&
        beforeSandTail != jsonEncode(pendingSandTailAttack) &&
        onlineAttackTokens().isNotEmpty) {
      await planOnlineAttack(maximumTargets: 1, oculumPowered: oculumPowered);
      return;
    }

    if (mounted &&
        currentSheetScrollId() == origin &&
        pendingMaskedAttack.isNotEmpty &&
        beforeMasked != jsonEncode(pendingMaskedAttack) &&
        onlineAttackTokens().isNotEmpty) {
      await planOnlineAttack(oculumPowered: oculumPowered);
      return;
    }

    if (mounted &&
        currentSheetScrollId() == origin &&
        beforeCycleAttack != cyclePreparedAttackSignature &&
        cycleHasPreparedAttack &&
        onlineAttackTokens().isNotEmpty) {
      await planOnlineAttack(oculumPowered: oculumPowered);
      return;
    }

    if (!mounted ||
        currentSheetScrollId() != origin ||
        beforeEffects == jsonEncode(activeStructuredEffects)) {
      return;
    }
    if (natural?.id == _posteaBite &&
        _posteaWolfActiveSheet &&
        activeStructuredEffects.any((e) => e['effectId'] == _posteaBite) &&
        onlineAttackTokens().isNotEmpty) {
      await planOnlineAttack(maximumTargets: 1);
      return;
    }
    var targetLimits = oculumAttackTargetLimits(
      description,
      spentOculum > 0 ? spentOculum : oculumTotale(),
    );
    for (final pendingEffect in activeStructuredEffects.where(
      (e) => e['type'] == 'pending_target',
    )) {
      final configuredMinimum = readIntValue(pendingEffect['minimumTargets']);
      final configuredMaximum = readIntValue(pendingEffect['maximumTargets']);
      if (configuredMinimum > 0 || configuredMaximum > 0) {
        final low = max(1, configuredMinimum);
        targetLimits = (minimum: low, maximum: max(low, configuredMaximum));
      }
    }
    final pending = activeStructuredEffects
        .where(
          (e) =>
              e['type'] == 'pending_target' &&
              e['effect'] is Map &&
              (e['effect'] as Map)['recipient'] != 'alleato',
        )
        .toList();
    for (final effect in pending) {
      effect['minimumTargets'] = targetLimits.minimum;
      effect['maximumTargets'] = targetLimits.maximum;
    }
    if (activeStructuredEffects.any(
      (e) =>
          e['type'] == 'pending_target' &&
          e['effect'] is Map &&
          (e['effect'] as Map)['recipient'] == 'alleato',
    )) {
      await deliverPendingSupport(
        minimum: targetLimits.minimum,
        maximum: targetLimits.maximum,
      );
      if (!mounted || currentSheetScrollId() != origin) return;
    }
    if (pending.isNotEmpty && onlineAttackTokens().isNotEmpty) {
      await planOnlineAttack(
        minimumTargets: targetLimits.minimum,
        maximumTargets: targetLimits.maximum,
        oculumPowered: oculumPowered,
      );
    }
  }

  Future<void> showCombatAbilityDetails({
    required String name,
    required String description,
    required Color color,
    Iterable<OculumStructuredEffect> effects = const [],
    String cost = '',
    String cooldown = '',
    bool locked = false,
    eiva_settings.FightPanels? panels,
  }) async {
    final resolved = effects.where((effect) => effect.enabled).toList();
    await _showCombatInfo(
      context: context,
      panels: panels,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Row(
          children: [
            Icon(Icons.visibility_outlined, color: color),
            const SizedBox(width: 10),
            Expanded(child: Text(name)),
          ],
        ),
        content: SizedBox(
          width: min(620, max(0, MediaQuery.sizeOf(dialog).width - 48)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (locked)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'Requisito non soddisfatto: questa voce non è considerata sbloccata.',
                    style: TextStyle(
                      color: Theme.of(dialog).colorScheme.error,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              if (description.trim().isNotEmpty)
                SelectableText(description.trim()),
              if (cost.trim().isNotEmpty || cooldown.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (cost.trim().isNotEmpty)
                      Chip(label: Text('Costo · $cost')),
                    if (cooldown.trim().isNotEmpty)
                      Chip(label: Text('Ricarica · $cooldown')),
                  ],
                ),
              ],
              if (resolved.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  'Effetto stimato con i tuoi valori attuali',
                  style: Theme.of(dialog).textTheme.titleSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                for (final effect in resolved)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text(
                      '• ${_combatEffectPreview(effect, variables: formulaValueContext(), subtraits: hiddenEyeStats, level: leggiNumero(livelloController), grade: leggiNumero(gradoController))}',
                    ),
                  ),
              ],
              if (resolved.isEmpty && !locked)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    'Effetto narrativo o personalizzato: il testo completo resta visibile sopra e non viene interpretato come un tiro automatico.',
                    style: Theme.of(dialog).textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: 10),
              Text(
                'Anteprima informativa: non tira dadi e non consuma risorse.',
                style: Theme.of(dialog).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(t('Chiudi', 'Close')),
          ),
        ],
      ),
    );
  }

  Future<void> showCombatSubtraitDetails(
    HiddenEyeStat stat,
    OculumCombatAbilityRole role, {
    eiva_settings.FightPanels? panels,
  }) => showCombatAbilityDetails(
    panels: panels,
    name: '${stat.nome} · ${hiddenEyeTotal(stat)}',
    description:
        'Tiro d20 con bonus attuale ${hiddenEyeTotal(stat)}. ${switch (role) {
          OculumCombatAbilityRole.attack => 'Puoi usarlo per attaccare: il bersaglio risolve la difesa e le protezioni in ordine.',
          OculumCombatAbilityRole.defense => 'Puoi usarlo per difenderti dall’attacco selezionato; il risultato determina se l’effetto viene evitato, ridotto o applicato.',
          OculumCombatAbilityRole.support => 'Tiro di supporto/utilità. Il bonus deriva dai valori attuali della scheda.',
        }}${stat.id == 'strategia' ? ' Con Strategia +5 è selezionabile anche in attacco; l’aiuto al tiro conserva il bonus configurato.' : ''}${stat.id == 'concentrazione' && hiddenEyeTotal(stat) >= 10 ? ' In fight, se il d20 supera 10, prepara il bonus previsto alla prossima azione.' : ''}${stat.id == 'adattamento' && hiddenEyeTotal(stat) >= 10 ? ' In fight, se il d20 supera 10, prepara la riduzione del prossimo danno.' : ''}',
    color: hiddenEyeStatIdentityColor(stat),
  );

  Widget defenseRollControls(StateSetter refresh, String origin) {
    final available = hiddenEyeStats
        .where(oculumCombatSubtraitSelectable)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Aggiungi tiro difensivo'),
          onPressed: available.any((s) => !combatDefenseRollIds.contains(s.id))
              ? () async {
                  final selected = await showDialog<String>(
                    context: context,
                    builder: (dialog) => SimpleDialog(
                      title: const Text('Aggiungi tiro difensivo'),
                      children: [
                        for (final stat in available.where(
                          (s) => !combatDefenseRollIds.contains(s.id),
                        ))
                          SimpleDialogOption(
                            onPressed: () => Navigator.pop(dialog, stat.id),
                            child: Text(
                              stat.nome,
                              style: TextStyle(
                                color: hiddenEyeStatIdentityColor(stat),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                  if (!mounted ||
                      currentSheetScrollId() != origin ||
                      selected == null) {
                    return;
                  }
                  refresh(() => combatDefenseRollIds.add(selected));
                  programmaSalvataggio();
                }
              : null,
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final stat in available.where(
              (s) => combatDefenseRollIds.contains(s.id),
            ))
              InputChip(
                label: Text(
                  stat.nome,
                  style: TextStyle(color: hiddenEyeStatIdentityColor(stat)),
                ),
                deleteIcon: Icon(
                  Icons.remove_circle_outline,
                  color: hiddenEyeStatIdentityColor(stat),
                  size: 18,
                ),
                deleteButtonTooltipMessage: 'Rimuovi ${stat.nome}',
                onDeleted: () {
                  refresh(() => combatDefenseRollIds.remove(stat.id));
                  programmaSalvataggio();
                },
              ),
          ],
        ),
      ],
    );
  }

  bool get canShowMeditation {
    if (parasiteOwnerLocked ||
        currentCombatIsActive() ||
        schedaCorrente < 0 ||
        schedaCorrente >= schedePersonaggio.length) {
      return false;
    }
    return controlsOnlineCombatSheet(sheetTagAt(schedaCorrente));
  }

  bool get meditationSpent => planarState[_meditationUseKey] == true;

  Future<void> useMeditation() async {
    alignCombatEncounterForRoll();
    if (!canShowMeditation || meditationSpent || _meditationInProgress) return;

    final origin = (
      currentSheetScrollId(),
      permissionScope,
      permissionCampaignId,
    );
    _meditationInProgress = true;
    try {
      if (!await spendCombatRollResource(grantFastRollBonus: false) ||
          !mounted ||
          (currentSheetScrollId(), permissionScope, permissionCampaignId) !=
              origin ||
          !canShowMeditation ||
          meditationSpent) {
        return;
      }

      final natural = Random.secure().nextInt(20) + 1;
      final amount = natural * 2 ~/ 3;
      var lifeGained = 0;
      setState(() {
        planarState[_meditationUseKey] = true;
        final lifeBefore = hpCorrenti();
        if (amount > 0 && lifeBefore < maxHp()) {
          applyStructuredHealing('vita', amount);
          lifeGained = max(0, hpCorrenti() - lifeBefore);
        }
        final oculumGained = addOculum(amount, scheduleSave: false);
        if (oculumGained > 0) recordCurrentOculumProgress();
        risultato = t(
          '[MEDITAZIONE] d20 $natural · recupero base $amount · Vita +$lifeGained · Oculum +$oculumGained.',
          '[MEDITATION] d20 $natural · base recovery $amount · Life +$lifeGained · Oculum +$oculumGained.',
        );
        aggiungiLog(risultato);
      });
      if (lifeGained > 0) sendRealtimeHpChanged();
      programmaSalvataggio();
      await flushPendingCombatTurnResources();
    } finally {
      _meditationInProgress = false;
    }
  }

  bool get canSharpenWeapons =>
      !parasiteOwnerLocked &&
      schedaCorrente >= 0 &&
      schedaCorrente < schedePersonaggio.length &&
      controlsOnlineCombatSheet(sheetTagAt(schedaCorrente));

  bool _isSharpenableWeapon(InventoryItem item) {
    final uses = oculumEquipmentUses(item);
    return item.arma &&
        item.quantita > 0 &&
        uses > 0 &&
        uses < oculumEquipmentCapacity(item);
  }

  Future<void> sharpenWeapon() async {
    alignCombatEncounterForRoll();
    if (!canSharpenWeapons || _weaponSharpeningInProgress) return;
    final weapons = inventario.where(_isSharpenableWeapon).toList();
    if (weapons.isEmpty) return;

    final inFight = currentCombatIsActive();
    final percent = inFight ? 15 : 30;
    int restoreAmount(int capacity) => capacity * percent ~/ 100;
    (String, String, String, String) scope() => (
      currentSheetScrollId(),
      permissionScope,
      permissionCampaignId,
      onlineCombatEncounterId,
    );
    final origin = scope();
    bool stillEligible(InventoryItem item) =>
        mounted &&
        scope() == origin &&
        canSharpenWeapons &&
        currentCombatIsActive() == inFight &&
        inventario.contains(item) &&
        _isSharpenableWeapon(item);

    _weaponSharpeningInProgress = true;
    try {
      final weapon = await showDialog<InventoryItem>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(t('Riaffila un’arma', 'Sharpen a weapon')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t(
                  'Recupera il $percent% della capacità dell’arma, arrotondato per difetto.',
                  'Restore $percent% of the weapon’s capacity, rounded down.',
                ),
              ),
              if (inFight) Text(t('Costo: un’Azione.', 'Cost: one Action.')),
              ...weapons.map((weapon) {
                final before = oculumEquipmentUses(weapon);
                final capacity = oculumEquipmentCapacity(weapon);
                final after = min(capacity, before + restoreAmount(capacity));
                return ListTile(
                  title: Text(weapon.nome),
                  subtitle: Text('$before → $after / $capacity'),
                  onTap: () => Navigator.pop(dialog, weapon),
                );
              }),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(t('Annulla', 'Cancel')),
            ),
          ],
        ),
      );
      if (weapon == null || !stillEligible(weapon)) return;
      if (inFight) {
        final spent = await requestUtilitySpend(
          'azione',
          preferFreeReaction: false,
          grantFastRollBonus: false,
        );
        if (!spent) {
          if (mounted) {
            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
              SnackBar(
                content: Text(
                  t(
                    'Riaffila non eseguita. Controlla il turno e le Azioni disponibili.',
                    'Sharpen cancelled. Check the turn and available Actions.',
                  ),
                ),
              ),
            );
          }
          return;
        }
        if (!stillEligible(weapon)) {
          await flushPendingCombatTurnResources();
          return;
        }
      }

      setState(() {
        final capacity = oculumEquipmentCapacity(weapon);
        final gained = oculumRestoreEquipmentWear(
          weapon,
          restoreAmount(capacity),
        );
        final remaining = oculumEquipmentUses(weapon);
        invalidateDerivedDataCaches();
        risultato = t(
          '[RIAFFILA] ${weapon.nome} · +$gained usi · $remaining/$capacity.',
          '[SHARPEN] ${weapon.nome} · +$gained uses · $remaining/$capacity.',
        );
        aggiungiLog(risultato);
      });
      programmaSalvataggio(invalidateCaches: false);
      if (inFight) await flushPendingCombatTurnResources();
    } finally {
      _weaponSharpeningInProgress = false;
    }
  }

  /// Vitalium is a separate, confirmed self-use, even on a pending defense.
  /// Never attach its cost to a target, a die roll or a defense retry.
  Widget _vitaliumActions({
    String? encounterId,
    eiva_settings.FightPanels? panels,
    ValueChanged<VoidCallback>? onChoose,
    int defensesToRoll = 0,
  }) {
    final stock = vitaliumAvailability(encounterId: encounterId);
    if (!stock.canRaw && !stock.canRefined) return const SizedBox.shrink();
    final ownSheet = currentSheetScrollId();
    Widget button(bool refined) {
      final label = refined ? _refinedVitalium : _rawVitalium;
      final quantity = refined
          ? '×${stock.refinedUnits}'
          : '${stock.totalGrams} g';
      void use() {
        if (!mounted ||
            panels?.closed == true ||
            currentSheetScrollId() != ownSheet) {
          return;
        }
        unawaited(
          useVitalium(
            refined: refined,
            encounterId: encounterId,
            panels: panels,
          ),
        );
      }

      return FilledButton.icon(
        key: ValueKey('fight-vitalium-${refined ? "refined" : "raw"}'),
        style: oculumFightActionStyle(defend: true).copyWith(
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          ),
        ),
        onPressed: () => onChoose == null ? use() : onChoose(use),
        icon: Icon(
          refined ? Icons.auto_awesome : Icons.water_drop_outlined,
          size: 18,
        ),
        label: Text(
          '$label   $quantity',
          textAlign: TextAlign.center,
          softWrap: true,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            [
              t(
                'Cura personale · ${stock.turnCost}',
                'Self-heal · ${stock.turnCost}',
              ),
              if (defensesToRoll == 1)
                t('La difesa resta da tirare', 'Defense roll still required')
              else if (defensesToRoll > 1)
                t(
                  'Restano $defensesToRoll difese da tirare',
                  '$defensesToRoll defense rolls still required',
                ),
            ].join('\n'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 7),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (stock.canRaw) button(false),
              if (stock.canRefined) button(true),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> showCombatActionPanel(
    OculumCombatAbilityRole role, {
    String? encounterId,
    eiva_settings.FightPanels? panels,
    _EivaAim? attackAim,
  }) async {
    bool current() =>
        mounted &&
        panels?.closed != true &&
        (encounterId == null || onlineCombatEncounterId == encounterId);
    if (!current()) return;
    if (!requireConfirmedSheetRoll()) return;
    if (encounterId == null) alignCombatEncounterForRoll();
    final anchor = encounterId == null ? null : _eivaAnchor(encounterId);
    if (encounterId != null &&
        (anchor == null || !_eivaSheetEditable(anchor))) {
      return;
    }
    Widget liveCommands(Widget child) {
      if (anchor == null) return child;
      return ListenableBuilder(
        listenable: Listenable.merge([
          _eivaRevision,
          activeSheetSummaryRevision,
        ]),
        child: child,
        builder: (context, controls) {
          if (current() && _eivaSheetEditable(anchor)) return controls!;
          return AlertDialog(
            title: Text(t('Comandi non disponibili', 'Commands unavailable')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(t('Chiudi', 'Close')),
              ),
            ],
          );
        },
      );
    }

    if (parasiteOwnerLocked) {
      await showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Controllo del parassita'),
          content: parasiteEscapePanel(),
        ),
      );
      return;
    }
    if (isLarvalParasite && role == OculumCombatAbilityRole.attack) {
      await planOnlineAttack(attackAim: attackAim);
      return;
    }
    // Entering combat can persist a cooldown and notify the sheet underneath
    // this route. Do it once before the dialog, never in its build callback.
    synchronizeFightStartCooldowns();
    final origin = currentSheetScrollId();
    final selected = await showDialog<VoidCallback>(
      context: context,
      builder: (dialog) => panels?.track(dialog) == false
          ? const SizedBox.shrink()
          : liveCommands(
              StatefulBuilder(
                builder: (context, refresh) => AlertDialog(
                  scrollable: true,
                  insetPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 16,
                  ),
                  title: Text(switch (role) {
                    OculumCombatAbilityRole.attack => t('Attacco', 'Attack'),
                    OculumCombatAbilityRole.defense => t('Difesa', 'Defense'),
                    OculumCombatAbilityRole.support => t(
                      'Supporto e utilità',
                      'Help and utility',
                    ),
                  }),
                  content: SizedBox(
                    width: min(
                      720,
                      max(0, MediaQuery.sizeOf(dialog).width - 48),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _vitaliumActions(
                          encounterId: encounterId,
                          panels: panels,
                          onChoose: (action) => Navigator.pop(dialog, action),
                        ),
                        combatAbilityQuickBar(
                          onlyRole: role,
                          panels: panels,
                          onChoose: (action) => Navigator.pop(dialog, action),
                        ),
                        ...stat35ActionWidgets(
                          role,
                          select: (action) => Navigator.pop(dialog, action),
                        ),
                        ...stat20ActionWidgets(
                          role,
                          select: (action) => Navigator.pop(dialog, action),
                        ),
                        ...statOpenActionWidgets(
                          role,
                          select: (action) => Navigator.pop(dialog, action),
                        ),
                        if (role != OculumCombatAbilityRole.defense)
                          ...elementalSphereOpportunityActions(
                            (action) => Navigator.pop(dialog, action),
                          ),
                        if (role == OculumCombatAbilityRole.attack)
                          ...imbrytoadSpitActions(
                            (action) => Navigator.pop(dialog, action),
                          ),
                        if (isLunarGuardianCoreCreature &&
                            role != OculumCombatAbilityRole.attack)
                          lunarGuardianCorePanel(),
                        if (role == OculumCombatAbilityRole.support) ...[
                          totalPowerBurstStatus(),
                          provokerShieldStatus(),
                          guardianGoldificationControls(),
                          if (hasCondition(oculumSolarGoldCondition))
                            solarObserverGoldificationControls(
                              refresh: () {
                                if (context.mounted) refresh(() {});
                              },
                            ),
                          if (elementalSphereFrozen)
                            elementalSphereIceControls(
                              refresh: () {
                                if (context.mounted) refresh(() {});
                              },
                            ),
                          if (canShatterElementalSphereIceForAlly)
                            ListTile(
                              leading: const Icon(Icons.ac_unit),
                              title: Text(
                                t('Colpisci il ghiaccio', 'Shatter the ice'),
                              ),
                              subtitle: Text(
                                t(
                                  'Fuoco o Lava · 1 Azione',
                                  'Fire or Lava · 1 Action',
                                ),
                              ),
                              onTap: () => Navigator.pop(
                                dialog,
                                () => unawaited(selectElementalSphereIceAlly()),
                              ),
                            ),
                          wingFlightUtilityControls(),
                          ...oculiathHoldControls(
                            (action) => Navigator.pop(dialog, action),
                          ),
                          ...piovraGripControls(
                            (action) => Navigator.pop(dialog, action),
                          ),
                          ...necthrallFightControls(
                            (action) => Navigator.pop(dialog, action),
                          ),
                          escapeUtilityControls(),
                          escapeRequestsPanel(),
                          if (canSharpenWeapons &&
                              inventario.any(_isSharpenableWeapon))
                            ListTile(
                              leading: const Icon(Icons.handyman_outlined),
                              enabled: !_weaponSharpeningInProgress,
                              title: Text(t('Riaffila', 'Sharpen')),
                              subtitle: Text(
                                t(
                                  'Recupera usi di un’arma non ancora rotta.',
                                  'Restore uses to a weapon that has not broken.',
                                ),
                              ),
                              onTap: _weaponSharpeningInProgress
                                  ? null
                                  : () => Navigator.pop(
                                      dialog,
                                      () => unawaited(sharpenWeapon()),
                                    ),
                            ),
                          if (canShowMeditation)
                            ListTile(
                              leading: const Icon(Icons.self_improvement),
                              enabled:
                                  !meditationSpent && !_meditationInProgress,
                              title: Text(t('Meditazione', 'Meditation')),
                              subtitle: Text(
                                meditationSpent
                                    ? t(
                                        'Disponibile dopo il prossimo Riposo Lungo.',
                                        'Available after the next Long Rest.',
                                      )
                                    : t(
                                        'Tira 1d20 naturale. Recuperi due terzi del risultato, arrotondati per difetto, sia in Vita sia in Oculum. Un uso per Riposo Lungo.',
                                        'Roll a natural d20. Restore two thirds of the result, rounded down, to both Life and Oculum. Once per Long Rest.',
                                      ),
                              ),
                              onTap: meditationSpent || _meditationInProgress
                                  ? null
                                  : () => Navigator.pop(
                                      dialog,
                                      () => unawaited(useMeditation()),
                                    ),
                            ),
                        ],
                        if (role == OculumCombatAbilityRole.defense)
                          for (final volley
                              in maskedInterruptibleVolleys.toList())
                            OutlinedButton.icon(
                              onPressed: () {
                                Navigator.pop(dialog);
                                unawaited(interruptMaskedVolley(volley));
                              },
                              icon: const Icon(Icons.front_hand),
                              label: Text(
                                'Interrompi raffica · colpo ${readIntValue(volley['maskedHitIndex']) + 1} · serve critico',
                              ),
                            ),
                        if (role == OculumCombatAbilityRole.support &&
                            isMountedInMecha)
                          OutlinedButton(
                            onPressed: () {
                              Navigator.pop(dialog);
                              unawaited(exitMecha());
                            },
                            child: const Text('Esci dal mecha · Azione'),
                          ),
                        if (role == OculumCombatAbilityRole.support &&
                            planarState['mechaExplosion'] is Map)
                          OutlinedButton(
                            onPressed: () {
                              Navigator.pop(dialog);
                              unawaited(showMechaExplosionEscape());
                            },
                            child: const Text('Fuga dall’esplosione del mecha'),
                          ),
                        if (readIntValue(planarState['scostuRifleAmmo']) > 0)
                          OutlinedButton.icon(
                            icon: const Icon(Icons.gps_fixed),
                            label: Text(
                              '${planarState['scostuRifleHolstered'] == true ? 'Impugna' : 'Riponi'} fucile · ${planarState['scostuRifleAmmo']} colpi',
                            ),
                            onPressed: () {
                              setState(
                                () => planarState['scostuRifleHolstered'] =
                                    planarState['scostuRifleHolstered'] != true,
                              );
                              Navigator.pop(dialog);
                              programmaSalvataggio();
                            },
                          ),
                        if (rabbitHatReady &&
                            (role == OculumCombatAbilityRole.attack ||
                                role == OculumCombatAbilityRole.support)) ...[
                          Text(
                            'Cappello · ${const ['Instabile', 'Stabile', 'Perfetto'][readIntValue(planarState['rabbitHatStage']) - 1]}',
                          ),
                          OutlinedButton(
                            onPressed: () {
                              Navigator.pop(dialog);
                              unawaited(useRabbitHat(release: true));
                            },
                            child: const Text('Lancia · incluso nell’Azione'),
                          ),
                          if (readIntValue(planarState['rabbitHatStage']) <
                              3) ...[
                            OutlinedButton(
                              onPressed: () {
                                Navigator.pop(dialog);
                                unawaited(useRabbitHat(charge: true));
                              },
                              child: const Text('Carica ancora · una Azione'),
                            ),
                            OutlinedButton(
                              onPressed: () {
                                Navigator.pop(dialog);
                                unawaited(
                                  useRabbitHat(charge: true, release: true),
                                );
                              },
                              child: const Text(
                                'Carica e lancia · una sola Azione',
                              ),
                            ),
                          ],
                        ],
                        if (planarState['rabbitChains'] == true &&
                            role == OculumCombatAbilityRole.support)
                          for (final id in ['forza', 'riflessi'])
                            OutlinedButton(
                              onPressed: () {
                                Navigator.pop(dialog);
                                unawaited(escapeRabbitChains(id));
                              },
                              child: Text('Liberati dalle catene · $id'),
                            ),
                        if (role == OculumCombatAbilityRole.support &&
                            readIntValue(planarState['oblivionMemoryStage']) >
                                0)
                          for (final stat in hiddenEyeStats.where(
                            (s) => const {
                              'resistenza',
                              'canalizzazione',
                              'memoria',
                              'controllo_corporeo',
                              'crepa',
                            }.contains(s.id),
                          ))
                            OutlinedButton.icon(
                              onPressed: () {
                                Navigator.pop(dialog);
                                unawaited(controlOblivionMemory(stat.id));
                              },
                              icon: const Icon(Icons.psychology),
                              label: Text(
                                'Controlla Oblio · ${stat.nome} · stadio ${planarState['oblivionMemoryStage']}/5',
                              ),
                            ),
                        if (role == OculumCombatAbilityRole.support &&
                            ownsMeccanio(sheetTagAt(schedaCorrente)))
                          OutlinedButton.icon(
                            onPressed: canUseMeccanioEmpathy
                                ? () {
                                    Navigator.pop(dialog);
                                    unawaited(useMeccanioEmpathy());
                                  }
                                : null,
                            icon: const Icon(Icons.favorite_outline),
                            label: Text(
                              canUseMeccanioEmpathy
                                  ? 'Empatia · riduci il rifiuto comandi'
                                  : 'Empatia · recupera con un riposo',
                            ),
                          ),
                        if (role == OculumCombatAbilityRole.support &&
                            ownsMeccanio(sheetTagAt(schedaCorrente)))
                          OutlinedButton.icon(
                            onPressed: canUseMeccanioEmpathy
                                ? () {
                                    Navigator.pop(dialog);
                                    unawaited(
                                      useMeccanioEmpathy(deception: true),
                                    );
                                  }
                                : null,
                            icon: const Icon(Icons.theater_comedy_outlined),
                            label: const Text(
                              'Inganno · stesso uso di Empatia · dado <12: +10% rifiuto',
                            ),
                          ),
                        if (role == OculumCombatAbilityRole.support &&
                            !ownsMeccanio(sheetTagAt(schedaCorrente)) &&
                            schedePersonaggio.any(
                              (s) =>
                                  isMeccanioBookId(
                                    '${s['monsterBookSourceId'] ?? ''}',
                                  ) &&
                                  '${s['meccanioOwnerTag'] ?? ''}'.isEmpty,
                            ))
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(dialog);
                              unawaited(tryTameMeccanio());
                            },
                            icon: const Icon(Icons.build_outlined),
                            label: const Text('Meccanica · addestra Meccanio'),
                          ),
                        if (role == OculumCombatAbilityRole.support)
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(dialog);
                              unawaited(parasiteMedicineTreatment());
                            },
                            icon: const Icon(Icons.healing),
                            label: const Text('Medicina · cura infestazione'),
                          ),
                        if (feralisFuryActive)
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(dialog);
                              stopFeralisFury();
                            },
                            icon: const Icon(Icons.close),
                            label: const Text('Termina Furia · gratuito'),
                          ),
                        if (role == OculumCombatAbilityRole.support &&
                            haPermessiMaster)
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(dialog);
                              unawaited(createLavastrelloNest());
                            },
                            icon: const Icon(Icons.volcano_outlined),
                            label: const Text(
                              'Crea tana Lavastrello · 5 uscite',
                            ),
                          ),
                        if (role == OculumCombatAbilityRole.support &&
                            knowsLavastrelloNest)
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(dialog);
                              unawaited(searchLavastrelloNest());
                            },
                            icon: const Icon(Icons.search),
                            label: const Text(
                              'Cerca tana · Percezione con Vantaggio',
                            ),
                          ),
                        if (role == OculumCombatAbilityRole.defense)
                          defenseRollControls(refresh, origin),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialog),
                      child: Text(t('Chiudi', 'Close')),
                    ),
                  ],
                ),
              ),
            ),
    );
    if (current() &&
        selected != null &&
        currentSheetScrollId() == origin &&
        (anchor == null || _eivaSheetEditable(anchor)) &&
        (encounterId == null || _eivaAnchor(encounterId) == anchor)) {
      if (attackAim == null) {
        selected();
      } else if (_eivaAimValid(attackAim)) {
        // A single dispatch can continue via several asynchronous ability
        // handlers. Scope the hint to them, never to an unrelated tap in the next command.
        runZoned(selected, zoneValues: {_eivaAimKey: attackAim});
      }
    }
  }

  Widget combatAbilityQuickBar({
    OculumCombatAbilityRole? onlyRole,
    ValueChanged<VoidCallback>? onChoose,
    bool onlyOpens = false,
    eiva_settings.FightPanels? panels,
  }) {
    bool canAccess() =>
        mounted &&
        panels?.closed != true &&
        (schedePersonaggio.isEmpty
            ? realtimeService?.isConnected != true && !currentCombatIsActive()
            : _stat35CanEdit &&
                  !readBoolValue(
                    schedePersonaggio[schedaCorrente]['realtimeSharedSheet'],
                  ) &&
                  (!currentCombatIsActive() ||
                      controlsOnlineCombatSheet(sheetTagAt(schedaCorrente))));
    if (onlyRole != null && !canAccess()) return const SizedBox.shrink();
    Set<OculumCombatAbilityRole> rolesFor(
      Iterable<OculumStructuredEffect> effects, {
      String explicitType = '',
    }) => oculumCombatAbilityRoles(
      effects,
      explicitType: explicitType,
      variables: formulaValueContext(),
    );

    final entries = <_CombatQuickEntry>[];
    final blocked = <_CombatBlocked>[];
    void unavailable(
      String name,
      Set<OculumCombatAbilityRole> roles, {
      OculumAbilityCooldown? cooldown,
      OculumSkillCost? cost,
      String? reason,
    }) {
      if (onlyRole == null || !roles.contains(onlyRole)) return;
      if (cooldown != null && !cooldown.ready) {
        reason =
            '${t("Ricarica", "Cooldown")} · ${cooldown.remaining} ${cooldown.unit}';
      }
      if (reason == null &&
          cost != null &&
          cost.isValid(subtraits: hiddenEyeStats)) {
        final price = <String>[];
        for (final charge in [cost, ...cost.additionalCosts]) {
          final resource = charge.resource;
          if (resource == 'nessuna') continue;
          final label = resource.contains(':')
              ? t('oggetto o materiale', 'item or material')
              : oculumArtSkillCostResourceLabel(
                  resource,
                  english: linguaInglese,
                );
          price.add(
            '${charge.variable ? charge.minimum : charge.amountExpression} $label',
          );
        }
        if (price.isNotEmpty) {
          reason =
              '${t("Risorse insufficienti", "Insufficient resources")} · ${price.join(" + ")}';
        }
      }
      if (reason != null) blocked.add((name: name, reason: reason));
    }

    if (!onlyOpens && canActivatePosteaTransformArmor) {
      entries.add((
        origin: _CombatOrigin.gear,
        name: t('Trasformazione Postea', 'Postea transformation'),
        roles: {OculumCombatAbilityRole.support},
        color: eyePupilGlowColor,
        enabled: true,
        hint: t(
          'Attivazione gratuita, una volta per Riposo Lungo. I valori attivi sono modificabili nell’oggetto.',
          'Free activation, once per Long Rest. Active values can be edited on the item.',
        ),
        details: null,
        use: activatePosteaTransformArmor,
      ));
    }
    for (final shield in onlyOpens ? const <bool>[] : const [true, false]) {
      final shot = availableGunFollowup(shield);
      if (shot == null) continue;
      final name = shield ? 'Gun Shield' : 'Gunblade';
      entries.add((
        origin: _CombatOrigin.gear,
        name: '$name · ${t('Colpo gratuito', 'Free shot')}',
        roles: {
          shield
              ? OculumCombatAbilityRole.defense
              : OculumCombatAbilityRole.attack,
        },
        color: shield ? secondaryColor : eyePupilGlowColor,
        enabled: true,
        hint: t(
          '${shot.name} · ${shot.damage} Danni perforanti · recupero ${shot.cooldown} turni personali.',
          '${shot.name} · ${shot.damage} Piercing Damage · cooldown ${shot.cooldown} personal turns.',
        ),
        details: null,
        use: () => unawaited(fireGunFollowup(shield)),
      ));
    }
    if (!onlyOpens &&
        !currentCombatIsActive() &&
        namedStructuredCooldowns().any(
          (entry) =>
              !entry.cooldown.startsReady &&
              entry.cooldown.amount > 0 &&
              oculumTurnUnit(entry.cooldown.unit) == 'turni',
        )) {
      entries.add((
        origin: _CombatOrigin.rolls,
        name: 'Prepara ricariche iniziali',
        roles: {OculumCombatAbilityRole.support},
        color: eyePupilGlowColor,
        enabled: true,
        hint:
            'Seleziona le capacità da preparare fuori battaglia: 6 secondi per turno, con conto alla rovescia.',
        details: null,
        use: () => unawaited(showFightStartPreparations()),
      ));
    }
    if (!onlyOpens && onlyRole != null) {
      final attack = onlyRole == OculumCombatAbilityRole.attack;
      final support = onlyRole == OculumCombatAbilityRole.support;
      if (attack &&
          (onlineCombatTokens().isNotEmpty || currentCombatIsActive())) {
        entries.add((
          origin: _CombatOrigin.rolls,
          name: 'Bersaglio del fight',
          roles: {onlyRole},
          color: eyePupilGlowColor,
          enabled: true,
          hint: 'Scegli il bersaglio e il tiro nel fight della tua scheda.',
          details: null,
          use: () => unawaited(planOnlineAttack()),
        ));
      }
      entries.add((
        origin: _CombatOrigin.rolls,
        name: support
            ? t('Aiuta compagno', 'Help ally')
            : '${attack ? 'VC' : 'CM'} +${attack ? vc() : cm()}',
        roles: {onlyRole},
        color: support
            ? primaryColor
            : attack
            ? Colors.redAccent
            : Colors.blueAccent,
        enabled: true,
        hint: support ? 'Tiro di aiuto compagno' : 'Tiro ordinario',
        details: null,
        use: () {
          if (support) {
            unawaited(tiraAiutaCompagno());
          } else {
            unawaited(useCombatRoll(onlyRole));
          }
        },
      ));
      if (support) {
        entries.add((
          origin: _CombatOrigin.rolls,
          name: 'Cura · valore concordato',
          roles: {onlyRole},
          color: statFormulaColor('resilienza'),
          enabled: true,
          hint:
              'Applica una cura già determinata con il Master, senza un nuovo tiro.',
          details: null,
          use: () => unawaited(manualPartyHealing()),
        ));
      }
      final allowed = switch (onlyRole) {
        OculumCombatAbilityRole.attack => const {
          'schianto',
          'forza',
          'riflessi',
          'manifestazione_potere',
          'strategia',
          'precisione',
        },
        OculumCombatAbilityRole.defense => combatDefenseRollIds,
        OculumCombatAbilityRole.support => {
          if (!isMeccanio) 'medicina',
          if (meccanioRepairTargets().isNotEmpty) 'meccanica',
          if (currentCombatIsActive())
            for (final stat in hiddenEyeStats)
              if (const {'concentrazione', 'adattamento'}.contains(stat.id) &&
                  hiddenEyeTotal(stat) >= 10)
                stat.id,
        },
      };
      for (final stat in hiddenEyeStats.where(
        (s) => oculumCombatSubtraitSelectable(s) && allowed.contains(s.id),
      )) {
        entries.add((
          origin: _CombatOrigin.rolls,
          name:
              '${stat.nome} +${hiddenEyeTotal(stat) + hiddenEyeStatRollQuickBonus(stat) + tiroGlobaleBonus()}',
          roles: {onlyRole},
          color: hiddenEyeStatIdentityColor(stat),
          enabled: true,
          hint: const {'concentrazione', 'adattamento'}.contains(stat.id)
              ? 'Utility di combattimento: attiva il beneficio al prossimo momento utile.'
              : 'Tiro alternativo: descrivi e motiva come lo usi.',
          details: () =>
              showCombatSubtraitDetails(stat, onlyRole, panels: panels),
          use: () => unawaited(useCombatRoll(onlyRole, stat: stat)),
        ));
      }
    }
    for (final title in {...titoli, ...trattiRazziali}) {
      final hasSlot = availableTitleSlot(title) != null;
      void addTitleSkill(
        TitleExtraSkillEntry? extra, {
        bool openSkill = false,
        TitleOpenEntry? openExtra,
      }) {
        final text = titleAbilityText(
          title,
          extra,
          openSkill: openSkill,
          openExtra: openExtra,
        );
        final configured = extra?.effects ?? title.skillEffects;
        if ((text.trim().isEmpty && configured.isEmpty) ||
            RegExp(r'^\s*passiv[ao]\b', caseSensitive: false).hasMatch(text)) {
          return;
        }
        final effects = oculumResolveAbilityEffects(
          configured,
          text,
          subtraits: hiddenEyeStats,
        );
        final cost =
            (extra == null ? title.skillCost : extra.cost) ??
            oculumStructuredCostFromText(text);
        final cooldown = extra == null ? title.skillCooldown : extra.cooldown;

        final owner = openExtra?.nome ?? title.openName;
        final skillName = extra?.nome.trim() ?? '';
        final name = openSkill
            ? '${skillName.isNotEmpty
                  ? skillName
                  : owner.trim().isEmpty
                  ? title.nome
                  : owner} · Skill Open · ${title.nome}'
            : extra == null
            ? '${title.nome} · Titolo'
            : '${skillName.isEmpty ? 'Skill extra' : skillName} · ${title.nome} · Titolo';
        final requirementsMet =
            hasSlot &&
            (!openSkill || title.evoluto) &&
            combatTextRequirementsMet(text);

        final skillRoles = rolesFor(
          effects,
          explicitType: extra?.combatRole ?? title.skillCombatRole,
        );
        final enabled =
            requirementsMet &&
            (cooldown?.ready ?? true) &&
            combatAbilityCostAvailable(cost, text);
        if (!enabled && requirementsMet) {
          unavailable(name, skillRoles, cooldown: cooldown, cost: cost);
        }
        final color = combatAbilityResourceColor([cost?.resource ?? 'nessuna']);
        entries.add((
          origin: openSkill
              ? _CombatOrigin.opens
              : trattiRazziali.contains(title)
              ? _CombatOrigin.traits
              : _CombatOrigin.titles,
          name: name,
          roles: skillRoles,
          color: color,
          enabled: enabled,
          hint: cooldown?.ready == false
              ? 'Ricarica ${cooldown!.remaining} ${cooldown.unit} · $text'
              : text,
          details: () => showCombatAbilityDetails(
            panels: panels,
            name: name,
            description: text,
            color: color,
            effects: effects,
            cost: cost == null
                ? ''
                : [
                    for (final item in [cost, ...cost.additionalCosts])
                      if (item.resource != 'nessuna')
                        '${item.variable ? "${item.minimum}/${item.maximum}" : item.amountExpression} ${item.resource}',
                  ].join(' + '),
            cooldown: cooldown == null
                ? ''
                : '${cooldown.remaining} ${cooldown.unit}',
            locked: !requirementsMet,
          ),
          use: () => usaSkillTitolo(
            title,
            skillExtra: extra,
            openSkill: openSkill,
            openExtra: openExtra,
          ),
        ));
      }

      if (!onlyOpens) {
        addTitleSkill(null);
        for (final extra in title.skillExtra) {
          addTitleSkill(extra);
        }
      }
      void addTitleOpen(TitleOpenEntry? extra) {
        final config = extra == null
            ? title.openSkillConfig
            : extra.openSkillConfig;
        // Activation and the separately configured skill have independent clocks.
        if (config != null) {
          addTitleSkill(config, openSkill: true, openExtra: extra);
        }
        final used = extra?.usedSinceLongRest ?? title.openUsedSinceLongRest;
        if (!onlyOpens && used && onlyRole == null) return;
        final name = extra?.nome ?? title.openName;
        final description =
            '${extra?.descrizione ?? title.openDescription}\n${extra?.openBuff ?? title.openBuff}';
        final skill = config == null ? extra?.openSkill ?? title.openSkill : '';
        final effects = extra?.effects ?? title.openEffects;
        if (name.trim().isEmpty &&
            description.trim().isEmpty &&
            skill.trim().isEmpty &&
            effects.isEmpty) {
          return;
        }
        final active = extra?.attiva ?? title.openAttiva;

        final ready = OculumOpenLifecycleProgress.fromJson(
          extra?.openLifecycle ?? title.openLifecycle,
          legacyUsed: used,
          legacyActive: active,
        ).ready;
        final activationRoles = rolesFor(
          effects.isEmpty
              ? oculumParseAbilityMechanics(
                  '$description $skill',
                  subtraits: hiddenEyeStats,
                ).effects
              : effects,
          explicitType: extra?.combatRole ?? title.openCombatRole,
        );
        final owner = name.trim().isEmpty ? title.nome : name;
        if (!onlyOpens && (used || !ready)) {
          if (!active &&
              title.evoluto &&
              hasSlot &&
              combatTextRequirementsMet('$description\n$skill')) {
            unavailable(
              owner,
              activationRoles,
              reason: t('Recupero ai riposi', 'Recovers with rests'),
            );
          }
          return;
        }
        entries.add((
          origin: _CombatOrigin.opens,
          name: '${active ? "Chiudi" : "Apri"} $owner · Titolo',
          roles: activationRoles,
          color: statFormulaColor('oculum'),
          enabled:
              title.evoluto &&
              hasSlot &&
              (active ||
                  ready && combatTextRequirementsMet('$description\n$skill')),
          hint: onlyOpens && !active && !ready
              ? t('Recupero ai riposi', 'Recovers with rests')
              : '$description\n$skill',
          details: () => showCombatAbilityDetails(
            panels: panels,
            name: name,
            description: '$description\n$skill',
            color: eyePupilGlowColor,
            effects: effects.isEmpty
                ? oculumResolveAbilityEffects(
                    const [],
                    '$description\n$skill',
                    subtraits: hiddenEyeStats,
                  )
                : effects,
            locked: oculumCombatTextHasUnresolvedRequirement(
              '$description\n$skill',
            ),
          ),
          use: () => usaOpen(title, openExtra: extra),
        ));
      }

      addTitleOpen(null);
      for (final extra in title.openExtra) {
        addTitleOpen(extra);
      }
    }
    for (final skill in skills.where(
      (s) => !onlyOpens && s.equipaggiata && !s.passiva,
    )) {
      skill.ensureForms();
      final forms = skill.forme
          .where((f) => !f.tipo.toLowerCase().contains('passiv'))
          .toList();
      if (forms.isEmpty) continue;
      Set<OculumCombatAbilityRole> formRoles(CharacterSkillForm form) =>
          _thresholdAttacks.containsKey(skill.thresholdData['kind'])
          ? {OculumCombatAbilityRole.attack}
          : rolesFor(
              oculumResolveAbilityEffects(
                form.effettiStrutturati,
                '${form.descrizione}\n${form.effetto}\n${form.buff}\n${form.danni}\n${form.cura}\n${form.difesa}',
                subtraits: hiddenEyeStats,
                investedOculum: true,
              ),
              explicitType: form.tipo,
            );

      final roles = <OculumCombatAbilityRole>{};
      final visible = <CharacterSkillForm>[];
      for (final (index, form) in forms.indexed) {
        if (!_combatNaturalUnlocked(form)) continue;
        final rs = formRoles(form);
        if (onlyRole != null && !rs.contains(onlyRole)) continue;
        if (!combatNaturalFormAvailable(form)) {
          unavailable(
            '${skill.nome} · ${artLevelRoman(index + 1)}',
            rs,
            cooldown: form.cooldownStrutturato,
            cost:
                form.costoStrutturato ??
                oculumStructuredCostFromText(form.costo) ??
                (form.usaOculumConfigurabile
                    ? OculumSkillCost(
                        amountExpression: '${form.oculumMinimoUtilizzabile}',
                      )
                    : null),
          );
          continue;
        }
        roles.addAll(rs);
        visible.add(form);
      }
      if (visible.isEmpty) continue;
      entries.add((
        origin: _CombatOrigin.skills,
        name: skill.nome,
        roles: roles,
        color: combatAbilityResourceColor(
          visible.map(
            (f) =>
                f.costoStrutturato?.resource ??
                oculumParseAbilityCost(f.costo)?.resource ??
                f.costo,
          ),
        ),
        enabled: true,
        hint: 'Skill · scegli la forma e conferma il costo',
        details: () => showCombatAbilityDetails(
          panels: panels,
          name: skill.nome,
          description: visible
              .map(
                (form) =>
                    '${artLevelRoman(skill.forme.indexOf(form) + 1)} · ${form.descrizione}',
              )
              .join('\n\n'),
          color: combatAbilityResourceColor(
            visible.map(
              (form) => form.costoStrutturato?.resource ?? form.costo,
            ),
          ),
          effects: visible.expand(
            (form) => oculumResolveAbilityEffects(
              form.effettiStrutturati,
              '${form.descrizione}\n${form.effetto}\n${form.buff}\n${form.danni}\n${form.cura}\n${form.difesa}',
              subtraits: hiddenEyeStats,
              investedOculum: true,
            ),
          ),
          locked: false,
        ),
        use: () => chooseCombatAbilityForm(
          natural: skill,
          naturalFormFilter: (f) =>
              skill.equipaggiata &&
              (onlyRole == null || formRoles(f).contains(onlyRole)),
        ),
      ));
    }
    for (final art in arti) {
      if (art.riteGrimoire != null) {
        if (!onlyOpens && canAccess()) {
          entries.addAll(_riteGrimoireCommands(art, onlyRole, panels));
        }
        continue;
      }
      for (final skill in onlyOpens ? const <ArtSkill>[] : art.skills) {
        Set<OculumCombatAbilityRole> formRoles(int form) => rolesFor(
          oculumResolveAbilityEffects(
            skill.effettiEvoluzione(form),
            skill.testoEvoluzione(form),
            subtraits: hiddenEyeStats,
            investedOculum: true,
          ),
          explicitType: skill.tipoPerLivello(form),
        );

        final roles = <OculumCombatAbilityRole>{};
        final visible = <int>[];
        for (var form = 1; form <= artMaxLevel(art); form++) {
          if (!_combatArtUnlocked(art, skill, form)) continue;
          final rs = formRoles(form);
          if (onlyRole != null && !rs.contains(onlyRole)) continue;
          if (!combatArtFormAvailable(art, skill, form)) {
            unavailable(
              '${skill.nome} · ${art.nome} ${artLevelRoman(form)}',
              rs,
              cooldown: skill.cooldownPerLivello[form - 1],
              cost: OculumSkillCost(
                resource: effectiveArtCostResource(art, skill, form),
                amountExpression: '${skill.oculumMinimoPerLivello(form)}',
                additionalCosts: skill.additionalCostsPerLevel[form - 1],
              ),
            );
            continue;
          }
          roles.addAll(rs);
          visible.add(form);
        }
        if (visible.isEmpty) continue;
        entries.add((
          origin: _CombatOrigin.arts,
          name: '${skill.nome} · ${art.nome}',
          roles: roles,
          color: combatAbilityResourceColor([
            for (final form in visible)
              effectiveArtCostResource(art, skill, form),
          ]),
          enabled: true,
          hint: art.inUso
              ? 'Art · scegli la forma e conferma il costo'
              : 'Seleziona prima questa Art nella scheda',
          details: () => showCombatAbilityDetails(
            panels: panels,
            name: '${skill.nome} · ${art.nome}',
            description: [
              for (final form in visible)
                '${artLevelRoman(form)} · ${skill.testoEvoluzione(form)}',
            ].join('\n\n'),
            color: combatAbilityResourceColor([
              for (final form in visible)
                effectiveArtCostResource(art, skill, form),
            ]),
            effects: [
              for (final form in visible)
                ...oculumResolveAbilityEffects(
                  skill.effettiEvoluzione(form),
                  skill.testoEvoluzione(form),
                  subtraits: hiddenEyeStats,
                  investedOculum: true,
                ),
            ],
            locked: false,
          ),
          use: () => chooseCombatAbilityForm(
            art: art,
            artSkill: skill,
            artFormFilter: (f) =>
                onlyRole == null || formRoles(f).contains(onlyRole),
          ),
        ));
      }
      if (art.openName.trim().isNotEmpty ||
          art.openDescription.trim().isNotEmpty ||
          art.openBuff.trim().isNotEmpty ||
          art.openSkill.trim().isNotEmpty ||
          art.openDescriptionEffects.isNotEmpty ||
          art.openBuffEffects.isNotEmpty ||
          art.openSkillEffects.isNotEmpty) {
        final openName = artOpenDisplayName(art, arti.indexOf(art));
        final openReady = OculumOpenLifecycleProgress.fromJson(
          art.openLifecycle,
          legacyUsed: art.openUsedSinceLongRest,
          legacyActive: art.openAttiva,
        ).ready;
        final descriptionEffects = oculumResolveAbilityEffects(
          art.openDescriptionEffects,
          art.openDescription,
          subtraits: hiddenEyeStats,
        );
        final skillEffects = oculumResolveAbilityEffects(
          art.openSkillEffects,
          art.openSkill,
          subtraits: hiddenEyeStats,
        );
        final buffEffects = oculumResolveAbilityEffects(
          art.openBuffEffects,
          art.openBuff,
          subtraits: hiddenEyeStats,
        );
        final activationRoles = <OculumCombatAbilityRole>{
          if (descriptionEffects.isNotEmpty ||
              art.openDescription.trim().isNotEmpty)
            ...rolesFor(
              descriptionEffects,
              explicitType: art.openDescriptionType,
            ),
          if (buffEffects.isNotEmpty || art.openBuff.trim().isNotEmpty)
            ...rolesFor(buffEffects, explicitType: art.openBuffType),
        };
        if (activationRoles.isEmpty) {
          activationRoles.add(OculumCombatAbilityRole.support);
        }
        final skillRoles = rolesFor(
          skillEffects,
          explicitType: art.openSkillType,
        );
        final cooldown = art.openDescriptionCooldown?.ready == false
            ? art.openDescriptionCooldown
            : art.openBuffCooldown?.ready == false
            ? art.openBuffCooldown
            : null;

        if (onlyRole != null && artOpenSbloccata(art) && art.inUso) {
          if (!art.openAttiva &&
              art.switchPhase.isEmpty &&
              combatTextRequirementsMet(art.openDescription)) {
            if (!openReady || art.openUsedSinceLongRest || cooldown != null) {
              unavailable(
                openName,
                activationRoles,
                cooldown: cooldown,
                reason: t('Recupero ai riposi', 'Recovers with rests'),
              );
            } else if (art.hasIntegrity &&
                !oculumIsMonsterWeakOpen(art) &&
                oculumRecognizedArtKind(art) != 'emblem' &&
                !oculumArtCanActivate(
                  art.integritaCorrente,
                  cost: artUseCost(oculumArtActivationCost),
                )) {
              unavailable(
                openName,
                activationRoles,
                reason: t('Integrità insufficiente', 'Insufficient integrity'),
              );
            }
          }
          if ((art.openSkill.trim().isNotEmpty ||
                  art.openSkillEffects.isNotEmpty) &&
              combatTextRequirementsMet(art.openSkill) &&
              (art.openSkillCooldown?.ready == false ||
                  !combatAbilityCostAvailable(null, art.openSkill, art: art))) {
            unavailable(
              '$openName · Skill Open',
              skillRoles,
              cooldown: art.openSkillCooldown,
              cost: oculumStructuredCostFromText(art.openSkill),
            );
          }
        }
        if (onlyOpens ||
            (!art.openUsedSinceLongRest &&
                (onlyRole == null ||
                    art.openAttiva ||
                    ((art.openDescriptionCooldown?.ready ?? true) &&
                        (art.openBuffCooldown?.ready ?? true))))) {
          entries.add((
            origin: _CombatOrigin.opens,
            name: '${art.openAttiva ? 'Chiudi' : 'Apri'} $openName',
            roles: activationRoles,
            color: eyePupilGlowColor,
            enabled:
                artOpenSbloccata(art) &&
                ((onlyOpens && art.openAttiva) ||
                    (openReady &&
                        combatTextRequirementsMet(art.openDescription) &&
                        art.inUso &&
                        art.switchPhase.isEmpty &&
                        cooldown == null &&
                        (!art.hasIntegrity ||
                            oculumIsMonsterWeakOpen(art) ||
                            oculumRecognizedArtKind(art) == 'emblem' ||
                            oculumArtCanActivate(
                              art.integritaCorrente,
                              cost: artUseCost(oculumArtActivationCost),
                            )))),
            hint: !onlyOpens
                ? 'Open · usa requisiti e costi originali'
                : art.openAttiva
                ? t('Open Buff attivo', 'Open Buff active')
                : !openReady
                ? t('Recupero ai riposi', 'Recovers with rests')
                : cooldown != null
                ? 'Recupero · ${cooldown.remaining} ${cooldown.unit}'
                : '${art.nome} · Open e Open Buff',
            use: () => usaOpenArt(arti.indexOf(art)),
            details: onlyOpens
                ? () => showCombatAbilityDetails(
                    panels: panels,
                    name: openName,
                    description: '${art.openDescription}\n${art.openBuff}',
                    color: eyePupilGlowColor,
                    effects: [...descriptionEffects, ...buffEffects],
                    locked: !artOpenSbloccata(art),
                  )
                : null,
          ));
        }
        if ((art.openSkill.trim().isNotEmpty ||
                art.openSkillEffects.isNotEmpty) &&
            (onlyRole == null || (art.openSkillCooldown?.ready ?? true))) {
          entries.add((
            origin: _CombatOrigin.opens,
            name: '$openName · Skill Open',
            roles: skillRoles,
            color: eyePupilGlowColor,
            enabled:
                artOpenSbloccata(art) &&
                art.inUso &&
                combatTextRequirementsMet(art.openSkill) &&
                (art.openSkillCooldown?.ready ?? true) &&
                combatAbilityCostAvailable(null, art.openSkill, art: art),
            hint: onlyOpens && art.openSkillCooldown?.ready == false
                ? 'Recupero · ${art.openSkillCooldown!.remaining} ${art.openSkillCooldown!.unit}'
                : 'Skill Open · cooldown originale',
            details: onlyOpens
                ? () => showCombatAbilityDetails(
                    panels: panels,
                    name: '$openName · Skill Open',
                    description: art.openSkill,
                    color: eyePupilGlowColor,
                    effects: skillEffects,
                    locked: !artOpenSbloccata(art),
                  )
                : null,
            use: () => usaSkillOpenMostro(arti.indexOf(art)),
          ));
        }
      }
    }

    final localItems = onlyRole == null
        ? inventario
        : inventario.where(_combatInventoryItemVisible);
    for (final item in localItems.where(
      (item) =>
          !onlyOpens &&
          item.quantita > 0 &&
          item.craftData['scroll'] is! Map &&
          // A role panel already offers the aggregated, validated stock.
          // Keep the generic inventory command out even when no turn remains.
          (onlyRole == null ||
              (!_isVitalium(item, refined: false) &&
                  !_isVitalium(item, refined: true))) &&
          isMerchantConsumable(item),
    )) {
      entries.add((
        origin: _CombatOrigin.items,
        name: 'Item · ${item.nome} ×${item.quantita}',
        roles: oculumInventoryItemCombatRoles(item),
        color: statFormulaColor('resilienza'),
        enabled: canEquipInventoryItem(item),
        hint: '${item.note}\nConsumabile dall’inventario',
        details: item.craftData['summoningEmblem'] is Map
            ? () => editSummoningEmblem(item)
            : null,
        use: () => unawaited(useMerchantConsumable(item)),
      ));
    }
    for (final item in localItems.where(
      (item) =>
          !onlyOpens && item.quantita > 0 && item.craftData['scroll'] is Map,
    )) {
      final scroll = Map<String, dynamic>.from(item.craftData['scroll'] as Map);
      if (scroll['kind'] == oculumRhinoStoneguardPassiveId) continue;
      final effects = oculumScrollCombatEffects(scroll);
      final sfera = scroll['kind'] == oculumOculumTheftKind;
      final willCost = sfera
          ? 0
          : oculumScrollWillCost(readIntValue(scroll['grade']));
      final costText = sfera
          ? '1 Azione · 0 Oculum/Volontà'
          : '$willCost Volontà';

      final color = statFormulaColor(sfera ? 'oculum' : 'volonta');
      if (onlyRole != null &&
          willCost > 0 &&
          canEquipInventoryItem(item) &&
          artSkillCostResourceAvailable('volonta') < willCost) {
        unavailable(
          '${scroll['name'] ?? item.nome}',
          oculumScrollCombatRoles(scroll, effects),
          cost: OculumSkillCost(
            resource: 'volonta',
            amountExpression: '$willCost',
          ),
        );
      }
      entries.add((
        origin: _CombatOrigin.scrolls,
        name:
            'Item · ${scroll['name'] ?? item.nome} · Pergamena ×${item.quantita}',
        roles: oculumScrollCombatRoles(scroll, effects),
        color: color,
        enabled:
            canEquipInventoryItem(item) &&
            artSkillCostResourceAvailable('volonta') >= willCost,
        hint: '${scroll['description'] ?? item.note}\nMonouso · $costText',
        details: () => showCombatAbilityDetails(
          panels: panels,
          name: '${scroll['name'] ?? item.nome}',
          description: '${scroll['description'] ?? item.note}',
          color: color,
          effects: effects,
          cost: costText,
        ),
        use: () => unawaited(useScrollAbility(scroll, item: item)),
      ));
    }
    for (final item in localItems.where(
      (i) =>
          (onlyOpens || i.equipaggiata) &&
          i.quantita > 0 &&
          (i.titleAbility != null ||
              (onlyOpens
                  ? i.titleExtraAbilities.isNotEmpty
                  : i.ability != null || i.materialAbilities.isNotEmpty)),
    )) {
      for (final ability
          in onlyOpens
              ? oculumItemTitleAbilities(item)
              : oculumAllEquipmentAbilities(item)) {
        if (!onlyOpens &&
            oculumItemTitleAbilities(item).contains(ability) &&
            !oculumItemTitleEvolutionReady(item)) {
          continue;
        }
        if (!onlyOpens) ability.ensureForms();
        for (final (index, form) in ability.forme.indexed) {
          if (form.tipo.toLowerCase().contains('passiv')) continue;
          final effects = form.effettiStrutturati.isNotEmpty
              ? form.effettiStrutturati
              : oculumParseStructuredEffectsFromText(
                  form.descrizione,
                  subtraits: hiddenEyeStats,
                ).effects;
          // Personal weapon precision and reflex boosts accompany the attack.
          // Routing these self effects to Support would hand them to an ally.
          final roles = _ritePersonalForm(form) && item.arma &&
                  oculumCombatAbilityRole(effects, explicitType: form.tipo) ==
                      OculumCombatAbilityRole.attack
              ? {OculumCombatAbilityRole.attack}
              : rolesFor(effects, explicitType: form.tipo);
          final itemSkillLevelReady = oculumEquipmentSkillLevelAvailable(
            characterLevel: leggiNumero(livelloController),
            itemLevel: oculumEquipmentSkillItemLevel(item, form),
            formLevel: form.livello,
          );
          final requiredEquipmentLevel = oculumEquipmentRequiredSkillLevel(
            itemLevel: oculumEquipmentSkillItemLevel(item, form),
            formLevel: form.livello,
          );
          final inlay = oculumIsVitaliumInlay(form);
          final abilityLabel = inlay
              ? '${ability.nome} · ${item.nome}'
              : '${ability.nome} ${index + 1} · ${item.nome}';
          final inlayBlock = inlay
              ? vitaliumInlayBlockReason(item, form)
              : _ritePowerBlock(item, form);

          if (onlyRole != null &&
              itemSkillLevelReady &&
              canEquipInventoryItem(item) &&
              _combatNaturalUnlocked(form)) {
            final titleReady = itemTitleFormAvailable(item, form);
            if (!titleReady ||
                inlayBlock != null ||
                !combatNaturalFormAvailable(form)) {
              unavailable(
                abilityLabel,
                roles,
                cooldown: form.cooldownStrutturato,
                cost:
                    form.costoStrutturato ??
                    oculumStructuredCostFromText(form.costo),
                reason: !titleReady
                    ? t('Recupero ai riposi', 'Recovers with rests')
                    : inlayBlock,
              );
            }
          }
          final recoveringOpen =
              onlyOpens &&
              index == 0 &&
              !itemOpenLifecycle(item, ability, persist: false).ready;
          entries.add((
            origin: _CombatOrigin.gear,
            name: onlyOpens ? '${form.nome} · ${item.nome}' : abilityLabel,
            roles: roles,
            color: combatAbilityResourceColor([
              form.costoStrutturato?.resource ?? form.costo,
            ]),
            enabled:
                canEquipInventoryItem(item) &&
                (onlyOpens
                    ? item.equipaggiata &&
                          oculumItemTitleEvolutionReady(item) &&
                          !recoveringOpen
                    : itemTitleFormAvailable(item, form)) &&
                inlayBlock == null &&
                combatNaturalFormAvailable(form) &&
                (form.cooldownStrutturato?.ready ?? true) &&
                oculumEquipmentSkillLevelAvailable(
                  characterLevel: leggiNumero(livelloController),
                  itemLevel: oculumEquipmentSkillItemLevel(item, form),
                  formLevel: form.livello,
                ),
            hint:
                inlayBlock ??
                (recoveringOpen
                    ? t('Recupero ai riposi', 'Recovers with rests')
                    : '${itemSkillLevelReady ? '' : 'Richiede livello $requiredEquipmentLevel dell’oggetto/personaggio.\n'}${item.titleAbility?.forme.contains(form) == true ? '${oculumItemTitleSummary(item)}\n' : ''}${form.descrizione}'),
            details: () => showCombatAbilityDetails(
              panels: panels,
              name: '${ability.nome} ${index + 1}',
              description: form.descrizione,
              color: combatAbilityResourceColor([
                form.costoStrutturato?.resource ?? form.costo,
              ]),
              effects: effects,
              cost: form.costo,
              cooldown: form.cooldownStrutturato?.ready == false
                  ? '${form.cooldownStrutturato!.remaining} ${form.cooldownStrutturato!.unit}'
                  : '',
              locked:
                  !itemSkillLevelReady ||
                  oculumCombatTextHasUnresolvedRequirement(form.descrizione),
            ),
            use: () => unawaited(
              useEquipmentQuickAbility(
                item,
                form,
                onlyRole ??
                    oculumCombatAbilityRole(effects, explicitType: form.tipo),
              ),
            ),
          ));
        }
      }
    }
    final activeSheet =
        schedaCorrente >= 0 && schedaCorrente < schedePersonaggio.length
        ? schedePersonaggio[schedaCorrente]
        : const <String, dynamic>{};
    final hasPatalpaSummon =
        '${activeSheet['monsterBookSourceId'] ?? ''}' == 'patalpa_dolce' ||
        localItems.any(
          (item) =>
              item.nome.toLowerCase().contains('armatura del patalpa') &&
              item.quantita > 0,
        );
    if (!onlyOpens &&
        hasPatalpaSummon &&
        (onlyRole == null || !currentCombatIsActive())) {
      final fightsRemaining = max(
        0,
        readIntValue(activeSheet['patalpaSummonCooldownFightsRemaining']),
      );
      entries.add((
        origin: _CombatOrigin.rolls,
        name: 'CD ripristinata',
        roles: {OculumCombatAbilityRole.support},
        color: eyePupilGlowColor,
        enabled: true,
        hint:
            'Richiamo del Patalpa · ${fightsRemaining == 0 ? 'pronto' : 'cooldown: $fightsRemaining fight'}. Premi fuori da uno scontro per ripristinare la CD. Disponibile online e offline.',
        details: null,
        use: restorePatalpaSummonCooldown,
      ));
    }
    if (onlyOpens) {
      if (entries.isEmpty) return const SizedBox.shrink();
      final canAct =
          _stat35CanEdit &&
          (!currentCombatIsActive() ||
              controlsOnlineCombatSheet(sheetTagAt(schedaCorrente)));
      return Column(
        children: [
          for (final entry in entries)
            ListTile(
              leading: Icon(Icons.auto_awesome, color: entry.color),
              title: Text(entry.name),
              subtitle: Text(
                '${entry.enabled && canAct ? t('Disponibile · ', 'Available · ') : ''}${entry.hint.trim()}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: entry.enabled && canAct ? entry.use : null,
              trailing: entry.details == null
                  ? null
                  : IconButton(
                      tooltip: t('Dettagli', 'Details'),
                      onPressed: entry.details,
                      icon: const Icon(Icons.info_outline),
                    ),
            ),
        ],
      );
    }

    void details(_CombatQuickEntry e) {
      final detail = e.details;
      if (detail != null) {
        detail();
        return;
      }
      showCombatAbilityDetails(
        panels: panels,
        name: e.name,
        description: e.hint,
        color: e.color,
        effects: oculumResolveAbilityEffects(
          const [],
          e.hint,
          subtraits: hiddenEyeStats,
          investedOculum: true,
        ),
        locked: oculumCombatTextHasUnresolvedRequirement(e.hint),
      );
    }

    if (onlyRole != null) {
      final origin = currentSheetScrollId();
      final scope = _settingsInkScope();
      final encounter = onlineCombatEncounterId;
      return _CombatAbilityBrowser(
        key: ValueKey((origin, scope, onlyRole, encounter)),
        scope: scope,
        preferences: _prefs,
        panels: panels,
        valid: () =>
            canAccess() &&
            origin == currentSheetScrollId() &&
            _settingsInkScope() == scope &&
            onlineCombatEncounterId == encounter,
        t: t,
        accent: eyePupilGlowColor,
        commands: entries
            .where((e) => e.enabled && e.roles.contains(onlyRole))
            .toList(),
        blocked: blocked,
        details: details,
        onChoose: onChoose,
      );
    }
    if (entries.isEmpty) return const SizedBox.shrink();
    Widget buildOptions(BuildContext context, BoxConstraints constraints) {
      Widget group(OculumCombatAbilityRole role) {
        final subset = entries
            .where((e) => e.enabled && e.roles.contains(role))
            .toList();
        final color = switch (role) {
          OculumCombatAbilityRole.attack => eyePupilGlowColor,
          OculumCombatAbilityRole.defense => secondaryColor,
          OculumCombatAbilityRole.support => primaryColor,
        };
        final title = switch (role) {
          OculumCombatAbilityRole.attack => 'Attacco',
          OculumCombatAbilityRole.defense => 'Difesa',
          OculumCombatAbilityRole.support => 'Supporto e utilità',
        };
        final options = Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final e in subset)
              Tooltip(
                message:
                    '${e.name}\n${e.hint}\nTieni premuto o clicca con il tasto destro per i dettagli.',
                child: GestureDetector(
                  onLongPress: () => details(e),
                  onSecondaryTap: () => details(e),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 132,
                      maxWidth: 230,
                      minHeight: 48,
                    ),
                    child: OutlinedButton.icon(
                      onPressed: e.enabled
                          ? () {
                              if (onChoose != null) {
                                onChoose(e.use);
                              } else {
                                e.use();
                              }
                            }
                          : null,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: e.color,
                        side: BorderSide(color: e.color.withValues(alpha: .55)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                      ),
                      icon: Icon(switch (role) {
                        OculumCombatAbilityRole.attack => Icons.casino_outlined,
                        OculumCombatAbilityRole.defense =>
                          Icons.shield_outlined,
                        OculumCombatAbilityRole.support =>
                          Icons.volunteer_activism_outlined,
                      }, size: 18),
                      label: Text(
                        e.name,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
        return ExpansionTile(
          key: PageStorageKey('combat_abilities_${role.name}'),
          title: Text(
            '$title · ${subset.length}',
            style: TextStyle(color: color),
          ),
          childrenPadding: const EdgeInsets.all(8),
          children: [options],
        );
      }

      if (constraints.maxWidth < 900) {
        return Column(
          children: [
            for (final role in OculumCombatAbilityRole.values) group(role),
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final role in OculumCombatAbilityRole.values)
            Expanded(child: group(role)),
        ],
      );
    }

    return LayoutBuilder(builder: buildOptions);
  }
}

Future<void> _showCombatInfo({
  required BuildContext context,
  required eiva_settings.FightPanels? panels,
  required WidgetBuilder builder,
}) => showDialog<void>(
  context: context,
  builder: (dialog) => panels?.track(dialog) == false
      ? const SizedBox.shrink()
      : builder(dialog),
);

enum _CombatOrigin {
  rolls(Icons.casino_outlined, 'Tiri e azioni', 'Rolls and actions'),
  skills(Icons.bolt_outlined, 'Skill', 'Skills'),
  titles(Icons.workspace_premium_outlined, 'Titoli', 'Titles'),
  traits(Icons.fingerprint, 'Tratti razziali', 'Racial traits'),
  opens(Icons.auto_awesome, 'Open e Skill Open', 'Opens and Open Skills'),
  arts(Icons.blur_on, 'Art', 'Arts'),
  gear(Icons.shield_outlined, 'Equipaggiamento', 'Equipment'),
  scrolls(Icons.history_edu, 'Pergamene', 'Scrolls'),
  items(Icons.inventory_2_outlined, 'Oggetti', 'Items');

  const _CombatOrigin(this.icon, this.it, this.en);
  final IconData icon;
  final String it, en;
}

typedef _CombatQuickEntry = ({
  _CombatOrigin origin,
  String name,
  Set<OculumCombatAbilityRole> roles,
  bool enabled,
  Color color,
  String hint,
  VoidCallback use,
  VoidCallback? details,
});

typedef _CombatBlocked = ({String name, String reason});

/// Search and stars live in the dialog. Opening it never edits a sheet or
/// serializes a label, campaign, character tag or favorite into a game save.
class _CombatAbilityBrowser extends StatefulWidget {
  const _CombatAbilityBrowser({
    super.key,
    required this.scope,
    required this.panels,
    required this.preferences,
    required this.valid,
    required this.t,
    required this.accent,
    required this.commands,
    required this.blocked,
    required this.details,
    required this.onChoose,
  });
  final String? scope;
  final eiva_settings.FightPanels? panels;
  final Future<SharedPreferences> Function() preferences;
  final bool Function() valid;
  final String Function(String, String) t;
  final Color accent;
  final List<_CombatQuickEntry> commands;
  final List<_CombatBlocked> blocked;
  final ValueChanged<_CombatQuickEntry> details;
  final ValueChanged<VoidCallback>? onChoose;

  @override
  State<_CombatAbilityBrowser> createState() => _CombatAbilityBrowserState();
}

class _CombatAbilityBrowserState extends State<_CombatAbilityBrowser> {
  final _filter = TextEditingController();
  final _favorites = <String>{};
  final _keys = <_CombatQuickEntry, String>{};
  final _terms = <_CombatQuickEntry, String>{};
  SharedPreferences? _store;
  Future<void> _writes = Future.value();
  bool _ready = false;
  bool _temporary = false;
  String? get _prefKey =>
      widget.scope == null ? null : 'oculum_combat_stars_v1_${widget.scope}';

  @override
  void initState() {
    super.initState();
    _index();
    unawaited(_restore());
  }

  @override
  void didUpdateWidget(_CombatAbilityBrowser oldWidget) {
    super.didUpdateWidget(oldWidget);
    _index();
  }

  void _index() {
    _keys.clear();
    _terms.clear();
    final numbers = RegExp(r'(?:\s+×\d+|\s+[+-]\d+)$');
    for (final entry in widget.commands) {
      final origin = entry.origin;
      final label =
          origin == _CombatOrigin.rolls ||
              origin == _CombatOrigin.items ||
              origin == _CombatOrigin.scrolls
          ? entry.name.replaceFirst(numbers, '')
          : entry.name;
      _keys[entry] = _inkDigest([widget.scope ?? '', origin.name, label]);
      _terms[entry] = oculumNormalizeText(
        '${entry.name} ${widget.t(origin.it, origin.en)}',
      );
    }
  }

  Future<void> _restore() async {
    final key = _prefKey;
    if (key == null) {
      _ready = true;
      return;
    }
    try {
      final store = await widget.preferences();
      if (!mounted || !widget.valid()) return;
      final saved = store.getStringList(key) ?? const <String>[];
      _store = store;
      _favorites.addAll(
        saved.where((id) => RegExp(r'^[\w-]{43}=$').hasMatch(id)),
      );
    } catch (_) {
      // A damaged or unavailable preference store never blocks combat.
      _store = null;
    }
    if (mounted) setState(() => _ready = true);
  }

  void _toggle(_CombatQuickEntry entry) {
    if (!_ready || !widget.valid()) return;
    final id = _keys[entry]!;
    final key = _prefKey;
    final store = _store;
    setState(() {
      if (!_favorites.remove(id)) _favorites.add(id);
      _temporary = key == null || store == null;
    });
    if (key == null || store == null) return;
    final saved = _favorites.toList()..sort();
    _writes = _writes.then((_) async {
      var ok = false;
      try {
        ok = saved.isEmpty
            ? await store.remove(key)
            : await store.setStringList(key, saved);
      } catch (_) {}
      if (mounted && _temporary == ok) setState(() => _temporary = !ok);
    });
  }

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  void _why() {
    if (!widget.valid()) return;
    final t = widget.t;
    _showCombatInfo(
      context: context,
      panels: widget.panels,
      builder: (dialog) => AlertDialog(
        key: const ValueKey('combat-unavailable-list'),
        scrollable: true,
        title: Text(t('Perché non posso?', 'Why can’t I?')),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final item in widget.blocked)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(item.name),
                  subtitle: Text(item.reason),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(t('Indietro', 'Back')),
          ),
        ],
      ),
    );
  }

  Color _legible(Color source) {
    final scheme = Theme.of(context).colorScheme;
    final surface = scheme.surface.computeLuminance();
    Color ink = source;
    for (var i = 0; i < 5; i++) {
      final value = ink.computeLuminance();
      if ((max(surface, value) + .05) / (min(surface, value) + .05) >= 4.5) {
        break;
      }
      ink = Color.lerp(ink, scheme.onSurface, .22)!;
    }
    return ink;
  }

  Widget _command(_CombatQuickEntry entry) {
    final t = widget.t;
    final selected = _favorites.contains(_keys[entry]);
    final name = entry.name;
    final color = _legible(entry.color);
    void details() {
      if (widget.valid()) widget.details(entry);
    }

    void use() {
      if (!widget.valid()) return;
      final choose = widget.onChoose;
      if (choose == null) {
        entry.use();
      } else {
        choose(entry.use);
      }
    }

    final starLabel = selected
        ? t('Rimuovi $name dalle preferite', 'Remove $name from favorites')
        : t('Aggiungi $name alle preferite', 'Add $name to favorites');
    return Row(
      children: [
        Expanded(
          child: Tooltip(
            message: '$name\n${entry.hint}',
            child: GestureDetector(
              onLongPress: details,
              onSecondaryTap: details,
              child: OutlinedButton(
                onPressed: use,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  visualDensity: VisualDensity.standard,
                  alignment: AlignmentDirectional.centerStart,
                  foregroundColor: color,
                  backgroundColor: color.withValues(alpha: .06),
                  side: BorderSide(color: color.withValues(alpha: .52)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
                child: Text(name, maxLines: 3, overflow: TextOverflow.ellipsis),
              ),
            ),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.standard,
          tooltip: t('Dettagli di $name', 'Details for $name'),
          icon: const Icon(Icons.info_outline, size: 20),
          onPressed: details,
        ),
        Semantics(
          toggled: selected,
          child: IconButton(
            visualDensity: VisualDensity.standard,
            tooltip: starLabel,
            icon: Icon(
              selected ? Icons.star_rounded : Icons.star_border_rounded,
              color: selected ? const Color(0xFFFFCE68) : null,
            ),
            onPressed: _ready ? () => _toggle(entry) : null,
          ),
        ),
      ],
    );
  }

  Widget _section(
    String title,
    IconData icon,
    List<_CombatQuickEntry> entries,
  ) {
    final columns =
        entries.length > 1 &&
        MediaQuery.sizeOf(context).width >= 750 &&
        MediaQuery.textScalerOf(context).scale(14) <= 18;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Row(
              children: [
                Icon(icon, size: 17, color: _legible(widget.accent)),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: _legible(widget.accent),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${entries.length}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                const SizedBox(width: 8),
                const Expanded(child: Divider()),
              ],
            ),
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < entries.length; i += columns ? 2 : 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(child: _command(entries[i])),
                  if (columns) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: i + 1 < entries.length
                          ? _command(entries[i + 1])
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.valid()) return const SizedBox.shrink();
    final t = widget.t;
    final words = oculumNormalizeText(
      _filter.text,
    ).split(' ').where((s) => s.isNotEmpty).toList();
    final favorites = <_CombatQuickEntry>[];
    final grouped = <_CombatOrigin, List<_CombatQuickEntry>>{};
    for (final entry in widget.commands) {
      if (!words.every(_terms[entry]!.contains)) continue;
      if (_favorites.contains(_keys[entry])) {
        favorites.add(entry);
      } else {
        (grouped[entry.origin] ??= []).add(entry);
      }
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey('combat-command-search'),
          controller: _filter,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: t('Nome o origine', 'Name or source'),
            prefixIcon: const Icon(Icons.search_rounded),
            border: const OutlineInputBorder(),
            suffixIcon: _filter.text.isEmpty
                ? null
                : IconButton(
                    tooltip: t('Cancella ricerca', 'Clear search'),
                    icon: const Icon(Icons.clear),
                    onPressed: () => setState(_filter.clear),
                  ),
          ),
          onChanged: (_) => setState(() {}),
        ),
        if (_temporary)
          Text(
            t(
              'Preferite temporanee per questo pannello',
              'Favorites are temporary in this panel',
            ),
          ),
        if (favorites.isNotEmpty)
          _section(t('Preferite', 'Favorites'), Icons.star_rounded, favorites),
        for (final source in _CombatOrigin.values)
          if (grouped[source] case final entries?)
            _section(t(source.it, source.en), source.icon, entries),
        if (grouped.isEmpty && favorites.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(
              t(
                'Nessun comando disponibile per questa ricerca.',
                'No available commands match this search.',
              ),
            ),
          ),
        if (widget.blocked.isNotEmpty) ...[
          const Divider(height: 22),
          TextButton.icon(
            key: const ValueKey('combat-unavailable'),
            style: TextButton.styleFrom(
              foregroundColor: _legible(widget.accent),
            ),
            onPressed: _why,
            icon: const Icon(Icons.help_outline_rounded),
            label: Text(t('Perché non posso?', 'Why can’t I?')),
          ),
        ],
      ],
    );
  }
}
