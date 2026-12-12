import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/widgets/oculum_reference_frame.dart';

import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_theme_effects_portrait_test.dart' show mountSheet;

void main() {
  for (final (device, size, desktop) in const [
    ('laptop', Size(1280, 900), true),
    ('phone', Size(390, 844), false),
  ]) {
    testWidgets('Art help clears both frame corners at 82% on $device', (
      tester,
    ) async {
      // Use the sheet fixture behind mountFight at the target viewport.
      // mountFight itself starts at 1440 x 1000 with a Master encounter.
      final state = await mountSheet(tester, size);
      final probe = OculumPerformanceProbe(state);
      try {
        probe.applyTheme('classic_reliquary');
        state.updateOculumHomeUi(() {
          state.modalitaMaster = false;
          state.modalitaDesktop = desktop;
          state.modalitaLeggera = false;
          state.modalitaVeloce = false;
          state.temiOldSchool = false;
          state.nuovoDesignOculum = 'cattedrale';
          state.userGuiScale = 0.82;
          state.paginaCorrente = 3;
        });
        await tester.pumpAndSettle();
        final help = find.textContaining('Art in uso e Art incorporate');
        expect(help, findsOneWidget);
        await tester.ensureVisible(help);
        await tester.pumpAndSettle();
        expect(state.userGuiScale, 0.82);
        expect(state.layoutViewport.shortestSide < 600, !desktop);
        final frames = find.ancestor(
          of: help,
          matching: find.byType(OculumReferenceFrame),
        );
        expect(frames, findsWidgets);
        final panel = tester.getRect(frames.first);
        final text = tester.getRect(help);
        // The frame paints a 20 logical pixel corner above its child.
        // Measure the real laid-out text, including the phone/desktop scale.
        const corner = 20.0;
        expect(text.left - panel.left, greaterThanOrEqualTo(corner));
        expect(panel.right - text.right, greaterThanOrEqualTo(corner));
        expect(text.width, greaterThan(0));
        expect(text.height, greaterThan(0));
        expect(tester.takeException(), isNull);
      } finally {
        await closeFixture(tester, probe);
      }
    });
  }
}
