import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  for (final recordedZero in [false, true]) {
    testWidgets(
      'inactive reward HP deficit distinguishes missing HP from zero: $recordedZero',
      (tester) async {
        final (state, probe) = await mountFight(tester);
        try {
          final sheet = <String, dynamic>{
            ...probe.snapshot(),
            'id': 'LegacyOcu:3690REWD',
            'sheetTag': 'LegacyOcu:3690REWD',
            'nome': 'Partecipante legacy di prova',
            'tipoScheda': 'Personaggio',
            'derivedMaxHp': 64,
            'derivedResilienzaTotal': 4,
            'resilienza': '4',
            'currentResilienza': '4',
            'grado': '0',
            'livello': '0',
            'hpGradeMultiplier': oculumHpMultiplierForGrade(0, level: 0),
            'personaggioCaduto': recordedZero,
            'feriteMorte': 0,
            'realtimeSharedSheet': false,
            'sheetAssignmentReceipt': 'assignment-v1:legacy-hp-reward-fixture',
            'exp': '0',
            'claimedEncounterRewardIds': <String>[],
          }..remove('currentHp');
          if (recordedZero) sheet['currentHp'] = '0';
          state.schedePersonaggio.add(sheet);
          probe.ensureSheetTags();
          final tag = '${state.schedePersonaggio[1]['sheetTag']}';
          final maximum = oculumSheetHpMaximum(sheet);
          final reward = <String, dynamic>{
            'id': 'legacy-deficit-${recordedZero ? 'zero' : 'missing'}',
            'name': 'Ricompensa legacy di prova',
            'rewardMethod': oculumEncounterRewardMethodDifference,
            'participants': [tag],
            'experienceByParticipant': {tag: 10},
            'eligiblePowerExpenseBonusByParticipant': {tag: true},
            'defeated': <Map>[],
          };

          // Queue the real settlement while this participant is inactive.
          probe.encounterRewards([reward]);
          final queued =
              (state.onlineCombatRequests
                  as Map)['reward:${reward['id']}:$tag'];
          expect(
            queued,
            isA<Map>(),
            reason:
                'Expected the inactive participant receipt for $tag; '
                'queued keys: ${(state.onlineCombatRequests as Map).keys}; '
                'roster tags: ${(state.schedePersonaggio as List).map((s) => s['sheetTag'])}',
          );
          expect(queued['settlementHpMissing'], recordedZero ? maximum : 0);
          expect(sheet.containsKey('currentHp'), recordedZero);

          // Claim the queued receipt through the normal active-sheet path.
          state.schedaCorrente = 1;
          probe.load(sheet);
          probe.encounterRewards([reward]);
          expect(
            readIntValue(state.expController.text),
            10 + (recordedZero ? maximum ~/ 10 : 0),
          );
          probe.encounterRewards([reward]);
          expect(
            readIntValue(state.expController.text),
            10 + (recordedZero ? maximum ~/ 10 : 0),
            reason: 'Replaying a settlement cannot grant the bonus twice',
          );
        } finally {
          await closeFixture(tester, probe);
        }
      },
    );
  }
}
