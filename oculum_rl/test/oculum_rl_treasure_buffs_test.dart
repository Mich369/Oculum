import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _hostWith(List<Object> effects) {
  final run = LiteRun(
    seed: 251,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.guanti,
    biome: LiteBiome.campo,
    explorationRoutes: true,
    suspendedRoutes: true,
  );
  return LiteRun.fromJson({
    ...run.toJson(),
    'supplies': {'rareFloorBuffs': effects},
  });
}

void main() {
  test('normal damage spends the treasure ward before the finite shield', () {
    final run = _hostWith(['scudoOculum', 20])..shield = 6;
    final life = run.hp;
    run.position = run.suspendedTrapSites.first;
    run.step(.02);
    expect(run.hp, life);
    expect(run.shield, 6);
    expect(run.floorOculumWard(), closeTo(10, .01));

    final restored = LiteRun.fromJson(run.toJson());
    expect(restored.floorOculumWard(), closeTo(10, .01));
    restored.step(.02);
    expect(restored.floorOculumWard(), closeTo(10, .01));

    restored
      ..position = restored.portalPosition
      ..stageClear = true
      ..eliteDefeated = true;
    expect(restored.advance(), isTrue);
    expect(restored.floorOculumWard(), 20);
  });

  test('treasure speed, cadence, damage and defense affect play', () {
    final boosted = _hostWith(['movimento', 'cadenza', 'danno', 'difesa']);
    final plain = _hostWith([]);
    final start = plain.position;
    for (final run in [plain, boosted]) {
      run.advanceFrame(.10, move: const Point(1, 0));
    }
    expect(
      boosted.position.distanceTo(start),
      greaterThan(plain.position.distanceTo(start)),
    );
    expect(
      boosted.attributeAttackSpeed(),
      closeTo(plain.attributeAttackSpeed() * 1.10, .0001),
    );

    const from = Point<double>(18, 27);
    final hpLeft = <double>[];
    for (final run in [plain, boosted]) {
      run
        ..position = from
        ..enemies.clear()
        ..obstacles.clear();
      final target = LiteEnemy(
        200,
        LiteEnemyKind.slime,
        from + const Point(.8, 0),
        100,
      );
      target.stunned = 1;
      run.enemies.add(target);
      expect(run.attack(target.position), isTrue);
      run.advanceFrame(.20);
      run.advanceFrame(.20);
      hpLeft.add(target.hp);
      expect(hpLeft.last, lessThan(100));
    }
    expect(hpLeft.last, lessThan(hpLeft.first));

    for (final run in [plain, boosted]) {
      run
        ..shield = 0
        ..position = run.suspendedTrapSites.first;
      run.step(.02);
    }
    expect(boosted.hp, greaterThan(plain.hp));
  });
}
