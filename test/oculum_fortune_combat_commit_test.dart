import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'package:oculum/widgets/oculum_attack_planner.dart';

import 'oculum_escape_provoker_test.dart' as fixtures;
import 'oculum_october27_resources_test.dart' show closeFixture;

class _FixedOpposedDie implements Random {
  _FixedOpposedDie(this.value);

  final int value;

  @override
  int nextInt(int max) => value % max;

  @override
  bool nextBool() => nextInt(2) == 1;

  @override
  double nextDouble() => nextInt(100) / 100;
}

class _FortuneCombatTransport extends OculumRealtimeService {
  _FortuneCombatTransport()
    : super(
        roomId: 'fortune-commit',
        playerName: 'Defender',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      );

  @override
  bool get isConnected => true;

  final sent = <(String, Map<String, dynamic>)>[];

  @override
  Future<bool> sendCombatEvent(
    String event,
    Map<String, dynamic> payload,
  ) async {
    sent.add((event, Map<String, dynamic>.from(payload)));
    return true;
  }
}

Future<(dynamic, OculumPerformanceProbe, _FortuneCombatTransport)> _mount(
  WidgetTester tester,
) async {
  final (state, p) = await fixtures.mountFight(tester);
  state.fortuna = 3;
  state.proponiFortunaDopoTiro = true;
  state.modalitaMaster = false;
  state.isMasterHost = false;
  state.sonoCoMaster = false;
  state.livelloController.text = '0';
  state.oculumController.text = '0';
  state.currentOculumController.text = '0';
  state.activeStructuredEffects.clear();
  state.activeConditions.clear();
  state.titoli.clear();
  state.arti.clear();
  state.skills.clear();
  state.inventario.clear();
  p.invalidateDerivedCaches();
  final transport = _FortuneCombatTransport();
  state.realtimeService = transport;
  state.realtimeVisibleInitiativeSnapshot = <String, dynamic>{
    'encounterId': 'fortune-fight',
    'campaignId': state.activeCampaignId,
    'round': 1,
    'activeIndex': 0,
    'tokens': [
      <String, dynamic>{
        'id': p.ownerTag(),
        'sheetTag': p.ownerTag(),
        'name': 'Defender',
        'status': 'active',
        'currentHp': 100,
        'maxHp': 100,
        'actionUsed': false,
        'reactionMax': 1,
        'reactionUsed': 0,
      },
    ],
  };
  // The authenticated attacker is deliberately absent from the turn snapshot.
  state.realtimeUsers = <Map<String, dynamic>>[
    {
      'sessionId': 'late-attacker-session',
      'activeSheetTag': 'LATE-ATTACKER',
      'role': 'player',
    },
  ];
  return (state, p, transport);
}

Map<String, dynamic> _receiveAttack(
  dynamic state,
  OculumPerformanceProbe p,
  String id, {
  int attack = 10,
  int damage = 0,
  int natural = 10,
}) {
  p.receiveCombat('combat_attack', {
    'id': id,
    'scope': p.permissionScope,
    'campaignId': state.activeCampaignId,
    'encounterId': 'fortune-fight',
    'sessionId': 'late-attacker-session',
    'senderTag': 'LATE-ATTACKER',
    'senderRole': 'player',
    'sourceTag': 'LATE-ATTACKER',
    'sourceName': 'Late attacker',
    'targetTag': p.ownerTag(),
    'targetName': 'Defender',
    'choice': 'vc',
    'attack': attack,
    'natural': natural,
    'damage': damage,
    'element': 'fisico',
    'level': 0,
    'grade': 0,
    'difficulty': 'normale',
  });
  final request = state.onlineCombatRequests[id];
  expect(request, isNotNull, reason: 'Presence authenticates the late source.');
  return request as Map<String, dynamic>;
}

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  // The Oculum background keeps animating. Wait for this dialog's contents,
  // rather than waiting for every scheduled frame in the application to stop.
  await tester.pump();
  for (var attempt = 0; attempt < 20 && finder.evaluate().isEmpty; attempt++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump(const Duration(milliseconds: 400));
  expect(finder, findsOneWidget);
}

