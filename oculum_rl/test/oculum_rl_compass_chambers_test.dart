import 'dart:collection';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _run(int seed, {bool compass = true, int players = 1}) => LiteRun(
  seed: seed,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.arco,
  explorationRoutes: true,
  suspendedRoutes: true,
  compassChambers: compass,
  playerCount: players,
);

List<Point<double>> _path(LiteRun run, Point<double> end) {
  const spacing = .6;
  final seen = <Point<int>, Point<int>?>{const Point(0, 0): null};
  final pending = Queue<Point<int>>()..add(const Point(0, 0));
  final start = run.position;
  Point<double> at(Point<int> cell) =>
      start + Point(cell.x * spacing, cell.y * spacing);
  const steps = [Point(1, 0), Point(-1, 0), Point(0, 1), Point(0, -1)];
  const bodySamples = [
    Point<double>(0, 0),
    Point<double>(-.24, 0),
    Point<double>(.24, 0),
    Point<double>(0, -.24),
    Point<double>(0, .24),
  ];
  while (pending.isNotEmpty) {
    final cell = pending.removeFirst();
    final world = at(cell);
    if (world.distanceTo(end) < .8) {
      final path = <Point<double>>[world];
      var from = seen[cell];
      while (from != null) {
        path.add(at(from));
        from = seen[from];
      }
      return path.reversed.toList();
    }
    for (final step in steps) {
      final next = cell + step;
      if (seen.containsKey(next)) continue;
      final point = at(next);
      if (bodySamples.any((sample) => !run.canChamberStrike(point + sample))) {
        continue;
      }
      seen[next] = cell;
      pending.add(next);
    }
  }
  return [];
}

int _direction(Point<double> origin, Point<double> to) {
  final heading = to - origin;
  return ((atan2(heading.x, -heading.y) / (pi / 4)).round() + 8) % 8;
}

void _goToNextFloor(LiteRun run) {
  run
    ..stageClear = true
    ..eliteDefeated = true
    ..position = run.portalPosition;
  expect(run.advance(), isTrue);
}

