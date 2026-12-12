import 'dart:convert';

import 'package:flutter/material.dart' show SimpleDialogOption;
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

class _SupportTransport extends OculumRealtimeService {
  _SupportTransport()
    : super(
        roomId: 'stale-support',
        playerName: 'Hero',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      );

  @override
  bool get isConnected => true;

  @override
  String? authenticatedUserId = 'local-account';

  final sent = <(String, Map<String, dynamic>)>[];

  @override
  Future<bool> sendCombatEvent(
    String event,
    Map<String, dynamic> payload,
  ) async {
    sent.add((event, Map<String, dynamic>.from(payload)));
    return true;
  }

  @override
  Future<void> sendPawnEvent(
    String event,
    Map<String, dynamic> payload,
  ) async {}
}

Map<String, dynamic> _help(dynamic state, dynamic probe, String id) => {
  'id': id,
  'kind': 'help',
  'helpMode': 'effects',
  'scope': probe.permissionScope,
  'campaignId': state.activeCampaignId,
  'encounterId': 'encounter_1',
  'sessionId': 'enemy-session',
  'senderTag': 'ENEMY',
  'senderRole': 'player',
  'sourceTag': 'ENEMY',
  'sourceName': 'Helper',
  'sourceFightInstance': 'previous-fight',
  'targetTag': probe.ownerTag(),
  'targetName': 'Hero',
  'targetFightInstance': 'previous-fight',
  'helpBonus': 0,
  'effects': [
    OculumStructuredEffect(
      type: 'cura',
      resource: 'vita',
      valueExpression: '7',
      duration: '0',
      recipient: 'alleato',
    ).toJson(),
  ],
  'status': 'pending',
  'received': false,
};

void _connect(dynamic state, _SupportTransport transport) {
  state.realtimeService = transport;
  state.realtimeUsers = <Map<String, dynamic>>[
    {'sessionId': 'enemy-session', 'activeSheetTag': 'ENEMY', 'role': 'player'},
  ];
}

