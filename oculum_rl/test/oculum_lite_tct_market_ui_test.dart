import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oculum_rl/game/oculum_lite_gamepad.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/game/oculum_lite_tct_match.dart';
import 'package:oculum_rl/pages/oculum_lite_tct_local_page.dart';
import 'package:oculum_rl/services/oculum_lite_progress.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

class _Pad implements LiteGamepadBackend {
  LiteRawGamepad frame = const LiteRawGamepad(playerIndex: 0);

  @override
  Future<Iterable<LiteRawGamepad>> read() async => [frame];
}

void main() {
  testWidgets('one controller joins a keyboard and can shop when eliminated', (
    tester,
  ) async {
    final pad = _Pad();
    tester.view.physicalSize = const Size(1024, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        home: OculumLiteTctLocalPage(
          profiles: const [OculumLiteProgress()],
          initialProfile: 0,
          heroNames: const {},
          gamepads: pad,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 16));
    await tester.tap(find.widgetWithText(FilterChip, 'Controller 1'));
    await tester.pump();
    await tester.tap(find.text('Inizia il primo fight'));
    await tester.pump();

    final arena = tester.widget<OculumLiteArena>(find.byType(OculumLiteArena));
    final run = arena.run;
    final guest = run.coopFighter('controller-1')!;
    final start = run.position;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyW);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyW);
    expect(run.position.y, lessThan(start.y));
    run.position = const Point(6, 7);
    guest
      ..position = const Point(7, 7)
      ..hp = 1
      ..shield = 0;
    arena.onAttack!(guest.position);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(run.tctMatch!.phase, LiteTctPhase.shopping);
    expect(find.text('Tastiera e mouse · 200 Obser'), findsOneWidget);
    expect(run.tctMatch!.balanceOf('controller-1'), 300);
    pad.frame = const LiteRawGamepad(playerIndex: 0, buttons: 0x1000);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(run.tctPotionCount('controller-1'), 1);
    expect(run.tctMatch!.balanceOf('controller-1'), 288);
    expect(run.tctPotionCount('keyboard'), 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
