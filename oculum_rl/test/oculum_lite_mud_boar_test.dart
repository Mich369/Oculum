import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _run(LiteEnemyKind kind, {int playerCount = 1}) {
  final run = LiteRun(
    seed: 9,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    difficulty: LiteDifficulty.medio,
    biome: LiteBiome.campo,
    playerCount: playerCount,
  );
  return run
    ..position = const Point(6, 11)
    ..stageClear = true
    ..fauna.clear()
    ..enemies.clear()
    ..obstacles.clear()
    ..fauna.add(LiteEnemy(990, kind, const Point(13, 11), 60));
}

void _shoot(LiteRun run, Point<double> aim, double damage, {int? guest}) {
  run.projectiles.add(
    LiteProjectile(
      position: aim - const Point(2, 0),
      direction: const Point(1, 0),
      speed: 20,
      remaining: 5,
      damage: damage,
      ownerCanHeal: guest == null,
      sourceCloneId: guest,
    ),
  );
  for (var tick = 0; tick < 16; tick++) {
    run.step(1 / 120);
    if (run.projectiles.isEmpty) break;
  }
}

void main() {
  test('only a grave shot directed at the belly exposes the core', () {
    final run = _run(LiteEnemyKind.mudBoar);
    final boar = run.fauna.single;
    _shoot(run, boar.boarBelly, 14);
    expect(boar.hp, closeTo(46, 1e-8));
    expect(boar.boarCoreLife, isNull);
    _shoot(run, boar.position, 15);
    expect(boar.hp, closeTo(31, 1e-8));
    expect(boar.boarCoreLife, isNull);
    _shoot(run, boar.boarBelly, 16);
    expect(boar.hp, closeTo(15, 1e-8));
    expect(boar.boarCoreLife, closeTo(5, 1e-8));
    expect(boar.boarCoreMaximumLife, closeTo(5, 1e-8));
  });

  test(
    'core persists, transfers damage and defeats the boar once from a guest',
    () {
      final first = _run(LiteEnemyKind.mudBoar, playerCount: 2);
      _shoot(first, first.fauna.single.boarBelly, 18);
      final run = LiteRun.fromJson(first.toJson());
      final boar = run.fauna.single;
      expect(boar.boarCoreLife, closeTo(14, 1e-8));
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
      _shoot(run, boar.position, 3, guest: guest.id);
      expect(boar.hp, closeTo(39, 1e-8));
      expect(boar.boarCoreLife, closeTo(14, 1e-8));
      _shoot(run, boar.boarBelly, 4, guest: guest.id);
      expect(boar.hp, closeTo(27, 1e-8));
      expect(boar.boarCoreLife, closeTo(10, 1e-8));
      _shoot(run, boar.boarBelly, 10, guest: guest.id);
      expect(boar.hp, 0);
      expect(boar.boarCoreLife, 0);
      _shoot(run, boar.boarBelly, 20, guest: guest.id);
      expect(
        run.defeats.where(
          (impact) =>
              impact.target == LiteImpactTarget.defeat &&
              impact.subjectId == boar.id,
        ),
        hasLength(1),
      );
    },
  );

  test('clay tusk persists across a checkpoint and never opens a core', () {
    final original = _run(LiteEnemyKind.bipedMudBoar);
    final boar = original.fauna.single;
    _shoot(original, boar.boarBelly, 18);
    expect(boar.hp, closeTo(42, 1e-8));
    expect(boar.boarCoreLife, isNull);
    original.position = const Point(11.25, 11);
    boar.cooldown = 0;
    original.step(.02);
    expect(boar.windup, greaterThan(0));
    final run = LiteRun.fromJson(original.toJson());
    final restored = run.fauna.single;
    final start = run.hp;
    for (var tick = 0; tick < 60 && restored.combatCycle == 0; tick++) {
      run.step(1 / 60);
    }
    expect(restored.combatCycle, 1);
    expect(run.hp, lessThan(start));
    expect(restored.fordGuarding, isFalse);
  });
}
