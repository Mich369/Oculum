import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_theme_effects_portrait_test.dart' as fixtures;

void main() {
  testWidgets(
    'Raggio Segugio può mostrare e modificare effetti con lo stesso vecchio ID',
    (tester) async {
      final state = await fixtures.mountSheet(tester, const Size(1440, 1000));
      state.datiCaricati = false;
      final probe = OculumPerformanceProbe(state);
      final skill = oculumStarterArtChoices()
          .expand((art) => art.skills)
          .firstWhere((s) => s.nome == 'Raggio Segugio');
      final effects = skill.effettiEvoluzione(2);
      expect(effects, hasLength(3));
      for (final row in effects) {
        row.id = 'effect_1797777700000000';
        row.enabled = true;
      }
      Future<void> pump() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 480));
        await tester.pump();
      }

      final panel = probe.effectsEditor(effects);
      final pending = showDialog<void>(
        context: state.context as BuildContext,
        builder: (context) => AlertDialog(
          content: SingleChildScrollView(
            child: SizedBox(width: 610, child: panel),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Chiudi prova'),
            ),
          ],
        ),
      );
      await pump();
      await tester.tap(find.text('Impostazioni avanzate · effetti'));
      await pump();
      expect(tester.takeException(), isNull);
      final column = find.byKey(
        const ValueKey('structured_effects_windows_effects_regression'),
      );
      final cards = tester.widgetList<Card>(
        find.descendant(of: column, matching: find.byType(Card)),
      );
      expect(cards.map((card) => card.key).toSet(), hasLength(3));
      final toggles = find.descendant(
        of: column,
        matching: find.byType(Switch),
      );
      expect(toggles, findsNWidgets(3));
      await tester.tap(toggles.at(1));
      await pump();
      expect(effects.map((e) => e.enabled), [true, false, true]);
      expect(effects.map((e) => e.id), everyElement('effect_1797777700000000'));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Chiudi prova'));
      await pump();
      await pending;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );
}
