import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _left = Point<double>(5.05, 11);
const _right = Point<double>(9.05, 11);
const _middle = Point<double>(7.05, 11);

LiteRun _world({
  Point<double> facing = const Point(1, 0),
  int players = 1,
  bool champion = false,
}) {
  final run = LiteRun(
    seed: 251,
    biome: LiteBiome.campo,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.spadaScudo,
    explorationRoutes: true,
    suspendedRoutes: false,
    playerCount: players,
  );
  run.position = _left;
  run.enemies
    ..clear()
    ..add(
      LiteEnemy(8000, LiteEnemyKind.scostubandito, _middle, 750)
        ..guard = (LiteGuard(_middle)..facing = facing)
        ..chamberSeat = champion ? 0 : null
        ..cooldown = 20,
    );
  run.obstacles.clear();
  run.fauna.clear();
  return run;
}

double _strike(LiteRun run, {String? guest}) {
  final victim = run.enemies.single;
  final before = victim.hp;
  if (guest == null) {
    expect(run.attack(victim.position), isTrue);
  } else {
    run.setCoopControls(
      guest,
      const Point(0, 0),
      victim.position,
      attack: true,
      dodge: false,
    );
  }
  for (var tick = 0; tick < 25 && victim.hp == before; tick++) {
    run.step(.016);
  }
  if (guest != null) {
    run.setCoopControls(
      guest,
      const Point(0, 0),
      victim.position,
      attack: false,
      dodge: false,
    );
  }
  return before - victim.hp;
}

void main() {
  test(
    'unseen melee deals five times the usual damage only on the first hit',
    () {
      final seen = _world(facing: const Point(-1, 0));
      seen.step(.016);
      final normal = _strike(seen);
      expect(normal, greaterThan(0));

      var hidden = _world();
      expect(_strike(hidden), closeTo(normal * 5, 1e-7));
      expect(hidden.message, contains('Colpo di sorpresa'));
      hidden = LiteRun.fromJson(hidden.toJson());
      for (var i = 0; i < 30; i++) {
        hidden.step(.02);
      }
      hidden.position = _left;
      hidden.enemies.single.position = _middle;
      hidden.enemies.single.guard!.facing = const Point(1, 0);
      expect(_strike(hidden), closeTo(normal, 1e-7));
    },
  );

  test('once spotted, hiding or reloading does not restore the multiplier', () {
    final aware = _world(facing: const Point(-1, 0));
    aware.step(.016);
    final expected = _strike(aware);
    var concealedAgain = _world(facing: const Point(-1, 0));
    concealedAgain.step(.016);
    concealedAgain = LiteRun.fromJson(concealedAgain.toJson());
    concealedAgain.enemies.single.guard!
      ..mode = LiteGuardMode.ronda
      ..facing = const Point(1, 0);
    expect(_strike(concealedAgain), closeTo(expected, 1e-7));
  });

  test('a guard that has seen the host can still be surprised by a guest', () {
    final run = _world(facing: const Point(-1, 0), players: 2);
    run.addCoopFighter(
      'guest',
      'Ospite',
      LiteHero.evasore,
      LiteWeapon.spadaScudo,
    );
    run.coopFighters.single.position = _right;
    run.setCoopControls(
      'guest',
      const Point(0, 0),
      _middle,
      attack: false,
      dodge: false,
    );
    run.step(.016);
    final normal = _strike(run);
    expect(normal, greaterThan(0));
    run.coopFighters.single.cooldown = 0;
    expect(_strike(run, guest: 'guest'), closeTo(normal * 5, 1e-7));
  });

  test(
    'a legacy save remembers an identified player after the guard forgets',
    () {
      final first = _world(facing: const Point(-1, 0));
      first.step(.016);
      final start = first.toJson();
      for (final unit in start['enemies'] as List) {
        (unit as Map).remove('surpriseSpent');
      }
      final recovered = LiteRun.fromJson(start);
      recovered.position = const Point(1, 20);
      for (var i = 0; i < 245; i++) {
        recovered.step(.02);
      }
      recovered.position = _left;
      recovered.enemies.single.position = _middle;
      recovered.enemies.single.guard!.facing = const Point(1, 0);
      final seen = _world(facing: const Point(-1, 0));
      seen.step(.016);
      expect(_strike(recovered), closeTo(_strike(seen), 1e-7));
    },
  );

  test('a chamber defender begins alert and takes normal damage', () {
    final awake = _world(facing: const Point(-1, 0));
    awake.step(.016);
    final baseline = _strike(awake);
    final chief = _world(champion: true);
    expect(_strike(chief), closeTo(baseline, 1e-7));
  });
}
