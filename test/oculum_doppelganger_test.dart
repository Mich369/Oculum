import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  test(
    'Doppelganger scales against stronger targets and keeps at least one HP',
    () {
      expect(oculumDoppelgangerDifficulty(9, 3), 5);
      expect(oculumDoppelgangerDifficulty(3, 9), 11);
      expect(oculumDoppelgangerDifficulty(3, 90), 20);
      expect(oculumDoppelgangerReturnHp(1, broken: true), 1);
      expect(oculumDoppelgangerReturnHp(20, broken: true), 15);
      expect(oculumDoppelgangerReturnHp(20, broken: false), 20);
      expect(oculumDoppelgangerMaximum(null), isNull);
      expect(
        oculumDoppelgangerMaximum({
          'doppelgangerForm': {'active': true, 'copiedMax': 99},
        }),
        isNull,
      );
    },
  );

  testWidgets(
    'Hybrid inherits only chosen passive, and activation rechecks the target and turn',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final owner = p.ownerTag();
      state.trattiRazziali.add(
        OculumTitle(
          tipo: 'Tratto Razziale',
          ottenimento: '',
          buff: '',
          puntoCieco: '',
          skill: '',
          richiede: '',
          nome: 'Umano × Doppelganger',
          chiaveSistema: 'tutorial_race_umano',
        ),
      );
      final runtime = state.schedePersonaggio[0]['planarRuntime'] as Map;
      runtime['creationOrigin'] = <String, dynamic>{
        'raceId': 'umano',
        'passive': 'doppelganger',
        'hybrid': {'partner': 'doppelganger', 'passive': 'doppelganger'},
      };
      state.materiaController.text = '100';
      state.currentMateriaController.text = '100';
      state.currentHpController.text = '6';
      final tokens = state.masterInitiativeTokens as List;
      for (final token in tokens) {
        token['fightInstanceId'] = 'f1';
      }
      tokens.first['sheetTag'] = owner;
      tokens[1].addAll(<String, dynamic>{
        'level': 1,
        'currentHp': 83,
        'maxHp': 120,
      });
      tokens[2].addAll(<String, dynamic>{
        'level': 2,
        'currentHp': 11,
        'maxHp': 99,
        'outsideFight': true,
      });
      state.masterInitiativeActiveIndex = 1;
      final dismissed = showDialog<void>(
        context: state.context,
        builder: (_) => AlertDialog(
          content: SizedBox(width: 330, child: p.doppelgangerCapabilities()),
        ),
      );
      await tester.pumpAndSettle();
      final panel = find.byType(AlertDialog).last;
      final copy = find.descendant(
        of: panel,
        matching: find.byKey(const ValueKey('doppelganger_copy')),
      );
      expect(tester.widget<OutlinedButton>(copy).onPressed, isNull);
      state.masterInitiativeActiveIndex = 0;
      state.activeSheetSummaryRevision.value++;
      await tester.pumpAndSettle();
      expect(tester.widget<OutlinedButton>(copy).onPressed, isNotNull);
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(find.textContaining('11/99 Vita'), findsNothing);
      final option = find.textContaining('83/120 Vita');
      expect(option, findsOneWidget);
      tokens[1]['currentHp'] = 82;
      await tester.tap(option);
      await tester.pumpAndSettle();
      expect(p.planarStateSnapshot()['doppelgangerForm'], isNull);
      await tester.tap(copy);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('82/120 Vita'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      expect(p.currentHp(), 82);
      expect(p.snapshot()['derivedMaxHp'], 120);
      expect(p.planarStateSnapshot()['doppelgangerForm']['previousHp'], 6);
      p.encounterRewards([
        <String, dynamic>{
          'id': 'fight:encounter_1:f1',
          'endedEncounterId': 'encounter_1',
          'subtraitFightInstanceIds': {owner: 'f1'},
        },
      ]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      expect(p.currentHp(), 6);
      expect(copy, findsNothing);
      state.schedePersonaggio[0]['planarRuntime']['creationOrigin']['passive'] =
          'umano';
      state.activeSheetSummaryRevision.value++;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      expect(find.textContaining('tentativo usato'), findsNothing);
      Navigator.of(tester.element(panel)).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      await dismissed;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Late participants inherit only an unambiguous active Fight instance',
    (tester) async {
      final (state, p) = await mountFight(tester);
      try {
        final tokens = state.masterInitiativeTokens as List;
        for (final token in tokens) {
          token['fightInstanceId'] = 'running';
        }
        for (final mixed in [false, true]) {
          if (mixed) tokens.last['fightInstanceId'] = 'older';
          final sheet = {
            ...p.snapshot(),
            'id': 'Join$mixed',
            'sheetTag': 'Join$mixed',
            'nome': 'Join$mixed',
          };
          state.schedePersonaggio.add(sheet);
          p.ensureSheetTags();
          p.addInitiativeSheetForTest(state.schedePersonaggio.length - 1);
          final joined = tokens.singleWhere(
            (t) => t['sheetTag'] == sheet['sheetTag'],
          );
          expect(joined['fightInstanceId'], mixed ? null : 'running');
        }
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
  for (final broken in [false, true]) {
    testWidgets(
      'Doppelganger restores once after JSON reload, broken=$broken',
      (tester) async {
        final (state, p) = await mountFight(tester);
        for (final token in state.masterInitiativeTokens) {
          token['fightInstanceId'] = 'f1';
        }
        final sheet = p.snapshot();
        sheet['currentHp'] = broken ? '0' : '90';
        sheet['personaggioCaduto'] = broken;
        sheet['planarRuntime'] = {
          'doppelgangerForm': {
            'active': true,
            'fight': 'f1',
            'encounter': 'encounter_1',
            'previousHp': 8,
            'previousMax': sheet['derivedMaxHp'],
            'copiedMax': 130,
            'broken': broken,
          },
        };
        final decoded = jsonDecode(jsonEncode(sheet)) as Map<String, dynamic>;
        state.schedePersonaggio[0] = decoded;
        p.load(decoded);
        expect(p.snapshot()['derivedMaxHp'], 130);
        Map<String, dynamic> settlement(String fight) => {
          'id': 'fight:encounter_1:$fight',
          'endedEncounterId': 'encounter_1',
          'subtraitFightInstanceIds': {p.ownerTag(): fight},
        };
        p.encounterRewards([settlement('old')]);
        expect(p.snapshot()['derivedMaxHp'], 130);
        if (broken) {
          p.reportedTurn(state.playerReportedTurn + 1);
        } else {
          p.encounterRewards([settlement('f1')]);
        }
        expect(p.currentHp(), broken ? 6 : 8);
        expect(p.snapshot()['derivedMaxHp'], isNot(130));
        state.currentHpController.text = '2';
        p.encounterRewards([settlement('f1')]);
        expect(p.currentHp(), 2);
        await closeFixture(tester, p);
      },
    );
  }
}
