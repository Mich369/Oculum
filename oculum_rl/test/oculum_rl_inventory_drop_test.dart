import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _scene({int players = 1}) =>
    LiteRun(
        seed: 251,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.spadaScudo,
        playerCount: players,
        explorationRoutes: false,
      )
      ..obstacles.clear()
      ..enemies.clear()
      ..position = const Point(8, 11);

LiteRun _restore(LiteRun scene, {bool wire = false}) => LiteRun.fromJson(
  jsonDecode(jsonEncode(scene.toJson(includeEffects: wire)))
      as Map<String, dynamic>,
);

const _stareyes = LiteWeapon.stareyes;
const _blades = LiteWeapon.doppieLame;

Map<String, dynamic> _fusedSupplies(LiteWeapon primary, LiteWeapon secondary) =>
    {
      'fusion': [primary.name, secondary.name],
      'forge': {_stareyes.name: 12, _blades.name: 4},
      'stareyesSwings': 2,
    };

LiteRun _withFusion({int players = 1, bool stareyesFirst = true}) {
  final primary = stareyesFirst ? _stareyes : _blades;
  final secondary = stareyesFirst ? _blades : _stareyes;
  final original = _scene(players: players)
    ..ownedWeapons.addAll([primary, secondary])
    ..weapon = primary;
  final frame = original.toJson();
  frame['supplies'] = _fusedSupplies(primary, secondary);
  return LiteRun.fromJson(frame);
}

