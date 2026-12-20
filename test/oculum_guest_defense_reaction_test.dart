import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/fight/resolution.dart' show FightBeat;
import 'package:oculum/services/oculum_realtime_service.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

typedef _Packet = Map<String, dynamic>;
_Packet _copy(_Packet value) => jsonDecode(jsonEncode(value)) as _Packet;

class _Transport extends OculumRealtimeService {
  _Transport()
    : super(
        roomId: 'room',
        playerName: 'Defender',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = 'player';
  }
  bool connected = true;
  bool fail = false;
  final sent = <(String, _Packet)>[];

  @override
  bool get isConnected => connected;
  @override
  String get authenticatedUserId =>
      authenticatedRole == 'master' ? 'host' : 'guest';
  @override
  Future<bool> sendCombatEvent(String event, _Packet packet) async {
    sent.add((event, _copy(packet)));
    if (fail) throw StateError('offline');
    return connected;
  }

  @override
  Future<void> sendInitiativeSnapshot({
    required _Packet snapshot,
    required String campaignId,
    required String campaignName,
    required bool closed,
  }) async {}
  @override
  Future<void> sendPartyLog(String message) async {}
}

Future<void> _fixture(
  WidgetTester tester,
  Future<void> Function(dynamic, OculumPerformanceProbe, _Transport, _Packet)
  run, {
  bool fast = false,
}) async {
  final (s, p) = await mountFight(tester);
  final room = _Transport();
  try {
    s.activeCampaignId = 'synthetic';
    final id = s.selectedMasterInitiativeGroupId as String;
    final tokens = s.masterInitiativeTokens as List<_Packet>;
    tokens.removeLast();
    for (final t in tokens) {
      t['fightInstanceId'] = 'one';
    }
    tokens.first.addAll({
      'reactionPoolRound': 1,
      'reactionPoolInitialized': true,
      'reactionUsedRound': 1,
      'reactionUsed': fast ? 1 : 0,
      'initialFastReactionExpired': true,
      'extraFastReactionCurrent': fast ? 1 : 0,
      'reactionFastUsed': 0,
      'actionUsed': false,
    });
    tokens[1]['actionUsed'] = true;
    s.masterInitiativeRound = 1;
    s.masterInitiativeActiveIndex = 0;
    p.recordCurrentEncounter();
    final group = s.masterInitiativeGroups.first as _Packet;
    group['fightInstanceId'] = 'one';
    group['fightStarted'] = true;
    final shared = _copy({
      ...group,
      'encounterId': id,
      'round': 1,
      'activeIndex': 0,
      'tokens': tokens,
    });
    s.modalitaMaster = false;
    s.realtimeService = room;
    s.realtimeUsers = <_Packet>[
      {
        'sessionId': 'host',
        'role': 'master',
        'activeSheetTag': 'ENEMY',
        'campaignId': s.activeCampaignId,
      },
    ];
    p.receiveInitiative({
      'sessionId': 'host',
      'senderRole': 'master',
      'revision': 1,
      'campaignId': s.activeCampaignId,
      'snapshot': {
        'encounters': [shared],
      },
    });
    expect(p.activeCombatEncounterId, id);
    await tester.pump();
    final request = <String, dynamic>{
      'id': 'check',
      'sourceTag': 'ENEMY',
      'targetTag': p.ownerTag(),
      'kind': 'attack',
      'scope': p.permissionScope,
      'campaignId': p.permissionCampaignId,
      'encounterId': id,
      'sourceFightInstance': 'one',
      'targetFightInstance': 'one',
      'senderTag': 'ENEMY',
      'senderRole': 'master',
      'sessionId': 'host',
      'status': 'pending',
      'attack': 25,
      'natural': 13,
      'damage': 0,
      'choice': 'vc',
      'comparison': 'roll',
      'firstDefense': 15,
      'firstDefenseNatural': 6,
      'firstDefenseChoice': 'cm',
      'turnResourceSpends': [
        {
          'sheetTag': 'ENEMY',
          'resource': 'azione',
          'encounterId': id,
          'id': 'enemy-cost',
        },
      ],
    };
    s.onlineCombatRequests['check'] = request;
    expect(p.combatTurnResources(), {
      'actions': 1,
      'reactions': fast ? 0 : 1,
      'fast': fast ? 1 : 0,
    });
    await run(s, p, room, request);
    expect(shared['tokens'][0]['reactionUsed'], fast ? 1 : 0);
  } finally {
    s.realtimeService = null;
    await closeFixture(tester, p);
  }
}

