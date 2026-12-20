// Explicit opt-in for source-only checkouts. Never auto-discovered by
// "flutter test". This harness cannot validate artwork or map asset decoding.
// See OCULUM_VTT_PROGRESS.md for the required asset-test exclusion.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import '../oculum_vtt_controls_test.dart' as controls;
import '../oculum_vtt_core_test.dart' as core;
import '../oculum_vtt_hex_drop_test.dart' as hex;
import '../oculum_vtt_privacy_test.dart' as privacy;
import '../oculum_vtt_target_actions_test.dart' as targets;
import '../oculum_vtt_token_size_test.dart' as sizes;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final placeholder = ByteData.sublistView(
    img.encodePng(img.Image(width: 32, height: 32)),
  );
  final manifest = const StandardMessageCodec().encodeMessage(
    <String, Object>{},
  );
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', (ByteData? message) async {
          if (message == null) return null;
          final name = utf8.decode(
            message.buffer.asUint8List(
              message.offsetInBytes,
              message.lengthInBytes,
            ),
          );
          if (name == 'AssetManifest.bin') return manifest;
          if (name.startsWith('assets/') &&
              const ['.png', '.webp', '.jpg'].any(name.endsWith)) {
            return placeholder;
          }
          return null;
        });
  });
  group('Controls', controls.main);
  group('Sizes', sizes.main);
  group('Targets', targets.main);
  group('Hex', hex.main);
  group('Privacy', privacy.main);
  group('Core', core.main);
}
