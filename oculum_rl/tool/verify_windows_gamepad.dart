// Run with the stand-alone Dart SDK on a source-only checkout.
// ignore_for_file: avoid_relative_lib_imports

import 'dart:async';
import 'dart:io';
import 'dart:math';

import '../lib/game/oculum_lite_gamepad.dart';

class MockGamepads implements LiteGamepadBackend {
  List<LiteRawGamepad> readings = [];
  Completer<List<LiteRawGamepad>>? pending;

  @override
  Future<Iterable<LiteRawGamepad>> read() async =>
      pending == null ? readings : pending!.future;
}

void check(bool value, String evidence) {
  if (!value) throw StateError(evidence);
}

void theNativeFrameDecoderPreservesUnsignedPacketAndSignedAxes() {
  final raw = LiteRawGamepad.decode([
    3,
    0xffffffff,
    0xf310,
    255,
    0,
    -32768,
    32767,
    25,
    -99,
  ]);
  check(
    raw?.playerIndex == 3 && raw?.packet == 0xffffffff,
    'Preserves native identity and unsigned packet',
  );
  check(
    raw?.buttons == 0xf310 && raw?.leftTrigger == 255,
    'Preserves buttons and triggers',
  );
  check(
    raw?.leftX == -32768 && raw?.rightY == -99,
    'Preserves signed controller coordinates',
  );
  for (final broken in [
    [4, 0, 0, 0, 0, 0, 0, 0, 0],
    [0, -1, 0, 0, 0, 0, 0, 0, 0],
    [0, 0, 0, 256, 0, 0, 0, 0, 0],
    [0, 0, 0, 0, 0, 32768, 0, 0, 0],
    [0, 0, 0, 0],
    [0, 'not a packet', 0, 0, 0, 0, 0, 0, 0],
  ]) {
    check(LiteRawGamepad.decode(broken) == null, 'Reject invalid wire row');
  }
}

Future<void> analogSticksUseSeparateRadialDeadzones() async {
  final raw = MockGamepads();
  final driver = LiteGamepadDriver(raw);
  raw.readings = const [
    LiteRawGamepad(playerIndex: 0, leftX: 8100, rightX: 8100),
  ];
  final near = (await driver.poll()).single;
  check(
    near.move.x > 0 &&
        near.move.x < .03 &&
        near.aim == const Point<double>(0, 0),
    'Same input can clear left threshold and stay inside right threshold',
  );
  raw.readings = const [
    LiteRawGamepad(playerIndex: 0, leftX: -32768, leftY: 32767, rightY: -32768),
  ];
  final full = (await driver.poll()).single;
  check(
    (full.move.magnitude - 1).abs() < 1e-8 &&
        full.move.x < 0 &&
        full.move.y < 0,
    'Full diagonal has unit length and normalized y',
  );
  check(
    full.aim == const Point<double>(0, 1),
    'Down aims down in game coordinates',
  );
  raw.readings = const [
    LiteRawGamepad(
      playerIndex: 0,
      leftX: 5500,
      leftY: 5500,
      rightX: 5000,
      rightY: -6000,
    ),
  ];
  final centered = (await driver.poll()).single;
  check(
    centered.move == const Point<double>(0, 0) &&
        centered.aim == const Point<double>(0, 0),
    'Small diagonal drifts stay neutral',
  );
}

Future<void> triggersHaveHysteresisAndDoNotRepeatEdges() async {
  final raw = MockGamepads();
  final driver = LiteGamepadDriver(raw);
  Future<LiteGamepadFrame> send(int left, int right) async {
    raw.readings = [
      LiteRawGamepad(playerIndex: 1, leftTrigger: left, rightTrigger: right),
    ];
    return (await driver.poll()).single;
  }

  check(
    !(await send(76, 64)).attackHeld,
    'Triggers below press threshold are neutral',
  );
  final pressed = await send(77, 95);
  check(
    pressed.attackHeld &&
        pressed.blockHeld &&
        pressed.pressed.containsAll({
          LiteGamepadAction.attack,
          LiteGamepadAction.block,
        }),
    'LT and RT cross on separate input buttons',
  );
  final steady = await send(66, 65);
  check(
    steady.attackHeld &&
        steady.blockHeld &&
        steady.pressed.isEmpty &&
        steady.released.isEmpty,
    'Hold survives hysteresis without repeat',
  );
  final release = await send(66, 58);
  check(
    !release.attackHeld &&
        release.blockHeld &&
        release.released.length == 1 &&
        release.released.contains(LiteGamepadAction.attack),
    'Released RT does not release LT',
  );
  final analog = await send(255, 50);
  check(
    analog.leftTrigger == 1 && (analog.rightTrigger - 50 / 255).abs() < 1e-9,
    'Original analog intensity available',
  );
}

