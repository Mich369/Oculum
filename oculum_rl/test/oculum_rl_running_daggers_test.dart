import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

typedef _Draw = ({ui.Image image, Rect source, Rect target, Matrix4 transform});

class _MotionCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;

  Iterable<_Draw> get draws sync* {
    var transform = Matrix4.identity();
    final stack = <Matrix4>[];
    for (final record in invocations) {
      final invocation = record.invocation;
      final args = invocation.positionalArguments;
      switch (invocation.memberName) {
        case #save || #saveLayer:
          stack.add(transform.clone());
        case #restore:
          transform = stack.removeLast();
        case #translate:
          transform.translateByDouble(
            args[0] as double,
            args[1] as double,
            0,
            1,
          );
        case #scale:
          final x = args[0] as double;
          final y = args.length > 1 ? args[1] as double? : null;
          transform.scaleByDouble(x, y ?? x, 1, 1);
        case #rotate:
          transform.rotateZ(args[0] as double);
        case #skew:
          transform.multiply(
            Matrix4.identity()
              ..setEntry(0, 1, args[0] as double)
              ..setEntry(1, 0, args[1] as double),
          );
        case #transform:
          transform.multiply(Matrix4.fromList(args.single as List<double>));
        case #drawImageRect:
          yield (
            image: args[0] as ui.Image,
            source: args[1] as Rect,
            target: args[2] as Rect,
            transform: transform.clone(),
          );
      }
    }
  }
}

void main() {
  const guestId = 'running-guest';
  const blades = LiteWeapon.doppieLame;
  for (final guestRun in [false, true]) {
    final actor = guestRun ? 'guest' : 'solo';
    testWidgets('Doppie Lame fit both clenched fists during running ($actor)', (
      tester,
    ) async {
      final run =
          LiteRun(
              seed: 251,
              hero: guestRun ? LiteHero.duplicatore : LiteHero.evasore,
              weapon: guestRun ? LiteWeapon.spadaScudo : blades,
              playerCount: guestRun ? 2 : 1,
            )
            ..position = const Point(14, 11)
            ..obstacles.clear()
            ..enemies.clear()
            ..fauna.clear()
            ..stageClear = true;
      if (guestRun) {
        expect(
          run.addCoopFighter(guestId, 'Ospite', LiteHero.evasore, blades),
          isTrue,
        );
        run.coopFighter(guestId)!
          ..position = const Point(16, 11)
          ..cooldown = 0;
      }
      final view = ValueNotifier(0);
      addTearDown(view.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: OculumLiteArena(run: run, view: view),
        ),
      );
      final arena = tester.element(find.byType(OculumLiteArena));
      final poses = OculumLiteArena.evasorFrames;
      final daggers = OculumLiteArena.weaponArt(blades)!;
      final loaded = <AssetImage, ImageInfo>{};
      final streams = <(ImageStream, ImageStreamListener)>[];
      addTearDown(() {
        for (final (stream, listener) in streams) {
          stream.removeListener(listener);
        }
        for (final info in loaded.values) {
          info.dispose();
        }
      });
      await tester.runAsync(() async {
        for (final art in [poses, daggers]) {
          await precacheImage(art, arena);
          final stream = art.resolve(createLocalImageConfiguration(arena));
          final listener = ImageStreamListener((info, _) {
            loaded[art]?.dispose();
            loaded[art] = info;
          });
          stream.addListener(listener);
          streams.add((stream, listener));
        }
      });
      await tester.pump();
      expect(loaded.length, 2);

      List<_Draw> paint() {
        final painter = tester
            .widget<CustomPaint>(
              find
                  .descendant(
                    of: find.byType(OculumLiteArena),
                    matching: find.byType(CustomPaint),
                  )
                  .first,
            )
            .painter!;
        final canvas = _MotionCanvas();
        painter.paint(canvas, const Size(800, 600));
        return canvas.draws.toList();
      }

      final fists = {
        const Rect.fromLTWH(336, 0, 336, 336): (
          const Offset(98, 154),
          const Offset(267, 124),
        ),
        const Rect.fromLTWH(0, 336, 336, 336): (
          const Offset(100, 147),
          const Offset(284, 108),
        ),
      };
      for (final direction in const [1.0, -1.0]) {
        final move = Point(direction, 0.0);
        if (guestRun) {
          final guest = run.coopFighter(guestId)!;
          expect(
            run.setCoopControls(
              guestId,
              move,
              guest.position + move * 4,
              attack: false,
            ),
            isTrue,
          );
        } else {
          run.lookAt(run.position + move * 4);
        }
        final samples = <Rect>{};
        for (var tick = 0; tick < 16 && samples.length < 2; tick++) {
          run.step(.032, move: guestRun ? const Point(0, 0) : move);
          view.value++;
          await tester.pump();
          final draws = paint();
          final body = draws
              .where(
                (draw) =>
                    loaded[poses]!.image.isCloneOf(draw.image) &&
                    fists.containsKey(draw.source),
              )
              .firstOrNull;
          if (body == null || !samples.add(body.source)) continue;
          final weapons = draws
              .where((draw) => loaded[daggers]!.image.isCloneOf(draw.image))
              .toList();
          expect(
            weapons,
            hasLength(2),
            reason: 'One separate dagger in each fist',
          );
          expect(draws.indexOf(weapons.last), lessThan(draws.indexOf(body)));
          final (farFist, nearFist) = fists[body.source]!;
          for (final (dagger, grip, fist, tip, horizontal) in [
            (
              weapons.first,
              const Offset(109, 144),
              farFist,
              const Offset(147, 32),
              -direction,
            ),
            (
              weapons.last,
              const Offset(62, 132),
              nearFist,
              const Offset(108, 29),
              direction,
            ),
          ]) {
            final atHand = MatrixUtils.transformPoint(
              body.transform,
              body.target.topLeft +
                  Offset(
                    fist.dx / 336 * body.target.width,
                    fist.dy / 336 * body.target.height,
                  ),
            );
            final atGrip = MatrixUtils.transformPoint(dagger.transform, grip);
            final bladeTip = MatrixUtils.transformPoint(dagger.transform, tip);
            expect((atGrip - atHand).distance, lessThan(.01));
            expect((bladeTip.dx - atGrip.dx) * horizontal, greaterThan(0));
          }
        }
        expect(samples.length, 2, reason: 'Both illustrated running steps');
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
