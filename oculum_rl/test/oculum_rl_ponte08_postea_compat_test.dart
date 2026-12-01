import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void main() {
  test('one checkpoint keeps the pending Stareyes wave and the personal Raysertch discount', () {
    const aim = Point<double>(15, 11);
    final run =
        LiteRun(
            seed: 251,
            hero: LiteHero.evasore,
            weapon: LiteWeapon.stareyes,
            playerCount: 2,
          )
          ..position = const Point(10, 11)
          ..obstacles.clear()
          ..enemies.clear();
    run.enemies.add(
      LiteEnemy(903, LiteEnemyKind.slime, aim, 2000)..stunned = 60,
    );
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    run.carryRaysertchVictory(true);
    for (var hit = 0; hit < 2; hit++) {
      expect(run.attack(aim), isTrue);
      for (var tick = 0; tick < 12; tick++) {
        run.step(.05);
      }
    }
    expect(run.stareyesWaves, isEmpty);
    final snapshot = run.toJson(includeEffects: true);
    expect((snapshot['supplies'] as Map)['stareyesSwings'], 2);
    expect((snapshot['supplies'] as Map)['raysertchScientistVictory'], isTrue);
    final resumed = LiteRun.fromJson(
      jsonDecode(jsonEncode(snapshot)) as Map<String, dynamic>,
    );
    expect(resumed.raysertchPrice(), 42);
    expect(resumed.raysertchPrice(resumed.coopFighters.single), 60);
    expect(resumed.attack(aim), isTrue);
    expect(resumed.stareyesWaves, hasLength(3));
  });
}
