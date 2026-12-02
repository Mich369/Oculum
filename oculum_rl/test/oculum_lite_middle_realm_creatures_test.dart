import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

({double host, double guest, List<LiteBestiaryCue> cues})
_resolveMiddleRealmMove(LiteEnemyKind kind, int cycle, int floor) {
  const at = Point<double>(9, 11);
  const enemyAt = Point<double>(10.4, 11);
  final run = LiteRun(
    seed: 9,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    difficulty: LiteDifficulty.medio,
    biome: LiteBiome.campo,
    playerCount: 2,
  );
  expect(
    run.addCoopFighter('ospite', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
    isTrue,
  );
  final guest = run.coopFighter('ospite')!
    ..position = at
    ..shield = 0;
  run
    ..position = at
    ..stage = floor
    ..shield = 0
    ..stageClear = true
    ..fauna.clear()
    ..enemies.clear()
    ..obstacles.clear();
  final enemy = LiteEnemy(991, kind, enemyAt, kind.health.toDouble())
    ..combatCycle = cycle
    ..cooldown = 0;
  if (kind.fordBoar) {
    enemy.guard = LiteGuard(enemyAt);
    run.fauna.add(enemy);
  } else {
    run.enemies.add(enemy);
  }
  final hostStart = run.hp;
  final guestStart = guest.hp;
  for (var i = 0; i < 240 && enemy.combatCycle == cycle; i++) {
    run.setCoopControls('ospite', const Point(0, 0), enemyAt, attack: false);
    run.step(1 / 120);
  }
  expect(enemy.combatCycle, cycle + 1);
  return (
    host: hostStart - run.hp,
    guest: guestStart - guest.hp,
    cues: [
      for (final impact in run.combatImpacts)
        if (impact.target == LiteImpactTarget.bestiaryCast &&
            impact.subjectId == -enemy.id)
          LiteBestiaryCue.values[impact.life.toInt() - 1],
    ],
  );
}

void main() {
  const moves = [
    (LiteEnemyKind.fayrek, 0, 2, LiteBestiaryCue.fayrekTrunk),
    (LiteEnemyKind.fayrek, 1, 2, LiteBestiaryCue.fayrekBite),
    (LiteEnemyKind.mudBoar, 0, 8, LiteBestiaryCue.boarMud),
    (LiteEnemyKind.mudBoar, 2, 4, LiteBestiaryCue.boarStone),
    (LiteEnemyKind.bipedMudBoar, 0, 3, LiteBestiaryCue.boarMud),
    (LiteEnemyKind.bipedMudBoar, 2, 3, LiteBestiaryCue.boarMud),
  ];
  for (final (kind, cycle, bonus, cue) in moves) {
    for (final floor in [0, 8]) {
      test(
        'Middle Realm ${kind.name} ${cue.name} scales once at floor $floor',
        () {
          final hit = _resolveMiddleRealmMove(kind, cycle, floor);
          final scaling = 1 + LiteRun.enemyDamageBonusAt(floor) / 100;
          final expected = (kind.damage + bonus) * scaling;
          expect(hit.host, closeTo(expected, 1e-8));
          expect(
            hit.guest,
            (cue == LiteBestiaryCue.fayrekBite ||
                    kind == LiteEnemyKind.bipedMudBoar)
                ? 0
                : closeTo(expected, 1e-8),
          );
          expect(hit.cues, [cue]);
        },
      );
    }
  }

  test('Middle Realm defensive phases deal no damage to host or guest', () {
    for (final (kind, cycle) in [
      (LiteEnemyKind.fayrek, 2),
      (LiteEnemyKind.mudBoar, 1),
    ]) {
      final hit = _resolveMiddleRealmMove(kind, cycle, 8);
      expect([hit.host, hit.guest], [0, 0], reason: kind.name);
      expect(hit.cues, isEmpty);
    }
  });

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
