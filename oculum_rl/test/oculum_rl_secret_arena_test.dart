import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

class _RecordingCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

LiteRun _atBoss(int targetDepth) {
  final game = LiteRun(
    seed: 251,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    difficulty: LiteDifficulty.difficile,
  );
  final frame = game.toJson()
    ..['stage'] = LiteRun.finalStage
    ..['thirdRoom'] = LiteThirdAct.rooms.length
    ..['thirdRoute'] = 2
    ..['stageClear'] = true
    ..['victorious'] = true
    ..['achievements'] = ['campagna-completata', 'atto-iii-completato'];
  final run = LiteRun.fromJson(frame);
  expect(run.enterSecretAct(), isTrue);
  while (run.secretDepth < targetDepth) {
    while (!run.stageClear) {
      for (final enemy in run.enemies) {
        enemy.hp = 0;
      }
      run.step(.065);
    }
    run.position = LiteSecretAct.exit;
    expect(run.advance(), isTrue);
  }
  final boss = run.enemies.single;
  run.position = boss.position + const Point(4, 0);
  return run;
}

void main() {
  testWidgets('secret boss poses are drawn from the correct cells', (
    tester,
  ) async {
    final encounter = await tester.runAsync(() async {
      return _atBoss(33);
    });
    final run = encounter!;
    final boss = run.enemies.single;
    final arena = find.byType(OculumLiteArena);
    Future<List<(Rect, Rect)>> draw() async {
      await tester.pumpWidget(MaterialApp(home: OculumLiteArena(run: run)));
      await tester.runAsync(() async {
        final context = tester.element(arena);
        for (final basename in const [
          'iridefice-ink.webp',
          'iridefice-effetti-ink.webp',
        ]) {
          await precacheImage(
            AssetImage('assets/oculum/lite/secret/$basename'),
            context,
          );
        }
      });
      await tester.pumpAndSettle();
      final painter = tester
          .widget<CustomPaint>(
            find.descendant(of: arena, matching: find.byType(CustomPaint)),
          )
          .painter!;
      final canvas = _RecordingCanvas();
      painter.paint(canvas, const Size(800, 600));
      return [
        for (final call in canvas.invocations)
          if (call.invocation.memberName == #drawImageRect)
            if ((call.invocation.positionalArguments[0] as ui.Image).width ==
                    1024 &&
                (call.invocation.positionalArguments[0] as ui.Image).height ==
                    512)
              (
                call.invocation.positionalArguments[1] as Rect,
                call.invocation.positionalArguments[2] as Rect,
              ),
      ];
    }

    bool poseAt(List<(Rect, Rect)> calls, int frame) {
      return calls.any(
        (call) =>
            call.$1 ==
                Rect.fromLTWH(
                  (frame % 4) * 256.0,
                  (frame ~/ 4) * 256.0,
                  256,
                  256,
                ) &&
            call.$2.bottom > 0 &&
            (call.$2.top / call.$2.height + .9375).abs() < 1e-8,
      );
    }

    expect(poseAt(await draw(), 0), isTrue);
    boss.cooldown = 0;
    run.step(.04);
    expect(run.secretBossCue(boss)?.id, 'orlo');
    final windup = await draw();
    expect(
      poseAt(windup, 5),
      isTrue,
      reason:
          'windup=${boss.windup} release=${boss.strikePose} '
          'position=${boss.position} draw calls: $windup',
    );
    expect(
      windup.any(
        (call) =>
            call.$1 == const Rect.fromLTWH(256, 0, 256, 256) &&
            call.$2.width > 15,
      ),
      isTrue,
    );
    for (var tick = 0; tick < 130 && boss.windup > 0; tick++) {
      run.step(.012);
      if (boss.strikePose > 0) break;
    }
    expect(poseAt(await draw(), 6), isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}
