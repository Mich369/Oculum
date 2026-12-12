import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_theme_effects_portrait_test.dart' show mountSheet;

void main() {
  testWidgets('VTT token permission keeps a contrasting thumb when enabled', (
    tester,
  ) async {
    const capture = ValueKey('vtt-token-permission');
    final state = await mountSheet(
      tester,
      const Size(1440, 900),
      captureKey: capture,
    );
    final probe = OculumPerformanceProbe(state);
    try {
      probe.applyTheme('classic_reliquary');
      state.updateOculumHomeUi(() {
        state.modalitaMaster = true;
        state.modalitaDesktop = true;
        state.paginaCorrente = 10;
        state.mapPlayersCanManageOwnToken = true;
      });
      await tester.pumpAndSettle();
      final tile = find.widgetWithText(
        SwitchListTile,
        'I player possono mettere/togliere il proprio token',
      );
      final control = find.descendant(of: tile, matching: find.byType(Switch));
      expect(control, findsOneWidget);
      await tester.ensureVisible(control);
      await tester.pumpAndSettle();

      for (final enabled in [false, true]) {
        await tester.tap(control);
        probe.cancelPendingSave();
        await tester.pumpAndSettle();
        expect(state.mapPlayersCanManageOwnToken, enabled);
        expect(tester.widget<Switch>(control).value, enabled);
      }

      final palette = SwitchTheme.of(tester.element(control));
      const selected = {WidgetState.selected};
      final thumb = palette.thumbColor!.resolve(selected)!;
      final track = palette.trackColor!.resolve(selected)!;
      expect(oculumThemeContrastRatio(thumb, track), greaterThanOrEqualTo(3));

      // Check the painted control too. A tile override can hide the thumb
      // even when the palette itself has a readable selected state.
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(capture),
      );
      final center = boundary.globalToLocal(tester.getCenter(control));
      final painted = await tester.runAsync(() async {
        final image = await boundary.toImage();
        try {
          final bytes = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          Color sample(int dx) {
            final offset =
                (center.dy.floor() * image.width + center.dx.floor() + dx) * 4;
            return Color.fromARGB(
              bytes.getUint8(offset + 3),
              bytes.getUint8(offset),
              bytes.getUint8(offset + 1),
              bytes.getUint8(offset + 2),
            );
          }

          return (sample(10), sample(-10));
        } finally {
          image.dispose();
        }
      });
      expect(painted, isNotNull);
      expect(painted!.$1, thumb);
      expect(painted.$2, track);
    } finally {
      await closeFixture(tester, probe);
    }
  });
}
