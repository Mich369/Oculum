import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'package:oculum/widgets/oculum_attack_planner.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_protection_wear_test.dart' show prepareProtectionFixture;

InventoryItem _forge(
  int grams, {
  bool shield = false,
  InventoryItem? previous,
}) {
  final item =
      previous ??
      InventoryItem(
        nome: shield ? 'Brocchiere' : 'Stocco',
        peso: 4,
        quantita: 1,
        note: '',
        arma: !shield,
        protegge: shield,
        bonusScudo: shield ? 35 : 0,
        craftData: {if (shield) 'wearProtectionKind': 'shield'},
      );
  final material = InventoryItem(
    nome: 'Vitalium Grezzo',
    peso: grams / 1000,
    quantita: 1,
    note: '',
    craftData: {
      'material': 'vitalium_grezzo',
      'inlayMinimumGrams': grams,
      'materialLevel': 0,
    },
  );
  final inventory = [item, material];
  final result = oculumCombineEquipment(
    inventory,
    item,
    [material],
    receipt: 'test-$grams-${item.peso}',
    ownerPower: 100,
  )!;
  expect(inventory, [result]);
  return result;
}

class _LocalRoom extends OculumRealtimeService {
  _LocalRoom()
    : super(
        roomId: 'room',
        playerName: 'Guest',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = 'player';
  }
  @override
  bool get isConnected => true;
  @override
  Future<bool> sendCombatEvent(
    String event,
    Map<String, dynamic> payload,
  ) async => true;
  @override
  Future<void> refreshPresence() async {}
}

Future<(dynamic, OculumPerformanceProbe)> _mount(
  WidgetTester tester,
  InventoryItem item, {
  bool guest = false,
}) async {
  final (state, p) = await mountFight(tester);
  prepareProtectionFixture(state, p);
  state.inventario.clear();
  state.arti.clear();
  state.titoli.clear();
  state.skills.clear();
  state.activeStructuredEffects.clear();
  state.activeConditions.clear();
  state.buffMalusRapidiController.clear();
  state.oculumController.text = '11';
  p.setResourceCurrent('oculum', 11);
  state.volontaController.text = '14';
  p.setResourceCurrent('volonta', 14);
  state.resilienzaController.text = '30';
  p.setResourceCurrent('resilienza', 30);
  state.schedePersonaggio[0]['partialAwakeningHalfHpTriggered'] = true;
  state.inventario.add(item);
  p.equipItem(item, true);
  p.invalidateDerivedCaches();
  state.currentHpController.text = '100';
  final roster = state.masterInitiativeTokens as List<Map<String, dynamic>>;
  for (final token in roster) {
    token['fightInstanceId'] = 'one';
  }
  state.masterInitiativeActiveIndex = 0;
  state.masterInitiativeTokens.first['actionUsed'] = false;
  p.recordCurrentEncounter();
  if (guest) {
    state.modalitaMaster = false;
    state.isMasterHost = false;
    state.realtimeService = _LocalRoom();
    state.realtimeVisibleInitiativeSnapshot = <String, dynamic>{
      ...state.masterInitiativeGroups.first as Map<String, dynamic>,
      'encounterId': 'encounter_1',
      'fightStarted': true,
      'fightInstanceId': 'one',
      'tokens': roster,
    };
    state.realtimeSelectedEncounterId = 'encounter_1';
  }
  expect(p.fightActive(), isTrue);
  expect(p.currentHp(), 100);
  expect(p.visibleResourceCurrent('oculum'), 11);
  return (state, p);
}

Future<void> _pump(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
}

Future<void> _arm(
  WidgetTester t,
  OculumPerformanceProbe p,
  InventoryItem item, {
  bool cancel = false,
}) async {
  final form = item.materialAbilities.single.forme.single;
  final action = p.useEquipment(item, form);
  await _pump(t);
  await t.tap(find.text(cancel ? 'Annulla' : 'Conferma').last);
  await _pump(t);
  await action;
  expect(form.cooldownStrutturato!.remaining, cancel ? 0 : 3);
}

