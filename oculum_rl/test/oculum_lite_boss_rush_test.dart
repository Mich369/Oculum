import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _gate({
  int floor = 13,
  int players = 1,
  List<LiteEnemyKind> defeated = const [
    LiteEnemyKind.luce,
    LiteEnemyKind.ombra,
    LiteEnemyKind.diavolo,
  ],
}) {
  final run = LiteRun(
    seed: 13,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    explorationRoutes: true,
    difficulty: LiteDifficulty.moltoFacile,
    playerCount: players,
  );
  run.enemies.clear();
  run.obstacles.clear();
  run.stageClear = true;
  if (players > 1) {
    expect(
      run.addCoopFighter('ospite', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
  }
  for (final kind in defeated) {
    _defeat(run, kind);
  }
  run.enemies.clear();
  run.loot.clear();
  run
    ..stage = floor
    ..stageClear = true
    ..position = run.bossRushGate
    ..shield = 50000;
  return run;
}

void _hit(LiteRun run, LiteEnemy enemy) {
  run.projectiles.add(
    LiteProjectile(
      position: enemy.position - const Point<double>(.25, 0),
      direction: const Point(1, 0),
      speed: 9,
      remaining: 1,
      damage: 10000,
    ),
  );
  _seconds(run, .125);
}

void _defeat(LiteRun run, LiteEnemyKind kind) {
  final enemy = LiteEnemy(
    10000 + (run.time * 1000).round(),
    kind,
    run.usesSuspendedFloor
        ? run.position + const Point(2, 0)
        : const Point(18, 11),
    80,
  )..cooldown = 1000;
  run.enemies.add(enemy);
  _hit(run, enemy);
  expect(enemy.hp, 0, reason: kind.name);
}

List<Object?> _history(LiteRun run) =>
    (run.toJson()['bossDefeats'] as List?)?.toList() ?? const [];

void _seconds(LiteRun run, double amount) {
  var remaining = amount;
  while (remaining > 1e-8) {
    final frame = remaining > .125 ? .125 : remaining;
    run.step(frame);
    remaining -= frame;
  }
}

void main() {
  test('optional gate only after floor 12, normal boss and exits closed', () {
    expect(_gate(floor: 12).hasBossRushGate, isFalse);
    final run = _gate();
    expect(run.hasBossRushGate, isTrue);
    expect(run.enterBossRush(), isTrue);
    expect(run.enterBossRush(), isFalse);
    expect(run.bossRushDeployed, 1);
    expect(run.enemies.single.kind, LiteEnemyKind.luce);
    expect(run.enemies.single.livery, isNull);
    expect(run.enemies.single.exalted, isFalse);
    expect(run.bossRushSecondsToNext, 30);
    expect(run.coopPortalOpen, isFalse);
    run.position = run.portalPosition;
    expect(run.hasPortalNearby, isFalse);
    expect(run.advance(), isFalse);
  });

  test('first can still be alive when the second arrives at 30 seconds', () {
    final run = _gate();
    expect(run.enterBossRush(), isTrue);
    _seconds(run, 29.875);
    expect(run.bossRushDeployed, 1);
    _seconds(run, .125);
    expect(run.bossRushDeployed, 2);
    expect(run.enemies.where((enemy) => enemy.hp > 0), hasLength(2));
  });

  test('solo cinematics freeze the fight clock', () {
    final run = _gate();
    expect(run.enterBossRush(), isTrue);
    expect(run.useOpen(run.position + const Point(1, 0)), isTrue);
    run.advanceFrame(.40);
    expect(run.bossRushSecondsToNext, 30);
    expect((run.toJson()['bossRush'] as Map)['elapsed'], 0);
  });

  test('third is at 45 if first falls by 16, or at 60 otherwise', () {
    for (final (firstAt, thirdAt) in [(15.75, 45.0), (17.0, 60.0)]) {
      var run = _gate();
      expect(run.enterBossRush(), isTrue);
      _seconds(run, firstAt);
      run.enemies.first.hp = 0;
      _seconds(run, .125);
      expect(run.bossRushDeployed, 2);
      run = LiteRun.fromJson(run.toJson());
      _seconds(run, thirdAt - firstAt - .25);
      expect(run.bossRushDeployed, 2);
      _seconds(run, .125);
      expect(run.bossRushDeployed, 3);
    }
  });

  test('second death advances immediately and victory pays once', () {
    var run = _gate();
    expect(run.enterBossRush(), isTrue);
    final originalLevel = run.level;
    run.exp = 13;
    for (var wave = 1; wave <= 3; wave++) {
      expect(run.bossRushDeployed, wave);
      run.enemies.single.hp = 0;
      _seconds(run, .125);
    }
    expect(run.bossRushActive, isFalse);
    expect(run.stageClear, isTrue);
    expect(run.level, originalLevel + 1);
    expect(run.exp, 13);
    expect(run.hp, run.maxHp);
    run = LiteRun.fromJson(run.toJson());
    expect(run.hasBossRushGate, isFalse);
    expect(run.enterBossRush(), isFalse);
    _seconds(run, 1);
    expect(run.level, originalLevel + 1);
    expect(run.coopPortalOpen, isTrue);
  });

  test(
    'legacy checkpoints with no observed boss have no guessed contenders',
    () {
      final run = _gate(defeated: const [LiteEnemyKind.forestDemon]);
      expect(_history(run), isEmpty);
      expect(run.hasBossRushGate, isFalse);
      expect(run.enterBossRush(), isFalse);
      final save = run.toJson();
      save['stageClear'] = false;
      save['bossRush'] = {
        'arena': run.inputArena,
        'roster': [
          ['luce', 3],
          ['forestDemon', 6],
          ['ombra', 9],
        ],
        'deployed': [100],
        'elapsed': 2.0,
      };
      save['enemies'] = [
        {
          'id': 100,
          'kind': 'luce',
          'position': [22.0, 11.0],
          'hp': 80,
          'maxHp': 80,
        },
      ];
      final resumed = LiteRun.fromJson(save);
      expect(resumed.bossRushActive, isTrue);
      expect(resumed.bossRushRosterSize, 3);
      expect(resumed.bossRushSecondsToNext, 28);
      expect(_history(resumed), isEmpty);
    },
  );

  test('history follows real kills in order, including repeated species', () {
    const kills = [
      LiteEnemyKind.luce,
      LiteEnemyKind.reGoblin,
      LiteEnemyKind.ombra,
      LiteEnemyKind.reGoblin,
    ];
    var run = _gate(defeated: kills);
    expect(_history(run).map((row) => (row as List).first), [
      'reGoblin',
      'ombra',
      'reGoblin',
    ]);
    expect(run.enterBossRush(), isTrue);
    final frozen = (run.toJson()['bossRush'] as Map)['roster'];
    final snapshot = run.toJson()
      ..['bossDefeats'] = _history(
        _gate(defeated: const [LiteEnemyKind.baghest]),
      );
    run = LiteRun.fromJson(snapshot);
    for (final kind in kills.skip(1)) {
      expect((run.toJson()['bossRush'] as Map)['roster'], frozen);
      final enemy = run.enemies.single;
      expect(enemy.kind, kind);
      expect(enemy.maxHp, 80);
      _hit(run, enemy);
    }
    expect(run.bossRushActive, isFalse);
    expect(_history(run).map((row) => (row as List).first), ['baghest']);
    run.stage = 17;
    run.position = run.bossRushGate;
    expect(run.enterBossRush(), isTrue);
    expect(run.enemies.single.kind, LiteEnemyKind.baghest);
  });

  test('a recorded Boss Rush entrant keeps its original form and power', () {
    const originalFloor = 24;
    final world = _gate(defeated: const [], players: 2);
    world.stage = originalFloor;
    final original =
        LiteEnemy(90001, LiteEnemyKind.arconte, const Point(18, 11), 160)
          ..livery = LiteEnemyLivery.eclissi
          ..profile = LiteEnemyProfile.forKind(
            LiteEnemyKind.arconte,
            world.difficulty,
            originFloor: originalFloor,
            champion: true,
          )
          ..chamberSeat = originalFloor
          ..exalted = true
          ..cooldown = 100;
    world.enemies.add(original);
    final originalDamage = _takeChamberStrike(world, original);
    _hit(world, original);
    expect(original.hp, 0);

    world
      ..stage = 17
      ..stageClear = true
      ..enemies.clear()
      ..projectiles.clear()
      ..loot.clear();
    world.position = world.bossRushGate;
    final beforeRush = world.toJson()
      // Changing floors normally clears these flags before starting this room.
      ..['finalBossDefeated'] = false
      ..['hitProtectionRemaining'] = 0;
    final level = world.level;
    final savedHistory = _history(world);
    final run = LiteRun.fromJson(beforeRush);
    expect(run.enterBossRush(), isTrue);
    final snapshot = run.toJson(includeEffects: true);
    final resumed = LiteRun.fromJson(snapshot);
    for (final copy in [run, resumed]) {
      final replay = copy.enemies.single;
      expect(replay.name, original.name);
      expect(replay.livery, LiteEnemyLivery.eclissi);
      expect(replay.chamberSeat, original.chamberSeat);
      expect(replay.exalted, isTrue);
      expect(replay.profile?.applyBalance, isTrue);
      expect(replay.profile?.reachScale, original.profile!.reachScale);
      expect(replay.profile?.recoveryRate, original.profile!.recoveryRate);
      expect(replay.hp, original.maxHp);
      expect(replay.maxHp, original.maxHp);
      expect(replay.attackDamage, original.attackDamage);
      expect(_takeChamberStrike(copy, replay), closeTo(originalDamage, 1e-10));
      _hit(copy, replay);
      expect(copy.bossRushActive, isFalse);
      expect(copy.level, level + 1);
      expect(copy.loot, isEmpty);
      expect(_history(copy), savedHistory);
    }
    final completed = LiteRun.fromJson(resumed.toJson());
    _seconds(completed, .125);
    expect(completed.level, level + 1);
    expect(completed.coopPortalOpen, isTrue);
  });

  test('old history keeps life and applies its chamber damage scale once', () {
    final world = _gate(defeated: const []);
    final run = LiteRun.fromJson(
      world.toJson()
        ..['bossDefeats'] = [
          ['reGoblin', 8, 177.25, null, false],
        ],
    );
    expect(run.enterBossRush(), isTrue);
    final resumed = LiteRun.fromJson(run.toJson());
    for (final copy in [run, resumed]) {
      final boss = copy.enemies.single;
      expect(boss.maxHp, 177.25);
      expect(boss.attackDamage, boss.kind.damage);
      expect(boss.livery, isNull);
      expect(boss.exalted, isFalse);
      final floorScale = 1 + LiteRun.enemyDamageBonusAt(8) / 100;
      final damage =
          (5 + .64 * boss.attackDamage) *
          copy.difficulty.enemyStrength *
          floorScale *
          floorScale;
      expect(_takeChamberStrike(copy, boss), closeTo(damage, 1e-10));
    }
  });

  test('a single contender has no extra timer, drops, unlocks or XP', () {
    var run = _gate(defeated: const [LiteEnemyKind.reGoblin], players: 2);
    final heroKey = LiteRun.heroUnlockKey(LiteHero.reGoblin);
    run.achievements.remove(heroKey);
    final before = run.toJson();
    final previousLevel = run.level;
    final previousGuestXp = run.coopFighters.single.experience;
    final previousGuestLevel = run.coopFighters.single.level;
    expect(run.enterBossRush(), isTrue);
    expect(run.bossStatus, contains('Boss Rush 1/1'));
    expect(run.bossRushSecondsToNext, isNull);
    run = LiteRun.fromJson(run.toJson());
    run
      ..hp = 25
      ..oculum = 2;
    final guest = run.coopFighters.single
      ..hp = 20
      ..oculum = 2;
    expect(guest.connected, isFalse);
    expect(
      run.setCoopControls(
        guest.account,
        const Point(0, 0),
        guest.position,
        attack: false,
      ),
      isTrue,
    );
    _hit(run, run.enemies.single);
    expect(run.bossRushActive, isFalse);
    expect(run.level, previousLevel + 1);
    expect(
      run.coopFighters.single.experience,
      previousGuestXp + 45 * previousGuestLevel,
    );
    expect(run.hp, closeTo(25 + run.maxHp * .25, 1e-8));
    expect(run.oculum, run.maxOculum);
    expect(guest.hp, closeTo(20 + guest.maxHp * .25, 1e-8));
    expect(guest.oculum, guest.maxOculum);
    expect(run.exp, before['exp']);
    expect(run.obser, before['obser']);
    expect(run.crystals, before['crystals']);
    expect(run.loot, isEmpty);
    expect(run.achievements, isNot(contains(heroKey)));
    expect(_history(run), before['bossDefeats']);
    run = LiteRun.fromJson(run.toJson());
    _seconds(run, 1);
    expect(run.enterBossRush(), isFalse);
    expect(run.level, previousLevel + 1);
  });

  test('the timer survives a downed Master with a live co-op fighter', () {
    var run = _gate(players: 2);
    expect(run.enterBossRush(), isTrue);
    run.hp = 0;
    final guest = run.coopFighters.single;
    expect(
      run.setCoopControls(
        guest.account,
        const Point(0, 0),
        guest.position,
        attack: false,
      ),
      isTrue,
    );
    _seconds(run, .5);
    final checkpoint = run.toJson();
    run = LiteRun.fromJson(checkpoint);
    expect(run.hostDown, isTrue);
    expect(run.coopFighters.single.hp, greaterThan(0));
    expect(run.bossRushActive, isTrue);
    final elapsed = (run.toJson()['bossRush'] as Map)['elapsed'];
    expect(elapsed, closeTo(.5, 1e-8));
    expect(elapsed, (checkpoint['bossRush'] as Map)['elapsed']);
  });

  test('two contenders keep the 30-second timer and preserve history', () {
    var run = _gate(defeated: const [LiteEnemyKind.luce, LiteEnemyKind.veyrth]);
    final history = _history(run);
    expect(run.enterBossRush(), isTrue);
    _seconds(run, 29.875);
    run = LiteRun.fromJson(run.toJson());
    expect(run.bossRushRosterSize, 2);
    expect(run.bossRushDeployed, 1);
    _seconds(run, .125);
    expect(run.bossRushDeployed, 2);
    expect(run.bossRushSecondsToNext, isNull);
    expect(_history(run), history);
  });

  test('Aerovyr enters the history only after the third phase is defeated', () {
    final run = _gate(defeated: const []);
    final original = LiteEnemy(
      99001,
      LiteEnemyKind.aerovyr,
      const Point(18, 11),
      80,
    )..cooldown = 1000;
    run.enemies.add(original);
    _hit(run, original);
    expect(original.hp, 40);
    expect(run.aerovyrPhase(original), 3);
    expect(_history(run), isEmpty);
    _hit(run, original);
    expect(original.hp, 0);
    expect(_history(run).map((row) => (row as List).first), ['aerovyr']);

    run.position = run.bossRushGate;
    expect(run.enterBossRush(), isTrue);
    final replay = run.enemies.single;
    _hit(run, replay);
    expect(run.aerovyrPhase(replay), 3);
    expect(run.bossRushActive, isTrue);
    _hit(run, replay);
    expect(run.bossRushActive, isFalse);
    expect(_history(run).map((row) => (row as List).first), ['aerovyr']);
  });

  test('secret bosses and their identity survive a Boss Rush checkpoint', () {
    final start = LiteRun(
      seed: LiteRun.finalStage ^ (LiteThirdAct.rooms.length * 29),
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      explorationRoutes: true,
      difficulty: LiteDifficulty.difficile,
    );
    var run = LiteRun.fromJson(
      start.toJson()
        ..['stage'] = LiteRun.finalStage
        ..['thirdRoom'] = LiteThirdAct.rooms.length
        ..['thirdRoute'] = 2
        ..['stageClear'] = true
        ..['victorious'] = true
        ..['achievements'] = ['campagna-completata', 'atto-iii-completato'],
    );
    expect(run.enterSecretAct(), isTrue);
    void clearAndAdvance() {
      for (var i = 0; !run.stageClear && i < 6; i++) {
        for (final enemy in run.enemies) {
          enemy.hp = 0;
        }
        run.step(.065);
      }
      run.position = run.portalPosition;
      expect(run.advance(), isTrue);
    }

    clearAndAdvance();
    clearAndAdvance();
    final original = run.enemies.single;
    final expected = run.secretEnemyId(original);
    expect(expected, startsWith('secret_'));
    _hit(run, original);
    expect(original.hp, 0);
    clearAndAdvance();
    for (var i = 0; !run.stageClear && i < 6; i++) {
      for (final enemy in run.enemies) {
        enemy.hp = 0;
      }
      run.step(.065);
    }
    run.position = run.bossRushGate;
    expect(run.enterBossRush(), isTrue);
    expect(run.secretEnemyId(run.enemies.single), expected);
    run = LiteRun.fromJson(run.toJson());
    expect(run.secretEnemyId(run.enemies.single), expected);
    expect(run.enemies.single.maxHp, original.maxHp);
  });
}

double _takeChamberStrike(LiteRun run, LiteEnemy boss) {
  final target = [
    for (final dx in [2.4, -2.4])
      for (final dy in [0.0, 2.4, -2.4]) boss.position + Point(dx, dy),
  ].firstWhere(run.canChamberStrike);
  run
    ..position = target
    ..shield = 0;
  boss.chamberWarning = LiteChamberWarning(
    LiteChamberPattern.croce,
    boss.position,
    target,
    .005,
  );
  final start = run.hp;
  run.step(.01);
  final damage = start - run.hp;
  expect(damage, greaterThan(0));
  return damage;
}
