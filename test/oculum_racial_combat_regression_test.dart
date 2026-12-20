import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  testWidgets('Racial effects resolve on the proper side of a Fight', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    state.activeStructuredEffects.clear();
    state.trattiRazziali.clear();
    state.titoli.clear();
    state.scudoController.text = '0';
    for (final race in oculumFantasyRaces) {
      final pool = oculumFantasySkills(race.id);
      for (final (index, skill) in pool.indexed) {
        final effect = skill.effects.single;
        final cost = skill.cost!;
        final cooldown = skill.cooldown!;
        final amount = int.parse(effect.valueExpression);
        expect(cost.isValid(), isTrue, reason: skill.nome);
        expect(cost.resource, index < 3 ? 'nessuna' : 'oculum');
        expect(cost.amountExpression, index < 3 ? '0' : '2');
        expect(cooldown.amount, index < 3 ? 3 : 4);
        final beforeShield = int.parse(state.scudoController.text);
        final target = index == 0 || index == 3 ? 'danni' : effect.target;
        final before = probe.activeEffectBonus(target);
        state.combatSupportTargeting = skill.combatRole == 'supporto';
        probe.applyEffects(skill.effects, source: skill.nome);
        state.combatSupportTargeting = false;
        if (index == 0 || index == 3) {
          expect(
            probe.activeEffectBonus(target),
            before + amount,
            reason: skill.nome,
          );
          expect(
            state.activeStructuredEffects.single['element'],
            oculumNormalizeElementId(effect.elementType),
          );
          expect(probe.consumeNextAttackEffects(), isTrue);
          expect(probe.consumeNextAttackEffects(), isFalse);
          expect(probe.activeEffectBonus(target), before);
        } else if (index == 1 || index == 2) {
          expect(
            probe.activeEffectBonus(target),
            before + amount,
            reason: skill.nome,
          );
          probe.tickEffects('turni');
          expect(probe.activeEffectBonus(target), before + amount);
          probe.tickEffects('turni');
          expect(probe.activeEffectBonus(target), before);
        } else if (index == 4) {
          expect(state.scudoController.text, '${beforeShield + amount}');
        } else {
          final pending = state.activeStructuredEffects.single;
          expect(pending['type'], 'pending_target');
          expect(pending['effect']['recipient'], 'alleato');
          expect(pending['effect']['valueExpression'], '$amount');
          expect(probe.consumeNextAttackEffects(), isTrue);
        }
        expect(state.activeStructuredEffects, isEmpty, reason: skill.nome);
      }
      final trait = OculumTitle(
        nome: race.nome,
        tipo: 'Tratto Razziale',
        ottenimento: '',
        buff: '',
        puntoCieco: '',
        skill: '',
        richiede: '',
        skillExtra: [pool.first, pool.last],
      );
      state.trattiRazziali.add(trait);
      for (final skill in trait.skillExtra) {
        expect(skill.cooldown!.activate(), isTrue);
        expect(skill.cooldown!.activate(), isFalse);
      }
      for (var turn = 0; turn < 3; turn++) {
        probe.tickEquipmentCooldowns();
      }
      expect(pool.first.cooldown!.ready, isTrue);
      expect(pool.last.cooldown!.remaining, 1);
      probe.tickEquipmentCooldowns();
      expect(pool.last.cooldown!.ready, isTrue);
      state.trattiRazziali.clear();
    }
    await closeFixture(tester, probe);
  });
}
