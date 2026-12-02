import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _mirrorFight(int playerCount) {
  final run =
      LiteRun(
          seed: 241,
          hero: LiteHero.duplicatore,
          weapon: LiteWeapon.spadaScudo,
          playerCount: playerCount,
        )
        ..position = const Point(17, 11)
        ..enemies.clear()
        ..obstacles.clear()
        ..clones.clear();
  run.enemies.add(
    LiteEnemy(801, LiteEnemyKind.luce, const Point(13, 11), 200)
      ..cooldown = 100
      ..mirror =
          (LiteMirrorBuild(
              hero: LiteHero.duplicatore,
              weapon: LiteWeapon.spadaScudo,
              slots: const [],
              quantities: const [],
              learned: const {},
              oculum: 100,
              damage: 5,
              shield: 0,
              chosenArt: LiteLearnedArt.passoSenzaLuce,
              sourceLevel: 7,
            )
            ..artCooldown = 0
            ..talentCooldown = 100),
  );
  run.step(1 / 120);
  return run;
}

LiteRun _restore(LiteRun run, {bool includeEffects = false}) =>
    LiteRun.fromJson(
      jsonDecode(jsonEncode(run.toJson(includeEffects: includeEffects)))
          as Map<String, dynamic>,
    );

void _step(LiteRun run, int frames) {
  for (var index = 0; index < frames; index++) {
    run.step(1 / 120);
  }
}

void main() {
  for (final playerCount in [1, 2]) {
    final snapshot = playerCount == 1 ? 'checkpoint' : 'co-op frame';
    test(
      'a mirror dash keeps its path and one protection window in $snapshot',
      () {
        final live = _mirrorFight(playerCount);
        final enemy = live.enemies.single;
        expect(enemy.mirror!.learnedUses, 1);
        expect(enemy.clashRemaining, closeTo(.455, 1e-9));

        final restored = _restore(live, includeEffects: playerCount > 1);
        final copy = restored.enemies.single;
        expect(copy.clashRemaining, closeTo(enemy.clashRemaining, 1e-9));
        expect(
          copy.mirror!.intangible,
          closeTo(enemy.mirror!.intangible, 1e-9),
        );

        _step(live, 36);
        _step(restored, 36);
        expect(enemy.clashRemaining, closeTo(.155, 1e-9));
        expect(enemy.mirror!.intangible, closeTo(.155, 1e-9));
        expect(copy.position.x, closeTo(enemy.position.x, 1e-9));
        expect(copy.clashRemaining, closeTo(enemy.clashRemaining, 1e-9));
        expect(
          copy.mirror!.intangible,
          closeTo(enemy.mirror!.intangible, 1e-9),
        );

        _step(live, 20);
        _step(restored, 20);
        expect(enemy.clashRemaining, 0);
        expect(enemy.mirror!.intangible, 0);
        expect(copy.clashRemaining, 0);
        expect(copy.mirror!.intangible, 0);
        expect(copy.position.x, closeTo(enemy.position.x, 1e-9));
      },
    );
  }

  test('mirror checkpoint bounds protection to the longest authored move', () {
    final run = _mirrorFight(1);
    final enemy = run.enemies.single;
    enemy.mirror!.intangible = 1e20;

    final restored = _restore(run);
    expect(restored.enemies.single.mirror!.intangible, 3);
  });
}
