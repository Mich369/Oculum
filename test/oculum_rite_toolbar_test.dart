import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  testWidgets(
    'A narrow Master window keeps New sheet in Actions at larger text scales',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final second = p.snapshot()
        ..['sheetTag'] = 'SYNTHETIC_2'
        ..['id'] = 'SYNTHETIC_2';
      state.schedePersonaggio.add(second);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final desktop in [false, true]) {
        state.updateOculumHomeUi(() {
          state.modalitaMaster = true;
          state.modalitaDesktop = desktop;
        });
        for (final (width, scale) in [
          (720.0, 1.55),
          (600.0, 1.0),
          (320.0, 1.55),
          (900.0, 1.35),
          (980.0, 1.0),
          (1100.0, 1.0),
          (1100.0, 1.55),
          (1200.0, 1.55),
          (1440.0, 1.0),
        ]) {
          tester.view.physicalSize = Size(width, 930);
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          final size = '$width · $scale · desktop $desktop';
          expect(tester.takeException(), isNull, reason: size);
          if (width <= 720 || (width == 1100 && scale > 1.5)) {
            final actions = find.byTooltip('Azioni');
            expect(actions, findsOneWidget, reason: size);
            await tester.tap(actions);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));
            expect(tester.takeException(), isNull, reason: size);
            final next = find.text('Nuova scheda');
            expect(next, findsOneWidget, reason: size);
            Navigator.of(tester.element(next)).pop();
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));
          } else if (width >= 1100) {
            expect(
              find.byKey(const ValueKey('desktop_hero_path')),
              findsOneWidget,
            );
          }
        }
      }
      await closeFixture(tester, p);
    },
  );
}
