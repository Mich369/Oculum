import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/widgets/oculum_attack_planner.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

final _add = find.byKey(const ValueKey('rite.illness.add'));
final _remove = find.byKey(const ValueKey('rite.illness.remove'));

OculumStructuredEffect _effect() => OculumStructuredEffect(
  type: 'modifica_statistica',
  target: 'materia',
  valueExpression: 'oculum_spent',
  recipient: 'se_stesso',
);

CharacterArt _art({
  int cost = 6,
  int? maxCost,
  String resource = 'oculum',
  String? description,
  List<OculumSkillCost> extras = const [],
}) => CharacterArt(
  nome: 'Art di prova',
  tipo: 'Illness Art',
  riteKind: 'illness',
  descrizione: '',
  integritaCorrente: 30,
  skills: [
    ArtSkill(
      nome: 'Eco del lago',
      evo1: description ?? 'Rinforza la Materia.',
      evo2: 'Secondo effetto',
      evo3: 'Terzo effetto',
      tipiPerLivello: ['[pannello:supporto] Utilità', 'Passiva', 'Passiva'],
      oculumMinimiPerLivello: [cost],
      oculumMassimiPerLivello: [maxCost ?? cost],
      risorseCostoPerLivello: [resource],
      effettiPerLivello: [
        if (description == null) [_effect()],
      ],
      additionalCostsPerLevel: [extras],
      cooldownPerLivello: [OculumAbilityCooldown(amount: 2)],
    ),
    ArtSkill(nome: 'Inverno', evo3: 'Gelo'),
    ArtSkill(nome: 'Estate', evo3: 'Sole'),
  ],
  openName: 'Lago',
  openSkill: 'Costo 8 Oculum. Rinforza la Materia.',
  openSkillEffects: [_effect()],
  openSkillCooldown: OculumAbilityCooldown(amount: 3),
);

Future<(dynamic, OculumPerformanceProbe)> _prepare(
  WidgetTester t,
  CharacterArt art, {
  int oculum = 12,
  int madness = 3,
}) async {
  final (s, p) = await mountFight(t);
  final sheet = p.snapshot()
    ..['livello'] = '8'
    ..['oculum'] = '15'
    ..['currentOculum'] = '$oculum'
    ..['normalCurrentOculum'] = oculum
    ..['maxOculum'] = 15
    ..['follia'] = '$madness';
  p.load(sheet);
  s.arti
    ..clear()
    ..add(art);
  s.skills.clear();
  s.obserController.text = '3';
  s.activeStructuredEffects.clear();
  s.masterInitiativeActiveIndex = 0;
  s.masterInitiativeTokens.first['actionUsed'] = false;
  p.recordCurrentEncounter();
  p.invalidateDerivedCaches();
  // The equipped Illness still grants its existing +5 runtime bonus.
  p.setResourceCurrent('oculum', oculum - 5);
  p.invalidateDerivedCaches();
  expect(p.availableArtResource('oculum'), oculum);
  expect(p.availableArtResource('follia'), madness);
  return (s, p);
}

Future<void> _pump(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
}

Future<void> _tap(WidgetTester t, Finder f) async {
  expect(f, findsOneWidget);
  await t.ensureVisible(f);
  await t.tap(f);
  await _pump(t);
}

