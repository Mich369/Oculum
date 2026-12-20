part of '../../main.dart';

const _vitaliumInlayTarget = 'vitalium_grezzo_intarsio';
const _vitaliumInlayCharge = 'vitaliumInlayCharge';
const _vitaliumWeaponClaim = 'vitaliumWeaponClaim';

/// Only material paid into this piece counts. Neither the weight of the
/// equipment itself nor loose stock or the number of copies affects the tier.
int oculumVitaliumInlayGrams(InventoryItem item) {
  final inlays = item.craftData['materialInlays'];
  if (inlays is! List) return 0;
  var total = 0;
  for (final inlay in inlays.whereType<Map>()) {
    if (inlay['material'] != 'vitalium_grezzo') continue;
    final grams = int.tryParse('${inlay['grams']}');
    if (grams != null && grams > 0) total += grams;
  }
  return total;
}

int oculumVitaliumInlayHealing(InventoryItem item, int maximumOculum) {
  final grams = oculumVitaliumInlayGrams(item);
  if (grams <= 0 || maximumOculum <= 0) return 0;
  return maximumOculum ~/ (grams >= 3000 ? 2 : 3);
}

bool oculumIsVitaliumInlay(CharacterSkillForm form) =>
    form.effettiStrutturati.length == 1 &&
    form.effettiStrutturati.single.type == 'planar' &&
    form.effettiStrutturati.single.target == _vitaliumInlayTarget;

/// New crafts only. Never infer an ability from its name or description,
/// migrate a custom form on load, or add a new cooldown per extra inlay.
void oculumEnsureVitaliumInlay(InventoryItem item, {int? level}) {
  if ((!item.arma && !item.protegge) ||
      oculumVitaliumInlayGrams(item) <= 0 ||
      item.materialAbilities.any((a) => a.forme.any(oculumIsVitaliumInlay))) {
    return;
  }
  const description =
      'Prepara una cura personale per il prossimo uso riuscito di questo oggetto. '
      'Recuperi Oculum massimo/3 Vita, oppure Oculum massimo/2 da 3 kg di Vitalium incorporato. '
      'Una volta anche ad area, senza consumare altro materiale.';
  final requirement = max(0, level ?? item.livelloOggetto);
  item.materialAbilities = [
    ...item.materialAbilities,
    CharacterSkill(
      nome: 'Intarsio · Vitalium Grezzo',
      tipo: 'Skill equipaggiamento',
      costo: '1 Volontà',
      cooldown: '3 turni',
      descrizione: description,
      forme: [
        CharacterSkillForm(
          nome: 'Vitalium Grezzo',
          tipo: item.arma ? 'Attacco' : 'Difesa',
          livello: '$requirement',
          costo: '1 Volontà',
          costoStrutturato: OculumSkillCost(
            resource: 'volonta',
            amountExpression: '1',
          ),
          cooldown: '3 turni',
          cooldownStrutturato: OculumAbilityCooldown(amount: 3),
          descrizione: '$description Richiede livello $requirement.',
          effettiStrutturati: [
            OculumStructuredEffect(
              type: 'planar',
              target: _vitaliumInlayTarget,
              customDisplayText: description,
            ),
          ],
          oculumLimitiConfiguratiManualmente: true,
        ),
      ],
    ),
  ];
}

typedef _VitaliumProtection = ({String charge, int shield, int oculumShield});

Iterable<CharacterSkillForm> _vitaliumForms(InventoryItem item) => item
    .materialAbilities
    .expand((ability) => ability.forme)
    .where(oculumIsVitaliumInlay);

extension _OculumVitaliumInlay on _OculumHomePageState {
  // Include ownership, room, campaign and the exact Fight instance, with
  // the existing per-encounter fallback for old local turn trackers.
  String? get _vitaliumFight {
    if (!currentCombatIsActive() || outsideFight) return null;
    final context = currentCombatSubtraitExperienceContext();
    if (context == null ||
        !controlsOnlineCombatSheet('${context['ownerTag']}')) {
      return null;
    }
    return jsonEncode([activeCampaignId, permissionScope, context]);
  }

