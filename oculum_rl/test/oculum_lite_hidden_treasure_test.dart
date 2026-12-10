import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _approaches = {
  LiteHiddenTreasureRoute.loggia: [
    Point<double>(5.65, 23.35),
    Point<double>(5.65, 19.80),
    Point<double>(7.30, 19.80),
    Point<double>(7.30, 15.05),
  ],
  LiteHiddenTreasureRoute.cripta: [
    Point<double>(5.0, 30.90),
    Point<double>(5.0, 36.10),
    Point<double>(7.48, 36.50),
    Point<double>(7.48, 42.05),
  ],
  LiteHiddenTreasureRoute.balcone: [
    Point<double>(46.7, 36.55),
    Point<double>(46.7, 40.45),
    Point<double>(45.20, 41.22),
    Point<double>(45.20, 45.63),
  ],
};

LiteRun _start(int seed, {bool coop = false}) => LiteRun(
  seed: seed,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.arco,
  explorationRoutes: true,
  suspendedRoutes: true,
  playerCount: coop ? 2 : 1,
);

LiteRun _withRoute(
  LiteHiddenTreasureRoute route, {
  bool coop = false,
  bool hard = false,
}) {
  for (var seed = 1; seed <= 256; seed++) {
    final run = _start(seed, coop: coop);
    if (run.hiddenTreasureRoute == route &&
        run.secretRoomChamber == route.chamber &&
        run.hiddenTreasureCombat == hard) {
      return run;
    }
  }
  throw StateError('No seed produced ${route.name}, hard=$hard');
}

