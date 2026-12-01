import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _player = Point<double>(14, 11);
const _foe = Point<double>(17, 11);

LiteRun _run(int seed, LiteDifficulty difficulty, {int players = 1}) =>
    LiteRun(
        seed: seed,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        difficulty: difficulty,
        playerCount: players,
        explorationRoutes: false,
      )
      ..position = _player
      ..obstacles.clear()
      ..enemies.clear()
      ..fauna.clear();

(LiteRun, LiteEnemy) _case(
  int seed,
  LiteDifficulty difficulty,
  LiteEnemyKind kind,
  double hp,
) {
  final run = _run(seed, difficulty);
  final foe = LiteEnemy(400, kind, _foe, 100)
    ..hp = hp
    ..cooldown = 0;
  run.enemies.add(foe);
  run.step(.025);
  return (run, foe);
}

(LiteRun, LiteEnemy) _solrelOpen({int players = 1}) {
  for (var seed = 1; seed <= 120; seed++) {
    final run = _run(seed, LiteDifficulty.oculum, players: players);
    if (players > 1) {
      expect(
        run.addCoopFighter(
          'guest',
          'Ospite',
          LiteHero.ashley,
          LiteWeapon.guanti,
        ),
        isTrue,
      );
      run.coopFighter('guest')!.position = _player + const Point(1, 3);
    }
    final foe = LiteEnemy(400, LiteEnemyKind.solrel, _foe, 500)
      ..hp = 100
      ..cooldown = 0;
    run.enemies.add(foe);
    run.step(.025);
    if (run.enemyOpenWarnings(foe).isNotEmpty) return (run, foe);
  }
  throw StateError('Expected a deterministic Solrel Open seed');
}

(LiteRun, LiteEnemy) _storm(int seed) {
  final base = _run(seed, LiteDifficulty.oculum);
  final run = LiteRun.fromJson(
    base.toJson()
      ..['stage'] = LiteRun.finalStage
      ..['thirdRoom'] = LiteThirdAct.rooms.length
      ..['thirdRoute'] = 2
      ..['stageClear'] = true
      ..['victorious'] = true
      ..['achievements'] = ['campagna-completata', 'atto-iii-completato'],
  );
  expect(run.enterSecretAct(), isTrue);
  void wipeWave() {
    for (final creature in run.enemies) {
      creature.hp = 0;
    }
    run.step(.055);
  }

  while (run.secretDepth < 11) {
    for (var wave = 0; !run.stageClear && wave < 4; wave++) {
      wipeWave();
    }
    expect(run.stageClear, isTrue);
    run.position = LiteSecretAct.exit;
    expect(run.advanceSecretAct(), isTrue);
  }
  LiteEnemy? named() => run.enemies
      .where((foe) => run.secretEnemyId(foe) == 'smiling_storm')
      .firstOrNull;
  for (var wave = 0; named() == null && wave < 3; wave++) {
    wipeWave();
  }
  final storm = named()!;
  run.enemies.removeWhere((other) => other != storm);
  run.obstacles.clear();
  run.position = const Point(67, 27);
  storm
    ..position = const Point(64, 27)
    ..cooldown = 0
    ..windup = 0;
  return (run, storm);
}