Future<List<Map<String, dynamic>>> _strike(
  WidgetTester t,
  dynamic state,
  OculumPerformanceProbe p,
) async {
  final action = p.planAttack(minimum: 2, maximum: 2, total: 30, natural: 10);
  await _pump(t);
  Navigator.of(t.element(find.byType(OculumAttackPlanner))).pop(
    const OculumAttackPlan('ENEMY', 'vc', '', additionalTargetIds: ['OTHER']),
  );
  await _pump(t);
  await action;
  final attacks = (state.onlineCombatRequests as Map).values
      .whereType<Map<String, dynamic>>()
      .where((m) => m['attackGroupId'] != null)
      .toList();
  expect(attacks, hasLength(2));
  expect(attacks.first['attackGroupId'], attacks.last['attackGroupId']);
  state.realtimeUsers = <Map<String, dynamic>>[
    for (final tag in ['ENEMY', 'OTHER'])
      {
        'sessionId': 'session-$tag',
        'activeSheetTag': tag,
        'localSheetTags': [tag],
        'role': 'player',
      },
  ];
  return attacks;
}

void _answer(
  OculumPerformanceProbe p,
  Map<String, dynamic> request, {
  int defense = 10,
  String layer = 'hpLost',
  int loss = 5,
  String? session,
}) {
  final target = request['targetTag'];
  final reply = <String, dynamic>{
    ...request,
    'scope': p.permissionScope,
    'campaignId': p.permissionCampaignId,
    'status': 'resolved',
    'senderTag': target,
    'senderRole': 'player',
    'sessionId': session ?? 'session-$target',
    'defense': defense,
    'defenseChoice': 'cm',
    'defenseNatural': 10,
    'damageReceipt': {layer: loss},
  }..remove('turnResourceSpends');
  p.receiveCombat('combat_defense', reply);
}

Future<Map<String, dynamic>> _defend(
  dynamic state,
  OculumPerformanceProbe p,
  String id, {
  String choice = 'cm',
  int total = 23,
  int damage = 0,
}) async {
  final attack = <String, dynamic>{
    'id': id,
    'attackGroupId': id,
    'scope': p.permissionScope,
    'encounterId': 'encounter_1',
    'sourceTag': 'ENEMY',
    'sourceName': 'Antagonista',
    'targetTag': p.ownerTag(),
    'status': 'pending',
    'attack': 18,
    'damage': damage,
    'natural': 10,
    'choice': 'vc',
    'level': 0,
    'grade': 0,
    'element': 'fisico',
    'difficulty': 'normale',
  };
  state.onlineCombatRequests[id] = attack;
  await p.resolveCombatDefense(attack, choice, total, natural: 11);
  expect(attack['status'], 'resolved');
  return attack;
}

