import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const _merchantView = Size(1280, 720);

class _DirectionCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

double _merchantCelError(
  ByteData atlas,
  int cell,
  ByteData capture,
  LiteRun run,
  Point<double> feet,
  double height,
) {
  const edge = 256;
  const scaleY = .79;
  final worldScale = min(
    _merchantView.width / run.width,
    _merchantView.height / (run.height * scaleY),
  );
  final foot = _merchantView.center(Offset.zero) +
      Offset(
        (feet.x - run.width / 2) * worldScale,
        (feet.y - run.height / 2) * worldScale * scaleY,
      );
  final pixelScale = worldScale * height / edge;
  var difference = 0, samples = 0;
  for (var y = 16; y < 225; y += 6) {
    for (var x = 16; x < 240; x += 6) {
      final source = ((cell ~/ 4 * edge + y) * 1024 +
          cell % 4 * edge + x) * 4;
      if (atlas.getUint8(source + 3) < 247) continue;
      final screenX = (foot.dx + (x + .5 - 128) * pixelScale).floor();
      final screenY =
          (foot.dy + (y + .5 - 249) * pixelScale * scaleY).floor();
      final pixel = (screenY * _merchantView.width.toInt() + screenX) * 4;
      for (var channel = 0; channel < 3; channel++) {
        difference +=
            (atlas.getUint8(source + channel) - capture.getUint8(pixel + channel))
                .abs();
        samples++;
      }
    }
  }
  expect(samples, greaterThan(60));
  return difference / samples;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the shared actor resolver uses all eight atlas indices', () {
    expect(
      LiteActorFacing.values.map((facing) =>
          LiteActorFacing.fromDirection(facing.direction * 2.15)),
      orderedEquals(LiteActorFacing.values),
    );
    expect(LiteActorFacing.fromDirection(const Point<double>(0, 0)), isNull);
    expect(
      LiteActorFacing.fromDirection(const Point<double>(double.infinity, 1)),
      isNull,
    );
    expect(LiteBossFacing.values, LiteActorFacing.values);
  });

  for (final (tag, seed, stage, station, height, provider, field) in const [
    ('goblin', 13, 0, LiteRestStation.merchant, 1.88,
        OculumLiteArena.merchantGoblinDirections, false),
    ('armaiola', 14, 0, LiteRestStation.merchant, 2.48,
        OculumLiteArena.merchantArmorerDirections, false),
    ('pittrice', 14, 6, LiteRestStation.art, 2.48,
        OculumLiteArena.artTutorDirections, false),
    ('goblin-piano', 13, 0, LiteRestStation.merchant, 1.88,
        OculumLiteArena.merchantGoblinDirections, true),
  ]) {
    testWidgets('$tag paints each cel toward its local visitor', (
      tester,
    ) async {
      final run = LiteRun(
        seed: seed,
        hero: LiteHero.duplicatore,
        weapon: LiteWeapon.spadaScudo,
        playerCount: tag == 'goblin' || field ? 2 : 1,
      )
        ..stage = stage
        ..restHub = !field
        ..stageClear = field
        ..enemies.clear()
        ..fauna.clear()
        ..obstacles.clear();
      final feet = field ? run.shopPosition : run.restStationPoint(station);
      if (station == LiteRestStation.art) expect(run.devilArtTutor, isFalse);
      LiteCoopFighter? fighter;
      if (tag == 'goblin' || field) {
        expect(run.hubGoblin, isTrue);
        expect(
          run.addCoopFighter('ospite', 'Ospite', LiteHero.ashley, LiteWeapon.arco),
          isTrue,
        );
        fighter = run.coopFighter('ospite')!
          ..position = feet + const Point<double>(5, 0);
      }
      tester.view.physicalSize = _merchantView;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final boundary = GlobalKey();
      final frame = ValueNotifier<int>(0);
      addTearDown(frame.dispose);

      Future<void> show({String? focusAccount}) => tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: boundary,
            child: OculumLiteArena(
              run: run,
              view: frame,
              wholeArena: true,
              focusAccount: focusAccount,
            ),
          ),
        ),
      );

      await show();
      final atlas = (await tester.runAsync(() async {
        if (Platform.environment.containsKey('OCULUM_DIRECTIONS_CAPTURE')) {
          await (FontLoader('Poppins')
            ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'))).load();
        }
        final bytes = await rootBundle.load(provider.assetName);
        final codec = await ui.instantiateImageCodec(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        );
        final image = (await codec.getNextFrame()).image;
        codec.dispose();
        expect((image.width, image.height), (1024, 512));
        final pixels = (await image.toByteData())!;
        image.dispose();
        await precacheImage(provider, boundary.currentContext!);
        return pixels;
      }))!;
      await tester.pump();

      Future<void> expectCel(LiteActorFacing expected) async {
        frame.value++;
        await tester.pump();
        if (field) {
          // The floor has a different light pass from the rest hub. Verify the
          // source rectangle actually submitted by the production arena painter.
          final painter = tester.widget<CustomPaint>(find.descendant(
            of: find.byType(OculumLiteArena), matching: find.byType(CustomPaint),
          )).painter!;
          final canvas = _DirectionCanvas();
          painter.paint(canvas, _merchantView);
          final selected = canvas.invocations.where((call) {
            if (call.invocation.memberName != #drawImageRect) return false;
            final args = call.invocation.positionalArguments;
            final image = args[0] as ui.Image;
            final source = args[1] as Rect;
            final destination = args[2] as Rect;
            return image.width == 1024 && image.height == 512 &&
                source.width == 256 && source.height == 256 &&
                (destination.width - height).abs() < 1e-8;
          }).map((call) => call.invocation.positionalArguments[1] as Rect);
          expect(selected, contains(Rect.fromLTWH(
            (expected.index % 4) * 256.0, (expected.index ~/ 4) * 256.0, 256, 256,
          )));
          return;
        }
        final pixels = (await tester.runAsync(() async {
          final repaint = boundary.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final image = await repaint.toImage();
          final bytes = (await image.toByteData())!;
          if (Platform.environment['OCULUM_DIRECTIONS_CAPTURE'] case final dir?) {
            final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
            await File('$dir/$tag-${expected.name}.png').writeAsBytes(
              png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
            );
          }
          image.dispose();
          return bytes;
        }))!;
        final scores = [
          for (final facing in LiteActorFacing.values)
            _merchantCelError(atlas, facing.index, pixels, run, feet, height),
        ];
        expect(scores[expected.index], lessThan(24), reason: '$expected $scores');
        expect(scores.indexOf(scores.reduce(min)), expected.index, reason: '$scores');
      }

      for (final facing in LiteActorFacing.values) {
        run.position = feet + facing.direction * (field ? 1.7 : 2.1);
        if (field) {
          expect(run.canOpenShop, isTrue);
        } else {
          expect(run.restStationNearby(), station);
        }
        await expectCel(facing);
      }

      if (fighter != null) {
        run.position = feet + const Point<double>(5, 0);
        fighter.position = feet + LiteActorFacing.northWest.direction * (field ? 1.7 : 2.1);
        if (!field) expect(run.restStationNearby(fighter), station);
        await show(focusAccount: fighter.account);
        await expectCel(LiteActorFacing.northWest);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  for (final atlas in [
    OculumLiteArena.artTutorMotion,
    OculumLiteArena.devilTutorMotion,
    OculumLiteArena.merchantArmorer,
    OculumLiteArena.merchantGoblin,
    OculumLiteArena.merchantRelicsMotion,
  ]) {
    test(
      'merchant sheet has four distinct grounded poses for ${atlas.assetName}',
      () async {
        final asset = await rootBundle.load(atlas.assetName);
        final codec = await ui.instantiateImageCodec(
          asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes),
        );
        addTearDown(codec.dispose);
        final image = (await codec.getNextFrame()).image;
        addTearDown(image.dispose);
        expect(image.width, image.height);
        final side = atlas == OculumLiteArena.merchantRelicsMotion ? 256 : 320;
        expect(image.width, side * 2);
        final pixels = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        final poses = <int>{};
        for (var frame = 0; frame < 4; frame++) {
          final left = frame % 2 * side;
          final top = frame ~/ 2 * side;
          var head = side;
          var feet = 0;
          var signature = 0;
          for (var y = 0; y < side; y++) {
            for (var x = 0; x < side; x++) {
              final pixel = ((top + y) * image.width + left + x) * 4;
              if (pixels.getUint8(pixel + 3) < 128) continue;
              if (y < head) head = y;
              if (y > feet) feet = y;
              signature =
                  (signature * 31 + pixels.getUint32(pixel) + x + y) &
                  0x7fffffff;
            }
          }
          expect(head, greaterThan(0));
          expect(feet, inInclusiveRange(side - 11, side - 7));
          expect(feet - head, greaterThan(side * .8));
          poses.add(signature);
        }
        expect(poses, hasLength(4));
      },
    );
  }

  testWidgets('the relic merchant is rendered at the actual map stall', (
    tester,
  ) async {
    final run = Iterable.generate(
      100,
      (seed) => LiteRun(
        seed: seed,
        hero: LiteHero.duplicatore,
        weapon: LiteWeapon.spadaScudo,
        biome: LiteBiome.dungeon,
        explorationRoutes: true,
      )..stage = 4,
    ).firstWhere((run) => run.restStations.contains(LiteRestStation.relics));
    final site = run.restStationPoint(LiteRestStation.relics);
    run
      ..position = site - const Point<double>(1.4, 0)
      ..time = 5.4 - (site.x * .12) % 5.4;
    expect(run.canUseRestStation(LiteRestStation.relics), isTrue);
    tester.view.physicalSize = const Size(1152, 648);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final frame = ValueNotifier<int>(0);
    addTearDown(frame.dispose);
    final capture = GlobalKey();
    await tester.runAsync(() async {
      final font = FontLoader('Poppins')
        ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'));
      await font.load();
    });
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: capture,
          child: OculumLiteArena(run: run, view: frame),
        ),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 450));
    });
    await tester.pump();

    Future<List<int>?> snapshot(String name) => tester.runAsync(() async {
      final boundary =
          capture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      try {
        final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        final bytes = data.buffer.asUint8List();
        if (Platform.environment['OCULUM_RELICS_CAPTURE'] case final dir?) {
          await File('$dir/$name.png').writeAsBytes(bytes);
        }
        return bytes;
      } finally {
        image.dispose();
      }
    });

    final initial = await snapshot('01-mercante-riposo');
    run.time += .58;
    frame.value++;
    await tester.pump();
    expect(await snapshot('02-mercante-esamina'), isNot(equals(initial)));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
