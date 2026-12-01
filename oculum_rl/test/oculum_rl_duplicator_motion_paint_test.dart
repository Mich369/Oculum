import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';
import 'package:oculum_rl/widgets/oculum_lite_appearance.dart';

const _feet = Point<double>(16, 11);

void main() {
  for (final guest in [false, true]) {
    testWidgets(
      'Duplicatore in movimento, vista ${guest ? 'ospite' : 'solo'}',
      (tester) async {
        final run = LiteRun(
          seed: 196,
          hero: guest ? LiteHero.evasore : LiteHero.duplicatore,
          weapon: LiteWeapon.arco,
          biome: LiteBiome.campo,
          playerCount: guest ? 2 : 1,
        )..position = guest ? const Point(8, 11) : _feet;
        run.enemies.clear();
        run.fauna.clear();
        run.obstacles.clear();
        if (guest) {
          run.addCoopFighter(
            'copy',
            'Duplicatore',
            LiteHero.duplicatore,
            LiteWeapon.arco,
          );
          run.coopFighter('copy')!.position = _feet;
        }
        final key = GlobalKey();
        final repaint = ValueNotifier<int>(0);
        addTearDown(repaint.dispose);
        tester.view.physicalSize = const Size(960, 540);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: key,
              child: ValueListenableBuilder<int>(
                valueListenable: repaint,
                builder: (_, value, _) => OculumLiteArena(
                  run: run,
                  focusAccount: guest ? 'copy' : null,
                  animationLead: value * .00001,
                  guestAppearances: const {
                    'copy': OculumLiteAppearance(
                      body: OculumLiteBody.feminine,
                      outfit: OculumLiteOutfit.duelist,
                    ),
                  },
                ),
              ),
            ),
          ),
        );
        final context = tester.element(find.byType(OculumLiteArena));
        await tester.runAsync(() async {
          for (final asset in [
            OculumLiteArena.duplicatorFrames,
            OculumLiteArena.duplicatorWeaponPoses,
            OculumLiteArena.duplicatorHeads,
            OculumLiteArena.femininePoses,
            OculumLiteArena.feminineHeads,
          ]) {
            await precacheImage(asset, context);
          }
        });
        await tester.pumpAndSettle();
        final visibleSamples = <int>[];
        final frames = <int>{};
        for (var index = 0; index < 15; index++) {
          if (index > 0) {
            final direction = index < 7
                ? const Point<double>(1, 0)
                : const Point<double>(-1, 0);
            if (guest) {
              run.setCoopControls(
                'copy',
                direction,
                _feet + direction * 5,
                attack: false,
                dodge: false,
              );
              run.step(.055);
              run.coopFighter('copy')!.position = _feet;
              expect(run.coopFighter('copy')!.isMoving, isTrue);
            } else {
              run.step(.055, move: direction);
              run.position = _feet;
              expect(run.isMoving, isTrue);
            }
          }
          repaint.value++;
          await tester.pump();
          await tester.runAsync(() async {
            final boundary =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final data = (await image.toByteData())!;
            var warm = 0, signature = 0;
            for (var y = 208; y < 258; y += 2) {
              for (var x = 447; x < 513; x += 2) {
                final offset = (y * image.width + x) * 4;
                final r = data.getUint8(offset);
                final g = data.getUint8(offset + 1);
                final b = data.getUint8(offset + 2);
                if (r >= 103 && r > g * 1.13 && r > b * 1.25) warm++;
                signature =
                    (signature * 31 + data.getUint32(offset)) & 0x7fffffff;
              }
            }
            visibleSamples.add(warm);
            frames.add(signature);
            final folder = Platform.environment['OCULUM_DUPLICATOR_CAPTURE'];
            if (folder != null && [0, 3, 8, 13].contains(index)) {
              final png = (await image.toByteData(
                format: ui.ImageByteFormat.png,
              ))!;
              await File('$folder/${guest ? "ospite" : "solo"}-$index.png')
                  .writeAsBytes(png.buffer.asUint8List());
            }
            image.dispose();
          });
        }
        expect(visibleSamples, everyElement(greaterThan(10)));
        expect(frames.length, greaterThan(3));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
