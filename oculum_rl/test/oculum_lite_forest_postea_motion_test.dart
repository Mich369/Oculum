import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const _forestArt = AssetImage(
  'assets/oculum/lite/baby-forest-demon-pose-ink.webp',
);
const _droneArt = AssetImage('assets/oculum/lite/drone-postea-pose-ink.webp');

class _MotionCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

void main() {
  testWidgets('forest and Postea poses follow host, guest, enemies and pets', (
    tester,
  ) async {
    final field =
        LiteRun(
            seed: 251,
            hero: LiteHero.babyForestDemon,
            weapon: LiteWeapon.guanti,
            playerCount: 2,
          )
          ..enemies.clear()
          ..fauna.clear()
          ..obstacles.clear()
          ..position = const Point(15, 10);
    expect(
      field.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.dronePostea,
        LiteWeapon.balestraRunica,
      ),
      isTrue,
    );
    field
      ..time = 7
      ..coopFighters.single.position = const Point(16, 11);
    field.enemies.addAll([
      LiteEnemy(501, LiteEnemyKind.babyForestDemon, const Point(15, 8), 100),
      LiteEnemy(502, LiteEnemyKind.dronePostea, const Point(15, 9), 100),
    ]);
    field.clones.addAll([
      LiteClone(
        const Point(15, 12),
        55,
        LiteWeapon.guanti,
        companion: LiteCompanion.babyForestDemon,
        id: 503,
      ),
      LiteClone(
        const Point(15, 13),
        55,
        LiteWeapon.balestraRunica,
        companion: LiteCompanion.drone,
        id: 504,
      ),
    ]);
    final state = field.toJson(includeEffects: true);
    final enemies = (state['enemies'] as List).cast<Map>();
    final pets = (state['clones'] as List).cast<Map>();
    final guest = (state['fighters'] as List).single as Map;

    Future<List<int>> draw() async {
      final arena = find.byType(OculumLiteArena);
      await tester.pumpWidget(
        MaterialApp(home: OculumLiteArena(run: LiteRun.fromJson(state))),
      );
      await tester.runAsync(() async {
        final context = tester.element(arena);
        await precacheImage(_forestArt, context);
        await precacheImage(_droneArt, context);
      });
      await tester.pumpAndSettle();
      final painter = tester
          .widget<CustomPaint>(
            find.descendant(of: arena, matching: find.byType(CustomPaint)),
          )
          .painter!;
      final canvas = _MotionCanvas();
      painter.paint(canvas, const Size(800, 600));
      final frames = <int>[];
      for (final call in canvas.invocations.map((entry) => entry.invocation)) {
        if (call.memberName != #drawImageRect) continue;
        final image = call.positionalArguments[0] as ui.Image;
        final source = call.positionalArguments[1] as Rect;
        final target = call.positionalArguments[2] as Rect;
        if (image.width != 864 || image.height != 864 || source.width != 288) {
          continue;
        }
        final grounded = (target.height - 2.80).abs() < .001;
        final hovering = (target.height - 2.64).abs() < .001;
        if (!grounded && !hovering) continue;
        if (grounded) {
          expect(target.top + target.height * 265 / 288, closeTo(0, 1e-8));
        } else {
          expect(
            target.top + target.height * 150 / 288,
            inInclusiveRange(-1.33, -1.23),
          );
        }
        frames.add(source.top ~/ 288 * 3 + source.left ~/ 288);
      }
      return frames;
    }

    expect(await draw(), [0, 0, 0, 0, 0, 0]);

    enemies[0]['stride'] = [.23, 1.0, 1.4];
    enemies[1]['stride'] = [.23, 1.0, 4.8];
    state
      ..['stride'] = [.53, 1.0, 1.4]
      ..['strideWalking'] = true;
    guest
      ..['stride'] = [.94, 1.0, 4.8]
      ..['strideWalking'] = false;
    pets[0]['stride'] = [.94, 1.0, 4.3];
    pets[1]['stride'] = [.23, 1.0, 2.2];
    expect(await draw(), [1, 3, 2, 4, 4, 1]);

    for (final enemy in enemies) {
      enemy['clashRemaining'] = .1;
    }
    for (final pet in pets) {
      pet['petDash'] = [
        [1, 0],
        .13,
      ];
    }
    state['burstTime'] = .13;
    guest['dashRemaining'] = .12;
    expect(await draw(), [5, 5, 5, 5, 5, 5]);

    enemies[0]
      ..remove('clashRemaining')
      ..['strikePose'] = .18;
    enemies[1]
      ..remove('clashRemaining')
      ..['hitFlash'] = .11;
    pets[0]
      ..remove('petDash')
      ..['swing'] = .20;
    pets[1]
      ..remove('petDash')
      ..['swing'] = .20;
    state
      ..remove('burstTime')
      ..['weaponReleasedAt'] = 7;
    guest
      ..remove('dashRemaining')
      ..['weaponReleasedAt'] = 7;
    expect(await draw(), [6, 7, 6, 6, 6, 6]);

    state['openCooldown'] = LiteRun.openRecoveryFor(field.openGrade) - .05;
    guest['openCooldown'] =
        LiteRun.openRecoveryFor(field.coopFighters.single.openGrade) - .05;
    expect(await draw(), [6, 7, 8, 8, 6, 6]);

    await tester.pumpWidget(const SizedBox());
  });
}
