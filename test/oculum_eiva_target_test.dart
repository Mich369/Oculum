import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/widgets/oculum_attack_planner.dart';
import 'oculum_eiva_integration_test.dart' show openEivaForTest;
import 'oculum_october27_resources_test.dart' show closeFixture;

Future<void> _pump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 415));
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  expect(f, findsOneWidget);
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await _pump(tester);
}

Future<Map<String, dynamic>> _attack(WidgetTester tester, dynamic s) async {
  final incoming = s.onlineCombatRequests as Map;
  for (var i = 0; i < 20 && incoming.isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await _pump(tester);
  }
  expect(incoming, hasLength(1), reason: '${s.logEventi}');
  return incoming.values.single as Map<String, dynamic>;
}

Future<(dynamic, OculumPerformanceProbe, Map, CharacterSkill)> _setup(
  WidgetTester tester, {
  bool guest = true,
}) async {
  final (s, raw, _, _, group, _, snapshot) = await openEivaForTest(
    tester,
    guest,
    campaignId: 'qa-target',
  );
  final shared = guest ? snapshot : group;
  final p = raw as OculumPerformanceProbe;
  s.datiCaricati = false;
  s.skills.clear();
  s.statThresholdReward = '';
  s.volontaController.text = '12';
  s.currentVolontaController.text = '12';
  s.livelloController.text = '2';
  s.proponiFortunaDopoTiro = false;
  s.slotMachineRollsEnabled = false;
  s.datiCaricati = true;
  expect(p.grantThreshold(stat: 'volonta', variant: 0), isTrue);
  final skill = s.skills.single as CharacterSkill;
  skill.equipaggiata = true;
  shared['activeIndex'] = 1;
  shared['round'] = 2;
  final token = (shared['tokens'] as List).first as Map;
  token.addAll(<String, dynamic>{
    'actionUsed': false,
    'actionTurnRound': 2,
    'reactionPoolRound': 2,
    'reactionPoolInitialized': true,
    'reactionNormalFirstRoundLocked': false,
    'reactionUsed': 0,
    'reactionUsedRound': 2,
    'reactionMax': 1,
    'reactionFastUsed': 0,
    'reactionFastMax': 1,
  });
  p.invalidateDerivedCaches();
  final rosterNow = shared['tokens'] as List;
  rosterNow[3]['fightTeamId'] = 'team:blue';
  rosterNow[1]['name'] = 'Moscerino degli Occhi';
  rosterNow[2]['side'] = 'enemy';
  rosterNow[2]['name'] = 'Falena del Sepolcro';
  s.notifyActiveSheetSummaryChanged();
  await _pump(tester);
  return (s, p, shared, skill);
}

Future<void> _pick(WidgetTester tester, String target) async {
  await _tap(tester, find.byKey(const ValueKey('eiva_participants')));
  await _tap(tester, find.byKey(ValueKey('eiva_participant_$target')));
  await _pump(tester);
  await _tap(tester, find.byKey(const ValueKey('eiva_role_attack')));
  await _pump(tester);
}

Future<void> _skill(WidgetTester tester, CharacterSkill skill) async {
  await tester.enterText(
    find.byKey(const ValueKey('combat-command-search')),
    'Schianto',
  );
  await _pump(tester);
  await _tap(tester, find.text(skill.nome));
  await _pump(tester);
}

void _checkTarget(WidgetTester tester, String id) {
  final planner = find.byType(OculumAttackPlanner);
  expect(planner, findsOneWidget);
  expect(tester.widget<OculumAttackPlanner>(planner).initialTarget, id);
  final field = find
      .descendant(
        of: planner,
        matching: find.byType(DropdownButtonFormField<String>),
      )
      .first;
  expect(tester.state<FormFieldState<String>>(field).value, id);
}