  // The local sheet holds a single charge. A copied/traded item alone is
  // never sufficient. Re-arming generates a different receipt even if the
  // original attack's second target or late reply arrives afterwards.
  InventoryItem? get _preparedVitaliumItem {
    final prepared = planarState[_vitaliumInlayCharge];
    if (prepared is! Map ||
        prepared['charge'] is! String ||
        prepared['fight'] is! String ||
        prepared['fight'] != _vitaliumFight) {
      return null;
    }
    return inventario
        .where(
          (item) =>
              item.craftData[_vitaliumInlayCharge] == prepared['charge'] &&
              item.quantita > 0 &&
              item.equipaggiata &&
              canEquipInventoryItem(item) &&
              oculumVitaliumInlayGrams(item) > 0 &&
              _vitaliumForms(item).any(
                (form) =>
                    form.effettiStrutturati.single.enabled &&
                    form.effettiStrutturati.single.id == prepared['effect'],
              ),
        )
        .firstOrNull;
  }

  bool vitaliumInlayPrepared(InventoryItem item) =>
      item.craftData.containsKey(_vitaliumInlayCharge) &&
      identical(item, _preparedVitaliumItem);

  String? vitaliumInlayBlockReason(
    InventoryItem item,
    CharacterSkillForm form,
  ) {
    if (!form.effettiStrutturati.single.enabled) {
      return t('Intarsio disattivato', 'Inlay disabled');
    }
    if (canPrepareVitaliumInlay(item)) return null;
    final active = _preparedVitaliumItem;
    if (active != null) {
      return t(
        'Intarsio già pronto su ${active.nome}',
        'Inlay ready on ${active.nome}',
      );
    }
    if (!_stat35CanEdit) return t('Scheda in sola lettura', 'Read-only sheet');
    if (_sharedTurnReconnecting) {
      return t('Riconnessione in corso', 'Reconnecting');
    }
    if (hpCorrenti() <= 0) return t('Vita esaurita', 'Out of HP');
    if (_vitaliumFight == null) {
      return t('Richiede un Fight attivo', 'Requires an active Fight');
    }
    if (!_canUseFightCommands(sheetTagAt(schedaCorrente))) {
      return t('Personaggio fuori combattimento', 'Character out of combat');
    }
    if (_vitaliumForms(
      item,
    ).any((f) => f.cooldownStrutturato?.ready == false)) {
      return t('Intarsio in ricarica', 'Inlay on cooldown');
    }
    return t(
      'Equipaggia l’arma o la protezione',
      'Equip the weapon or protection',
    );
  }

  bool canPrepareVitaliumInlay(InventoryItem item) {
    final forms = _vitaliumForms(item);
    return item.quantita > 0 &&
        item.equipaggiata &&
        (item.arma || item.protegge) &&
        canEquipInventoryItem(item) &&
        oculumVitaliumInlayGrams(item) > 0 &&
        _stat35CanEdit &&
        !_sharedTurnReconnecting &&
        hpCorrenti() > 0 &&
        _vitaliumFight != null &&
        _canUseFightCommands(sheetTagAt(schedaCorrente)) &&
        _preparedVitaliumItem == null &&
        forms.any((form) => form.effettiStrutturati.single.enabled) &&
        // Two powers retained by a fusion cannot bypass the first cooldown.
        forms.every((form) => form.cooldownStrutturato?.ready != false);
  }

  int get _inlayOculum => oculumMassimo();

