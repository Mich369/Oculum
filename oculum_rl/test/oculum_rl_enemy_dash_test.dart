import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _heroPoint = Point<double>(14, 11);
const _knifePoint = Point<double>(20, 11);

(LiteRun, LiteEnemy) _fight({
  LiteDifficulty difficulty = LiteDifficulty.oculum,
  LiteEnemyKind kind = LiteEnemyKind.goblinColtello,
  Point<double> at = _knifePoint,
  int players = 1,
}) {
  final run =
      LiteRun(
          seed: 251,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          difficulty: difficulty,
          playerCount: players,
          explorationRoutes: false,
        )
        ..position = _heroPoint
        ..obstacles.clear()
        ..fauna.clear()
        ..enemies.clear();
  if (players == 2) {
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.ashley, LiteWeapon.guanti),
      isTrue,
    );
    run.coopFighter('guest')!.position = _heroPoint + const Point(0, 4);
  }
  final foe = LiteEnemy(4060, kind, at, 200)..cooldown = 0;
  run.enemies.add(foe);
  return (run, foe);
}

LiteProjectile _arrow(Point<double> at) => LiteProjectile(
  position: at,
  direction: const Point(1, 0),
  speed: 18,
  remaining: 10,
  damage: 25,
);

void main() {
  test('a knife goblin closes on the target with a visible dash before the ordinary strike', () {
    final (run, foe) = _fight();
    run.step(.03);
    expect(foe.tacticallyDashing, isTrue);
    final start = foe.position;
    expect(run.burstTraceFor(-foe.id)?.kind, LiteBurstKind.dash);
    expect(run.hp, run.maxHp);
    expect(start.x, greaterThan(19.5));
    run.step(.11);
    expect(foe.position.x, lessThan(start.x - 1.1));
    expect(foe.tacticallyDashing, isTrue);
    expect(run.burstTraceFor(-foe.id)!.pointCount, greaterThan(2));
    final vitality = run.hp;
    for (var pulse = 0; pulse < 55 && run.hp == vitality; pulse++) {
      run.step(.02);
    }
    expect(foe.tacticallyDashing, isFalse);
    expect(run.hp, lessThan(vitality));
  });

  test(
    'side dodge keeps its exact lane across a checkpoint and a coop frame',
    () {
      const at = Point<double>(17, 11);
      final (run, foe) = _fight(at: at, players: 2);
      run.projectiles.add(_arrow(const Point(14.7, 11)));
      run.step(.04);
      expect(foe.tacticallyDashing, isTrue);
      expect(foe.position.x, at.x);
      expect((foe.position.y - at.y).abs(), greaterThan(.2));
      final client = LiteRun.fromJson(run.toJson(includeEffects: true));
      final saved = LiteRun.fromJson(run.toJson());
      final guestFoe = client.enemies.single;
      final savedFoe = saved.enemies.single;
      expect(guestFoe.position, foe.position);
      expect(guestFoe.tacticallyDashing, isTrue);
      expect(
        client.burstTraceFor(-foe.id)?.end,
        run.burstTraceFor(-foe.id)?.end,
      );
      for (final world in [run, saved]) {
        for (var frame = 0; frame < 16; frame++) {
          world.step(.012);
        }
      }
      expect(foe.position.distanceTo(savedFoe.position), lessThan(.001));
      expect(foe.hp, foe.maxHp);
      expect(savedFoe.hp, savedFoe.maxHp);
      expect(saved.burstTraceFor(-foe.id), isNotNull);
    },
  );

  test('a new obstacle stops a dash already in progress', () {
    final (run, foe) = _fight();
    run.step(.035);
    expect(foe.tacticallyDashing, isTrue);
    run.obstacles.add(LiteObstacle(18.4, 8, .3, 6));
    for (var step = 0; step < 40 && foe.tacticallyDashing; step++) {
      run.step(.007);
    }
    expect(foe.tacticallyDashing, isFalse);
    expect(foe.position.x, greaterThanOrEqualTo(18.7 + foe.radius - .02));
    expect(foe.position.y, 11);
  });

  test('a visible arrow can trigger a dodge once it emerges from a bush', () {
    final run =
        LiteRun(
          seed: 251,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          difficulty: LiteDifficulty.oculum,
          biome: LiteBiome.orea,
          explorationRoutes: true,
        )
          ..obstacles.clear()
          ..fauna.clear()
          ..enemies.clear();
    final bush = run.concealmentBushes.last;
    final at = bush.center + Point(bush.radiusX + 1.4, 0);
    final foe = LiteEnemy(4060, LiteEnemyKind.goblinColtello, at, 200)
      ..cooldown = 50;
    run
      ..position = at + const Point(0, -2.4)
      ..enemies.add(foe);
    final arrow = _arrow(bush.center - Point(bush.radiusX + .3, 0));
    run.projectiles.add(arrow);

    expect(run.bushBlocksSight(at, run.position), isFalse);
    expect(run.bushBlocksSight(at, arrow.position), isTrue);
    for (var frame = 0; frame < 60; frame++) {
      run.step(.005);
      if (!run.bushBlocksSight(foe.position, arrow.position)) break;
      expect(foe.tacticallyDashing, isFalse);
      expect(run.burstTraceFor(-foe.id), isNull);
    }
    expect(run.bushBlocksSight(foe.position, arrow.position), isFalse);
    run.step(.02);
    expect(foe.tacticallyDashing, isTrue);
    expect(run.burstTraceFor(-foe.id)?.kind, LiteBurstKind.dash);
    expect(foe.position.x, closeTo(at.x, .01));
    for (var frame = 0; frame < 25; frame++) {
      run.step(.01);
    }
    expect(foe.hp, foe.maxHp);
  });

  test('harder and later encounters reuse the active dash sooner', () {
    final (normal, creature) = _fight(difficulty: LiteDifficulty.medio);
    final initial = normal.enemyDashRecovery(creature);
    normal.stage = 16;
    final deeper = normal.enemyDashRecovery(creature);
    final (harder, agile) = _fight()..$1.stage = 16;
    expect(deeper, lessThan(initial));
    expect(harder.enemyDashRecovery(agile), lessThan(deeper));
    final (script, boss) = _fight(kind: LiteEnemyKind.divoramituBoss);
    script.step(.14);
    expect(boss.tacticallyDashing, isFalse);
    expect(script.burstTraceFor(-boss.id), isNull);
  });
}
