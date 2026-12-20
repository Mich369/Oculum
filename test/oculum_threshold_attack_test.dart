import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'package:oculum/widgets/oculum_attack_planner.dart';
import 'oculum_eiva_integration_test.dart' show openEivaForTest;
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

Future<(dynamic, OculumPerformanceProbe, CharacterSkill)> _setup(
  WidgetTester tester,
  String stat,
  int variant,
) async {
  final (s, p) = await mountFight(tester);
  s.skills.clear();
  s.inventario.clear();
  s.arti.clear();
  s.titoli.clear();
  s.activeStructuredEffects.clear();
  s.statThresholdReward = '';
  s.buffMalusRapidiController.clear();
  s.masterInitiativeActiveIndex = 0;
  s.masterInitiativeTokens.first['actionUsed'] = false;
  s.volontaController.text = '12';
  s.currentVolontaController.text = '12';
  s.materiaController.text = '10';
  s.currentMateriaController.text = '10';
  s.oculumController.text = '12';
  s.currentOculumController.text = '12';
  s.livelloController.text = '2';
  s.proponiFortunaDopoTiro = false;
  s.slotMachineRollsEnabled = false;
  s.datiCaricati = true;
  expect(p.grantThreshold(stat: stat, variant: variant), isTrue);
  final skill = s.skills.single as CharacterSkill;
  skill.equipaggiata = true;
  p.invalidateDerivedCaches();
  p.recordCurrentEncounter();
  return (s, p, skill);
}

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

class _Transport extends OculumRealtimeService {
  _Transport()
    : super(
        roomId: 'review-test',
        playerName: 'Defender',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = 'player';
  }
  @override
  bool get isConnected => true;

  final sent = <(String, Map<String, dynamic>)>[];
  @override
  Future<bool> sendCombatEvent(String event, Map<String, dynamic> data) async {
    sent.add((event, Map<String, dynamic>.from(data)));
    return true;
  }
}

