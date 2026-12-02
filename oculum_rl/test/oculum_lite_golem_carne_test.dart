import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _arena({
  LiteDifficulty difficulty = LiteDifficulty.medio,
  int floor = 8,
}) =>
    LiteRun(
        seed: 251,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        difficulty: difficulty,
      )
      ..stage = floor
      ..position = const Point(8, 11)
      ..enemies.clear()
      ..fauna.clear()
      ..obstacles.clear();

LiteEnemy _golem(LiteRun run, {LiteEnemyLivery? livery}) {
  final enemy =
      LiteEnemy(91, LiteEnemyKind.golemCarne, const Point(10, 11), 100)
        ..livery = livery
        ..cooldown = 100
        ..stunned = .9;
  run.enemies.add(enemy);
  return enemy;
}

void _shot(LiteRun run, double damage) {
  run.projectiles.add(
    LiteProjectile(
      position: run.position,
      direction: const Point(1, 0),
      speed: 10,
      remaining: 9,
      damage: damage,
      fromEnemy: false,
      ownerCanHeal: true,
    ),
  );
}

void main() {
  test('effective Life loss survives a Bunnys heal and a checkpoint', () {
    final run = _arena();
    final enemy = _golem(run, livery: LiteEnemyLivery.marmo);
    final startingDamage = enemy.attackDamage;
    _shot(run, 52);
    run.step(.22);
    expect(enemy.hp, closeTo(50, 1e-8));
    expect(enemy.golemLifeLossRatio, .5);
    expect(enemy.attackDamage, closeTo(startingDamage * 1.5, 1e-8));

    final bunnys = LiteEnemy(92, LiteEnemyKind.bunnys, const Point(10, 14), 30)
      ..cooldown = 0;
    run.enemies.add(bunnys);
    for (var i = 0; i < 30 && enemy.hp <= 50; i++) {
      run.step(1 / 60);
    }
    expect(enemy.hp, closeTo(62.5, 1e-8));
    expect(enemy.golemLifeLossRatio, .5);
    expect(
      run.combatImpacts.any(
        (impact) => impact.target == LiteImpactTarget.bunnysHeal,
      ),
      isTrue,
    );

    final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
    final saved = restored.enemies.first;
    expect(saved.livery, LiteEnemyLivery.marmo);
    expect(saved.hp, closeTo(62.5, 1e-8));
    expect(saved.golemLifeLossRatio, .5);
    expect(saved.attackDamage, closeTo(startingDamage * 1.5, 1e-8));

    // The +50% defense changes the golem's flat defense from 2 to 3.
    saved.stunned = .9;
    _shot(restored, 12);
    restored.step(.22);
    expect(saved.hp, closeTo(53.5, 1e-8));
    expect(saved.golemLifeLossRatio, closeTo(.59, 1e-8));

    // The total can exceed the initial maximum after a heal.
    saved.stunned = .9;
    _shot(restored, 50);
    restored.step(.22);
    expect(saved.hp, closeTo(6.5, 1e-8));
    expect(saved.golemLifeLossRatio, closeTo(1.06, 1e-8));
    expect(saved.attackDamage, closeTo(startingDamage * 2.06, 1e-8));
  });

  test('a parried hit spends resistance without feeding the golem', () {
    final run = _arena(difficulty: LiteDifficulty.oculum, floor: 30)
      ..position = const Point(4, 11);
    final enemy = _golem(run)
      ..stunned = 0
      ..position = const Point(8, 11)
      ..windup = 4
      ..attackTarget = run.position;
    _shot(run, 40);
    run.step(.14);
    expect(enemy.blocking, isTrue);
    run.step(.23);
    expect(enemy.hp, 100);
    expect(enemy.golemLifeLossRatio, 0);
    expect(enemy.guardVisual?.impact, greaterThan(0));
  });

  for (final livery in <LiteEnemyLivery?>[
    null,
    LiteEnemyLivery.marmo,
    LiteEnemyLivery.natura,
  ]) {
    test('an actual Schianto carries the Life loss bonus for $livery', () {
      double strike({required bool injured}) {
        final run = _arena();
        final enemy = _golem(run, livery: livery);
        if (injured) {
          _shot(run, 52);
          run.step(.22);
          expect(enemy.golemLifeLossRatio, .5);
        }
        run.position = const Point(11.25, 11);
        enemy
          ..stunned = 0
          ..windup = .01
          ..attackTarget = run.position;
        final before = run.hp;
        run.step(.025);
        final effect = switch (livery) {
          LiteEnemyLivery.marmo => LiteBestiaryCue.golemMarble,
          LiteEnemyLivery.natura => LiteBestiaryCue.golemRoots,
          _ => LiteBestiaryCue.golemImpact,
        };
        expect(
          run.combatImpacts.where(
            (impact) =>
                impact.target == LiteImpactTarget.bestiaryCast &&
                impact.life == effect.index + 1,
          ),
          hasLength(1),
        );
        return before - run.hp;
      }

      final normal = strike(injured: false);
      expect(normal, greaterThan(0));
      expect(strike(injured: true), closeTo(normal * 1.5, 1e-8));
    });
  }

  test(
    'old checkpoints keep their current Life without inventing lost Life',
    () {
      final run = _arena();
      final enemy = _golem(run)..hp = 50;
      final revived = LiteRun.fromJson(run.toJson());
      expect(revived.enemies.single.hp, enemy.hp);
      expect(revived.enemies.single.golemLifeLossRatio, 0);
    },
  );

  test('the fourth indexed dungeon floor spawns a fresh Golem', () {
    final run = LiteRun(
      seed: 251,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      biome: LiteBiome.dungeon,
    );
    for (var floor = 1; floor <= 4; floor++) {
      run
        ..stageClear = true
        ..eliteDefeated = true
        ..position = run.portalPosition;
      expect(run.advance(LiteBiome.dungeon), isTrue);
      expect(run.stage, floor);
    }
    final enemy = run.enemies.firstWhere(
      (enemy) => enemy.kind == LiteEnemyKind.golemCarne,
    );
    expect(enemy.hp, enemy.maxHp);
    expect(enemy.golemLifeLossRatio, 0);
    run
      ..obstacles.clear()
      ..position = const Point(8, 11)
      ..enemies.removeWhere((other) => other != enemy);
    enemy
      ..position = const Point(10, 11)
      ..stunned = .9;
    _shot(run, 52);
    run.step(.22);
    expect(enemy.hp, closeTo(enemy.maxHp - 50, 1e-8));
    expect(enemy.golemLifeLossRatio, closeTo(50 / enemy.maxHp, 1e-8));
  });

  test(
    'a secret guardian counts Life against its boosted maximum for a guest',
    () {
      final run = Iterable<int>.generate(256, (seed) => seed + 1)
          .map(
            (seed) => LiteRun(
              seed: seed,
              hero: LiteHero.evasore,
              weapon: LiteWeapon.arco,
              biome: LiteBiome.dungeon,
              explorationRoutes: true,
              suspendedRoutes: true,
              playerCount: 2,
            ),
          )
          .firstWhere((run) => run.hiddenTreasureCombat);
      final route = run.hiddenTreasureRoute!;
      expect(
        run.addCoopFighter(
          'ospite',
          'Ospite',
          LiteHero.evasore,
          LiteWeapon.arco,
        ),
        isTrue,
      );
      final guest = run.coopFighter('ospite')!..position = route.chest;
      run
        ..enemies.clear()
        ..fauna.clear();
      expect(
        run.setCoopControls(
          'ospite',
          const Point(0, 0),
          route.chest,
          attack: false,
        ),
        isTrue,
      );
      run.step(.02);
      expect(run.hiddenTreasureGuarded, isTrue);
      final enemy = run.enemies.singleWhere(
        (enemy) => enemy.kind == LiteEnemyKind.golemCarne,
      )..stunned = .9;
      expect(enemy.livery, isNull);
      final initialLife = enemy.maxHp;
      expect(initialLife, greaterThan(150));

      final toward = enemy.position - guest.position;
      run.projectiles.add(
        LiteProjectile(
          position: guest.position,
          direction: toward * (1 / toward.magnitude),
          speed: 10,
          remaining: 9,
          damage: 52,
          fromEnemy: false,
          ownerCanHeal: false,
          sourceCloneId: guest.id,
        ),
      );
      for (var i = 0; i < 25 && enemy.hp == initialLife; i++) {
        run.step(1 / 60);
      }
      expect(enemy.hp, closeTo(initialLife - 50, 1e-8));
      expect(enemy.golemLifeLossRatio, closeTo(50 / initialLife, 1e-8));
      final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
      final guardian = restored.enemies.singleWhere(
        (unit) => unit.id == enemy.id,
      );
      expect(guardian.golemLifeLossRatio, enemy.golemLifeLossRatio);
      expect(restored.hiddenTreasureGuarded, isTrue);
    },
  );

  test('Doppelganger copies the same attack from a fresh or wounded Golem', () {
    double copyAttack({required bool injured}) {
      final run =
          LiteRun(
              seed: 251,
              hero: LiteHero.doppelganger,
              weapon: LiteWeapon.guanti,
            )
            ..stage = 8
            ..position = const Point(8, 11)
            ..enemies.clear()
            ..fauna.clear()
            ..obstacles.clear();
      final enemy = _golem(run, livery: LiteEnemyLivery.natura);
      if (injured) {
        _shot(run, 52);
        run.step(.22);
        expect(enemy.golemLifeLossRatio, .5);
      }
      expect(run.special(enemy.position), isTrue);
      expect(run.hp, enemy.hp);
      return run.mimic!.damage;
    }

    expect(copyAttack(injured: true), copyAttack(injured: false));
  });
}
