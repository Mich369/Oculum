import 'package:oculum/main.dart';
import 'package:oculum/fight/stage.dart';
import 'package:oculum/services/oculum_auth_service.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'oculum_eiva_integration_test.dart' show openEivaForTest;
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

class _Host extends OculumRealtimeService {
  _Host()
    : super(
        roomId: 'eiva-sim',
        playerName: 'Master',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = 'master';
  }
  @override
  bool get isConnected => true;

  @override
  Future<void> sendInitiativeSnapshot({
    required Map<String, dynamic> snapshot,
    required String campaignId,
    required String campaignName,
    required bool closed,
  }) async {}
}

Finder _find(String id) => find.byKey(ValueKey('eiva_$id'));
String _digits(WidgetTester tester) =>
    tester.widget<Text>(_find('quick_time')).data!;
Future<void> _frame(WidgetTester tester, [int ms = 0]) async {
  if (ms > 0) await tester.pump(Duration(milliseconds: ms));
  await tester.pump();
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, String id) async {
  await tester.tap(_find(id));
  await _frame(tester);
}

void main() {
  Map<String, dynamic> token(String id, String fight, {bool active = false}) =>
      <String, dynamic>{
        'sheetTag': id,
        'id': id,
        'name': id,
        'status': active ? 'active' : 'ready',
        'side': active ? 'party' : 'enemy',
        'fightInstanceId': fight,
        'actionUsed': false,
        'actionTurnRound': 0,
      };
  Map<String, dynamic> makeOther(dynamic s) {
    final groups = s.masterInitiativeGroups as List<Map<String, dynamic>>;
    final other = groups[1];
    other.addAll(<String, dynamic>{
      'name': 'Scontro compagno',
      'published': true,
      'fightStarted': true,
      'combatEnded': false,
      'fightInstanceId': 'other-instance',
      'activeIndex': 0,
      'round': 0,
      'passRevision': 9,
      'tokens': <Map<String, dynamic>>[
        token('GUEST-B', 'other-instance', active: true),
        token('GUARD-B', 'other-instance'),
      ],
    });
    return other;
  }

  Map<String, dynamic> eventFor(
    OculumPerformanceProbe p,
    Map group,
    String who, {
    String? guard,
    String? actorFight,
  }) {
    final instance = actorFight ?? group['fightInstanceId'];
    return <String, dynamic>{
      'helpMode': 'eiva_turn_v1',
      'kind': 'help',
      'id': 'eiva-turn:test',
      'senderTag': who,
      'sourceTag': who,
      'targetTag': who,
      'sessionId': 'guest-b-session',
      'senderRole': 'player',
      'encounterId': group['id'],
      'scope': p.permissionScope,
      'campaignId': p.permissionCampaignId,
      'sourceFightInstance': instance,
      'targetFightInstance': instance,
      if (guard == null) ...{
        'intent': 'pass',
        'round': group['round'],
        'activeIndex': group['activeIndex'],
        'passRevision': group['passRevision'] ?? 0,
      } else ...{
        'intent': 'guard',
        'guard': guard,
      },
    };
  }

  Future<
    (
      dynamic,
      OculumPerformanceProbe,
      Map<String, dynamic>,
      Map<String, dynamic>,
    )
  >
  host(WidgetTester tester) async {
    final (s, p) = await mountFight(tester);
    s.activeCampaignId = 'fake';
    s.realtimeService = _Host();
    s.masterInitiativePublished = true;
    final g = s.masterInitiativeGroups.first as Map<String, dynamic>;
    g['fightInstanceId'] = 'one';
    for (final t in s.masterInitiativeTokens) {
      t['fightInstanceId'] = 'one';
    }
    s.realtimeUsers = <Map<String, dynamic>>[
      {
        'role': 'player',
        'activeSheetTag': 'GUEST-B',
        'sessionId': 'guest-b-session',
      },
    ];
    p.recordCurrentEncounter();
    final other = makeOther(s);
    return (s, p, g, other);
  }

  Future<void> clean(
    WidgetTester tester,
    dynamic s,
    OculumPerformanceProbe p,
  ) async {
    s.realtimeService = null;
    await closeFixture(tester, p);
  }

  testWidgets('Passa da un altro Fight pubblicato avanza una sola volta', (
    tester,
  ) async {
    final (s, p, g, other) = await host(tester);
    try {
      final pub = p.publicEncounter(other);
      expect(pub['passVersion'], 1);
      expect(other['published'], true);
      final req = eventFor(p, other, 'GUEST-B');
      p.receiveCombat('combat_help', req);
      p.receiveCombat('combat_help', req);
      await _frame(tester);

      expect(s.selectedMasterInitiativeGroupId, g['id']);
      expect(s.masterInitiativeActiveIndex, 0);
      expect(other['activeIndex'], 1);
      expect(other['tokens'][0]['eivaPassGuard'], 'other-instance:0:9');
    } finally {
      await clean(tester, s, p);
    }
  });
  testWidgets('Passa a scontro selezionato con replay avanza una sola volta', (
    tester,
  ) async {
    final (s, p, _, other) = await host(tester);
    try {
      p.selectEncounter(other['id']);
      final req = eventFor(p, other, 'GUEST-B');
      p.receiveCombat('combat_help', req);
      p.receiveCombat('combat_help', req);
      await _frame(tester);

      expect(s.masterInitiativeActiveIndex, 1);
      expect(
        s.masterInitiativeTokens.first['eivaPassGuard'],
        'other-instance:0:9',
      );
    } finally {
      await clean(tester, s, p);
    }
  });
  testWidgets('Conferma della parata di un altro Fight pubblicato', (
    tester,
  ) async {
    final (s, p, g, other) = await host(tester);
    try {
      const mark = 'other-instance:0:9';
      other['tokens'][0]['eivaPassGuard'] = mark;
      other['activeIndex'] = 1;
      final req = eventFor(p, other, 'GUEST-B', guard: mark);
      p.receiveCombat('combat_help', req);
      await _frame(tester);

      expect(s.selectedMasterInitiativeGroupId, g['id']);
      expect(other['tokens'][0]['eivaPassGuard'], isNull);
    } finally {
      await clean(tester, s, p);
    }
  });
  testWidgets(
    'Scontro privato, sessione scaduta o mittente errato non passano',
    (tester) async {
      final (s, p, g, other) = await host(tester);
      try {
        final req = eventFor(p, other, 'GUEST-B');
        for (final key in [
          'senderRole',
          'sessionId',
          'sourceTag',
          'encounterId',
          'scope',
          'sourceFightInstance',
          'campaignId',
        ]) {
          p.receiveCombat('combat_help', {...req, key: 'stale'});
        }
        other['published'] = false;
        p.receiveCombat('combat_help', req);
        expect(other['activeIndex'], 0);
        expect(s.selectedMasterInitiativeGroupId, g['id']);
      } finally {
        await clean(tester, s, p);
      }
    },
  );
  testWidgets(
    'Unione reale, Rapida mantiene le istanze e scade anche per un nuovo arrivato',
    (tester) async {
      final (s, p, _, id, g, t, _) = await openEivaForTest(tester, false);
      s.datiCaricati = false;
      try {
        final other = makeOther(s);
        final merge = p.mergeEncountersForTest(id);
        await _frame(tester, 350);
        await tester.tap(find.text('Scontro compagno'));
        await _frame(tester);
        await tester.tap(find.text('Unisci'));
        await _frame(tester, 410);
        await merge;
        expect(g['mergedEncounterIds'], contains(other['id']));
        final idx = t.indexWhere((e) => e['id'] == 'GUEST-B');
        expect(idx, greaterThan(0));
        expect(t[idx]['fightInstanceId'], 'other-instance');
        p.activateInitiative(idx);
        await _frame(tester, 100);
        expect(p.canUseInitiativeAction(idx), isTrue);
        await _tap(tester, 'quick_toggle');
        await _frame(tester, 90000);

        expect(s.masterInitiativeActiveIndex, idx + 1);
        expect(t[idx]['eivaPassGuard'], startsWith('other-instance:'));
      } finally {
        await clean(tester, s, p);
      }
    },
  );
  testWidgets('Dopo unione il PG controllato può passare', (tester) async {
    final (s, p, _, _, _, _, g) = await openEivaForTest(tester, true);
    s.datiCaricati = false;
    try {
      g['passVersion'] = 1;
      g['passRevision'] = 3;
      g['mergedEncounterIds'] = ['secondary'];
      g['tokens'][0]['fightInstanceId'] = 'secondary-instance';
      s.notifyActiveSheetSummaryChanged();
      await _frame(tester);

      expect(_find('pass'), findsOneWidget);
    } finally {
      await clean(tester, s, p);
    }
  });
  for (final who in [
    'owner',
    'third-person',
    'different-fight',
    'stale-instance',
  ]) {
    testWidgets('Reazione veloce su altro bersaglio o istanza · $who', (
      tester,
    ) async {
      final (s, p, owner, id, _, t, _) = await openEivaForTest(tester, false);
      s.datiCaricati = false;
      try {
        await _tap(tester, 'quick_toggle');
        await _frame(tester, 89000);
        const source = 'ENEMY';
        final third = who == 'third-person';
        final stale = who == 'stale-instance';
        final req = <String, dynamic>{
          'id': 'interrupt',
          'encounterId': who == 'different-fight' ? 'unrelated' : id,
          'scope': p.permissionScope,
          'sourceTag': source,
          'targetTag': third ? 'PARTNER' : owner,
          'status': 'pending',
          'kind': 'attack',
          'sourceFightInstance': stale ? 'old' : 'active-1',
          'targetFightInstance': 'active-1',
          'turnResourceSpends': [
            {
              'sheetTag': source,
              'resource': 'reazione',
              'activityResource': 'reazione_veloce',
            },
          ],
        };
        s.onlineCombatRequests['interrupt'] = req;
        s.notifyActiveSheetSummaryChanged();
        await _frame(tester, 3000);
        final expected = third || who == 'owner';

        expect(s.masterInitiativeActiveIndex, expected ? 0 : 1);
        expect(t.first['eivaPassGuard'] == null, expected);
      } finally {
        await clean(tester, s, p);
      }
    });
  }
  testWidgets(
    'Il Master sta preparando una bozza privata, passa il PG dello scontro pubblicato',
    (tester) async {
      final (s, p, g, other) = await host(tester);
      try {
        g['masterOnlyDraft'] = true;
        s.masterInitiativePublished = false;
        p.recordCurrentEncounter();
        final req = eventFor(p, other, 'GUEST-B');
        p.receiveCombat('combat_help', req);
        await _frame(tester);

        expect(s.selectedMasterInitiativeGroupId, g['id']);
        expect(s.masterInitiativePublished, false);
        expect(g['masterOnlyDraft'], true);
        expect(other['activeIndex'], 1);
        expect(other['tokens'][0]['eivaPassGuard'], 'other-instance:0:9');
      } finally {
        await clean(tester, s, p);
      }
    },
  );
  testWidgets(
    'Una bozza privata non accetta un Passa con flag di pubblicazione obsoleto',
    (tester) async {
      final (s, p, g, other) = await host(tester);
      try {
        other['masterOnlyDraft'] = true;
        p.receiveCombat('combat_help', eventFor(p, other, 'GUEST-B'));
        await _frame(tester);
        expect(s.selectedMasterInitiativeGroupId, g['id']);
        expect(other['activeIndex'], 0);
        expect(other['tokens'][0]['eivaPassGuard'], isNull);
      } finally {
        await clean(tester, s, p);
      }
    },
  );
  for (final who in ['account', 'connection', 'room', 'campaign']) {
    testWidgets('Annulla la conferma del PG dopo il cambio · $who', (
      tester,
    ) async {
      final auth = OculumAuthService.instance.stateNotifier;
      final previous = auth.value;
      addTearDown(() => auth.value = previous);
      final (s, p, _, _, _, _, g) = await openEivaForTest(tester, true);
      s.datiCaricati = false;
      try {
        final service = s.realtimeService;
        g['passVersion'] = 1;
        g['passRevision'] = 5;
        s.notifyActiveSheetSummaryChanged();
        await _frame(tester);
        await _tap(tester, 'pass');
        await _frame(tester, 360);
        expect(_find('pass_confirm'), findsOneWidget);
        switch (who) {
          case 'account':
            auth.value = const OculumAuthState(
              isAuthenticated: true,
              isGuest: false,
              isLoading: false,
              userId: 'guest-ps',
              provider: 'email',
              isOffline: true,
            );
          case 'connection':
            s.realtimeService = null;
          case 'room':
            s.realtimeService = _Host();
          case 'campaign':
            s.activeCampaignId = 'another-test-room';
        }
        s.notifyActiveSheetSummaryChanged();
        await _frame(tester, 400);
        await _frame(tester, 400);

        expect(_find('pass_confirm'), findsNothing);
        expect(find.byType(EivaStage), findsNothing);
        expect(service.turnPackets, isEmpty);
        expect(g['activeIndex'], 0);
      } finally {
        await clean(tester, s, p);
      }
    });
  }
  testWidgets(
    'Dopo unione, il Master riceve una volta sola Passa e la conferma di prima parata',
    (tester) async {
      final (s, p, g, other) = await host(tester);
      try {
        g['mergedEncounterIds'] = [other['id']];
        g['eyeMemoryMergedFightIds'] = ['one', 'other-instance'];
        final idx = s.masterInitiativeTokens.length as int;
        s.masterInitiativeTokens.addAll(other['tokens']);
        p.activateInitiative(idx);
        p.recordCurrentEncounter();
        expect(p.canUseInitiativeAction(idx), isTrue);
        final req = eventFor(p, g, 'GUEST-B', actorFight: 'other-instance')
          ..['encounterFightInstance'] = 'one';
        p.receiveCombat('combat_help', {
          ...req,
          'encounterFightInstance': 'expired',
        });
        p.receiveCombat('combat_help', {
          ...req,
          'sourceFightInstance': 'one',
          'targetFightInstance': 'one',
        });
        expect(s.masterInitiativeActiveIndex, idx);
        p.receiveCombat('combat_help', req);
        p.receiveCombat('combat_help', req);
        await _frame(tester);
        final guard = s.masterInitiativeTokens[idx]['eivaPassGuard'];

        expect(s.masterInitiativeActiveIndex, idx + 1);
        expect(guard, startsWith('other-instance:'));
        final ack = eventFor(
          p,
          g,
          'GUEST-B',
          actorFight: 'other-instance',
          guard: guard,
        )..['encounterFightInstance'] = 'one';
        p.receiveCombat('combat_help', {
          ...ack,
          'encounterFightInstance': 'stale',
        });
        p.receiveCombat('combat_help', {
          ...ack,
          'guard': 'other-instance:10:45',
        });
        expect(s.masterInitiativeTokens[idx]['eivaPassGuard'], guard);
        p.receiveCombat('combat_help', ack);
        p.receiveCombat('combat_help', ack);
        expect(s.masterInitiativeTokens[idx]['eivaPassGuard'], isNull);
      } finally {
        await clean(tester, s, p);
      }
    },
  );
  testWidgets(
    'Ospite da uno scontro unito, identificativi di origine e destinazione',
    (tester) async {
      final (s, p, _, _, _, _, g) = await openEivaForTest(tester, true);
      s.datiCaricati = false;
      try {
        final room = s.realtimeService;
        g['passVersion'] = 1;
        g['passRevision'] = 3;
        g['mergedEncounterIds'] = ['secondary'];
        g['tokens'][0]['fightInstanceId'] = 'secondary-instance';
        s.notifyActiveSheetSummaryChanged();
        await _frame(tester);
        expect(_find('pass'), findsOneWidget);
        await _tap(tester, 'pass');
        await _frame(tester, 360);
        await _tap(tester, 'pass_confirm');
        await _frame(tester, 360);
        final sent = room.turnPackets as List<Map<String, dynamic>>;
        expect(sent, hasLength(1));
        expect(sent.first['sourceFightInstance'], 'secondary-instance');
        expect(sent.first['targetFightInstance'], 'secondary-instance');
        expect(sent.first['encounterFightInstance'], 'active-1');
        expect(g['activeIndex'], 0);
      } finally {
        await clean(tester, s, p);
      }
    },
  );
  testWidgets('Una pedina vecchia in scontro senza unioni non passa', (
    tester,
  ) async {
    final (s, p, _, _, _, _, g) = await openEivaForTest(tester, true);
    s.datiCaricati = false;
    try {
      g['passVersion'] = 1;
      g['passRevision'] = 3;
      g['tokens'][0]['fightInstanceId'] = 'secondary-instance';
      s.notifyActiveSheetSummaryChanged();
      await _frame(tester);
      expect(_find('pass'), findsNothing);
    } finally {
      await clean(tester, s, p);
    }
  });
  testWidgets(
    'Timer e schermata di A durante il passaggio, la parata e il replay di B',
    (tester) async {
      final (s, p, g, other) = await host(tester);
      try {
        s.updateOculumHomeUi(() {
          s.paginaCorrente = 0;
          s.activeGameMod = '';
          s.temiOldSchool = false;
          s.nuovoDesignOculum = 'cattedrale';
          s.referenceSheetSection = 'general';
          s.datiCaricati = true;
        });
        s.notifyActiveSheetSummaryChanged();
        await _frame(tester);
        final launch = _find("open_${g['id']}").first;
        expect(launch, findsOneWidget);
        await tester.ensureVisible(launch);
        await tester.tap(launch);
        await _frame(tester);
        await _frame(tester, 430);
        s.datiCaricati = false;
        expect(find.byType(EivaStage), findsOneWidget);
        await _tap(tester, 'quick_toggle');
        await _frame(tester, 25000);
        expect(_digits(tester), '1:05');
        final req = eventFor(p, other, 'GUEST-B');
        p.receiveCombat('combat_help', req);
        p.receiveCombat('combat_help', req);
        p.receiveCombat(
          'combat_help',
          eventFor(p, other, 'GUEST-B', guard: 'other-instance:0:9'),
        );
        await _frame(tester, 1000);

        expect(find.byType(EivaStage), findsOneWidget);
        expect(_digits(tester), '1:04');
        expect(s.selectedMasterInitiativeGroupId, g['id']);
        expect(s.masterInitiativeActiveIndex, 0);
        expect(other['activeIndex'], 1);
        expect(other['tokens'][0]['eivaPassGuard'], isNull);
        await _frame(tester, 64000);
        expect(s.masterInitiativeActiveIndex, 1);
        expect(
          s.masterInitiativeTokens.first['eivaPassGuard'],
          startsWith('one:'),
        );
        expect(other['activeIndex'], 1);
      } finally {
        await clean(tester, s, p);
      }
    },
  );
  for (final who in [
    'reazione',
    'reazione_veloce',
    'azione',
    'alreadyFinished',
  ]) {
    testWidgets('Pausa, ripresa e scadenza con azione su terzi · $who', (
      tester,
    ) async {
      final (s, p, _, id, _, t, _) = await openEivaForTest(tester, false);
      s.datiCaricati = false;
      try {
        await _tap(tester, 'quick_toggle');
        await _frame(tester, 89000);
        const source = 'ENEMY';
        final req = <String, dynamic>{
          'id': 'interrupt',
          'encounterId': id,
          'scope': p.permissionScope,
          'sourceTag': source,
          'targetTag': 'PARTNER',
          'status': 'pending',
          'kind': 'attack',
          'sourceFightInstance': 'active-1',
          'targetFightInstance': 'active-1',
          'activityResource': who == 'alreadyFinished' ? 'reazione' : who,
          'activityComplete': who == 'alreadyFinished',
        };
        s.onlineCombatRequests['interrupt'] = req;
        s.notifyActiveSheetSummaryChanged();
        await _frame(tester, 3000);
        final expected = who.startsWith('reazione');
        expect(s.masterInitiativeActiveIndex, expected ? 0 : 1);
        expect(t.first['eivaPassGuard'] == null, expected);
        if (expected) {
          expect(_digits(tester), '0:01');
          expect(_find('pass'), findsNothing);
          req['status'] = 'resolved';
          s.notifyActiveSheetSummaryChanged();
          await _frame(tester, 1000);
          expect(s.masterInitiativeActiveIndex, 0);
          expect(_find('pass'), findsOneWidget);
          await _frame(tester, 999);
          expect(s.masterInitiativeActiveIndex, 0);
          await _frame(tester, 1);
          expect(s.masterInitiativeActiveIndex, 1);
          expect(t.first['eivaPassGuard'], isNotNull);
        }
      } finally {
        await clean(tester, s, p);
      }
    });
  }
  testWidgets(
    'Una pedina da scontro mai avviato ottiene la prima parata visibile',
    (tester) async {
      final (s, p, _, id, g, t, _) = await openEivaForTest(tester, false);
      s.datiCaricati = false;
      try {
        final other = makeOther(s);
        other['fightStarted'] = false;
        other['published'] = false;
        other.remove('fightInstanceId');
        for (final token in other['tokens']) {
          token.remove('fightInstanceId');
        }
        final merge = p.mergeEncountersForTest(id);
        await _frame(tester, 350);
        await tester.tap(find.text('Scontro compagno'));
        await _frame(tester);
        await tester.tap(find.text('Unisci'));
        await _frame(tester, 410);
        await merge;
        expect(g['mergedEncounterIds'], contains(other['id']));
        final idx = t.indexWhere((e) => e['id'] == 'GUEST-B');
        expect(idx, greaterThan(0));
        p.activateInitiative(idx);
        await _frame(tester, 100);
        expect(p.canUseInitiativeAction(idx), isTrue);
        await _tap(tester, 'quick_toggle');
        await _frame(tester, 90000);
        p.recordCurrentEncounter();
        final pub = p.publicEncounter(g);
        final sharedToken = pub['tokens'][idx];
        expect(s.masterInitiativeActiveIndex, idx + 1);
        expect(t[idx]['eivaPassGuard'], startsWith('active-1:'));
        expect(sharedToken['eivaPassGuard'], t[idx]['eivaPassGuard']);
      } finally {
        await clean(tester, s, p);
      }
    },
  );
}
