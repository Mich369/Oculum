import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

const board = 'encounter_1';
Map<String, dynamic> token(String id, {bool enemy = false, int grade = 0}) => {
  'id': id,
  'sheetTag': id,
  'name': id,
  'side': enemy ? 'enemy' : 'party',
  'status': 'ready',
  'currentHp': 20,
  'level': 4,
  'grade': grade,
  'resilienza': 10,
  'volonta': 10,
  'materia': 10,
  'oculum': 10,
  'statsTotal': 40,
  'totalPower': 44,
};

Map<String, dynamic> findToken(dynamic state, String tag) =>
    (state.masterInitiativeTokens as List)
        .cast<Map<String, dynamic>>()
        .singleWhere((e) => e['id'] == tag);

void start(
  dynamic state,
  OculumPerformanceProbe p, {
  bool training = false,
  bool draft = false,
}) {
  state.activeCampaignId = 'A';
  state.expController.text = '0';
  final group = state.masterInitiativeGroups.first as Map;
  group['trainingMode'] = training;
  group['masterOnlyDraft'] = draft;
  state.masterInitiativeTokens
    ..clear()
    ..addAll([
      token(p.ownerTag()),
      token('Bruma'),
      token('Cenere'),
      token('Daga'),
      token('Bestia', enemy: true, grade: 2),
      token('Bestia2', enemy: true, grade: 3),
      token('Clone')..addAll({'isSummon': true, 'summonerTag': p.ownerTag()}),
    ]);
  p.recordCurrentEncounter();
  p.startFight(board);
}

Map<String, dynamic> hit(
  dynamic state,
  String id,
  String source, {
  String target = 'Bestia',
  bool lethal = false,
  String? volley,
}) {
  final fight = findToken(state, target)['fightInstanceId'];
  return {
    'id': id,
    'encounterId': board,
    'sourceTag': source,
    'targetTag': target,
    'sourceFightInstance': fight,
    'targetFightInstance': fight,
    'status': 'resolved',
    'outcome': 'full',
    'attack': 29,
    'defense': 13,
    'attackGroupId': ?volley,
    'damageReceipt': {
      'hpLost': 2,
      'temporaryHpLost': 3,
      'shieldLost': 4,
      'oculumShieldLost': 5,
      'targetDownedByHit': lethal,
    },
  };
}

Future<void> settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 380));
}

Future<void> click(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await t.tap(finder);
  await settle(t);
}

