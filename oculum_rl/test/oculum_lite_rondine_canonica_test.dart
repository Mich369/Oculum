import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _arena({int playerCount = 1, LiteEnemyLivery? livery}) =>
    LiteRun(
        seed: 241,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        biome: LiteBiome.campo,
        playerCount: playerCount,
      )
      ..position = const Point(5, 11)
      ..enemies.clear()
      ..fauna.clear()
      ..obstacles.clear()
      ..enemies.add(
        LiteEnemy(335, LiteEnemyKind.rondineGuglie, const Point(8.5, 11), 100)
          ..livery = livery
          ..cooldown = 0,
      );

void _land(LiteRun run) {
  for (var i = 0; i < 120 && run.enemies.first.attacking; i++) {
    run.step(1 / 120);
  }
  expect(run.enemies.first.attacking, isFalse);
}

Iterable<LiteCombatImpact> _casts(LiteRun run, LiteBestiaryCue cue) =>
    run.combatImpacts.where(
      (item) =>
          item.target == LiteImpactTarget.bestiaryCast &&
          item.life == cue.index + 1,
    );

void main() {
  test('Turris Spark discharges at the end of the dive and Furca Swift speeds recovery', () {
    final run = _arena()..shield = 0;
    run.step(1 / 120);
    final bird = run.enemies.single;
    final warned = run.turrisSparkWarning(bird)!;
    expect(warned.direction, const Point(-1, 0));
    expect(warned.end.x, lessThan(warned.origin.x));
    run.step(.25);
    run.step(.25);
    expect(bird.attacking, isTrue);
    expect(_casts(run, LiteBestiaryCue.turrisSpark), isEmpty);
    expect(run.hp, run.maxHp);

    final restored = LiteRun.fromJson(run.toJson());
    final copy = restored.enemies.single;
    expect(restored.turrisSparkWarning(copy), warned);
    _land(restored);
    expect(restored.hp, lessThan(run.maxHp));
    expect(copy.cooldown, closeTo(1.43, 1e-8));
    expect(
      _casts(restored, LiteBestiaryCue.turrisSpark).single.position,
      warned.origin,
    );
    expect(_casts(restored, LiteBestiaryCue.furcaSwift).single.shield, .42);
    final view = LiteRun.fromJson(restored.toJson(includeEffects: true));
    expect(_casts(view, LiteBestiaryCue.turrisSpark), hasLength(1));
    expect(_casts(view, LiteBestiaryCue.furcaSwift), hasLength(1));
    expect(view.enemies.single.cooldown, copy.cooldown);
    view.step(.20);
    expect(_casts(view, LiteBestiaryCue.turrisSpark), hasLength(1));
  });

  test('the locked beak direction hits a connected guest and respects a host guard', () {
    final run = _arena(playerCount: 2, livery: LiteEnemyLivery.perlaMagenta)
      ..shield = 0;
    expect(
      run.addCoopFighter('ospite', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    final guest = run.coopFighter('ospite')!..position = const Point(4, 12);
    expect(
      run.setCoopControls(
        'ospite',
        const Point(0, 0),
        const Point(9, 11),
        attack: false,
      ),
      isTrue,
    );
    run.step(1 / 120);
    final bird = run.enemies.single;
    final spark = run.turrisSparkWarning(bird)!;
    guest.position = spark.origin + spark.direction * .60;
    guest.shield = 0;
    run.setBlocking(true);
    _land(run);
    expect(guest.hp, lessThan(guest.maxHp));
    expect(run.hp, run.maxHp);
    expect(run.blockResistance, lessThan(run.maxBlockResistance));
    expect(_casts(run, LiteBestiaryCue.pearlWake), hasLength(1));
    expect(_casts(run, LiteBestiaryCue.turrisSpark), hasLength(1));
  });

  test('the same spark footprint excludes the flanks and stops on cover', () {
    final run = _arena(livery: LiteEnemyLivery.ocra)..shield = 0;
    run.step(1 / 120);
    final bird = run.enemies.single;
    final spark = run.turrisSparkWarning(bird)!;
    run.position = spark.origin + const Point(-.85, 0);
    run.obstacles.add(LiteObstacle(spark.origin.x - .94, 10.1, .30, 1.8));
    final clipped = run.turrisSparkWarning(bird)!;
    expect(clipped.origin.distanceTo(clipped.end), lessThan(.80));
    _land(run);
    expect(run.hp, run.maxHp);
    expect(_casts(run, LiteBestiaryCue.ochreWake), hasLength(1));
    final impact = _casts(run, LiteBestiaryCue.turrisSpark).single;
    expect(
      impact.shield,
      closeTo(clipped.origin.distanceTo(clipped.end), 1e-8),
    );

    final side = _arena()..shield = 0;
    side.step(1 / 120);
    final aimed = side.turrisSparkWarning(side.enemies.single)!;
    side.position = aimed.origin + const Point(-.35, .72);
    _land(side);
    expect(side.hp, side.maxHp);
  });

  test('legacy checkpoints recover the dive heading without replaying the discharge', () {
    final run = _arena()..shield = 0;
    run.step(1 / 120);
    final data = run.toJson();
    final savedBird = (data['enemies'] as List).single as Map;
    savedBird.remove('rondineHeading');
    final restored = LiteRun.fromJson(data);
    expect(
      restored.turrisSparkWarning(restored.enemies.single)?.direction,
      const Point(-1, 0),
    );
    _land(restored);
    expect(_casts(restored, LiteBestiaryCue.turrisSpark), hasLength(1));
    expect(restored.hp, lessThan(restored.maxHp));
    final checkpoint = LiteRun.fromJson(restored.toJson());
    expect(checkpoint.enemies.single.cooldown, closeTo(1.43, 1e-8));
    final life = checkpoint.hp;
    checkpoint.step(.10);
    expect(_casts(checkpoint, LiteBestiaryCue.turrisSpark), isEmpty);
    expect(checkpoint.hp, life);
  });
}