LiteRun _roundTrip(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

void _walkTo(LiteRun run, Point<double> target, {LiteCoopFighter? guest}) {
  for (var i = 0; i < 280; i++) {
    final current = guest?.position ?? run.position;
    final offset = target - current;
    if (offset.magnitude < .13) return;
    final step = offset * (1 / offset.magnitude);
    if (guest == null) {
      run.step(.037, move: step, walk: true);
    } else {
      expect(
        run.setCoopControls(
          guest.account,
          step,
          target,
          attack: false,
          slow: true,
        ),
        isTrue,
      );
      run.step(.037);
    }
  }
  fail(
    'Walk did not reach ${run.hiddenTreasureRoute} $target from ${guest?.position ?? run.position}',
  );
}

Iterable<LiteObstacle> _urns(LiteRun run, LiteHiddenTreasureRoute route) =>
    run.obstacles.where(
      (obstacle) =>
          obstacle.amphoraObser != null &&
          route.chamber.contains(obstacle.center),
    );

void main() {
  for (final route in _approaches.keys) {
    test('walks both ways across invisible support in ${route.name}', () {
      final run = _withRoute(route);
      expect(_start(run.seed).hiddenTreasureRoute, route);
      expect(run.secretRoomRevealed, isFalse);
      expect(run.suspendedPlatforms, containsAll(route.bridge));
      expect(run.visibleSuspendedPlatforms, isNot(contains(route.chamber)));
      expect(run.visibleSuspendedPlatforms.any(route.bridge.contains), isFalse);
      expect(_urns(run, route), isEmpty);
      expect(
        run.floorChests.where((item) => item.position == route.chest),
        isEmpty,
      );
      expect(_roundTrip(run).hiddenTreasureRoute, route);

      run.enemies.clear();
      run.fauna.clear();
      final way = _approaches[route]!;
      run.position = way.first;
      for (final waypoint in way.skip(1)) {
        _walkTo(run, waypoint);
      }
      _walkTo(run, route.chest);
      expect(run.secretRoomRevealed, isTrue);
      expect(run.visibleSuspendedPlatforms, contains(route.chamber));
      expect(run.visibleSuspendedPlatforms.any(route.bridge.contains), isFalse);
      expect(_urns(run, route).length, inInclusiveRange(8, 10));
      expect(
        run.floorChests.where((item) => item.position == route.chest),
        hasLength(1),
      );
      expect(run.openFloorChest(), isTrue);
      expect(run.openFloorChest(), isFalse);

      final restored = _roundTrip(run);
      expect(restored.floorChests.last.state, LiteFloorChestState.open);
      expect(restored.obser, run.obser);
      expect(restored.openFloorChest(), isFalse);
      final cover = _urns(
        restored,
        route,
      ).map((jar) => (jar.center, jar.amphoraObser));
      expect(
        cover,
        orderedEquals(
          _urns(run, route).map((jar) => (jar.center, jar.amphoraObser)),
        ),
      );
      for (final waypoint in way.reversed) {
        _walkTo(restored, waypoint);
      }
      expect(restored.position.distanceTo(way.first), lessThan(.14));
    });
  }

  test(
    'a connected guest discovers the same cache and receives its share once',
    () {
      const route = LiteHiddenTreasureRoute.cripta;
      var run = _withRoute(route, coop: true);
      run.enemies.clear();
      run.fauna.clear();
      expect(
        run.addCoopFighter(
          'guest',
          'Ospite',
          LiteHero.evasore,
          LiteWeapon.arco,
        ),
        isTrue,
      );
      var guest = run.coopFighter('guest')!;
      final way = _approaches[route]!;
      guest.position = way.first;
      for (final waypoint in way.skip(1)) {
        _walkTo(run, waypoint, guest: guest);
      }
      _walkTo(run, route.chest, guest: guest);
      expect(run.secretRoomRevealed, isTrue);
      expect(run.position.distanceTo(route.chest), greaterThan(10));
      expect(run.openFloorChest(guest), isTrue);
      expect(run.openFloorChest(guest), isFalse);
      final reward = 34 + (run.seed + run.stage * 3) % 5;
      expect(run.obser, reward);
      expect(guest.obser, reward);

      final jar = _urns(
        run,
        route,
      ).firstWhere((item) => item.amphoraObser! > 0);
      for (var i = 0; i < 2; i++) {
        run.projectiles.add(
          LiteProjectile(
            position: jar.center,
            direction: const Point(1, 0),
            speed: 5,
            remaining: 1,
            damage: 35,
            fromEnemy: false,
          ),
        );
      }
      run.step(.02);
      expect(_urns(run, route), isNot(contains(jar)));
      expect(
        run.loot
            .where(
              (drop) =>
                  drop.kind == LiteLootKind.obser &&
                  drop.position.distanceTo(jar.center) < .12,
            )
            .map((d) => d.amount),
        [jar.amphoraObser],
      );
      run = _roundTrip(run);
      guest = run.coopFighter('guest')!;
      expect(run.openFloorChest(guest), isFalse);
      expect(run.obser, reward);
      expect(guest.obser, reward);
      expect(
        _urns(run, route).any((item) => item.center == jar.center),
        isFalse,
      );
      expect(
        run.loot
            .where(
              (drop) =>
                  drop.kind == LiteLootKind.obser &&
                  drop.position.distanceTo(jar.center) < .12,
            )
            .map((d) => d.amount),
        [jar.amphoraObser],
      );
    },
  );

  test(
    'legacy checkpoint retains its secret gate and no invisible floor is added',
    () {
      final original = _withRoute(LiteHiddenTreasureRoute.loggia);
      final oldSave = _start(original.seed).toJson()..remove('hiddenTreasure');
      oldSave['obstacles'] = [
        {
          'x': 18.6,
          'y': 19.6,
          'w': 3.8,
          'h': .6,
          'breakable': true,
          'secretGate': true,
          'hp': 22,
        },
      ];
      final old = LiteRun.fromJson(oldSave);
      expect(old.hiddenTreasureRoute, isNull);
      expect(old.suspendedPlatforms, old.visibleSuspendedPlatforms);
      expect(old.obstacles.where((wall) => wall.secretGate), hasLength(1));
    },
  );

  test('the third hard cache adds a boss and protects its relic across checkpoints', () {
    const route = LiteHiddenTreasureRoute.loggia;
    var run = _withRoute(route, coop: true, hard: true);
    expect(run.hiddenTreasureChallenges, 0);
    run.achievements.addAll([
      'sfida-stanza-segreta:sala-precedente-1',
      'sfida-stanza-segreta:sala-precedente-2',
    ]);
    run.enemies.clear();
    run.fauna.clear();
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    run.coopFighter('guest')!.position = route.chest;
    run.setCoopControls('guest', const Point(0, 0), route.chest, attack: false);
    run.step(.02);
    final guards = run.enemies
        .map((enemy) => (enemy.id, enemy.kind, enemy.maxHp))
        .toList();
    expect(guards, hasLength(4));
    expect(run.hiddenTreasureChallenges, 3);
    expect(run.enemies.where((enemy) => enemy.kind.boss), hasLength(1));
    final elite = run.enemies.singleWhere((enemy) => enemy.kind.elite);
    final ordinary = _start(run.seed, coop: true)
      ..enemies.clear()
      ..fauna.clear();
    ordinary.step(.02);
    final ordinaryElite = ordinary.enemies.singleWhere(
      (enemy) => enemy.kind == elite.kind,
    );
    expect(elite.maxHp, closeTo(ordinaryElite.maxHp * 1.5, 1e-8));
    expect(run.hiddenTreasureGuarded, isTrue);
    expect(run.openFloorChest(run.coopFighter('guest')), isFalse);

    run = _roundTrip(run);
    expect(run.hiddenTreasureGuarded, isTrue);
    expect(
      run.enemies.map((enemy) => (enemy.id, enemy.kind, enemy.maxHp)),
      guards,
    );
    expect(run.hiddenTreasureChallenges, 3);
    for (final enemy in run.enemies) {
      enemy.hp = 0;
    }
    run.step(.02);
    expect(run.hiddenTreasureGuarded, isFalse);
    final guest = run.coopFighter('guest')!;
    expect(run.openFloorChest(guest), isTrue);
    expect(run.secretRelics(guest), hasLength(1));
    expect(run.secretRelics(), isEmpty);
    expect(run.openFloorChest(guest), isFalse);
    final prize = run.secretRelics(guest).single;
    final checkpoint = _roundTrip(run);
    expect(checkpoint.hiddenTreasureChallenges, 3);
    expect(checkpoint.secretRelics(checkpoint.coopFighter('guest')), [prize]);
    expect(checkpoint.openFloorChest(checkpoint.coopFighter('guest')), isFalse);
  });

  test('the plate order offers a separate shield once after the challenge', () {
    const route = LiteHiddenTreasureRoute.cripta;
    var run = _withRoute(route, hard: true);
    run.enemies.clear();
    run.fauna.clear();
    run.position = route.chest;
    run.step(.02);
    expect(run.hiddenTreasurePlates, isEmpty);
    for (final guard in run.enemies) {
      guard.hp = 0;
    }
    run.step(.02);
    final plates = run.hiddenTreasurePlates;
    expect(plates.map((plate) => plate.order), [1, 2, 3]);
    expect(run.canOpenFloorChest(), isTrue);
    expect(run.secretRelics(), isEmpty);
    final shieldBefore = run.shield;
    run.position = plates[1].position;
    run.step(.02);
    expect(run.hiddenTreasurePlates.where((plate) => plate.pressed), isEmpty);
    run.position = plates[0].position;
    run.step(.02);
    expect(
      run.hiddenTreasurePlates.where((plate) => plate.pressed),
      hasLength(1),
    );
    run = _roundTrip(run);
    for (final plate in plates.skip(1)) {
      run.position = plate.position;
      run.step(.02);
    }
    expect(run.shield, greaterThan(shieldBefore));
    final shieldAfter = run.shield;
    for (final plate in plates) {
      run.position = plate.position;
      run.step(.02);
    }
    expect(run.shield, shieldAfter);
    expect(run.secretRelics(), isEmpty);
  });

  test('only an owner becomes invisible at three seconds and restores the coop frame', () {
    final fixture = _start(7401, coop: true);
    fixture.enemies.clear();
    fixture.fauna.clear();
    expect(
      fixture.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.arco,
      ),
      isTrue,
    );
    final snapshot = fixture.toJson()
      ..['secretRelics'] = {
        'guest': [LiteSecretRelic.stillnessRing.name],
      };
    final run = LiteRun.fromJson(snapshot);
    final guest = run.coopFighter('guest')!;
    expect(run.hasSecretRelic(LiteSecretRelic.stillnessRing, guest), isTrue);
    expect(run.hasSecretRelic(LiteSecretRelic.stillnessRing), isFalse);
    for (var i = 0; i < 29; i++) {
      run.setCoopControls(
        guest.account,
        const Point(0, 0),
        guest.position,
        attack: false,
      );
      run.step(.10);
    }
    expect(run.stillnessRingInvisible(guest.id), isFalse);
    run.setCoopControls(
      guest.account,
      const Point(0, 0),
      guest.position,
      attack: false,
    );
    run.step(.12);
    expect(run.stillnessRingInvisible(guest.id), isTrue);
    expect(run.stillnessRingInvisible(0), isFalse);
    final replica = _roundTrip(run);
    final actor = replica.coopFighter('guest')!;
    expect(replica.stillnessRingInvisible(actor.id), isTrue);
    expect(
      replica.setCoopControls(
        actor.account,
        const Point(1, 0),
        actor.position,
        attack: false,
      ),
      isTrue,
    );
    replica.step(.033);
    expect(replica.stillnessRingInvisible(actor.id), isFalse);
  });
}
