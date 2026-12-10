import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

void main() {
  testWidgets(
    'each bitmap weapon has a distinct asset shared with its ground icon',
    (tester) async {
      final files = <String>{};
      for (final weapon in LiteWeapon.values) {
        final display = OculumLiteArena.weaponDisplayArt(weapon);
        final loot = LiteLoot(
          const Point(0, 0),
          LiteLootKind.weapon,
          1,
          weapon: weapon,
        );
        expect(OculumLiteArena.dropIcon(loot), display, reason: weapon.name);
        if (weapon == LiteWeapon.armamentoNaturale) {
          expect(display, isNull, reason: weapon.name);
          continue;
        }
        expect(display, isNotNull, reason: weapon.name);
        expect(files.add(display!.assetName), isTrue, reason: weapon.name);
      }
      await tester.runAsync(() => _decode(files));
    },
  );

  testWidgets(
    'each scroll keeps matching illustrated artwork in the bag and as loot',
    (tester) async {
      final files = <String>{};
      for (final scroll in LiteScroll.values) {
        final run = LiteRun(
          seed: 2,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
        );
        run.scrolls[scroll.index] = 1;
        final item = run
            .inventoryGrid()
            .entries
            .firstWhere((entry) => entry.item.id == 'scroll:${scroll.name}')
            .item;
        expect(item.artwork, scroll.artwork);
        expect(files.add(scroll.artwork), isTrue);
        final loot = LiteLoot(
          const Point(0, 0),
          LiteLootKind.scroll,
          1,
          scroll: scroll,
        );
        expect(OculumLiteArena.dropIcon(loot)?.assetName, item.artwork);
      }
      await tester.runAsync(() => _decode(files));
    },
  );

  testWidgets('the token, lunar fragments, shop and relic textures decode', (
    tester,
  ) async {
    expect(
      OculumLiteArena.restItemArt(LiteRestItem.token),
      OculumLiteArena.revivalTokenArt,
    );
    expect(
      OculumLiteArena.restItemArt(LiteRestItem.radarSegreto),
      OculumLiteArena.radarArt,
    );
    await tester.runAsync(
      () => _decode(
        [
          OculumLiteArena.revivalTokenArt.assetName,
          OculumLiteArena.lunarFragmentsArt.assetName,
          OculumLiteArena.eyeSymbolsArt.assetName,
          OculumLiteArena.dustArt.assetName,
          ...OculumLiteArena.actRelicArts.values.map(
            (image) => image.assetName,
          ),
          ...OculumLiteArena.secretRelicArts.values.map(
            (image) => image.assetName,
          ),
          OculumLiteArena.potionArt.assetName,
          OculumLiteArena.dodgeArt.assetName,
          ...LiteRestItem.values
              .map(OculumLiteArena.restItemArt)
              .map((image) => image.assetName),
          ...LitePowerUp.values
              .map(OculumLiteArena.powerArt)
              .map((image) => image.assetName),
        ].toSet(),
      ),
    );
  });
}

Future<void> _decode(Iterable<String> paths) async {
  for (final path in paths) {
    final bytes = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    );
    try {
      final frame = await codec.getNextFrame();
      expect(frame.image.width, greaterThan(0), reason: path);
      expect(frame.image.height, greaterThan(0), reason: path);
      frame.image.dispose();
    } finally {
      codec.dispose();
    }
  }
}
