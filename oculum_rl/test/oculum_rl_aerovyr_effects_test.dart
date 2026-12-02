import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

void main() {
  testWidgets(
    'Aerovyr raster draws the cross, revival and crown from the world frame',
    (tester) async {
      final run =
          LiteRun(
              seed: 921,
              hero: LiteHero.duplicatore,
              weapon: LiteWeapon.guanti,
              biome: LiteBiome.dungeon,
            )
            ..stage = LiteRun.finalStage
            ..thirdRoom = LiteThirdAct.rooms.length
            ..position = const Point(20, 11)
            ..obstacles.clear()
            ..fauna.clear()
            ..enemies.clear();
      final boss =
          LiteEnemy(1220, LiteEnemyKind.aerovyr, const Point(14, 11), 1000)
            ..hp = 500
            ..cooldown = 0;
      run.enemies.add(boss);
      final viewport = GlobalKey();
      final notifier = ValueNotifier<int>(0);
      addTearDown(notifier.dispose);
      tester.view.physicalSize = const Size(1024, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      void step(double duration) {
        for (var i = 0; i < (duration * 120).ceil(); i++) {
          run.step(1 / 120);
        }
      }

      Future<Uint8List?> capture(String name, LiteRun world) async {
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: viewport,
              child: OculumLiteArena(run: world, view: notifier),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 320)),
        );
        await tester.pump();
        return tester.runAsync(() async {
          final boundary =
              viewport.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await boundary.toImage();
          try {
            final pixels = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!.buffer.asUint8List();
            final directory = Platform.environment['OCULUM_AEROVYR_CAPTURE'];
            if (directory != null && !name.endsWith('base')) {
              await File('$directory/$name.png').writeAsBytes(pixels);
            }
            return pixels;
          } finally {
            image.dispose();
          }
        });
      }

      Future<void> check(String name, LiteImpactTarget effect) async {
        final frame = run.toJson(includeEffects: true);
        final received = LiteRun.fromJson(frame);
        expect(
          received.combatImpacts.any((event) => event.target == effect),
          isTrue,
        );
        final visible = await capture(name, received);
        final neutral = await capture(
          '$name-base',
          LiteRun.fromJson({...frame}..remove('impacts')),
        );
        expect(visible, isNotNull);
        expect(neutral, isNotNull);
        expect(visible, isNot(equals(neutral)));
        expect(tester.takeException(), isNull);
      }

      step(.01);
      final cross = run.stormWarning(boss)!;
      expect(cross.pattern, LiteStormPattern.croce);
      await capture('caricamento-base', run);
      run.position = cross.target + const Point(1.05, 1.05);
      step(cross.duration + .14);
      await check('01-Croce', LiteImpactTarget.stormRelease);

      run.projectiles.add(
        LiteProjectile(
          position: boss.position - const Point(.5, 0),
          direction: const Point(1, 0),
          speed: 60,
          remaining: 3,
          damage: 1500,
        ),
      );
      step(.10);
      expect(run.aerovyrPhase(boss), 3);
      await check('02-Rinascita', LiteImpactTarget.stormRebirth);

      step(.60);
      if (!boss.attacking) step(.17);
      final crown = run.stormWarning(boss)!;
      expect(crown.pattern, LiteStormPattern.corona);
      step(crown.remaining + .07);
      await check('03-Corona', LiteImpactTarget.stormRelease);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
