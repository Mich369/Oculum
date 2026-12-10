import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

class _PoseCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

void main() {
  testWidgets(
    'Diavolo uses the equipped bow throughout combat and locomotion',
    (tester) async {
      const poses = OculumLiteArena.devilBow;
      const movement = OculumLiteArena.devilBowGait;
      const staff = OculumLiteArena.devilGait;
      const assets = [poses, movement, staff];
      const bow = LiteWeapon.arco;
      const direction = Point<double>(1, 0);
      const interval = 1 / 120;
      final run =
          LiteRun(seed: 251, hero: LiteHero.diavolo, weapon: LiteWeapon.scettro)
            ..position = const Point(14, 11)
            ..enemies.clear()
            ..fauna.clear()
            ..obstacles.clear()
            ..loot.clear()
            ..ownedWeapons.add(bow);
      expect(run.assignQuickWeapon(1, bow), isTrue);
      expect(run.switchCombatWeapon(1), isTrue);
      final view = ValueNotifier(0);
      addTearDown(view.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Column(
            children: [
              Expanded(
                child: OculumLiteArena(run: run, view: view),
              ),
              const OculumLiteHeroPreview(hero: LiteHero.diavolo, weapon: bow),
            ],
          ),
        ),
      );

      final arena = find.byType(OculumLiteArena);
      final preview = find.byType(OculumLiteHeroPreview);
      final context = tester.element(arena);
      final references = <AssetImage, ImageInfo>{};
      final listeners = <(ImageStream, ImageStreamListener)>[];
      addTearDown(() {
        for (final (stream, listener) in listeners) {
          stream.removeListener(listener);
        }
        for (final info in references.values) {
          info.dispose();
        }
      });
      await tester.runAsync(() async {
        await Future.wait([
          precacheImage(OculumLiteArena.groundArt, context),
          for (final asset in assets)
            () {
              final loaded = Completer<void>();
              final stream = asset.resolve(
                createLocalImageConfiguration(context),
              );
              final listener = ImageStreamListener((info, _) {
                references[asset]?.dispose();
                references[asset] = info;
                if (!loaded.isCompleted) loaded.complete();
              }, onError: (error, stack) => loaded.completeError(error, stack));
              listeners.add((stream, listener));
              stream.addListener(listener);
              return loaded.future;
            }(),
        ]);
      });
      await tester.pumpAndSettle();
      expect(references[poses]!.image.width, 3 * 256);
      expect(references[movement]!.image.width, 8 * 256);

      void expectPose(Finder subject, AssetImage atlas, List<int> cells) {
        final surface = find
            .descendant(
              of: subject,
              matching: find.byWidgetPredicate(
                (widget) => widget is CustomPaint && widget.painter != null,
              ),
            )
            .first;
        final canvas = _PoseCanvas();
        tester
            .widget<CustomPaint>(surface)
            .painter!
            .paint(canvas, tester.getSize(surface));
        final actor = canvas.invocations
            .map((record) => record.invocation)
            .where((call) {
              if (call.memberName != #drawImageRect) return false;
              final image = call.positionalArguments[0] as ui.Image;
              return references.values.any(
                (info) => info.image.isCloneOf(image),
              );
            })
            .single;
        expect(
          references[atlas]!.image.isCloneOf(
            actor.positionalArguments[0] as ui.Image,
          ),
          isTrue,
        );
        expect(
          actor.positionalArguments[1],
          isIn(cells.map((cell) => Rect.fromLTWH(cell * 256.0, 0, 256, 256))),
        );
      }

      Future<void> repaint() async {
        view.value++;
        await tester.pumpAndSettle();
      }

      expectPose(preview, poses, [1]);
      expectPose(arena, poses, [0]);
      for (var i = 0; i < 10; i++) {
        run.step(interval, move: direction, walk: true);
      }
      await repaint();
      expectPose(arena, movement, [1, 2]);
      for (var i = 0; i < 10; i++) {
        run.step(interval, move: direction);
      }
      await repaint();
      expectPose(arena, movement, [3, 4]);

      expect(run.dash(run.position + direction * 3), isTrue);
      for (final (ticks, cel) in [(0, 5), (10, 6), (9, 7)]) {
        for (var i = 0; i < ticks; i++) {
          run.step(interval);
        }
        await repaint();
        expectPose(arena, movement, [cel]);
      }
      while (run.burstRemaining > 0) {
        run.step(interval);
      }

      final arrows = run.arrows;
      expect(run.attack(run.position + direction * 3), isTrue);
      await repaint();
      expect(run.arrows, arrows - 1);
      expectPose(arena, poses, [2]);

      expect(run.switchCombatWeapon(-1), isTrue);
      run.step(interval);
      await repaint();
      expectPose(arena, staff, [0]);
    },
  );
}