void main() {
  testWidgets('Eiva keeps clicked opponent through Attacco and Schianto form', (
    tester,
  ) async {
    final (s, p, shared, skill) = await _setup(tester);
    final initial = p.availableArtResource('volonta');
    await _tap(tester, find.byKey(const ValueKey('OTHER')).first);
    await _pump(tester);
    await _tap(tester, find.byKey(const ValueKey('eiva_role_attack')));
    await _pump(tester);
    await _skill(tester, skill);
    await _tap(tester, find.textContaining('I · 1 Volontà'));
    await _pump(tester);
    expect(find.byType(OculumAttackPlanner), findsOneWidget);
    _checkTarget(tester, 'OTHER');
    expect(p.availableArtResource('volonta'), initial);
    await _tap(tester, find.text('Dichiara e tira'));
    final packet = await _attack(tester, s);
    expect(packet['abilityName'], skill.nome);
    expect(packet['targetTag'], 'OTHER');
    expect(p.availableArtResource('volonta'), initial - 1);
    expect((shared['tokens'] as List).first['reactionUsed'], 1);
    s.realtimeService = null;
    await closeFixture(tester, p);
  });
  testWidgets(
    'A different choice in the editable planner becomes the real target',
    (tester) async {
      final (s, p, shared, skill) = await _setup(tester);
      await _pick(tester, 'OTHER');
      await _skill(tester, skill);
      await _tap(tester, find.textContaining('I · 1 Volontà'));
      await _pump(tester);
      _checkTarget(tester, 'OTHER');
      final planner = find.byType(OculumAttackPlanner);
      final field = find
          .descendant(
            of: planner,
            matching: find.byType(DropdownButtonFormField<String>),
          )
          .first;
      await _tap(tester, field);
      await _tap(tester, find.text('Moscerino degli Occhi').last);
      expect(tester.state<FormFieldState<String>>(field).value, 'ENEMY');
      await _tap(tester, find.text('Dichiara e tira'));
      expect((await _attack(tester, s))['targetTag'], 'ENEMY');
      expect((shared['tokens'] as List).first['reactionUsed'], 1);
      s.realtimeService = null;
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'Cancel on the second opponent does not carry over to self or generic commands',
    (tester) async {
      final (s, p, shared, _) = await _setup(tester);
      await _pick(tester, 'OTHER');
      await _tap(tester, find.text('Bersaglio del fight'));
      await _pump(tester);
      _checkTarget(tester, 'OTHER');
      await _tap(tester, find.text('Annulla'));
      await _pump(tester);
      await _pick(tester, p.ownerTag());
      await _tap(tester, find.text('Bersaglio del fight'));
      await _pump(tester);
      final planner = find.byType(OculumAttackPlanner);
      expect(tester.widget<OculumAttackPlanner>(planner).initialTarget, isNull);
      expect(
        tester.widget<OculumAttackPlanner>(planner).targets.keys.first,
        'ENEMY',
      );
      await _tap(tester, find.text('Annulla'));
      await _pump(tester);
      await _tap(tester, find.byKey(const ValueKey('eiva_actions')));
      await _tap(tester, find.byKey(const ValueKey('eiva_role_attack')));
      await _pump(tester);
      await _tap(tester, find.text('Bersaglio del fight'));
      await _pump(tester);
      expect(tester.widget<OculumAttackPlanner>(planner).initialTarget, isNull);
      await _tap(tester, find.text('Annulla'));
      await _pump(tester);
      expect((shared['tokens'] as List).first['reactionUsed'], 0);
      expect(s.onlineCombatRequests, isEmpty);
      s.realtimeService = null;
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'Local Master can choose a second target from an ordinary VC combat roll',
    (tester) async {
      final (s, p, _, _) = await _setup(tester, guest: false);
      s.masterInitiativeActiveIndex = 0;
      s.masterInitiativeRound = 2;
      p.recordCurrentEncounter();
      s.notifyActiveSheetSummaryChanged();
      await _pump(tester);
      await _pick(tester, 'OTHER');
      await _tap(tester, find.textContaining('VC +').first);
      await _pump(tester);
      _checkTarget(tester, 'OTHER');
      await _tap(tester, find.text('Annulla'));
      await closeFixture(tester, p);
    },
  );
  for (final phase in [
    'form',
    'planner',
    'replacement',
    'gone',
    'outside',
    'newfight',
  ]) {
    testWidgets(
      'Eiva rejects invalidated token at $phase without spending or falling back',
      (tester) async {
        final (s, p, shared, skill) = await _setup(tester);
        final initial = p.availableArtResource('volonta');
        await _pick(tester, 'OTHER');
        await _skill(tester, skill);
        final roster = shared['tokens'] as List;
        if (phase == 'form') {
          roster[2]['status'] = 'dead';
          await _tap(tester, find.textContaining('I · 1 Volontà'));
        } else {
          await _tap(tester, find.textContaining('I · 1 Volontà'));
          await _pump(tester);
          _checkTarget(tester, 'OTHER');
          switch (phase) {
            case 'planner':
              roster[2]['hidden'] = true;
            case 'replacement':
              roster[2]['fightInstanceId'] = 'active-2';
            case 'gone':
              roster.removeAt(2);
            case 'outside':
              roster[2]['outsideFight'] = true;
            case 'newfight':
              shared['fightInstanceId'] = 'active-2';
          }
          await _tap(tester, find.text('Dichiara e tira'));
        }
        await _pump(tester);
        expect(find.byType(OculumAttackPlanner), findsNothing);
        expect(s.onlineCombatRequests, isEmpty);
        expect(p.availableArtResource('volonta'), initial);
        expect(roster.first['reactionUsed'], 0);
        expect(skill.forme.first.cooldownStrutturato!.ready, isTrue);
        s.realtimeService = null;
        await closeFixture(tester, p);
      },
    );
  }
  for (final open in [false, true]) {
    testWidgets(
      'Eiva carries aim through offensive ${open ? "Open" : "Title"}',
      (tester) async {
        final (s, p, shared, _) = await _setup(tester);
        shared['activeIndex'] = 0;
        s.oculumController.text = '12';
        s.currentOculumController.text = '12';
        final hit = OculumStructuredEffect(
          type: 'danno',
          target: 'danni',
          valueExpression: '5',
          recipient: 'nemico',
          mode: 'immediato',
        );
        s.titoli
          ..clear()
          ..add(
            OculumTitle(
              nome: 'Custode',
              tipo: 'Standard',
              ottenimento: '',
              buff: '',
              puntoCieco: '',
              richiede: '',
              skill: 'Danni +5',
              skillCombatRole: 'attacco',
              skillEffects: [hit],
              skillCost: OculumSkillCost(amountExpression: '1'),
              equipaggiato: true,
              evoluto: true,
              openName: 'Tempesta',
              openDescription: 'Danni +5 al nemico',
              openCombatRole: 'attacco',
              openEffects: [hit],
            ),
          );
        p.invalidateDerivedCaches();
        s.notifyActiveSheetSummaryChanged();
        await _pump(tester);
        await _pick(tester, 'OTHER');
        await tester.enterText(
          find.byKey(const ValueKey('combat-command-search')),
          open ? 'Tempesta' : 'Custode',
        );
        await _pump(tester);
        await _tap(
          tester,
          find.text(open ? 'Apri Tempesta · Titolo' : 'Custode · Titolo'),
        );
        await _pump(tester);
        if (!open) await _tap(tester, find.text('Conferma'));
        await _pump(tester);
        _checkTarget(tester, 'OTHER');
        await _tap(tester, find.text('Annulla'));
        s.realtimeService = null;
        await closeFixture(tester, p);
      },
    );
  }
  for (final invalid in [false, true]) {
    testWidgets(
      invalid
          ? 'Anymareap rechecks target team before charging the Art'
          : 'Anymareap retains second opponent as primary plus one other distinct opponent',
      (tester) async {
        final (s, p, shared, _) = await _setup(tester);
        shared['activeIndex'] = 0;
        s.schedePersonaggio[0]['monsterBookSourceId'] =
            oculumSoulFighterEliteId;
        s.tipoSchedaController.text = 'Mostro';
        s.attaccoRapidoController.text = '30';
        s.oculumController.text = '8';
        s.currentOculumController.text = '8';
        s.arti
          ..clear()
          ..add(oculumAnymareapArt()..integritaCorrente = 30);
        p.invalidateDerivedCaches();
        s.notifyActiveSheetSummaryChanged();
        await _pump(tester);
        await _pick(tester, 'OTHER');
        await tester.enterText(
          find.byKey(const ValueKey('combat-command-search')),
          'Anymareap',
        );
        await _pump(tester);
        await _tap(tester, find.text('Anymareap · Anymareap'));
        await _pump(tester);
        await _tap(tester, find.byType(SimpleDialogOption).first);
        await _pump(tester);
        final before = p.availableArtResource('oculum');
        if (invalid) (shared['tokens'] as List)[2]['fightTeamId'] = 'team:blue';
        await _tap(tester, find.text('Attiva e spendi'));
        if (invalid) {
          await _pump(tester);
          expect(p.availableArtResource('oculum'), before);
          expect(find.byType(OculumAttackPlanner), findsNothing);
          expect(s.onlineCombatRequests, isEmpty);
          s.realtimeService = null;
          await closeFixture(tester, p);
          return;
        }
        expect(p.availableArtResource('oculum'), before - 4);
        await _pump(tester);
        _checkTarget(tester, 'OTHER');
        final planner = tester.widget<OculumAttackPlanner>(
          find.byType(OculumAttackPlanner),
        );
        expect(planner.distinctTargets, isTrue);
        expect(planner.targets.keys, unorderedEquals(['ENEMY', 'OTHER']));
        final secondary = find.widgetWithText(
          CheckboxListTile,
          'Moscerino degli Occhi',
        );
        await _tap(tester, secondary);
        expect(tester.widget<CheckboxListTile>(secondary).value, isTrue);
        await _tap(tester, find.text('Dichiara e tira'));
        for (
          var i = 0;
          i < 15 && (s.onlineCombatRequests as Map).length < 2;
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)),
          );
          await _pump(tester);
        }
        final packets = (s.onlineCombatRequests as Map).values
            .whereType<Map>()
            .where((req) => req['attackGroupId'] != null)
            .toList();
        expect(packets.map((m) => m['targetTag']).toList(), ['OTHER', 'ENEMY']);
        expect(packets.map((m) => m['attackGroupId']).toSet(), hasLength(1));
        expect(packets.map((m) => m['natural']).toSet(), hasLength(1));
        expect(packets.map((m) => m['element']).toSet(), {'spirituale'});
        expect(
          packets
              .expand(
                (r) => (r['turnResourceSpends'] as List? ?? const [])
                    .whereType<Map>(),
              )
              .map((spend) => spend['activityResource']),
          ['azione'],
        );
        expect(p.availableArtResource('oculum'), before - 4);

        s.realtimeService = null;
        await closeFixture(tester, p);
      },
    );
  }
}
