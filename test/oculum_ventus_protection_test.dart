import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_oblivion_percentage_parser_test.dart' show cleanFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

const _fight = 'ventus-fight';

Map<String, dynamic> _setUpBody(
  dynamic state,
  OculumPerformanceProbe probe, {
  bool asOpponent = false,
}) {
  final tokens = state.masterInitiativeTokens as List;
  for (final token in tokens) {
    token['fightInstanceId'] = _fight;
  }
  final boss = tokens[asOpponent ? 1 : 0] as Map<String, dynamic>;
  boss.addAll({
    'monsterBookId': 'ventus',
    'ventusIntangible': true,
    'ventusInitializedFor': _fight,
  });
  if (!asOpponent) {
    state.schedePersonaggio[state.schedaCorrente]
      ..['monsterBookSourceId'] = 'ventus'
      ..['ventusIntangible'] = true;
  }
  final core = tokens.last as Map<String, dynamic>;
  core.addAll({
    'ventusCoreOf': boss['id'],
    'ventusCoreSlot': 1,
    'ventusCoreMaxHp': 100,
    'currentHp': 100,
    'encounterObject': true,
  });
  probe.recordCurrentEncounter();
  return core;
}

void _giveShields(dynamic state) {
  state.scudoController.text = '40';
  state.scudoOculumController.text = '50';
  state.scudoCriticoController.text = '1';
  state.hpTempController.text = '30';
}

void _expectUntouched(dynamic state, OculumPerformanceProbe probe) {
  expect(probe.currentHp(), 500);
  expect(state.scudoController.text, '40');
  expect(state.scudoOculumController.text, '50');
  expect(state.scudoCriticoController.text, '1');
  expect(state.hpTempController.text, '30');
  expect(probe.conditions, isEmpty);
}

Map<String, dynamic> _attack(OculumPerformanceProbe probe, String id) => {
  'id': id,
  'sourceTag': 'ENEMY',
  'sourceName': 'Avversario',
  'targetTag': probe.ownerTag(),
  'targetName': 'Ventus',
  'scope': probe.permissionScope,
  'campaignId': probe.permissionCampaignId,
  'encounterId': 'encounter_1',
  'sourceFightInstance': _fight,
  'targetFightInstance': _fight,
  'status': 'pending',
  'choice': 'volonta',
  'attack': 25,
  'natural': 18,
  'dieFaces': 20,
  'damage': 100,
  'element': 'fuoco',
  'difficulty': 'normale',
  'level': 0,
  'grade': 0,
  'effects': [
    OculumStructuredEffect(
      type: 'stato',
      recipient: 'nemico',
      appliedState: 'bruciatura',
      valueExpression: '1',
      duration: '2',
    ).toJson(),
  ],
};

