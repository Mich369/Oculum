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
  for (final (hero, weapon, atlas) in const [
    (LiteHero.evasore, LiteWeapon.arco, 'evasore-arco-pose-v2-ink.webp'),
    (LiteHero.duplicatore, LiteWeapon.spadaScudo,
     'duplicatore-spada-pose-ink.webp'),
  ]) {
    final art = AssetImage('assets/oculum/lite/$atlas');
    testWidgets('guest ${hero.name} draws the authored running atlas', (
      tester,
    ) async {
      final run =
          LiteRun(
              seed: 5,
              hero: LiteHero.pyrel,
              weapon: LiteWeapon.scettro,
              playerCount: 2,
            )
            ..enemies.clear()
            ..obstacles.clear()
            ..fauna.clear();
      expect(
        run.addCoopFighter('guest', 'Ospite', hero, weapon),
        isTrue,
      );
      final guest = run.coopFighter('guest')!;
      guest.cooldown = 0;
      final start = guest.position;
      await tester.pumpWidget(MaterialApp(home: OculumLiteArena(run: run)));
      final arena = find.byType(OculumLiteArena);
      final context = tester.element(arena);
      final image = await tester.runAsync(() async {
        final ready = Completer<ui.Image>();
        final stream = art.resolve(createLocalImageConfiguration(context));
        late final ImageStreamListener listener;
        listener = ImageStreamListener((info, _) {
          ready.complete(info.image.clone());
          info.dispose();
        }, onError: (error, stack) => ready.completeError(error, stack));
        stream.addListener(listener);
        try {
          return await ready.future;
        } finally {
          stream.removeListener(listener);
        }
      });
      await tester.pumpAndSettle();
      expect(image, isNotNull);
      addTearDown(image!.dispose);
      final painter = tester
          .widget<CustomPaint>(
            find.descendant(of: arena, matching: find.byType(CustomPaint)),
          )
          .painter!;
      final ownedCels = <int>{};
      for (var tick = 0; tick < 13; tick++) {
        expect(
          run.setCoopControls(
            'guest',
            const Point<double>(1, 0),
            start + const Point<double>(9, 0),
            attack: false,
          ),
          isTrue,
        );
        run.step(.04);
        final canvas = _PoseCanvas();
        painter.paint(canvas, const Size(800, 600));
        for (final call in canvas.invocations) {
          if (call.invocation.memberName != #drawImageRect) continue;
          final args = call.invocation.positionalArguments;
          if (!(args[0] as ui.Image).isCloneOf(image)) continue;
          final rect = args[1] as Rect;
          final cell = image.width / 3;
          ownedCels.add((rect.left ~/ cell) + 3 * (rect.top ~/ cell));
        }
      }
      expect(
        ownedCels,
        containsAll([3, 4]),
        reason:
            'guest $start -> ${guest.position}, speed ${guest.stride.speed}, '
            'cooldown ${guest.cooldown}, moving ${guest.isMoving}',
      );
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'Ashley runs with two authored cels and uses a separate dash cel',
    (tester) async {
      final run =
          LiteRun(seed: 5, hero: LiteHero.ashley, weapon: LiteWeapon.guanti)
            ..position = const Point<double>(10, 10)
            ..enemies.clear()
            ..obstacles.clear()
            ..fauna.clear();
      await tester.pumpWidget(MaterialApp(home: OculumLiteArena(run: run)));
      final arena = find.byType(OculumLiteArena);
      final context = tester.element(arena);
      await tester.runAsync(
        () => precacheImage(
          const AssetImage('assets/oculum/lite/ashley-pose-ink.webp'),
          context,
        ),
      );
      await tester.pumpAndSettle();

      Set<int> ashleyCels() {
        final painter = tester
            .widget<CustomPaint>(
              find.descendant(of: arena, matching: find.byType(CustomPaint)),
            )
            .painter!;
        final canvas = _PoseCanvas();
        painter.paint(canvas, const Size(800, 600));
        final cels = <int>{};
        for (final call in canvas.invocations) {
          if (call.invocation.memberName != #drawImageRect) continue;
          final args = call.invocation.positionalArguments;
          final image = args[0] as ui.Image;
          final source = args[1] as Rect;
          final destination = args[2] as Rect;
          if (image.width == 1024 &&
              image.height == 512 &&
              source.width == 256 &&
              source.height == 256 &&
              (destination.height - 2.48 * 256 / 176).abs() < 1e-6) {
            expect(destination.top / destination.height, closeTo(-.9375, 1e-6));
            cels.add(
              (source.left / 256).round() + 4 * (source.top / 256).round(),
            );
          }
        }
        return cels;
      }

      expect(ashleyCels(), contains(0));
      final running = <int>{};
      for (var tick = 0; tick < 17; tick++) {
        run.step(.04, move: const Point<double>(1, 0));
        running.addAll(ashleyCels());
      }
      expect(running, containsAll([1, 2]));
      expect(run.dash(run.position + const Point<double>(3, 0)), isTrue);
      run.step(.05);
      expect(ashleyCels(), contains(3));
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Evasore keeps two worn gauntlets in guard and both running cels', (
    tester,
  ) async {
    final run =
        LiteRun(seed: 5, hero: LiteHero.evasore, weapon: LiteWeapon.guanti)
          ..position = const Point<double>(10, 10)
          ..enemies.clear()
          ..obstacles.clear()
          ..fauna.clear();
    await tester.pumpWidget(MaterialApp(home: OculumLiteArena(run: run)));
    final arena = find.byType(OculumLiteArena);
    final context = tester.element(arena);
    await tester.runAsync(() async {
      await Future.wait([
        precacheImage(OculumLiteArena.weaponArt(LiteWeapon.guanti)!, context),
        precacheImage(OculumLiteArena.evasorFrames, context),
      ]);
    });
    await tester.pumpAndSettle();
    final painter = tester
        .widget<CustomPaint>(
          find.descendant(of: arena, matching: find.byType(CustomPaint)),
        )
        .painter!;

    (int?, List<({Offset wrist, double turn, double scale})>) paintGauntlets() {
      final canvas = _PoseCanvas();
      painter.paint(canvas, const Size(800, 600));
      final calls = canvas.invocations.map((call) => call.invocation).toList();
      final gauntlets = <({Offset wrist, double turn, double scale})>[];
      int? cel;
      for (var index = 0; index < calls.length; index++) {
        final call = calls[index];
        if (call.memberName != #drawImageRect) continue;
        final args = call.positionalArguments;
        final image = args[0] as ui.Image;
        final source = args[1] as Rect;
        final destination = args[2] as Rect;
        if (image.width == 672 && source.size == const Size.square(336) &&
            (destination.height - 2.28).abs() < 1e-6) {
          cel = (source.left / 336).round() + 2 * (source.top / 336).round();
        }
        if (image.width != 192 ||
            source.size != const Size.square(192) ||
            destination.size != const Size.square(192)) {
          continue;
        }
        final translation = calls[index - 5];
        final rotation = calls[index - 4];
        final scale = calls[index - 3];
        expect(translation.memberName, #translate);
        expect(rotation.memberName, #rotate);
        expect(scale.memberName, #scale);
        gauntlets.add((
          wrist: Offset(
            translation.positionalArguments[0] as double,
            translation.positionalArguments[1] as double,
          ),
          turn: rotation.positionalArguments.first as double,
          scale: scale.positionalArguments.first as double,
        ));
      }
      expect(gauntlets, hasLength(2));
      for (final gauntlet in gauntlets) {
        expect(gauntlet.scale, lessThan(.005));
      }
      expect(gauntlets.first.wrist.dx, lessThan(0));
      expect(gauntlets.last.wrist.dx, greaterThan(0));
      return (cel, gauntlets);
    }

    final (_, guard) = paintGauntlets();
    expect(guard.every((gauntlet) => gauntlet.wrist.dy < -1), isTrue);
    expect(run.attack(const Point<double>(14, 10)), isTrue);
    run.step(.04);
    final (_, winding) = paintGauntlets();
    expect(winding.last.wrist.dx, lessThan(guard.last.wrist.dx));
    expect(winding.last.turn, isNot(closeTo(guard.last.turn, .1)));
    for (var tick = 0; tick < 60; tick++) {
      run.step(.04);
    }
    final running = <int>{};
    for (var tick = 0; tick < 20; tick++) {
      run.step(.04, move: const Point<double>(1, 0));
      final (cel, _) = paintGauntlets();
      if (cel != null) running.add(cel);
    }
    expect(running, containsAll([1, 2]));
    await tester.pumpWidget(const SizedBox());
  });
}
