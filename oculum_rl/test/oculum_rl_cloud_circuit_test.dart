import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

import '../tool/misura-superficie.dart'
    show areaFromEntrance, canReachFromEntrance;

const _chest = LiteThirdAct.cloudCircuitChest;
const _lookout = LiteThirdAct.cloudCircuitLookout;
const _fork = Point<double>(76, 31.5);
const _hall = Point<double>(98.75, 34);
const _path = [
  _fork,
  Point<double>(76, 45.5),
  _lookout,
  Point<double>(76, 48),
  _chest,
  Point<double>(98.75, 48),
  _hall,
];

LiteRun _open({int seed = 251, bool coop = false}) {
  final run = LiteRun(
    seed: seed,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    explorationRoutes: true,
    suspendedRoutes: true,
    compassChambers: true,
    playerCount: coop ? 2 : 1,
  );
  if (coop) {
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
  }
  run
    ..stage = LiteRun.finalStage
    ..victorious = true
    ..achievements.add('campagna-completata');
  expect(run.enterThirdAct(), isTrue);
  while (run.thirdRoom < 9) {
    run
      ..stageClear = true
      ..position = run.portalPosition;
    expect(run.advanceThirdAct(), isTrue);
  }
  expect(run.hasCloudCircuit, isTrue);
  return run;
}

