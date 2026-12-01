import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const _target = Point<double>(21, 11);
const _blade = LiteWeapon.stareyes;

void main() {
  testWidgets(
    'the original sprite is visible in the Evasore preview only at a grip',
    (tester) async {
      final key = GlobalKey();
      final choice = ValueNotifier((LiteHero.evasore, _blade));
      addTearDown(choice.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: RepaintBoundary(
              key: key,
              child: ColoredBox(
                color: const Color(0xff171819),
                child: SizedBox(
                  width: 350,
                  height: 360,
                  child: ValueListenableBuilder(
                    valueListenable: choice,
                    builder: (_, loadout, _) => OculumLiteHeroPreview(
                      hero: loadout.$1,
                      weapon: loadout.$2,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await _assets(tester, find.byType(OculumLiteHeroPreview));
      final held = await _capture(tester, key, 'anteprima-presa-primaria');
      expect(held.bladePixels, greaterThan(40));
      choice.value = (LiteHero.ashley, _blade);
      await tester.pumpAndSettle();
      final ashley = await _capture(tester, key, 'ashley-presa-primaria');
      expect(ashley.bladePixels, greaterThan(20));
      choice.value = (LiteHero.pollo, _blade);
      await tester.pumpAndSettle();
      final animal = await _capture(tester, key, 'pollo-senza-lama');
      choice.value = (LiteHero.pollo, LiteWeapon.armamentoNaturale);
      await tester.pumpAndSettle();
      final natural = await _capture(tester, key, 'pollo-armamento-naturale');
      expect(animal.pixels, natural.pixels);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'the equipped blade follows the release and the real fusion seats it on the other hand',
    (tester) async {
      final run =
          LiteRun(
              seed: 251,
              hero: LiteHero.evasore,
              weapon: LiteWeapon.spadaScudo,
              biome: LiteBiome.campo,
            )
            ..restHub = true
            ..stageClear = true
            ..obser = 2000;
      run.ownedWeapons.add(_blade);
      expect(run.equipFromForge(_blade), isTrue);
      run
        ..restHub = false
        ..stageClear = false
        ..position = const Point(16, 11)
        ..enemies.clear()
        ..fauna.clear()
        ..obstacles.clear();
      tester.view.physicalSize = const Size(960, 540);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      final repaint = ValueNotifier<int>(0);
      addTearDown(repaint.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: key,
            child: ValueListenableBuilder<int>(
              valueListenable: repaint,
              builder: (_, frame, _) =>
                  OculumLiteArena(run: run, animationLead: frame * .00001),
            ),
          ),
        ),
      );
      await _assets(tester, find.byType(OculumLiteArena));
      final idle = await _capture(tester, key, 'primaria-riposo');
      expect(run.attack(_target), isTrue);
      run.step(.07);
      repaint.value++;
      await tester.pump();
      final strike = await _capture(tester, key, 'primaria-attacco');
      expect(strike.bladePixels, greaterThan(15));
      expect((strike.bladeCenter - idle.bladeCenter).distance, greaterThan(5));
      expect(run.dash(_target), isTrue);
      run.step(.07);
      repaint.value++;
      await tester.pump();
      final dash = await _capture(tester, key, 'primaria-scatto');
      expect(dash.bladePixels, greaterThan(15));
      for (var tick = 0; tick < 40; tick++) {
        run.step(.01);
      }
      run
        ..position = const Point(16, 11)
        ..restHub = true
        ..stageClear = true;
      expect(run.fuseWeapons(LiteWeapon.spadaScudo, _blade), isTrue);
      expect(run.weapon, LiteWeapon.spadaScudo);
      expect(run.fusedWeapon(), _blade);
      run
        ..restHub = false
        ..stageClear = false;
      repaint.value++;
      await tester.pump();
      final offhand = await _capture(tester, key, 'fusione-secondaria-riposo');
      expect(offhand.bladePixels, greaterThan(15));
      expect(offhand.bladeCenter.dx, lessThan(idle.bladeCenter.dx - 8));
      expect(run.attack(_target), isTrue);
      run.step(.07);
      repaint.value++;
      await tester.pump();
      final fusedStrike = await _capture(
        tester,
        key,
        'fusione-secondaria-attacco',
      );
      expect(fusedStrike.bladePixels, greaterThan(15));
      run.setBlocking(true);
      expect(run.blocking, isTrue);
      repaint.value++;
      await tester.pump();
      final shield = await _capture(tester, key, 'fusione-secondaria-parata');
      expect(shield.bladePixels, lessThan(fusedStrike.bladePixels));
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _assets(WidgetTester tester, Finder finder) async {
  final context = tester.element(finder);
  await tester.runAsync(() async {
    for (final art in [
      OculumLiteArena.stareyesArt,
      OculumLiteArena.evasorFrames,
      OculumLiteArena.ashleyFrames,
      OculumLiteArena.faunaArt,
      OculumLiteArena.weaponArt(LiteWeapon.spadaScudo)!,
    ]) {
      await precacheImage(art, context);
    }
  });
  await tester.pumpAndSettle();
}

typedef _Sample = ({Uint8List pixels, int bladePixels, Offset bladeCenter});

Future<_Sample> _capture(
  WidgetTester tester,
  GlobalKey key,
  String name,
) async {
  var pixels = Uint8List(0);
  var bladePixels = 0;
  var bladeCenter = Offset.zero;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final data = (await image.toByteData())!;
    pixels = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    final center = image.width ~/ 2;
    for (var y = 0; y < image.height - 44; y++) {
      for (
        var x = max(0, center - 140);
        x < min(image.width, center + 140);
        x++
      ) {
        final index = (y * image.width + x) * 4;
        final r = pixels[index], g = pixels[index + 1], b = pixels[index + 2];
        if (b >= 90 && b - r > 13 && r - g >= 5 && b - g > 25) {
          bladePixels++;
          bladeCenter += Offset(x.toDouble(), y.toDouble());
        }
      }
    }
    if (bladePixels > 0) bladeCenter /= bladePixels.toDouble();
    final directory = Platform.environment['OCULUM_STAREYES_CAPTURE'];
    if (directory != null) {
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await File('$directory/$name.png').writeAsBytes(png.buffer.asUint8List());
    }
    image.dispose();
  });
  return (pixels: pixels, bladePixels: bladePixels, bladeCenter: bladeCenter);
}
