import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _stage(int seed, {int players = 1, LiteHero hero = LiteHero.evasore}) =>
    LiteRun(
      seed: seed,
      explorationRoutes: true,
      suspendedRoutes: true,
      hero: hero,
      weapon: LiteWeapon.guanti,
      playerCount: players,
    );

(int, int) _mimicSeed() {
  for (var seed = 251; seed < 273; seed++) {
    final preview = _stage(seed);
    for (final (index, chest) in preview.floorChests.indexed) {
      preview.position = chest.position;
      preview.step(.01);
      if (preview.enemies.any(preview.isFloorMimic)) return (seed, index);
    }
  }
  throw StateError('No Mimic in the tested seeds');
}

void main() {
  test(
    'a closed Mimic wakes at 1.3 metres from a connected guest only once',
    () {
      final (seed, index) = _mimicSeed();
      final run = _stage(seed, players: 2);
      final chest = run.floorChests[index];
      expect(chest.state, LiteFloorChestState.closed);
      run.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.guanti,
      );
      final guest = run.coopFighters.single;
      final outside = chest.position + const Point<double>(0, 1.31);
      final inside = chest.position + const Point<double>(0, 1.29);
      guest.position = outside;
      run.setCoopControls(
        'guest',
        const Point(0, 0),
        chest.position,
        attack: false,
      );
      run.step(.02);
      expect(run.floorChests[index].state, LiteFloorChestState.closed);
      expect(run.canOpenFloorChest(guest), isFalse);
      expect(run.enemies.where(run.isFloorMimic), isEmpty);

      guest.position = inside;
      run.step(.02);
      expect(run.floorChests[index].state, LiteFloorChestState.awakened);
      final first = run.enemies.singleWhere(run.isFloorMimic);
      expect(first.name, 'Mimic');
      final restored = LiteRun.fromJson(run.toJson());
      expect(restored.floorChests[index].state, LiteFloorChestState.awakened);
      for (var i = 0; i < 8; i++) {
        restored.step(.02);
      }
      expect(restored.enemies.where(restored.isFloorMimic).single.id, first.id);
      expect(restored.openFloorChest(restored.coopFighters.single), isFalse);
    },
  );

  test('real treasure shares the reward once via the co-op R action', () {
    final (seed, mimicIndex) = _mimicSeed();
    final index = 1 - mimicIndex;
    final run = _stage(seed, players: 2);
    run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.guanti);
    final guest = run.coopFighters.single;
    guest.position = run.floorChests[index].position;
    expect(run.canOpenFloorChest(guest), isTrue);
    expect(run.canOpenFloorChest(), isFalse);
    final previous = (run.obser, guest.obser);
    expect(run.useRest(guest), isTrue);
    expect(run.obser, greaterThan(previous.$1));
    expect(guest.obser - previous.$2, run.obser - previous.$1);
    expect(run.floorChests[index].state, LiteFloorChestState.open);
    final restored = LiteRun.fromJson(run.toJson());
    expect(restored.useRest(restored.coopFighters.single), isFalse);
    expect(restored.obser, run.obser);
    expect(
      restored.loot.where((drop) => drop.kind == LiteLootKind.greenStone),
      hasLength(1),
    );
  });

  LiteObstacle screenChest(LiteRun run, int index) {
    final site = run.floorChests[index].position;
    run.position = site - const Point<double>(1.15, 0);
    return LiteObstacle(site.x - .59, site.y - .47, .24, .94, breakable: true);
  }

  test('solid cover blocks chest interaction until the way opens', () {
    final run = _stage(251);
    final cover = screenChest(run, 0);
    run.obstacles.add(cover);
    final before = run.obser;
    expect(run.canOpenFloorChest(), isFalse);
    expect(run.useRest(), isFalse);
    expect(run.obser, before);
    expect(run.floorChests.first.state, LiteFloorChestState.closed);

    run.obstacles.remove(cover);
    expect(run.useRest(), isTrue);
    expect(run.useRest(), isFalse);
    expect(run.floorChests.first.state, LiteFloorChestState.open);
    expect(run.obser, greaterThan(before));
  });

  test('solid cover prevents a Mimic waking across the barrier', () {
    final run = _stage(251);
    final cover = screenChest(run, 1);
    run.obstacles.add(cover);
    run.step(.02);
    expect(run.floorChests[1].state, LiteFloorChestState.closed);
    expect(run.enemies.where(run.isFloorMimic), isEmpty);

    run.obstacles.remove(cover);
    run.step(.02);
    expect(run.floorChests[1].state, LiteFloorChestState.awakened);
    expect(run.enemies.where(run.isFloorMimic), hasLength(1));
  });

  bool visible(LiteRun run, Point<double> site) =>
      run.floorTraps.any((trap) => trap.position == site);

  test('the 160 degree party cone and solid cover control trap visibility', () {
    final run = _stage(251, players: 2);
    final site = run.suspendedTrapSites.first;
    run.position = site - const Point<double>(2, 0);
    Point<double> direction(double degrees) {
      final radians = degrees * pi / 180;
      return Point(cos(radians), sin(radians));
    }

    run.aim = direction(79.95);
    expect(visible(run, site), isTrue);
    run.aim = direction(80.05);
    expect(visible(run, site), isFalse);
    run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.guanti);
    final guest = run.coopFighters.single;
    guest.position = run.position;
    run.setCoopControls('guest', const Point(0, 0), site, attack: false);
    expect(visible(run, site), isTrue);
    final wall = LiteObstacle(site.x - 1.15, site.y - .7, .25, 1.4);
    run.obstacles.add(wall);
    expect(visible(run, site), isFalse);
    run.obstacles.remove(wall);
    guest.hp = 0;
    expect(visible(run, site), isFalse);
  });

  test('bat form reveals traps in all directions within ten metres', () {
    final host = _stage(251, hero: LiteHero.vampiro);
    final site = host.suspendedTrapSites.first;
    host.position = site + const Point<double>(9.98, 0);
    const facing = Point<double>(1, 0);
    host.aim = facing;
    expect(visible(host, site), isFalse);
    expect(host.special(host.position + facing), isTrue);
    expect(host.night.bat, greaterThan(0));
    expect(visible(host, site), isTrue);
    host.position = site + const Point<double>(10.02, 0);
    expect(visible(host, site), isFalse);

    final party = _stage(251, players: 2);
    party.aim = facing;
    party.addCoopFighter(
      'guest',
      'Ospite',
      LiteHero.vampiro,
      LiteWeapon.guanti,
    );
    final guest = party.coopFighters.single;
    guest.position = site + const Point<double>(8, 0);
    party.setCoopControls(
      'guest',
      const Point(0, 0),
      guest.position + facing,
      attack: false,
      dodge: true,
    );
    expect(guest.night.bat, greaterThan(0));
    expect(visible(party, site), isTrue);
    final wall = LiteObstacle(site.x + .85, site.y - .7, .25, 1.4);
    party.obstacles.add(wall);
    expect(visible(party, site), isFalse);
  });

  test(
    'contact raises the stalagmite and the same step cannot damage twice',
    () {
      final run = _stage(251)
        ..enemies.clear()
        ..stageClear = true;
      final site = run.suspendedTrapSites.first;
      run.position = site - const Point<double>(2, 0);
      run.aim = const Point(1, 0);
      LiteFloorTrap nearby(LiteRun world) =>
          world.floorTraps.singleWhere((trap) => trap.position == site);
      final before = run.hp + run.shield;
      for (var i = 0; i < 40; i++) {
        run.step(.1);
      }
      expect(nearby(run).active, isFalse);
      expect(run.hp + run.shield, before);
      run.position = site;
      run.step(.01);
      expect(nearby(run).active, isTrue);
      expect(nearby(run).eruption, greaterThan(0));
      final damaged = run.hp + run.shield;
      expect(damaged, lessThan(before));
      final restored = LiteRun.fromJson(run.toJson());
      expect(nearby(restored).eruption, greaterThan(0));
      for (var i = 0; i < 44; i++) {
        restored.step(.1);
      }
      expect(nearby(restored).active, isFalse);
      expect(restored.hp + restored.shield, damaged);
      restored.position = site - const Point<double>(2, 0);
      restored.step(.02);
      restored.position = site;
      restored.step(.02);
      expect(restored.hp + restored.shield, lessThan(damaged));
    },
  );

  test('a guest entering a raised stalagmite takes one hit across save', () {
    final run = _stage(251, players: 2);
    run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.guanti);
    final guest = run.coopFighters.single;
    final site = run.suspendedTrapSites.first;
    final previous = guest.hp + guest.shield;
    run.position = site;
    run.step(.02);
    expect(guest.hp + guest.shield, previous);

    guest.position = site;
    run.setCoopControls('guest', const Point(0, 0), site, attack: false);
    run.step(.02);
    final damaged = guest.hp + guest.shield;
    expect(damaged, lessThan(previous));

    final restored = LiteRun.fromJson(run.toJson());
    restored.step(.20);
    final copied = restored.coopFighters.single;
    expect(copied.hp + copied.shield, damaged);
  });

  for (final players in [1, 2]) {
    test('a party trigger reveals the raised trap behind the fighter ($players)', () {
      const away = Point<double>(-1, 0);
      const toward = Point<double>(1, 0);
      final run = _stage(251, players: players)
        ..enemies.clear()
        ..stageClear = true;
      final site = run.suspendedTrapSites.first;
      final start = site - const Point<double>(1, 0);
      final LiteCoopFighter? guest;
      run.aim = away;
      if (players == 1) {
        guest = null;
        run.position = start;
      } else {
        expect(
          run.addCoopFighter(
            'guest',
            'Ospite',
            LiteHero.evasore,
            LiteWeapon.guanti,
          ),
          isTrue,
        );
        guest = run.coopFighters.single;
        run.position = site - const Point<double>(2, 0);
        guest.position = start;
        guest.aim = away;
      }
      Iterable<LiteFloorTrap> trapIn(LiteRun world) =>
          world.floorTraps.where((trap) => trap.position == site);
      double health(LiteRun world) {
        final actor = world.coopFighters.firstOrNull;
        return (actor?.hp ?? world.hp) + (actor?.shield ?? world.shield);
      }

      expect(trapIn(run), isEmpty);
      final before = health(run);
      for (var i = 0; i < 80 && health(run) == before; i++) {
        if (guest == null) {
          run.step(.02, move: toward, walk: true);
        } else {
          run.setCoopControls(
            'guest',
            toward,
            guest.position + away,
            attack: false,
          );
          run.step(.02);
        }
      }
      expect(health(run), before - 10);
      expect(trapIn(run).single.active, isTrue);
      expect(trapIn(run).single.eruption, greaterThan(0));

      final checkpoint = run.toJson();
      final legacy = run.toJson()..['floorContactTraps'] = [
        for (final record in checkpoint['floorContactTraps'] as List)
          (record as List).take(4).toList(),
      ];
      for (final frame in [checkpoint, legacy]) {
        final restored = LiteRun.fromJson(frame);
        expect(trapIn(restored).single.active, isTrue);
        if (guest != null) {
          final actor = restored.coopFighters.single;
          restored.setCoopControls(
            'guest',
            const Point(0, 0),
            actor.position + away,
            attack: false,
          );
        }
        restored.step(.20);
        restored.step(.20);
        restored.step(.20);
        expect(trapIn(restored), isEmpty);
        expect(health(restored), before - 10);
      }
    });
  }

  test('an enemy-only eruption stays hidden behind the party', () {
    final run = _stage(251);
    final site = run.suspendedTrapSites.last;
    run.position = site + const Point<double>(2.25, 0);
    run.aim = const Point(1, 0);
    final enemy = LiteEnemy(
      902,
      LiteEnemyKind.slime,
      site - const Point<double>(.79, 0),
      100,
    )..cooldown = 20;
    run.enemies
      ..clear()
      ..add(enemy);

    for (var i = 0; i < 50 && enemy.hp == 100; i++) {
      run.step(.02);
    }
    expect(enemy.hp, 90);
    for (final world in [run, LiteRun.fromJson(run.toJson())]) {
      expect(visible(world, site), isFalse);
      world.aim = const Point(-1, 0);
      expect(
        world.floorTraps.singleWhere((trap) => trap.position == site).active,
        isTrue,
      );
    }
  });

  test(
    'enemy movement can trigger the fight trap with a stable one-in-five roll',
    () {
      LiteRun crossing(int id, {double life = 100}) {
        final run = _stage(251);
        final site = run.suspendedTrapSites.last;
        run.position = site + const Point<double>(2.25, 0);
        run.aim = const Point(-1, 0);
        run.enemies
          ..clear()
          ..add(
            LiteEnemy(
              id,
              LiteEnemyKind.slime,
              site - const Point<double>(.79, 0),
              life,
            )..cooldown = 20,
          );
        return run;
      }

      final triggered = <int>[];
      for (var id = 901; id <= 960; id++) {
        final run = crossing(id);
        final enemy = run.enemies.single;
        for (var step = 0; step < 50; step++) {
          run.step(.02);
        }
        if (enemy.hp < enemy.maxHp) triggered.add(id);
      }
      expect(triggered.length, inInclusiveRange(4, 22));
      final kill = crossing(triggered.first, life: 1);
      final target = kill.enemies.single;
      final before = kill.exp + kill.loot.length;
      for (var step = 0; step < 50 && target.hp > 0; step++) {
        kill.step(.02);
      }
      expect(target.hp, 0);
      expect(kill.enemies, isNot(contains(target)));
      expect(kill.exp + kill.loot.length, greaterThan(before));
    },
  );

  test(
    'a Mimic warns, bites and drops its reward once after combat damage',
    () {
      final (seed, index) = _mimicSeed();
      final run = _stage(seed);
      final at = run.floorChests[index].position;
      run.position = at + const Point<double>(0, 1.08);
      run.step(.02);
      final mimic = run.enemies.singleWhere(run.isFloorMimic);
      mimic.cooldown = .05;
      final previous = run.hp + run.shield;
      for (var i = 0; i < 30 && !mimic.attacking; i++) {
        run.step(.01);
      }
      expect(mimic.attacking, isTrue);
      expect(run.hp + run.shield, previous);
      for (var i = 0; i < 70 && mimic.attacking; i++) {
        run.step(.01);
      }
      expect(run.hp + run.shield, lessThan(previous));

      mimic.hp = 1;
      final obser = run.obser;
      expect(run.attack(mimic.position), isTrue);
      for (var i = 0; i < 50 && mimic.hp > 0; i++) {
        run.step(.01);
      }
      expect(run.floorChests[index].state, LiteFloorChestState.defeated);
      expect(run.obser, greaterThan(obser));
      final restored = LiteRun.fromJson(run.toJson());
      restored.position = at;
      restored.step(.01);
      expect(restored.obser, run.obser);
      expect(restored.floorChests[index].state, LiteFloorChestState.defeated);
    },
  );

  test('Mimic retreats in a melee clash, including after reload', () {
    final run = LiteRun(
      seed: 251,
      explorationRoutes: true,
      suspendedRoutes: true,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.spadaScudo,
    );
    final at = run.floorChests[1].position;
    run.position = at + const Point<double>(0, 1.08);
    run.step(.02);
    final mimic = run.enemies.singleWhere(run.isFloorMimic);
    run.enemies.retainWhere((enemy) => enemy == mimic);
    for (
      var frame = 0;
      frame < 250 && (mimic.windup > .095 || mimic.windup == 0);
      frame++
    ) {
      run.step(.008);
    }
    expect(mimic.windup, inExclusiveRange(0, .096));
    final retreatStart = mimic.position;
    final health = mimic.hp;
    expect(run.attack(mimic.position), isTrue);
    expect(mimic.clashRemaining, LiteRun.clashDashDuration);
    final resumed = LiteRun.fromJson(run.toJson(includeEffects: true));
    final restored = resumed.enemies.singleWhere(resumed.isFloorMimic);

    for (var frame = 0; frame < 25; frame++) {
      run.step(.01);
      resumed.step(.01);
    }
    expect(mimic.position.distanceTo(retreatStart), greaterThan(2));
    expect(restored.position, mimic.position);
    expect(mimic.hp, health);
    expect(restored.hp, health);
    for (var frame = 0; frame < 2; frame++) {
      run.step(.01);
      resumed.step(.01);
    }
    expect(mimic.clashRemaining, 0);
    expect(restored.clashRemaining, 0);
  });

  test('an awakened Mimic does not lock the main exit', () {
    final (seed, index) = _mimicSeed();
    final run = _stage(seed);
    run.position = run.floorChests[index].position;
    run.step(.02);
    final mimic = run.enemies.singleWhere(run.isFloorMimic);
    for (var i = 0; i < 3 && !run.stageClear; i++) {
      run.enemies.removeWhere((enemy) => !run.isFloorMimic(enemy));
      run.step(.02);
    }
    expect(run.stageClear, isTrue);
    expect(mimic.hp, greaterThan(0));
    run.position = run.portalPosition;
    expect(run.hasPortalNearby, isTrue);
  });
}