void _asMaster(
  dynamic s,
  OculumPerformanceProbe p,
  _Transport room,
  _Packet attack,
) {
  room.authenticatedRole = 'master';
  s.modalitaMaster = true;
  s.masterInitiativePublished = true;
  s.realtimeUsers = <_Packet>[
    {
      'sessionId': 'guest',
      'role': 'player',
      'activeSheetTag': p.ownerTag(),
      'campaignId': s.activeCampaignId,
    },
  ];
  s.onlineCombatRequests.clear();
  s.onlineCombatRequests['check'] = _copy(attack);
  s.appliedOnlineCombatTurnResourceSpendIds.clear();
  s.pendingOnlineCombatTurnResourceSpends.clear();
}

void _deliver(OculumPerformanceProbe p, String event, _Packet packet) {
  p.receiveCombat(event, {..._copy(packet), 'sessionId': 'guest'});
}

void _refresh(
  dynamic s,
  OculumPerformanceProbe p,
  int revision, {
  String host = 'host',
  bool restored = false,
}) {
  s.realtimeUsers.first['sessionId'] = host;
  p.receiveInitiative({
    'sessionId': host,
    'senderRole': 'master',
    'authenticatedRole': 'master',
    'authenticatedUserId': 'original',
    'restoredSnapshot': restored,
    'revision': revision,
    'campaignId': s.activeCampaignId,
    'snapshot': {
      'encounters': [_copy(s.realtimeEncounterSnapshots.first)],
    },
  });
}

_Packet _defense(_Packet request) => {
  ...request,
  'senderRole': 'player',
  'senderTag': request['targetTag'],
  'status': 'resolved',
  'defense': 18,
  'defenseChoice': 'riflessi',
  'defenseNatural': 12,
  'defenseSubtraitTotal': 6,
  'outcome': 'reduced',
  'damageReceipt': {
    'shieldLost': 6,
    'oculumShieldLost': 0,
    'temporaryHpLost': 0,
    'hpLost': 0,
  },
  'damageDisplayImpact': {'shieldLost': 6, 'shieldBroken': true, 'hpLost': 0},
}..remove('turnResourceSpends');

