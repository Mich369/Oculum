import '../game/oculum_lite_gamepad.dart';
import 'oculum_lite_platform_gamepad_native.dart'
    if (dart.library.js_interop) 'oculum_lite_platform_gamepad_web.dart'
    as platform;

/// Polls the Windows runner or the browser, depending on the target.
class LitePlatformGamepadBackend implements LiteGamepadBackend {
  const LitePlatformGamepadBackend();

  @override
  Future<Iterable<LiteRawGamepad>> read() => platform.readGamepads();
}
