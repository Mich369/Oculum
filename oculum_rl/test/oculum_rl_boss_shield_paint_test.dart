import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

class _BossShieldCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

void main() {
  testWidgets('the arena draws a separate shield that empties with damage', (
    tester,
  ) async {
    final run =
        LiteRun(
            seed: 251,
            hero: LiteHero.evasore,
            weapon: LiteWeapon.arco,
            bossShieldRules: true,
          )
          ..stage = LiteRun.finalStage - 1
          ..stageClear = true;
    run.position = run.portalPosition;
    expect(run.advance(LiteBiome.campo), isTrue);
    final state = run.toJson()
      ..['position'] = [11.0, 11.0]
      ..['obstacles'] = []
      ..['reachedChamber'] = true;
    final actor = (state['enemies'] as List).single as Map;
    actor['position'] = [14.0, 11.0];
    final capacity = (actor['bossShield'] as List).first as double;
    expect(capacity, greaterThan(0));

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final viewport in [const Size(1280, 720), const Size(640, 350)]) {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1;
      for (final fraction in [1.0, .35, 0.0]) {
        actor['bossShield'] = [capacity, capacity * fraction];
        final snapshot = LiteRun.fromJson(state);
        expect(snapshot.position, const Point<double>(11, 11));
        await tester.pumpWidget(
          MaterialApp(home: OculumLiteArena(run: snapshot, wholeArena: true)),
        );
        await tester.runAsync(() async {
          final context = tester.element(find.byType(OculumLiteArena));
          await precacheImage(OculumLiteArena.evasorFrames, context);
          await precacheImage(OculumLiteArena.archonArt, context);
        });
        await tester.pumpAndSettle();
        final painter = tester
            .widget<CustomPaint>(
              find.descendant(
                of: find.byType(OculumLiteArena),
                matching: find.byType(CustomPaint),
              ),
            )
            .painter!;
        final canvas = _BossShieldCanvas();
        painter.paint(canvas, viewport);
        final stripes = [
          for (final call in canvas.invocations)
            if (call.invocation.memberName == #drawRect)
              if (call.invocation.positionalArguments.first case final Rect bar
                  when (bar.height - .056).abs() < 1e-8)
                bar,
        ];
        if (fraction == 0) {
          expect(stripes, isEmpty);
        } else {
          expect(stripes, hasLength(2));
          expect(stripes.last.topLeft, stripes.first.topLeft);
          expect(
            stripes.last.width / stripes.first.width,
            closeTo(fraction, .001),
          );
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
  });
}