void main() {
  testWidgets(
    'Traffic: snapshots retry unconfirmed messages, a new Master or restore may resync',
    (tester) async {
      await _fixture(tester, (s, p, room, request) async {
        request['attack'] = 21;
        final incoming = _defense(request);
        final outgoing = <String, dynamic>{
          ...request,
          'sourceTag': p.ownerTag(),
          'targetTag': 'ENEMY',
          'id': 'away',
        }..remove('turnResourceSpends');
        s.onlineCombatRequests['check'] = incoming;
        s.onlineCombatRequests['away'] = outgoing;
        void confirm(_Packet message, String phase) {
          p.receiveCombat('combat_ack', {
            ...message,
            'senderTag': 'ENEMY',
            'senderRole': 'master',
            'sessionId': s.realtimeUsers.first['sessionId'],
            'phase': phase,
          });
        }

        int sent(String event) => room.sent.where((e) => e.$1 == event).length;
        _refresh(s, p, 2);
        await tester.pump();
        expect(sent('combat_attack'), 1);
        expect(sent('combat_defense'), 1);
        confirm(incoming, 'defense');
        expect(incoming['defenseAcknowledged'], isTrue);
        _refresh(s, p, 3);
        await tester.pump();
        expect(sent('combat_attack'), 2);
        expect(sent('combat_defense'), 1);
        confirm(outgoing, 'attack');
        expect(outgoing['attackAcknowledged'], isTrue);
        for (int revision = 4; revision < 54; revision++) {
          _refresh(s, p, revision);
          await tester.pump();
        }
        expect(sent('combat_attack'), 2);
        expect(sent('combat_defense'), 1);
        // The new connection arrives during an in-flight routine refresh.
        _refresh(s, p, 54);
        _refresh(s, p, 1, host: 'returning');
        await tester.pump();
        expect(sent('combat_attack'), 3);
        expect(sent('combat_defense'), 2);
        _refresh(s, p, 2, host: 'returning');
        await tester.pump();
        expect(sent('combat_defense'), 2);
        // An ACK from the old session cannot stop the new recovery.
        await p.retryCombat();
        expect(sent('combat_defense'), 3);
        expect(sent('combat_attack'), 4);
        confirm(incoming, 'defense');
        confirm(outgoing, 'attack');
        await p.retryCombat();
        expect(sent('combat_defense'), 3);
        expect(sent('combat_attack'), 4);
        _refresh(s, p, 3, host: 'returning', restored: true);
        await tester.pump();
        expect(sent('combat_defense'), 4);
      });
    },
  );
  testWidgets(
    'Traffic: duplicate attack and snapshot during resolution never send an unfinished defense',
    (tester) async {
      await _fixture(tester, (s, p, room, request) async {
        s.currentHpController.text = '64';
        s.scudoOculumController.text = '0';
        s.scudoController.text = '6';
        s.hpTempController.text = '0';
        request.addAll({
          'attack': 21,
          'damage': 33,
          'difficulty': 'normale',
          'element': 'fisico',
          'level': 0,
          'grade': 0,
          'effects': [],
        });
        final duplicate = _copy(request);
        final resolving = p.resolveCombatDefense(
          request,
          'riflessi',
          18,
          natural: 12,
        );
        for (var i = 0; i < 10 && request['status'] == 'pending'; i++) {
          await Future<void>.value();
        }
        expect(request['status'], 'resolved');
        expect(request['damageReceipt'], isNull);
        p.receiveCombat('combat_attack', duplicate);
        _refresh(s, p, 2);
        await resolving;
        await tester.pump();
        final replies = room.sent
            .where((e) => e.$1 == 'combat_defense')
            .map((e) => e.$2)
            .toList();
        expect(replies, hasLength(1));
        expect(replies.single['damageReceipt'], isA<Map>());
        await p.retryCombat();
        final replay = room.sent.lastWhere((e) => e.$1 == 'combat_defense').$2;
        expect(replay['damageReceipt'], replies.single['damageReceipt']);
        expect(
          replay['damageDisplayImpact'],
          replies.single['damageDisplayImpact'],
        );
        expect(
          replay['runicReflectedDamage'],
          replies.single['runicReflectedDamage'],
        );
        expect(replay['turnResourceSpends'] ?? [], isEmpty);
      });
    },
  );
  for (final old in [false, true]) {
    testWidgets(
      'Traffic: complete shield receipt survives mixed versions, already resolved: $old',
      (tester) async {
        await _fixture(tester, (s, p, room, request) async {
          request['attack'] = 21;
          request['damage'] = 33;
          final reply = _defense(request);
          final incomplete = _copy(reply)
            ..remove('damageReceipt')
            ..remove('damageDisplayImpact');
          _asMaster(s, p, room, request);
          final local = s.onlineCombatRequests['check'] as _Packet;
          if (old) {
            local.addAll(incomplete);
            final stale = _copy(reply)..['defenseNatural'] = 15;
            _deliver(p, 'combat_defense', stale);
            expect(local['damageReceipt'], isNull);
          } else {
            _deliver(p, 'combat_defense', incomplete);
            expect(local['status'], 'pending');
            expect(room.sent.where((e) => e.$1 == 'combat_ack'), isEmpty);
          }
          _deliver(p, 'combat_defense', reply);
          expect(local['status'], 'resolved');
          expect(local['damageReceipt'], containsPair('shieldLost', 6));
          expect(local['damageReceipt'], containsPair('hpLost', 0));
          expect(
            local['damageDisplayImpact'],
            containsPair('shieldBroken', true),
          );
          final beat = FightBeat.read(local)!;
          expect(beat.wards.single.broken, isTrue);
          expect(beat.wards.single.amount, 6);
          expect(beat.hp, 0);
          final conflicting = _copy(reply);
          conflicting['damageReceipt']['hpLost'] = 99;
          _deliver(p, 'combat_defense', conflicting);
          _deliver(p, 'combat_defense', incomplete);
          expect(local['damageReceipt'], containsPair('hpLost', 0));
          expect(s.masterInitiativeActiveIndex, 0);
        });
      },
    );
  }

  for (final lost in [false, true]) {
    testWidgets(
      'Defender retry costs one reaction even if the direct receipt is lost: $lost',
      (tester) async {
        await _fixture(tester, (s, p, room, request) async {
          final attack = _copy(request);
          await p.requestDefenseRetry(request);
          await p.requestDefenseRetry(request);
          expect(request['defenseRetryApproved'], isTrue);
          expect(p.combatTurnResources(), {
            'actions': 1,
            'reactions': 0,
            'fast': 0,
          });
          final immediate = room.sent
              .singleWhere((e) => e.$1 == 'combat_help')
              .$2;
          expect(immediate['helpMode'], 'turn_resource');
          final cost = (immediate['turnResourceSpends'] as List).single;
          expect(cost['sheetTag'], p.ownerTag());
          expect(cost['resource'], 'reazione');
          expect(cost['id'], isNot('enemy-cost'));
          expect(cost['retryTurnKey'], isNotEmpty);
          expect(await p.utilitySpend('reazione'), isFalse);
          await p.resolveCombatDefense(request, 'cm', 28, natural: 17);
          final reply = room.sent
              .firstWhere((e) => e.$1 == 'combat_defense')
              .$2;
          await p.retryCombat();
          expect(
            room.sent.where((e) => e.$1 == 'combat_defense').length,
            greaterThanOrEqualTo(2),
          );
          for (final (_, packet) in room.sent.where(
            (e) => e.$1 == 'combat_defense',
          )) {
            expect(packet['turnResourceSpends'], [cost]);
          }
          _asMaster(s, p, room, attack);
          expect(s.masterInitiativeTokens.first['reactionUsed'], 0);
          if (!lost) {
            _deliver(p, 'combat_help', immediate);
            _deliver(p, 'combat_help', immediate);
            expect(s.masterInitiativeTokens.first['reactionUsed'], 1);
            expect(s.onlineCombatRequests['check']['status'], 'pending');
          }
          _deliver(p, 'combat_defense', reply);
          _deliver(p, 'combat_defense', reply);
          _deliver(p, 'combat_help', immediate);
          expect(s.onlineCombatRequests['check']['status'], 'resolved');
          expect(s.masterInitiativeTokens.first['reactionUsed'], 1);
          expect(s.masterInitiativeTokens.first['actionUsed'], isFalse);
          expect(s.masterInitiativeTokens[1]['actionUsed'], isTrue);
          expect(s.masterInitiativeActiveIndex, 0);
        });
      },
    );
  }
  testWidgets(
    'Disconnected guest cannot authorize another retry; a failed receipt replays only for this turn',
    (tester) async {
      await _fixture(tester, (s, p, room, request) async {
        s.realtimeAutoReconnectEnabled = true;
        room.connected = false;
        await p.requestDefenseRetry(request);
        expect(request['defenseRetryApproved'], isNot(true));
        expect(room.sent, isEmpty);
        room.connected = true;
        room.fail = true;
        await p.requestDefenseRetry(request);
        await tester.pump();
        expect(request['defenseRetryApproved'], true);
        final first = room.sent.single.$2;
        expect(s.pendingOnlineCombatTurnResourceSpends, hasLength(1));
        room.connected = false;
        await p.retryCombat();
        expect(room.sent, hasLength(1));
        room.connected = true;
        room.fail = false;
        await p.retryCombat();
        expect(room.sent, hasLength(2));
        expect(
          room.sent.last.$2['turnResourceSpends'].single['id'],
          first['turnResourceSpends'].single['id'],
        );
        await p.retryCombat();
        expect(room.sent, hasLength(2));
        expect(s.pendingOnlineCombatTurnResourceSpends, isEmpty);
        expect(p.combatTurnResources(), {
          'actions': 1,
          'reactions': 0,
          'fast': 0,
        });
      });
    },
  );
  testWidgets(
    'Late standalone receipt does not debit the defender on their next round',
    (tester) async {
      await _fixture(tester, (s, p, room, request) async {
        final attack = _copy(request);
        room.fail = true;
        await p.requestDefenseRetry(request);
        await tester.pump();
        final first = room.sent.single.$2;
        room.fail = false;
        s.realtimeVisibleInitiativeSnapshot['round'] = 2;
        await p.retryCombat();
        expect(room.sent, hasLength(1));
        expect(s.pendingOnlineCombatTurnResourceSpends, isEmpty);
        _asMaster(s, p, room, attack);
        s.masterInitiativeRound = 2;
        _deliver(p, 'combat_help', first);
        expect(s.masterInitiativeTokens.first['reactionUsed'], 0);
      });
    },
  );
  testWidgets(
    'Fast retry grants its bonus once with the regular reaction already spent',
    (tester) async {
      await _fixture(tester, (s, p, room, request) async {
        final attack = _copy(request);
        await p.requestDefenseRetry(request);
        expect(request['defenseRetryApproved'], isTrue);
        expect(p.combatTurnResources(), {
          'actions': 1,
          'reactions': 0,
          'fast': 0,
        });
        expect(p.takeReactionRollBonus(), greaterThan(0));
        expect(p.takeReactionRollBonus(), 0);
        final messages = room.sent.toList();
        expect(messages, hasLength(2));
        _asMaster(s, p, room, attack);
        for (final (event, packet) in messages) {
          _deliver(p, event, packet);
          _deliver(p, event, packet);
        }
        expect(s.masterInitiativeTokens.first['reactionFastUsed'], 1);
        expect(
          s.masterInitiativeTokens.first['pendingFastReactionRollBonus'],
          0,
        );
        expect(s.masterInitiativeTokens.first['actionUsed'], isFalse);
      }, fast: true);
    },
  );

  for (final missing in [0, 1, 2]) {
    testWidgets(
      'Fast-defense retry after lost receipt $missing cannot leave an extra bonus',
      (tester) async {
        await _fixture(tester, (s, p, room, request) async {
          final attack = _copy(request);
          s.fortuna = 0;
          s.slotMachineRollsEnabled = false;
          s.proponiFortunaDopoTiro = false;
          p.setSheetRollRandom(natural: Random(369), rescue: Random(370));
          await p.requestDefenseRetry(request);
          await p.defendCombat(request, 'cm');
          expect(request['status'], 'resolved');
          final payments = room.sent
              .where((e) => e.$1 == 'combat_help')
              .toList();
          expect(payments, hasLength(2));
          final reply = room.sent
              .firstWhere((e) => e.$1 == 'combat_defense')
              .$2;
          _asMaster(s, p, room, attack);
          final events = [
            payments.first,
            payments.last,
            ('combat_defense', reply),
          ];
          final receipts = reply['turnResourceSpends'] as List;
          expect(receipts, hasLength(2));
          expect(receipts, payments.last.$2['turnResourceSpends']);
          expect(
            receipts.first,
            payments.first.$2['turnResourceSpends'].single,
          );
          expect(receipts.last['resource'], 'fast_reaction_roll_bonus');
          // Deliver out of order and duplicate after a simulated network loss.
          for (final index in [1, 2, 0, 2, 1, 0]) {
            if (index == missing) continue;
            final (event, packet) = events[index];
            _deliver(p, event, packet);
          }
          expect(s.masterInitiativeTokens.first['reactionFastUsed'], 1);
          expect(
            s.masterInitiativeTokens.first['pendingFastReactionRollBonus'],
            0,
          );
          expect(s.masterInitiativeTokens.first['actionUsed'], isFalse);
        }, fast: true);
      },
    );
  }
  testWidgets(
    'The reroll of an off-turn reaction keeps a third participant’s timer paused',
    (tester) async {
      final (s, p) = await mountFight(tester);
      final room = _Transport()..authenticatedRole = 'master';
      try {
        s.activeCampaignId = 'synthetic';
        s.realtimeService = room;
        final roster = s.masterInitiativeTokens as List<_Packet>;
        final group = s.masterInitiativeGroups.first as _Packet;
        final id = s.selectedMasterInitiativeGroupId as String;
        group['fightInstanceId'] = 'one';
        group['fightStarted'] = true;
        group['published'] = true;
        s.masterInitiativePublished = true;
        for (final actor in roster) {
          actor['fightInstanceId'] = 'one';
          actor['status'] = 'ready';
        }
        roster.first.addAll({
          'reactionPoolRound': 1,
          'reactionPoolInitialized': true,
          'initialFastReactionExpired': true,
          'reactionUsed': 0,
          'reactionUsedRound': 1,
        });
        roster.last['status'] = 'active';
        s.masterInitiativeActiveIndex = 2;
        s.masterInitiativeRound = 1;
        p.recordCurrentEncounter();
        s.updateOculumHomeUi(() {
          s.paginaCorrente = 0;
          s.activeGameMod = '';
          s.temiOldSchool = false;
          s.nuovoDesignOculum = 'cattedrale';
          s.referenceSheetSection = 'general';
          s.datiCaricati = true;
        });
        await tester.pump();
        final open = find.byKey(ValueKey('eiva_open_$id')).first;
        await tester.ensureVisible(open);
        await tester.tap(open);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 410));
        s.datiCaricati = false;
        await tester.tap(find.byKey(const ValueKey('eiva_quick_toggle')));
        await tester.pump();
        await tester.pump(const Duration(seconds: 88));
        expect(s.masterInitiativeActiveIndex, 2);
        final request = <String, dynamic>{
          'id': 'interrupt',
          'encounterId': id,
          'scope': p.permissionScope,
          'sourceTag': 'ENEMY',
          'targetTag': p.ownerTag(),
          'status': 'pending',
          'sourceFightInstance': 'one',
          'targetFightInstance': 'one',
          'firstDefense': 5,
          'attack': 28,
          'turnResourceSpends': [
            {
              'sheetTag': 'ENEMY',
              'resource': 'reazione',
              'encounterId': id,
              'id': 'spent',
            },
          ],
        };
        s.onlineCombatRequests['interrupt'] = request;
        await tester.pump(const Duration(seconds: 4));
        expect(s.masterInitiativeActiveIndex, 2);
        await p.requestDefenseRetry(request);
        expect(request['defenseRetryApproved'], isTrue);
        await tester.pump(const Duration(seconds: 7));
        expect(s.masterInitiativeActiveIndex, 2);
        await p.resolveCombatDefense(request, 'cm', 35, natural: 17);
        expect(request['status'], 'resolved');
        final costs =
            room.sent
                    .firstWhere((e) => e.$1 == 'combat_defense')
                    .$2['turnResourceSpends']
                as List;
        expect(costs.single['sheetTag'], p.ownerTag());
        await tester.pump(const Duration(seconds: 5));
        expect(s.masterInitiativeActiveIndex, 0);
      } finally {
        s.realtimeService = null;
        await closeFixture(tester, p);
      }
    },
  );
  testWidgets('An earned free reaction pays instead of the ordinary reaction', (
    tester,
  ) async {
    await _fixture(tester, (s, p, room, request) async {
      final free = <String, dynamic>{
        ...request,
        'id': 'free',
        'status': 'resolved',
        'freeReaction': true,
      };
      s.onlineCombatRequests['free'] = free;
      await p.requestDefenseRetry(request);
      expect(request['defenseRetryApproved'], true);
      expect(free['reactionUsed'], true);
      expect(p.combatTurnResources(), {
        'actions': 1,
        'reactions': 1,
        'fast': 0,
      });
      expect(
        room.sent.single.$2['turnResourceSpends'].single['resource'],
        'free',
      );
    });
  });
}
