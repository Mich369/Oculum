import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final atlas in [
    OculumLiteArena.artTutorMotion,
    OculumLiteArena.devilTutorMotion,
    OculumLiteArena.merchantArmorer,
    OculumLiteArena.merchantGoblin,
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
        const side = 320;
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
}
