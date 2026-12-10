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
      run.setCoopControls(
        'ospite',
        const Point(0, 0),
        _attacker,
        attack: false,
      ),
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

  for (final (difficulty, damageBonus, frequency) in const [
    (LiteDifficulty.facile, 1.15, 1.10),
    (LiteDifficulty.oculum, 1.75, 1.50),
  ]) {
    test(
      '${difficulty.name} applies boss damage and recovery to Postea specials',
      () {
        const floor = 8;
        final chickenRun = _arena(difficulty, floor);
        final chicken = _spawn(chickenRun, LiteEnemyKind.megaPolloBionico);
        const opening = LiteMegaPolloAttack.raffica;
        chickenRun.step(_slice);
        expect(chicken.megaPolloCue?.attack, opening);
        expect(chicken.windup, opening.windup);
        _until(chickenRun, () => !chicken.attacking);
        expect(
          chickenRun.projectiles.where((shot) => shot.fromEnemy),
          hasLength(9),
        );
        final strength = difficulty.enemyStrength * damageBonus;
        final challenge =
            1 + LiteRun.challengeBonus(floor, chicken.kind).damage / 100;
        expect(
          chickenRun.projectiles.first.damage,
          closeTo(opening.damage * strength * challenge, 1e-8),
        );
        expect(
          chicken.cooldown,
          closeTo(
            max(.45, (opening.windup + 1.16) / frequency - opening.windup),
            1e-8,
          ),
        );

        final labRun = _arena(difficulty, floor);
        final scientist = _spawn(
          labRun,
          LiteEnemyKind.scienziatoPazzo,
          at: const Point(10, 11),
        );
        const punch = LitePosteaScientistAttack.pugno;
        labRun.step(_slice);
        expect(scientist.scientistCue?.attack, punch);
        expect(scientist.windup, punch.windup);
        _until(labRun, () => !scientist.attacking);
        final scientistChallenge =
            1 + LiteRun.challengeBonus(floor, scientist.kind).damage / 100;
        final recipient = 1 + LiteRun.enemyDamageBonusAt(floor) / 100;
        expect(
          _initialShield - labRun.shield,
          closeTo(
            punch.damage * strength * scientistChallenge * recipient,
            1e-8,
          ),
        );
        expect(
          scientist.cooldown,
          closeTo(
            max(.45, (punch.windup + .92) / frequency - punch.windup) * .76,
            1e-8,
          ),
        );
      },
    );

    test('${difficulty.name} scales one contact hit per Divoramitu leap', () {
      const floor = 8;
      final run = _arena(difficulty, floor);
      final beast = _spawn(
        run,
        LiteEnemyKind.divoramituBoss,
        at: const Point(10, 11),
      );
      final burrow = beast.burrow!..delay = 0;
      run.step(_slice);
      expect(burrow.warning, .82);
      expect(run.shield, _initialShield);
      _until(run, () => burrow.exposed);
      _until(run, () => !burrow.exposed);
      final challenge =
          1 + LiteRun.challengeBonus(floor, beast.kind).damage / 100;
      final recipient = 1 + LiteRun.enemyDamageBonusAt(floor) / 100;
      final hit =
          beast.attackDamage *
          difficulty.enemyStrength *
          damageBonus *
          challenge *
          1.15 *
          recipient;
      expect(_initialShield - run.shield, closeTo(hit, 1e-8));
      expect(
        burrow.delay,
        closeTo(max(.45, (1.58 + 1.35) / frequency - 1.58), 1e-8),
      );
    });
  }

  test(
    'Segugio keeps three warnings and counts their full cycle in recovery',
    () {
      final run = _arena(LiteDifficulty.facile, 8);
      final chicken = _spawn(run, LiteEnemyKind.megaPolloBionico)
        ..combatCycle = 3;
      run.step(_slice);
      const segugio = LiteMegaPolloAttack.segugio;
      expect(chicken.megaPolloCue?.attack, segugio);
      expect(chicken.windup, segugio.windup);
      for (final wave in [2, 3]) {
        _until(run, () => chicken.megaPolloCue?.segugioWave == wave);
        expect(chicken.megaPolloCue?.currentWindup, .60);
      }
      _until(run, () => !chicken.attacking);
      const action = .86 + 2 * .60;
      expect(chicken.cooldown, closeTo((action + 1.16) / 1.10 - action, 1e-8));
    },
  );

  test(
    'Divoramitu recovery keeps a longer warning across checkpoint and frame',
    () {
      final run = _arena(LiteDifficulty.facile, 8);
      final beast = _spawn(
        run,
        LiteEnemyKind.divoramituBoss,
        at: const Point(25, 11),
      );
      final burrow = beast.burrow!..delay = 0;
      run.step(_slice);
      final warning = burrow.warning;
      expect(warning, greaterThan(.82));
      _until(run, () => burrow.exposed);
      final checkpoint = LiteRun.fromJson(run.toJson());
      final frame = LiteRun.fromJson(run.toJson(includeEffects: true));
      final oldFrame = run.toJson();
      final oldEnemy = (oldFrame['enemies'] as List).single as Map;
      (oldEnemy['burrow'] as Map).remove('warningDuration');
      final legacy = LiteRun.fromJson(oldFrame);
      final action = warning + .76;
      for (final world in [run, checkpoint, frame, legacy]) {
        final restored = world.enemies.single.burrow!;
        _until(world, () => !restored.exposed);
        final duration = identical(world, legacy) ? .82 + .76 : action;
        expect(
          restored.delay,
          closeTo((duration + 1.35) / 1.10 - duration, 1e-8),
        );
      }
    },
  );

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
