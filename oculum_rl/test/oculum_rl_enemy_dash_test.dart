import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

import '../tool/verifica-ali-sospese.dart' as verification;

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

void _crossfire(LiteRun run) => run.projectiles.addAll([
  _arrow(const Point(14.7, 11)),
  _arrow(const Point(12.7, 14.3)),
]);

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

  test('an experienced goblin dodges two visible crossing shots', () {
    const at = Point<double>(17, 11);
    final (run, foe) = _fight(at: at, players: 2);
    _crossfire(run);
    run.step(.04);
    expect(foe.tacticallyDashing, isTrue);
    expect(foe.position.y, lessThan(at.y));
    final resumed = LiteRun.fromJson(run.toJson(includeEffects: true));
    for (var frame = 0; frame < 16; frame++) {
      run.step(.017);
      resumed.step(.017);
    }
    expect(foe.hp, foe.maxHp);
    expect(resumed.enemies.single.hp, foe.hp);
    expect(resumed.enemies.single.position, foe.position);
  });

  test('a second shot behind cover does not affect the chosen lane', () {
    const at = Point<double>(17, 11);
    final (run, foe) = _fight(at: at)
      ..$1.obstacles.add(LiteObstacle(13.95, 12.90, .32, .72));
    _crossfire(run);
    run.step(.04);
    expect(foe.tacticallyDashing, isTrue);
    expect(foe.position.y, greaterThan(at.y));
  });

  test('a shot that expires before crossing the dash does not steer it', () {
    const at = Point<double>(17, 11);
    final (run, foe) = _fight(at: at);
    _crossfire(run);
    run.projectiles.last.remaining = 2.8;
    run.step(.04);
    expect(foe.tacticallyDashing, isTrue);
    expect(foe.position.y, greaterThan(at.y));
  });

  test('Difficile learns to choose the safer lane from floor six', () {
    const at = Point<double>(17, 11);
    for (final (difficulty, floor, avoidsCrossfire) in [
      (LiteDifficulty.medio, 18, false),
      (LiteDifficulty.difficile, 5, false),
      (LiteDifficulty.difficile, 6, true),
    ]) {
      final (run, foe) = _fight(at: at, difficulty: difficulty);
      run.stage = floor;
      _crossfire(run);
      run.step(.04);
      expect(foe.tacticallyDashing, isTrue);
      expect(foe.position.y < at.y, avoidsCrossfire);
    }
  });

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

  test('optional bandits keep their dash after the main encounter clears', () {
    final run = verification.openRun(204, LiteBiome.campo)
      ..enemies.clear()
      ..stageClear = true;
    final center = verification.endOf(run, LiteMapSector.corteEst);
    run.position = center;
    run.step(.015);
    final defenders = run.enemies.where(run.isFloorWingEnemy).toList();
    expect(defenders, hasLength(3));
    final foe = defenders.first;
    expect(foe.kind, LiteEnemyKind.scostubandito);
    run.enemies.removeWhere((enemy) => enemy.id != foe.id);
    final point = center + const Point(2.6, 0);
    run.position = center - const Point(2, 0);
    foe
      ..position = point
      ..guard = (LiteGuard(point)..facing = const Point(-1, 0))
      ..cooldown = 1;
    run.projectiles.add(_arrow(center));

    run.step(.035);
    expect(run.stageClear, isTrue);
    expect(foe.tacticallyDashing, isTrue);
    final resumed = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(resumed.enemies.single.tacticallyDashing, isTrue);
    expect(resumed.isFloorWingEnemy(resumed.enemies.single), isTrue);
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
