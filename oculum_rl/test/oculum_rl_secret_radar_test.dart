import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';
import 'package:oculum_rl/widgets/oculum_lite_floor_map.dart';

const _radar = LiteRestItem.radarSegreto;
const _signal = Color(0xff100d16);

LiteRun _scene(int seed, {bool suspended = true, int players = 1}) => LiteRun(
  seed: seed,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.arco,
  explorationRoutes: suspended,
  suspendedRoutes: suspended,
  playerCount: players,
);

LiteRun _hidden({int players = 1}) {
  for (var seed = 1; seed <= 256; seed++) {
    final world = _scene(seed, players: players);
    if (world.hiddenTreasureRoute != LiteHiddenTreasureRoute.loggia ||
        world.hiddenTreasureRare) {
      continue;
    }
    return world;
  }
  throw StateError('No matching hidden chamber');
}

LiteRun _clone(LiteRun world, {bool wire = false}) => LiteRun.fromJson(
  jsonDecode(jsonEncode(world.toJson(includeEffects: wire)))
      as Map<String, dynamic>,
);

void _buyAtRest(LiteRun world) {
  final oldStage = world.stage;
  final oldRest = world.restHub;
  final oldPosition = world.position;
  final oldSupply = world.obser;
  world
    ..restHub = true
    ..position = world.restStationPoint(LiteRestStation.merchant)
    ..obser = 200;
  expect(world.buyRestItem(_radar), isTrue);
  expect(world.obser, 0);
  world
    ..stage = oldStage
    ..restHub = oldRest
    ..position = oldPosition
    ..obser = oldSupply;
}

Rect _bounds(LiteFloorPlatform room) =>
    Rect.fromLTRB(room.left, room.top, room.right, room.bottom);
Point<double> _center(LiteFloorPlatform room) {
  final center = _bounds(room).center;
  return Point(center.dx, center.dy);
}

class _RadarCanvas extends TestRecordingCanvas {
  final fills = <Rect>[];

  @override
  Float64List getTransform() => Matrix4.identity().storage;

  @override
  void drawRect(Rect rect, Paint paint) {
    if (paint.color.toARGB32() == _signal.toARGB32() &&
        paint.style == PaintingStyle.fill) {
      fills.add(rect);
    }
  }
}

