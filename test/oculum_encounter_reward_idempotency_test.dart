import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  testWidgets('a replay cannot replace the last damage or a later lethal hit', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    try {
      final hero = probe.ownerTag();
      const helper = 'CompagnoOcu:3690HELP';
      state.masterInitiativeTokens.add(<String, dynamic>{
        'id': helper,
        'sheetTag': helper,
        'side': 'party',
        'status': 'ready',
      });
      for (final token in state.masterInitiativeTokens as List) {
        token['fightInstanceId'] = 'F1';
      }
      probe.recordCurrentEncounter();
      final enemy = state.masterInitiativeTokens[1] as Map;
      Map<String, dynamic> hit(
        String id,
        String source, {
        bool lethal = false,
      }) => {
        'id': id,
        'encounterId': 'encounter_1',
        'sourceTag': source,
        'targetTag': 'ENEMY',
        'sourceFightInstance': 'F1',
        'targetFightInstance': 'F1',
        'status': 'resolved',
        'outcome': 'full',
        'damageReceipt': {'hpLost': 5, 'targetDownedByHit': lethal},
      };
      final weak = hit('weak', helper);
      final first = hit('first', hero, lethal: true);
      probe.rewardCombatResult(weak);
      probe.rewardCombatResult(first);
      state.masterInitiativeRound = 7;
      probe.rewardCombatResult(weak);
      expect(oculumEncounterFinalKillerTag(enemy), hero);
      expect(enemy['rewardLastDamageRequestId'], 'first');
      expect(enemy['rewardLastDamageRound'], isNot(7));

      // A new hit after recovery remains valid. Replaying a previous
      // takedown must not overwrite the new edge in the eye memory either.
      probe.rewardCombatResult(hit('second', helper, lethal: true));
      probe.rewardCombatResult(first);
      expect(oculumEncounterFinalKillerTag(enemy), helper);
      expect(enemy['rewardLastDamageRequestId'], 'second');
      expect(enemy['eyeMemoryFinalHit']['attackId'], 'second');
      final group = state.masterInitiativeGroups.first as Map;
      expect(group['rewardSupportHistory'], hasLength(3));
      group['combatEnded'] = true;
      probe.rewardCombatResult(hit('late', hero));
      expect(oculumEncounterFinalKillerTag(enemy), helper);
    } finally {
      await closeFixture(tester, probe);
    }
  });

  testWidgets(
    'settlement aliases are idempotent and subsequent fights still pay',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      try {
        final tag = probe.ownerTag();
        state.expController.text = '0';
        Map<String, dynamic> reward(
          String id,
          String? instance, {
          String board = 'encounter_1',
        }) => {
          'id': id,
          'endedEncounterId': board,
          'participants': [tag],
          'rewardMethod': oculumEncounterRewardMethodDifference,
          'experienceByParticipant': {tag: 10},
          if (instance != null) 'subtraitFightInstanceIds': {tag: instance},
        };
        final canonical = reward('fight:encounter_1:F1', 'F1');
        probe.encounterRewards([canonical, canonical]);
        expect(state.expController.text, '10');
        // Keep only the sheet's persisted receipts, as after a restart.
        state.onlineCombatRequests.clear();
        probe.encounterRewards([reward('resend', 'F1')]);
        expect(state.expController.text, '10');
        probe.encounterRewards([
          reward('custom', 'F2'),
          reward('custom-again', 'F2'),
          reward('fight:encounter_1:F2', 'F2'),
        ]);
        expect(state.expController.text, '20');
        expect(
          state.onlineCombatRequests.containsKey('reward:custom:$tag'),
          true,
        );
        state.onlineCombatRequests.clear();
        probe.encounterRewards([reward('again', 'F2')]);
        expect(state.expController.text, '20');
        probe.encounterRewards([
          reward('fight:other:F2', 'F2', board: 'other'),
        ]);
        expect(state.expController.text, '30');
        // Legacy saves without a unique instance must keep the original ID guard.
        probe.encounterRewards([
          reward('old-a', null),
          reward('old-b', null),
          reward('old-a', null),
          reward('old-c', 'legacy:encounter_1:0'),
          reward('old-d', 'legacy:encounter_1:0'),
        ]);
        expect(state.expController.text, '70');
      } finally {
        await closeFixture(tester, probe);
      }
    },
  );

  testWidgets('inactive sheet can receive two aliases before its first claim', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    try {
      final sheet = probe.snapshot()
        ..addAll({
          'id': 'CompagnoOcu:3690HELP',
          'sheetTag': 'CompagnoOcu:3690HELP',
          'sheetAssignmentReceipt': 'assignment-v1:inactive-fixture',
          'tipoScheda': 'Personaggio',
          'exp': '0',
          'claimedEncounterRewardIds': <String>[],
          'realtimeSharedSheet': false,
        });
      state.schedePersonaggio.add(sheet);
      probe.ensureSheetTags();
      final other = '${state.schedePersonaggio[1]['sheetTag']}';
      Map<String, dynamic> reward(String id) => {
        'id': id,
        'endedEncounterId': 'encounter_1',
        'subtraitFightInstanceId': 'F1',
        'participants': [other],
        'rewardMethod': oculumEncounterRewardMethodDifference,
        'experienceByParticipant': {other: 10},
      };
      probe.encounterRewards([reward('first')]);
      probe.encounterRewards([reward('second')]);
      expect(
        state.onlineCombatRequests['reward:first:$other']['status'],
        'queued',
      );
      state.schedaCorrente = 1;
      probe.load(sheet);
      probe.encounterRewards([]);
      expect(state.expController.text, '10');
      final receipts = state.schedePersonaggio[1]['claimedEncounterRewardIds'];
      expect(receipts, contains('reward:first:$other'));
      expect(receipts, contains('reward:fight:encounter_1:F1:$other'));
    } finally {
      await closeFixture(tester, probe);
    }
  });
}