void main() {
  testWidgets('Ventus blocks contact and harmful ticks while a core lives', (
    tester,
  ) async {
    final (state, probe) = await cleanFight(tester);
    final core = _setUpBody(state, probe);
    _giveShields(state);
    await probe.damageResolved(100, critical: true, doubleCritical: true);
    await probe.damageResolved(100, bypassDefense: true, bypassShields: true);
    probe.addCondition('bruciatura');
    probe.queueCorruption(
      targetTag: probe.ownerTag(),
      sourceLevel: 0,
      sourceTotal: 50,
    );
    final corruption = state.onlineCombatRequests['test-corruption'];
    expect(corruption['status'], 'resolved');
    expect(corruption['infected'], isFalse);
    probe.applyEffects([
      OculumStructuredEffect(type: 'rimuovi_vita', valueExpression: '50'),
      OculumStructuredEffect(
        type: 'scudo',
        mode: 'diminuzione',
        valueExpression: '5',
      ),
    ]);
    state.activeStructuredEffects.add(<String, dynamic>{
      'type': 'rimuovi_vita',
      'source': 'Preesistente',
      'value': -12,
      'remaining': 1,
      'unit': 'turni',
    });
    probe.tickEffects('turni');
    _expectUntouched(state, probe);
    expect(state.activeStructuredEffects, isEmpty);
    core['currentHp'] = 0;
    probe.tickEffects('turni');
    _expectUntouched(state, probe);
    probe.addCondition('bruciatura');
    expect(probe.conditions.single.conditionType, 'bruciatura');
    await closeFixture(tester, probe);
  });

  testWidgets('exposed Ventus applies the physical preset exactly once', (
    tester,
  ) async {
    final (state, probe) = await cleanFight(tester);
    final core = _setUpBody(state, probe);
    core['currentHp'] = 0;
    state.dannoSubitoPercentPerTipo.clear();
    state.dannoSubitoPercentController.clear();
    for (final type in [
      'fisico',
      'taglio',
      'perforante',
      'contundente',
      'fuoco',
    ]) {
      state.incomingDamageElement = type;
      state.currentHpController.text = '500';
      expect(
        probe.incomingDamagePreset(type),
        type == 'fuoco' ? 'Normale' : 'Resistenza Semi Perfetta',
        reason: type,
      );
      await probe.damageResolved(100, bypassDefense: true, bypassShields: true);
      expect(probe.currentHp(), type == 'fuoco' ? 400 : 475, reason: type);
    }
    await closeFixture(tester, probe);
  });

  testWidgets('the core stays targetable and takes normal physical damage', (
    tester,
  ) async {
    final (state, probe) = await cleanFight(tester);
    final core = _setUpBody(state, probe, asOpponent: true);
    expect(probe.attackTargetTags(), contains('OTHER'));
    expect(probe.attackTargetTags(), isNot(contains('ENEMY')));
    core['currentHp'] = 0;
    probe.recordCurrentEncounter();
    expect(probe.attackTargetTags(), contains('ENEMY'));
    final fields = <String, dynamic>{
      'ventusCoreOf': 'ENEMY',
      'ventusCoreMaxHp': 500,
      'encounterObject': true,
      'currentHp': 500,
    };
    state.masterInitiativeTokens.first.addAll(fields);
    state.schedePersonaggio.first.addAll(fields);
    state.incomingDamageElement = 'fisico';
    probe.recordCurrentEncounter();
    expect(probe.incomingDamagePreset('fisico'), 'Normale');
    await probe.damageResolved(100, bypassDefense: true, bypassShields: true);
    expect(probe.currentHp(), 400);
    expect(state.masterInitiativeTokens.first['currentHp'], 400);
    await closeFixture(tester, probe);
  });

  testWidgets('a repeated defense receipt is inert on the attacking client', (
    tester,
  ) async {
    final (state, probe) = await cleanFight(tester);
    final core = _setUpBody(state, probe, asOpponent: true);
    state.realtimeUsers = <Map<String, dynamic>>[
      {'sessionId': 'boss', 'activeSheetTag': 'ENEMY', 'role': 'master'},
    ];
    final request = _attack(probe, 'receipt')
      ..['sourceTag'] = probe.ownerTag()
      ..['targetTag'] = 'ENEMY';
    state.onlineCombatRequests['receipt'] = request;
    final reply = <String, dynamic>{
      ...request,
      'sessionId': 'boss',
      'senderTag': 'ENEMY',
      'senderRole': 'master',
      'ventusBodyProtected': true,
      'defense': 0,
      'status': 'resolved',
      'outcome': 'avoided',
      'damageReceipt': {'hpLost': 0},
    };
    probe.receiveCombat('combat_defense', {...reply, 'sessionId': 'unrelated'});
    expect(request['status'], 'pending');
    probe.receiveCombat('combat_defense', reply);
    expect(request['status'], 'resolved');
    expect(request['outcome'], 'avoided');
    expect(request['damageReceipt']['hpLost'], 0);
    final logs = List<Object?>.of(state.logEventi as List);
    core['currentHp'] = 0;
    probe.receiveCombat('combat_defense', reply);
    expect(state.logEventi, logs);
    expect(probe.currentHp(), 500);
    await closeFixture(tester, probe);
  });

  testWidgets('an online hit received during protection cannot be replayed', (
    tester,
  ) async {
    final (state, probe) = await cleanFight(tester);
    final core = _setUpBody(state, probe);
    _giveShields(state);
    state.realtimeUsers = <Map<String, dynamic>>[
      {'sessionId': 'source', 'activeSheetTag': 'ENEMY', 'role': 'player'},
    ];
    final packet = _attack(probe, 'protected')
      ..['sessionId'] = 'source'
      ..['senderTag'] = 'ENEMY'
      ..['senderRole'] = 'player'
      ..['natural'] = 20;
    // A forced counter requires a prior defense. A natural 20 is a valid
    // opening attack and must still fail while a core is alive.
    probe.receiveCombat('combat_attack', {...packet, 'forcedCritical': true});
    expect(state.onlineCombatRequests.containsKey('protected'), isFalse);
    probe.receiveCombat('combat_attack', packet);
    final request =
        state.onlineCombatRequests['protected'] as Map<String, dynamic>;
    expect(request['ventusBodyProtected'], isTrue);
    core['currentHp'] = 0;
    await probe.defendCombat(request, 'difesa');
    expect(request['status'], 'resolved');
    expect(request['outcome'], 'avoided');
    expect(request['damageReceipt'], {
      'hpLost': 0,
      'temporaryHpLost': 0,
      'shieldLost': 0,
      'oculumShieldLost': 0,
    });
    final logs = List<Object?>.of(state.logEventi as List);
    probe.receiveCombat('combat_attack', packet);
    await probe.resolveCombatDefense(request, 'difesa', 18, natural: 2);
    _expectUntouched(state, probe);
    expect(state.logEventi, logs);
    state.scudoController.text = '0';
    state.scudoOculumController.text = '0';
    state.scudoCriticoController.text = '0';
    state.hpTempController.text = '0';
    final next = _attack(probe, 'exposed');
    state.onlineCombatRequests['exposed'] = next;
    await probe.resolveCombatDefense(next, 'difesa', 18, natural: 2);
    expect(probe.currentHp(), lessThan(500));
    expect(probe.conditions.single.conditionType, 'bruciatura');
    await closeFixture(tester, probe);
  });
}