LiteRun _checkpoint(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

LiteRun _previousLayout(LiteRun run) {
  final frame = run.toJson(includeEffects: true)
    ..remove('cloudCircuit')
    ..remove('cloudCircuitGuard');
  final obstacles = frame['obstacles'] as List;
  frame['obstacles'] = [
    for (final (index, wall) in run.obstacles.indexed)
      if (run.floorSectorAt(wall.center) != LiteMapSector.annessoEst)
        obstacles[index],
  ];
  return LiteRun.fromJson(frame);
}

void _walk(LiteRun run, Point<double> to) {
  for (var i = 0; i < 800; i++) {
    final delta = to - run.position;
    if (delta.magnitude < .08) return;
    run.step(1 / 120, move: delta * min(1, .6 / delta.magnitude));
  }
  fail('Cannot walk to $to from ${run.position}');
}

LiteEnemy _guard(LiteRun run) => run.enemies.singleWhere(run.isThirdSideGuard);

void _defeat(LiteRun run, LiteEnemy guard) {
  guard.stunned = 5;
  run.projectiles.add(
    LiteProjectile(
      position: guard.position,
      direction: const Point(1, 0),
      speed: 8,
      remaining: 1,
      damage: 10000,
    ),
  );
  run.step(.01);
  expect(guard.hp, 0);
}

void main() {
  for (final seed in [67, 251, 72241, 41119]) {
    test('seed $seed adds a two-entry circuit without moving the old room', () {
      final run = _open(seed: seed);
      final old = _previousLayout(run);
      expect(old.hasCloudCircuit, isFalse);
      expect(
        old.floorRooms.any((room) => room.sector == LiteMapSector.annessoEst),
        isFalse,
      );
      expect(old.floorSectorAt(_chest), isNull);
      expect(old.suspendedChestSites, run.suspendedChestSites.take(2));
      expect(
        old.floorChests.map((chest) => chest.state),
        run.floorChests.take(2).map((chest) => chest.state),
      );
      expect(old.chamberCenter, run.chamberCenter);
      expect(old.portalPosition, run.portalPosition);
      expect(old.thirdMarket, run.thirdMarket);
      expect((old.width, old.height), (run.width, run.height));
      expect(
        old.enemies.map((enemy) => (enemy.kind, enemy.position)),
        run.enemies.map((enemy) => (enemy.kind, enemy.position)),
      );
      for (final site in [
        _fork,
        _hall,
        run.portalPosition,
        run.thirdMarket!.$2,
      ]) {
        expect(
          canReachFromEntrance(old, site),
          isTrue,
          reason: '$site in the old room',
        );
      }
      for (final site in [_lookout, _chest]) {
        expect(
          canReachFromEntrance(run, site),
          isTrue,
          reason: '$site in the new room',
        );
      }
      // Sampled walkable centres lose edge clearance and fixed cover; the
      // footprint of the platforms themselves is not the useful area.
      expect(areaFromEntrance(run) - areaFromEntrance(old), greaterThan(260));
    });
  }

  testWidgets('the arena repaints the decks but leaves the gap dark', (
    tester,
  ) async {
    final run = _open()..enemies.clear();
    final old = _previousLayout(run);
    const width = 960.0;
    const height = 510.0;
    const isometricY = .79;
    const voidColour = 0x070609ff;
    const gap = Point<double>(83, 44.5);
    const deck = Point<double>(72, 45.5);
    const bridge = Point<double>(76, 37.5);
    final captureDir = Platform.environment['OCULUM_CLOUD_CAPTURE_DIR'];
    final key = GlobalKey();
    final current = ValueNotifier(old);
    addTearDown(current.dispose);
    tester.view.physicalSize = const Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: ValueListenableBuilder<LiteRun>(
            valueListenable: current,
            builder: (_, value, _) =>
                OculumLiteArena(run: value, wholeArena: true),
          ),
        ),
      ),
    );
    final context = tester.element(find.byType(OculumLiteArena));
    await tester.runAsync(
      () => precacheImage(OculumLiteArena.thirdGround, context),
    );
    await tester.pumpAndSettle();

    Future<List<int>> samples([String? capture]) async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await tester.runAsync(() async {
        final image = await boundary.toImage();
        try {
          if (captureDir != null && capture != null) {
            final png = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            await File('$captureDir/$capture.png')
                .writeAsBytes(png.buffer.asUint8List());
          }
          final data = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          final scale = min(
            width / run.width,
            height / (run.height * isometricY),
          );
          int pixel(Point<double> p) {
            final x = (width / 2 + (p.x - run.width / 2) * scale).floor();
            final y = (height / 2 + (p.y - run.height / 2) * scale * isometricY)
                .floor();
            return data.getUint32((y * image.width + x) * 4);
          }

          return [pixel(deck), pixel(bridge), pixel(gap)];
        } finally {
          image.dispose();
        }
      }))!;
    }

    final oldPixels = await samples('passerelle-precedenti');
    expect(oldPixels.take(2), everyElement(voidColour));
    expect((oldPixels.last >> 24) & 0xff, lessThan(20));
    current.value = run;
    await tester.pumpAndSettle();
    final pixels = await samples('anello-dei-piloni');
    expect(pixels.take(2), everyElement(isNot(voidColour)));
    expect(pixels.last, oldPixels.last);
    current.value = old;
    await tester.pumpAndSettle();
    expect(await samples(), oldPixels);
  });

  test(
    'a walking circuit both ways, with discovery and a checkpoint mid-loop',
    () {
      var run = _open()
        ..enemies.clear()
        ..stageClear = true
        ..position = _fork;
      expect(run.hasMapped(LiteMapSector.annessoEst), isFalse);
      for (final site in _path.skip(1).take(2)) {
        _walk(run, site);
      }
      expect(run.hasMapped(LiteMapSector.annessoEst), isTrue);
      expect(
        run.enemies,
        isEmpty,
        reason: 'The lookout does not activate the guard',
      );
      for (final site in _path.skip(3).take(2)) {
        _walk(run, site);
      }
      expect(run.openFloorChest(), isFalse);
      final guard = _guard(run);
      expect(guard.kind, LiteEnemyKind.lapysrieth);
      run = _checkpoint(run);
      expect(_guard(run).id, guard.id);
      expect(run.hasMapped(LiteMapSector.annessoEst), isTrue);
      final before = run.obser;
      _defeat(run, _guard(run));
      expect(run.obser, before, reason: 'No ordinary encounter reward');
      expect(run.openFloorChest(), isTrue);
      expect(run.obser, greaterThan(before));
      run = _checkpoint(run);
      expect(run.openFloorChest(), isFalse);
      for (final site in _path.skip(5)) {
        _walk(run, site);
      }
      for (final site in _path.reversed.skip(1)) {
        _walk(run, site);
      }
      expect(
        run.enemies,
        isEmpty,
        reason: 'No second guard on the return path',
      );
    },
  );

  test(
    'a connected guest wakes one guard; a live guard cannot hold the portal',
    () {
      final run = _open(coop: true);
      final guest = run.coopFighter('guest')!;
      run.suspendCoopControls();
      guest.position = _chest;
      run.step(.01);
      expect(run.enemies.where(run.isThirdSideGuard), isEmpty);
      expect(run.openFloorChest(guest), isFalse);
      expect(
        run.setCoopControls(
          guest.account,
          const Point(0, 0),
          _chest,
          attack: false,
        ),
        isTrue,
      );
      run.step(.01);
      final guard = _guard(run);
      run.enemies.removeWhere((enemy) => enemy != guard);
      run.step(.01);
      expect(run.stageClear, isTrue);
      expect(run.openFloorChest(guest), isFalse);
      run.position = run.portalPosition;
      expect(run.advanceThirdAct(), isTrue);
      expect(run.hasCloudCircuit, isFalse);
      expect(run.toJson(), isNot(contains('cloudCircuitGuard')));
    },
  );

  test('the circuit defender can attack before discovery of the boss room', () {
    final run = _open()
      ..enemies.clear()
      ..stageClear = true
      ..position = const Point(93.8, 44.1);
    expect(run.hasMapped(LiteMapSector.uscita), isFalse);
    run.step(.01);
    final guard = _guard(run);
    for (var i = 0; i < 180 && guard.windup == 0; i++) {
      run.step(1 / 120);
    }
    expect(guard.windup, greaterThan(0));
    expect(guard.attackTarget, run.position);
    expect(run.hasMapped(LiteMapSector.uscita), isFalse);
  });

  test(
    'a missing guard can respawn; its chest does not reuse a mimic reward bit',
    () {
      final original = _open()..position = _chest;
      original.step(.01);
      final missing = _guard(original);
      original.enemies.remove(missing);
      final run = LiteRun.fromJson(
        original.toJson()
          ..['openedFloorChests'] = {original.inputArena: 1 << 2},
      );
      expect(run.openFloorChest(), isFalse);
      run.step(.01);
      expect(_guard(run).id, isNot(missing.id));
      _defeat(run, _guard(run));
      expect(run.openFloorChest(), isTrue);
      expect(
        (run.toJson()['openedFloorChests'] as Map)[run.inputArena],
        (1 << 2) | (1 << 5),
      );
      expect(_checkpoint(run).openFloorChest(), isFalse);
    },
  );
}