Future<void> _openCounterRoll(
  WidgetTester tester,
  dynamic state,
  OculumPerformanceProbe p,
) async {
  // Exercise the actual free-reaction control and planner, rather than a
  // prepared roll or a unit copy of the authorization predicate.
  showDialog<void>(
    context: state.context,
    builder: (_) => AlertDialog(
      content: SizedBox(
        width: 1000,
        height: 600,
        child: SingleChildScrollView(child: p.combatRequestsPanel()),
      ),
    ),
  );
  final reaction = find.widgetWithText(
    FilledButton,
    'Reazione gratuita · contrattacco critico',
  );
  await _waitFor(tester, reaction);
  await tester.ensureVisible(reaction);
  await tester.tap(reaction);
  await _waitFor(tester, find.byType(OculumAttackPlanner));
  await tester.tap(find.text('Dichiara e tira'));
  await _waitFor(tester, find.text('Continua senza spendere'));
}

Future<void> _confirmLuck(WidgetTester tester, int spend) async {
  for (var index = 0; index < spend; index++) {
    await tester.tap(find.byTooltip('Aumenta spesa'));
    await tester.pump();
  }
  await tester.tap(
    find.text(spend == 0 ? 'Continua senza spendere' : 'Spendi $spend'),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  for (final (chaos, celestial, expectedLoss) in [
    (false, 'nessuna', 30),
    (true, 'nessuna', 40),
    (false, 'lunare', 40),
  ]) {
    testWidgets(
      'Friendly fire resolves affinity $chaos/$celestial at zero Life',
      (tester) async {
        final (state, p, _) = await _mount(tester);
        final sheet = state.schedePersonaggio[state.schedaCorrente] as Map;
        // The independent 50% Life awakening can restore Life after the hit.
        // This test measures team resistance before verifying non-lethal KO.
        sheet['partialAwakeningHalfHpTriggered'] = true;
        final runtime = sheet['planarRuntime'] as Map;
        runtime['identityFateChaos'] = 'Fato';
        runtime['identityCelestial'] = 'nessuna';
        state.resilienzaController.text = '20';
        state.currentResilienzaController.text = '20';
        state.volontaController.text = '0';
        state.currentVolontaController.text = '0';
        state.materiaController.text = '0';
        state.currentMateriaController.text = '0';
        state.currentHpController.text = '90';
        state.hpTempController.text = '0';
        state.scudoController.text = '0';
        state.scudoOculumController.text = '0';
        state.schivataOculumRiduzionePronta = 0;
        // At level zero Luck comes from Karma and the spendable reserve.
        // It ignores stat.valore, so _mount's three points could still trigger
        // a random dodge or a 1d4 reduction in this team-resistance test.
        state.fortuna = 0;
        state.karmaController.text = '0';
        for (final dynamic stat in state.hiddenEyeStats) {
          if (const {'riflessi', 'resistenza'}.contains(stat.id)) {
            // The damage path restores default subtrait unlocks. Keep their
            // derived totals below zero to isolate the team resistance.
            stat.valore = -1000;
          }
        }
        p.invalidateDerivedCaches();
        expect(p.subtraitValue('fortuna'), 0);
        expect(p.subtraitValue('resistenza'), lessThanOrEqualTo(0));
        expect(p.subtraitValue('riflessi'), lessThanOrEqualTo(0));
        final tokens =
            state.realtimeVisibleInitiativeSnapshot['tokens'] as List;
        (tokens.single as Map)['fightTeamId'] = 'yellow';
        tokens.add(<String, dynamic>{
          'id': 'LATE-ATTACKER',
          'sheetTag': 'LATE-ATTACKER',
          'name': 'Attacker',
          'status': 'ready',
          'side': 'enemy',
          'fightTeamId': 'yellow',
          'fightChaos': chaos,
          'fightCelestial': celestial,
        });
        final first = _receiveAttack(
          state,
          p,
          'friendly-soft',
          attack: 30,
          damage: 40 + p.defenseTotal(),
        );
        await tester.runAsync(
          () => p.resolveCombatDefense(first, 'cm', 20, natural: 10),
        );
        final receipt = first['damageReceipt'] as Map;
        expect(
          receipt['hpLost'],
          expectedLoss,
          reason: 'Resolved attack ${first['attack']}/${first['defense']} '
              'with damage ${first['damage']} and receipt $receipt. '
              'Recent log: ${(state.logEventi as List).take(12).toList()}',
        );
        state.statoForzaPronto = true;
        final lethal = _receiveAttack(
          state,
          p,
          'friendly-critical',
          attack: 120,
          damage: 500,
          natural: 20,
        );
        await tester.runAsync(
          () => p.resolveCombatDefense(lethal, 'cm', 0, natural: 10),
        );
        expect(state.currentHpController.text, '0');
        expect(state.personaggioCaduto, true);
        expect(state.feriteMorte, 0);
        expect(state.statoForzaPronto, true);
        expect(
          state.schedePersonaggio[state.schedaCorrente]['friendlyFireDowned'],
          true,
        );
        await closeFixture(tester, p);
      },
    );
  }

  testWidgets('A blocked pet summon spends neither Action nor Skill cost', (
    tester,
  ) async {
    final (state, p) = await fixtures.mountFight(tester);
    final owner = state.schedePersonaggio[state.schedaCorrente] as Map;
    owner['patalpaSummonCooldownFightsRemaining'] = 2;
    final cooldown = OculumAbilityCooldown(amount: 3);
    state.currentVolontaController.text = '9';
    final form = CharacterSkillForm(
      costoStrutturato: OculumSkillCost(
        resource: 'volonta',
        amountExpression: '1',
      ),
      cooldownStrutturato: cooldown,
      effettiStrutturati: [
        OculumStructuredEffect(
          type: 'evocazione',
          target: 'patalpa_compagno',
          valueExpression: '1',
        ),
      ],
    );
    expect(await p.useConfiguredForTest(form), isFalse);
    expect(state.currentVolontaController.text, '9');
    expect(cooldown.ready, isTrue);
    expect(
      (state.masterInitiativeTokens as List).any(
        (dynamic token) => token['actionUsed'] == true,
      ),
      isFalse,
    );
    expect(state.schedePersonaggio, hasLength(1));
    await closeFixture(tester, p);
  });

  testWidgets(
    'Piranha skill creates a team pet with no Skill and enforces live capacity',
    (tester) async {
      final (state, p) = await fixtures.mountFight(tester);
      final tokens = state.masterInitiativeTokens as List;
      final owner =
          tokens.firstWhere(
                (dynamic token) => token['sheetTag'] == p.ownerTag(),
              )
              as Map;
      owner['fightTeamId'] = 'yellow';
      owner['fightInstanceId'] = 'fish-fight';
      final piranha = OculumStructuredEffect(
        type: 'costrutto',
        target: 'Piranha minore',
        valueExpression: '3',
        duration: '1',
      );
      List<Map> pets() => (state.schedePersonaggio as List)
          .whereType<Map>()
          .where((sheet) => sheet['summonKind'] == 'piranha_minore')
          .toList();
      p.applyEffects([piranha]);
      p.applyEffects([piranha]);
      await tester.pump();
      expect(pets(), hasLength(2));
      expect(pets().map((pet) => pet['skills']), everyElement(isEmpty));
      final participants = tokens.where(
        (dynamic token) => token['summonKind'] == 'piranha_minore',
      );
      expect(participants, hasLength(2));
      expect(
        participants.map((dynamic token) => token['fightTeamId']),
        everyElement('yellow'),
      );
      expect(
        await p.useConfiguredForTest(
          CharacterSkillForm(effettiStrutturati: [piranha]),
        ),
        isFalse,
      );
      pets().first['currentHp'] = '0';
      p.applyEffects([piranha]);
      await tester.pump();
      expect(pets(), hasLength(3));
      await closeFixture(tester, p);
    },
  );

  testWidgets('Cancelling a staged attack preserves pending defense bonuses', (
    tester,
  ) async {
    final (state, p, transport) = await _mount(tester);
    final snapshot = state.realtimeVisibleInitiativeSnapshot as Map;
    final owner = Map<String, dynamic>.from((snapshot['tokens'] as List).single)
      ..['side'] = 'party'
      ..['fightInstanceId'] = 'defender-instance'
      ..['pendingFastReactionConsequenceBonus'] = 5;
    snapshot['tokens'] = <Map<String, dynamic>>[
      owner,
      {
        'id': 'LATE-ATTACKER',
        'sheetTag': 'LATE-ATTACKER',
        'name': 'Attacker',
        'side': 'enemy',
        'status': 'active',
        'fightInstanceId': 'attacker-instance',
        'currentHp': 100,
        'maxHp': 100,
      },
    ];
    final sheet = state.schedePersonaggio[state.schedaCorrente] as Map;
    final senka = <String, dynamic>{'stepRollBonus': 5};
    (sheet['planarRuntime'] as Map)['senka'] = senka;
    sheet['combatConcentrationPending'] = true;
    state.proponiFortunaDopoTiro = false;
    state.fortuna = 0;
    state.fatePactUsed = true;
    state.ispirazioniController.text = '0';
    state.superIspirazioniController.text = '0';
    state.ispirazioniOculumController.text = '0';
    p.setSheetRollRandom(natural: _FixedOpposedDie(7));
    final proposal = <String, dynamic>{
      'id': 'cancelled-defense',
      'attackGroupId': 'cancelled-attack',
      'scope': p.permissionScope,
      'campaignId': state.activeCampaignId,
      'encounterId': 'fortune-fight',
      'sessionId': 'late-attacker-session',
      'senderTag': 'LATE-ATTACKER',
      'senderRole': 'player',
      'sourceTag': 'LATE-ATTACKER',
      'sourceName': 'Attacker',
      'sourceFightInstance': 'attacker-instance',
      'targetTag': p.ownerTag(),
      'targetFightInstance': 'defender-instance',
      'choice': 'vc',
      'element': 'fisico',
      'attack': -10,
      'difficulty': 'normale',
      'comparison': 'roll',
      'opposedRollReviewStage': 'proposal',
    };
    p.receiveCombat('combat_scout', proposal);
    final draft =
        state.onlineCombatRequests[proposal['id']] as Map<String, dynamic>;
    await p.defendCombat(draft, 'cm');
    expect(
      transport.sent.where((e) => e.$2['opposedRollReviewStage'] == 'defense'),
      hasLength(1),
    );
    expect(draft['concentrationDefenseBonus'], isNotNull);
    p.receiveCombat('combat_scout', {
      ...proposal,
      'opposedRollReviewStage': 'cancel',
    });
    expect(draft['status'], 'cancelled');
    expect(owner['pendingFastReactionConsequenceBonus'], 5);
    expect(senka['stepRollBonus'], 5);
    expect(sheet['combatConcentrationPending'], true);
    expect(transport.sent.where((e) => e.$1 == 'combat_defense'), isEmpty);
    await closeFixture(tester, p);
  });

  for (final stale in ['none', 'fight', 'sheet', 'outside']) {
    testWidgets('Manifestazione con bonus +3 attende la difesa ($stale)', (
      tester,
    ) async {
      final (state, p, transport) = await _mount(tester);
      final snapshot = state.realtimeVisibleInitiativeSnapshot as Map;
      final owner = (snapshot['tokens'] as List).single as Map;
      owner.addAll(<String, dynamic>{
        'side': 'party',
        'pendingReactionRollBonus': 3,
        'fightInstanceId': 'same',
      });
      snapshot['fightStarted'] = true;
      snapshot['round'] = 6;
      snapshot['fightInstanceId'] = 'same';
      const target = 'MOSCERINO';
      (snapshot['tokens'] as List).add(<String, dynamic>{
        'id': target,
        'sheetTag': target,
        'side': 'enemy',
        'name': 'Moscerino',
        'status': 'ready',
        'currentHp': 1,
        'maxHp': 48,
        'fightInstanceId': 'same',
      });
      state.realtimeUsers = <Map<String, dynamic>>[
        {
          'sessionId': 'master-session',
          'activeSheetTag': target,
          'role': 'master',
          'opposedRollReview': true,
        },
      ];
      state.updateOculumHomeUi(() {
        state.datiCaricati = true;
        state.proponiFortunaDopoTiro = false;
        state.ispirazioniController.text = '0';
        state.superIspirazioniController.text = '0';
        state.ispirazioniOculumController.text = '0';
        state.fortuna = 0;
        state.fatePactUsed = true;
      });
      final manifestation = (state.hiddenEyeStats as List)
          .whereType<HiddenEyeStat>()
          .singleWhere((s) => s.id == 'manifestazione_potere');
      manifestation.valore += 9 - p.subtraitValue(manifestation.id);
      p.invalidateDerivedCaches();
      p.setSheetRollRandom(natural: _FixedOpposedDie(18));
      await tester.pump();
      unawaited(p.planAttack());
      await _waitFor(tester, find.byType(OculumAttackPlanner));
      final option = find.descendant(
        of: find.byType(OculumAttackPlanner),
        matching: find.textContaining('Manifestazione del Potere'),
      );
      await tester.ensureVisible(option.first);
      await tester.tap(option.first);
      await tester.pump();
      await tester.tap(find.text('Dichiara e tira'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final proposal = transport.sent
          .singleWhere((e) => e.$2['opposedRollReviewStage'] == 'proposal')
          .$2;
      expect(proposal['choice'], 'manifestazione_potere');
      expect(proposal['attack'], 31);
      final early = transport.sent
          .where(
            (e) => e.$1 == 'combat_help' && e.$2['helpMode'] == 'turn_resource',
          )
          .expand((e) => (e.$2['turnResourceSpends'] as List).whereType<Map>());
      // Mirror the Master's automatic turn transition if the action leaked.
      if (early.any((r) => r['resource'] == 'azione')) {
        snapshot['activeIndex'] = 1;
      }
      if (stale == 'fight') {
        snapshot['fightInstanceId'] = 'other';
        (snapshot['tokens'] as List).last['fightInstanceId'] = 'other';
      }
      if (stale == 'sheet' || stale == 'outside') {
        final next = Map<String, dynamic>.from(p.snapshot())
          ..['id'] = 'SecondOcu:3690PWR2'
          ..['sheetTag'] = 'SecondOcu:3690PWR2'
          ..['nome'] = 'Secondo';
        state.schedePersonaggio.add(next);
        if (stale == 'sheet') {
          (snapshot['tokens'] as List).add(<String, dynamic>{
            'id': next['sheetTag'],
            'sheetTag': next['sheetTag'],
            'name': 'Secondo',
            'side': 'party',
            'status': 'ready',
            'fightInstanceId': 'same',
          });
          state.realtimeEncounterSnapshots = <Map<String, dynamic>>[
            Map<String, dynamic>.from(snapshot),
          ];
        }
        state.datiCaricati = false;
        await p.switchOwnedSheet(1);
        final revoked = transport.sent
            .singleWhere((e) => e.$2['opposedRollReviewStage'] == 'cancel')
            .$2;
        expect(revoked['id'], proposal['id']);
        expect(revoked['senderTag'], proposal['sourceTag']);
        expect(revoked['encounterId'], proposal['encounterId']);
        expect(p.ownerTag(), isNot(proposal['sourceTag']));
      }
      p.receiveCombat('combat_scout', {
        ...proposal,
        'senderTag': target,
        'senderRole': 'master',
        'sessionId': 'master-session',
        'opposedRollReviewStage': 'defense',
        'defense': 20,
        'attackAdjustment': 0,
        'comparison': 'roll',
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final attacks = transport.sent.where((e) => e.$1 == 'combat_attack');
      final revoked = transport.sent.where(
        (e) => e.$2['opposedRollReviewStage'] == 'cancel',
      );
      expect(attacks, hasLength(stale == 'none' ? 1 : 0));
      expect(revoked, hasLength(stale == 'none' ? 0 : 1));
      expect(early, isEmpty);
      expect(state.pendingOnlineCombatTurnResourceSpends, isEmpty);
      if (stale == 'none') {
        final finalHit = attacks.single.$2;
        expect(finalHit['id'], proposal['id']);
        expect(finalHit['attack'], proposal['attack']);
        expect(finalHit['opposedRollFinal'], true);
        final paid = (finalHit['turnResourceSpends'] as List).whereType<Map>();
        expect(
          paid.map((cost) => cost['resource']),
          orderedEquals(['azione', 'reaction_roll_bonus']),
        );
        expect(paid.last['amount'], 3);
        expect(owner['reactionUsed'], 0);
      }
      await closeFixture(tester, p);
    });
  }

  for (final turnChanges in [false, true]) {
    testWidgets(
      turnChanges
          ? 'A staged attack cannot land after the turn changes'
          : 'A mixed opposed attack rerolls its shared die before any hit',
      (tester) async {
        final (state, p, transport) = await _mount(tester);
        final snapshot = state.realtimeVisibleInitiativeSnapshot as Map;
        final owner =
            Map<String, dynamic>.from((snapshot['tokens'] as List).single)
              ..['side'] = 'party'
              ..['pendingReactionRollBonus'] = 3
              ..['pendingFastReactionRollBonus'] = 2
              ..['fightInstanceId'] = 'source-instance';
        final defenders = ['TARGET-A', 'TARGET-B'];
        snapshot['tokens'] = <Map<String, dynamic>>[
          owner,
          for (final tag in defenders)
            {
              'id': tag,
              'sheetTag': tag,
              'name': tag,
              'side': 'enemy',
              'status': 'active',
              'fightInstanceId': '$tag-instance',
              'currentHp': 100,
              'maxHp': 100,
            },
        ];
        state.realtimeUsers = <Map<String, dynamic>>[
          for (final tag in defenders)
            {
              'sessionId': '$tag-session',
              'activeSheetTag': tag,
              'role': 'player',
              'opposedRollReview': true,
            },
        ];
        state.updateOculumHomeUi(() {
          state.paginaCorrente = 0;
          state.activeGameMod = '';
          state.temiOldSchool = false;
          state.nuovoDesignOculum = 'cattedrale';
          state.referenceSheetSection = 'general';
          state.datiCaricati = true;
          state.proponiFortunaDopoTiro = false;
          state.ispirazioniController.text = '1';
          state.superIspirazioniController.text = '0';
          state.ispirazioniOculumController.text = '0';
          state.fortuna = 0;
          state.fatePactUsed = turnChanges;
          if (!turnChanges) p.chooseChaos(true);
        });
        p.setSheetRollRandom(
          natural: _FixedOpposedDie(7),
          rescue: _FixedOpposedDie(19),
        );
        await tester.pump();

        unawaited(p.planAttack(minimum: 2, maximum: 2));
        await _waitFor(tester, find.byType(OculumAttackPlanner));
        final additionalTarget = find.widgetWithText(
          CheckboxListTile,
          'TARGET-B',
        );
        await tester.ensureVisible(additionalTarget);
        await tester.tap(additionalTarget);
        await tester.pump();
        await tester.tap(find.text('Dichiara e tira'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        final proposals = {
          for (final (event, data) in transport.sent)
            if (event == 'combat_scout' &&
                data['opposedRollReviewStage'] == 'proposal')
              data['targetTag']: data,
        };
        Iterable<Map<String, dynamic>> attacks() => transport.sent
            .where((e) => e.$1 == 'combat_attack')
            .map((e) => e.$2);
        expect(proposals.keys, unorderedEquals(defenders));
        expect(
          transport.sent.where((e) => e.$2['turnResourceSpends'] != null),
          isEmpty,
        );
        await p.flushTurnResourceSpends();
        expect(
          transport.sent.where((e) => e.$2['turnResourceSpends'] != null),
          isEmpty,
        );
        expect(attacks(), isEmpty);
        final review = find.byKey(const ValueKey('sheet_roll_review'));

        void respond(String target, int adjustment, {String? sessionOwner}) {
          final proposal = proposals[target]!;
          p.receiveCombat('combat_scout', {
            ...proposal,
            'sessionId': '${sessionOwner ?? target}-session',
            'senderRole': 'player',
            'senderTag': target,
            'opposedRollReviewStage': 'defense',
            'defense': (proposal['attack'] as int) + adjustment,
            'attackAdjustment': 0,
            'comparison': 'roll',
          });
        }

        respond('TARGET-A', -20);
        respond('TARGET-B', 2, sessionOwner: 'TARGET-A');
        await tester.pump();
        expect(review, findsNothing);
        expect(attacks(), isEmpty);

        // Changing identity while awaiting a defense cannot unlock a Fate
        // reroll on the original Chaos attack.
        if (!turnChanges) p.chooseChaos(false);
        respond('TARGET-B', 2);
        await tester.pump();
        expect(review, findsWidgets);
        expect(
          find.descendant(of: review, matching: find.text('Patto del Fato')),
          findsNothing,
        );
        expect(attacks(), isEmpty);
        if (turnChanges) {
          snapshot['activeIndex'] = 1;
          tester
              .widget<TextButton>(
                find.widgetWithText(TextButton, 'Conferma tiro').first,
              )
              .onPressed!();
          await tester.pump(const Duration(milliseconds: 500));
          expect(attacks(), isEmpty);
          expect(state.ispirazioniController.text, '1');
          expect(state.pendingOnlineCombatTurnResourceSpends, isEmpty);
          expect(
            transport.sent.where((e) => e.$2['turnResourceSpends'] != null),
            isEmpty,
          );
          expect(
            transport.sent.where(
              (e) => e.$2['opposedRollReviewStage'] == 'cancel',
            ),
            hasLength(2),
          );
          await closeFixture(tester, p);
          return;
        }
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Ispirazione').first,
            )
            .onPressed!();
        await tester.pump();
        final confirm = find.widgetWithText(TextButton, 'Conferma tiro');
        if (confirm.evaluate().isNotEmpty) {
          tester.widget<TextButton>(confirm.first).onPressed!();
        }
        await tester.pump(const Duration(milliseconds: 500));

        expect(attacks(), hasLength(2));
        final paid = attacks().expand(
          (a) => (a['turnResourceSpends'] as List? ?? []).whereType<Map>(),
        );
        expect(
          paid.map((v) => v['resource']),
          unorderedEquals([
            'azione',
            'reaction_roll_bonus',
            'fast_reaction_roll_bonus',
          ]),
        );
        expect(state.pendingOnlineCombatTurnResourceSpends, isEmpty);
        expect(
          attacks().map((packet) => packet['targetTag']),
          unorderedEquals(defenders),
        );
        expect(attacks().map((packet) => packet['natural']), everyElement(20));
        expect(
          attacks().map((packet) => packet['opposedRollFinal']),
          everyElement(true),
        );
        expect(
          attacks().map((packet) => packet['attackGroupId']).toSet(),
          hasLength(1),
        );
        expect(state.ispirazioniController.text, '0');
        await closeFixture(tester, p);
      },
    );
  }

  for (final spend in [0, 1]) {
    testWidgets(
      'Luck confirmation keeps the authenticated late counter target ($spend spent)',
      (tester) async {
        final (state, p, transport) = await _mount(tester);
        final request = _receiveAttack(state, p, 'late-counter-$spend');
        await tester.runAsync(
          () => p.resolveCombatDefense(request, 'cm', 100, natural: 10),
        );
        expect(request['status'], 'resolved');
        expect(request['freeReaction'], true);
        expect(p.attackTargetTags(), isEmpty);
        transport.sent.clear();
        await _openCounterRoll(tester, state, p);
        expect(request['reactionUsed'], true);
        final claimedId = request['counterAttackId'];
        await _confirmLuck(tester, spend);

        final attacks = transport.sent.where((e) => e.$1 == 'combat_attack');
        expect(attacks, hasLength(1));
        expect(attacks.single.$2['id'], claimedId);
        expect(attacks.single.$2['targetTag'], 'LATE-ATTACKER');
        expect(attacks.single.$2['reactionOf'], request['id']);
        expect(attacks.single.$2['forcedCritical'], true);
        expect(state.fortuna, 3 - spend);
        final actor = state.realtimeVisibleInitiativeSnapshot['tokens'].single;
        expect(actor['actionUsed'], false);
        expect(actor['reactionUsed'], 0);
        await closeFixture(tester, p);
      },
    );
  }

  for (final revoked in [
    'removed',
    'replaced',
    'reaction revoked',
    'target fled',
  ]) {
    testWidgets(
      'Luck cannot commit a late counter whose authorization is $revoked',
      (tester) async {
        final (state, p, transport) = await _mount(tester);
        final request = _receiveAttack(state, p, 'revoked-counter');
        await tester.runAsync(
          () => p.resolveCombatDefense(request, 'cm', 100, natural: 10),
        );
        transport.sent.clear();
        await _openCounterRoll(tester, state, p);
        if (revoked == 'removed') {
          state.onlineCombatRequests.remove(request['id']);
        } else if (revoked == 'replaced') {
          state.onlineCombatRequests[request['id']] = Map<String, dynamic>.from(
            request,
          );
        } else if (revoked == 'reaction revoked') {
          request['freeReaction'] = false;
        } else {
          state.realtimeVisibleInitiativeSnapshot['tokens']
              .add(<String, dynamic>{
                'id': 'LATE-ATTACKER',
                'sheetTag': 'LATE-ATTACKER',
                'name': 'Late attacker',
                'status': 'fled',
              });
        }
        await _confirmLuck(tester, 1);

        expect(state.fortuna, 3);
        expect(transport.sent.where((e) => e.$1 == 'combat_attack'), isEmpty);
        expect(
          (state.logEventi as List).where(
            (event) => '$event'.contains('[FORTUNA MAGICA] Attacco'),
          ),
          isEmpty,
        );
        await closeFixture(tester, p);
      },
    );
  }

  for (final change in ['unchanged', 'removed', 'replaced']) {
    testWidgets(
      'defense Luck validates the exact pending request after the popup ($change)',
      (tester) async {
        final (state, p, transport) = await _mount(tester);
        // High attack and zero damage avoid unrelated critical rewards and
        // damage-layer randomness while retaining the real defense pipeline.
        final request = _receiveAttack(
          state,
          p,
          'defense-identity',
          attack: 10000000,
        );
        transport.sent.clear();
        final hpBefore = p.currentHp();
        final defending = p.defendCombat(request, 'cm');
        await _waitFor(tester, find.text('Continua senza spendere'));
        if (change == 'removed') {
          state.onlineCombatRequests.remove(request['id']);
        } else if (change == 'replaced') {
          state.onlineCombatRequests[request['id']] = Map<String, dynamic>.from(
            request,
          );
        }
        await _confirmLuck(tester, 1);
        await defending;

        expect(state.fortuna, change == 'unchanged' ? 2 : 3);
        expect(
          request['status'],
          change == 'unchanged' ? 'resolved' : 'pending',
        );
        expect(request['defense'], change == 'unchanged' ? isNotNull : isNull);
        expect(
          transport.sent.where((e) => e.$1 == 'combat_defense'),
          change == 'unchanged' ? hasLength(1) : isEmpty,
        );
        expect(p.currentHp(), hpBefore);
        if (change == 'replaced') {
          expect(
            state.onlineCombatRequests[request['id']]['status'],
            'pending',
          );
          expect(state.onlineCombatRequests[request['id']]['defense'], isNull);
        }
        await closeFixture(tester, p);
      },
    );
  }
}
