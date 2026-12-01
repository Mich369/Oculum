import 'dart:js_interop';

import 'package:oculum_rl/game/oculum_lite_gamepad.dart';
import 'package:oculum_rl/services/oculum_lite_platform_gamepad.dart';

@JS('oculumGamepadTestPhase')
external void _phase(int index);

@JS('oculumGamepadTestDone')
external void _done();

void check(bool valid, String message) {
  if (!valid) throw StateError(message);
}

Future<void> main() async {
  final driver = LiteGamepadDriver(const LitePlatformGamepadBackend());
  _phase(0);
  final first = (await driver.poll()).single;
  check(
    first.playerIndex == 3 && first.attackHeld && first.move.y > 0,
    'Navigator Gamepad index and values must reach the driver',
  );
  for (final (before, unavailable) in [(0, 1), (0, 2), (0, 3)]) {
    _phase(before);
    check((await driver.poll()).single.connected, 'Expected visible gamepad');
    _phase(unavailable);
    final disconnected = (await driver.poll()).single;
    check(
      !disconnected.connected &&
          disconnected.playerIndex == 3 &&
          disconnected.released.contains(LiteGamepadAction.attack),
      'Background, hidden, and policy-blocked documents release controls',
    );
    check((await driver.poll()).isEmpty, 'Release only once');
  }
  _phase(4);
  check((await driver.poll()).isEmpty, 'An unsupported API yields no input');
  _phase(0);
  final restored = (await driver.poll()).single;
  check(restored.pressed.isEmpty, 'Regaining focus seeds held state');
  _done();
}
