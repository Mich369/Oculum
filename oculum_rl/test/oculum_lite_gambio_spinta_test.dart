import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _scene({bool coop = false, bool trapped = true}) {
  final run =
      LiteRun(
          seed: 241,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          biome: LiteBiome.orea,
          playerCount: coop ? 2 : 1,
        )
        ..position = const Point(7.16, 11)
        ..enemies.clear()
        ..obstacles.clear()
        ..fauna.clear();
  final animal = LiteEnemy(50, LiteEnemyKind.gambio, const Point(8, 11), 200);
  run.fauna.add(animal);
  // Leave the opening by the aggressor clear and block the three escape sides.
  if (trapped) {
    final edge = animal.radius + .00001;
    run.obstacles.addAll([
      LiteObstacle(8 + edge, 9.5, .2, 3),
      LiteObstacle(7.6, 11 - edge - .2, 1, .2),
      LiteObstacle(7.6, 11 + edge, 1, .2),
    ]);
  }
  return run;
}

void _scare(LiteRun run, {LiteCoopFighter? guest}) {
  final animal = run.fauna.single;
  run.projectiles.add(
    LiteProjectile(
      position: animal.position,
      direction: const Point(1, 0),
      speed: 10,
      remaining: 1,
      damage: 8,
      ownerCanHeal: guest == null,
      sourceCloneId: guest?.id,
    ),
  );
  run.step(1 / 120);
  expect(animal.hp, 192);
  expect(animal.shockSource, isNotNull);
}

Iterable<LiteCombatImpact> _shoves(LiteRun run) => run.combatImpacts.where(
  (item) =>
      item.target == LiteImpactTarget.bestiaryCast &&
      item.life == LiteBestiaryCue.gambioShove.index + 1,
);

void main() {
  test(
    'a cornered Gambio does not push first and shoves once after a real hit',
    () {
      final run = _scene();
      final before = run.position;
      final hp = run.hp;
      run.step(.15);
      expect(_shoves(run), isEmpty);
      expect(run.position, before);
      _scare(run);
      run.step(.08);
      expect(run.position.x, closeTo(before.x - .60, 1e-8));
      expect(run.hp, hp);
      expect(run.fauna.single.attacking, isFalse);
      expect(_shoves(run), hasLength(1));
      run.step(.15);
      expect(_shoves(run), hasLength(1));
    },
  );

  test('Gambio escapes without a shove if his path is open', () {
    final run = _scene(trapped: false);
    final before = run.position;
    final origin = run.fauna.single.position;
    _scare(run);
    run.step(.12);
    expect(run.fauna.single.position.x, greaterThan(origin.x));
    expect(run.position, before);
    expect(_shoves(run), isEmpty);
  });

  test(
    'the authority displaces only the guest who cornered and hit Gambio',
    () {
      final run = _scene(coop: true);
      expect(
        run.addCoopFighter(
          'ospite',
          'Ospite',
          LiteHero.evasore,
          LiteWeapon.arco,
        ),
        isTrue,
      );
      final guest = run.coopFighter('ospite')!..position = run.position;
      run.position = const Point(7.13, 11.03);
      expect(
        run.setCoopControls(
          'ospite',
          const Point(0, 0),
          const Point(8, 11),
          attack: false,
        ),
        isTrue,
      );
      _scare(run, guest: guest);
      final before = guest.position;
      final life = guest.hp;
      final master = run.position;
      final checkpoint = LiteRun.fromJson(run.toJson(includeEffects: true));
      final resumed = checkpoint.coopFighter('ospite')!;
      checkpoint.step(.10);
      expect(resumed.position.x, closeTo(before.x - .60, 1e-8));
      expect(resumed.hp, life);
      expect(checkpoint.position, master);
      expect(_shoves(checkpoint), hasLength(1));
      final viewer = LiteRun.fromJson(checkpoint.toJson(includeEffects: true));
      expect(viewer.coopFighter('ospite')!.position, resumed.position);
      expect(_shoves(viewer), hasLength(1));
      viewer.step(.10);
      expect(_shoves(viewer), hasLength(1));
    },
  );
}
