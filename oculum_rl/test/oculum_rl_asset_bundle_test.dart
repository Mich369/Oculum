import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'every literal Dart asset key is included in the Flutter bundle',
    () async {
      final assetLiteral = RegExp(
        r"""['"](assets/[^'"$\r\n]+?\.[a-zA-Z0-9]+)['"]""",
      );
      final keys = {
        for (final file in Directory(
          'lib',
        ).listSync(recursive: true).whereType<File>())
          if (file.path.endsWith('.dart'))
            for (final match in assetLiteral.allMatches(
              file.readAsStringSync(),
            ))
              match.group(1)!,
      };
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final missing = keys.difference(manifest.listAssets().toSet()).toList()
        ..sort();
      expect(keys, isNotEmpty);
      expect(missing, isEmpty);
    },
  );

  test('the Postea card bundles the approved Kingi artwork', () async {
    const key =
        'assets/oculum/theme_stories/webp/kingi_wrong_future_canon_20261119_f_cd1a4468.webp';
    const approvedHash =
        'cd1a44685152467a7f6d03a7f88741005b90211fd8e592f84f554c21243f53b1';
    final data = await rootBundle.load(key);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    expect(sha256.convert(bytes).toString(), approvedHash);

    final codec = await ui.instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    try {
      expect((image.width, image.height), (1672, 941));
    } finally {
      image.dispose();
      codec.dispose();
    }
  });
}
