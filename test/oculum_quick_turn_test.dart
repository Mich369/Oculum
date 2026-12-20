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
  testWidgets(
    'Un passaggio ospite attende il Master anche se la risposta tarda',
    (tester) async {
      final (s, p, owner, id, _, _, g) = await openEivaForTest(tester, true);
      s.datiCaricati = false;
      g['passVersion'] = 1;
      g['passRevision'] = 6;
      s.notifyActiveSheetSummaryChanged();
      await _frame(tester);
      final room = s.realtimeService;
      await _tap(tester, 'pass');
      await _frame(tester, 360);
      await _tap(tester, 'pass_confirm');
      await _frame(tester, 350);
      final sent = room.turnPackets as List<Map<String, dynamic>>;
      expect(sent, hasLength(1));
      expect(sent.first, containsPair('encounterId', id));
      expect(sent.first, containsPair('passRevision', 6));
      expect(sent.first, containsPair('senderTag', owner));
      expect(sent.first, containsPair('sourceFightInstance', 'active-1'));
      expect(sent.first, containsPair('targetFightInstance', 'active-1'));
      expect(sent.first.containsKey('turnResourceSpends'), isFalse);
      expect(g['activeIndex'], 0);
      expect(g['tokens'][0]['eivaPassGuard'], isNull);
      expect(find.text('In attesa'), findsOneWidget);
      g['activeIndex'] = 1;
      g['passRevision'] = 7;
      g['tokens'][0]['eivaPassGuard'] = 'active-1:0:6';
      s.notifyActiveSheetSummaryChanged();
      await _frame(tester);
      expect(_find('pass'), findsNothing);
      expect(_find('pass_guard'), findsOneWidget);
      g['activeIndex'] = 0;
      g['passRevision'] = 8;
      g['tokens'][0].remove('eivaPassGuard');
      s.notifyActiveSheetSummaryChanged();
      await _frame(tester);
      await _tap(tester, 'pass');
      await _frame(tester, 350);
      expect(_find('pass_confirm'), findsOneWidget);
      g['activeIndex'] = 1;
      s.notifyActiveSheetSummaryChanged();
      await _frame(tester, 400);
      expect(_find('pass_confirm'), findsNothing);
      expect(sent, hasLength(1));
      s.realtimeService = null;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Sospensione del Master a un secondo dalla scadenza, ripresa e riavvio del Fight',
    (tester) async {
      final (s, p, _, _, g, t, _) = await openEivaForTest(tester, false);
      s.datiCaricati = false;
      await _tap(tester, 'quick_toggle');
      await _frame(tester, 89000);
      s.appOculumInBackground = true;
      await _frame(tester, 128000);
      expect(s.masterInitiativeActiveIndex, 0);
      expect(_digits(tester), '0:01');
      s.appOculumInBackground = false;
      await _frame(tester, 1000);
      await _frame(tester, 999);
      expect(s.masterInitiativeActiveIndex, 0);
      g['fightInstanceId'] = 'active-2';
      for (final actor in t) {
        actor['fightInstanceId'] = 'active-2';
      }
      s.notifyActiveSheetSummaryChanged();
      await _frame(tester, 99000);
      expect(s.masterInitiativeActiveIndex, 0);
      expect(t.first['eivaPassGuard'], isNull);
      expect(p.publicEncounter(g).containsKey('quickMode'), isFalse);
      expect(tester.takeException(), isNull);
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    '90 secondi soltanto su richiesta. Nessun anticipo o tempo residuo dopo un cambio turno',
    (tester) async {
      final (s, p, _, _, g, roster, _) = await openEivaForTest(tester, false);
      s.datiCaricati = false;
      expect(_find('quick_toggle'), findsOneWidget);
      expect(_find('quick_time'), findsNothing);
      expect(p.publicEncounter(g).containsKey('quickMode'), isFalse);
      await _frame(tester, 100000);
      expect(s.masterInitiativeActiveIndex, 0);
      expect(roster.first['eivaPassGuard'], isNull);
      await _tap(tester, 'quick_toggle');
      expect(_digits(tester), '1:30');
      expect(p.publicEncounter(g)['quickMode']['remaining'], 90);
      await _frame(tester, 89999);
      expect(_digits(tester), '0:01');
      expect(s.masterInitiativeActiveIndex, 0);
      await _frame(tester, 1);
      expect(s.masterInitiativeActiveIndex, 1);
      expect(_digits(tester), '1:30');
      expect(roster.first['eivaPassGuard'], isNotNull);
      expect(roster.first['actionUsed'], isTrue);
      expect(_find('pass_guard'), findsOneWidget);
      await _frame(tester, 785);
      p.turn();
      await _frame(tester, 89999);
      expect(s.masterInitiativeActiveIndex, 2);
      expect(_digits(tester), '0:01');
      await _frame(tester, 1);
      expect(s.masterInitiativeActiveIndex, 3);
      await _tap(tester, 'quick_toggle');
      expect(_find('quick_time'), findsNothing);
      await _frame(tester, 100000);
      expect(s.masterInitiativeActiveIndex, 3);
      p.turn();
      await _frame(tester);
      expect(s.masterInitiativeActiveIndex, 0);
      expect(roster.first['eivaPassGuard'], isNull);
      expect(_find('pass_guard'), findsNothing);
      expect(tester.takeException(), isNull);
      await closeFixture(tester, p);
    },
  );

  testWidgets('Passa manuale chiede conferma e vale solo per chi ha il turno', (
    tester,
  ) async {
    final (s, p, _, _, g, t, _) = await openEivaForTest(tester, false);
    s.datiCaricati = false;
    final cm = p.defenseCm();
    await _tap(tester, 'pass');
    await _frame(tester, 300);
    expect(_find('pass_confirm'), findsOneWidget);
    await tester.tap(find.text('Annulla').last);
    await _frame(tester, 400);
    expect(s.masterInitiativeActiveIndex, 0);
    expect(t.first['eivaPassGuard'], isNull);
    await _tap(tester, 'pass');
    await _frame(tester, 300);
    await _tap(tester, 'pass_confirm');
    await _frame(tester, 400);
    expect(s.masterInitiativeActiveIndex, 1);
    expect(_find('pass'), findsNothing);
    expect(t.first['eivaPassGuard'], startsWith('active-1:'));
    expect(p.defenseCm(), cm);
    p.recordCurrentEncounter();
    final pub = p.publicEncounter(g);
    expect(pub['passVersion'], 1);
    expect(pub['passRevision'], 1);
    expect(pub['tokens'][0]['eivaPassGuard'], t.first['eivaPassGuard']);
    expect(pub.containsKey('quickMode'), isFalse);
    t.first['hidden'] = true;
    p.recordCurrentEncounter();
    expect(p.publicEncounter(g)['tokens'][0]['eivaPassGuard'], isNull);
    expect(tester.takeException(), isNull);
    await closeFixture(tester, p);
  });

  testWidgets(
    'Una richiesta di difesa sospende il timer. Allo scadere la conferma aperta non rischia il turno seguente',
    (tester) async {
      final (s, p, owner, id, _, t, _) = await openEivaForTest(tester, false);
      s.datiCaricati = false;
      await _tap(tester, 'quick_toggle');
      await _frame(tester, 89000);
      final req = <String, dynamic>{
        'id': 'interrupt',
        'encounterId': id,
        'scope': p.permissionScope,
        'sourceTag': 'ENEMY',
        'targetTag': owner,
        'status': 'pending',
        'sourceFightInstance': 'active-1',
        'targetFightInstance': 'active-1',
      };
      s.onlineCombatRequests['interrupt'] = req;
      await _frame(tester, 9000);
      expect(s.masterInitiativeActiveIndex, 0);
      expect(_digits(tester), '0:01');
      expect(_find('pass'), findsNothing);
      expect(t.first['eivaPassGuard'], isNull);
      req['status'] = 'resolved';
      await _frame(tester, 1000);
      await _tap(tester, 'pass');
      await _frame(tester, 350);
      expect(_find('pass_confirm'), findsOneWidget);
      await _frame(tester, 650);
      await _frame(tester, 350);
      expect(s.masterInitiativeActiveIndex, 1);
      expect(_find('pass_confirm'), findsNothing);
      expect(t.first['eivaPassGuard'], isNotNull);
      expect(t[1]['eivaPassGuard'], isNull);
      expect(tester.takeException(), isNull);
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Un ospite non abilita Rapida e lo zero non modifica la turnistica locale',
    (tester) async {
      final (s, p, _, _, _, _, shared) = await openEivaForTest(tester, true);
      s.datiCaricati = false;
      expect(_find('quick_toggle'), findsNothing);
      expect(_find('pass'), findsNothing);
      shared['passVersion'] = 1;
      shared['quickMode'] = {'remaining': 2, 'revision': 1};
      s.notifyActiveSheetSummaryChanged();
      await _frame(tester);
      expect(_find('pass'), findsOneWidget);
      expect(_digits(tester), '0:02');
      await _frame(tester, 3000);
      expect(_digits(tester), '0:00');
      expect(shared['activeIndex'], 0);
      expect(shared['tokens'][0]['eivaPassGuard'], isNull);
      shared['activeIndex'] = 1;
      shared['quickMode'] = {'remaining': 87, 'revision': 2, 'paused': true};
      s.notifyActiveSheetSummaryChanged();
      await _frame(tester);
      await _frame(tester, 5000);
      expect(_find('pass'), findsNothing);
      expect(_digits(tester), '1:27');
      expect(tester.takeException(), isNull);
      s.realtimeService = null;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Il Master controlla utente, sessione, incontro e turno, rifiuta i duplicati e le revoche altrui',
    (tester) async {
      final (s, p) = await mountFight(tester);
      s.activeCampaignId = 'a';
      s.realtimeService = _Host();
      s.masterInitiativePublished = true;
      final group = s.masterInitiativeGroups.first as Map<String, dynamic>;
      final id = group['id'];
      final tokens = s.masterInitiativeTokens as List<Map<String, dynamic>>;
      for (final t in tokens) {
        t['fightInstanceId'] = 'one';
      }
      group['fightInstanceId'] = 'one';
      p.recordCurrentEncounter();
      final owner = p.ownerTag();
      s.realtimeUsers = <Map<String, dynamic>>[
        {'role': 'player', 'sessionId': 'session', 'activeSheetTag': owner},
        {'role': 'player', 'sessionId': 'other', 'activeSheetTag': 'OTHER'},
      ];
      final event = <String, dynamic>{
        'helpMode': 'eiva_turn_v1',
        'kind': 'help',
        'id': 'eiva-turn:one',
        'senderTag': owner,
        'sourceTag': owner,
        'targetTag': owner,
        'sessionId': 'session',
        'senderRole': 'player',
        'encounterId': id,
        'scope': p.permissionScope,
        'campaignId': p.permissionCampaignId,
        'sourceFightInstance': 'one',
        'targetFightInstance': 'one',
        'intent': 'pass',
        'round': p.masterRound(),
        'activeIndex': 0,
        'passRevision': 0,
      };
      void send(Map<String, dynamic> changes) =>
          p.receiveCombat('combat_help', {...event, ...changes});
      for (final change in <Map<String, dynamic>>[
        {'scope': 'wrong'},
        {'campaignId': 'old'},
        {'sessionId': 'other'},
        {'encounterId': 'old'},
        {'targetTag': 'ENEMY'},
        {'activeIndex': 1},
        {'round': p.masterRound() + 1},
        {'passRevision': 15},
        {'sourceFightInstance': 'previous', 'targetFightInstance': 'previous'},
        {'turnResourceSpends': []},
      ]) {
        send(change);
        expect(s.masterInitiativeActiveIndex, 0, reason: '$change');
      }
      send({});
      expect(s.masterInitiativeActiveIndex, 1);
      final mark = tokens.first['eivaPassGuard'];
      expect(mark, isNotNull);
      send({});
      expect(s.masterInitiativeActiveIndex, 1);
      send({'intent': 'guard', 'guard': mark, 'sessionId': 'other'});
      send({'intent': 'guard', 'guard': 'other'});
      expect(tokens.first['eivaPassGuard'], mark);
      send({'intent': 'guard', 'guard': mark});
      expect(tokens.first['eivaPassGuard'], isNull);
      expect(tester.takeException(), isNull);
      s.realtimeService = null;
      await closeFixture(tester, p);
    },
  );
}
