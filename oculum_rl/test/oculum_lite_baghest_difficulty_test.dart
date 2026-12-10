import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _slice = 1 / 120;
const _target = Point<double>(14, 11);
const _bossAt = Point<double>(17, 11);
const _far = Point<double>(6, 11);
const _shield = 500.0;
const _floor = 8;

LiteRun _scene(
  LiteDifficulty difficulty, {
  bool guest = false,
  bool shock = false,
  bool seedChallenge = false,
}) {
  final run = LiteRun(
    seed: 67,
    enableSeed67Challenge: seedChallenge,
    enableSeed67Map: false,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    difficulty: difficulty,
    biome: LiteBiome.dungeon,
    playerCount: guest ? 2 : 1,
  )..stageClear = true;
  if (guest) {
    expect(
      run.addCoopFighter('ospite', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    run.coopFighters.single
      ..position = _target
      ..shield = _shield;
  }
  run
    ..stage = _floor
    ..position = run.secretCachePosition
    ..shield = _shield
    ..achievements.add('sala-segreta:$_floor')
    ..enemies.clear()
    ..obstacles.clear()
    ..fauna.clear()
    ..projectiles.clear();
  expect(run.challengeBaghest(), isTrue);
  run.enemies.removeWhere((enemy) => enemy.kind != LiteEnemyKind.baghest);
  run.enemies.single
    ..position = _bossAt
    ..cooldown = 0
    ..combatCycle = shock ? 0 : 1;
  run.position = guest ? _far : _target;
  return run;
}

void _step(LiteRun run, {bool guard = false}) {
  if (run.coopFighters.isEmpty) {
    run.setBlocking(guard);
  } else {
    expect(
      run.setCoopControls(
        'ospite',
        const Point(0, 0),
        _bossAt,
        attack: false,
        block: guard,
      ),
      isTrue,
    );
  }
  run.step(_slice);
}

void _until(LiteRun run, bool Function() condition, {bool guard = false}) {
  for (var frame = 0; frame < 360 && !condition(); frame++) {
    _step(run, guard: guard);
  }
  expect(condition(), isTrue);
}

Map<String, dynamic> _wire(LiteRun run) =>
    jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
        as Map<String, dynamic>;

double _recipientShield(LiteRun run) =>
    run.coopFighters.firstOrNull?.shield ?? run.shield;

double _recipientGuard(LiteRun run) =>
    run.coopFighters.firstOrNull?.blockResistance ?? run.blockResistance;

double get _floorScale => 1 + LiteRun.enemyDamageBonusAt(_floor) / 100;

void main() {
  for (final (difficulty, damageBonus, frequencyBonus) in const [
    (LiteDifficulty.moltoFacile, .05, .05),
    (LiteDifficulty.facile, .15, .10),
    (LiteDifficulty.medio, .30, .20),
    (LiteDifficulty.difficile, .50, .35),
    (LiteDifficulty.oculum, .75, .50),
  ]) {
    test('${difficulty.name} applies the Baghest table to both turns', () {
      for (final shock in [false, true]) {
        final run = _scene(difficulty, shock: shock);
        final boss = run.enemies.single;
        final warning = shock ? 1.12 : .68;
        _step(run);
        expect(boss.windup, warning);
        _until(run, () => !boss.attacking);
        final recovery = (2 + warning) / (1 + frequencyBonus) - warning;
        expect(boss.cooldown, closeTo(recovery, 1e-8));
        if (shock) {
          expect(run.gripRemaining(), 5);
          _until(run, () => run.shield < _shield);
          expect(
            _shield - run.shield,
            closeTo(
              6 * difficulty.enemyStrength * (1 + damageBonus) * _floorScale,
              1e-8,
            ),
          );
          expect(run.time, closeTo(1.44, _slice));
        } else {
          expect(run.projectiles, hasLength(5));
          expect(
            run.projectiles[2].damage,
            closeTo(
              boss.attackDamage *
                  .72 *
                  difficulty.enemyStrength *
                  (1 + damageBonus),
              1e-8,
            ),
          );
          expect(run.projectiles[2].speed, 10.8);
        }
      }
    });
  }

  test('a disconnected fighter keeps the grip without hurting the party', () {
    final run = _scene(LiteDifficulty.difficile, guest: true, shock: true);
    run.position = _target - const Point<double>(4, 0);
    _step(run);
    _until(run, () => !run.enemies.single.attacking);
    expect(run.gripRemaining(run.coopFighters.single), 5);
    run.enemies.single.cooldown = 100;
    run.suspendCoopControls();

    final restored = LiteRun.fromJson(_wire(run));
    final guest = restored.coopFighters.single;
    expect(guest.connected, isFalse);
    expect(restored.gripRemaining(guest), 5);
    for (var frame = 0; frame < 110; frame++) {
      restored.step(_slice);
    }
    expect(restored.shield, _shield);
    expect(guest.shield, _shield);
    expect(restored.gripRemaining(guest), 5);

    _until(restored, () => restored.shield < _shield);
    expect(guest.connected, isTrue);
    expect(
      _shield - restored.shield,
      closeTo(10 * 1.20 * 1.50 * _floorScale, 1e-8),
    );
    for (var strike = 0; strike < 5; strike++) {
      expect(restored.shakeRedGrip(guest), isTrue);
    }
    expect(restored.gripRemaining(guest), 0);
  });

  for (final guest in [false, true]) {
    test('Baghest fan stacks seed 67 once after reload (guest: $guest)', () {
      const difficulty = LiteDifficulty.difficile;
      for (final challenge in [false, true]) {
        final run = _scene(difficulty, guest: guest, seedChallenge: challenge);
        _step(run);
        final windup = LiteRun.fromJson(_wire(run));
        final boss = windup.enemies.single;
        expect(boss.windup, .68);
        _until(windup, () => !boss.attacking);
        final release = LiteRun.fromJson(_wire(windup));
        expect(release.projectiles, hasLength(5));
        expect(release.enemies.single.cooldown, boss.cooldown);
        final damage =
            boss.attackDamage * .72 * 1.20 * 1.50 * (challenge ? 1.25 : 1);
        expect(release.projectiles[2].damage, closeTo(damage, 1e-8));
        _until(release, () => _recipientShield(release) < _shield);
        expect(
          _shield - _recipientShield(release),
          closeTo(damage * _floorScale, 1e-8),
        );
        if (guest) expect(release.shield, _shield);
      }
    });

    test('Baghest fan still meets guard and protection (guest: $guest)', () {
      final run = _scene(LiteDifficulty.oculum, guest: guest);
      _step(run);
      _until(run, () => !run.enemies.single.attacking);
      final damage = run.projectiles[2].damage * _floorScale;
      final frame = _wire(run);
      final guarded = LiteRun.fromJson(frame);
      final resistance = _recipientGuard(guarded);
      _until(guarded, () => _recipientGuard(guarded) < resistance, guard: true);
      expect(resistance - _recipientGuard(guarded), closeTo(damage, 1e-8));
      expect(_recipientShield(guarded), _shield);
      if (guest) {
        (frame['fighters'] as List).single['protection'] = 5;
      } else {
        frame['invulnerability'] = 5;
      }
      final protected = LiteRun.fromJson(frame);
      _until(protected, () => protected.projectiles.length < 5);
      expect(_recipientShield(protected), _shield);
      expect(_recipientGuard(protected), resistance);
    });

    test('Baghest grip preserves the relay after reload (guest: $guest)', () {
      final run = _scene(
        LiteDifficulty.oculum,
        guest: true,
        shock: true,
        seedChallenge: true,
      );
      final other = _target - const Point<double>(4, 0);
      run.position = guest ? other : _target;
      run.coopFighters.single.position = guest ? _target : other;
      _step(run);
      _until(run, () => !run.enemies.single.attacking);
      final restored = LiteRun.fromJson(_wire(run));
      final fighter = restored.coopFighters.single;
      expect(restored.gripRemaining(guest ? fighter : null), 5);
      expect(restored.gripRemaining(guest ? null : fighter), 0);
      double relayShield() => guest ? restored.shield : fighter.shield;
      _until(restored, () => relayShield() < _shield);
      expect(
        _shield - relayShield(),
        closeTo(10 * 1.45 * 1.75 * 1.25 * _floorScale, 1e-8),
      );
      expect(guest ? fighter.shield : restored.shield, _shield);
    });
  }
}
