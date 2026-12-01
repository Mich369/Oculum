import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _arena() =>
    LiteRun(seed: 251, hero: LiteHero.evasore, weapon: LiteWeapon.guanti)
      ..stage = 8
      ..position = const Point(12, 11)
      ..stageClear = false
      ..enemies.clear()
      ..obstacles.clear()
      ..fauna.clear();

void _step(LiteRun run, int frames) {
  for (var i = 0; i < frames; i++) {
    run.step(1 / 120);
  }
}

void main() {
  test('Gambio stays peaceful after six provoked rooms and flees on hit', () {
    final initial = LiteRun(
      seed: 251,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.guanti,
      biome: LiteBiome.orea,
    );
    expect(
      initial.enemies.any((enemy) => enemy.kind == LiteEnemyKind.gambio),
      isFalse,
    );
    expect(
      initial.fauna.where((animal) => animal.kind == LiteEnemyKind.gambio),
      hasLength(1),
    );
    final source = _arena();
    final animal = LiteEnemy(
      980,
      LiteEnemyKind.gambio,
      const Point(13.15, 11),
      24,
    )..livery = LiteEnemyLivery.indacoSalvia;
    source.fauna.add(animal);
    source.enemies.add(
      LiteEnemy(981, LiteEnemyKind.slime, const Point(30, 20), 150),
    );
    final frame = source.toJson()..['provokedRooms'] = [1, 2, 3, 4, 5, 6];
    final run = LiteRun.fromJson(frame);
    final gambio = run.fauna.single;
    expect(gambio.kind.canonicalId, 'orea_gambio');
    expect(gambio.livery, LiteEnemyLivery.indacoSalvia);
    expect(run.faunaAggressive, isTrue);
    final playerHealth = run.hp;
    _step(run, 35);
    expect(gambio.hp, 24);
    expect(gambio.attackTarget, isNull);
    expect(run.hp, playerHealth);
    gambio.position = run.position + const Point<double>(.95, 0);
    run.weapon = LiteWeapon.spadaScudo;
    gambio.hp = 100;
    expect(run.attack(gambio.position), isTrue);
    _step(run, 65);
    expect(gambio.hp, lessThan(100));
    expect(gambio.position.x, greaterThan(run.position.x + .95));
    expect(gambio.bodyFacingRight, isTrue);
    final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(restored.fauna.single.bodyFacingRight, isTrue);
  });

  test('Orea regenerates the same Gambio livery for each natural seed', () {
    const naturalSeeds = <int, LiteEnemyLivery?>{
      0: null,
      104729: null,
      733103: LiteEnemyLivery.gelsoAmbra,
      1675664: LiteEnemyLivery.indacoSalvia,
    };
    for (final entry in naturalSeeds.entries) {
      LiteRun start() => LiteRun(
        seed: entry.key,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.guanti,
        biome: LiteBiome.orea,
      );
      LiteEnemy gambio(LiteRun run) => run.fauna.singleWhere(
        (animal) => animal.kind == LiteEnemyKind.gambio,
      );
      final run = start();
      final original = gambio(run);
      final restored = gambio(
        LiteRun.fromJson(run.toJson(includeEffects: true)),
      );
      final rebuilt = gambio(start());
      expect(original.livery, entry.value);
      expect((restored.id, restored.livery), (original.id, entry.value));
      expect(
        (rebuilt.position, rebuilt.livery),
        (original.position, entry.value),
      );
    }
  });

  test('Golem winds up at a fixed location and emits a marble impact once', () {
    final run = _arena();
    final golem =
        LiteEnemy(991, LiteEnemyKind.golemCarne, const Point(9.6, 11), 150)
          ..livery = LiteEnemyLivery.marmo
          ..cooldown = 0;
    run.enemies.add(golem);
    _step(run, 1);
    expect(golem.windup, greaterThan(.85));
    final center = golem.thirdGroundImpacts().single.center;
    run.position = const Point(14, 14);
    _step(run, 45);
    expect(golem.thirdGroundImpacts().single.center, center);
    expect(golem.strikePose, 0);
    _step(run, 70);
    expect(golem.strikePose, greaterThan(.24));
    final replica = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(replica.enemies.single.strikePose, golem.strikePose);
    expect(replica.enemies.single.livery, LiteEnemyLivery.marmo);
    expect(
      run.combatImpacts.where(
        (effect) =>
            effect.target == LiteImpactTarget.bestiaryCast &&
            effect.life == LiteBestiaryCue.golemMarble.index + 1,
      ),
      hasLength(1),
    );
    expect(run.hp, run.maxHp);
  });

  test('Rondine stays underwater and takes its attack path before a hit', () {
    final rooms = LiteThirdAct.rooms.where(
      (room) => room.enemies.contains(LiteEnemyKind.rondineGuglie),
    );
    expect(rooms, hasLength(2));
    expect(
      rooms.every((room) => room.region == LiteThirdRegion.sommerso),
      isTrue,
    );
    final run = _arena();
    final fish =
        LiteEnemy(993, LiteEnemyKind.rondineGuglie, const Point(8.5, 11), 120)
          ..livery = LiteEnemyLivery.perlaMagenta
          ..cooldown = 0;
    run.enemies.add(fish);
    _step(run, 1);
    expect(fish.windup, greaterThan(.60));
    final target = fish.attackTarget!;
    final departure = fish.position;
    _step(run, 64);
    expect(fish.attacking, isTrue);
    expect(fish.position.x, greaterThan(departure.x));
    expect(fish.position.x, lessThan(target.x));
    _step(run, 24);
    expect(fish.position.distanceTo(target), lessThan(.05));
    final replica = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(fish.strikePose, greaterThan(.24));
    expect(replica.enemies.single.strikePose, fish.strikePose);
    expect(replica.enemies.single.livery, LiteEnemyLivery.perlaMagenta);
    expect(
      run.combatImpacts.where(
        (effect) =>
            effect.target == LiteImpactTarget.bestiaryCast &&
            effect.life == LiteBestiaryCue.pearlWake.index + 1,
      ),
      hasLength(1),
    );
    expect(
      LiteRun.fromJson(run.toJson()).enemies.single.kind.canonicalId,
      'eiva_rondine_guglie',
    );
  });
}