void main() {
  test('regular merchant and Ristoro charge exactly 200 once per run', () {
    final classic = _scene(251, suspended: false)
      ..obser = 199
      ..shopOpen = true
      ..stageClear = true;
    classic.position = classic.shopPosition;
    expect(classic.buyRestItem(_radar), isFalse);
    expect(classic.obser, 199);
    classic.obser = 399;
    expect(classic.restPrice(_radar), 200);
    expect(classic.buyRestItem(_radar), isTrue);
    expect(classic.obser, 199);
    classic.obser = 400;
    expect(classic.buyRestItem(_radar), isFalse);
    expect(classic.obser, 400);
    expect(_clone(classic).supply.hasSecretRadar, isTrue);
    expect(classic.supply.receipts, isNot(contains(_radar)));
    expect(_scene(251, suspended: false).supply.hasSecretRadar, isFalse);

    final rest = _scene(251)
      ..stage = 5
      ..stageClear = true
      ..obser = 200;
    rest.position = rest.portalPosition;
    expect(rest.enterRestHub(), isTrue);
    rest.position = rest.restStationPoint(LiteRestStation.merchant);
    final beforePurchase = rest.obser;
    expect(rest.buyRestItem(_radar), isTrue);
    expect(rest.obser, beforePurchase - 200);
    expect(rest.secretRadarChamber(), isNull);
    rest.position = rest.portalPosition;
    expect(rest.advance(), isTrue);
    expect(rest.supply.hasSecretRadar, isTrue);
  });

  test('the footprint is exact and discovery waits until entering', () {
    final world = _hidden();
    final route = world.hiddenTreasureRoute!;
    final beforeAchievements = Set<String>.of(world.achievements);
    final beforeMapped = world.mappedSectors;
    final beforeChests = world.floorChests.length;
    expect(world.secretRadarChamber(), isNull);
    _buyAtRest(world);
    expect(world.secretRadarChamber(), same(route.chamber));
    expect(world.achievements, beforeAchievements);
    expect(world.mappedSectors, beforeMapped);
    expect(world.floorChests.length, beforeChests);
    expect(world.visibleSuspendedPlatforms, isNot(contains(route.chamber)));
    expect(world.visibleSuspendedPlatforms.any(route.bridge.contains), isFalse);
    world.markMapPoint(_center(route.chamber));
    expect(world.mapWaypoint, isNull);
    final middleX = _center(route.chamber).x;
    world.position = Point(middleX, route.chamber.bottom + 5.99);
    expect(world.secretRadarChamber(nearby: true), same(route.chamber));
    world.position = Point(middleX, route.chamber.bottom + 6.01);
    expect(world.secretRadarChamber(nearby: true), isNull);
    final restored = _clone(world, wire: true);
    expect(restored.secretRadarChamber(), same(route.chamber));
    restored.position = _center(route.chamber);
    restored.step(.025);
    expect(restored.secretRoomRevealed, isTrue);
    expect(restored.secretRadarChamber(), isNull);
    expect(restored.visibleSuspendedPlatforms, contains(route.chamber));
  });

  test('only actual gated legacy rooms offer a footprint', () {
    final world = List.generate(
      64,
      (index) => _scene(index + 1, suspended: false),
    ).firstWhere((world) => world.obstacles.any((wall) => wall.secretGate));
    expect(world.hiddenTreasureRoute, isNull);
    _buyAtRest(world);
    final gate = world.obstacles.singleWhere((wall) => wall.secretGate);
    final room = world.secretRadarChamber()!;
    expect(room.left, gate.left);
    expect(room.right, gate.left + gate.width);
    expect(room.bottom, gate.top);
    world.obstacles.remove(gate);
    expect(world.secretRadarChamber(), isNull);
  });

  test('authority grants the Radar to the guest who pays once', () {
    final world = _hidden(players: 2)..restHub = true;
    expect(
      world.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.arco,
      ),
      isTrue,
    );
    world.obser = 800;
    final guest = world.coopFighters.single..obser = 600;
    guest.position = world.restStationPoint(LiteRestStation.merchant);
    final host = OculumLiteCoop(
      runId: 'radar',
      localAccount: 'master',
      send: (_) async => true,
      authority: world,
      epoch: 5,
    );
    addTearDown(host.dispose);
    void submit(String account, int sequence) {
      host.receive(
        {
          'runId': host.runId,
          'epoch': 5,
          'kind': 'playInput',
          'stage': world.stage,
          'arena': world.inputArena,
          'input': sequence,
          'move': [0, 0],
          'aim': [10, 10],
          'restAction': {'kind': 'buy', 'item': _radar.name, 'id': sequence},
        },
        account: account,
        sessionId: 'reader',
        verifiedMaster: false,
      );
    }

    submit('blocked-user', 1);
    expect(guest.obser, 600);
    submit('guest', 1);
    submit('guest', 1);
    submit('guest', 2);
    expect(guest.obser, 400);
    expect(world.obser, 800);
    world.restHub = false;
    expect(world.secretRadarChamber(), isNull);
    expect(world.secretRadarChamber(fighter: guest), isNotNull);
    final restored = _clone(world, wire: true);
    expect(restored.secretRadarChamber(), isNull);
    expect(
      restored.secretRadarChamber(fighter: restored.coopFighters.single),
      isNotNull,
    );
  });

  testWidgets('minimap and nearby arena paint only the buyer chamber', (
    tester,
  ) async {
    final world = _hidden(players: 2);
    final route = world.hiddenTreasureRoute!;
    expect(
      world.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.arco,
      ),
      isTrue,
    );
    _buyAtRest(world);
    expect(world.secretRadarChamber(), same(route.chamber));
    Future<List<Rect>> painted(Widget widget, Size size) async {
      await tester.pumpWidget(MaterialApp(home: Align(child: widget)));
      final canvas = _RadarCanvas();
      final painter = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((paint) => paint.painter)
          .whereType<CustomPainter>()
          .firstWhere(
            (paint) =>
                paint.runtimeType.toString().startsWith('_FloorMapPaint') ||
                paint.runtimeType.toString().startsWith('_ArenaPaint'),
          );
      painter.paint(canvas, size);
      return canvas.fills;
    }

    const mini = Size(128, 82);
    final expectedMini = Rect.fromLTRB(
      route.chamber.left * (mini.width / world.width),
      route.chamber.top * (mini.height / world.height),
      route.chamber.right * (mini.width / world.width),
      route.chamber.bottom * (mini.height / world.height),
    );
    expect(await painted(OculumLiteFloorMap(run: world), mini), [expectedMini]);
    expect(
      await painted(
        OculumLiteFloorMap(run: world, followedAccount: 'guest'),
        mini,
      ),
      isEmpty,
    );
    expect(
      await painted(
        OculumLiteFloorMap(run: world, showSecretRadar: false),
        mini,
      ),
      isEmpty,
    );
    final near = Point(_center(route.chamber).x, route.chamber.bottom + 4);
    world.position = near;
    world.coopFighters.single.position = near;
    const arena = Size(800, 600);
    expect(
      await painted(OculumLiteArena(run: world, wholeArena: true), arena),
      [_bounds(route.chamber)],
    );
    expect(
      await painted(
        OculumLiteArena(run: world, wholeArena: true, focusAccount: 'guest'),
        arena,
      ),
      isEmpty,
    );
    expect(
      await painted(
        OculumLiteArena(run: world, wholeArena: true, showSecretRadar: false),
        arena,
      ),
      isEmpty,
    );
  });
}
