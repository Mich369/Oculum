import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../game/oculum_lite_gamepad.dart';

class LiteWindowsGamepadBackend implements LiteGamepadBackend {
  const LiteWindowsGamepadBackend({
    this.channel = const MethodChannel('oculum_rl/gamepads'),
  });

  final MethodChannel channel;

  @override
  Future<Iterable<LiteRawGamepad>> read() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.windows) {
      return const [];
    }
    try {
      final raw = await channel.invokeListMethod<Object?>('read');
      return raw?.map(LiteRawGamepad.decode).nonNulls.toList() ?? const [];
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }
}