void main() {
  for (final scenario in ['closed', 'closed-legacy', 'unseen']) {
    testWidgets(
      'Fight restart rejects $scenario support before HP, log and turn mutation',
      (tester) async {
        final (state, probe) = await mountFight(tester);
        for (final token in state.masterInitiativeTokens as List) {
          token['fightInstanceId'] = 'previous-fight';
        }
        final packet = _help(state, probe, 'stale-$scenario');
        if (scenario == 'closed-legacy') {
          packet.remove('sourceFightInstance');
          packet.remove('targetFightInstance');
        }
        if (scenario != 'unseen') {
          state.onlineCombatRequests[packet['id']] = Map<String, dynamic>.from(
            packet,
          );
        }
        probe.startFight('encounter_1');
        final transport = _SupportTransport();
        _connect(state, transport);
        packet['scope'] = probe.permissionScope;
        // The helper has an available new-turn Action. A late old receipt must
        // not spend it before the stale help itself is rejected.
        final helper = (state.masterInitiativeTokens as List).singleWhere(
          (token) => token['sheetTag'] == 'ENEMY',
        );
        helper['actionUsed'] = false;
        state.masterInitiativeActiveIndex = state.masterInitiativeTokens
            .indexOf(helper);
        probe.recordCurrentEncounter();
        packet['turnResourceSpends'] = [
          {
            'id': 'old-action-$scenario',
            'sheetTag': 'ENEMY',
            'resource': 'azione',
            'amount': 1,
          },
        ];
        state.currentHpController.text = '${probe.maximumHp() - 10}';
        final hp = probe.currentHp();
        final logs = List<Object?>.from(state.logEventi as List);
        final encounter = jsonEncode(state.masterInitiativeGroups);
        final spent = Set<String>.from(
          state.appliedOnlineCombatTurnResourceSpendIds,
        );

        probe.receiveCombat('combat_help', packet);
        probe.receiveCombat('combat_help', packet);

        expect(probe.currentHp(), hp);
        expect(state.logEventi, logs);
        expect(jsonEncode(state.masterInitiativeGroups), encounter);
        expect(state.appliedOnlineCombatTurnResourceSpendIds, spent);
        if (scenario != 'unseen') {
          expect(state.onlineCombatRequests[packet['id']]['status'], 'closed');
          expect(
            state.onlineCombatRequests[packet['id']]['closedForFightRestart'],
            isTrue,
          );
        }
        state.realtimeService = null;
        await closeFixture(tester, probe);
      },
    );
  }

  testWidgets('current support still heals once with its matching Fight', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    for (final token in state.masterInitiativeTokens as List) {
      token['fightInstanceId'] = 'current-fight';
    }
    final transport = _SupportTransport();
    _connect(state, transport);
    final packet = _help(state, probe, 'current-help')
      ..['sourceFightInstance'] = 'current-fight'
      ..['targetFightInstance'] = 'current-fight';
    state.currentHpController.text = '${probe.maximumHp() - 10}';
    final hp = probe.currentHp();
    probe.receiveCombat('combat_help', packet);
    expect(probe.currentHp(), hp + 7);
    probe.receiveCombat('combat_help', packet);
    expect(probe.currentHp(), hp + 7);
    state.realtimeService = null;
    await closeFixture(tester, probe);
  });

  testWidgets('a legacy packet can be immutable during an active Fight', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    for (final token in state.masterInitiativeTokens as List) {
      token['fightInstanceId'] = 'active';
    }
    _connect(state, _SupportTransport());
    final packet = Map<String, dynamic>.unmodifiable(
      _help(state, probe, 'immutable-legacy')
        ..remove('sourceFightInstance')
        ..remove('targetFightInstance'),
    );
    state.currentHpController.text = '${probe.maximumHp() - 10}';
    final hp = probe.currentHp();
    probe.receiveCombat('combat_help', packet);
    probe.receiveCombat('combat_help', packet);
    expect(probe.currentHp(), hp + 7);
    expect(packet.containsKey('sourceFightInstance'), isFalse);
    final recorded = state.onlineCombatRequests[packet['id']];
    expect(recorded['sourceFightInstance'], 'active');
    expect(recorded['targetFightInstance'], 'active');
    state.realtimeService = null;
    await closeFixture(tester, probe);
  });

  testWidgets('a stale bonus cannot bypass restart via an unknown mode', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    probe.startFight('encounter_1');
    _connect(state, _SupportTransport());
    final packet = _help(state, probe, 'stale-bonus')
      ..['helpMode'] = 'bonus'
      ..['helpBonus'] = 7
      ..remove('effects');
    final sheet = state.schedePersonaggio[state.schedaCorrente];
    final before = sheet['combatHelpPending'];
    final logs = List<Object?>.from(state.logEventi as List);
    probe.receiveCombat('combat_help', packet);
    expect(sheet['combatHelpPending'], before);
    expect(state.onlineCombatRequests.containsKey(packet['id']), isFalse);
    expect(state.logEventi, logs);
    state.realtimeService = null;
    await closeFixture(tester, probe);
  });

  testWidgets('legacy support remains usable before a Fight is started', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    state.masterInitiativeGroups.first['fightStarted'] = false;
    final transport = _SupportTransport();
    _connect(state, transport);
    final packet = _help(state, probe, 'legacy-roleplay-help')
      ..remove('sourceFightInstance')
      ..remove('targetFightInstance');
    state.currentHpController.text = '${probe.maximumHp() - 10}';
    final hp = probe.currentHp();
    probe.receiveCombat('combat_help', packet);
    expect(probe.currentHp(), hp + 7);
    probe.receiveCombat('combat_help', packet);
    expect(probe.currentHp(), hp + 7);
    state.realtimeService = null;
    await closeFixture(tester, probe);
  });

  testWidgets('cancelled current support is not reopened', (tester) async {
    final (state, probe) = await mountFight(tester);
    final transport = _SupportTransport();
    _connect(state, transport);
    final packet = _help(state, probe, 'cancelled-help')
      ..remove('sourceFightInstance')
      ..remove('targetFightInstance');
    state.onlineCombatRequests[packet['id']] = {
      ...packet,
      'status': 'cancelled',
    };
    state.currentHpController.text = '${probe.maximumHp() - 10}';
    final hp = probe.currentHp();
    final logs = List<Object?>.from(state.logEventi as List);
    probe.receiveCombat('combat_help', packet);
    expect(probe.currentHp(), hp);
    expect(state.logEventi, logs);
    expect(state.onlineCombatRequests[packet['id']]['status'], 'cancelled');
    state.realtimeService = null;
    await closeFixture(tester, probe);
  });

  testWidgets(
    'a participant outside the Fight can still receive self support',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      state.masterInitiativeTokens.first['outsideFight'] = true;
      probe.recordCurrentEncounter();
      final transport = _SupportTransport();
      _connect(state, transport);
      state.realtimeUsers.add(<String, dynamic>{
        'sessionId': 'own-session',
        'activeSheetTag': probe.ownerTag(),
        'role': 'player',
      });
      final packet = _help(state, probe, 'self-help-outside-fight')
        ..remove('sourceFightInstance')
        ..remove('targetFightInstance')
        ..['sourceTag'] = probe.ownerTag()
        ..['senderTag'] = probe.ownerTag()
        ..['sessionId'] = 'own-session';
      state.currentHpController.text = '${probe.maximumHp() - 10}';
      final hp = probe.currentHp();
      probe.receiveCombat('combat_help', packet);
      expect(probe.currentHp(), hp + 7);
      probe.receiveCombat('combat_help', packet);
      expect(probe.currentHp(), hp + 7);
      state.realtimeService = null;
      await closeFixture(tester, probe);
    },
  );

  testWidgets('new structured support freezes both participant Fight epochs', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    for (final token in state.masterInitiativeTokens as List) {
      token['fightInstanceId'] = 'outbound-fight';
    }
    final transport = _SupportTransport();
    _connect(state, transport);
    state.activeStructuredEffects.add(<String, dynamic>{
      'type': 'pending_target',
      'source': 'Supporto personale',
      'effect': OculumStructuredEffect(
        type: 'cura',
        resource: 'vita',
        valueExpression: '7',
        duration: '0',
        recipient: 'alleato',
      ).toJson(),
    });
    await probe.deliverSupport(['ENEMY']);
    final packet = transport.sent
        .singleWhere((entry) => entry.$1 == 'combat_help')
        .$2;
    expect(packet['sourceFightInstance'], 'outbound-fight');
    expect(packet['targetFightInstance'], 'outbound-fight');
    state.realtimeService = null;
    await closeFixture(tester, probe);
  });

  testWidgets('new post-combat support skips retained Fight identities', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    for (final token in state.masterInitiativeTokens as List) {
      token['fightInstanceId'] = 'previous-fight';
    }
    state.masterInitiativeGroups.first['combatEnded'] = true;
    final transport = _SupportTransport();
    _connect(state, transport);
    state.activeStructuredEffects.add(<String, dynamic>{
      'type': 'pending_target',
      'source': 'Supporto personale',
      'effect': (_help(state, probe, 'template')['effects'] as List).single,
    });
    await probe.deliverSupport(['ENEMY']);
    final packet = transport.sent
        .singleWhere((entry) => entry.$1 == 'combat_help')
        .$2;
    expect(packet, isNot(contains('sourceFightInstance')));
    expect(packet, isNot(contains('targetFightInstance')));
    state.realtimeService = null;
    await closeFixture(tester, probe);
  });

  testWidgets('incoming post-combat support heals once with retained tokens', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    for (final token in state.masterInitiativeTokens as List) {
      token['fightInstanceId'] = 'previous-fight';
    }
    state.masterInitiativeGroups.first['combatEnded'] = true;
    final transport = _SupportTransport();
    _connect(state, transport);
    final packet = _help(state, probe, 'new-after-fight')
      ..remove('sourceFightInstance')
      ..remove('targetFightInstance');
    state.currentHpController.text = '${probe.maximumHp() - 10}';
    final hp = probe.currentHp();
    for (var delivery = 0; delivery < 2; delivery++) {
      probe.receiveCombat('combat_help', Map<String, dynamic>.from(packet));
      expect(probe.currentHp(), hp + 7);
    }
    state.realtimeService = null;
    await closeFixture(tester, probe);
  });

  testWidgets(
    'post-combat retry survives ended snapshots but stops on Fight restart',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      state.modalitaMaster = false;
      state.sonoCoMaster = false;
      state.isMasterHost = false;
      final transport = _SupportTransport();
      _connect(state, transport);
      state.realtimeUsers.add(<String, dynamic>{
        'sessionId': 'master',
        'role': 'master',
        'campaignId': state.activeCampaignId,
      });
      Map<String, dynamic> snapshot(bool ended) => {
        'campaignId': state.activeCampaignId,
        'encounterId': 'encounter_1',
        'fightInstanceId': ended ? 'previous-fight' : 'next-fight',
        'combatEnded': ended,
        'fightStarted': !ended,
        'round': 1,
        'tokens': [
          for (final token in state.masterInitiativeTokens as List)
            {
              ...Map<String, dynamic>.from(token as Map),
              'fightInstanceId': ended ? 'previous-fight' : 'next-fight',
            },
        ],
      };
      state.realtimeVisibleInitiativeSnapshot = snapshot(true);
      state.realtimeSelectedEncounterId = 'encounter_1';
      state.activeStructuredEffects.add(<String, dynamic>{
        'type': 'pending_target',
        'source': 'Supporto personale',
        'effect': (_help(state, probe, 'template')['effects'] as List).single,
      });
      await probe.deliverSupport(['ENEMY']);
      List<Map<String, dynamic>> deliveries() => transport.sent
          .where((entry) => entry.$1 == 'combat_help')
          .map((entry) => entry.$2)
          .toList();
      final initial = deliveries().single;
      expect(initial, isNot(contains('targetFightInstance')));
      Future<void> update(int revision, bool ended) async {
        probe.receiveInitiative({
          'senderRole': 'master',
          'sessionId': 'master',
          'revision': revision,
          'campaignId': state.activeCampaignId,
          'snapshot': {
            ...snapshot(ended),
            if (revision > 1) 'encounters': [snapshot(ended)],
          },
        });
        await tester.pump();
        await probe.retryCombat();
        await tester.pump();
      }

      // The first delivery was lost. Retrying on the same ended board must
      // not attach the finished Fight identity to the pending support.
      await update(1, true);
      await update(2, true);
      final retries = deliveries();
      expect(retries.length, greaterThan(1));
      for (final packet in retries.skip(1)) {
        expect(packet['id'], initial['id']);
        expect(packet, isNot(contains('sourceFightInstance')));
        expect(packet, isNot(contains('targetFightInstance')));
      }
      await update(3, false);
      expect(deliveries(), hasLength(retries.length));
      expect(state.onlineCombatRequests[initial['id']]['status'], 'closed');
      state.realtimeService = null;
      await closeFixture(tester, probe);
    },
  );

  testWidgets('Dust shared from Resources carries both Fight identities', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    state.masterInitiativeTokens[1]['side'] = 'party';
    for (final token in state.masterInitiativeTokens as List) {
      token['fightInstanceId'] = 'dust-fight';
    }
    probe.recordCurrentEncounter();
    final transport = _SupportTransport();
    _connect(state, transport);
    state.updateOculumHomeUi(() {
      state.activeGameMod = '';
      state.modalitaDesktop = true;
      state.tutorialCompletato = true;
      state.datiCaricati = true;
      state.paginaCorrente = 7;
      state.ascensionDustController.text = '2';
    });
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    final convert = find.text('Converti in EXP');
    await tester.ensureVisible(convert);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(convert);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('Espansione EXP · Provocatore'));
    await tester.pump();
    await tester.tap(find.text('Consuma 1 Dust'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final packet = transport.sent
        .singleWhere(
          (entry) =>
              entry.$1 == 'combat_help' && entry.$2['helpMode'] == 'effects',
        )
        .$2;
    expect(packet['sourceFightInstance'], 'dust-fight');
    expect(packet['targetFightInstance'], 'dust-fight');
    expect(packet['targetTag'], 'ENEMY');
    expect(packet['effects'].single['type'], 'esperienza_dust');
    expect(state.ascensionDustController.text, '1');
    state.realtimeService = null;
    await closeFixture(tester, probe);
  });

  testWidgets('Postea healer request identity separates two Fight epochs', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    for (final token in state.masterInitiativeTokens as List) {
      token['fightInstanceId'] = 'first-postea-fight';
    }
    final transport = _SupportTransport();
    _connect(state, transport);
    final healer = OculumPawnGuardian(
      id: 'preserved-healer-id',
      ownerTag: 'ENEMY',
      posteaType: 'healer',
      hp: 100,
    );
    state.pawnGuardians.add(healer);
    await probe.advancePawn(healer.id, 1);
    await probe.advancePawn(healer.id, 1);
    final first = transport.sent
        .where((entry) => entry.$1 == 'combat_help')
        .toList();
    expect(first, hasLength(1));
    expect(first.single.$2['targetFightInstance'], 'first-postea-fight');
    healer.finishPosteaFight('first-postea-fight', won: true);
    probe.startFight('encounter_1');
    await probe.advancePawn(healer.id, 1);
    await probe.advancePawn(healer.id, 1);
    final both = transport.sent
        .where((entry) => entry.$1 == 'combat_help')
        .toList();
    expect(both, hasLength(2));
    expect(both.last.$2['targetFightInstance'], isNot('first-postea-fight'));
    expect(both.last.$2['id'], isNot(first.single.$2['id']));
    await probe.retryCombat();
    expect(
      transport.sent.where((e) => e.$1 == 'combat_help').map((e) => e.$2),
      [first.single.$2, both.last.$2, both.last.$2],
    );
    expect(healer.id, 'preserved-healer-id');
    expect(healer.ownerTag, 'ENEMY');
    state.realtimeService = null;
    await closeFixture(tester, probe);
  });

  testWidgets('Postea retries pending help until an authenticated target ACK', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    for (final token in state.masterInitiativeTokens as List) {
      token['fightInstanceId'] = 'outbound-new';
    }
    final transport = _SupportTransport();
    _connect(state, transport);
    final healer = OculumPawnGuardian(
      id: 'early-healer',
      ownerTag: 'ENEMY',
      posteaType: 'healer',
      hp: 100,
    );
    state.pawnGuardians.add(healer);
    await probe.advancePawn(healer.id, 1);
    List<Map<String, dynamic>> deliveries() => transport.sent
        .where((entry) => entry.$1 == 'combat_help')
        .map((entry) => entry.$2)
        .toList();
    final initial = deliveries().single;
    final ack = {
      'id': initial['id'],
      'sourceTag': initial['sourceTag'],
      'targetTag': initial['targetTag'],
      'encounterId': initial['encounterId'],
      'scope': probe.permissionScope,
      'campaignId': state.activeCampaignId,
      'sessionId': 'enemy-session',
      'senderTag': 'ENEMY',
      'senderRole': 'player',
      'phase': 'help',
    };
    probe.receiveCombat('combat_ack', {...ack, 'sessionId': 'invalid'});
    await probe.retryCombat();
    expect(deliveries(), [initial, initial]);
    probe.receiveCombat('combat_ack', ack);
    await probe.retryCombat();
    expect(deliveries(), hasLength(2));
    state.realtimeService = null;
    await closeFixture(tester, probe);
  });

  for (final reason in ['session', 'account', 'ended', 'limit']) {
    testWidgets('Postea stops resending on $reason', (tester) async {
      final (state, probe) = await mountFight(tester);
      for (final token in state.masterInitiativeTokens as List) {
        token['fightInstanceId'] = 'outbound-new';
      }
      final transport = _SupportTransport();
      _connect(state, transport);
      final healer = OculumPawnGuardian(
        id: 'keep-local',
        ownerTag: 'ENEMY',
        posteaType: 'healer',
        hp: 100,
      );
      state.pawnGuardians.add(healer);
      await probe.advancePawn(healer.id, 1);
      final other = _SupportTransport();
      if (reason == 'session') _connect(state, other);
      if (reason == 'account') transport.authenticatedUserId = 'other';
      if (reason == 'ended') {
        state.masterInitiativeGroups.first['combatEnded'] = true;
      }
      for (var i = 0; i < 8; i++) {
        await probe.retryCombat();
      }
      expect(other.sent.where((e) => e.$1 == 'combat_help'), isEmpty);
      expect(
        transport.sent.where((e) => e.$1 == 'combat_help'),
        hasLength(reason == 'limit' ? 7 : 1),
      );
      state.realtimeService = null;
      await closeFixture(tester, probe);
    });
  }

  for (final reason in ['ended', 'missing', 'ended-source-only']) {
    testWidgets(
      'Postea stamped support requires an active target Fight ($reason)',
      (tester) async {
        final (state, probe) = await mountFight(tester);
        if (reason != 'missing') {
          for (final token in state.masterInitiativeTokens as List) {
            token['fightInstanceId'] = 'previous-fight';
          }
          state.masterInitiativeGroups.first['combatEnded'] = true;
        }
        final transport = _SupportTransport();
        _connect(state, transport);
        state.currentHpController.text = '${probe.maximumHp() - 10}';
        final hp = probe.currentHp();
        final packet = _help(state, probe, 'postea_heal:late:1');
        if (reason == 'ended-source-only') {
          packet.remove('targetFightInstance');
        }
        probe.receiveCombat('combat_help', packet);
        expect(probe.currentHp(), hp);
        expect(transport.sent.where((e) => e.$1 == 'combat_ack'), isEmpty);
        state.realtimeService = null;
        await closeFixture(tester, probe);
      },
    );
  }

  for (final firstSnapshot in [false, true]) {
    testWidgets(
      'Postea retry after initiative heals once (first: $firstSnapshot)',
      (tester) async {
        final (state, probe) = await mountFight(tester);
        state.modalitaMaster = false;
        state.sonoCoMaster = false;
        state.isMasterHost = false;
        final transport = _SupportTransport();
        _connect(state, transport);
        state.realtimeUsers.add(<String, dynamic>{
          'sessionId': 'master',
          'role': 'master',
          'campaignId': state.activeCampaignId,
        });
        Map<String, dynamic> snapshot(String epoch) => {
          'campaignId': state.activeCampaignId,
          'encounterId': 'encounter_1',
          'fightStarted': true,
          'round': 1,
          'tokens': [
            for (final token in state.masterInitiativeTokens as List)
              {
                ...Map<String, dynamic>.from(token as Map),
                'fightInstanceId': epoch,
              },
          ],
        };
        if (!firstSnapshot) {
          state.realtimeVisibleInitiativeSnapshot = snapshot('old');
          state.realtimeSelectedEncounterId = 'encounter_1';
        }
        final packet =
            _help(state, probe, 'postea_heal:early:encounter_1:1:new')
              ..['sourceFightInstance'] = 'new'
              ..['targetFightInstance'] = 'new';
        state.currentHpController.text = '${probe.maximumHp() - 10}';
        final hp = probe.currentHp();
        probe.receiveCombat('combat_help', packet);
        expect(probe.currentHp(), hp);
        expect(transport.sent.where((e) => e.$1 == 'combat_ack'), isEmpty);
        probe.receiveInitiative({
          'senderRole': 'master',
          'sessionId': 'master',
          'revision': 1,
          'campaignId': state.activeCampaignId,
          'snapshot': snapshot('new'),
        });
        await tester.pump();
        probe.receiveCombat('combat_help', packet);
        probe.receiveCombat('combat_help', packet);
        expect(probe.currentHp(), hp + 7);
        expect(transport.sent.where((e) => e.$1 == 'combat_ack'), hasLength(2));
        state.realtimeService = null;
        await closeFixture(tester, probe);
      },
    );
  }

  testWidgets(
    'Medicina mantiene lo stesso naturale e la stessa azione al reinvio',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      final transport = _SupportTransport();
      state.modalitaMaster = false;
      state.isMasterHost = false;
      state.sonoCoMaster = false;
      state.realtimeSelectedEncounterId = 'encounter_1';
      final remote = probe.snapshot()
        ..['id'] = 'ENEMY'
        ..['sheetTag'] = 'ENEMY'
        ..['realtimeSharedSheet'] = true
        ..['planarRuntime'] = <String, dynamic>{
          'parasiteInfestation': {'sourceTag': 'PAR', 'reflexes': 10},
        };
      state.schedePersonaggio.add(remote);
      probe.ensureSheetTags();
      final targetTag = state.schedePersonaggio.last['sheetTag'];
      state.masterInitiativeTokens[1]['id'] = targetTag;
      state.masterInitiativeTokens[1]['sheetTag'] = targetTag;
      _connect(state, transport);
      state.realtimeUsers.first['activeSheetTag'] = targetTag;
      state.realtimeVisibleInitiativeSnapshot = <String, dynamic>{
        'encounterId': 'encounter_1',
        'campaignId': state.activeCampaignId,
        'fightStarted': true,
        'round': 1,
        'activeIndex': 0,
        'tokens': [
          for (final token in state.masterInitiativeTokens as List)
            {
              ...Map<String, dynamic>.from(token as Map),
              'fightInstanceId': 'm1',
              'side': 'party',
              'actionUsed': false,
            },
        ],
      };
      final opened = probe.openCombatActionPanel(
        OculumCombatAbilityRole.support,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final medicine = find.text('Medicina · cura infestazione');
      await tester.ensureVisible(medicine);
      await tester.tap(medicine);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await opened;
      await tester.tap(find.byType(SimpleDialogOption).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      List<Map<String, dynamic>> sent() => transport.sent
          .where((e) => e.$1 == 'combat_help' && e.$2['helpMode'] == 'effects')
          .map((e) => e.$2)
          .toList();
      final initial = sent().single;
      expect(initial['targetTag'], targetTag);
      expect(initial['sourceTag'], probe.ownerTag());
      expect(initial['sourceFightInstance'], 'm1');
      expect(initial['targetFightInstance'], 'm1');
      expect(initial['effects'].single['target'], 'parasite_medicine');
      expect(initial['turnResourceSpends'], hasLength(1));
      await probe.retryCombat();
      expect(sent(), [initial, initial]);
      state.realtimeService = null;
      await closeFixture(tester, probe);
    },
  );

  testWidgets('Medicina viene applicata una sola volta dopo lo snapshot', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    final transport = _SupportTransport();
    _connect(state, transport);
    final snapshot = probe.snapshot()
      ..['planarRuntime'] = <String, dynamic>{
        'parasiteInfestation': {'sourceTag': 'PAR', 'reflexes': 10},
      };
    state.schedePersonaggio[0] = snapshot;
    probe.load(snapshot);
    final packet = _help(state, probe, 'parasite_medicine:1')
      ..['sourceFightInstance'] = 'm1'
      ..['targetFightInstance'] = 'm1'
      ..['effects'] = [
        OculumStructuredEffect(
          type: 'planar',
          target: 'parasite_medicine',
          duration: '1',
          valueExpression: '20',
          recipient: 'se_stesso',
        ).toJson(),
      ];
    probe.receiveCombat('combat_help', packet);
    expect(probe.snapshot()['planarRuntime']['parasiteInfestation'], isNotNull);
    for (final token in state.masterInitiativeTokens as List) {
      token['fightInstanceId'] = 'm1';
    }
    probe.receiveCombat('combat_help', packet);
    probe.receiveCombat('combat_help', packet);
    expect(probe.snapshot()['planarRuntime']['parasiteInfestation'], isNull);
    expect(transport.sent.where((e) => e.$1 == 'combat_ack'), hasLength(2));
    expect(
      (state.logEventi as List).where(
        (e) => e.toString().contains('[MEDICINA] Naturale 20'),
      ),
      hasLength(1),
    );
    state.realtimeService = null;
    await closeFixture(tester, probe);
  });
}
