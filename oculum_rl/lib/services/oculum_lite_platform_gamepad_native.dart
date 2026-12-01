import '../game/oculum_lite_gamepad.dart';
import 'oculum_lite_windows_gamepad.dart';

Future<Iterable<LiteRawGamepad>> readGamepads() =>
    const LiteWindowsGamepadBackend().read();