void main() {
  test('drop and pickup require supported ground with no dash in flight', () {
    final world = LiteRun(
      seed: 251,
      biome: LiteBiome.startingZone(251),
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      explorationRoutes: true,
      suspendedRoutes: true,
    )..position = const Point(29.6, 38.2);
    world.scrolls[LiteScroll.velo.index] = 4;
    world.supply.token = true;
    expect(world.dropInventoryItem('scroll:velo'), isTrue);
    final dropped = world.inventoryDrops.single;
    expect(world.dash(const Point(29.6, 49.2)), isTrue);
    expect(world.toJson()['padDashes'], isList);
    expect(world.pickUpInventoryDrop(dropped.id), isFalse);
    expect(world.dropInventoryItem('revivalToken'), isFalse);
    for (var i = 0; i < 10; i++) {
      world.step(1 / 60);
    }
    expect(world.floorSectorAt(world.position), isNull);
    expect(world.dropInventoryItem('revivalToken'), isFalse);
    expect(world.supply.token, isTrue);
    for (var i = 0; i < 42; i++) {
      world.step(1 / 60);
    }
    expect(world.floorSectorAt(world.position), LiteMapSector.parkour);
    world.position = const Point(double.nan, 11);
    expect(world.dropInventoryItem('revivalToken'), isFalse);
    expect(world.pickUpInventoryDrop(dropped.id), isFalse);
    world.position = const Point(-.1, 11);
    expect(world.dropInventoryItem('revivalToken'), isFalse);
    world.position = dropped.position;
    expect(world.supply.token, isTrue);
    expect(world.pickUpInventoryDrop(dropped.id), isTrue);
    expect(world.dropInventoryItem('revivalToken'), isTrue);
  });

  for (final legacy in [false, true]) {
    test(
      'an amphora cannot hide a suspended inventory drop (legacy: $legacy)',
      () {
        final world = LiteRun(
          seed: 245,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          explorationRoutes: true,
          suspendedRoutes: true,
        );
        expect(world.usesSuspendedFloor, isTrue);
        final urn = world.obstacles.firstWhere(
          (wall) => wall.amphoraObser != null,
        );
        expect(urn.center, const Point(6.15, 29.4));

        void walkTo(Point<double> target) {
          for (
            var tick = 0;
            tick < 60 && world.position.distanceTo(target) > .12;
            tick++
          ) {
            world.step(.015, move: target - world.position, walk: true);
          }
          expect(world.position.distanceTo(target), lessThanOrEqualTo(.12));
        }

        world.position = urn.center + const Point(.82, 0);
        walkTo(urn.center);
        final inside = world.position;
        expect(urn.visibleAt(inside, .18), isTrue);
        world.scrolls[LiteScroll.velo.index] = 4;
        expect(world.dropInventoryItem('scroll:velo'), isTrue);
        final dropped = world.inventoryDrops.single;
        if (!legacy) expect(urn.visibleAt(dropped.position, .18), isFalse);

        walkTo(urn.center + const Point(.86, 0));
        final saved = world.toJson();
        if (legacy) {
          (saved['inventoryDrops'] as List).single['position'] = [
            inside.x,
            inside.y,
          ];
        }
        final resumed = LiteRun.fromJson(
          jsonDecode(jsonEncode(saved)) as Map<String, dynamic>,
        );
        final recovered = resumed.inventoryDrops.single;
        expect(recovered.id, dropped.id);
        expect(recovered.item.quantity, 4);
        expect(resumed.floorSectorAt(recovered.position), isNotNull);
        expect(
          resumed.floorSectorAt(recovered.position),
          world.floorSectorAt(inside),
        );
        expect(urn.visibleAt(recovered.position, .18), isFalse);
        expect(
          _restore(resumed).inventoryDrops.single.position,
          recovered.position,
        );
        expect(resumed.inventoryGrid().nearbyDrops.single.id, dropped.id);
        expect(resumed.pickUpInventoryDrop(dropped.id), isTrue);
        expect(resumed.pickUpInventoryDrop(dropped.id), isFalse);
        expect(resumed.scrolls[LiteScroll.velo.index], 4);
      },
    );
  }

  test(
    'temporary Desert Eye preserves outer drops until permanent advance',
    () {
      var world = LiteRun(
        seed: 41119,
        biome: LiteBiome.deserto,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        explorationRoutes: true,
      )..shield = 20;
      world.scrolls[LiteScroll.velo.index] = 4;
      world.supply.token = true;
      expect(world.dropInventoryItem('scroll:velo'), isTrue);
      final outerDrop = world.inventoryDrops.single;
      world.position = world.desertEyePosition! + const Point(1.2, 0);
      for (var i = 0; i < 30 && !world.inDesertEye; i++) {
        world.step(.025, move: const Point(-1, 0), walk: true);
      }
      expect(world.inDesertEye, isTrue);
      expect(world.inventoryDrops, isEmpty);
      expect(world.dropInventoryItem('revivalToken'), isTrue);
      world = _restore(world, wire: true);
      expect(world.inventoryDrops.single.item.id, 'revivalToken');
      expect(world.pickUpInventoryDrop(world.inventoryDrops.single.id), isTrue);
      world.position = world.portalPosition;
      expect(world.advance(), isTrue);
      expect(world.inDesertEye, isFalse);
      expect(world.inventoryDrops.single.id, outerDrop.id);
      world
        ..stageClear = true
        ..position = world.portalPosition;
      expect(world.advance(), isTrue);
      expect(world.stage, 1);
      expect(world.toJson(includeEffects: true)['inventoryDrops'], isNull);
    },
  );

  test('a legacy outer drop is repaired when the party leaves the Eye', () {
    final world = LiteRun(
      seed: 253,
      biome: LiteBiome.deserto,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      explorationRoutes: true,
      suspendedRoutes: true,
    );
    final urn = world.obstacles.firstWhere((wall) => wall.amphoraObser != null);
    world.scrolls[LiteScroll.velo.index] = 4;
    expect(world.dropInventoryItem('scroll:velo'), isTrue);
    final dropped = world.inventoryDrops.single;
    world.position = world.desertEyePosition! + const Point(1.2, 0);
    for (var tick = 0; tick < 30 && !world.inDesertEye; tick++) {
      world.step(.025, move: const Point(-1, 0), walk: true);
    }
    expect(world.inDesertEye, isTrue);
    final checkpoint = world.toJson();
    final saved = (checkpoint['inventoryDrops'] as List).single as Map;
    saved['position'] = [urn.center.x + .1, urn.center.y];
    final resumed = LiteRun.fromJson(checkpoint);
    expect(resumed.inventoryDrops, isEmpty);
    expect(resumed.toJson()['inventoryDrops'], equals([saved]));

    resumed
      ..position = resumed.portalPosition
      ..stageClear = true;
    expect(resumed.advance(), isTrue);
    expect(resumed.inDesertEye, isFalse);
    final recovered = resumed.inventoryDrops.single;
    expect(recovered.id, dropped.id);
    expect(urn.visibleAt(recovered.position, .18), isFalse);
    resumed.position = urn.center + const Point(.86, 0);
    expect(resumed.pickUpInventoryDrop(dropped.id), isTrue);
    expect(resumed.scrolls[LiteScroll.velo.index], 4);
  });

  test('network frames bound outstanding drops without losing new items', () {
    final world = _scene(players: 2);
    const scroll = LiteScroll.velo;
    for (var i = 0; i < 16; i++) {
      world.scrolls[scroll.index]++;
      expect(world.dropInventoryItem('scroll:velo'), isTrue);
    }
    world.scrolls[scroll.index]++;
    expect(world.dropInventoryItem('scroll:velo'), isFalse);
    expect(world.scrolls[scroll.index], 1);
    final wireDrops = world.toJson(includeEffects: true)['inventoryDrops'];
    expect(wireDrops, hasLength(16));
    expect(utf8.encode(jsonEncode(wireDrops)).length, lessThan(2200));
    expect(world.pickUpInventoryDrop(world.inventoryDrops.first.id), isTrue);
    expect(world.dropInventoryItem('scroll:velo'), isTrue);
    expect(world.inventoryDrops.last.item.quantity, 2);
  });

  test(
    'drop makes a physical stack, preserves save and checks pickup space',
    () {
      final world = _scene();
      const scroll = LiteScroll.velo;
      const item = 'scroll:velo';
      world.scrolls[scroll.index] = 4;
      expect(world.dropInventoryItem(item), isTrue);
      expect(world.dropInventoryItem(item), isFalse);
      expect(world.scrolls[scroll.index], 0);

      final ground = world.inventoryDrops.single;
      expect(ground.position, world.position);
      expect(ground.visibleLoot?.scroll, scroll);
      expect(ground.item.quantity, 4);
      final resumed = _restore(world);
      expect(resumed.inventoryGrid().nearbyDrops.single.id, ground.id);
      final floor = resumed.stage;
      resumed.stage++;
      expect(resumed.inventoryDrops, isEmpty);
      expect(resumed.pickUpInventoryDrop(ground.id), isFalse);
      resumed.stage = floor;

      resumed.position = const Point(16, 11);
      expect(resumed.pickUpInventoryDrop(ground.id), isFalse);
      resumed.position = ground.position;
      for (final other
          in LiteScroll.values.where((entry) => entry != scroll).take(6)) {
        resumed.scrolls[other.index] = 1;
      }
      expect(resumed.inventoryGrid().occupied.length, 9);
      expect(resumed.pickUpInventoryDrop(ground.id), isFalse);
      expect(resumed.inventoryDrops.single.item.quantity, 4);
      final first = LiteScroll.values.firstWhere((entry) => entry != scroll);
      expect(resumed.dropInventoryItem('scroll:${first.name}'), isTrue);
      expect(resumed.pickUpInventoryDrop(ground.id), isTrue);
      expect(resumed.pickUpInventoryDrop(ground.id), isFalse);
      expect(_restore(resumed).scrolls[scroll.index], 4);
    },
  );

  test(
    'a second collector gets the physical weapon and its exact forge rank',
    () {
      final original = _scene(players: 2);
      original.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.arco,
      );
      original.coopFighters.single.position = original.position;
      original.ownedWeapons.add(LiteWeapon.stareyes);
      final frame = original.toJson();
      frame['supplies'] = {
        'forge': {'stareyes': 7},
        'stareyesSwings': 2,
      };
      final world = LiteRun.fromJson(frame);
      expect(world.dropInventoryItem('weapon:stareyes'), isTrue);
      expect(world.supply.forgeRank(LiteWeapon.stareyes), 0);
      final resumed = _restore(world, wire: true);
      final ground = resumed.inventoryDrops.single;
      expect(ground.visibleLoot?.weapon, LiteWeapon.stareyes);
      final guest = resumed.coopFighters.single;
      expect(resumed.pickUpInventoryDrop(ground.id, guest), isTrue);
      expect(resumed.pickUpInventoryDrop(ground.id), isFalse);
      expect(guest.supply.forgeRank(LiteWeapon.stareyes), 7);
      expect(guest.ownedWeapons, contains(LiteWeapon.stareyes));
      expect(resumed.ownedWeapons, isNot(contains(LiteWeapon.stareyes)));
      final wire = resumed.toJson(includeEffects: true);
      expect(wire['fighters'].single['supplies']['stareyesSwings'], 2);
    },
  );

  test('a legacy pair cannot drop its last valid equipped weapon', () {
    final original = _scene()..ownedWeapons.add(LiteWeapon.doppieLame);
    final frame = original.toJson();
    expect(frame.containsKey('inventoryDrops'), isFalse);
    frame['supplies'] = {
      'fusion': ['spadaScudo', 'doppieLame'],
      'forge': {'doppieLame': 4},
    };
    final world = LiteRun.fromJson(frame);
    expect(world.dropInventoryItem('weapon:spadaScudo'), isFalse);
    expect(world.dropInventoryItem('weapon:doppieLame'), isFalse);
    expect(world.weaponFusion()?.secondary, LiteWeapon.doppieLame);
    expect(world.supply.forgeRank(LiteWeapon.doppieLame), 4);
    expect(world.inventoryDrops, isEmpty);
  });

  for (final stareyesFirst in [true, false]) {
    test('a fused drop keeps both exact ranks, quick slots and Stareyes '
        'charge through a checkpoint (Stareyes primary: $stareyesFirst)', () {
      final world = _withFusion(stareyesFirst: stareyesFirst);
      final pair = world.weaponFusion()!;
      final coins = world.obser;
      final dropItem = 'weapon:${pair.secondary.name}';
      expect(world.inventoryGrid().isFusionComponent(dropItem), isTrue);
      expect(world.inventoryGrid().droppableIds, contains(dropItem));
      expect(world.dropInventoryItem(dropItem), isTrue);
      expect(world.dropInventoryItem(dropItem), isFalse);
      expect(world.weaponFusion(), isNull);
      expect(world.supply.fusionRevision, 1);
      expect(world.weapon, LiteWeapon.spadaScudo);
      expect(world.ownedWeapons, [LiteWeapon.spadaScudo]);
      expect(world.combatWeaponSlots().whereType<LiteWeapon>(), [world.weapon]);
      expect(world.supply.forgeRank(_stareyes), 0);
      expect(world.supply.forgeRank(_blades), 0);
      expect(world.toJson()['supplies']['stareyesSwings'], isNull);

      final savedEntries = world.toJson()['inventoryDrops'] as List;
      expect(savedEntries.single['item'], pair.frame);
      expect(world.toJson()['version'], greaterThan(LiteRun.schemaVersion));
      expect(
        world.toJson(includeEffects: true)['version'],
        LiteRun.schemaVersion,
      );
      final resumed = _restore(world);
      final drop = resumed.inventoryDrops.single;
      expect(drop.fusion?.frame, pair.frame);
      expect(drop.item.label, contains(pair.primary.label));
      expect(drop.item.label, contains(pair.secondary.label));
      expect(drop.visibleLoot?.weapon, pair.primary);
      expect(resumed.pickUpInventoryDrop(drop.id), isTrue);
      expect(resumed.pickUpInventoryDrop(drop.id), isFalse);
      final after = _restore(resumed);
      expect(after.weapon, LiteWeapon.spadaScudo);
      expect(
        after.ownedWeapons,
        unorderedEquals([after.weapon, _stareyes, _blades]),
      );
      expect(after.weaponFusion()?.frame, pair.frame);
      expect(after.supply.fusionRevision, 2);
      expect(after.supply.forgeRank(_stareyes), 12);
      expect(after.supply.forgeRank(_blades), 4);
      expect(after.toJson()['supplies']['stareyesSwings'], 2);
      expect(after.obser, coins);
      expect(after.inventoryGrid().overflow, isEmpty);
      expect(after.inventoryDrops, isEmpty);
      expect(after.toJson()['version'], LiteRun.schemaVersion);
    });
  }

  test('drops cannot part a character from a signature weapon in a fusion', () {
    final world =
        LiteRun(
            seed: 251,
            hero: LiteHero.pyrel,
            weapon: LiteWeapon.scettro,
            explorationRoutes: false,
          )
          ..obstacles.clear()
          ..position = const Point(8, 11)
          ..ownedWeapons.addAll([_stareyes, LiteWeapon.arco]);
    final saved = world.toJson();
    saved['supplies'] = {
      'fusion': ['scettro', 'stareyes'],
    };
    final restored = LiteRun.fromJson(saved);
    expect(restored.dropInventoryItem('weapon:scettro'), isFalse);
    expect(restored.dropInventoryItem('weapon:stareyes'), isFalse);
    expect(restored.weaponFusion()?.frame, ['scettro', 'stareyes']);
    expect(restored.inventoryDrops, isEmpty);
  });

  test(
    'a collector needs room for both components and gains them together',
    () {
      final world = _withFusion(players: 2);
      world.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.arco,
      );
      final guest = world.coopFighters.single..position = world.position;
      const scrolls = [LiteScroll.dardo, LiteScroll.velo];
      for (final scroll in scrolls) {
        guest.supply.scrolls[scroll] = 1;
      }
      expect(
        world.placeInventoryItem('scroll:velo', (x: 1, y: 1, turns: 0), guest),
        isTrue,
      );
      expect(world.dropInventoryItem('weapon:stareyes'), isTrue);
      final id = world.inventoryDrops.single.id;
      for (final blade in [_stareyes, _blades]) {
        expect(world.canFitInventoryWeapon(blade, guest), isTrue);
      }
      expect(world.pickUpInventoryDrop(id, guest), isFalse);
      expect(world.inventoryDrops.single.fusion?.frame, [
        _stareyes.name,
        _blades.name,
      ]);
      expect(guest.ownedWeapons, {LiteWeapon.arco});
      expect(guest.supply.fusionRevision, 0);
      guest.supply.scrolls.clear();
      guest.ownedWeapons.add(_blades);
      expect(world.pickUpInventoryDrop(id, guest), isFalse);
      expect(guest.ownedWeapons, {LiteWeapon.arco, _blades});
      guest.ownedWeapons.remove(_blades);

      final wire = _restore(world, wire: true);
      final collector = wire.coopFighters.single;
      expect(wire.pickUpInventoryDrop(id, collector), isTrue);
      expect(wire.pickUpInventoryDrop(id), isFalse);
      expect(wire.weaponFusion(collector)?.frame, [
        _stareyes.name,
        _blades.name,
      ]);
      expect(collector.supply.forgeRank(_stareyes), 12);
      expect(collector.supply.forgeRank(_blades), 4);
      expect(wire.toJson()['fighters'].single['supplies']['stareyesSwings'], 2);
      expect(wire.inventoryGrid(collector).overflow, isEmpty);
    },
  );

  test('the paired fit can choose a later primary placement', () {
    final world = _withFusion(players: 2, stareyesFirst: false);
    world.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco);
    final guest = world.coopFighters.single..position = world.position;
    guest.supply.scrolls[LiteScroll.velo] = 1;
    expect(world.dropInventoryItem('weapon:stareyes'), isTrue);
    expect(
      world.pickUpInventoryDrop(world.inventoryDrops.single.id, guest),
      isTrue,
    );
    final entries = world.inventoryGrid(guest).entries;
    final blades = entries.singleWhere(
      (entry) => entry.item.id == 'weapon:doppieLame',
    );
    final stareyes = entries.singleWhere(
      (entry) => entry.item.id == 'weapon:stareyes',
    );
    expect(blades.placement, (x: 1, y: 1, turns: 0));
    expect(stareyes.placement, (x: 2, y: 0, turns: 0));
  });

  test('the Master applies a guest drop and deduplicates replayed actions', () {
    final world = _scene(players: 2);
    world.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco);
    final guest = world.coopFighters.single..position = world.position;
    guest.supply.scrolls[LiteScroll.velo] = 3;
    final host = OculumLiteCoop(
      runId: 'inventario-terra',
      localAccount: 'master',
      send: (_) async => true,
      authority: world,
      epoch: 5,
    );
    addTearDown(host.dispose);
    void submit(String actor, int sequence, String kind, String item) {
      host.receive(
        {
          'runId': host.runId,
          'epoch': 5,
          'kind': 'playInput',
          'stage': world.stage,
          'arena': world.inputArena,
          'input': sequence,
          'move': [0, 0],
          'aim': [10, 10],
          'actor': 0,
          'restAction': {'kind': kind, 'item': item, 'id': sequence},
        },
        account: actor,
        sessionId: 'guest-device',
        verifiedMaster: false,
      );
    }

    submit('blocked-user', 1, 'inventoryDrop', 'scroll:velo');
    expect(guest.supply.scrolls[LiteScroll.velo], 3);
    submit('guest', 1, 'inventoryDrop', 'scroll:velo');
    submit('guest', 1, 'inventoryDrop', 'scroll:velo');
    expect(world.inventoryDrops.length, 1);
    expect(guest.supply.scrolls[LiteScroll.velo], isNull);
    final dropId = world.inventoryDrops.single.id.toString();
    submit('guest', 2, 'inventoryPickUp', dropId);
    submit('guest', 2, 'inventoryPickUp', dropId);
    expect(world.inventoryDrops, isEmpty);
    expect(guest.supply.scrolls[LiteScroll.velo], 3);
    expect(world.scrolls[LiteScroll.velo.index], 0);
  });

  test('fused co-op action rejects stale replay after a host checkpoint', () {
    final original = _scene(players: 2);
    original.addCoopFighter(
      'guest',
      'Ospite',
      LiteHero.evasore,
      LiteWeapon.arco,
    );
    original.coopFighters.single
      ..position = original.position
      ..ownedWeapons.addAll([_stareyes, _blades])
      ..weapon = _stareyes;
    final checkpoint = original.toJson();
    checkpoint['fighters'].single['supplies'] = _fusedSupplies(
      _stareyes,
      _blades,
    );

    void submit(
      LiteRun world,
      OculumLiteCoop host,
      int sequence,
      String kind,
      String item, {
      int? revision,
    }) {
      host.receive(
        {
          'runId': host.runId,
          'epoch': 5,
          'kind': 'playInput',
          'stage': world.stage,
          'arena': world.inputArena,
          'input': sequence,
          'move': [0, 0],
          'aim': [10, 10],
          'actor': 0,
          'restAction': {
            'kind': kind,
            'item': item,
            'id': sequence,
            'fusionRevision': ?revision,
          },
        },
        account: 'guest',
        sessionId: 'guest-device',
        verifiedMaster: false,
      );
    }

    OculumLiteCoop controller(LiteRun world) {
      final host = OculumLiteCoop(
        runId: 'fusione-terra',
        localAccount: 'master',
        send: (_) async => true,
        authority: world,
        epoch: 5,
      );
      addTearDown(host.dispose);
      return host;
    }

    final world = LiteRun.fromJson(checkpoint);
    final host = controller(world);
    submit(world, host, 1, 'inventoryDrop', 'weapon:stareyes');
    expect(world.inventoryDrops, isEmpty);
    submit(world, host, 2, 'inventoryDrop', 'weapon:stareyes', revision: 0);
    final id = world.inventoryDrops.single.id.toString();
    submit(world, host, 2, 'inventoryDrop', 'weapon:stareyes', revision: 0);
    expect(world.inventoryDrops.single.id.toString(), id);
    final resumed = _restore(world, wire: true);
    final resumedHost = controller(resumed);
    submit(resumed, resumedHost, 3, 'inventoryPickUp', id);
    expect(resumed.inventoryDrops, isEmpty);
    expect(resumed.weaponFusion(resumed.coopFighters.single)?.frame, [
      'stareyes',
      'doppieLame',
    ]);

    final rejoined = _restore(resumed);
    final rejoinedHost = controller(rejoined);
    submit(
      rejoined,
      rejoinedHost,
      2,
      'inventoryDrop',
      'weapon:stareyes',
      revision: 0,
    );
    submit(rejoined, rejoinedHost, 3, 'inventoryPickUp', id);
    expect(rejoined.inventoryDrops, isEmpty);
    expect(rejoined.coopFighters.single.supply.fusionRevision, 2);
    expect(rejoined.weaponFusion(rejoined.coopFighters.single)?.frame, [
      'stareyes',
      'doppieLame',
    ]);
  });

  test('token, Lunar Fragments and Frozen Tear survive the round trip', () {
    final frame = _scene().toJson();
    frame['supplies'] = {'token': true, 'lunarPieces': 3, 'frozenTear': true};
    final world = LiteRun.fromJson(frame);
    const items = ['revivalToken', 'lunarFragments', LiteFrozenTear.itemId];
    for (final key in items) {
      expect(world.dropInventoryItem(key), isTrue, reason: key);
    }
    expect(world.inventoryGrid().entries.length, 1);
    final resumed = _restore(world);
    expect(resumed.inventoryDrops.map((drop) => drop.item.id), items);
    for (final drop in resumed.inventoryDrops.toList()) {
      expect(resumed.pickUpInventoryDrop(drop.id), isTrue);
    }
    expect(resumed.supply.token, isTrue);
    expect(resumed.supply.lunarPieces, 3);
    expect(
      resumed.inventoryGrid().entries.where(
        (e) => e.item.id == LiteFrozenTear.itemId,
      ),
      hasLength(1),
    );
    expect(resumed.inventoryDrops, isEmpty);
  });
}