void main() {
  testWidgets(
    'la prima morte fissa squadra e contributi, compresi scudi, cure sopra metà e clone',
    (tester) async {
      final (state, p) = await mountFight(tester);
      try {
        start(state, p);
        final group = state.masterInitiativeGroups.first as Map;
        final victim = findToken(state, 'Bestia');
        final hero = p.ownerTag();
        final receipt = hit(state, 'hit', 'Bruma');
        p.rewardCombatResult(receipt);
        p.rewardCombatResult(receipt);
        p.firstKillEffectReceipt(
          {
            'id': 'healing',
            'rewardSupportKind': 'heal',
            'amount': 10,
            'hpBefore': 73,
            'hpMax': 100,
          },
          {
            'id': 'heal',
            'encounterId': board,
            'sourceTag': 'Cenere',
            'targetTag': hero,
          },
        );
        p.firstKillEffectReceipt(
          {
            'id': 'self',
            'rewardSupportKind': 'heal',
            'amount': 8,
            'hpBefore': 73,
            'hpMax': 100,
          },
          {
            'id': 'self',
            'encounterId': board,
            'sourceTag': hero,
            'targetTag': hero,
          },
        );
        p.firstKillEffectReceipt(
          {'id': 'curse', 'rewardSupportKind': 'debuff'},
          {
            'id': 'debuff',
            'encounterId': board,
            'sourceTag': 'Daga',
            'targetTag': 'Bestia',
          },
        );
        findToken(state, 'Daga')['fightTeamId'] = 'neutral';
        expect(
          (group['rewardSupportHistory'] as List).where(
            (e) => e['kind'] == 'heal',
          ),
          isEmpty,
        );
        await p.participantCommand(board, victim, 'downed');
        expect(group['firstKillTrace']['deaths'], isEmpty);
        p.rewardCombatResult(hit(state, 'kill', 'Clone', lethal: true));
        await p.participantCommand(board, victim, 'toggleDead');
        final trace = group['firstKillTrace'] as Map;
        expect(trace['deaths'].single['killer'], hero);
        expect(trace['deaths'].single['actors']['Daga']['team'], 'neutral');
        p.rewardCombatResult(hit(state, 'late', 'Daga'));
        await p.participantCommand(board, victim, 'toggleDead');
        await p.participantCommand(board, victim, 'toggleDead');
        expect(trace['deaths'], hasLength(1));
        expect((trace['events'] as Map).values.map((e) => e['amount']), [
          14,
          10,
          1,
          14,
        ]);
        expect(
          jsonEncode(p.initiativeSnapshot()),
          isNot(contains('firstKillTrace')),
        );
        final finish = p.finishEncounter(board, random: Random(2));
        await settle(tester);
        await click(tester, find.byKey(const ValueKey('first-kill-review')));
        for (final size in [const Size(390, 844), const Size(1440, 1000)]) {
          tester.view.physicalSize = size;
          await settle(tester);
          final title = find.textContaining('Bestia · Grado');
          final source = find.byKey(const ValueKey('first-kill-source-0'));
          await tester.ensureVisible(source);
          await settle(tester);
          expect(
            tester.getTopLeft(source).dy - tester.getBottomLeft(title).dy,
            greaterThanOrEqualTo(12),
          );
          expect(tester.takeException(), isNull);
        }
        expect(find.text('Danni 14'), findsWidgets);
        expect(find.text('Cure 10'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('first-kill-helper-Daga')),
          findsNothing,
        );
        await click(tester, find.byKey(const ValueKey('first-kill-confirm')));
        await click(tester, find.text('Termina, tira i Drop e assegna EXP'));
        await finish;
        final reward = (group['rewards'] as List).single as Map;
        final ticket = reward['firstKill'] as Map;
        expect(ticket['grade'], 2);
        expect(ticket['actors'], [hero, 'Cenere', 'Bruma']);
        expect(ticket.containsKey('events'), isFalse);
        expect(group['firstKillTrace'], isNull);
        expect(group['firstKillReviews'], isNull);
        final current = state.expController.text;
        p.encounterRewards([Map<String, dynamic>.from(reward)]);
        expect(state.expController.text, current);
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

  testWidgets(
    'morti simultanee e conferma differita dopo la chiusura automatica',
    (tester) async {
      final (state, p) = await mountFight(tester);
      try {
        start(state, p);
        final group = state.masterInitiativeGroups.first as Map;
        final hero = p.ownerTag();
        for (final enemy in ['Bestia', 'Bestia2']) {
          p.rewardCombatResult(
            hit(
              state,
              'kill-$enemy',
              hero,
              target: enemy,
              lethal: true,
              volley: 'spell',
            ),
          );
          await p.participantCommand(
            board,
            findToken(state, enemy),
            'toggleDead',
          );
        }
        expect(group['firstKillTrace']['deaths'], hasLength(2));
        await p.finishEncounter(board, automatic: true, random: Random(4));
        final reward = (group['rewards'] as List).single as Map;
        expect(reward['firstKill'], isNull);
        expect(group['firstKillReviews'], hasLength(1));
        expect(
          jsonEncode(p.initiativeSnapshot()),
          isNot(contains('firstKillReviews')),
        );
        final old = int.parse(state.expController.text);
        showDialog<void>(
          context: state.context,
          builder: (_) => AlertDialog(content: p.firstKillReviews(board)),
        );
        await settle(tester);
        await click(tester, find.textContaining('Prima morte ·'));
        await click(tester, find.byKey(const ValueKey('first-kill-confirm')));
        expect(reward['firstKill']['grade'], 3);
        expect(reward['firstKill']['actors'], [hero]);
        expect(int.parse(state.expController.text) - old, 175);
        expect(group['firstKillReviews'], isEmpty);
        Navigator.of(state.context as BuildContext).pop();
        await settle(tester);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets('allenamento, bozza e ruolo non Master non generano premi', (
    tester,
  ) async {
    final (state, p) = await mountFight(tester);
    try {
      for (final mode in ['training', 'draft', 'player']) {
        state.modalitaMaster = mode != 'player';
        start(state, p, training: mode == 'training', draft: mode == 'draft');
        final group = state.masterInitiativeGroups.first as Map;
        expect(group['firstKillTrace'], isNull, reason: mode);
      }
    } finally {
      await closeFixture(tester, p);
    }
  });

  testWidgets(
    'fusione senza ordine comune, un solo premio sulle due istanze e scelta Master',
    (tester) async {
      final (state, p) = await mountFight(tester);
      try {
        start(state, p);
        final hero = p.ownerTag();
        final firstInstance = findToken(state, 'Bestia')['fightInstanceId'];
        p.rewardCombatResult(hit(state, 'first', hero, lethal: true));
        await p.participantCommand(
          board,
          findToken(state, 'Bestia'),
          'toggleDead',
        );
        p.addOrdinaryEncounterForTest();
        final next = state.selectedMasterInitiativeGroupId as String;
        final second = state.masterInitiativeGroups.last as Map;
        second['name'] = 'Il passaggio';
        state.masterInitiativeTokens
          ..clear()
          ..addAll([token('Volpe'), token('Drago', enemy: true, grade: 4)]);
        p.recordCurrentEncounter();
        p.startFight(next);
        final otherInstance = findToken(state, 'Drago')['fightInstanceId'];
        expect(firstInstance, isNot(otherInstance));
        p.rewardCombatResult(
          hit(state, 'second', 'Volpe', target: 'Drago', lethal: true)
            ..['encounterId'] = next,
        );
        await p.participantCommand(
          next,
          findToken(state, 'Drago'),
          'toggleDead',
        );
        final merge = p.mergeEncountersForTest(board);
        await settle(tester);
        await click(tester, find.text('Il passaggio'));
        await click(tester, find.text('Unisci'));
        await merge;
        final group = state.masterInitiativeGroups.first as Map;
        final trace = group['firstKillTrace'] as Map;
        expect(trace['uncertainOrder'], isTrue);
        expect(
          trace['fights'],
          unorderedEquals([firstInstance, otherInstance]),
        );
        expect(trace['deaths'], hasLength(2));
        expect(second['firstKillTrace'], isNull);
        final finish = p.finishEncounter(board, random: Random(11));
        await settle(tester);
        await click(tester, find.byKey(const ValueKey('first-kill-review')));
        expect(
          tester
              .widget<FilledButton>(
                find.byKey(const ValueKey('first-kill-confirm')),
              )
              .onPressed,
          isNull,
        );
        await click(tester, find.text('Bestia · Grado II'));
        await click(tester, find.byKey(const ValueKey('first-kill-confirm')));
        await click(tester, find.text('Termina, tira i Drop e assegna EXP'));
        await finish;
        final ticket = (group['rewards'] as List).single['firstKill'];
        expect(
          ticket['fights'],
          unorderedEquals([firstInstance, otherInstance]),
        );
        expect(ticket['grade'], 2);
        expect(ticket['actors'], [hero]);
        expect(ticket['instances'][hero], firstInstance);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets(
    'scudo e difesa non stimano danni prevenuti. Il Master inserisce solo la quantità effettiva',
    (tester) async {
      final (state, p) = await mountFight(tester);
      try {
        start(state, p);
        final hero = p.ownerTag();
        final group = state.masterInitiativeGroups.first as Map;
        p.rewardCombatResult(
          hit(state, 'defender', 'Bestia', target: hero)
            ..['defenseHelpersContributions'] = [
              {'sourceTag': 'Bruma', 'id': 'guard', 'bonus': 30},
            ],
        );
        p.rewardCombatResult(hit(state, 'kill', hero, lethal: true));
        await p.participantCommand(
          board,
          findToken(state, 'Bestia'),
          'toggleDead',
        );
        final finish = p.finishEncounter(board, random: Random(9));
        await settle(tester);
        await click(tester, find.byKey(const ValueKey('first-kill-review')));
        expect(find.text('Protezioni da verificare'), findsOneWidget);
        await click(tester, find.text('Protezioni da verificare'));
        final field = find.byKey(const ValueKey('first-kill-protection-Bruma'));
        await tester.ensureVisible(field);
        await tester.enterText(field, '16');
        await settle(tester);
        expect(find.text('Protezioni 16'), findsOneWidget);
        await click(tester, find.byKey(const ValueKey('first-kill-confirm')));
        await click(tester, find.text('Termina, tira i Drop e assegna EXP'));
        await finish;
        final ticket = (group['rewards'] as List).single['firstKill'];
        expect(ticket['actors'], [hero, 'Bruma']);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
}
