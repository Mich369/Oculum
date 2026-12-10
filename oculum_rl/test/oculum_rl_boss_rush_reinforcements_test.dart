import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void _seconds(LiteRun run, double remaining) {
  while (remaining > 1e-8) {
    final tick = min(remaining, .125);
    run.step(tick);
    remaining -= tick;
  }
}

void _strike(LiteRun run, LiteEnemy enemy) {
  run.projectiles.add(
    LiteProjectile(
      position: enemy.position,
      direction: const Point(0, 0),
      speed: 1,
      remaining: .21,
      damage: 10000,
      magic: true,
    ),
  );
  _seconds(run, .125);
  expect(enemy.hp, 0, reason: enemy.kind.name);
}

LiteRun _arena({bool exploration = true}) =>
    LiteRun(
        seed: 13,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        explorationRoutes: exploration,
        difficulty: LiteDifficulty.moltoFacile,
      )
      ..enemies.clear()
      ..obstacles.clear()
      ..fauna.clear()
      ..stageClear = true
      ..shield = 50000;

LiteEnemy _uncopiedKing(LiteRun run) {
  final king = LiteEnemy(10000, LiteEnemyKind.reGoblin, const Point(18, 11), 80)
    ..cooldown = 1000;
  run.enemies.add(king);
  return king;
}

LiteRun _rush() {
  final run = _arena();
  _strike(run, _uncopiedKing(run));
  run
    ..stage = 13
    ..loot.clear()
    ..stageClear = true
    ..position = run.bossRushGate;
  expect(run.enterBossRush(), isTrue);
  return run;
}

LiteRun _resume(LiteRun run, {bool effects = false}) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: effects)))
      as Map<String, dynamic>,
);

LiteEnemy _king(LiteRun run) =>
    run.enemies.singleWhere((enemy) => enemy.kind == LiteEnemyKind.reGoblin);

bool _isGoblin(LiteEnemy enemy) =>
    enemy.kind == LiteEnemyKind.goblinColtello ||
    enemy.kind == LiteEnemyKind.goblinFango;

List<LiteEnemy> _awaitRetinue(LiteRun run) {
  for (var frame = 0; frame < 160 && !run.enemies.any(_isGoblin); frame++) {
    _seconds(run, .125);
  }
  final goblins = run.enemies.where(_isGoblin).toList();
  expect(goblins, hasLength(3));
  return goblins;
}

int _totalObser(LiteRun run) =>
    run.obser +
    run.loot
        .where((drop) => drop.kind == LiteLootKind.obser)
        .fold<int>(0, (total, drop) => total + drop.amount);

void main() {
  for (final effects in [false, true]) {
    test('Boss Rush retinue never pays extra, effects=$effects', () {
      var run = _rush();
      final level = run.level;
      final dust = run.ascensionDust;
      final history = run.toJson()['bossDefeats'];

      for (var wave = 0; wave < 2; wave++) {
        final retinue = _awaitRetinue(run);
        final ids = retinue.map((enemy) => enemy.id).toSet();
        run = _resume(run, effects: effects);
        expect(
          run.enemies.where(_isGoblin).map((enemy) => enemy.id).toSet(),
          ids,
        );
        final before = _totalObser(run);
        final oldLoot = run.loot.length;
        for (final minion in run.enemies.where(_isGoblin).toList()) {
          _strike(run, minion);
        }
        expect(_totalObser(run), before);
        expect(run.loot.length, lessThanOrEqualTo(oldLoot));
        expect(run.level, level);
        expect(run.ascensionDust, dust);
        expect(run.bossRushActive, isTrue);
      }

      final last = _awaitRetinue(run);
      final before = _totalObser(run);
      _strike(run, _king(run));
      expect(run.bossRushActive, isTrue);
      expect(run.stageClear, isFalse);
      for (final minion in last) {
        _strike(run, minion);
      }
      expect(run.bossRushActive, isFalse);
      expect(run.stageClear, isTrue);
      expect(_totalObser(run), before);
      expect(run.level, level + 1);
      expect(run.ascensionDust, dust + 1);
      expect(run.toJson()['bossDefeats'], history);

      run = _resume(run, effects: effects);
      _seconds(run, 1);
      expect(run.hasBossRushGate, isFalse);
      expect(run.coopPortalOpen, isTrue);
      expect(_totalObser(run), before);
      expect(run.level, level + 1);
      expect(run.ascensionDust, dust + 1);
    });
  }

  test('ordinary summons and unrelated goblins keep their loot', () {
    final campaign = _arena(exploration: false)
      ..stageClear = false
      ..position = const Point(16, 11);
    _uncopiedKing(campaign);
    final normal = _awaitRetinue(campaign).first;
    final campaignObser = _totalObser(campaign);
    _strike(campaign, normal);
    expect(_totalObser(campaign) - campaignObser, greaterThanOrEqualTo(3));

    final rush = _rush();
    _awaitRetinue(rush);
    final neighboringMob = LiteEnemy(
      10121,
      LiteEnemyKind.goblinColtello,
      rush.position + const Point(1, 0),
      50,
    );
    rush.enemies.add(neighboringMob);
    final rushObser = _totalObser(rush);
    _strike(rush, neighboringMob);
    expect(_totalObser(rush) - rushObser, greaterThanOrEqualTo(3));
    expect(rush.bossRushActive, isTrue);
  });
}
