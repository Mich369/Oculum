import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void main() {
  LiteRun scene({int count = 1}) =>
      LiteRun(
        seed: 251,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        biome: LiteBiome.campo,
        playerCount: count,
        explorationRoutes: true,
        suspendedRoutes: true,
      )
        ..enemies.clear()
        ..fauna.clear()
        ..obstacles.clear();

  LiteEnemy patrol() => LiteEnemy(
    1800,
    LiteEnemyKind.scostubandito,
    const Point(46, 26),
    200,
  )..guard = (LiteGuard(const Point(46, 26))..facing = const Point(1, 0));

  LiteClone ally({int owner = 0, int id = 1802}) => LiteClone(
    const Point(41.8, 26.8),
    65,
    LiteWeapon.scettro,
    id: id,
    ownerId: owner,
    companion: LiteCompanion.errato,
  )..cooldown = 0;

  bool supports(LiteRun run, int owner, int enemy) {
    final rows = run.toJson()['companionCues'] as List? ?? [];
    return rows.any((row) => row[0] == owner && row[1] == enemy);
  }

  test('an actual player hit directs the concealed companion to this foe', () {
    final run = scene()..position = const Point(41.85, 26);
    final enemy = patrol();
    final recruit = ally();
    run.enemies.add(enemy);
    run.clones.add(recruit);
    expect(run.companionConcealed(recruit), isTrue);
    expect(run.attack(enemy.position), isTrue);
    for (var frame = 0; frame < 100 && !supports(run, 0, enemy.id); frame++) {
      run.step(1 / 120);
    }
    expect(enemy.hp, lessThan(200));
    expect(supports(run, 0, enemy.id), isTrue);
    expect(run.companionConcealed(recruit), isFalse);
    final resumed = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(supports(resumed, 0, enemy.id), isTrue);
    expect(resumed.companionConcealed(resumed.clones.single), isFalse);
  });

  test('a tagged enemy shot rallies the struck guest companions', () {
    final run = scene(count: 2);
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    final guest = run.coopFighter('guest')!..position = const Point(41.85, 26);
    final enemy = patrol();
    final recruit = ally(owner: guest.id);
    run.enemies.add(enemy);
    run.clones.add(recruit);
    expect(run.companionConcealed(recruit), isTrue);
    final previous = guest.hp;
    run.projectiles.add(LiteProjectile(
      position: guest.position + const Point(.6, 0),
      direction: const Point(-1, 0),
      speed: 10,
      remaining: 1.5,
      damage: 8,
      fromEnemy: true,
      sourceCloneId: enemy.id,
    ));
    for (var frame = 0; frame < 36 && guest.hp == previous; frame++) {
      run.setCoopControls('guest', const Point(0, 0), enemy.position,
          attack: false);
      run.step(1 / 120);
    }
    expect(guest.hp, lessThan(previous));
    expect(supports(run, guest.id, enemy.id), isTrue);
    expect(supports(run, 0, enemy.id), isFalse);
    expect(run.companionConcealed(recruit), isFalse);
  });

  test('windup against the host does not expose a nearby guest companion', () {
    final run = scene(count: 2)..position = const Point(41.85, 26);
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    final guest = run.coopFighter('guest')!..position = const Point(42.4, 26);
    final enemy = LiteEnemy(1800, LiteEnemyKind.rasvyr, const Point(46, 26), 200)
      ..attackTarget = run.position
      ..windup = .35;
    final recruit = ally(owner: guest.id);
    run.enemies.add(enemy);
    run.clones.add(recruit);
    expect(run.companionConcealed(recruit), isTrue);
  });

  test('neutral creature damage does not order companions to attack', () {
    final run = scene()..position = const Point(41.85, 26);
    final neutral = LiteEnemy(1800, LiteEnemyKind.gambio, const Point(46, 26), 200);
    run.fauna.add(neutral);
    run.clones.add(ally());
    final previous = run.hp;
    run.projectiles.add(LiteProjectile(
      position: run.position + const Point(.6, 0),
      direction: const Point(-1, 0),
      speed: 10,
      remaining: 1.5,
      damage: 8,
      fromEnemy: true,
      sourceCloneId: neutral.id,
    ));
    for (var frame = 0; frame < 36 && run.hp == previous; frame++) {
      run.step(1 / 120);
    }
    expect(run.hp, lessThan(previous));
    expect(run.toJson()['companionCues'], isNull);
    expect(run.companionConcealed(run.clones.single), isTrue);
  });
}
