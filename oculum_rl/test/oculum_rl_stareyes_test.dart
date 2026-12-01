import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/services/oculum_lite_saves.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _aim = Point<double>(15, 11);

LiteRun _scene({
  bool coOp = false,
  String? runId,
  LiteDifficulty difficulty = LiteDifficulty.medio,
}) {
  final run =
      LiteRun(
          seed: 251,
          progressId: runId,
          difficulty: difficulty,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.stareyes,
          playerCount: coOp ? 2 : 1,
        )
        ..enemies.clear()
        ..obstacles.clear()
        ..position = const Point<double>(10, 11);
  run.enemies.add(
    LiteEnemy(1001, LiteEnemyKind.slime, _aim, 2000)..stunned = 60,
  );
  return run;
}

void _tick(LiteRun run, double seconds) {
  for (var remaining = seconds; remaining > 1e-8; remaining -= .05) {
    run.step(min(.05, remaining));
  }
}

void _hostSlash(LiteRun run, {bool recover = true}) {
  expect(run.attack(_aim), isTrue);
  if (recover) _tick(run, .57);
}

void _guestSlash(LiteRun run, String account, {bool recover = true}) {
  expect(
    run.setCoopControls(account, const Point<double>(0, 0), _aim, attack: true),
    isTrue,
  );
  _tick(run, .02);
  if (recover) _tick(run, .57);
}

LiteRun _restore(LiteRun run, {int? rank}) {
  final data = jsonDecode(
    jsonEncode(run.toJson(includeEffects: true)),
  ) as Map<String, dynamic>;
  if (rank != null) {
    final supplies =
        data.putIfAbsent('supplies', () => <String, dynamic>{}) as Map;
    supplies['forge'] = {'stareyes': rank};
  }
  return LiteRun.fromJson(data);
}

