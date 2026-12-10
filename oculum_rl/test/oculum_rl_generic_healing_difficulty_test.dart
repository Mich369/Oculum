import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _guest = 'ospite';
const _enemyAt = Point<double>(22, 11);

LiteRun _run(LiteDifficulty difficulty, {bool coop = false, int seed = 241}) {
  final run =
      LiteRun(
          seed: seed,
          hero: LiteHero.duplicatore,
          weapon: LiteWeapon.guanti,
          difficulty: difficulty,
          explorationRoutes: false,
          playerCount: coop ? 2 : 1,
        )
        ..enemies.clear()
        ..fauna.clear()
        ..obstacles.clear();
  if (coop) {
    expect(
      run.addCoopFighter(
        _guest,
        'Ospite',
        LiteHero.duplicatore,
        LiteWeapon.guanti,
      ),
      isTrue,
    );
  }
  return run;
}

void _defeatSlime(LiteRun run) {
  final enemy = LiteEnemy(611, LiteEnemyKind.slime, _enemyAt, 30)..stunned = 1;
  run.enemies.add(enemy);
  run.projectiles.add(
    LiteProjectile(
      position: _enemyAt,
      direction: const Point(1, 0),
      speed: 8,
      remaining: 1,
      damage: 200,
      ownerCanHeal: true,
    ),
  );
  run.step(.01);
  expect(enemy.hp, 0);
}

void main() {
  for (final (difficulty, rest, drop) in const [
    (LiteDifficulty.moltoFacile, .48, .95),
    (LiteDifficulty.facile, .44, .85),
    (LiteDifficulty.medio, .38, .70),
    (LiteDifficulty.difficile, .30, .55),
    (LiteDifficulty.oculum, .24, .40),
  ]) {
    test('${difficulty.name}: rest remains personal and once per floor', () {
      final run = _run(difficulty, coop: true)
        ..stageClear = true
        ..hp = 10
        ..oculum = 0;
      run.position = run.restPosition;
      final guest = run.coopFighter(_guest)!
        ..position = run.restPosition
        ..hp = 10
        ..oculum = 0;

      expect(run.useRest(), isTrue);
      expect(run.hp, closeTo(10 + run.maxHp * rest, 1e-8));
      expect(run.oculum, run.maxOculum * .25);
      expect(guest.hp, 10);
      expect(run.useRest(guest), isTrue);
      expect(guest.hp, closeTo(10 + guest.maxHp * rest, 1e-8));
      expect(guest.oculum, guest.maxOculum * .25);
      final saved = LiteRun.fromJson(run.toJson());
      expect(saved.restUsed, isTrue);
      expect(saved.coopFighter(_guest)!.restUsed, isTrue);
    });

    test(
      '${difficulty.name}: a saved generic drop heals the nearest guest once',
      () {
        final run = _run(difficulty, coop: true)..hp = 25;
        run.coopFighter(_guest)!
          ..position = _enemyAt
          ..hp = 10;
        run.loot.add(LiteLoot(_enemyAt, LiteLootKind.healing, 10));
        final restored = LiteRun.fromJson(run.toJson());
        final guest = restored.coopFighter(_guest)!;
        expect(
          restored.setCoopControls(
            _guest,
            const Point(0, 0),
            _enemyAt,
            attack: false,
          ),
          isTrue,
        );
        restored.step(.01);
        restored.step(.01);
        expect(restored.hp, 25);
        expect(guest.hp, closeTo(10 + 10 * drop, 1e-8));
        expect(
          restored.loot.where((item) => item.kind == LiteLootKind.healing),
          isEmpty,
        );
      },
    );
  }

  test('a wounded connected guest can trigger a drop with a healthy host', () {
    final totals = <LiteDifficulty, int>{};
    for (final difficulty in LiteDifficulty.values) {
      var found = 0;
      for (var index = 0; index < 100; index++) {
        final run = _run(difficulty, coop: true, seed: 241 + index * 7919);
        final guest = run.coopFighter(_guest)!
          ..position = const Point(11, 11)
          ..hp = 8;
        expect(
          run.setCoopControls(
            _guest,
            const Point(0, 0),
            guest.position,
            attack: false,
          ),
          isTrue,
        );
        _defeatSlime(run);
        if (run.loot.any((item) => item.kind == LiteLootKind.healing)) found++;
      }
      totals[difficulty] = found;
    }
    expect(totals.values.last, greaterThan(0));
    for (var index = 1; index < totals.length; index++) {
      expect(
        totals.values.elementAt(index),
        lessThan(totals.values.elementAt(index - 1)),
      );
    }
  });

  test('a disconnected wounded guest does not trigger recovery drops', () {
    for (var index = 0; index < 30; index++) {
      final run = _run(
        LiteDifficulty.moltoFacile,
        coop: true,
        seed: 241 + index * 7919,
      );
      run.coopFighter(_guest)!.hp = 8;
      run.suspendCoopControls();
      _defeatSlime(run);
      expect(
        run.loot.where((item) => item.kind == LiteLootKind.healing),
        isEmpty,
      );
    }
  });
}
