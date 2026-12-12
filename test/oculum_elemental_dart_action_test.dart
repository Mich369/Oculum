import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/widgets/oculum_attack_planner.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  testWidgets('a dart pays once and its attack consumes only one Action', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    state.titoli.clear();
    state.arti.clear();
    state.skills.clear();
    state.inventario.clear();
    state.activeStructuredEffects.clear();
    state.buffMalusRapidiController.clear();
    state.oculumController.text = '20';
    state.currentOculumController.text = '20';
    state.attaccoRapidoController.text = '30';
    state.masterInitiativeActiveIndex = 0;
    state.masterInitiativeTokens.first.addAll({
      'actionUsed': false,
      'reactionUsed': 0,
      'reactionFastUsed': 0,
    });
    probe.recordCurrentEncounter();
    probe.invalidateDerivedCaches();
    final baseDamage = probe.damageTotal();
    final before = probe.combatTurnResources();
    expect(before['actions'], 1);
    final form = oculumElementalDart('fuoco').forme[1];
    final prepare = probe.useConfiguredForTest(form);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(FilledButton, 'Conferma'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(await prepare, isTrue);
    expect(state.currentOculumController.text, '16');
    expect(probe.combatTurnResources(), before);
    expect(probe.damageTotal(), baseDamage + 6);

    final attack = probe.planAttack(total: 30, natural: 19, oculumPowered: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final planner = find.byType(OculumAttackPlanner);
    expect(planner, findsOneWidget);
    Navigator.of(tester.element(planner)).pop(
      OculumAttackPlan('ENEMY', 'vc', 'Dardo', element: 'fuoco'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await attack;
    expect(probe.combatTurnResources(), {...before, 'actions': 0});
    expect(state.currentOculumController.text, '16');
    final request = (state.onlineCombatRequests as Map).values
        .whereType<Map>()
        .singleWhere((r) => r['attackGroupId'] != null);
    expect(request['damage'], baseDamage + 6);
    expect(request['natural'], 19);
    final effects = (request['effects'] as List).whereType<Map>();
    final burn = effects.singleWhere((e) => e['type'] == 'stato');
    expect(burn['minimumNaturalD20'], 19);
    expect(burn['requiresHpDamage'], isTrue);
    expect(burn['appliedState'], 'bruciatura');
    // The prepared total bypasses the VC roller. Exercise its one-shot
    // consumption separately after checking the frozen attack packet.
    expect(probe.consumeNextAttackEffects(), isTrue);
    expect(probe.damageTotal(), baseDamage);
    expect(probe.consumeNextAttackEffects(), isFalse);
    await closeFixture(tester, probe);
  });
}
