import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_theme_effects_portrait_test.dart' show mountSheet;

void main() {
  testWidgets(
    'Fight training keeps its team counter and enables with contrast',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      state.masterInitiativeGroups.first['fightStarted'] = false;
      final creator = probe.showFightCreator();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final team = find.widgetWithText(TextField, 'Nuova squadra');
      expect(tester.widget<TextField>(team).maxLength, 40);
      final sheet = find.byKey(
        ValueKey('fight-creator-sheet-${probe.ownerTag()}'),
      );
      final prepare = find.byKey(const ValueKey('fight-creator-prepare'));
      await tester.tap(
        find.byKey(const ValueKey('fight-creator-training-mode')),
      );
      await tester.pump();
      await tester.ensureVisible(sheet);
      if (tester.widget<CheckboxListTile>(sheet).value == true) {
        await tester.tap(sheet);
        await tester.pump();
      }
      expect(tester.widget<FilledButton>(prepare).enabled, isFalse);
      await tester.tap(sheet);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      final button = tester.widget<FilledButton>(prepare);
      expect(button.enabled, isTrue);
      final label = find.text('Prepara allenamento');
      final active = DefaultTextStyle.of(tester.element(label)).style.color!;
      final surface = tester
          .widget<Material>(
            find.descendant(of: prepare, matching: find.byType(Material)).first,
          )
          .color!;
      expect(surface.a, 1);
      expect(
        oculumThemeContrastRatio(Color.alphaBlend(active, surface), surface),
        greaterThanOrEqualTo(4.5),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Chiudi'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await creator;
      await closeFixture(tester, probe);
    },
  );

  for (final width in [390.0, 599.0]) {
    testWidgets('Inventory count clears the frame corner at $width', (
      tester,
    ) async {
      final dynamic state = await mountSheet(tester, Size(width, 844));
      final probe = OculumPerformanceProbe(state);
      state.inventario.clear();
      final dialog = showDialog<void>(
        context: state.context,
        builder: (_) => Dialog(
          insetPadding: EdgeInsets.zero,
          child: SizedBox(width: width, height: 800, child: probe.inventory()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final search = tester.getRect(
        find.byKey(const ValueKey('inventory_search')),
      );
      final count = tester.getRect(find.text('0 / 0 oggetti'));
      expect(count.left - search.left, greaterThanOrEqualTo(12));
      expect(count.right, lessThan(search.right));
      Navigator.pop(state.context);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await dialog;
      await closeFixture(tester, probe);
    });
  }
}
