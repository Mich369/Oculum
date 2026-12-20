import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/services/oculum_realtime_service.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

class _RestartTransport extends OculumRealtimeService {
  _RestartTransport()
    : super(
        roomId: 'fight_restart_test',
        playerName: 'Hero',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      );

  @override
  bool get isConnected => true;

  @override
  String get channelName => 'oculum_secure_fight-restart-test';

  final sent = <(String, Map<String, dynamic>)>[];

  @override
  Future<bool> sendCombatEvent(
    String event,
    Map<String, dynamic> payload,
  ) async {
    sent.add((event, Map<String, dynamic>.from(payload)));
    return true;
  }
}

Map<String, dynamic> _attack(dynamic state, dynamic probe, String id) => {
  'id': id,
  'scope': probe.permissionScope,
  'encounterId': 'encounter_1',
  'campaignId': state.activeCampaignId,
  'sourceTag': 'ENEMY',
  'sourceName': 'Enemy',
  'sourceFightInstance': 'previous-fight',
  'targetTag': probe.ownerTag(),
  'targetFightInstance': 'previous-fight',
  'attack': 20,
  'natural': 10,
  'damage': 30,
  'element': 'fisico',
  'choice': 'vc',
  'status': 'pending',
};

void main() {
  testWidgets('Fight restart invalidates pending attacks including legacy', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    for (final token in state.masterInitiativeTokens as List) {
      token['fightInstanceId'] = 'previous-fight';
    }
    final request = _attack(state, probe, 'before-restart');
    final legacy = _attack(state, probe, 'legacy-before-restart')
      ..remove('sourceFightInstance')
      ..remove('targetFightInstance');
    state.onlineCombatRequests.addAll(<String, Map<String, dynamic>>{
      '${request['id']}': request,
      '${legacy['id']}': legacy,
    });
    probe.startFight('encounter_1');
    final hp = state.currentHpController.text;
    final logs = List<Object?>.from(state.logEventi as List);
    final encounter = jsonEncode(state.masterInitiativeGroups);
    for (final pending in [request, legacy]) {
      await probe.resolveCombatDefense(pending, 'cm', 100);
      await probe.resolveCombatDefense(pending, 'cm', 100);
      expect(pending['status'], 'closed');
    }
    expect(state.currentHpController.text, hp);
    expect(state.logEventi, logs);
    expect(jsonEncode(state.masterInitiativeGroups), encounter);
    await closeFixture(tester, probe);
  });

  testWidgets('Fight restart rejects a stale local defense on a player', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    final request = _attack(state, probe, 'player-old-defense');
    state.onlineCombatRequests[request['id']] = request;
    state.modalitaMaster = false;
    state.sonoCoMaster = false;
    state.isMasterHost = false;
    final transport = _RestartTransport();
    state.realtimeService = transport;
    request['scope'] = probe.permissionScope;
    state.fortuna = 0;
    state.currentHpController.text = '100';
    state.scudoController.text = '0';
    state.scudoOculumController.text = '0';
    state.hpTempController.text = '0';
    request['effects'] = [
      {'type': 'danno', 'valueExpression': '0', 'bypassDefense': true},
    ];
    state.realtimeVisibleInitiativeSnapshot = <String, dynamic>{
      'encounterId': 'encounter_1',
      'fightStarted': true,
      'tokens': [
        for (final token in state.masterInitiativeTokens as List)
          {
            ...Map<String, dynamic>.from(token as Map),
            'fightInstanceId': 'new-fight',
          },
      ],
    };
    final hp = state.currentHpController.text;
    final logs = List<Object?>.from(state.logEventi as List);
    final encounter = jsonEncode(state.masterInitiativeGroups);
    await probe.resolveCombatDefense(request, 'cm', 0);
    await probe.resolveCombatDefense(request, 'cm', 0);
    expect(request['status'], 'pending');
    expect(state.currentHpController.text, hp);
    expect(state.logEventi, logs);
    expect(jsonEncode(state.masterInitiativeGroups), encounter);
    expect(transport.sent, isEmpty);
    state.realtimeService = null;
    await closeFixture(tester, probe);
  });

  testWidgets(
    'Fight restart ignores old defense replies and their duplicates',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      for (final token in state.masterInitiativeTokens as List) {
        token['fightInstanceId'] = 'new-fight';
      }
      state.realtimeService = _RestartTransport();
      state.realtimeUsers = <Map<String, dynamic>>[
        {
          'sessionId': 'enemy-session',
          'activeSheetTag': 'ENEMY',
          'role': 'player',
        },
      ];
      final request = _attack(state, probe, 'old-reply')
        ..['sourceTag'] = probe.ownerTag()
        ..['targetTag'] = 'ENEMY';
      state.onlineCombatRequests[request['id']] = request;
      final reply =
          <String, dynamic>{
              ...request,
              'senderTag': 'ENEMY',
              'senderRole': 'player',
              'sessionId': 'enemy-session',
              'defense': 10,
              'defenseChoice': 'cm',
              'damageReceipt': {'hpLost': 20},
              'turnResourceSpends': [
                {
                  'id': 'old-defense-reaction',
                  'sheetTag': 'ENEMY',
                  'resource': 'reazione',
                  'amount': 1,
                },
              ],
              // Old clients may omit the two instance fields in their reply.
            }
            ..remove('sourceFightInstance')
            ..remove('targetFightInstance');
      final hp = state.currentHpController.text;
      final logs = List<Object?>.from(state.logEventi as List);
      final encounter = jsonEncode(state.masterInitiativeGroups);
      probe.receiveCombat('combat_defense', reply);
      probe.receiveCombat('combat_defense', reply);
      expect(request['status'], 'pending');
      expect(request.containsKey('damageReceipt'), isFalse);
      expect(state.currentHpController.text, hp);
      expect(state.logEventi, logs);
      expect(jsonEncode(state.masterInitiativeGroups), encounter);
      expect(state.appliedOnlineCombatTurnResourceSpendIds, isEmpty);
      state.realtimeService = null;
      await closeFixture(tester, probe);
    },
  );

  testWidgets('Fight restart cancels a defense already awaiting its damage', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    for (final token in state.masterInitiativeTokens as List) {
      token['fightInstanceId'] = 'previous-fight';
    }
    final request = _attack(state, probe, 'in-progress');
    state.onlineCombatRequests[request['id']] = request;
    final resolving = probe.resolveCombatDefense(request, 'cm', 100);
    expect(request['status'], 'resolved');
    probe.startFight('encounter_1');
    final hp = state.currentHpController.text;
    final logs = List<Object?>.from(state.logEventi as List);
    final encounter = jsonEncode(state.masterInitiativeGroups);
    await resolving;
    expect(state.currentHpController.text, hp);
    expect(state.logEventi, logs);
    expect(jsonEncode(state.masterInitiativeGroups), encounter);
    await closeFixture(tester, probe);
  });

  for (final offscreen in [false, true]) {
    testWidgets('Fight restart binds legacy requests (offscreen: $offscreen)', (
      tester,
    ) async {
      final (state, probe) = await mountFight(tester);
      state.modalitaMaster = false;
      state.sonoCoMaster = false;
      state.isMasterHost = false;
      final transport = _RestartTransport();
      state.realtimeService = transport;
      final campaign = '${state.activeCampaignId}';
      state.realtimeUsers = <Map<String, dynamic>>[
        {'sessionId': 'master', 'role': 'master', 'campaignId': campaign},
      ];
      state.realtimeVisibleInitiativeSnapshot = <String, dynamic>{
        'encounterId': 'encounter_1',
        'fightStarted': true,
        'tokens': [
          for (final token in state.masterInitiativeTokens as List)
            {
              ...Map<String, dynamic>.from(token as Map),
              'fightInstanceId': 'previous-fight',
            },
        ],
      };
      state.realtimeSelectedEncounterId = 'encounter_1';
      final oldOther = <String, dynamic>{
        ...Map<String, dynamic>.from(
          state.realtimeVisibleInitiativeSnapshot as Map,
        ),
        'encounterId': 'encounter_2',
      };
      state.realtimeEncounterSnapshots = <Map<String, dynamic>>[
        Map<String, dynamic>.from(
          state.realtimeVisibleInitiativeSnapshot as Map,
        ),
        oldOther,
      ];
      final legacy = _attack(state, probe, 'legacy-snapshot')
        ..remove('sourceFightInstance')
        ..remove('targetFightInstance');
      if (offscreen) legacy['encounterId'] = 'encounter_2';
      state.onlineCombatRequests[legacy['id']] = legacy;
      probe.receiveInitiative({
        'senderRole': 'master',
        'sessionId': 'master',
        'revision': 1,
        'campaignId': campaign,
        'snapshot': {
          'campaignId': campaign,
          'encounterId': 'encounter_1',
          'fightStarted': true,
          'round': 1,
          'tokens': [
            for (final token in state.masterInitiativeTokens as List)
              {
                ...Map<String, dynamic>.from(token as Map),
                'fightInstanceId': 'new-fight',
              },
          ],
          if (offscreen)
            'encounters': [
              Map<String, dynamic>.from(
                state.realtimeVisibleInitiativeSnapshot as Map,
              ),
              {
                ...oldOther,
                'tokens': [
                  for (final token in oldOther['tokens'] as List)
                    {
                      ...Map<String, dynamic>.from(token as Map),
                      'fightInstanceId': 'new-fight',
                    },
                ],
              },
            ],
        },
      });
      await tester.pump();
      expect(legacy['sourceFightInstance'], 'previous-fight');
      expect(legacy['targetFightInstance'], 'previous-fight');
      expect(legacy['status'], 'closed');
      expect(transport.sent, isEmpty);
      state.realtimeService = null;
      await closeFixture(tester, probe);
    });
  }

  for (final legacy in [false, true]) {
    testWidgets('Current Fight accepts a defense once (legacy: $legacy)', (
      tester,
    ) async {
      final (state, probe) = await mountFight(tester);
      for (final token in state.masterInitiativeTokens as List) {
        token['fightInstanceId'] = 'previous-fight';
      }
      state.realtimeService = _RestartTransport();
      state.realtimeUsers = <Map<String, dynamic>>[
        {
          'sessionId': 'enemy-session',
          'activeSheetTag': 'ENEMY',
          'role': 'player',
        },
      ];
      final request = _attack(state, probe, 'current-defense')
        ..['sourceTag'] = probe.ownerTag()
        ..['targetTag'] = 'ENEMY';
      if (legacy) {
        request.remove('sourceFightInstance');
        request.remove('targetFightInstance');
      }
      state.onlineCombatRequests[request['id']] = request;
      final reply = <String, dynamic>{
        ...request,
        'senderTag': 'ENEMY',
        'senderRole': 'player',
        'sessionId': 'enemy-session',
        'defense': 100,
        'defenseChoice': 'cm',
      };
      final spends = [
        {
          'id': 'late-reaction',
          'sheetTag': 'ENEMY',
          'resource': 'reazione',
          'amount': 1,
        },
      ];
      final orphan = {...reply, 'id': 'orphan', 'turnResourceSpends': spends};
      final before = jsonEncode(state.masterInitiativeGroups);
      probe.receiveCombat('combat_defense', orphan);
      probe.receiveCombat('combat_defense', orphan);
      expect(state.onlineCombatRequests, isNot(contains('orphan')));
      expect(state.appliedOnlineCombatTurnResourceSpendIds, isEmpty);
      expect(jsonEncode(state.masterInitiativeGroups), before);
      probe.receiveCombat('combat_defense', {
        ...reply,
        'sourceTag': 'another-attacker',
        'turnResourceSpends': spends,
      });
      expect(request['status'], 'pending');
      expect(state.appliedOnlineCombatTurnResourceSpendIds, isEmpty);
      probe.receiveCombat('combat_defense', reply);
      expect(request['status'], 'resolved');
      final logs = List<Object?>.from(state.logEventi as List);
      final encounter = jsonEncode(state.masterInitiativeGroups);
      probe.receiveCombat('combat_defense', {
        ...reply,
        'turnResourceSpends': spends,
      });
      expect(state.appliedOnlineCombatTurnResourceSpendIds, isEmpty);
      expect(state.logEventi, logs);
      expect(jsonEncode(state.masterInitiativeGroups), encounter);
      state.realtimeService = null;
      await closeFixture(tester, probe);
    });
  }
}
