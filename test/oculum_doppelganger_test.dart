import 'dart:convert';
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