void main() {
  test('rank boundaries are inclusive only for the higher Oculum chance', () {
    final observed = <String, int>{};
    void sample(
      String key,
      LiteEnemyKind kind,
      LiteDifficulty difficulty,
      double hp,
    ) {
      var count = 0;
      for (var seed = 1; seed <= 80; seed++) {
        final (run, foe) = _case(seed, difficulty, kind, hp);
        if (run.enemyOpenWarnings(foe).isNotEmpty) count++;
      }
      observed[key] = count;
    }

    sample('normal_at', LiteEnemyKind.solrel, LiteDifficulty.oculum, 20);
    sample('normal_above', LiteEnemyKind.solrel, LiteDifficulty.oculum, 20.01);
    sample('elite_at', LiteEnemyKind.pustryth, LiteDifficulty.oculum, 35);
    sample('elite_above', LiteEnemyKind.pustryth, LiteDifficulty.oculum, 35.01);
    sample('elite_hard', LiteEnemyKind.pustryth, LiteDifficulty.difficile, 1);
    expect(observed['normal_at'], greaterThan(30), reason: '$observed');
    expect(observed['elite_at'], greaterThan(35), reason: '$observed');
    for (final caseName in ['normal_above', 'elite_above', 'elite_hard']) {
      expect(observed[caseName], lessThan(8), reason: '$observed');
    }
    final run = _run(1, LiteDifficulty.oculum);
    expect(
      run.threatRankFor(LiteEnemy(2, LiteEnemyKind.divoramitu, _foe, 100)),
      LiteThreatRank.miniBoss,
    );
    expect(LiteThreatRank.miniBoss.openHealthThreshold, .40);
    expect(
      run.threatRankFor(LiteEnemy(3, LiteEnemyKind.divoramituBoss, _foe, 100)),
      LiteThreatRank.boss,
    );
    expect(LiteThreatRank.boss.openHealthThreshold, .50);
  });

  test('a miss spends one decision per window across frames and save/load', () {
    final (run, foe) = _case(
      10,
      LiteDifficulty.moltoFacile,
      LiteEnemyKind.solrel,
      100,
    );
    expect(foe.openDecisions, 1);
    expect(foe.openSpent, isFalse);
    final copy = LiteRun.fromJson(run.toJson());
    final replayed = copy.enemies.single;
    for (var step = 0; step < 60; step++) {
      replayed
        ..cooldown = 0
        ..windup = 0;
      copy.step(.01);
    }
    expect(replayed.openDecisions, 1);
    expect(replayed.openSpent, isFalse);
  });

  test(
    'the announced solar fan survives a host/guest frame and fires once',
    () {
      final (run, foe) = _solrelOpen(players: 2);
      expect(foe.openDecisions, 1);
      final angle = run.enemyOpenWarnings(foe).single;
      expect(angle.label, LiteHero.solrel.openName);
      expect(angle.shape, 'cone');
      expect(run.projectiles, isEmpty);
      final after = LiteRun.fromJson(run.toJson(includeEffects: true));
      final replayed = after.enemies.single;
      expect(after.playerCount, 2);
      expect(after.enemyOpenWarnings(replayed).single.target, angle.target);
      expect(
        after.enemyOpenWarnings(replayed).single.remaining,
        angle.remaining,
      );
      for (var step = 0; replayed.attacking && step < 180; step++) {
        after.step(.008);
      }
      expect(replayed.attacking, isFalse);
      expect(
        after.projectiles.where(
          (shot) => shot.kind == LiteProjectileKind.solrelDisc,
        ),
        hasLength(15),
      );
      expect(replayed.openSpent, isTrue);
      expect(replayed.openDecisions, 1);
      final restoredAfter = LiteRun.fromJson(after.toJson());
      for (var pulse = 0; pulse < 80; pulse++) {
        restoredAfter.hp = restoredAfter.maxHp;
        restoredAfter.step(.085);
        if (restoredAfter.enemies.isEmpty) break;
      }
      expect(restoredAfter.enemies.single.openDecisions, 1);
      expect(
        restoredAfter.enemyOpenWarnings(restoredAfter.enemies.single),
        isEmpty,
      );
    },
  );

  test(
    'losing a visible target cancels a queued Open and cover starts none',
    () {
      final (run, foe) = _solrelOpen();
      final wall = LiteObstacle(15, 8, .4, 6);
      run.obstacles.add(wall);
      run.step(.035);
      expect(run.enemyOpenWarnings(foe), isEmpty);
      expect(foe.openDecisions, 1);
      expect(run.projectiles, isEmpty);

      final blocked = _run(3, LiteDifficulty.oculum)..obstacles.add(wall);
      final another = LiteEnemy(400, LiteEnemyKind.solrel, _foe, 100)
        ..hp = 8
        ..cooldown = 0;
      blocked.enemies.add(another);
      blocked.step(.05);
      expect(another.openDecisions, 0);
    },
  );

  test('Tempesta has its own warning at the real miniboss threshold', () {
    var foundAt = 0, foundAbove = 0;
    for (var seed = 1; seed <= 18; seed++) {
      final (run, foe) = _storm(seed);
      expect(run.threatRankFor(foe), LiteThreatRank.miniBoss);
      foe.hp = foe.maxHp * .40001;
      run.step(.017);
      if (run.secretRosterCue(foe)?.id == 'tempesta-fulmine') foundAbove++;
      final (injured, storm) = _storm(seed);
      storm.hp = storm.maxHp * .40;
      injured.step(.017);
      if (injured.secretRosterCue(storm)?.id == 'tempesta-fulmine') {
        final copy = LiteRun.fromJson(injured.toJson(includeEffects: true));
        expect(
          copy.secretRosterCue(copy.enemies.single)?.id,
          'tempesta-fulmine',
        );
        expect(copy.enemies.single.openSpent, isTrue);
        foundAt++;
      }
    }
    expect(foundAt, greaterThan(6));
    expect(foundAbove, lessThan(4));
  });

  test('fauna and unsupported kits have no Open decisions even at 1% Life', () {
    final (run, foe) = _case(4, LiteDifficulty.oculum, LiteEnemyKind.gablyn, 1);
    expect(foe.openDecisions, 0);
    expect(run.enemyOpenWarnings(foe), isEmpty);
    final (peaceful, animal) = _case(
      4,
      LiteDifficulty.oculum,
      LiteEnemyKind.gambio,
      1,
    );
    expect(animal.openDecisions, 0);
    expect(peaceful.enemyOpenWarnings(animal), isEmpty);
  });
}
