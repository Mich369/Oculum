import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void _advanceCoop(LiteRun run) {
  final guest = run.coopFighters.single;
  expect(
    run.setCoopControls(
      guest.account,
      const Point(0, 0),
      run.position,
      attack: false,
    ),
    isTrue,
  );
  run.advanceFrame(1 / 120);
}

void main() {
  test('a living co-op impostor does not hold Boss Rush exits or rewards', () {
    final initial = LiteRun(
      seed: 1011585,
      hero: LiteHero.duplicatore,
      weapon: LiteWeapon.arco,
      difficulty: LiteDifficulty.moltoFacile,
      biome: LiteBiome.campo,
      explorationRoutes: true,
      playerCount: 2,
    );
    expect(
      initial.addCoopFighter(
        'ospite',
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.arco,
      ),
      isTrue,
    );
    initial
      ..stage = 13
      ..stageClear = true
      ..position = initial.bossRushGate
      ..aim = const Point(1, 0)
      ..obstacles.clear()
      ..enemies.clear()
      ..fauna.clear();
    initial.coopFighters.single.position = const Point(8, 11);
    final run = LiteRun.fromJson(
      initial.toJson()
        ..['level'] = 13
        ..['bossDefeats'] = [
          ['reGoblin', 8, 80, null, false],
        ],
    );
    _advanceCoop(run);
    final impostor = run.enemies.single;
    expect(run.isCoopImpostor(impostor), isTrue);
    expect(run.interact(), isTrue);
    expect(run.bossRushActive, isTrue);
    expect(run.coopPortalOpen, isFalse);

    final boss = run.enemies.singleWhere((enemy) => enemy.id != impostor.id);
    final guest = run.coopFighters.single;
    final expectedLevel = run.level + 1;
    final expectedGuestLevel = guest.level + 1;
    final expectedDust = run.ascensionDustOf() + 1;
    final expectedGuestDust = run.ascensionDustOf(guest) + 1;
    for (var frame = 0; frame < 360 && boss.hp > 0; frame++) {
      run.attack(boss.position);
      _advanceCoop(run);
    }
    expect(boss.hp, 0);
    expect(run.enemies.single, same(impostor));
    expect(impostor.hp, greaterThan(0));
    expect(run.bossRushActive, isFalse);
    expect(run.coopPortalOpen, isTrue);

    final resumed = LiteRun.fromJson(run.toJson(includeEffects: true));
    _advanceCoop(resumed);
    final resumedGuest = resumed.coopFighters.single;
    expect(resumed.enemies.single.id, impostor.id);
    expect(resumed.coopPortalOpen, isTrue);
    expect(resumed.level, expectedLevel);
    expect(resumedGuest.level, expectedGuestLevel);
    expect(resumed.ascensionDustOf(), expectedDust);
    expect(resumed.ascensionDustOf(resumedGuest), expectedGuestDust);
  });
}