Future<void> mapsButtonsAndOnlyDispatchesNewPresses() async {
  final raw = MockGamepads();
  final driver = LiteGamepadDriver(raw);
  const mappings = {
    0x0100: LiteGamepadAction.dash,
    0x0200: LiteGamepadAction.talent,
    0x1000: LiteGamepadAction.interact,
    0x8000: LiteGamepadAction.open,
    0x4000: LiteGamepadAction.weaponTechnique,
    0x2000: LiteGamepadAction.art,
    0x0001: LiteGamepadAction.scrollOne,
    0x0008: LiteGamepadAction.scrollTwo,
    0x0002: LiteGamepadAction.scrollThree,
    0x0004: LiteGamepadAction.scrollFour,
    0x0010: LiteGamepadAction.pauseMenu,
  };
  raw.readings = const [LiteRawGamepad(playerIndex: 0)];
  await driver.poll();
  for (final mapping in mappings.entries) {
    raw.readings = [LiteRawGamepad(playerIndex: 0, buttons: mapping.key)];
    check(
      (await driver.poll()).single.pressed.single == mapping.value,
      'Mapped ${mapping.value} edge',
    );
    check(
      (await driver.poll()).single.pressed.isEmpty,
      'Held button does not repeat',
    );
    raw.readings = const [LiteRawGamepad(playerIndex: 0)];
    check(
      (await driver.poll()).single.released.single == mapping.value,
      'Mapped ${mapping.value} release',
    );
  }
}

Future<void> disconnectsWithoutRenumberingOrLeavingInputStuck() async {
  final raw = MockGamepads();
  final driver = LiteGamepadDriver(raw);
  const index0 = LiteRawGamepad(
    playerIndex: 0,
    buttons: 0x0010,
    rightTrigger: 255,
    leftX: 24000,
  );
  const index3 = LiteRawGamepad(
    playerIndex: 3,
    buttons: 0x1000,
    leftTrigger: 255,
  );
  raw.readings = [index3, index0];
  final connected = await driver.poll();
  check(
    connected.map((frame) => frame.playerIndex).join(',') == '0,3',
    'Native slots are not compacted',
  );
  check(
    connected.first.attackHeld && connected.first.pressed.isEmpty,
    'Initial held action is visible without inventing a Start edge',
  );
  raw.readings = [index3];
  final separated = await driver.poll();
  final disconnected = separated.first;
  check(
    !disconnected.connected &&
        disconnected.playerIndex == 0 &&
        disconnected.move == const Point<double>(0, 0) &&
        !disconnected.attackHeld,
    'A missing controller emits a neutral frame for its own slot',
  );
  check(
    disconnected.released.containsAll({
      LiteGamepadAction.attack,
      LiteGamepadAction.pauseMenu,
    }),
    'Missing controller explicitly releases live commands',
  );
  check(
    separated.last.playerIndex == 3 && separated.last.blockHeld,
    'Remaining controller keeps its held inputs and slot',
  );
  check(
    (await driver.poll()).single.playerIndex == 3,
    'Disconnect releases exactly once',
  );
  raw.readings = [index0, index3];
  check(
    (await driver.poll()).first.pressed.isEmpty,
    'Reconnect does not trigger a held Start button',
  );
}

Future<void> lossOfFocusDropsAResultAlreadyInFlight() async {
  final raw = MockGamepads();
  final driver = LiteGamepadDriver(raw);
  raw.readings = const [LiteRawGamepad(playerIndex: 2, leftTrigger: 255)];
  await driver.poll();
  raw.pending = Completer();
  final promise = driver.poll();
  check(
    (await driver.poll()).isEmpty,
    'Concurrent polling does not dispatch a second sample',
  );
  final neutral = driver.releaseAll();
  check(
    neutral.single.released.contains(LiteGamepadAction.block),
    'Focus loss clears held inputs synchronously',
  );
  raw.pending!.complete(const [
    LiteRawGamepad(playerIndex: 2, buttons: 0x1000),
  ]);
  check((await promise).isEmpty, 'A result from before focus loss is ignored');
  raw.pending = null;
  check(
    (await driver.poll()).single.pressed.isEmpty,
    'Polling resumes with fresh edge tracking',
  );
}

Future<void> main() async {
  final checks = <String, FutureOr<void> Function()>{
    'Decodifica frame nativo e convalida intervalli':
        theNativeFrameDecoderPreservesUnsignedPacketAndSignedAxes,
    'Deadzone separate e vettori analogici':
        analogSticksUseSeparateRadialDeadzones,
    'Trigger analogici, isteresi e rilascio':
        triggersHaveHysteresisAndDoNotRepeatEdges,
    'Pulsanti, D-pad e pressioni singole':
        mapsButtonsAndOnlyDispatchesNewPresses,
    'Disconnessione, rientro e indici stabili':
        disconnectsWithoutRenumberingOrLeavingInputStuck,
    'Perdita di focus con lettura in corso':
        lossOfFocusDropsAResultAlreadyInFlight,
  };
  for (final entry in checks.entries) {
    await entry.value();
    stdout.writeln('PASS ${entry.key}');
  }
}
