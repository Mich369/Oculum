import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _lesson = LiteRestItem.artPlasma;
const _acrossWall = Point<double>(19.045, 19.86);
const _southOfWall = Point<double>(19.3, 21.2);

LiteRun _floorSix(int players) {
  final run = LiteRun(
    seed: 2,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    biome: LiteBiome.campo,
    difficulty: LiteDifficulty.difficile,
    explorationRoutes: true,
    suspendedRoutes: true,
    compassChambers: true,
    playerCount: players,
  );
  if (players > 1) {
    expect(
      run.addCoopFighter('guest', 'Guest', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
  }
  for (var i = 0; i < 6; i++) {
    run
      ..stageClear = true
      ..position = run.portalPosition;
    expect(run.advance(LiteBiome.campo), isTrue);
  }
  run
    ..shield = 100000
    ..obser = 1000;
  return run;
}

void _walk(LiteRun run, Point<double> target) {
  for (
    var tick = 0;
    tick < 500 && run.position.distanceTo(target) > .012;
    tick++
  ) {
    run.step(.023, move: target - run.position, walk: true);
  }
  expect(run.position.distanceTo(target), lessThanOrEqualTo(.012));
}

void _reachOtherSideOfWall(LiteRun run) {
  _walk(run, const Point(31.25, 21.9));
  _walk(run, const Point(19.3, 21.9));
  final crate = run.obstacles.singleWhere(
    (obstacle) => obstacle.breakable && obstacle.visibleAt(_acrossWall, .42),
  );
  for (var shot = 0; shot < 4 && run.obstacles.contains(crate); shot++) {
    expect(run.attack(crate.center), isTrue);
    for (var frame = 0; frame < 60; frame++) {
      run.step(1 / 60);
    }
  }
  expect(run.obstacles, isNot(contains(crate)));
  _walk(run, _acrossWall);
  final site = run.restStationPoint(LiteRestStation.art);
  expect(run.position.distanceTo(site), lessThan(2.25));
}

void main() {
  test(
    'seed 2 floor 6: walk around the wall before buying from the Art tutor',
    () {
      var run = _floorSix(1);
      _reachOtherSideOfWall(run);
      expect(run.restStationNearby(), isNull);
      expect(run.buyRestItem(_lesson), isFalse);
      expect(run.obser, 1000);

      run = LiteRun.fromJson(run.toJson());
      expect(run.buyRestItem(_lesson), isFalse);
      _walk(run, _southOfWall);
      _walk(run, run.restStationPoint(LiteRestStation.art));
      expect(run.restStationNearby(), LiteRestStation.art);
      final price = run.restPrice(_lesson);
      expect(run.buyRestItem(_lesson), isTrue);
      expect(run.obser, 1000 - price);
    },
  );

  test('the authoritative host checks the same wall for a guest', () {
    final run = _floorSix(2);
    _reachOtherSideOfWall(run);
    final guest = run.coopFighters.single
      ..position = run.position
      ..obser = 1000;
    expect(
      run.setCoopControls(
        guest.account,
        const Point(0, 0),
        guest.position,
        attack: false,
      ),
      isTrue,
    );
    expect(run.buyRestItem(_lesson, fighter: guest), isFalse);
    expect(guest.obser, 1000);

    guest.position = run.restStationPoint(LiteRestStation.art);
    final price = run.restPrice(_lesson, fighter: guest);
    expect(run.buyRestItem(_lesson, fighter: guest), isTrue);
    expect(guest.obser, 1000 - price);
    expect(run.obser, 1000);
  });
}
