import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _reachSolarFloor(int seed, {int seats = 1}) {
  final run = LiteRun(
    seed: seed,
    biome: LiteBiome.values[seed % LiteBiome.values.length],
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    difficulty:
        LiteDifficulty.values[(seed ~/ 6) % LiteDifficulty.values.length],
    explorationRoutes: true,
    suspendedRoutes: true,
    compassChambers: true,
    playerCount: seats,
  );
  for (var seat = 1; seat < seats; seat++) {
    expect(
      run.addCoopFighter('p$seat', 'p$seat', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
  }
  while (run.stage < 2 + seed % 3) {
    run.enemies.clear();
    run.fauna.clear();
    run.stageClear = true;
    run.position = run.portalPosition;
    expect(run.advance(), isTrue);
  }
  return run;
}

void _walk(LiteRun run, Iterable<Point<double>> waypoints) {
  for (final target in waypoints) {
    for (
      var tick = 0;
      tick < 500 && run.position.distanceTo(target) > .12;
      tick++
    ) {
      run.step(.02, move: target - run.position, walk: true);
    }
    expect(run.position.distanceTo(target) <= .12, isTrue);
  }
}

void main() {
  test('seed 4 restores and opens golden stairs reached on foot', () {
    var run = _reachSolarFloor(4);
    expect(run.biome, LiteBiome.foresta);
    expect(run.usesSuspendedFloor, isTrue);
    final cover = run.obstacles.singleWhere((wall) => wall.solarGate);
    final at = cover.center;
    cover.hp = 1;

    run = LiteRun.fromJson(run.toJson());
    final restored = run.obstacles.singleWhere((wall) => wall.solarGate);
    expect(restored.center, at);
    expect(restored.hp, 1);
    expect(run.solarStairs == null, isTrue);

    run.enemies.clear();
    run.fauna.clear();
    run.stageClear = true;
    run.shield = 100000;
    _walk(run, [
      const Point(31.25, 21.9),
      const Point(38, 21.9),
      const Point(38, 21.48),
      const Point(42.1, 21.48),
      at + const Point(0, 1.3),
    ]);
    expect(run.attack(at), isTrue);
    for (var frame = 0; frame < 60 && run.solarStairs == null; frame++) {
      run.step(1 / 60);
    }
    expect(run.solarStairs, at);
    run = LiteRun.fromJson(run.toJson());
    expect(run.solarStairs, at);
    expect(run.obstacles.any((wall) => wall.solarGate), isFalse);
    expect(run.canEnterSolarDungeon, isTrue);
    expect(run.enterSolarDungeon(), isTrue);
    expect(run.solarPhase, LiteSolarPhase.courtyard);
  });

  for (final seed in [199, 427]) {
    test('seed $seed keeps the golden stairs clear of enemies and fauna', () {
      final run = _reachSolarFloor(seed, seats: 6);
      final cover = run.obstacles.singleWhere((wall) => wall.solarGate);
      for (final actor in [...run.enemies, ...run.fauna]) {
        expect(cover.visibleAt(actor.position, actor.radius), isFalse);
      }
    });
  }
}
