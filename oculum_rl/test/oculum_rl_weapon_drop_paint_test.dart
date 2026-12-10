import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

void main() {
  testWidgets('physical weapons resolve to their own artwork', (tester) async {
    final assets = <String>{};
    await tester.runAsync(() async {
      for (final weapon in LiteWeapon.values) {
        final icon = OculumLiteArena.weaponDisplayArt(weapon);
        if (weapon == LiteWeapon.armamentoNaturale) {
          expect(icon, isNull, reason: weapon.name);
          continue;
        }
        expect(icon, isNotNull, reason: weapon.name);
        expect(assets.add(icon!.assetName), isTrue, reason: weapon.name);
        final bytes = await rootBundle.load(icon.assetName);
        final codec = await ui.instantiateImageCodec(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
          targetWidth: 32,
        );
        try {
          final frame = await codec.getNextFrame();
          try {
            final image = frame.image;
            final pixels = (await image.toByteData())!;
            var hasVisiblePixels = false;
            for (var index = 3; index < pixels.lengthInBytes; index += 4) {
              if (pixels.getUint8(index) > 0) {
                hasVisiblePixels = true;
                break;
              }
            }
            expect(hasVisiblePixels, isTrue, reason: weapon.name);
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
      }
    });
  });

  testWidgets('Hires greatsword icon shows its red guard inset', (
    tester,
  ) async {
    const weapon = LiteWeapon.spadoneHires;
    expect(OculumLiteArena.weaponArt(weapon), isNull);
    final artwork = OculumLiteArena.weaponDisplayArt(weapon)!;
    expect(
      artwork.assetName,
      'assets/oculum/lite/icon-arma-spadoneHires-ink.webp',
    );
    final icon = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: icon,
            child: const OculumLiteWeaponIcon(weapon: weapon, size: 96),
          ),
        ),
      ),
    );
    final context = tester.element(find.byType(OculumLiteWeaponIcon));
    await tester.runAsync(
      () => precacheImage(ResizeImage(artwork, width: 192), context),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    final pixels = await _pixels(tester, icon);
    var redGuardPixels = 0;
    for (var index = 0; index < pixels.length; index += 4) {
      final red = pixels[index];
      if (red > 100 &&
          red > pixels[index + 1] + 45 &&
          red > pixels[index + 2] + 45 &&
          pixels[index + 3] > 230) {
        redGuardPixels++;
      }
    }
    expect(redGuardPixels, greaterThan(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('ground weapons render without a held-weapon rig', (
    tester,
  ) async {
    final run = _scene();
    const droppedWeapons = [
      LiteWeapon.orbita1,
      LiteWeapon.segugio2,
      LiteWeapon.canna3,
      LiteWeapon.piccaVaitern,
      LiteWeapon.pistolaRicognitore,
      LiteWeapon.spadoneHires,
    ];
    for (final weapon in droppedWeapons) {
      run.ownedWeapons.add(weapon);
      expect(run.dropInventoryItem('weapon:${weapon.name}'), isTrue);
    }
    expect(
      run.inventoryDrops.map((drop) => drop.visibleLoot?.weapon),
      droppedWeapons,
    );

    await tester.pumpWidget(MaterialApp(home: OculumLiteArena(run: run)));
    final context = tester.element(find.byType(OculumLiteArena));
    await tester.runAsync(() async {
      for (final weapon in droppedWeapons) {
        final image = OculumLiteArena.weaponArt(weapon);
        if (image != null) await precacheImage(image, context);
      }
    });
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('natural armament has no independent ground depiction', (
    tester,
  ) async {
    final key = GlobalKey();
    final frame = ValueNotifier<int>(0);
    addTearDown(frame.dispose);
    final run = _scene();
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: OculumLiteArena(run: run, view: frame),
        ),
      ),
    );
    final context = tester.element(find.byType(OculumLiteArena));
    await tester.runAsync(() async {
      await precacheImage(OculumLiteArena.groundArt, context);
      await precacheImage(OculumLiteArena.campoGroundTile, context);
      await precacheImage(OculumLiteArena.coverArt, context);
      await precacheImage(OculumLiteArena.evasorFrames, context);
    });
    await tester.pumpAndSettle();
    final before = await _pixels(tester, key);

    run.loot.add(
      LiteLoot(
        run.position + const Point<double>(2, 0),
        LiteLootKind.weapon,
        1,
        weapon: LiteWeapon.armamentoNaturale,
      ),
    );
    frame.value++;
    await tester.pumpAndSettle();
    final after = await _pixels(tester, key);
    expect(after.length, before.length);
    var differences = 0;
    for (var index = 0; index < after.length; index++) {
      if (after[index] != before[index]) differences++;
    }
    expect(
      differences,
      0,
      reason: 'Natural armament must leave the frame unchanged.',
    );
    expect(tester.takeException(), isNull);
  });
}

LiteRun _scene() =>
    LiteRun(
        seed: 251,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.spadaScudo,
        explorationRoutes: false,
      )
      ..obstacles.clear()
      ..enemies.clear()
      ..fauna.clear()
      ..position = const Point(8, 11);

Future<Uint8List> _pixels(
  WidgetTester tester,
  GlobalKey key,
) async => (await tester.runAsync(() async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage();
  try {
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
  } finally {
    image.dispose();
  }
}))!;
