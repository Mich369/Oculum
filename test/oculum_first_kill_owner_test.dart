import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

Map<String, dynamic> settlement(
  String tag, {
  String fight = 'F1',
  bool training = false,
  String campaign = 'A',
  bool bonus = true,
}) => {
  'id': 'fight:encounter_1:$fight',
  'endedEncounterId': 'encounter_1',
  'name': 'Soglia di Sale',
  'participants': [tag],
  'rewardMethod': oculumEncounterRewardMethodDifference,
  'experienceByParticipant': {tag: 10},
  'trainingMode': training,
  'subtraitFightInstanceIds': {tag: fight},
  if (bonus)
    'firstKill': {
      'version': 1,
      'grade': 2,
      'campaign': campaign,
      'actors': [tag],
      'death': 'D',
      'instances': {tag: fight},
    },
};

void prepare(dynamic state, OculumPerformanceProbe p) {
  state.activeCampaignId = 'A';
  state.expController.text = '0';
  for (final token in state.masterInitiativeTokens as List) {
    token['fightInstanceId'] = 'F1';
  }
  p.recordCurrentEncounter();
}

void main() {
  testWidgets(
    'rettifica tardiva, ricarica e nuovo id non ripagano EXP o sottotratti',
    (tester) async {
      final (state, p) = await mountFight(tester);
      try {
        prepare(state, p);
        final tag = p.ownerTag();
        final stat = (state.hiddenEyeStats as List).first as HiddenEyeStat;
        stat.masteryProgress = 0;
        p.recordFirstKillRoll(stat.id, 'sample');
        p.recordFirstKillRoll(stat.id, 'sample');
        final sheet = state.schedePersonaggio.first as Map;
        expect((sheet['firstKillRolls'] as Map).values.single, {
          'sample': stat.id,
        });
        p.saveSheet();
        expect(
          (state.schedePersonaggio.first as Map)['firstKillRolls'],
          isNotNull,
        );
        p.encounterRewards([settlement(tag, bonus: false)]);
        expect(state.expController.text, '10');
        final reward = settlement(tag);
        p.encounterRewards([reward, reward]);
        expect(state.expController.text, '135');
        expect(stat.masteryProgress, 50);
        p.saveSheet();
        state.onlineCombatRequests.clear();
        p.encounterRewards([
          {...reward, 'id': 'alias'},
        ]);
        expect(state.expController.text, '135');
        expect(stat.masteryProgress, 50);
        p.encounterRewards([settlement(tag, fight: 'F2')]);
        expect(state.expController.text, '270');
        expect(stat.masteryProgress, 50);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets(
    'allenamento, campagna errata, istanza diversa e copia condivisa esclusi',
    (tester) async {
      final (state, p) = await mountFight(tester);
      try {
        prepare(state, p);
        final tag = p.ownerTag();
        p.encounterRewards([settlement(tag, training: true)]);
        expect(state.expController.text, '10');
        p.encounterRewards([settlement(tag, campaign: 'x')]);
        final mismatch = settlement(tag)
          ..['subtraitFightInstanceIds'] = {tag: 'F2'};
        p.encounterRewards([mismatch]);
        expect(state.expController.text, '10');
        state.schedePersonaggio.first['realtimeSharedSheet'] = true;
        p.encounterRewards([settlement(tag)]);
        expect(state.expController.text, '10');
        expect(state.schedePersonaggio.first['firstKillPending'], isNull);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets(
    'solo il giocatore sceglie i sottotratti pari, il premio ordinario rimane indipendente',
    (tester) async {
      final (state, p) = await mountFight(tester);
      try {
        prepare(state, p);
        final stats = (state.hiddenEyeStats as List)
            .cast<HiddenEyeStat>()
            .take(4)
            .toList();
        for (final stat in stats) {
          stat.masteryProgress = 0;
          p.recordFirstKillRoll(stat.id, 'r-${stat.id}');
        }
        expect(p.firstKillSafeCopy().containsKey('firstKillRolls'), isFalse);
        final reward = settlement(p.ownerTag());
        p.encounterRewards([reward]);
        expect(state.expController.text, '10');
        showDialog<void>(
          context: state.context,
          builder: (_) => AlertDialog(content: p.firstKillOwnerPanel()),
        );
        await tester.pumpAndSettle();
        Future<void> tap(int i) async {
          await tester.tap(find.text('${stats[i].nome} ×1'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
        }

        await tap(1);
        p.saveSheet();
        expect(p.firstKillSafeCopy().containsKey('firstKillPending'), isFalse);
        p.encounterRewards([reward]);
        await tap(3);
        expect(find.textContaining('per +16 EXP'), findsOneWidget);
        await tap(0);
        expect(state.expController.text, '135');
        expect(stats.map((s) => s.masteryProgress), [16, 17, 0, 17]);
        expect(state.schedePersonaggio.first['firstKillPending'], isNull);
        p.encounterRewards([reward]);
        expect(state.expController.text, '135');
        Navigator.of(state.context as BuildContext).pop();
        await tester.pumpAndSettle();
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets(
    'snapshot ripristinato dal Master, campagna locale distinta e invii ripetuti',
    (tester) async {
      final (state, p) = await mountFight(tester);
      try {
        prepare(state, p);
        state.modalitaMaster = false;
        final tag = p.ownerTag();
        Map<String, dynamic> packet(
          int revision, {
          String sender = 'master',
          String role = 'master',
          bool bonus = true,
        }) => {
          'senderRole': sender,
          'authenticatedRole': role,
          'authenticatedUserId': 'id-host',
          'sessionId': 'master-restored',
          'revision': revision,
          'restoredSnapshot': true,
          'campaignId': 'HOST',
          'snapshot': {
            'campaignId': 'HOST',
            'encounters': <Map<String, dynamic>>[],
            'completedEncounterRewards': [
              settlement(tag, campaign: 'HOST', bonus: bonus),
            ],
          },
        };
        p.receiveInitiative(packet(1, sender: 'player'));
        p.receiveInitiative(packet(1, role: 'player'));
        expect(state.expController.text, '0');
        p.receiveInitiative(packet(1, bonus: false));
        expect(state.expController.text, '10');
        p.receiveInitiative(packet(2));
        expect(state.expController.text, '135');
        p.saveSheet();
        state.onlineCombatRequests.clear();
        p.receiveInitiative(packet(2));
        p.receiveInitiative(packet(3));
        expect(state.expController.text, '135');
        expect(
          (state.schedePersonaggio.first['claimedEncounterRewardIds'] as List)
              .where((id) => id.startsWith('firstKill:')),
          hasLength(1),
        );
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
}
