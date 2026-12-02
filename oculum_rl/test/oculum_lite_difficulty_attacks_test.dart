import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _slice = 1 / 120;
const _player = Point<double>(8, 11);
const _attacker = Point<double>(13, 11);
const _initialShield = 500.0;

LiteRun _arena(LiteDifficulty difficulty, int floor, {bool guest = false}) {
  final run =
      LiteRun(
          seed: 251,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          difficulty: difficulty,
          playerCount: guest ? 2 : 1,
        )
        ..enemies.clear()
        ..fauna.clear()
        ..obstacles.clear()
        ..projectiles.clear()
        ..position = _player
        ..shield = _initialShield;
  if (guest) {
    run.stageClear = true;
    expect(
      run.addCoopFighter('ospite', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    run.stageClear = false;
    run.position = _player - const Point<double>(5, 0);
    run.coopFighters.single
      ..position = _player
      ..shield = _initialShield;
    expect(
      run.setCoopControls('ospite', const Point(0, 0), _attacker, attack: false),
      isTrue,
    );
  }
  run.stage = floor;
  return run;
}

LiteEnemy _spawn(
  LiteRun run,
  LiteEnemyKind kind, {
  Point<double> at = _attacker,
}) {
  final enemy = LiteEnemy(1220, kind, at, 1000)..cooldown = 0;
  run.enemies.add(enemy);
  return enemy;
}

void _until(LiteRun run, bool Function() condition) {
  for (var frame = 0; frame < 360 && !condition(); frame++) {
    run.step(_slice);
  }
  expect(condition(), isTrue);
}

void main() {
  for (final (difficulty, damageBonus, frequencyBonus) in const [
    (LiteDifficulty.moltoFacile, .05, .05),
    (LiteDifficulty.facile, .15, .10),
    (LiteDifficulty.medio, .30, .20),
    (LiteDifficulty.difficile, .50, .35),
    (LiteDifficulty.oculum, .75, .50),
  ]) {
    test(
      '${difficulty.name} applies each bonus once with the same warning',
      () {
        const baseWarning = .72;
        const baseRecovery = 2.2;
        final run = _arena(difficulty, 1);
        final enemy = _spawn(run, LiteEnemyKind.ragnoSaldatore);
        run.step(_slice);
        expect(enemy.windup, baseWarning);
        _until(run, () => !enemy.attacking);
        final shot = run.projectiles.single;
        final baseDamage = enemy.attackDamage * difficulty.enemyStrength;
        final increasedDamage = baseDamage * (1 + damageBonus);
        expect(shot.damage, closeTo(increasedDamage, 1e-8));
        final expectedCycle =
            (baseWarning + baseRecovery) / (1 + frequencyBonus);
        expect(enemy.cooldown + baseWarning, closeTo(expectedCycle, 1e-8));
        expect(run.shield, _initialShield);
        _until(run, () => run.shield < _initialShield);
        expect(_initialShield - run.shield, closeTo(increasedDamage, 1e-8));
      },
    );
  }

  test('a guest receives the same floor-scaled strike as the host', () {
    const floor = 8;
    for (final isGuest in [false, true]) {
      final run = _arena(LiteDifficulty.difficile, floor, guest: isGuest);
      final enemy = _spawn(run, LiteEnemyKind.ragnoSaldatore);
      double shield() => isGuest ? run.coopFighters.single.shield : run.shield;
      run.step(_slice);
      _until(run, () => shield() < _initialShield);
      final attackScale = 1 + .12 * (floor - 1);
      final recipientScale = 1 + LiteRun.enemyDamageBonusAt(floor) / 100;
      final challengeScale =
          1 + LiteRun.challengeBonus(floor, enemy.kind).damage / 100;
      final damage =
          enemy.attackDamage *
          1.2 *
          1.5 *
          attackScale *
          challengeScale *
          recipientScale;
      expect(_initialShield - shield(), closeTo(damage, 1e-8));
      if (isGuest) expect(run.shield, _initialShield);
    }
  });

  test('the Goblin projectile still caps direct damage at seven', () {
    final run = _arena(LiteDifficulty.oculum, 8);
    final enemy = _spawn(run, LiteEnemyKind.goblinFango);
    run.step(_slice);
    expect(enemy.windup, .78);
    _until(run, () => run.shield < _initialShield);
    expect(_initialShield - run.shield, closeTo(7, 1e-8));
  });

  test('Arconte keeps the full warning and a response window in phase two', () {
    const floor = 24;
    final run = _arena(LiteDifficulty.oculum, floor);
    final enemy = _spawn(run, LiteEnemyKind.arconte, at: const Point(10, 11))
      ..hp = 500;
    run.step(_slice);
    expect(enemy.archonPhase, 2);
    expect(enemy.archonAttack, LiteArchonAttack.fault);
    expect(enemy.windup, 1.12);
    _until(run, () => !enemy.attacking);
    expect(enemy.cooldown, .45);
    final expected =
        34 *
        1.45 *
        1.75 *
        (1 + LiteRun.challengeBonus(floor, enemy.kind).damage / 100) *
        (1 + LiteRun.enemyDamageBonusAt(floor) / 100);
    expect(_initialShield - run.shield, closeTo(expected, 1e-8));

    final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(restored.enemies.single.cooldown, .45);
    restored.step(.25);
    expect(restored.enemies.single.cooldown, closeTo(.20, 1e-8));
    expect(restored.enemies.single.attacking, isFalse);
  });
}