void main() {
  test('Only embedded grams count, with a single power at 2999 and 3000 g', () {
    final first = _forge(2999);
    expect(oculumVitaliumInlayHealing(first, 11), 3);
    expect(first.peso, greaterThan(3));
    expect(oculumVitaliumInlayHealing(_forge(3000), 11), 5);
    final second = _forge(25, previous: first);
    expect(oculumVitaliumInlayGrams(second), 3024);
    expect(oculumVitaliumInlayHealing(second, 11), 5);
    expect(
      oculumIsVitaliumInlay(second.materialAbilities.single.forme.single),
      isTrue,
    );
    final copy = InventoryItem.fromJson(
      jsonDecode(jsonEncode(second.toJson())) as Map<String, dynamic>,
    )..quantita = 7;
    expect(oculumVitaliumInlayHealing(copy, 11), 5);
    expect(
      oculumIsVitaliumInlay(copy.materialAbilities.single.forme.single),
      isTrue,
    );
    copy.craftData['materialInlays'] = [
      {'material': 'carbone', 'grams': 5000},
      {'material': 'vitalium_grezzo', 'grams': -1},
    ];
    expect(oculumVitaliumInlayHealing(copy, 100), 0);
  });

  test(
    'Saved powers with the same label remain custom, even with embedded grams',
    () {
      final item = _forge(100);
      final form = item.materialAbilities.single.forme.single;
      form.effettiStrutturati = [
        OculumStructuredEffect(
          type: 'danno',
          valueExpression: 'd20+13',
          mode: 'prossima_azione',
        ),
      ];
      final json = item.toJson();
      final restored = InventoryItem.fromJson(
        jsonDecode(jsonEncode(json)) as Map<String, dynamic>,
      );
      expect(restored.toJson(), json);
      expect(
        oculumIsVitaliumInlay(restored.materialAbilities.single.forme.single),
        isFalse,
      );
    },
  );

  testWidgets(
    'Cancel and unequip preserve Volontà. Arming starts CD3 without healing or spending stock',
    (t) async {
      final item = _forge(3000);
      final (_, p) = await _mount(t, item);
      final form = item.materialAbilities.single.forme.single;
      final turns = p.combatTurnResources();
      final before = p.resourceCurrent('volonta');
      await _arm(t, p, item, cancel: true);
      expect(p.resourceCurrent('volonta'), before);
      p.equipItem(item, false);
      await p.useEquipment(item, form);
      expect(form.cooldownStrutturato!.ready, isTrue);
      p.equipItem(item, true);
      await _arm(t, p, item);
      expect(p.resourceCurrent('volonta'), before - 1);
      expect(p.resourceCurrent('oculum'), 11);
      expect(p.currentHp(), 100);
      expect(p.combatTurnResources(), turns);
      expect(oculumVitaliumInlayGrams(item), 3000);
      for (var i = 0; i < 3; i++) {
        p.tickEquipmentCooldowns();
      }
      expect(form.cooldownStrutturato!.ready, isTrue);
      await p.useEquipment(item, form);
      expect(p.resourceCurrent('volonta'), before - 1);
      await closeFixture(t, p);
    },
  );

  testWidgets(
    'A real area attack heals once on an authenticated shield receipt, even with late duplicates',
    (t) async {
      final item = _forge(3000);
      final (state, p) = await _mount(t, item, guest: true);
      await _arm(t, p, item);
      final attacks = await _strike(t, state, p);
      expect(p.currentHp(), 100);
      _answer(p, attacks.first, session: 'wrong');
      expect(attacks.first['status'], 'pending');
      expect(p.currentHp(), 100);
      _answer(p, attacks.first, layer: 'oculumShieldLost');
      expect(attacks.first['status'], 'resolved');
      expect(p.currentHp(), 105);
      _answer(p, attacks.first);
      expect(p.currentHp(), 105);
      for (var i = 0; i < 3; i++) {
        p.tickEquipmentCooldowns();
      }
      await _arm(t, p, item);
      _answer(p, attacks.last);
      expect(attacks.last['status'], 'resolved');
      expect(p.currentHp(), 105);
      expect(p.resourceCurrent('oculum'), 11);
      await closeFixture(t, p);
    },
  );

  testWidgets(
    'A miss is not a use. A second target losing temporary HP can trigger the charge',
    (t) async {
      final item = _forge(2999);
      final (state, p) = await _mount(t, item, guest: true);
      await _arm(t, p, item);
      final attacks = await _strike(t, state, p);
      _answer(p, attacks.first, defense: 55);
      expect(attacks.first['outcome'], 'avoided');
      expect(p.currentHp(), 100);
      _answer(p, attacks.last, layer: 'temporaryHpLost');
      expect(p.currentHp(), 103);
      await closeFixture(t, p);
    },
  );

  testWidgets('Protection requires the actual CM parry, not a Riflessi dodge', (
    t,
  ) async {
    final item = _forge(500, shield: true);
    final (state, p) = await _mount(t, item);
    final shield = p.shieldTotal();
    await _arm(t, p, item);
    expect(p.shieldTotal(), shield);
    await _defend(state, p, 'dodge', choice: 'riflessi');
    expect(p.currentHp(), 100);
    await _defend(state, p, 'cm');
    expect(p.currentHp(), 103);
    await _defend(state, p, 'cm2');
    expect(p.currentHp(), 103);
    await closeFixture(t, p);
  });

  testWidgets(
    'Only shield integrity actually lost by this piece heals the defender',
    (t) async {
      final item = _forge(3000, shield: true);
      final (state, p) = await _mount(t, item);
      await _arm(t, p, item);
      final attack = await _defend(state, p, 'hit', total: 11, damage: 18);
      expect(attack['outcome'], 'full');
      expect((attack['damageReceipt'] as Map)['shieldLost'], greaterThan(0));
      expect(p.currentHp(), 105);
      await closeFixture(t, p);
    },
  );

  testWidgets('Fused inlays preserve both weights and cannot chain cooldowns', (
    t,
  ) async {
    final a = _forge(1900), b = _forge(1100);
    final item = oculumFuseEquipment(
      [a, b],
      a,
      b,
      name: 'Arma',
      receipt: 'fuse',
    )!;
    expect(oculumVitaliumInlayGrams(item), 3000);
    final forms = item.materialAbilities
        .expand((skill) => skill.forme)
        .where(oculumIsVitaliumInlay)
        .toList();
    expect(forms, hasLength(2));
    final (state, p) = await _mount(t, item, guest: true);
    final use = p.useEquipment(item, forms.first);
    await _pump(t);
    await t.tap(find.text('Conferma').last);
    await _pump(t);
    await use;
    final attacks = await _strike(t, state, p);
    _answer(p, attacks.first);
    expect(p.currentHp(), 105);
    expect(forms.first.cooldownStrutturato!.remaining, greaterThan(0));
    final available = p.resourceCurrent('volonta');
    await p.useEquipment(item, forms.last);
    expect(p.resourceCurrent('volonta'), available);
    await closeFixture(t, p);
  });

  testWidgets(
    'Zero damage and a switched weapon cannot trigger an old charge',
    (t) async {
      final item = _forge(3000);
      final (state, p) = await _mount(t, item, guest: true);
      await _arm(t, p, item);
      final attacks = await _strike(t, state, p);
      _answer(p, attacks.first, loss: 0);
      expect(attacks.first['status'], 'resolved');
      expect(p.currentHp(), 100);
      p.equipItem(item, false);
      _answer(p, attacks.last);
      expect(attacks.last['status'], 'resolved');
      expect(p.currentHp(), 100);
      await closeFixture(t, p);
    },
  );

  testWidgets(
    'A preparation survives a save round-trip. A new Fight cannot reuse it',
    (t) async {
      final item = _forge(3000, shield: true);
      final (state, p) = await _mount(t, item);
      await _arm(t, p, item);
      final data = jsonDecode(jsonEncode(p.snapshot())) as Map<String, dynamic>;
      state.schedePersonaggio[0] = data;
      p.load(data);
      p.invalidateDerivedCaches();
      state.currentHpController.text = '${p.maximumHp() - 1}';
      await _defend(state, p, 'one');
      expect(p.currentHp(), p.maximumHp());
      final restored = state.inventario.single as InventoryItem;
      for (var i = 0; i < 3; i++) {
        p.tickEquipmentCooldowns();
      }
      await _arm(t, p, restored);
      state.currentHpController.text = '100';
      state.masterInitiativeTokens.first['fightInstanceId'] = 'two';
      p.recordCurrentEncounter();
      await _defend(state, p, 'two');
      expect(p.currentHp(), 100);
      await closeFixture(t, p);
    },
  );

  testWidgets(
    'A replay can repair a missing impact once, with the original roll and target',
    (t) async {
      final item = _forge(2999);
      final (state, p) = await _mount(t, item, guest: true);
      await _arm(t, p, item);
      final attacks = await _strike(t, state, p);
      final first = attacks.first;
      first.addAll({
        'status': 'resolved',
        'defenseChoice': 'cm',
        'defense': 9,
        'defenseNatural': 8,
        'outcome': 'full',
        'defenseSubtraitTotal': 0,
      });
      final reply = <String, dynamic>{
        ...first,
        'scope': p.permissionScope,
        'campaignId': p.permissionCampaignId,
        'status': 'resolved',
        'senderTag': first['targetTag'],
        'senderRole': 'player',
        'sessionId': 'session-${first['targetTag']}',
        'damageReceipt': {'shieldLost': 9},
      }..remove('turnResourceSpends');
      p.receiveCombat('combat_defense', {...reply, 'defense': 16});
      expect(p.currentHp(), 100);
      p.receiveCombat('combat_defense', reply);
      expect(first['damageReceipt'], isNotNull);
      expect(p.currentHp(), 103);
      p.receiveCombat('combat_defense', reply);
      await p.retryCombat();
      expect(p.currentHp(), 103);
      await closeFixture(t, p);
    },
  );
}
