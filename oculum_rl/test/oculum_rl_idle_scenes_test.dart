import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const right = Point<double>(1, 0);
const aim = Point<double>(19, 11);

LiteRun runOf(LiteHero hero, {bool tactical = false, int players = 1}) =>
    LiteRun(
        seed: 251,
        hero: hero,
        weapon: LiteWeapon.doppieLame,
        playerCount: players,
        assassinTactical: tactical,
      )
      ..position = const Point(14, 11)
      ..obstacles.clear()
      ..fauna.clear()
      ..enemies.clear()
      ..enemies.add(
        LiteEnemy(400, LiteEnemyKind.costrutto, const Point(29, 19), 900)
          ..stunned = 40,
      );

void frames(
  LiteRun run,
  double seconds, {
  Point<double> move = const Point(0, 0),
}) {
  final count = (seconds * 60).ceil();
  for (var i = 0; i < count; i++) {
    run.advanceFrame(seconds / count, move: move);
  }
}

void main() {
  test('idle waits six seconds, keeps the game running and wakes on input', () {
    final run = runOf(LiteHero.vampiro);
    frames(run, 5.95);
    expect(run.idleSceneAge(0), isNull);
    frames(run, .10);
    expect(run.idleSceneAge(0), isNotNull);
    expect(run.time, greaterThan(5));
    run.attack(aim);
    expect(run.idleSceneAge(0), isNull);
    frames(run, .70); // Let the two-blade lunge and follow-up settle.
    frames(run, 6.1);
    expect(run.idleSceneAge(0), isNotNull);
    frames(run, .05, move: right);
    expect(run.idleSceneAge(0), isNull);
  });

  test('co-op idle and camouflage belong to the right actor', () {
    final run = runOf(LiteHero.cavaliereLunare, players: 2);
    run.addCoopFighter(
      'assassin',
      'Ospite',
      LiteHero.assassino,
      LiteWeapon.doppieLame,
    );
    final guest = run.coopFighter('assassin')!;
    for (var i = 0; i < 75; i++) {
      run.setCoopControls('assassin', const Point(0, 0), aim, attack: false);
      run.advanceFrame(.09);
    }
    expect(run.idleAssassinInvisible(guest.id), isTrue);
    expect(run.idleSceneAge(0), isNotNull);
    final frame = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(frame.idleAssassinInvisible(guest.id), isTrue);
    expect(LiteRun.fromJson(run.toJson()).idleSceneAge(0), isNull);
    run.setCoopControls(
      'assassin',
      right,
      aim,
      attack: false,
      assassinBox: true,
    );
    expect(run.idleAssassinInvisible(guest.id), isFalse);
    expect(guest.assassinBoxActive, isTrue);
    expect(run.assassinBoxActive, isFalse);
    expect(run.idleSceneAge(0), isNotNull);
  });

  for (final coop in [false, true]) {
    test('Rasvyr cannot target idle Assassin camouflage (co-op: $coop)', () {
      const camouflagedAt = Point<double>(22, 8);
      const rasvyrAt = Point<double>(24, 8);
      final run = coop
          ? runOf(LiteHero.cavaliereLunare, players: 2)
          : runOf(LiteHero.assassino);
      if (!coop) run.position = camouflagedAt;
      if (coop) {
        expect(
          run.addCoopFighter(
            'assassin',
            'Ospite',
            LiteHero.assassino,
            LiteWeapon.doppieLame,
          ),
          isTrue,
        );
        run.coopFighter('assassin')!.position = camouflagedAt;
      }
      final guest = run.coopFighter('assassin');
      void tick([Point<double> move = const Point(0, 0)]) {
        if (coop) {
          expect(
            run.setCoopControls('assassin', move, rasvyrAt, attack: false),
            isTrue,
          );
        }
        run.advanceFrame(1 / 120, move: coop ? const Point(0, 0) : move);
      }

      for (var frame = 0; frame < 760; frame++) {
        tick();
      }
      final actor = guest?.id ?? 0;
      expect(run.idleAssassinInvisible(actor), isTrue);
      final enemy = LiteEnemy(6100, LiteEnemyKind.rasvyr, rasvyrAt, 120)
        ..cooldown = 0;
      run.enemies
        ..clear()
        ..add(enemy);
      final health = guest?.hp ?? run.hp;
      for (var frame = 0; frame < 100; frame++) {
        tick();
        expect(enemy.attackTarget, isNot(camouflagedAt));
      }
      expect(guest?.hp ?? run.hp, health);
      expect(run.idleAssassinInvisible(actor), isTrue);

      enemy
        ..position = rasvyrAt
        ..cooldown = 0;
      tick(right);
      expect(run.idleAssassinInvisible(actor), isFalse);
      expect(enemy.attackTarget, guest?.position ?? run.position);
      expect(enemy.windup, greaterThan(0));
    });
  }

  test(
    'forged pistol spends exactly 12 shots, preserves ammunition and reloads',
    () {
      final initial = runOf(LiteHero.assassino, tactical: true);
      expect(initial.pistolCapacity(), 1);
      initial.supply.restore({
        'forge': {'pistolaRicognitore': 12},
      });
      expect(initial.pistolCapacity(), 12);
      initial.setAttackHeld(true);
      var ticks = 0;
      while (!initial.pistolReloading() && ticks < 180) {
        initial.advanceFrame(1 / 60);
        ticks++;
      }
      initial.setAttackHeld(false);
      expect(initial.pistolRounds(), 0);
      expect(initial.pistolReloading(), isTrue);
      expect(ticks, inInclusiveRange(70, 145));
      final checkpoint = LiteRun.fromJson(initial.toJson());
      expect(checkpoint.pistolRounds(), 0);
      expect(checkpoint.attack(aim), isFalse);
      frames(checkpoint, 1.2);
      expect(checkpoint.pistolRounds(), 12);
      expect(checkpoint.attack(aim), isTrue);
      expect(checkpoint.pistolRounds(), 11);
    },
  );
}
