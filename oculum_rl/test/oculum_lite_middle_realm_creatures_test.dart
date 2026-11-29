import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void main() {
  test('Fayrek can defend the early clearing with his canonical ID', () {
    final run = LiteRun(
      seed: 5,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      biome: LiteBiome.campo,
      explorationRoutes: true,
      suspendedRoutes: true,
    )..enemies.clear();
    run.step(.02);
    final boss = run.enemies.singleWhere(
      (enemy) => enemy.kind == LiteEnemyKind.fayrek,
    );
    expect(boss.kind.boss, isTrue);
    expect(boss.position.distanceTo(run.position), greaterThan(25));
    expect(
      LiteRun.fromJson(run.toJson()).enemies.single.kind.canonicalId,
      'fayrek',
    );
  });

  test('Fayrek announces a bite and his guard deals no damage', () {
    final run =
        LiteRun(seed: 9, hero: LiteHero.evasore, weapon: LiteWeapon.arco)
          ..position = const Point(9, 11)
          ..enemies.clear()
          ..obstacles.clear();
    final boss =
        LiteEnemy(880, LiteEnemyKind.fayrek, const Point(10.8, 11), 118)
          ..combatCycle = 1
          ..cooldown = 0;
    run.enemies.add(boss);
    run.step(.02);
    expect(boss.thirdGroundImpacts().single.radius, 1.14);
    for (var i = 0; i < 35; i++) {
      run.step(1 / 60);
    }
    expect(boss.combatCycle, 2);
    expect(
      run.combatImpacts.any(
        (hit) =>
            hit.target == LiteImpactTarget.bestiaryCast &&
            hit.life == LiteBestiaryCue.fayrekBite.index + 1,
      ),
      isTrue,
    );
    boss.cooldown = 0;
    for (var i = 0; i < 28 && !boss.fayrekGuarding; i++) {
      run.step(1 / 60);
    }
    expect(boss.fayrekGuarding, isTrue);
    expect(boss.thirdGroundImpacts(), isEmpty);
  });

  test('exactly one in one hundred Boar rolls is Biped and persists', () {
    final kinds = [
      for (var n = 1; n <= 100; n++)
        LiteMiddleRealmEncounters.mudBoarFormForRoll(n),
    ];
    expect(
      kinds.where((kind) => kind == LiteEnemyKind.bipedMudBoar),
      hasLength(1),
    );
    final run = LiteRun(
      seed: 251,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
    )..fauna.clear();
    run.fauna.add(
      LiteEnemy(900, LiteEnemyKind.bipedMudBoar, const Point(13, 8), 72),
    );
    expect(
      LiteRun.fromJson(run.toJson()).fauna.single.kind.canonicalId,
      'ciclo_cinghiale_fango_variante_bipede',
    );
  });
}
