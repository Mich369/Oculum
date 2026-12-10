import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void main() {
  test('Lusier shields absorb the life fraction once per enemy and salvo', () {
    const origin = Point<double>(5.05, 11);
    const target = Point<double>(7.05, 11);
    final run = LiteRun(
      seed: 251,
      biome: LiteBiome.campo,
      hero: LiteHero.lusierTre,
      weapon: LiteWeapon.spadaScudo,
      explorationRoutes: true,
      suspendedRoutes: false,
    );
    final enemy = LiteEnemy(8800, LiteEnemyKind.eliteLunare, target, 750)
      ..cooldown = 0
      ..stunned = 2
      ..erratoWard = 200;
    run
      ..position = origin
      ..obstacles.clear()
      ..fauna.clear()
      ..projectiles.clear()
      ..enemies.clear()
      ..enemies.add(enemy);

    void launch(int salvo, {bool ignites = false}) {
      final card = LiteProjectile(
        position: origin,
        direction: const Point(1, 0),
        speed: 20,
        remaining: 5,
        damage: 20,
        magic: true,
        ignites: ignites,
        kind: LiteProjectileKind.cartaLusier,
      )..lusierVolley = salvo;
      run.projectiles.add(card);
      for (var tick = 0; tick < 40 && run.projectiles.contains(card); tick++) {
        run.step(.016);
      }
      expect(card.hit, contains(enemy.id));
    }

    launch(70001);
    final first = (life: enemy.hp, shield: enemy.erratoWard);
    // The test reproduces actual consumption on a rejected second card,
    // even independently of whether the first card used the new base amount.
    launch(70001, ignites: true);
    expect((life: enemy.hp, shield: enemy.erratoWard), first);
    expect(enemy.conditions.remaining(LiteCondition.ustione), 0);
    expect(first.life, closeTo(562.5, 1e-7));
    expect(first.shield, closeTo(12.5, 1e-7));

    launch(70002);
    expect(enemy.hp, closeTo(200, 1e-7));
    expect(enemy.erratoWard, 0);
  });
}
