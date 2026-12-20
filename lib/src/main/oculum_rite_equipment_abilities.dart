part of '../../main.dart';

typedef _RiteTechnique = ({String text, List<OculumStructuredEffect> effects});

_RiteTechnique _riteTechnique(
  OculumRiteKit kit,
  _RiteSlot slot,
  int form,
  String aptitude,
) {
  final effects = <OculumStructuredEffect>[];
  final details = <String>[];
  final tier = form + 1;
  void add(
    String type,
    String value,
    String label, {
    String target = '',
    int turns = 0,
    bool strike = false,
    String? identity,
  }) {
    effects.add(
      OculumStructuredEffect(
        // A second use refreshes an active buff. It cannot layer its other forms.
        id: identity ?? '${kit.id}_${slot.name}_$type$target',
        type: type,
        target: target,
        recipient: strike ? 'nemico' : 'se_stesso',
        mode: strike
            ? 'prossima_azione'
            : turns > 0
            ? 'finche_attivo'
            : 'immediato',
        elementType: strike ? kit.element : '',
        resource: type == 'cura' ? 'vita' : '',
        valueExpression: value,
        duration: turns == 0 ? '' : '$turns',
      ),
    );
    final unit = turns == 1 ? 'turno' : 'turni';
    details.add(
      '+${value.replaceAll('+', ' + ').replaceAll('*', ' × ')} $label${turns > 0 ? ' per $turns $unit' : ''}',
    );
  }

  void shield(int base) =>
      add('scudo', '${base * tier}+livello/2+grado*$tier', 'Scudo');
  void armor(int base) =>
      add('difesa', '${base * tier}+livello/4+grado*$tier', 'Difesa', turns: 1);
  void vitality(int base) => add(
    'hp_temporanei',
    '${base * tier}+livello/2+grado*$tier',
    'Vita temporanea',
  );
  void heal(int base) =>
      add('cura', '${base * tier}+livello/2+grado*$tier', 'Vita');
  void trait(String name, int amount) => add(
    'modifica_sottotratto',
    '$amount',
    name,
    target: name,
    turns: 2,
    identity: 'rite_trait_$name',
  );

  switch (slot) {
    case _RiteSlot.weapon:
      final heavy = kit._model.weight >= 1.8;
      final precise = const {
        'Arco',
        'Lancia',
        'Chakram',
        'Coltellino',
      }.contains(kit.weapon);
      final fast = const {'Boomerang', 'Pugnale'}.contains(kit.weapon);
      final amount =
          (precise || fast
              ? 4
              : heavy
              ? 6
              : 5) *
          tier;
      add(
        'danno',
        '$amount+livello/${4 - form}+grado*${tier + 1}',
        'Danni ${oculumElementDisplayIt(kit.element)} al prossimo attacco',
        strike: true,
      );
      if (precise) trait('Precisione', tier);
      if (fast) trait('Riflessi', tier);
    case _RiteSlot.shield:
      switch (kit._model.guard) {
        case _RiteGuard.absorb:
          shield(7);
        case _RiteGuard.brace:
          armor(5);
        case _RiteGuard.ward:
          shield(3);
          armor(2);
        case _RiteGuard.guard:
          armor(3);
          trait('Forza', tier);
        case _RiteGuard.returnStep:
          shield(4);
          trait('Riflessi', tier);
        case _RiteGuard.recover:
          armor(2);
          heal(3);
      }
    case _RiteSlot.coat:
      switch (kit._model.aid) {
        case _RiteAid.aid:
          heal(7);
        case _RiteAid.vitality:
          vitality(8);
        case _RiteAid.guard:
          shield(5);
          trait('Percezione', tier);
        case _RiteAid.focus:
          trait('Precisione', tier + 1);
          trait('Concentrazione', tier);
        case _RiteAid.sprint:
          trait('Riflessi', tier + 1);
          trait('Velo', tier);
        case _RiteAid.mend:
          heal(4);
          vitality(3);
      }
  }
  if (tier == 3 && !effects.any((e) => e.target == aptitude)) {
    trait(aptitude, 3);
  }
  return (text: details.join('. '), effects: effects);
}

