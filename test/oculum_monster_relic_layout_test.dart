import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:oculum/catalog/monsters/monster_book.dart';
import 'package:oculum/widgets/oculum_monster_theme.dart';

class _RelicAssets extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') {
      return const StandardMessageCodec().encodeMessage(<String, Object?>{})!;
    }
    final tile = img.Image(width: 128, height: 128, numChannels: 4);
    img.fill(tile, color: img.ColorRgba8(30, 75, 120, 255));
    return ByteData.sublistView(img.encodePng(tile));
  }
}

void main() {
  for (final dpr in [1.0, 1.5, 2.0, 3.0]) {
    testWidgets('Dedicated monster relics stay visible at DPR $dpr', (
      tester,
    ) async {
      final theme = oculumCreatureRecognitionTheme(
        monsterBookEntryById('pinepine')!,
      );
      expect(theme.relicIllustration, isNotNull);
      final assets = _RelicAssets();
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(390, 844) * dpr;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      var taps = 0;
      for (final side in [32.0, 38.0, 48.0, 52.0, 96.0, 164.0, 240.0]) {
        final banner = side == 38 || side == 52;
        final height = side == 240 ? 280.0 : side;
        await tester.pumpWidget(
          MaterialApp(
            home: DefaultAssetBundle(
              bundle: assets,
              child: Center(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => taps++,
                  child: Container(
                    width: side,
                    height: height,
                    alignment: Alignment.center,
                    decoration: banner
                        ? BoxDecoration(border: Border.all())
                        : null,
                    child: OculumMonsterRelic(theme: theme),
                  ),
                ),
              ),
            ),
          ),
        );
        final finder = find.byType(Image);
        final image = tester.widget<Image>(finder);
        await tester.runAsync(
          () => precacheImage(image.image, tester.element(finder)),
        );
        await tester.pump();
        expect(image.fit, BoxFit.contain);
        expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
        final size = tester.getSize(finder);
        final inside = banner ? side - 2 : side;
        if (side <= 52) {
          expect(size.width, inside, reason: 'Compact slot $side');
        } else if (side == 96) {
          expect(size.width, inInclusiveRange(80, 96));
        } else {
          expect(size.width, closeTo(side - 38.4, .001));
          expect(size.height, closeTo(height - 38.4, .001));
        }
        final before = taps;
        await tester.tapAt(tester.getCenter(finder));
        expect(taps, before + 1);
        expect(tester.takeException(), isNull);
      }
    });
  }
}
