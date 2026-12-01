import 'dart:math';

enum LiteGamepadAction {
  attack,
  block,
  dash,
  talent,
  interact,
  open,
  weaponTechnique,
  art,
  potion,
  characterAbility,
  scrollOne,
  scrollTwo,
  scrollThree,
  scrollFour,
  pauseMenu,
}

/// A successful XInput read. Indices are OS user slots, not USB serial numbers.
class LiteRawGamepad {
  const LiteRawGamepad({
    required this.playerIndex,
    this.packet = 0,
    this.buttons = 0,
    this.leftTrigger = 0,
    this.rightTrigger = 0,
    this.leftX = 0,
    this.leftY = 0,
    this.rightX = 0,
    this.rightY = 0,
  });

  final int playerIndex, packet, buttons, leftTrigger, rightTrigger;
  final int leftX, leftY, rightX, rightY;

  static LiteRawGamepad? decode(Object? raw) {
    if (raw case [
      final int index,
      final int packet,
      final int buttons,
      final int left,
      final int right,
      final int lx,
      final int ly,
      final int rx,
      final int ry,
    ]) {
      final valid =
          index >= 0 &&
          index < 4 &&
          packet >= 0 &&
          packet <= 0xffffffff &&
          buttons >= 0 &&
          buttons <= 0xffff &&
          left >= 0 &&
          left <= 255 &&
          right >= 0 &&
          right <= 255 &&
          lx >= -32768 &&
          lx <= 32767 &&
          ly >= -32768 &&
          ly <= 32767 &&
          rx >= -32768 &&
          rx <= 32767 &&
          ry >= -32768 &&
          ry <= 32767;
      if (!valid) return null;
      return LiteRawGamepad(
        playerIndex: index,
        packet: packet,
        buttons: buttons,
        leftTrigger: left,
        rightTrigger: right,
        leftX: lx,
        leftY: ly,
        rightX: rx,
        rightY: ry,
      );
    }
    return null;
  }
}

abstract interface class LiteGamepadBackend {
  Future<Iterable<LiteRawGamepad>> read();
}

class LiteGamepadFrame {
  LiteGamepadFrame._({
    required this.playerIndex,
    required this.connected,
    this.packet,
    this.move = const Point(0, 0),
    this.aim = const Point(0, 0),
    this.leftTrigger = 0,
    this.rightTrigger = 0,
    Set<LiteGamepadAction> held = const {},
    Set<LiteGamepadAction> pressed = const {},
    Set<LiteGamepadAction> released = const {},
  }) : held = Set.unmodifiable(held),
       pressed = Set.unmodifiable(pressed),
       released = Set.unmodifiable(released);

  final int playerIndex;
  final bool connected;
  final int? packet;
  final Point<double> move, aim;
  final double leftTrigger, rightTrigger;
  final Set<LiteGamepadAction> held, pressed, released;

  bool get attackHeld => held.contains(LiteGamepadAction.attack);
  bool get blockHeld => held.contains(LiteGamepadAction.block);
}

/// Sample with the active surface's ticker, once per frame. Use
/// [LiteGamepadFrame.held] for attack/block and [LiteGamepadFrame.pressed] for
/// one-shot actions. Call [releaseAll] when the surface stops polling.
class LiteGamepadDriver {
  LiteGamepadDriver(this.backend);

  static const leftDeadzone = 7849 / 32767;
  static const rightDeadzone = 8689 / 32767;
  static const triggerPress = .30;
  static const triggerRelease = .23;

  static const _buttons = <int, LiteGamepadAction>{
    0x0001: LiteGamepadAction.scrollOne,
    0x0008: LiteGamepadAction.scrollTwo,
    0x0002: LiteGamepadAction.scrollThree,
    0x0004: LiteGamepadAction.scrollFour,
    0x0010: LiteGamepadAction.pauseMenu,
    0x0040: LiteGamepadAction.potion,
    0x0080: LiteGamepadAction.characterAbility,
    0x0100: LiteGamepadAction.dash,
    0x0200: LiteGamepadAction.talent,
    0x1000: LiteGamepadAction.interact,
    0x2000: LiteGamepadAction.art,
    0x4000: LiteGamepadAction.weaponTechnique,
    0x8000: LiteGamepadAction.open,
  };

  final LiteGamepadBackend backend;
  final _previous = <int, LiteGamepadFrame>{};
  bool _polling = false;
  int _inputGeneration = 0;

  /// A pending request and a newly reset source cannot both dispatch a frame.
  Future<List<LiteGamepadFrame>> poll() async {
    if (_polling) return const [];
    _polling = true;
    final generation = _inputGeneration;
    try {
      final readings = await backend.read();
      if (generation != _inputGeneration) return const [];
      final byIndex = <int, LiteRawGamepad>{};
      for (final reading in readings) {
        if (reading.playerIndex >= 0 && reading.playerIndex < 4) {
          byIndex.putIfAbsent(reading.playerIndex, () => reading);
        }
      }
      final frames = <LiteGamepadFrame>[];
      for (var index = 0; index < 4; index++) {
        final reading = byIndex[index];
        final previous = _previous[index];
        if (reading != null) {
          final frame = _connected(reading, previous);
          _previous[index] = frame;
          frames.add(frame);
        } else if (previous != null) {
          _previous.remove(index);
          frames.add(_released(previous));
        }
      }
      return frames;
    } finally {
      _polling = false;
    }
  }

  List<LiteGamepadFrame> releaseAll() {
    _inputGeneration++;
    final released = _previous.values.map(_released).toList()
      ..sort((a, b) => a.playerIndex.compareTo(b.playerIndex));
    _previous.clear();
    return released;
  }

  LiteGamepadFrame _connected(LiteRawGamepad raw, LiteGamepadFrame? previous) {
    final lt = raw.leftTrigger / 255;
    final rt = raw.rightTrigger / 255;
    final held = <LiteGamepadAction>{
      for (final mapped in _buttons.entries)
        if (raw.buttons & mapped.key != 0) mapped.value,
      if (lt >= (previous?.blockHeld == true ? triggerRelease : triggerPress))
        LiteGamepadAction.block,
      if (rt >= (previous?.attackHeld == true ? triggerRelease : triggerPress))
        LiteGamepadAction.attack,
    };
    // Held input is visible on first read without treating a held Start or face
    // button as a fresh action when a controller reconnects or focus comes back.
    final before = previous?.held ?? held;
    return LiteGamepadFrame._(
      playerIndex: raw.playerIndex,
      connected: true,
      packet: raw.packet,
      move: _stick(raw.leftX, raw.leftY, leftDeadzone),
      aim: _stick(raw.rightX, raw.rightY, rightDeadzone),
      leftTrigger: lt,
      rightTrigger: rt,
      held: held,
      pressed: held.difference(before),
      released: before.difference(held),
    );
  }

  LiteGamepadFrame _released(LiteGamepadFrame previous) => LiteGamepadFrame._(
    playerIndex: previous.playerIndex,
    connected: false,
    released: previous.held,
  );
}

Point<double> _stick(int x, int y, double deadzone) {
  final direction = Point(_normalizeAxis(x), -_normalizeAxis(y));
  final radius = direction.magnitude;
  if (radius <= deadzone) return const Point(0, 0);
  final strength = (min(1.0, radius) - deadzone) / (1 - deadzone);
  return direction * (strength / radius);
}

double _normalizeAxis(int axis) => axis / (axis < 0 ? 32768 : 32767);
