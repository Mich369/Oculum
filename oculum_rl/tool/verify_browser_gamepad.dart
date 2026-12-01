import 'dart:io';

import 'package:oculum_rl/game/oculum_lite_gamepad.dart';
import 'package:oculum_rl/services/oculum_lite_browser_gamepad.dart';

void check(bool valid, String message) {
  if (!valid) throw StateError(message);
}

LiteBrowserGamepadSample sample(
  int index, {
  bool connected = true,
  String mapping = 'standard',
  double timestamp = 42.8,
  List<double> axes = const [0, 0, 0, 0],
  Set<int> pressed = const {},
  double leftTrigger = 0,
  double rightTrigger = 0,
}) => (
  index: index,
  connected: connected,
  mapping: mapping,
  timestamp: timestamp,
  axes: axes,
  buttons: [
    for (var index = 0; index < 16; index++)
      (
        pressed: pressed.contains(index),
        value: switch (index) {
          6 => leftTrigger,
          7 => rightTrigger,
          _ => pressed.contains(index) ? 1.0 : 0.0,
        },
      ),
  ],
);

Future<void> main() async {
  var samples = [
    sample(3),
    sample(1, mapping: ''),
    sample(0, axes: const [0.1, 0, 0, 0]),
    sample(4),
    sample(2, connected: false),
  ];
  final backend = LiteBrowserGamepadBackend(() => samples);
  final driver = LiteGamepadDriver(backend);
  var frames = await driver.poll();
  check(
    frames.length == 2 &&
        frames.first.playerIndex == 0 &&
        frames.last.playerIndex == 3 &&
        frames.first.move.magnitude == 0,
    'Standard pads keep their indices and the driver owns the deadzone',
  );

  samples = [
    sample(0),
    sample(
      3,
      axes: const [-1, 1, 1, -1],
      pressed: const {0, 1, 2, 3, 4, 5, 9, 12, 13, 14, 15},
      leftTrigger: 0.29,
      rightTrigger: 0.31,
    ),
  ];
  final raw = (await backend.read()).last;
  check(
    raw.packet == 42 &&
        raw.leftX == -32768 &&
        raw.leftY == -32768 &&
        raw.rightX == 32767 &&
        raw.rightY == 32767,
    'Browser values must become exact signed XInput endpoints',
  );
  frames = await driver.poll();
  final state = frames.last;
  check(
    state.playerIndex == 3 &&
        state.move.x < 0 &&
        state.move.y > 0 &&
        state.aim.x > 0 &&
        state.aim.y < 0 &&
        state.pressed.length == 12 &&
        state.attackHeld &&
        !state.blockHeld &&
        state.pressed.contains(LiteGamepadAction.pauseMenu) &&
        state.pressed.contains(LiteGamepadAction.weaponTechnique),
    'Axes, all digital buttons, and the analog thresholds match Windows',
  );
  samples = [sample(3, rightTrigger: 0.25)];
  frames = await driver.poll();
  check(
    !frames.first.connected &&
        frames.first.playerIndex == 0 &&
        frames.last.playerIndex == 3 &&
        frames.last.attackHeld,
    'Disconnecting a lower index does not reassign the remaining slots',
  );
  samples = [];
  final released = (await driver.poll()).single;
  check(
    released.playerIndex == 3 &&
        !released.connected &&
        released.released.contains(LiteGamepadAction.attack),
    'Unavailable samples release the old controls once',
  );
  samples = [
    sample(3, axes: const [double.nan, double.infinity, 3, -9], pressed: {9}),
  ];
  final restored = (await driver.poll()).single;
  check(
    restored.pressed.isEmpty &&
        restored.held.contains(LiteGamepadAction.pauseMenu) &&
        restored.move.magnitude == 0 &&
        restored.aim.x > 0 &&
        restored.aim.y < 0,
    'Reappearing with Start held has no action edge and values stay bounded',
  );
  stdout.writeln('PASS 5 browser gamepad adapter scenarios');
}