void main() {
  test('a resumed Stareyes wave teaches a new hard attempt once', () async {
    SharedPreferences.setMockInitialValues({});
    final store = OculumLiteSaveStore(await SharedPreferences.getInstance());
    const hard = LiteDifficulty.difficile;
    Future<LiteRun> start(String id, {int slot = 0}) async {
      final token = await store.prepareEnemyMemory(
        slot,
        id,
        LiteHero.evasore,
        false,
        hard,
      );
      return _scene(runId: id, difficulty: hard)..startEnemyMemory(token);
    }

    final run = await start('solo-stareyes-a');
    final fallen = LiteEnemy(11000, LiteEnemyKind.goblinColtello, _aim, 1)
      ..stunned = 60;
    run.enemies
      ..clear()
      ..add(fallen);
    _hostSlash(run);
    _hostSlash(run);
    _hostSlash(run, recover: false);

    final pending = _restore(run);
    expect(pending.stareyesWaves.where((wave) => !wave.resolved), hasLength(3));
    for (final attempt in [pending, _restore(run)]) {
      final victim = attempt.enemies.single;
      _tick(attempt, .31);
      expect(victim.hp, 0);
      await store.recordEnemyMemory(0, attempt, attempt.enemyMemoryCheckpoint);
    }

    final trained = await start('solo-stareyes-b');
    final control = await start('solo-stareyes-control', slot: 1);
    LiteEnemy makeTarget(LiteRun world) {
      final target = LiteEnemy(11010, LiteEnemyKind.goblinColtello, _aim, 800)
        ..stunned = 60
        ..cooldown = 60;
      world
        ..stageClear = false
        ..fauna.clear()
        ..enemies.clear()
        ..enemies.add(target);
      return target;
    }

    final known = makeTarget(trained);
    final rookie = makeTarget(control);
    expect(
      trained.enemyLearnedTactics(known, 0, LiteObservedTactic.stareyes),
      1,
    );
    expect(
      control.enemyLearnedTactics(rookie, 0, LiteObservedTactic.stareyes),
      0,
    );
    for (final world in [trained, control]) {
      _hostSlash(world);
      _hostSlash(world);
      _hostSlash(world, recover: false);
      world.enemies.single.stunned = 0;
      _tick(world, .31);
    }
    expect(known.position.distanceTo(_aim), greaterThan(1.35));
    expect(known.hp, greaterThan(rookie.hp));

    final legacy = LiteRun.fromJson(
      {...pending.toJson(includeEffects: true), 'stage': 1}
        ..remove('enemyMemoryCheckpoint'),
    );
    final veteran = LiteEnemy(11011, LiteEnemyKind.goblinColtello, _aim, 800);
    expect(
      legacy.enemyLearnedTactics(veteran, 0, LiteObservedTactic.stareyes),
      1,
    );
    expect(legacy.enemyMemoryCheckpoint, isNull);
    await store.recordEnemyMemory(1, legacy, legacy.enemyMemoryCheckpoint);
    final untouched = await start('solo-stareyes-other', slot: 1);
    expect(
      untouched.enemyLearnedTactics(veteran, 0, LiteObservedTactic.stareyes),
      0,
    );
  });

  test('a Stareyes hit deferred by Pocket Watch keeps its source after a checkpoint', () async {
    SharedPreferences.setMockInitialValues({});
    final store = OculumLiteSaveStore(await SharedPreferences.getInstance());
    const hard = LiteDifficulty.difficile;
    Future<LiteRun> start(String id) async {
      final token = await store.prepareEnemyMemory(
        0,
        id,
        LiteHero.evasore,
        false,
        hard,
      );
      return _scene(runId: id, difficulty: hard)..startEnemyMemory(token);
    }

    final run = await start('solo-watch-a');
    run.enemies
      ..clear()
      ..add(
        LiteEnemy(11000, LiteEnemyKind.goblinColtello, _aim, 1)..stunned = 60,
      );
    _hostSlash(run);
    _hostSlash(run);
    _hostSlash(run, recover: false);
    final watched = LiteRun.fromJson({
      ...run.toJson(includeEffects: true),
      'pocketWatch': {'remaining': 1.16, 'frozenAt': run.time},
    });
    final target = watched.enemies.single;
    _tick(watched, .32);
    expect(watched.pocketWatchActive, isTrue);
    expect(target.hp, 1);
    expect((watched.toJson()['pocketWatch'] as Map)['hits'], isNotEmpty);

    final oldFrame = watched.toJson(includeEffects: true);
    final oldHits = (oldFrame['pocketWatch'] as Map)['hits'] as List;
    expect(oldHits.every((row) => row.length == 12), isTrue);
    for (final hit in oldHits) {
      (hit as List).removeLast();
    }
    final legacy = LiteRun.fromJson(oldFrame..remove('enemyMemoryCheckpoint'));
    final legacyVictim = legacy.enemies.single;
    _tick(legacy, legacy.pocketWatchRemaining + .06);
    expect(legacyVictim.hp, 0);

    final resumed = _restore(watched);
    final victim = resumed.enemies.single;
    _tick(resumed, resumed.pocketWatchRemaining + .06);
    expect(resumed.pocketWatchActive, isFalse);
    expect(victim.hp, 0);
    await store.recordEnemyMemory(0, resumed, resumed.enemyMemoryCheckpoint);
    final later = await start('solo-watch-b');
    expect(
      later.enemyLearnedTactics(victim, 0, LiteObservedTactic.stareyes),
      1,
    );
  });

  test('a real Stareyes defeat teaches that species from the next room', () {
    final run = _scene();
    final fallen = LiteEnemy(11000, LiteEnemyKind.goblinColtello, _aim, 1)
      ..stunned = 60;
    run.enemies
      ..clear()
      ..add(fallen);
    _hostSlash(run);
    _hostSlash(run);
    _hostSlash(run, recover: false);
    _tick(run, .31);
    expect(fallen.hp, 0);
    expect(run.enemyLearnedTactics(fallen, 0, LiteObservedTactic.stareyes), 0);
    final frame = run.toJson();
    expect(
      (frame['enemyMemory'] as List).any((entry) => entry[2] == 'stareyes'),
      isTrue,
    );
    final sequel = LiteRun.fromJson({...frame, 'stage': 1});
    final veteran = LiteEnemy(11001, LiteEnemyKind.goblinColtello, _aim, 200);
    final stranger = LiteEnemy(11002, LiteEnemyKind.rasvyr, _aim, 200);
    expect(
      sequel.enemyLearnedTactics(veteran, 0, LiteObservedTactic.stareyes),
      1,
    );
    expect(
      sequel.enemyLearnedTactics(stranger, 0, LiteObservedTactic.stareyes),
      0,
    );
  });

  test('learned species physically dodges a visible wave with its existing cooldown', () {
    LiteRun prepare({required bool trained}) {
      final original = _scene();
      final frame = original.toJson();
      final world = LiteRun.fromJson({
        ...frame,
        'stage': 1,
        if (trained)
          'enemyMemory': [
            ['goblinColtello', '', 'stareyes', 2, 2, '0|stanza'],
          ],
      });
      world
        ..stageClear = false
        ..position = const Point<double>(10, 11)
        ..obstacles.clear()
        ..fauna.clear()
        ..enemies.clear();
      world.enemies.add(
        LiteEnemy(12000, LiteEnemyKind.goblinColtello, _aim, 800)
          ..stunned = 60
          ..cooldown = 60,
      );
      return world;
    }

    final trained = prepare(trained: true);
    final fresh = prepare(trained: false);
    final known = trained.enemies.single;
    final rookie = fresh.enemies.single;
    expect(
      trained.enemyLearnedTactics(known, 0, LiteObservedTactic.stareyes),
      2,
    );
    for (final world in [trained, fresh]) {
      _hostSlash(world);
      _hostSlash(world);
      _hostSlash(world, recover: false);
      world.enemies.single.stunned = 0;
      _tick(world, .31);
    }

    double recovery(LiteRun world) =>
        ((world.toJson()['enemies'] as List).single['tacticalDashAt'] as num?)
            ?.toDouble() ??
        0;
    expect(recovery(trained), greaterThan(trained.time + 1));
    expect(recovery(fresh), lessThanOrEqualTo(fresh.time));
    expect(known.position.distanceTo(_aim), greaterThan(1.35));
    expect(known.hp, greaterThan(rookie.hp));

    final resumed = _restore(trained);
    final cooldown = recovery(resumed);
    expect(cooldown, closeTo(recovery(trained), 1e-8));
    _tick(resumed, .60);
    expect(recovery(resumed), cooldown);
  });

  test(
    'the third actual sword attack deals three delayed waves at rank zero',
    () {
      final run = _scene();
      final enemy = run.enemies.single;
      _hostSlash(run);
      _hostSlash(run);
      expect(run.stareyesWaves, isEmpty);
      _hostSlash(run, recover: false);
      final onRelease = run.time;
      expect(run.stareyesWaves.map((wave) => wave.points.length), [6, 6, 6]);
      for (final (index, wave) in run.stareyesWaves.indexed) {
        expect(wave.impactAt - onRelease, closeTo((index + 1) * .3, 1e-8));
      }

      final health = enemy.hp;
      _tick(run, .29);
      expect(enemy.hp, health);
      _tick(run, .01);
      expect(enemy.hp, lessThan(health));
      final firstDamage = enemy.hp;
      _tick(run, .29);
      expect(enemy.hp, firstDamage);
      _tick(run, .01);
      expect(enemy.hp, lessThan(firstDamage));
      final secondDamage = enemy.hp;
      _tick(run, .3);
      expect(enemy.hp, lessThan(secondDamage));
    },
  );

  test(
    'rank twelve fires 36 bounded stars and physical movement evades them',
    () {
      final world = _restore(_scene(), rank: 12);
      final enemy = world.enemies.single..stunned = 60;
      _hostSlash(world);
      _hostSlash(world);
      _hostSlash(world, recover: false);
      expect(world.stareyesWaves.map((wave) => wave.points.length), [
        12,
        12,
        12,
      ]);
      final health = enemy.hp;
      final targets = world.stareyesWaves.expand((wave) => wave.points);
      expect(targets.every((point) => point.distanceTo(_aim) < .4), isTrue);
      enemy.position += const Point<double>(0, 2.8);
      _tick(world, 1);
      expect(enemy.hp, health);
      expect(world.stareyesWaves.every((wave) => wave.resolved), isTrue);
    },
  );

  test(
    'authoritative guest combos and elapsed impacts survive a checkpoint',
    () {
      final original = _scene(coOp: true);
      expect(
        original.addCoopFighter(
          'guest',
          'Ospite',
          LiteHero.evasore,
          LiteWeapon.stareyes,
        ),
        isTrue,
      );
      original.coopFighters.single.position = const Point<double>(10, 12);
      _hostSlash(original);
      _guestSlash(original, 'guest');
      _guestSlash(original, 'guest');
      expect(original.stareyesWaves, isEmpty);

      final world = _restore(original);
      _hostSlash(world);
      expect(world.stareyesWaves, isEmpty);
      _guestSlash(world, 'guest', recover: false);
      final guest = world.coopFighters.single;
      expect(world.stareyesWaves.map((wave) => wave.caster).toSet(), {
        guest.id,
      });
      expect(world.stareyesWaves, hasLength(3));
      final health = world.enemies.single.hp;
      guest.position = _aim;
      final allyHealth = guest.hp;
      _tick(world, .30);
      final hitHealth = world.enemies.single.hp;
      expect(hitHealth, lessThan(health));
      expect(guest.hp, allyHealth);

      final resumed = _restore(world);
      expect(
        resumed.stareyesWaves.where((wave) => wave.resolved),
        hasLength(1),
      );
      _tick(resumed, .10);
      expect(resumed.enemies.single.hp, hitHealth);
      _tick(resumed, .22);
      expect(resumed.enemies.single.hp, lessThan(hitHealth));
      expect(resumed.coopFighters.single.hp, allyHealth);
    },
  );

  test('a change of room clears telegraphed strikes', () {
    final run = _scene();
    _hostSlash(run);
    _hostSlash(run);
    _hostSlash(run, recover: false);
    expect(run.stareyesWaves, hasLength(3));
    run
      ..stageClear = true
      ..position = run.portalPosition;
    expect(run.advance(LiteBiome.foresta), isTrue);
    expect(run.stareyesWaves, isEmpty);
  });

  test('waves distribute damage across eight living hostiles', () {
    final world = _scene();
    world.enemies.clear();
    for (var index = 0; index < 8; index++) {
      final angle = index * pi / 4;
      world.enemies.add(
        LiteEnemy(
          1001 + index,
          LiteEnemyKind.slime,
          world.position + Point(cos(angle) * 5, sin(angle) * 5),
          2000,
        )..stunned = 60,
      );
    }
    _hostSlash(world);
    _hostSlash(world);
    _hostSlash(world, recover: false);
    _tick(world, 1);
    expect(world.enemies.where((enemy) => enemy.hp < 2000), hasLength(8));
  });
}
