import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void main() {
  for (final kind in [
    LiteEnemyKind.mudBoar,
    LiteEnemyKind.bipedMudBoar,
    LiteEnemyKind.fayrek,
  ]) {
    test('${kind.label} recovers from a melee clash after resuming', () {
      final run =
          LiteRun(
              seed: 241,
              hero: LiteHero.evasore,
              weapon: LiteWeapon.spadaScudo,
            )
            ..position = const Point(16, 11)
            ..obstacles.clear()
            ..enemies.clear();
      final foe = LiteEnemy(801, kind, const Point(17, 11), 200)
        ..attackTarget = run.position
        ..windup = .04;
      run.enemies.add(foe);
      expect(run.attack(foe.position), isTrue);
      expect(foe.clashRemaining, LiteRun.clashDashDuration);

      final resumed = LiteRun.fromJson(run.toJson());
      final resumedFoe = resumed.enemies.single;
      expect(resumedFoe.clashRemaining, LiteRun.clashDashDuration);
      for (var frame = 0; frame < 34; frame++) {
        run.step(1 / 120);
        resumed.step(1 / 120);
      }
      expect(foe.clashRemaining, 0);
      expect(resumedFoe.clashRemaining, 0);
      expect(foe.position.x, greaterThan(17));
      expect(resumedFoe.position.x, closeTo(foe.position.x, 1e-9));
    });
  }
}