  Widget _vitaliumInlaySummary(InventoryItem item) {
    final grams = oculumVitaliumInlayGrams(item);
    final divisor = grams >= 3000 ? 2 : 3;
    final points = oculumVitaliumInlayHealing(item, _inlayOculum);
    final onSuccess = item.arma && item.protegge
        ? t(
            'Quando infliggi danni, pari o assorbi con questo oggetto.',
            'When you deal damage, parry or absorb a hit with this item.',
          )
        : item.arma
        ? t(
            'Al prossimo colpo che infligge danni con questa arma.',
            'When this weapon next deals damage.',
          )
        : t(
            'Alla prossima parata o al prossimo colpo assorbito con questa protezione.',
            'When this protection next parries or absorbs a hit.',
          );
    return Container(
      key: const ValueKey('vitalium-inlay-preview'),
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: const Color(0xFF0F3029),
        border: Border.all(color: const Color(0xFF518875)),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(
          fontSize: 14,
          height: 1.36,
          color: Color(0xFFD8F6E5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t(
                'Cura personale · +$points Vita base',
                'Self-heal · +$points base HP',
              ),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Color(0xFF95F2B1),
              ),
            ),
            Text(
              t(
                '$grams g · $_inlayOculum Oculum massimi ÷ $divisor',
                '$grams g · $_inlayOculum max Oculum ÷ $divisor',
              ),
            ),
            const SizedBox(height: 8),
            Text(onSuccess),
            const SizedBox(height: 6),
            Text(
              t(
                'Una sola cura anche ad area. La scorta resta invariata.',
                'Heals once even on area attacks. Your supply stays intact.',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _prepareVitaliumInlay(
    InventoryItem item,
    CharacterSkillForm form,
  ) async {
    final fight = _vitaliumFight;
    bool valid() =>
        fight != null &&
        fight == _vitaliumFight &&
        inventario.contains(item) &&
        canPrepareVitaliumInlay(item) &&
        item.materialAbilities.any((a) => a.forme.contains(form)) &&
        oculumIsVitaliumInlay(form) &&
        form.effettiStrutturati.single.enabled &&
        progressionRequirementsMet(form.unlockRequirements) &&
        itemTitleFormAvailable(item, form) &&
        oculumEquipmentSkillLevelAvailable(
          characterLevel: leggiNumero(livelloController),
          itemLevel: oculumEquipmentSkillItemLevel(item, form),
          formLevel: form.livello,
        );
    if (!valid()) return;
    await useConfiguredAbility(
      source: '${item.nome} · ${form.nome}',
      paymentSummary: _vitaliumInlaySummary(item),
      effects: form.effettiStrutturati,
      cost: form.costoStrutturato,
      cooldown: form.cooldownStrutturato,
      valid: valid,
      paymentOnly: true,
      onPaid: (_) {
        final charge =
            '${DateTime.now().microsecondsSinceEpoch}:${Random.secure().nextInt(1 << 30)}';
        item.craftData = {...item.craftData, _vitaliumInlayCharge: charge};
        planarState[_vitaliumInlayCharge] = {
          'charge': charge,
          'effect': form.effettiStrutturati.single.id,
          'fight': fight,
        };
        form.cooldownStrutturato?.activate();
        aggiungiLog(
          '[VITALIUM] ${item.nome} preparato. La cura scatta al prossimo uso riuscito.',
        );
        invalidateDerivedDataCaches();
        notifyActiveSheetSummaryChanged();
        scheduleRealtimeOculumChanged();
        programmaSalvataggio();
      },
    );
  }

  String? _vitaliumWeaponSnapshot(List<InventoryItem> weapons) {
    final item = weapons.where(vitaliumInlayPrepared).firstOrNull;
    return item?.craftData[_vitaliumInlayCharge] as String?;
  }

  void _confirmVitaliumWeapon(Map<String, dynamic> request) {
    final charge = request[_vitaliumWeaponClaim];
    final receipt = request['damageReceipt'];
    if (charge is! String ||
        request['status'] != 'resolved' ||
        !const {'full', 'reduced'}.contains(request['outcome']) ||
        receipt is! Map ||
        !const [
          'hpLost',
          'temporaryHpLost',
          'shieldLost',
          'oculumShieldLost',
        ].any((key) => readIntValue(receipt[key]) > 0)) {
      return;
    }
    final source = '${request['sourceTag'] ?? ''}';
    final index = localSheetIndexForOculumTag(source);
    if (index < 0) return;
    final runtime = schedePersonaggio[index]['planarRuntime'];
    final armed = runtime is Map ? runtime[_vitaliumInlayCharge] : null;
    if (armed is! Map || armed['charge'] != charge) return;
    faunaForOwnedSheet(source, () {
      final item = _preparedVitaliumItem;
      if (item == null || !item.arma) return;
      _redeemVitalium(request, item, charge);
    });
  }

  _VitaliumProtection? _vitaliumProtectionSnapshot() {
    final item = _preparedVitaliumItem;
    if (item == null || !item.protegge) return null;
    return (
      charge: item.craftData[_vitaliumInlayCharge] as String,
      shield: itemIntegrityShieldCurrent(item),
      oculumShield: itemIntegrityOculumShieldCurrent(item),
    );
  }

  void _confirmVitaliumProtection(
    Map<String, dynamic> request,
    _VitaliumProtection? before, {
    required bool parried,
  }) {
    if (before == null) return;
    final item = _preparedVitaliumItem;
    final receipt = request['damageReceipt'];
    if (item == null || !item.protegge || receipt is! Map) return;
    final absorbed =
        (readIntValue(receipt['shieldLost']) > 0 &&
            before.shield > itemIntegrityShieldCurrent(item)) ||
        (readIntValue(receipt['oculumShieldLost']) > 0 &&
            before.oculumShield > itemIntegrityOculumShieldCurrent(item));
    if (absorbed || (parried && _rolledVitaliumParry(request))) {
      _redeemVitalium(request, item, before.charge);
    }
  }

  // A prepared inlay has its own one-shot charge, independent of the last
  // utility spend. Only present HP actually recovered by this redemption.
  void _showVitaliumInlayCue(String charge, int before, int after) {
    if (before <= 0 || after <= before) return;
    final actor = _eivaAnchor(onlineCombatEncounterId);
    if (actor == null) return;
    final tag = actor.owner;
    var view = actor;
    final route = _eivaRoute;
    if (route is _EivaFightRoute && route.anchor != actor) {
      // A Master resolving a monster reaction can be temporarily on the
      // monster's sheet. The board keeps its original viewer and identity.
      final bound = route.anchor;
      final group = _eivaGroup(actor.encounter);
      if (!actor.local ||
          !actor.staff ||
          !actor.master ||
          group == null ||
          _eivaIdentity(
                actor.encounter,
                group,
                _eivaTokens(group),
                bound.owner,
              ) !=
              bound) {
        return;
      }
      view = bound;
    }
    final instance = _visibleVitaliumActor(view, tag);
    if (instance == null) return;
    _rememberVitalium(
      _VitaliumCue(
        view,
        tag,
        instance,
        _inkDigest(['inlay', charge, view.encounter, instance]),
        after,
        after - before,
      ),
    );
  }

  void _redeemVitalium(
    Map<String, dynamic> request,
    InventoryItem item,
    String charge,
  ) {
    final group = '${request['attackGroupId'] ?? request['id'] ?? ''}';
    if (item.craftData[_vitaliumInlayCharge] != charge ||
        group.isEmpty ||
        request['scope'] != permissionScope ||
        request['encounterId'] != onlineCombatEncounterId ||
        !_onlineCombatFightIsCurrent(request) ||
        !faunaReceipt('vitalium:$onlineCombatEncounterId:$group')) {
      return;
    }
    planarState.remove(_vitaliumInlayCharge);
    item.craftData = {...item.craftData}..remove(_vitaliumInlayCharge);
    final before = hpCorrenti();
    final healed = before <= 0 || before >= maxHp()
        ? 0
        : min(
            maxHp() - before,
            applyConditionHealingAmount(
              oculumVitaliumInlayHealing(item, _inlayOculum),
            ),
          );
    if (healed > 0) {
      writeHealedLife(before + healed);
      _showVitaliumInlayCue(charge, before, hpCorrenti());
      showSheetFeedback(OculumFeedbackKind.heal, amount: healed);
      sendRealtimeHpChanged();
    }
    aggiungiLog('[VITALIUM] ${item.nome} · +$healed Vita.');
    notifyActiveSheetSummaryChanged();
    programmaSalvataggio();
  }
}

// The system also marks automatic avoidances or an invalid body part as
// "avoided". Those have no successful use of the defensive equipment.
bool _rolledVitaliumParry(Map request) {
  final review = request['opposedRollDefenseReply'];
  if (readIntValue(request['defenseNatural']) <= 0 ||
      request['goblinGuardianIntercepted'] != null ||
      (review is Map && review['comparison'] != 'roll') ||
      const [
        'referenceAnatomicalTargetUnavailable',
        'lunarGuardianCoreUnavailable',
        'senkaImpaleUnavailable',
        'senkaShadowAvoided',
        'maskedShadowAvoided',
        'cynervailBodyPhased',
      ].any((flag) => request[flag] == true)) {
    return false;
  }
  return oculumAttackOutcome(
        readIntValue(request['attack']),
        readIntValue(request['defense']),
        difficulty: '${request['difficulty'] ?? 'normale'}',
      ) ==
      OculumAttackOutcome.avoided;
}
