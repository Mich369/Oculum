import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void main() {
  test('in a routed floor pets, allies and summons wait for their owner to be spotted', () {
    final run =
        LiteRun(
            seed: 251,
            hero: LiteHero.evasore,
            weapon: LiteWeapon.arco,
            biome: LiteBiome.campo,
            playerCount: 2,
            explorationRoutes: true,
            suspendedRoutes: true,
          )
          ..enemies.clear()
          ..obstacles.clear();
    run.addCoopFighter('guest', 'Ospite', LiteHero.ashley, LiteWeapon.guanti);
    final guest = run.coopFighter('guest')!;
    final patrol = LiteEnemy(
      1800,
      LiteEnemyKind.scostubandito,
      const Point(46, 26),
      200,
    )..guard = (LiteGuard(const Point(46, 26))..facing = const Point(-1, 0));
    final pet = LiteClone(
      const Point(39.4, 26),
      75,
      LiteWeapon.spadaScudo,
      id: 1801,
      companion: LiteCompanion.bunnys,
    );
    final recruit = LiteClone(
      const Point(39.6, 26),
      65,
      LiteWeapon.scettro,
      id: 1802,
      companion: LiteCompanion.errato,
    )..cooldown = 0;
    final summon = LiteClone(
      const Point(39.8, 26),
      60,
      LiteWeapon.scettro,
      id: 1803,
      ownerId: guest.id,
      summoned: true,
    )..cooldown = 0;
    run.enemies.add(patrol);
    run.clones.addAll([pet, recruit, summon]);
    final distance = run.position.distanceTo(recruit.position);
    run.setCoopControls(
      'guest',
      const Point(0, 0),
      guest.position,
      attack: false,
    );
    run.step(.10);
    expect(run.clones.every(run.companionConcealed), isTrue);
    expect(recruit.position.distanceTo(run.position), lessThan(distance));
    expect(run.projectiles.where((shot) => !shot.fromEnemy), isEmpty);

    run.position = const Point(41.85, 26);
    patrol.guard!.facing = const Point(-1, 0);
    run.setCoopControls(
      'guest',
      const Point(0, 0),
      guest.position,
      attack: false,
    );
    run.step(.10);
    expect(patrol.guard!.mode, LiteGuardMode.allerta);
    expect(run.companionConcealed(pet), isFalse);
    expect(run.companionConcealed(recruit), isFalse);
    expect(run.companionConcealed(summon), isTrue);
  });

  test('a companion follows across the new split shortcut', () {
    final run =
        LiteRun(
            seed: 251,
            hero: LiteHero.evasore,
            weapon: LiteWeapon.arco,
            biome: LiteBiome.campo,
            explorationRoutes: true,
            suspendedRoutes: true,
          )
          ..enemies.clear()
          ..stageClear = true
          ..position = const Point(76.5, 27);
    final ally = LiteClone(
      const Point(64.8, 27),
      70,
      LiteWeapon.arco,
      id: 1808,
      companion: LiteCompanion.errato,
    );
    run.clones.add(ally);
    for (var frame = 0; frame < 140; frame++) {
      run.step(.02);
    }
    expect(ally.position.x, greaterThan(74));
    expect(ally.position.distanceTo(run.position), lessThan(1));
  });

  test(
    'a companion in a guard cone stays quiet and follows a concealed owner',
    () {
      final run =
          LiteRun(
              seed: 41119,
              hero: LiteHero.evasore,
              weapon: LiteWeapon.arco,
              explorationRoutes: true,
              biome: LiteBiome.deserto,
            )
            ..position = const Point(16, 5)
            ..enemies.clear()
            ..obstacles.clear();
      final patrol = LiteEnemy(
        1900,
        LiteEnemyKind.scostubandito,
        const Point(21, 5),
        230,
      )..guard = (LiteGuard(const Point(21, 5))..facing = const Point(-1, 0));
      final ally = LiteClone(
        const Point(18.7, 5),
        65,
        LiteWeapon.scettro,
        id: 1901,
        companion: LiteCompanion.errato,
      )..cooldown = 0;
      run.enemies.add(patrol);
      run.clones.add(ally);
      run.obstacles.add(LiteObstacle(17.35, 4, .5, 2));
      final distance = run.position.distanceTo(ally.position);

      run.step(.10, walk: true);
      expect(run.companionConcealed(ally), isTrue);
      expect(run.position.distanceTo(ally.position), lessThan(distance));
      expect(patrol.guard!.mode, isNot(LiteGuardMode.allerta));
      expect(run.projectiles.where((shot) => !shot.fromEnemy), isEmpty);

      run.obstacles.clear();
      run.position = const Point(16, 5);
      ally.position = const Point(17.7, 5);
      patrol.guard!.facing = const Point(-1, 0);
      run.step(.10);
      expect(patrol.guard!.mode, LiteGuardMode.allerta);
      expect(run.companionConcealed(ally), isFalse);
      expect(
        run.combatImpacts
            .where((impact) => impact.target == LiteImpactTarget.banditSpotted)
            .single
            .subjectId,
        0,
      );
      expect(run.projectiles.where((shot) => !shot.fromEnemy), isNotEmpty);
    },
  );
}
