import '../game/oculum_lite_gamepad.dart';

typedef LiteBrowserGamepadButton = ({bool pressed, double value});
typedef LiteBrowserGamepadSample = ({
  int index,
  bool connected,
  String mapping,
  double timestamp,
  List<double> axes,
  List<LiteBrowserGamepadButton> buttons,
});

/// Adapts the browser's standard layout to the shared Windows raw contract.
/// The driver owns deadzones, trigger hysteresis and connection edges.
class LiteBrowserGamepadBackend implements LiteGamepadBackend {
  const LiteBrowserGamepadBackend(this.poll);

  final Iterable<LiteBrowserGamepadSample> Function() poll;

  // Standard Gamepad index -> XInput button mask used by the shared driver.
  static const _buttons = <int, int>{
    0: 0x1000, // A / south
    1: 0x2000, // B / east
    2: 0x4000, // X / west
    3: 0x8000, // Y / north
    4: 0x0100, // Left shoulder
    5: 0x0200, // Right shoulder
    9: 0x0010, // Start
    10: 0x0040, // Left stick button
    11: 0x0080, // Right stick button
    12: 0x0001, // D-pad up
    13: 0x0002, // D-pad down
    14: 0x0004, // D-pad left
    15: 0x0008, // D-pad right
  };

  @override
  Future<Iterable<LiteRawGamepad>> read() async => [
    for (final sample in poll())
      if (sample.connected &&
          sample.index >= 0 &&
          sample.index < 4 &&
          sample.mapping == 'standard' &&
          sample.axes.length >= 4 &&
          sample.buttons.length >= 16)
        _convert(sample),
  ];

  static LiteRawGamepad _convert(LiteBrowserGamepadSample pad) {
    var buttons = 0;
    for (final entry in _buttons.entries) {
      if (pad.buttons[entry.key].pressed) buttons |= entry.value;
    }
    return LiteRawGamepad(
      playerIndex: pad.index,
      packet: pad.timestamp.isFinite && pad.timestamp > 0
          ? pad.timestamp.floor() % 0x100000000
          : 0,
      buttons: buttons,
      leftTrigger: _trigger(pad.buttons[6].value),
      rightTrigger: _trigger(pad.buttons[7].value),
      leftX: _axis(pad.axes[0]),
      leftY: _axis(-pad.axes[1]),
      rightX: _axis(pad.axes[2]),
      rightY: _axis(-pad.axes[3]),
    );
  }

  static int _axis(double value) => value.isFinite
      ? (value.clamp(-1.0, 1.0) * (value < 0 ? 32768 : 32767)).round()
      : 0;

  static int _trigger(double value) =>
      value.isFinite ? (value.clamp(0, 1) * 255).round() : 0;
}