void main() {
  test(
    'opening rooms offer all eight directions and safe routes to each exit',
    () {
      final reached = <int>{};
      for (final seed in [0, 1, 3, 4, 5, 6, 7, 10]) {
        final run = _run(seed);
        reached.add(_direction(run.position, run.chamberCenter));
        final approach = _path(run, run.chamberCenter);
        final legacy = _run(seed, compass: false);
        final originalLength = _path(legacy, legacy.chamberCenter).length;
        expect(
          approach.length,
          greaterThan(originalLength),
          reason:
              'fight approach must be longer than the old route, seed $seed',
        );
        expect(
          approach.length,
          greaterThan(27),
          reason: 'fight approach, seed $seed',
        );
        expect(run.inExplorationAtrium(run.chamberCenter), isFalse);
        expect(run.canChamberStrike(run.portalPosition), isTrue);
        expect(
          _path(run, run.portalPosition),
          isNotEmpty,
          reason: 'exit, seed $seed',
        );
        expect(run.floorSectorAt(run.chamberCenter), LiteMapSector.uscita);
        final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
        expect(restored.chamberCenter, run.chamberCenter);
        expect(restored.portalPosition, run.portalPosition);
        expect(restored.position, run.position);
        expect(
          restored.enemies.map((enemy) => enemy.position),
          run.enemies.map((enemy) => enemy.position),
        );
      }
      expect(reached, {0, 1, 2, 3, 4, 5, 6, 7});
    },
  );

  test(
    'a player can actually walk to each side, unlock the chamber and advance',
    () {
      for (final seed in [0, 1, 3, 4, 5, 6, 7, 10]) {
        final run = _run(seed)
          ..enemies.clear()
          ..fauna.clear();
        final waypoints = _path(run, run.portalPosition);
        for (final point in waypoints.skip(1)) {
          for (
            var frame = 0;
            frame < 60 && run.position.distanceTo(point) > .14;
            frame++
          ) {
            final delta = point - run.position;
            run.step(1 / 120, move: delta * (1 / delta.magnitude));
          }
          expect(
            run.position.distanceTo(point),
            lessThan(.16),
            reason: 'seed $seed near $point',
          );
        }
        expect(
          run.hasMapped(LiteMapSector.uscita),
          isTrue,
          reason: 'seed $seed',
        );
        final center = run.chamberCenter;
        run
          ..stageClear = true
          ..eliteDefeated = true;
        expect(run.advance(), isTrue, reason: 'seed $seed');
        expect(run.stage, 1);
        expect(run.chamberCenter, isNot(center));
      }
    },
  );

  test('Campo seed 2 and old snapshots keep their original first route', () {
    final run = _run(2);
    final old = _run(2, compass: false);
    for (var floor = 0; floor <= 5; floor++) {
      expect(run.chamberCenter, old.chamberCenter);
      expect(run.portalPosition, old.portalPosition);
      expect(run.toJson().containsKey('explorationMerchantSite'), isFalse);
      expect(
        run.restStationPoint(run.explorationMerchant),
        old.restStationPoint(old.explorationMerchant),
      );
      expect(
        run.suspendedPlatforms.map((p) => p.sector),
        old.suspendedPlatforms.map((p) => p.sector),
      );
      if (floor < 5) {
        _goToNextFloor(run);
        _goToNextFloor(old);
      }
    }
    final legacy = _run(7, compass: false);
    final reopened = LiteRun.fromJson(legacy.toJson());
    expect(reopened.compassChambers, isFalse);
    expect(reopened.chamberCenter, legacy.chamberCenter);

    final migrated = LiteRun.fromJson(
      legacy.toJson(),
      enableCompassChambers: true,
    );
    expect(migrated.compassChambers, isTrue);
    expect(migrated.chamberCenter, legacy.chamberCenter);
    expect(migrated.portalPosition, legacy.portalPosition);
    _goToNextFloor(migrated);
    _goToNextFloor(legacy);
    expect(migrated.chamberCenter, isNot(legacy.chamberCenter));
  });

  test(
    'deep boss chambers keep the champion, exit and co-op guests on land',
    () {
      final bearings = <int>{};
      for (final seed in [0, 1, 3, 4, 5, 6, 7, 10]) {
        final run = _run(seed, players: 2);
        expect(
          run.addCoopFighter(
            'guest',
            'Ospite',
            LiteHero.evasore,
            LiteWeapon.arco,
          ),
          isTrue,
        );
        for (var floor = 0; floor < 3; floor++) {
          _goToNextFloor(run);
        }
        expect(run.stage, 3);
        // The boss enters only once the opening wave is defeated.
        run.enemies.clear();
        run.step(1 / 120);
        final center = run.chamberCenter;
        expect(
          _path(run, center).length,
          greaterThan(27),
          reason: 'main hall $seed',
        );
        expect(
          _path(run, run.portalPosition),
          isNotEmpty,
          reason: 'main exit $seed',
        );
        final boss = run.enemies.firstWhere(
          (enemy) => enemy.chamberSeat != null,
        );
        expect(
          boss.position.distanceTo(center),
          lessThan(1.8),
          reason: 'boss $seed',
        );
        bearings.add(_direction(run.position, center));

        final guest = run.coopFighters.single;
        expect(run.canChamberStrike(guest.position), isTrue);
        final frame = LiteRun.fromJson(run.toJson(includeEffects: true));
        expect(frame.chamberCenter, center);
        expect(frame.coopFighters.single.position, guest.position);
        expect(
          frame.enemies.singleWhere((enemy) => enemy.id == boss.id).position,
          boss.position,
        );
      }
      expect(bearings, {0, 1, 2, 3, 4, 5, 6, 7});
    },
  );
}
