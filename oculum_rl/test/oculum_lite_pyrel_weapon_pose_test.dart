import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

class _Canvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

void main() {
  testWidgets(
    'Pyrel uses the authored Scettro without a second staff overlay',
    (tester) async {
      final run =
          LiteRun(seed: 251, hero: LiteHero.pyrel, weapon: LiteWeapon.scettro)
            ..position = const Point(14, 11)
            ..obstacles.clear()
            ..enemies.clear()
            ..fauna.clear()
            ..loot.clear();
      const tile = AssetImage('assets/oculum/lite/terreno-campo-tile-ink.webp');
      final body = OculumLiteArena.rosterMotion;
      final gear = OculumLiteArena.weaponArt(LiteWeapon.scettro)!;
      final legacy = OculumLiteArena.newActors;
      final sword = OculumLiteArena.weaponArt(LiteWeapon.spadaScudo)!;
      final images = <AssetImage, ImageInfo>{};
      final streams = <(ImageStream, ImageStreamListener)>[];
      addTearDown(() {
        for (final (stream, listener) in streams) {
          stream.removeListener(listener);
        }
        for (final image in images.values) {
          image.dispose();
        }
      });
      final view = ValueNotifier(0);
      addTearDown(view.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: OculumLiteArena(run: run, view: view),
        ),
      );
      final context = tester.element(find.byType(OculumLiteArena));
      await tester.runAsync(() async {
        await Future.wait([
          precacheImage(tile, context),
          precacheImage(OculumLiteArena.groundArt, context),
        ]);
        for (final asset in [body, gear, legacy, sword]) {
          await precacheImage(asset, context);
          final stream = asset.resolve(createLocalImageConfiguration(context));
          final listener = ImageStreamListener((info, _) {
            images[asset]?.dispose();
            images[asset] = info;
          });
          stream.addListener(listener);
          streams.add((stream, listener));
        }
      });
      await tester.pump();
      expect(images.keys, unorderedEquals([body, gear, legacy, sword]));
      var painter = tester
          .widget<CustomPaint>(
            find
                .descendant(
                  of: find.byType(OculumLiteArena),
                  matching: find.byType(CustomPaint),
                )
                .first,
          )
          .painter!;
      const size = Size(800, 600);
      List<Invocation> draws(AssetImage source) {
        final canvas = _Canvas();
        painter.paint(canvas, size);
        return canvas.invocations
            .map((call) => call.invocation)
            .where(
              (draw) =>
                  draw.memberName == #drawImageRect &&
                  images[source]!.image.isCloneOf(
                    draw.positionalArguments[0] as ui.Image,
                  ),
            )
            .toList();
      }

      expect(
        draws(body).single.positionalArguments[1],
        const Rect.fromLTWH(0, 528, 288, 176),
      );
      expect(draws(gear), isEmpty);
      for (var i = 0; i < 5; i++) {
        run.step(.032, move: const Point(1, 0));
      }
      view.value++;
      await tester.pump();
      expect(
        draws(body).single.positionalArguments[1],
        isNot(const Rect.fromLTWH(0, 528, 288, 176)),
      );
      expect(draws(gear), isEmpty);
      run.ownedWeapons.add(LiteWeapon.spadaScudo);
      expect(run.assignQuickWeapon(1, LiteWeapon.spadaScudo), isTrue);
      expect(run.switchCombatWeapon(1), isTrue);
      expect(run.weapon, LiteWeapon.spadaScudo);
      for (var i = 0; i < 10; i++) {
        run.step(.032);
      }
      view.value++;
      await tester.pump();
      expect(draws(body), isEmpty);
      expect(
        draws(legacy).single.positionalArguments[1],
        const Rect.fromLTWH(0, 1440, 360, 240),
      );
      expect(draws(gear), isEmpty);
      expect(draws(sword), isNotEmpty);

      // A different Staff variant shares the moveset, not the sprite identity.
      run.ownedWeapons.add(LiteWeapon.vergaCorvina);
      expect(run.assignQuickWeapon(2, LiteWeapon.vergaCorvina), isTrue);
      expect(run.switchCombatWeapon(1), isTrue);
      expect(run.weapon, LiteWeapon.vergaCorvina);
      expect(run.weapon.moveset, LiteWeapon.scettro);
      view.value++;
      await tester.pump();
      expect(draws(body), isEmpty);
      expect(draws(legacy), isNotEmpty);
      expect(draws(gear), isEmpty);

      expect(run.switchCombatWeapon(1), isTrue);
      expect(run.weapon, LiteWeapon.scettro);
      expect(run.attack(run.position + const Point<double>(9, 0)), isTrue);
      view.value++;
      await tester.pump();
      expect(
        draws(body).single.positionalArguments[1],
        const Rect.fromLTWH(2016, 528, 288, 176),
      );
      expect(draws(gear), isEmpty);
      for (var i = 0; run.projectiles.isEmpty && i < 90; i++) {
        run.step(.01);
      }
      expect(run.projectiles.single.kind, LiteProjectileKind.fireball);

      Future<void> selectPreview(LiteWeapon item) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox(
                width: 250,
                height: 300,
                child: OculumLiteHeroPreview(
                  hero: LiteHero.pyrel,
                  weapon: item,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        painter = tester
            .widget<CustomPaint>(
              find
                  .descendant(
                    of: find.byType(OculumLiteHeroPreview),
                    matching: find.byType(CustomPaint),
                  )
                  .first,
            )
            .painter!;
      }

      await selectPreview(LiteWeapon.scettro);
      expect(
        draws(body).single.positionalArguments[1],
        const Rect.fromLTWH(0, 528, 288, 176),
      );
      expect(draws(gear), isEmpty);
      expect(draws(legacy), isEmpty);

      await selectPreview(LiteWeapon.spadaScudo);
      expect(draws(body), isEmpty);
      expect(draws(legacy), isNotEmpty);
      expect(draws(gear), isEmpty);
      expect(draws(sword), isNotEmpty);

      await selectPreview(LiteWeapon.scettro);
      expect(draws(body), isNotEmpty);
      expect(draws(legacy), isEmpty);
      expect(draws(gear), isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
