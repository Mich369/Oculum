import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _guest = 'ospite';
const _target = Point<double>(14, 11);
const _tick = 1 / 120;

LiteRun _arena(LiteDifficulty difficulty, {required bool guest}) {
  final run =
      LiteRun(
          seed: 241,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          difficulty: difficulty,
          playerCount: guest ? 2 : 1,
          explorationRoutes: false,
        )
        ..position = guest ? const Point(5, 5) : _target
        ..obstacles.clear()
        ..enemies.clear()
        ..fauna.clear();
  run.enemies.add(
    LiteEnemy(601, LiteEnemyKind.slime, const Point(25, 15), 100)..stunned = 12,
  );
  if (guest) {
    expect(
      run.addCoopFighter(_guest, 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    run.coopFighter(_guest)!.position = _target;
    run.setCoopControls(_guest, const Point(0, 0), _target, attack: false);
  }
  return run;
}

void _hit(LiteRun run) {
  run.projectiles.add(
    LiteProjectile(
      position: _target,
      direction: const Point(1, 0),
      speed: 8,
      remaining: .15,
      damage: 10,
      fromEnemy: true,
    ),
  );
  run.step(_tick);
}

void _advance(LiteRun run, double seconds) {
  while (seconds > 1e-9) {
    final slice = min(seconds, .1);
    if (run.coopFighter(_guest) != null) {
      run.setCoopControls(_guest, const Point(0, 0), _target, attack: false);
    }
    run.step(slice);
    seconds -= slice;
  }
}

void main() {
  for (final (difficulty, window) in const [
    (LiteDifficulty.moltoFacile, 1.80),
    (LiteDifficulty.facile, 1.65),
    (LiteDifficulty.medio, 1.45),
    (LiteDifficulty.difficile, 1.10),
    (LiteDifficulty.oculum, .70),
  ]) {
    for (final guest in [false, true]) {
      for (final shielded in [false, true]) {
        test(
          '${difficulty.name} hit window: guest=$guest shield=$shielded',
          () {
            final run = _arena(difficulty, guest: guest);
            (double, double) health(LiteRun world) {
              final fighter = guest ? world.coopFighter(_guest) : null;
              return (fighter?.hp ?? world.hp, fighter?.shield ?? world.shield);
            }

            if (shielded) {
              if (guest) {
                run.coopFighter(_guest)!.shield = 30;
              } else {
                run.shield = 30;
              }
            }
            final before = health(run);
            _hit(run);
            final after = health(run);
            expect(
              after,
              shielded
                  ? (before.$1, before.$2 - 10)
                  : (before.$1 - 10, before.$2),
            );
            final seconds = shielded ? window / 2 : window;

            // Exercise the same timer from the persisted solo or co-op frame.
            final restored = LiteRun.fromJson(
              run.toJson(includeEffects: guest),
            );
            bool protected() => guest
                ? restored.coopFighter(_guest)!.protected
                : restored.invulnerable;
            expect(protected(), isTrue);
            _advance(restored, seconds - .04);
            _hit(restored);
            expect(health(restored), after);
            expect(protected(), isTrue);
            _advance(restored, .05);
            restored.projectiles.clear();
            expect(protected(), isFalse);
            _hit(restored);
            expect(health(restored), isNot(after));
          },
        );
      }
    }
  }
}
