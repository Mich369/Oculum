import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _origin = Point<double>(17, 11);

void main() {
  for (final kind in [
    LiteEnemyKind.baghest,
    LiteEnemyKind.megaPolloBionico,
    LiteEnemyKind.scienziatoPazzo,
  ]) {
    test('${kind.name} faces the walked lane around cover, not the target', () {
      final run =
          LiteRun(
              seed: 251,
              hero: LiteHero.evasore,
              weapon: LiteWeapon.arco,
              biome: kind == LiteEnemyKind.baghest
                  ? LiteBiome.dungeon
                  : LiteBiome.postea,
            )
            ..position = const Point(26, 11)
            ..enemies.clear()
            ..obstacles.clear()
            ..fauna.clear();
      final boss = LiteEnemy(608, kind, _origin, 450)..cooldown = 3;
      // Touch the wall without intersecting it. The target is due east but
      // the real collision solver can only move the boss on the Y axis.
      run.obstacles.add(LiteObstacle(_origin.x + boss.radius + .001, 8, 1.2, 6));
      run.enemies.add(boss);

      run.advanceFrame(1 / 120);

      expect(boss.attacking, isFalse);
      expect(boss.position.x, _origin.x);
      expect(boss.position.y, isNot(_origin.y));
      final walked = boss.position.y > _origin.y
          ? LiteBossFacing.south
          : LiteBossFacing.north;
      expect(boss.stride.movingFacing, walked);
      expect(boss.bossFacing, walked);
      final packet = jsonDecode(
        jsonEncode(run.toJson(includeEffects: true)),
      ) as Map<String, dynamic>;
      expect(LiteRun.fromJson(packet).enemies.single.bossFacing, walked);
    });
  }
}