CharacterSkill _riteAbility(
  OculumRiteKit kit,
  _RiteSlot slot,
  String id,
  String aptitude,
) {
  final (name, role, resource, costName, turns) = switch (slot) {
    _RiteSlot.weapon => (
      kit.technique,
      'Attacco',
      'volonta',
      'Volontà',
      kit._model.weight >= 1.8 ? 4 : 3,
    ),
    _RiteSlot.shield => (kit.protection, 'Difesa', 'materia', 'Materia', 3),
    _RiteSlot.coat => (kit.utility, 'Supporto', 'volonta', 'Volontà', 4),
  };
  final forms = <CharacterSkillForm>[];
  for (var i = 0; i < 3; i++) {
    final technique = _riteTechnique(kit, slot, i, aptitude);
    final cost = i + 1;
    forms.add(
      CharacterSkillForm(
        nome: const ['I', 'II', 'III'][i],
        tipo: role,
        livello: '${_riteUnlockLevel(kit.level, i)}',
        unlockRequirements: {_riteFormKey: i + 1},
        costo: '$cost $costName',
        costoStrutturato: OculumSkillCost(
          resource: resource,
          amountExpression: '$cost',
          minimum: cost,
          maximum: cost,
        ),
        cooldown: '$turns turni',
        cooldownStrutturato: OculumAbilityCooldown(amount: turns),
        descrizione: technique.text,
        effettiStrutturati: technique.effects,
        oculumLimitiConfiguratiManualmente: true,
        aumentoMassimoOculumAttivo: false,
      ),
    );
  }
  return CharacterSkill(
    id: '${id}_skill',
    nome: name,
    tipo: 'Skill equipaggiamento',
    costo: forms.first.costo,
    cooldown: forms.first.cooldown,
    descrizione: forms.first.descrizione,
    forme: forms,
  );
}

// Personal progress lives on the sheet, not on transferable equipment.
Map? _ritePieceProgress(Map state, InventoryItem item) {
  final piece = item.craftData[_ritePieceKey];
  final receipt = state[_riteReceipt];
  if (piece is! Map ||
      receipt is! Map ||
      piece['bond'] is! String ||
      piece['bond'] == '' ||
      receipt['bond'] != piece['bond']) {
    return null;
  }
  final pieces = receipt['pieces'];
  final entry = pieces is Map ? pieces[piece['id']] : null;
  return entry is Map ? entry : null;
}

int oculumRiteTrainingUses(Map state, InventoryItem item) => readIntValue(
  _ritePieceProgress(state, item)?['uses'],
).clamp(0, _riteUseTargets.last).toInt();

int oculumRiteForgeCount(InventoryItem item) {
  final receipts = item.craftData['blacksmithReceipts'];
  if (receipts is! List) return 0;
  final unique = receipts
      .whereType<String>()
      .where((s) => s.trim().isNotEmpty)
      .toSet();
  return min(
    unique.length,
    max(0, readIntValue(item.craftData['blacksmithForgeCount'])),
  );
}

bool _ritePersonalForm(CharacterSkillForm form) =>
    form.unlockRequirements.containsKey(_riteFormKey);

String? oculumRiteEquipmentBlock(
  Map state,
  InventoryItem item,
  CharacterSkillForm form,
) {
  if (!_ritePersonalForm(form)) return null;
  if (_ritePieceProgress(state, item) == null ||
      item.ability?.forme.contains(form) != true) {
    return 'Skill legata al personaggio di origine';
  }
  final index = readIntValue(form.unlockRequirements[_riteFormKey]) - 1;
  if (index < 0 ||
      index >= _riteUseTargets.length ||
      !form.effettiStrutturati.any((e) => e.enabled)) {
    return 'Forma del corredo non attiva';
  }
  final uses = oculumRiteTrainingUses(state, item);
  if (uses < _riteUseTargets[index]) {
    return 'Usi pagati in Fight · $uses/${_riteUseTargets[index]}';
  }
  if (index == 2) {
    final count = oculumRiteForgeCount(item);
    if (count < 2) return 'Combinazioni del Fabbro · $count/2';
    if (oculumEquipmentUses(item) * 4 < oculumEquipmentCapacity(item) * 3) {
      return 'Richiede almeno il 75% di usi residui';
    }
  }
  for (final other in item.ability!.forme.where(_ritePersonalForm)) {
    final cd = other.cooldownStrutturato;
    if (cd != null && !cd.ready) {
      return 'Recupero condiviso · ${cd.remaining} ${cd.unit}';
    }
  }
  return null;
}

