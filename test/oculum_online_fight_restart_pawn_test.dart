import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

class _PawnRestartTransport extends OculumRealtimeService {
  _PawnRestartTransport()
    : super(
        roomId: 'pawn_fight_restart_test',
        playerName: 'Hero',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      );

  @override
  bool get isConnected => true;

  @override
  String get channelName => 'oculum_secure_pawn-fight-restart-test';

  final combatEvents = <(String, Map<String, dynamic>)>[];
  final pawnEvents = <(String, Map<String, dynamic>)>[];

  @override
  Future<bool> sendCombatEvent(
    String event,
    Map<String, dynamic> payload,
  ) async {
    combatEvents.add((event, Map<String, dynamic>.from(payload)));
    return true;
  }

  @override
  Future<void> sendPawnEvent(String event, Map<String, dynamic> payload) async {
    pawnEvents.add((event, Map<String, dynamic>.from(payload)));
  }
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  required String reason,
}) async {
  // Local persistence needs real IO; timers stay on the tester's fake clock.
  // Keep the bound below Pawn's twelve-second response timeout.
  for (var attempt = 0; attempt < 120 && !condition(); attempt++) {
    await tester.pump(const Duration(milliseconds: 20));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
  }
  expect(condition(), isTrue, reason: reason);
}

Map<String, dynamic> _fightSnapshot(dynamic state, String instance) => {
  'campaignId': state.activeCampaignId,
  'encounterId': 'encounter_1',
  'fightStarted': true,
  'combatEnded': false,
  'round': 1,
  'activeIndex': 0,
  'tokens': [
    for (final token in state.masterInitiativeTokens as List)
      {...Map<String, dynamic>.from(token as Map), 'fightInstanceId': instance},
  ],
};

void main() {
  for (final scenario in [
    (afterTimeout: false, reflected: false),
    (afterTimeout: true, reflected: false),
    (afterTimeout: false, reflected: true),
  ]) {
    final afterTimeout = scenario.afterTimeout;
    final reflected = scenario.reflected;
    testWidgets(
      'Fight restart rejects a Pawn result ${afterTimeout
          ? 'after timeout recovery'
          : reflected
          ? 'for reflected damage'
          : 'while defense is awaiting it'}',
      (tester) async {
        final (state, probe) = await mountFight(tester);
        final transport = _PawnRestartTransport();
        final owner = probe.ownerTag();
        state.modalitaMaster = false;
        state.sonoCoMaster = false;
        state.isMasterHost = false;
        state.realtimeService = transport;
        state.realtimeUsers = <Map<String, dynamic>>[
          {
            'campaignId': state.activeCampaignId,
            'activeSheetTag': 'MASTER',
            'role': 'master',
          },
          {
            'sessionId': 'enemy-session',
            'activeSheetTag': 'ENEMY',
            'role': 'player',
          },
        ];
        state.realtimeEncounterSnapshots = <Map<String, dynamic>>[];
        state.realtimeVisibleInitiativeSnapshot = _fightSnapshot(
          state,
          'previous-fight',
        );
        state.fortuna = 0;
        state.currentHpController.text = '100';
        state.scudoController.text = '0';
        state.scudoOculumController.text = '0';
        state.hpTempController.text = '0';
        state.pawnGuardians
          ..clear()
          ..add(
            OculumPawnGuardian(
              id: 'restart-pawn',
              ownerTag: 'OTHER',
              targets: [owner],
              hp: 30,
            ),
          );
        final attack = <String, dynamic>{
          'id': 'pawn-restart-${afterTimeout ? 'timeout' : 'waiting'}',
          'scope': probe.permissionScope,
          'campaignId': state.activeCampaignId,
          'encounterId': 'encounter_1',
          'sourceTag': 'ENEMY',
          'sourceName': 'Enemy',
          'sourceFightInstance': 'previous-fight',
          'targetTag': owner,
          'targetName': 'Hero',
          'targetFightInstance': 'previous-fight',
          'attack': 20,
          'natural': 10,
          'damage': 30,
          'element': 'fisico',
          'choice': 'vc',
          'effects': [
            {'type': 'danno', 'valueExpression': '0', 'bypassDefense': true},
          ],
          'status': 'pending',
        };
        if (reflected) {
          attack['sourceTag'] = owner;
          attack['targetTag'] = 'ENEMY';
        }
        state.onlineCombatRequests[attack['id']] = attack;
        var completed = false;
        Future<void>? resolving;
        if (reflected) {
          probe.receiveCombat('combat_defense', {
            ...attack,
            'senderTag': 'ENEMY',
            'senderRole': 'player',
            'sessionId': 'enemy-session',
            'defense': 25,
            'defenseChoice': 'cm',
            'runicReflectedDamage': 30,
          });
        } else {
          resolving = probe.resolveCombatDefense(attack, 'cm', 0).then((_) {
            completed = true;
          });
        }
        await _pumpUntil(
          tester,
          () =>
              (state.pawnPendingDamage as Map).isNotEmpty &&
              transport.pawnEvents.any(
                (event) => event.$1 == 'pawn_intercept_request',
              ),
          reason: 'The hit must reach the remote Pawn interception wait.',
        );
        final pending = Map<String, dynamic>.from(
          state.pawnPendingDamage as Map,
        );
        expect(pending['amount'], greaterThan(0));
        expect(state.currentHpController.text, '100');
        expect(completed, isFalse);

        if (afterTimeout) {
          await tester.pump(const Duration(seconds: 13));
          await _pumpUntil(
            tester,
            () => completed,
            reason: 'The defense must finish its timeout before recovery.',
          );
          expect(
            (state.pawnDamageWaiters as Map).containsKey(pending['requestId']),
            isFalse,
          );
          expect((state.pawnPendingDamage as Map).isNotEmpty, isTrue);
        }

        state.realtimeVisibleInitiativeSnapshot = _fightSnapshot(
          state,
          'new-fight',
        );
        final hp = state.currentHpController.text;
        final logs = List<Object?>.from(state.logEventi as List);
        final encounters = jsonEncode(state.masterInitiativeGroups);
        final defensesBeforeRestartReply = transport.combatEvents
            .where((event) => event.$1 == 'combat_defense')
            .length;
        final result = <String, dynamic>{
          'campaignId': state.activeCampaignId,
          'senderRole': 'master',
          'senderTag': 'MASTER',
          'requestId': pending['requestId'],
          'sheetTag': pending['sheetTag'],
          'remaining': pending['amount'],
        };
        probe.receiveRealtime('pawn_intercept_result', result);
        await _pumpUntil(
          tester,
          () =>
              reflected ? (state.pawnPendingDamage as Map).isEmpty : completed,
          reason: 'The obsolete Pawn result must finish the waiting defense.',
        );
        if (resolving != null) await resolving;
        await tester.pump();
        probe.receiveRealtime('pawn_intercept_result', result);
        await tester.pump();

        expect(state.currentHpController.text, hp);
        expect(state.logEventi, logs);
        expect(jsonEncode(state.masterInitiativeGroups), encounters);
        expect(state.pawnPendingDamage, isEmpty);
        expect(state.pawnDamageWaiters, isEmpty);
        expect(state.pawnDamageRetryTimers, isEmpty);
        expect(
          transport.combatEvents.where((event) => event.$1 == 'combat_defense'),
          hasLength(defensesBeforeRestartReply),
        );
        state.realtimeService = null;
        await closeFixture(tester, probe);
      },
    );
  }
}