void main() {
  for (final scenario in [
    'confirmed',
    'stale',
    'token removed',
    'no resources',
    'target changed',
    'turn changed',
    'read only',
  ]) {
    testWidgets('Schianto after opposed proposal — $scenario', (tester) async {
      final (s, p, skill) = await _setup(tester, 'volonta', 0);
      final room = _Transport();
      s.activeCampaignId = 'qa-isolated';
      s.modalitaMaster = false;
      s.isMasterHost = false;
      s.sonoCoMaster = false;
      s.realtimeService = room;
      final enc = s.selectedMasterInitiativeGroupId as String;
      final tokens = <Map<String, dynamic>>[
        for (final obj
            in s.masterInitiativeTokens as List<Map<String, dynamic>>)
          {...obj, 'fightInstanceId': 'unit-1', 'currentHp': 100, 'maxHp': 100},
      ];
      s.realtimeVisibleInitiativeSnapshot = <String, dynamic>{
        'encounterId': enc,
        'round': 1,
        'activeIndex': 0,
        'tokens': tokens,
        'fightStarted': true,
        'fightInstanceId': 'unit-1',
        'campaignId': s.activeCampaignId,
      };
      s.realtimeSelectedEncounterId = enc;
      s.realtimeUsers = <Map<String, dynamic>>[
        {
          'activeSheetTag': 'ENEMY',
          'sessionId': 'foe-1',
          'opposedRollReview': true,
          'role': 'player',
        },
      ];
      s.ispirazioniController.text = '0';
      s.superIspirazioniController.text = '0';
      s.ispirazioniOculumController.text = '0';
      s.fortuna = 0;
      s.fatePactUsed = true;
      s.proponiFortunaDopoTiro = false;
      final will = p.availableArtResource('volonta');
      final damage = p.damageTotal();
      final action = p.useCharacterSkill(skill);
      await _pump(tester);
      expect(find.byType(OculumAttackPlanner), findsOneWidget);
      if (scenario == 'token removed') tokens[1]['status'] = 'dead';
      if (scenario == 'target changed') tokens[1]['fightInstanceId'] = 'unit-2';
      if (scenario == 'turn changed') {
        s.realtimeVisibleInitiativeSnapshot['activeIndex'] = 1;
      }
      if (scenario == 'read only') {
        s.schedePersonaggio[0]['realtimeReadOnlyByMaster'] = true;
      }
      if (scenario == 'no resources') {
        s.currentVolontaController.text = '0';
        p.invalidateDerivedCaches();
      }
      await _tap(tester, find.text('Dichiara e tira'));
      for (var i = 0; i < 5; i++) {
        await _pump(tester);
      }
      final proposals = room.sent.where(
        (e) => e.$2['opposedRollReviewStage'] == 'proposal',
      );
      final packets = room.sent.where((e) => e.$1 == 'combat_attack');
      if (!{'confirmed', 'stale'}.contains(scenario)) {
        expect(proposals, isEmpty, reason: scenario);
        expect(packets, isEmpty);
        expect(tokens.first['actionUsed'], isNot(true));
        expect(skill.forme.first.cooldownStrutturato!.remaining, 0);
      } else {
        expect(proposals, hasLength(1), reason: '${room.sent} ${s.logEventi}');
        final proposal = proposals.single.$2;
        expect(proposal['abilityName'], skill.nome);
        expect(p.availableArtResource('volonta'), will);
        expect(skill.forme.first.cooldownStrutturato!.remaining, 0);
        expect(packets, isEmpty);
        if (scenario == 'stale') {
          s.realtimeVisibleInitiativeSnapshot['activeIndex'] = 1;
        }
        final reply = <String, dynamic>{
          ...proposal,
          'sessionId': 'foe-1',
          'senderRole': 'player',
          'senderTag': 'ENEMY',
          'opposedRollReviewStage': 'defense',
          'defense': 13,
          'attackAdjustment': 0,
          'comparison': 'roll',
        };
        p.receiveCombat('combat_scout', reply);
        p.receiveCombat('combat_scout', reply);
        for (var i = 0; i < 6; i++) {
          await _pump(tester);
        }
        final choice = find.text('Conferma tiro');
        if (choice.evaluate().isNotEmpty) await _tap(tester, choice.first);
        if (scenario == 'confirmed') {
          expect(packets, hasLength(1), reason: '${room.sent} ${s.logEventi}');
          final packet = packets.single.$2;
          expect(packet['opposedRollFinal'], true);
          expect(packet['damage'], damage + 20);
          expect(packet['sourceTag'], p.ownerTag());
          expect(p.availableArtResource('volonta'), will - 1);
          expect(skill.forme.first.cooldownStrutturato!.remaining, 6);
          expect(s.appliedOnlineCombatTurnResourceSpendIds, hasLength(1));
        } else {
          expect(packets, isEmpty);
          expect(p.availableArtResource('volonta'), will);
          expect(skill.forme.first.cooldownStrutturato!.remaining, 0);
        }
      }
      await action;
      s.realtimeService = null;
      await closeFixture(tester, p);
    });
  }

  testWidgets(
    'One opposed hit keeps defense, both shields and separate elemental resistance',
    (tester) async {
      final (s, p) = await mountFight(tester);
      s.skills.clear();
      s.arti.clear();
      s.inventario.clear();
      s.titoli.clear();
      s.fortuna = 0;
      s.resilienzaController.text = '30';
      s.currentResilienzaController.text = '30';
      s.currentHpController.text = '200';
      s.scudoOculumMaxController.text = '7';
      s.scudoOculumController.text = '7';
      s.scudoController.text = '200';
      for (final dynamic stat in s.hiddenEyeStats) {
        if (const {'resistenza', 'fortuna', 'riflessi'}.contains(stat.id)) {
          stat.valore = -100;
          stat.unlocked = true;
        }
      }
      p.invalidateDerivedCaches();
      expect(p.subtraitValue('resistenza'), lessThanOrEqualTo(0));
      final initialHp = p.currentHp();
      final defense = p.defense();
      final initialShield = p.shieldTotal();
      p.setIncomingDamagePreset('fisico', 'Immunità');
      p.setIncomingDamagePreset('perforante', 'Immunità');
      p.setIncomingDamagePreset('oculum', 'Immunità');
      Future<int> resolution(
        String id,
        String kind,
        String element,
        int amount,
      ) async {
        final incoming = <String, dynamic>{
          'id': id,
          'sourceTag': 'ENEMY',
          'sourceName': 'Enemy',
          'targetTag': p.ownerTag(),
          'targetName': 'Defender',
          'scope': p.permissionScope,
          'encounterId': s.selectedMasterInitiativeGroupId,
          'status': 'pending',
          'attack': 28,
          'natural': 10,
          'damage': amount,
          'choice': 'vc',
          'element': element,
          'level': 0,
          'grade': 0,
          'difficulty': 'normale',
          'thresholdAttack': kind,
          'baseAttack': false,
          'effects': [
            OculumStructuredEffect(
              id: 'threshold:$kind',
              type: 'danno',
              recipient: 'nemico',
              elementType: element,
              valueExpression: kind == 'strike' ? '20' : '10',
              bypassResistance: kind == 'strike',
            ).toJson(),
            if (kind == 'ray')
              OculumStructuredEffect(
                id: 'threshold:ray:magia',
                type: 'danno',
                recipient: 'nemico',
                elementType: 'magia',
                valueExpression: '30',
              ).toJson(),
          ],
        };
        s.onlineCombatRequests[id] = incoming;
        await tester.runAsync(
          () => p.resolveCombatDefense(incoming, 'cm', 18, natural: 10),
        );
        expect(incoming['status'], 'resolved');
        final receipt = incoming['damageReceipt'] as Map;
        expect(p.currentHp(), initialHp);
        if (kind == 'strike') expect(receipt['oculumShieldLost'], 7);
        final delta = initialShield - p.shieldTotal();
        await tester.runAsync(
          () => p.resolveCombatDefense(incoming, 'cm', 18, natural: 10),
        );
        expect(initialShield - p.shieldTotal(), delta);
        return readIntValue(receipt['shieldLost']) +
            readIntValue(receipt['oculumShieldLost']);
      }

      expect(await resolution('slam', 'strike', 'fisico', 55), 55 - defense);
      expect(await resolution('pierce', 'lever', 'perforante', 45), 0);
      expect(await resolution('echo', 'echo', 'oculum', 45), 0);
      final magic = ((65 - defense) * 30 / 65).round();
      expect(await resolution('first', 'ray', 'oculum', 65), magic);
      p.setIncomingDamagePreset('oculum', 'Normale');
      p.setIncomingDamagePreset('magia', 'Immunità');
      expect(
        await resolution('second', 'ray', 'oculum', 65),
        65 - defense - magic,
      );
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'An expired attack dialog cannot pay or launch into the next fight',
    (tester) async {
      final (s, p, skill) = await _setup(tester, 'volonta', 0);
      final initial = p.availableArtResource('volonta');
      final turn = p.combatTurnResources();
      final use = p.useCharacterSkill(skill);
      await _pump(tester);
      expect(find.byType(OculumAttackPlanner), findsOneWidget);
      s.masterInitiativeGroups.first['fightInstanceId'] = 'restarted';
      await _tap(tester, find.text('Dichiara e tira'));
      await use;
      expect(p.availableArtResource('volonta'), initial);
      expect(p.combatTurnResources(), turn);
      expect(skill.forme.first.cooldownStrutturato!.ready, isTrue);
      expect(s.onlineCombatRequests, isEmpty);
      await closeFixture(tester, p);
    },
  );
  testWidgets('Off the board the sheet keeps the old paid manual result', (
    tester,
  ) async {
    final (s, p, skill) = await _setup(tester, 'volonta', 0);
    s.masterInitiativeGroups.first['fightStarted'] = false;
    final initial = p.availableArtResource('volonta');
    final base = p.damageTotal();
    await p.useCharacterSkill(skill);
    expect(find.byType(OculumAttackPlanner), findsNothing);
    expect(s.risultato, contains('${base + 20} danni'));
    expect(p.availableArtResource('volonta'), initial - 1);
    expect(skill.forme.first.cooldownStrutturato!.remaining, 6);
    expect(s.onlineCombatRequests, isEmpty);
    await closeFixture(tester, p);
  });

  for (final (resource, variant, extra, element, cd) in [
    ('volonta', 0, 20, 'fisico', 6),
    ('materia', 2, 10, 'perforante', 5),
    ('oculum', 2, 15, 'oculum', 5),
    ('oculum', 0, 15, 'oculum', 4),
  ]) {
    testWidgets('Real attack, cost and cooldown: $resource / $variant', (
      tester,
    ) async {
      final (s, p, skill) = await _setup(tester, resource, variant);
      final initial = p.availableArtResource(resource);
      final base = p.damageTotal();
      final before = p.coreStats();
      final use = p.useCharacterSkill(skill);
      await _pump(tester);
      expect(find.byType(OculumAttackPlanner), findsOneWidget);
      expect(p.availableArtResource(resource), initial);
      await _tap(tester, find.text('Dichiara e tira'));
      final packet = await _attack(tester, s);
      await use;
      expect(packet['abilityName'], skill.nome);
      expect(packet['thresholdAttack'], skill.thresholdData['kind']);
      expect(packet['baseAttack'], false);
      expect(packet['element'], element);
      expect(packet['sourceWill'], before['volonta']);
      expect(
        packet['sourcePlanarStats'],
        [
          for (final k in ['volonta', 'materia', 'oculum', 'resilienza'])
            before[k]!,
        ].reduce((a, b) => a + b),
      );
      expect(packet['natural'], inInclusiveRange(1, 20));
      expect(
        packet['damage'],
        base * (skill.thresholdData['kind'] == 'ray' ? 2 : 1) + extra,
      );
      expect(packet['targetTag'], 'ENEMY');
      expect(packet['sourceTag'], p.ownerTag());
      expect(
        p.availableArtResource(resource),
        initial - (resource == 'oculum' ? 2 : 1),
      );
      expect(skill.forme.first.cooldownStrutturato!.remaining, cd);
      expect(s.appliedOnlineCombatTurnResourceSpendIds, hasLength(1));
      expect(s.masterInitiativeTokens.first['actionUsed'], isTrue);
      await p.useCharacterSkill(skill);
      expect(find.byType(OculumAttackPlanner), findsNothing);
      expect(s.onlineCombatRequests, hasLength(1));
      await closeFixture(tester, p);
    });
  }
  testWidgets(
    'Eiva guest declares Schianto from Attacco as an off-turn reaction',
    (tester) async {
      final (s, raw, _, _, _, _, shared) = await openEivaForTest(
        tester,
        true,
        campaignId: 'qa-threshold',
      );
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
      s.notifyActiveSheetSummaryChanged();
      await _pump(tester);
      final initial = p.availableArtResource('volonta');
      await _tap(tester, find.byKey(const ValueKey('eiva_actions')));
      await _tap(tester, find.byKey(const ValueKey('eiva_role_attack')));
      await _pump(tester);
      await tester.enterText(
        find.byKey(const ValueKey('combat-command-search')),
        'Schianto',
      );
      await _pump(tester);
      await _tap(tester, find.text(skill.nome));
      await _pump(tester);
      await _tap(tester, find.textContaining('I · 1 Volontà'));
      await _pump(tester);
      expect(find.byType(OculumAttackPlanner), findsOneWidget);
      expect(p.availableArtResource('volonta'), initial);
      await _tap(tester, find.text('Dichiara e tira'));
      final packet = await _attack(tester, s);
      expect(packet['abilityName'], skill.nome);
      expect(p.availableArtResource('volonta'), initial - 1);
      expect(shared['activeIndex'], 1);
      expect(token['reactionUsed'], 1);
      expect(token['actionUsed'], false);
      expect(skill.forme.first.cooldownStrutturato!.remaining, 6);
      s.realtimeService = null;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Schianto cancellation spends neither the turn nor Will and never starts cooldown',
    (tester) async {
      final (s, p, skill) = await _setup(tester, 'volonta', 0);
      final initial = p.availableArtResource('volonta');
      final turn = p.combatTurnResources();
      final use = p.useCharacterSkill(skill);
      await _pump(tester);
      expect(find.byType(OculumAttackPlanner), findsOneWidget);
      expect(p.availableArtResource('volonta'), initial);
      await tester.tap(find.text('Annulla'));
      await _pump(tester);
      await use;
      expect(p.availableArtResource('volonta'), initial);
      expect(p.combatTurnResources(), turn);
      expect(skill.forme.first.cooldownStrutturato!.ready, isTrue);
      expect(s.onlineCombatRequests, isEmpty);
      await closeFixture(tester, p);
    },
  );
}