void main() {
  test(
    'Only complete groups of four are payable. The investment stays intact',
    () {
      const nominal = {'oculum': 11, 'materia': 2, 'follia': 1};
      expect(oculumRiteIllnessDebit(nominal, 0), nominal);
      expect(oculumRiteIllnessDebit(nominal, 2), {
        'oculum': 3,
        'materia': 2,
        'follia': 3,
      });
      expect(oculumRiteIllnessDebit(nominal, 3), isNull);
      expect(oculumRiteIllnessDebit(nominal, -1), isNull);
      expect(oculumRiteIllnessDebit({'oculum': 3}, 1), isNull);
      expect(oculumRiteIllnessDebit({'oculum': 8}, 2), {'follia': 2});
      expect(oculumRiteIllnessDebit({'volonta': 9}, 1), isNull);
    },
  );

  testWidgets(
    'No optional Madness by default. Existing Illness keeps its cost',
    (t) async {
      final art = _art();
      final (s, p) = await _prepare(t, art);
      expect(p.artCostResource(0), 'oculum');
      final cast = p.useArtSkill(0, 0, 1);
      await _pump(t);
      expect(_add, findsOneWidget);
      expect(t.widget<IconButton>(_remove).onPressed, isNull);
      await _tap(t, find.text('Attiva e spendi'));
      await cast;
      expect(p.availableArtResource('follia'), 3);
      expect(p.availableArtResource('oculum'), 6);
      expect(s.activeStructuredEffects.single['value'], 6);
      art.riteKind = '';
      expect(p.artCostResource(0), 'follia');
      await closeFixture(t, p);
    },
  );

  testWidgets(
    'Explicit choice covers four Oculum once. Reopening resets consent',
    (t) async {
      final art = _art();
      final (s, p) = await _prepare(t, art, oculum: 2);
      final first = p.useArtSkill(0, 0, 1);
      await _pump(t);
      expect(
        t
            .widget<ElevatedButton>(
              find.widgetWithText(ElevatedButton, 'Attiva e spendi'),
            )
            .onPressed,
        isNull,
      );
      await _tap(t, _add);
      expect(t.widget<IconButton>(_add).onPressed, isNull);
      await _tap(t, find.text('Annulla'));
      await first;
      expect(p.availableArtResource('oculum'), 2);
      expect(p.availableArtResource('follia'), 3);
      expect(art.skills.first.livello, 0);
      expect(art.skills.first.cooldownPerLivello.first.ready, isTrue);
      expect(s.activeStructuredEffects, isEmpty);
      final second = p.useArtSkill(0, 0, 1);
      await _pump(t);
      expect(t.widget<IconButton>(_remove).onPressed, isNull);
      await _tap(t, _add);
      await _tap(t, find.text('Attiva e spendi'));
      await second;
      expect(p.availableArtResource('oculum'), 0);
      expect(p.availableArtResource('follia'), 2);
      expect(s.activeStructuredEffects.single['value'], 6);
      expect(art.skills.first.cooldownPerLivello.first.remaining, 2);
      expect(p.snapshot()['follia'], '2');
      await closeFixture(t, p);
    },
  );

  testWidgets(
    'Mixed cost reserves compulsory Madness and keeps the Oculum remainder',
    (t) async {
      final art = _art(
        cost: 10,
        extras: [
          OculumSkillCost(resource: 'follia', amountExpression: '1'),
          OculumSkillCost(resource: 'obser', amountExpression: '1'),
        ],
      );
      final (s, p) = await _prepare(t, art, oculum: 6, madness: 2);
      final initial = p.availableArtResource('obser');
      final activation = p.useArtSkill(0, 0, 1);
      await _pump(t);
      await _tap(t, _add);
      expect(t.widget<IconButton>(_add).onPressed, isNull);
      await _tap(t, find.text('Conferma'));
      await activation;
      expect(p.availableArtResource('oculum'), 0);
      expect(p.availableArtResource('obser'), initial - 1);
      expect(p.availableArtResource('follia'), 0);
      expect(s.activeStructuredEffects.single['value'], 10);
      await closeFixture(t, p);
    },
  );

  testWidgets(
    'Stale mixed confirmation cannot fall back to charging extra Oculum',
    (t) async {
      final art = _art(
        extras: [OculumSkillCost(resource: 'obser', amountExpression: '1')],
      );
      final (s, p) = await _prepare(t, art, madness: 1);
      final initial = p.availableArtResource('obser');
      final activation = p.useArtSkill(0, 0, 1);
      await _pump(t);
      await _tap(t, _add);
      s.folliaController.text = '0';
      await _tap(t, find.text('Conferma'));
      await activation;
      expect(p.availableArtResource('oculum'), 12);
      expect(p.availableArtResource('obser'), initial);
      expect(p.availableArtResource('follia'), 0);
      expect(art.skills.first.livello, 0);
      expect(art.skills.first.cooldownPerLivello.first.ready, isTrue);
      expect(s.activeStructuredEffects, isEmpty);
      await closeFixture(t, p);
    },
  );

  testWidgets(
    'Skill Open spends selected states once and uses equivalent power',
    (t) async {
      final art = _art();
      final (s, p) = await _prepare(t, art, oculum: 0);
      final cast = p.useOpenSkill(0);
      await _pump(t);
      await _tap(t, _add);
      await _tap(t, _add);
      await _tap(t, find.text('Conferma'));
      await cast;
      expect(p.availableArtResource('oculum'), 0);
      expect(p.availableArtResource('follia'), 1);
      expect(s.activeStructuredEffects.single['value'], 8);
      expect(art.openSkillCooldown!.remaining, 3);
      await closeFixture(t, p);
    },
  );

  testWidgets('Fixed target selection counts three recipients as one cast', (
    t,
  ) async {
    final art = _art(cost: 4, description: 'Sottrai 1 stat a ogni bersaglio.');
    final (_, p) = await _prepare(t, art);
    final stored = p.resourceCurrent('oculum');
    final cast = p.useArtSkill(0, 0, 1);
    await _pump(t);
    await t.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextFormField),
      ),
      '3',
    );
    await t.pump();
    expect(find.text('Entità effettive: 3'), findsOneWidget);
    await _tap(t, _add);
    await _tap(t, find.text('Attiva'));
    await cast;
    // Three stolen points are a temporary modifier, not another payment.
    expect(p.resourceCurrent('oculum'), stored);
    expect(p.availableArtResource('oculum'), 15);
    expect(p.availableArtResource('follia'), 2);
    expect(art.skills.first.cooldownPerLivello.first.remaining, 2);
    await closeFixture(t, p);
  });

  testWidgets(
    'Fight panel offers a payable variable form even at zero Oculum',
    (t) async {
      final art = _art(cost: 1, maxCost: 4);
      final (s, p) = await _prepare(t, art, oculum: 0, madness: 1);
      final opening = p.openCombatActionPanel(OculumCombatAbilityRole.support);
      await _pump(t);
      await _tap(t, find.textContaining('Eco del lago · Art di prova'));
      await _pump(t);
      await _tap(t, find.textContaining('1/4 oculum'));
      await _pump(t);
      await _tap(t, find.text('MAX'));
      await _tap(t, _add);
      await _tap(t, find.text('Attiva e spendi'));
      await _pump(t);
      await opening;
      expect(p.availableArtResource('oculum'), 0);
      expect(p.availableArtResource('follia'), 0);
      expect(s.activeStructuredEffects.single['value'], 4);
      await closeFixture(t, p);
    },
  );

  testWidgets('A composite price keeps the full Will component', (t) async {
    final art = _art(cost: 4, resource: 'oculum+volonta');
    final (s, p) = await _prepare(t, art, oculum: 0);
    final before = p.availableArtResource('volonta');
    expect(before, greaterThanOrEqualTo(4));
    final cast = p.useArtSkill(0, 0, 1);
    await _pump(t);
    await _tap(t, _add);
    await _tap(t, find.text('Attiva e spendi'));
    await cast;
    expect(p.availableArtResource('oculum'), 0);
    expect(p.availableArtResource('follia'), 2);
    expect(p.availableArtResource('volonta'), before - 4);
    expect(s.activeStructuredEffects.single['value'], 4);
    await closeFixture(t, p);
  });
  testWidgets(
    'Additional Oculum can be covered without substituting a primary Obser cost',
    (t) async {
      final art = _art(
        cost: 2,
        resource: 'obser',
        extras: [OculumSkillCost(resource: 'oculum', amountExpression: '5')],
      );
      final (s, p) = await _prepare(t, art, oculum: 1);
      final cast = p.useArtSkill(0, 0, 1);
      await _pump(t);
      await _tap(t, _add);
      await _tap(t, find.text('Conferma'));
      await cast;
      expect(p.availableArtResource('obser'), 1);
      expect(p.availableArtResource('oculum'), 0);
      expect(p.availableArtResource('follia'), 2);
      expect(s.activeStructuredEffects.single['value'], 5);
      await closeFixture(t, p);
    },
  );
  testWidgets('An encounter change cancels a confirmed choice before payment', (
    t,
  ) async {
    final art = _art(cost: 4);
    final (s, p) = await _prepare(t, art);
    final cast = p.useArtSkill(0, 0, 1);
    await _pump(t);
    await _tap(t, _add);
    s.selectedMasterInitiativeGroupId = 'another_encounter';
    await _tap(t, find.text('Attiva e spendi'));
    await cast;
    expect(p.availableArtResource('oculum'), 12);
    expect(p.availableArtResource('follia'), 3);
    expect(art.skills.first.livello, 0);
    expect(s.activeStructuredEffects, isEmpty);
    await closeFixture(t, p);
  });
  testWidgets(
    'Virata a forbice II sends two impacts with one Illness payment',
    (t) async {
      final art = oculumRiteArtByName('Le sette vele')!
        ..tipo = 'Illness Art'
        ..riteKind = 'illness'
        ..integritaCorrente = 30;
      final (s, p) = await _prepare(t, art, oculum: 3, madness: 1);
      expect(art.skills.first.oculumMinimoPerLivello(2), 7);
      final activation = p.useArtSkill(0, 0, 2);
      await _pump(t);
      await _tap(t, _add);
      await _tap(t, find.text('Attiva e spendi'));
      await activation;
      expect(p.availableArtResource('oculum'), 0);
      expect(p.availableArtResource('follia'), 0);
      final receipt = p.snapshot()['skillActivationSpentResources'] as Map;
      expect(receipt['art:0:skill:0']['oculum'], 7);
      final planned = p.planAttack(
        total: 30,
        natural: 10,
        maximum: 2,
        oculumPowered: true,
      );
      await _pump(t);
      final dialog = find.byType(OculumAttackPlanner);
      final plan = t.widget<OculumAttackPlanner>(dialog);
      expect(plan.targets.keys, unorderedEquals(['ENEMY', 'OTHER']));
      expect(plan.maximumTargets, 2);
      Navigator.of(t.element(dialog)).pop(
        const OculumAttackPlan(
          'ENEMY',
          'vc',
          '',
          additionalTargetIds: ['OTHER'],
        ),
      );
      await _pump(t);
      for (var i = 0; i < 10; i++) {
        if ((s.onlineCombatRequests as Map).length >= 2) break;
        await t.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 35));
        });
        await t.pump(const Duration(milliseconds: 240));
      }
      final packets = (s.onlineCombatRequests as Map).values
          .whereType<Map>()
          .where((entry) => entry['attackGroupId'] != null)
          .toList();
      expect(
        packets.map((m) => m['targetTag']),
        unorderedEquals(['ENEMY', 'OTHER']),
      );
      expect(packets.map((m) => m['attackGroupId']).toSet(), hasLength(1));
      expect(p.combatTurnResources()['actions'], 0);
      expect(p.availableArtResource('oculum'), 0);
      expect(p.availableArtResource('follia'), 0);
      await planned;
      await closeFixture(t, p);
    },
  );
}
