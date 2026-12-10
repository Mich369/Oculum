import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _rear = Point<double>(5.05, 11);
const _front = Point<double>(9.05, 11);
const _center = Point<double>(7.05, 11);

void main() {
  for (final kind in [LiteEnemyKind.eliteLunare, LiteEnemyKind.custodeLunare]) {
    test('${kind.name} uses the side the guest attacks from', () {
      double strike(Point<double> from, Point<double> master) {
        final (run, enemy, _) = _arena(kind, from, master);
        expect(
          run.setCoopControls(
            'guest',
            const Point(0, 0),
            _center,
            attack: true,
          ),
          isTrue,
        );
        return _lifeLost(run, enemy);
      }

      final rear = strike(_rear, _front);
      final front = strike(_front, _rear);
      expect(front, closeTo(rear * .60, 1e-8));
    });
  }

  test('a companion shot preserves its launch side if its owner moves', () {
    double strike(Point<double> origin, Point<double> owner) {
      final (run, enemy, guest) = _arena(
        LiteEnemyKind.eliteLunare,
        owner,
        owner,
      );
      final pet = LiteClone(
        owner,
        100,
        LiteWeapon.arco,
        id: 8801,
        ownerId: guest.id,
        companion: LiteCompanion.vedetta,
      )..cooldown = 20;
      run.clones.add(pet);
      run.projectiles.add(
        LiteProjectile(
          position: origin,
          direction: origin == _rear ? const Point(1, 0) : const Point(-1, 0),
          speed: 20,
          remaining: 5,
          damage: 50,
          ownerCanHeal: false,
          sourceCloneId: pet.id,
        ),
      );
      return _lifeLost(run, enemy);
    }

    final rear = strike(_rear, _front);
    final front = strike(_front, _rear);
    expect(front, closeTo(rear * .60, 1e-8));
  });

  test('an idle guard uses its own facing when there is no target', () {
    double strike(Point<double> origin) {
      final (run, enemy, _) = _arena(
        LiteEnemyKind.custodeLunare,
        _front,
        _rear,
      );
      enemy
        ..attackTarget = null
        ..guard = (LiteGuard(_center)..facing = const Point(1, 0));
      run.projectiles.add(
        LiteProjectile(
          position: origin,
          direction: origin == _rear ? const Point(1, 0) : const Point(-1, 0),
          speed: 20,
          remaining: 5,
          damage: 50,
          ownerCanHeal: false,
        ),
      );
      return _lifeLost(run, enemy);
    }

    expect(strike(_front), closeTo(strike(_rear) * .60, 1e-8));
  });
}

(LiteRun, LiteEnemy, LiteCoopFighter) _arena(
  LiteEnemyKind kind,
  Point<double> guestAt,
  Point<double> masterAt,
) {
  final run = LiteRun(
    seed: 251,
    biome: LiteBiome.campo,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    explorationRoutes: true,
    suspendedRoutes: false,
    playerCount: 2,
  );
  expect(
    run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
    isTrue,
  );
  final guest = run.coopFighters.single..position = guestAt;
  final enemy = LiteEnemy(8800, kind, _center, 750)
    ..cooldown = 20
    ..stunned = 2
    ..attackTarget = _front;
  run
    ..position = masterAt
    ..obstacles.clear()
    ..fauna.clear()
    ..projectiles.clear()
    ..enemies.clear()
    ..enemies.add(enemy);
  return (run, enemy, guest);
}

double _lifeLost(LiteRun run, LiteEnemy target) {
  final before = target.hp;
  for (var tick = 0; tick < 60 && target.hp == before; tick++) {
    run.step(.016);
  }
  expect(target.hp, lessThan(before));
  return before - target.hp;
}
