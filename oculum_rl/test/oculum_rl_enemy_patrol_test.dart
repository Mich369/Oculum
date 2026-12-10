import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _world({int seed = 12, int players = 1}) => LiteRun(
  seed: seed,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.arco,
  difficulty: LiteDifficulty.medio,
  explorationRoutes: true,
  suspendedRoutes: true,
  playerCount: players,
);

(LiteRun, LiteEnemy, Point<double>, Point<double>) _byTheGap({
  int players = 1,
  LiteEnemyKind kind = LiteEnemyKind.scostubandito,
  bool approach = false,
}) {
  final run = _world(players: players)
    ..enemies.clear()
    ..obstacles.clear()
    ..fauna.clear();
  if (players > 1) {
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.ashley, LiteWeapon.guanti),
      isTrue,
    );
    run.coopFighter('guest')!.position = run.position + const Point(0, .45);
  }
  final (near, far) = run.suspendedCrossings.first;
  final spawn = approach ? near + const Point(0, 2.1) : near;
  final id = approach ? run.seed ^ 400 : 451;
  final patroller = LiteEnemy(id, kind, spawn, 100)..guard = LiteGuard(spawn);
  run.enemies.add(patroller);
  return (run, patroller, near, far);
}

void main() {
  for (final (players, blocked, label) in [
    (1, false, 'solo'),
    (2, false, 'co-op'),
    (1, true, 'near ledge obstructed'),
  ]) {
    test('a patrol killed over the gap leaves recoverable loot ($label)', () {
      var run = _world(seed: 13, players: players);
      if (players == 2) {
        expect(
          run.addCoopFighter(
            'guest',
            'Ospite',
            LiteHero.ashley,
            LiteWeapon.guanti,
          ),
          isTrue,
        );
      }
      LiteEnemy? airborne;
      for (var frame = 0; frame < 1450 && airborne == null; frame++) {
        run.step(.012);
        airborne = run.enemies
            .where(
              (enemy) =>
                  enemy.crossingOnPatrol &&
                  !run.canChamberStrike(enemy.position),
            )
            .firstOrNull;
      }
      expect(airborne, isNotNull);
      final enemy = airborne!;
      expect(enemy.kind, LiteEnemyKind.scostubandito);
      final death = enemy.position;
      const near = Point<double>(31.25, 37.8);
      const far = Point<double>(31.25, 41.75);
      expect(death.x, near.x);
      expect(death.y, greaterThan(near.y));
      expect(run.suspendedCrossings, contains((near, far)));
      if (blocked) {
        run.obstacles.add(LiteObstacle(near.x - .2, near.y - .2, .4, .4));
      }
      final ledge = blocked ? far : near;
      final saved = run.toJson();
      final row = (saved['enemies'] as List).cast<Map>().singleWhere(
        (enemyFrame) => enemyFrame['id'] == enemy.id,
      );
      // Reproduce a pending burn pulse in an authentic airborne checkpoint.
      row['hp'] = 1.0;
      row['conditions'] = [
        ['ustione', 1, .6, .001],
      ];
      run = LiteRun.fromJson(saved);
      run.step(.012);
      expect(run.enemies.any((other) => other.id == enemy.id), isFalse);
      expect(
        run.combatImpacts.any(
          (impact) =>
              impact.subjectId == enemy.id &&
              impact.position == death &&
              impact.life > 0,
        ),
        isTrue,
      );
      final coins = run.loot.singleWhere(
        (item) => item.kind == LiteLootKind.obser && item.amount == 3,
      );
      final scroll = run.loot.singleWhere(
        (item) => item.kind == LiteLootKind.scroll,
      );
      expect(coins.position, ledge);
      expect(scroll.position, ledge);

      run = LiteRun.fromJson(run.toJson(includeEffects: players == 2));
      final guest = run.coopFighter('guest');
      if (guest == null) {
        run.position = ledge;
      } else {
        guest.position = ledge;
        expect(
          run.setCoopControls('guest', const Point(0, 0), ledge, attack: false),
          isTrue,
        );
      }
      final startingCoins = run.obser;
      final startingGuestCoins = guest?.obser;
      final scrollKind = scroll.scroll!;
      int scrollCount() => guest == null
          ? run.scrolls[scrollKind.index]
          : guest.supply.scrolls[scrollKind] ?? 0;
      final startingScrolls = scrollCount();
      run.step(.04);
      expect(run.obser, startingCoins + 3);
      if (guest != null) expect(guest.obser, startingGuestCoins! + 3);
      expect(scrollCount(), startingScrolls + 1);
      for (var tick = 0; tick < 10; tick++) {
        run.step(.012);
      }
      expect(run.obser, startingCoins + 3);
      expect(scrollCount(), startingScrolls + 1);
    });
  }

  test('stock map creates a roaming patroller while the player stays in the atrium', () {
    final run = _world(seed: 13);
    expect(run.inExplorationAtrium(run.position), isTrue);
    final initial = {for (final foe in run.enemies) foe.id: foe.position};
    LiteEnemy? crossing;
    for (var frame = 0; frame < 1000 && crossing == null; frame++) {
      run.step(.025);
      crossing = run.enemies.where((foe) => foe.crossingOnPatrol).firstOrNull;
    }
    expect(crossing, isNotNull);
    expect(crossing!.guard?.mode, LiteGuardMode.ronda);
    expect(initial[crossing.id]!.distanceTo(crossing.position), greaterThan(2));
    expect(run.inExplorationAtrium(crossing.position), isFalse);
    expect(run.burstTraceFor(-crossing.id), isNotNull);
    expect(run.obser, 0);
  });

  test(
    'a distant enrolled guard walks to the launch ledge before taking off',
    () {
      final (run, foe, near, _) = _byTheGap(approach: true);
      final original = foe.position;
      const step = .014;
      var walked = 0;
      for (var i = 0; i < 330 && !foe.crossingOnPatrol; i++) {
        final before = foe.position;
        run.step(step);
        if (!foe.crossingOnPatrol) {
          expect(foe.position.distanceTo(before), lessThan(.07));
          if (foe.position != before) walked++;
        }
        expect(run.inExplorationAtrium(foe.position), isFalse);
      }
      expect(walked, greaterThan(20));
      expect(original.distanceTo(near), greaterThan(2));
      expect(foe.crossingOnPatrol, isTrue);
      expect(run.burstTraceFor(-foe.id)?.origin, near);
    },
  );

  test(
    'a patrol flight has intermediate positions and resumes in a coop frame',
    () {
      final (run, foe, near, far) = _byTheGap(players: 2);
      run.step(.09);
      expect(foe.crossingOnPatrol, isTrue);
      expect(foe.position.distanceTo(near), greaterThan(.9));
      expect(foe.position.distanceTo(far), greaterThan(1.4));
      final guest = LiteRun.fromJson(run.toJson(includeEffects: true));
      final save = LiteRun.fromJson(run.toJson());
      expect(guest.enemies.single.position, foe.position);
      expect(guest.enemies.single.crossingOnPatrol, isTrue);
      expect(
        guest.burstTraceFor(-foe.id)?.end,
        run.burstTraceFor(-foe.id)?.end,
      );
      for (final world in [run, save]) {
        final enemy = world.enemies.single;
        for (var slice = 0; slice < 30 && enemy.crossingOnPatrol; slice++) {
          final before = enemy.position;
          world.step(.012);
          expect(enemy.position.distanceTo(before), lessThanOrEqualTo(.17));
        }
        expect(enemy.position, far);
        expect(enemy.crossingOnPatrol, isFalse);
        expect(world.obser, 0);
        expect(
          world.achievements.where(
            (item) => item.startsWith('passaggio-scatto'),
          ),
          isEmpty,
        );
      }
    },
  );

  test(
    'an obstruction at the edge of a landing forces a continuous return',
    () {
      final (run, foe, near, far) = _byTheGap();
      run.step(.11);
      expect(foe.crossingOnPatrol, isTrue);
      // The box does not cover the centre. It covers part of the body radius.
      run.obstacles.add(
        LiteObstacle(far.x + foe.radius * .55, far.y - .12, .24, .24),
      );
      final before = foe.position;
      run.step(.035);
      expect(foe.position.distanceTo(near), lessThan(before.distanceTo(near)));
      expect(foe.position, isNot(near));
      for (var i = 0; i < 50 && foe.crossingOnPatrol; i++) {
        run.step(.01);
      }
      expect(foe.position, near);
      expect(foe.crossingOnPatrol, isFalse);
    },
  );

  test('a trapped airborne patrol resumes toward a reopened landing', () {
    final (run, foe, near, far) = _byTheGap(players: 2);
    run.step(.15);
    expect(foe.crossingOnPatrol, isTrue);
    final lane = far - near;
    final direction = lane * (1 / lane.magnitude);
    LiteObstacle cover(Point<double> at) =>
        LiteObstacle(at.x - .10, at.y - .10, .20, .20, breakable: true);

    final blockedLanding = cover(far);
    run.obstacles.add(blockedLanding);
    run.step(.025);
    final blockedReturn = cover(foe.position - direction * .80);
    run.obstacles.add(blockedReturn);
    run.step(.12);
    final held = foe.position;
    run.step(.12);
    expect(foe.position, held);
    expect(foe.crossingOnPatrol, isTrue);
    final savedEnemy = (run.toJson()['enemies'] as List).single as Map;
    expect((savedEnemy['patrolFlight'] as List).last, isTrue);

    run.obstacles.remove(blockedLanding);
    final copies = [
      run,
      LiteRun.fromJson(run.toJson()),
      LiteRun.fromJson(run.toJson(includeEffects: true)),
    ];
    for (final copy in copies) {
      final enemy = copy.enemies.single;
      for (var i = 0; i < 50 && enemy.crossingOnPatrol; i++) {
        final before = enemy.position;
        copy.step(.01);
        expect(enemy.position.distanceTo(before), lessThanOrEqualTo(.132));
        expect(enemy.position.distanceTo(far), lessThan(before.distanceTo(far)));
        expect(copy.inExplorationAtrium(enemy.position), isFalse);
      }
      expect(enemy.position, far);
      expect(enemy.crossingOnPatrol, isFalse);
      expect(copy.obser, 0);
    }
  });

  test('a scripted boss never takes a patrol crossing', () {
    final (run, boss, near, _) = _byTheGap(kind: LiteEnemyKind.fayrek);
    run.step(.21);
    expect(boss.crossingOnPatrol, isFalse);
    expect(boss.position, near);
    expect(run.burstTraceFor(-boss.id), isNull);
  });
}
