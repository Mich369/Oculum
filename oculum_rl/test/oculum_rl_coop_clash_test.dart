import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _fightingPosition = Point<double>(16, 11);
const _spectatorPosition = Point<double>(8, 11);
const _enemyPosition = Point<double>(17, 11);
const _still = Point<double>(0, 0);

(LiteRun, LiteCoopFighter, LiteEnemy) _duel(
  LiteWeapon weapon, {
  bool guestFights = true,
}) {
  final run =
      LiteRun(seed: 241, hero: LiteHero.evasore, weapon: weapon, playerCount: 2)
        ..obstacles.clear()
        ..fauna.clear()
        ..enemies.clear()
        ..position = guestFights ? _spectatorPosition : _fightingPosition;
  expect(
    run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, weapon),
    isTrue,
  );
  final guest = run.coopFighter('guest')!
    ..position = guestFights ? _fightingPosition : _spectatorPosition;
  final enemy = LiteEnemy(801, LiteEnemyKind.slime, _enemyPosition, 200);
  run.enemies.add(enemy);
  expect(
    run.setCoopControls('guest', _still, enemy.position, attack: false),
    isTrue,
  );
  return (run, guest, enemy);
}

void _waitForWindup(LiteRun run, LiteEnemy enemy, double remaining) {
  for (var frame = 0; frame < 250; frame++) {
    if (enemy.windup > 0 && enemy.windup <= remaining) break;
    run.step(.008);
  }
  expect(enemy.windup, inExclusiveRange(0, remaining + .00001));
}

void _retreat(LiteRun run) {
  for (var frame = 0; frame < 26; frame++) {
    run.step(.01);
  }
}

int _clashCount(LiteRun run) => run.combatImpacts
    .where((impact) => impact.target == LiteImpactTarget.clash)
    .length;

void main() {
  test('host and guest sword strikes cancel the same Slime attack', () {
    for (final guestFights in [false, true]) {
      final (run, guest, enemy) = _duel(
        LiteWeapon.spadaScudo,
        guestFights: guestFights,
      );
      _waitForWindup(run, enemy, .095);
      final hostLife = (run.hp, run.shield);
      final guestLife = (guest.hp, guest.shield);
      final enemyLife = enemy.hp;
      final move = guestFights ? const Point<double>(0, .35) : _still;
      final accepted = guestFights
          ? run.setCoopControls(
              'guest',
              move,
              enemy.position,
              attack: true,
              block: true,
            )
          : run.attack(enemy.position);
      expect(accepted, isTrue);
      run.step(.01);
      final actor = guestFights ? guest.id : 0;
      expect(_clashCount(run), 1);
      expect(run.burstTraceFor(actor)?.kind, LiteBurstKind.clash);
      expect(run.burstTraceFor(-enemy.id)?.kind, LiteBurstKind.clash);
      expect(enemy.windup, 0);
      expect(guestFights ? guest.protected : run.intangible, isTrue);
      expect(guestFights ? guest.clashDashing : run.clashDashing, isTrue);
      expect(enemy.clashRemaining, greaterThan(0));
      if (guestFights) {
        expect(guest.blocking, isTrue);
        expect(guest.movement, move);
        expect(run.clashDashing, isFalse);
        expect(run.position, _spectatorPosition);
      }

      for (final includeEffects in [false, true]) {
        final restored = LiteRun.fromJson(
          jsonDecode(jsonEncode(run.toJson(includeEffects: includeEffects)))
              as Map<String, dynamic>,
        );
        final copy = restored.coopFighter('guest')!;
        expect(guestFights ? copy.clashDashing : restored.clashDashing, isTrue);
        expect(guestFights ? copy.protected : restored.intangible, isTrue);
        expect(restored.enemies.single.clashRemaining, enemy.clashRemaining);
        if (includeEffects) {
          expect(restored.burstTraceFor(actor)?.kind, LiteBurstKind.clash);
          expect(restored.burstTraceFor(-enemy.id)?.kind, LiteBurstKind.clash);
          if (guestFights) expect(copy.blocking, isTrue);
        }
        _retreat(restored);
        expect(
          guestFights ? copy.position.x : restored.position.x,
          lessThan(_fightingPosition.x - 1),
        );
        expect(
          restored.enemies.single.position.x,
          greaterThan(_enemyPosition.x + 1),
        );
        expect(guestFights ? copy.protected : restored.intangible, isFalse);
        expect(
          guestFights ? copy.clashDashing : restored.clashDashing,
          isFalse,
        );
        expect(restored.enemies.single.clashRemaining, 0);
        expect(restored.enemies.single.hp, enemyLife);
        expect((copy.hp, copy.shield), guestLife);
      }

      _retreat(run);
      expect((run.hp, run.shield), hostLife);
      expect((guest.hp, guest.shield), guestLife);
      expect(enemy.hp, enemyLife);
      expect(_clashCount(run), 1);
    }
  });

  test('enemy-first impact cancels a charged guest melee strike', () {
    final (run, guest, enemy) = _duel(LiteWeapon.guanti);
    final charge = guest.weapon.chargeSeconds / run.attributeAttackSpeed(guest);
    _waitForWindup(run, enemy, charge - .045);
    final guestLife = (guest.hp, guest.shield);
    final enemyLife = enemy.hp;
    expect(
      run.setCoopControls('guest', _still, enemy.position, attack: true),
      isTrue,
    );
    run.step(.008);
    expect(guest.preparingAttack, isTrue);
    for (var frame = 0; frame < 80 && !guest.clashDashing; frame++) {
      run.step(.008);
    }
    expect(guest.clashDashing, isTrue);
    expect(guest.preparingAttack, isFalse);
    expect(guest.protected, isTrue);
    expect(enemy.clashRemaining, greaterThan(0));
    _retreat(run);
    expect((guest.hp, guest.shield), guestLife);
    expect(enemy.hp, enemyLife);
    expect(_clashCount(run), 1);
  });

  test('a guest melee impact outside the window deals normal damage', () {
    final (run, guest, enemy) = _duel(LiteWeapon.spadaScudo);
    _waitForWindup(run, enemy, .25);
    expect(enemy.windup, greaterThan(.15));
    expect(
      run.setCoopControls('guest', _still, enemy.position, attack: true),
      isTrue,
    );
    run.step(.01);
    expect(_clashCount(run), 0);
    expect(guest.clashDashing, isFalse);
    expect(enemy.hp, lessThan(enemy.maxHp));
  });

  test('a wall between the blades prevents the guest clash', () {
    final (run, guest, enemy) = _duel(LiteWeapon.spadaScudo);
    _waitForWindup(run, enemy, .095);
    run.obstacles.add(LiteObstacle(16.45, 10.5, .1, 1));
    expect(
      run.setCoopControls('guest', _still, enemy.position, attack: true),
      isTrue,
    );
    run.step(.01);
    expect(_clashCount(run), 0);
    expect(guest.clashDashing, isFalse);
    expect(enemy.hp, enemy.maxHp);
  });
}
