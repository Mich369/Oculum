import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _run({
  LiteHero hero = LiteHero.evasore,
  LiteBiome biome = LiteBiome.campo,
  bool suspended = false,
  int players = 1,
}) => LiteRun(
  seed: 52183,
  hero: hero,
  weapon: LiteWeapon.guanti,
  biome: biome,
  explorationRoutes: suspended,
  suspendedRoutes: suspended,
  playerCount: players,
);

Iterable<LiteProjectile> _throws(LiteRun run) =>
    run.projectiles.where((shot) => shot.kind == LiteProjectileKind.looseRock);

void _refreshGuest(
  LiteRun run, {
  Point<double> aim = const Point(20, 11),
  bool r = false,
  bool mouse = false,
  bool held = false,
}) => run.setCoopControls(
  'guest',
  const Point(0, 0),
  aim,
  attack: mouse,
  holdAttack: held,
  rest: r,
);

void main() {
  test('each floor rolls a stable 1d3+3 objects', () {
    final counts = <int>{};
    for (var seed = 80; seed < 102; seed++) {
      final run = LiteRun(
        seed: seed,
        hero: LiteHero.ashley,
        weapon: LiteWeapon.guanti,
        biome: LiteBiome.campo,
        explorationRoutes: true,
        suspendedRoutes: true,
      )..obstacles.clear();
      final layout = run.looseRockPositions.toList();
      counts.add(layout.length);
      expect(
        LiteRun.fromJson(run.toJson()).looseRockPositions.toList(),
        layout,
      );
    }
    expect(counts, {4, 5, 6});
  });

  test('land props are deterministic and their kinds reflect the biome', () {
    for (final biome in LiteBiome.values) {
      final run = _run(biome: biome, suspended: true);
      final expected = switch (biome) {
        LiteBiome.campo || LiteBiome.dungeon => LiteLoosePropKind.rock,
        LiteBiome.foresta => LiteLoosePropKind.forestThorn,
        LiteBiome.postea => LiteLoosePropKind.runeInsulator,
        LiteBiome.deserto => LiteLoosePropKind.desertShard,
        LiteBiome.orea => LiteLoosePropKind.oreaStem,
      };
      final props = run.looseProps.toList();
      expect(props.length, greaterThanOrEqualTo(3), reason: biome.name);
      expect(
        props.any((prop) => prop.kind == expected),
        isTrue,
        reason: biome.name,
      );
      for (final prop in props) {
        expect(
          run.suspendedPlatforms.any(
            (platform) => platform.contains(prop.position),
          ),
          isTrue,
          reason: biome.name,
        );
      }
      final restored = LiteRun.fromJson(run.toJson());
      expect(
        restored.looseProps.map((prop) => (prop.position, prop.kind)).toList(),
        props.map((prop) => (prop.position, prop.kind)).toList(),
      );
    }
  });

  test('R picks up a single prop then left click hits with weapon damage', () {
    final run = _run()
      ..enemies.clear()
      ..obstacles.clear();
    final prop = run.looseProps.first;
    run.position = prop.position;
    final target = prop.position + const Point<double>(2, 0);
    final foe = LiteEnemy(899, LiteEnemyKind.slime, target, 100)..stunned = 100;
    run.enemies.add(foe);

    expect(run.nearLooseRock(), isTrue);
    expect(run.interact(), isTrue);
    expect(run.heldProp(), LiteLoosePropKind.rock);
    expect(run.heldPropCharges(), 1);
    expect(run.looseRockPositions, isNot(contains(prop.position)));
    expect(run.pickUpLooseRock(), isFalse);

    final damage = run.weaponDamage;
    expect(run.attack(target), isTrue);
    final shot = _throws(run).single;
    expect(shot.damage, damage);
    expect(shot.direction, const Point(1, 0));
    expect(shot.ownerCanHeal, isTrue);
    expect(run.hasLooseRock(), isFalse);
    for (var tick = 0; tick < 12; tick++) {
      run.step(.02);
    }
    expect(foe.hp, closeTo(100 - damage, .0001));
    expect(_throws(run), isEmpty);
  });

  test(
    'the same co-op prop has a single owner and only a mouse edge throws',
    () {
      final run = _run(players: 2)
        ..enemies.clear()
        ..obstacles.clear();
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco);
      final guest = run.coopFighters.single;
      final prop = run.looseProps.first;
      run.position = guest.position = prop.position;
      _refreshGuest(run, r: true, mouse: true, held: true);
      expect(run.hasLooseRock(guest), isTrue);
      expect(_throws(run), isEmpty);
      expect(run.pickUpLooseRock(), isFalse);

      _refreshGuest(run, held: true);
      for (var tick = 0; tick < 8; tick++) {
        run.step(.05);
      }
      expect(guest.cooldown, 0);
      expect(_throws(run), isEmpty);
      final aim = prop.position + const Point<double>(0, 3);
      _refreshGuest(run, aim: aim, mouse: true);

      final shot = _throws(run).single;
      expect(shot.kind, LiteProjectileKind.looseRock);
      expect(shot.sourceCloneId, guest.id);
      expect(shot.ownerCanHeal, isFalse);
      expect(shot.direction, const Point(0, 1));
      expect(run.hasLooseRock(guest), isFalse);

      final snapshot = LiteRun.fromJson(run.toJson());
      expect(snapshot.looseRockPositions, isNot(contains(prop.position)));
      expect(_throws(snapshot).single.sourceCloneId, guest.id);
    },
  );

  test(
    'candy retains three stronger throws and charges survive a snapshot',
    () {
      final run = _run()
        ..realm = LiteRealm.caramella
        ..actRoom = 1
        ..obstacles.clear();
      final prop = run.looseProps.first;
      expect(prop.kind, LiteLoosePropKind.candy);
      run.position = prop.position;
      expect(run.interact(), isTrue);
      expect(run.heldPropCharges(), 3);
      final target = run.position + const Point<double>(2, 0);
      final damage = run.weaponDamage;

      expect(run.attack(target), isTrue);
      expect(run.heldPropCharges(), 2);
      expect(run.attack(target), isFalse);
      expect(_throws(run).single.damage, closeTo(damage * 1.35, .0001));
      final snapshot = LiteRun.fromJson(run.toJson());
      expect(snapshot.heldProp(), LiteLoosePropKind.candy);
      expect(snapshot.heldPropCharges(), 2);
      expect(snapshot.looseRockPositions, isNot(contains(prop.position)));
      expect(_throws(snapshot).single.loosePropKind, LiteLoosePropKind.candy);
    },
  );

  test('weapon holders and unarmed humanoids can pick up objects', () {
    for (final hero in [
      LiteHero.ashley,
      LiteHero.guardiaSolare,
      LiteHero.doppelganger,
    ]) {
      final run = _run(hero: hero)..obstacles.clear();
      run.position = run.looseRockPositions.first;
      expect(run.canWieldLooseProps(), isTrue, reason: hero.name);
      expect(run.nearLooseRock(), isTrue, reason: hero.name);
      expect(run.pickUpLooseRock(), isTrue, reason: hero.name);
    }
    for (final hero in [
      LiteHero.pollo,
      LiteHero.slimeBlu,
      LiteHero.sentinella,
    ]) {
      final run = _run(hero: hero)..obstacles.clear();
      run.position = run.looseRockPositions.first;
      expect(run.canWieldLooseProps(), isFalse, reason: hero.name);
      expect(run.nearLooseRock(), isFalse, reason: hero.name);
      expect(run.pickUpLooseRock(), isFalse, reason: hero.name);
    }
  });

  test('a new copied body decides whether a stored object can be wielded', () {
    final base = _run(hero: LiteHero.doppelganger)..obstacles.clear();
    base.position = base.looseRockPositions.first;
    expect(base.pickUpLooseRock(), isTrue);
    final slime = LiteRun.fromJson({
      ...base.toJson(),
      'mimic': ['slime', 24, 50, 10],
    });
    expect(slime.mimic?.kind, LiteEnemyKind.slime);
    expect(slime.canWieldLooseProps(), isFalse);
    expect(slime.heldProp(), isNull);
    expect(slime.throwLooseRock(const Point(20, 11)), isFalse);
    expect(slime.attack(const Point(20, 11)), isTrue);
    expect(_throws(slime), isEmpty);

    final guard = LiteRun.fromJson({
      ...base.toJson(),
      'mimic': ['guardiaSolare', 30, 50, 10],
    });
    expect(guard.mimic?.kind, LiteEnemyKind.guardiaSolare);
    expect(guard.heldProp(), LiteLoosePropKind.rock);
    expect(guard.attack(const Point(20, 11)), isTrue);
    expect(_throws(guard), hasLength(1));
  });

  test('the master applies the same anatomy rule to guest R actions', () {
    final run = _run(players: 3)..obstacles.clear();
    run.addCoopFighter('guest', 'Pollo', LiteHero.pollo, LiteWeapon.guanti);
    run.addCoopFighter(
      'guard',
      'Guardia',
      LiteHero.guardiaSolare,
      LiteWeapon.spadaScudo,
    );
    final chicken = run.coopFighter('guest')!;
    final guard = run.coopFighter('guard')!;
    final site = run.looseRockPositions.first;
    chicken.position = guard.position = site;

    _refreshGuest(run, r: true);
    expect(run.nearLooseRock(chicken), isFalse);
    expect(run.hasLooseRock(chicken), isFalse);
    expect(run.looseRockPositions, contains(site));

    run.setCoopControls(
      'guard',
      const Point(0, 0),
      site,
      attack: false,
      rest: true,
    );
    expect(run.hasLooseRock(guard), isTrue);
    expect(run.looseRockPositions, isNot(contains(site)));
  });

  test('a downed ghost keeps a stored object but cannot throw or take one', () {
    final alive = _run(players: 2)..obstacles.clear();
    final prop = alive.looseProps.first;
    alive.position = prop.position;
    expect(alive.pickUpLooseRock(), isTrue);
    final ghost = LiteRun.fromJson({
      ...alive.toJson(),
      'hp': 0,
      'ghosts': [
        [0, 0, 0, 0, 0, 0, 0],
      ],
    });
    ghost.position = ghost.looseRockPositions.first;
    expect(ghost.isGhost(), isTrue);
    expect(ghost.nearLooseRock(), isFalse);
    expect(ghost.pickUpLooseRock(), isFalse);
    expect(ghost.throwLooseRock(const Point(20, 11)), isFalse);
    expect(_throws(ghost), isEmpty);
  });
}
