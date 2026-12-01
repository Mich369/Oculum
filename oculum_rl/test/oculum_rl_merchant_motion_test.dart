import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