extension _OculumRitePower on _OculumHomePageState {
  String? _ritePowerBlock(InventoryItem item, CharacterSkillForm form) {
    if (!_ritePersonalForm(form)) return null;
    final blocked = oculumRiteEquipmentBlock(planarState, item, form);
    if (blocked != null) return blocked;
    if (oculusModActive || !_stat35CanEdit || _sharedTurnReconnecting) {
      return t('Scheda non disponibile', 'Sheet unavailable');
    }
    if (hpCorrenti() <= 0 ||
        currentCombatIsActive() &&
            (outsideFight ||
                !_canUseFightCommands(sheetTagAt(schedaCorrente)))) {
      return t('Personaggio fuori combattimento', 'Character out of combat');
    }
    final piece = item.craftData[_ritePieceKey] as Map;
    // A copy received through a transfer must not grant the same bond a
    // second cooldown track on the original character.
    for (final other in inventario) {
      if (identical(other, item) || other.quantita <= 0) continue;
      final copy = other.craftData[_ritePieceKey];
      if (copy is Map &&
          copy['id'] == piece['id'] &&
          copy['bond'] == piece['bond'] &&
          other.ability?.forme.any(
                (f) =>
                    _ritePersonalForm(f) &&
                    f.cooldownStrutturato?.ready == false,
              ) ==
              true) {
        return t(
          'Recupero condiviso con un altro esemplare',
          'Shares a cooldown with another copy',
        );
      }
    }
    if (item.arma &&
        activeStructuredEffects.any((entry) {
          if (entry['mode'] != 'prossima_azione') return false;
          final pending = entry['effectId'];
          if (pending is String &&
              pending.startsWith('rite_') &&
              pending.endsWith('_weapon_danno')) {
            return true;
          }
          return item.ability!.forme.any(
            (f) => f.effettiStrutturati.any(
              (effect) => effect.type == 'danno' && effect.id == pending,
            ),
          );
        })) {
      return t('Attacco già preparato', 'Attack already prepared');
    }
    return null;
  }

  /// A complete payment in a real Fight is the only training event. Capturing
  /// the round before a utility advances initiative also covers the last turn.
  String? _ritePracticeRound() {
    if (!currentCombatIsActive() || outsideFight) return null;
    final fight = currentCombatSubtraitExperienceContext();
    if (fight == null || !controlsOnlineCombatSheet('${fight['ownerTag']}')) {
      return null;
    }
    return jsonEncode([
      fight['encounterId'],
      fight['fightInstanceId'],
      _onlineCombatRound(),
    ]);
  }

  void _ritePaid(InventoryItem item, String? round, Map<String, int> paid) {
    if (round == null || !paid.values.any((amount) => amount > 0)) return;
    final state = planarState;
    final old = _ritePieceProgress(state, item);
    if (old == null) return;
    final uses = oculumRiteTrainingUses(state, item);
    if (uses >= _riteUseTargets.last) return;
    final rounds = old['rounds'];
    if (rounds is List && rounds.contains(round)) return;
    final receipt = state[_riteReceipt] as Map;
    final id = item.craftData[_ritePieceKey]['id'];
    state[_riteReceipt] = <String, dynamic>{
      ...Map<String, dynamic>.from(receipt),
      'pieces': <String, dynamic>{
        ...Map<String, dynamic>.from(receipt['pieces'] as Map),
        id as String: {
          'uses': uses + 1,
          'rounds': [if (rounds is List) ...rounds, round],
        },
      },
    };
    programmaSalvataggio();
  }

  Widget _riteProgressText(InventoryItem item) {
    final uses = oculumRiteTrainingUses(planarState, item);
    final forge = oculumRiteForgeCount(item);
    final wear =
        oculumEquipmentUses(item) * 100 ~/ oculumEquipmentCapacity(item);
    return smallInfoText(
      t(
        'Usi in Fight · $uses/15   Fabbro · $forge/2   Integrità · $wear%\n'
            'Conta una Skill pagata per round. Recupero comune alle tre forme di questo pezzo. '
            'II dopo 5 usi. III dopo 15 usi e due combinazioni dal Fabbro, con almeno il 75% di usi residui.',
        'Fight uses · $uses/15   Forging · $forge/2   Durability · $wear%\n'
            'One paid skill per round. All three forms of this item share a cooldown. '
            'II after 5 uses. III after 15 uses and two blacksmith combinations, with at least 75% durability.',
      ),
    );
  }
}
