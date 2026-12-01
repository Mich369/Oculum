import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _sword = 'weapon:spadaScudo';
const _scroll = 'scroll:velo';
const _boomerang = 'weapon:boomerang';
const _staff = 'weapon:scettro';

LiteRun _run({
  LiteHero hero = LiteHero.evasore,
  LiteWeapon weapon = LiteWeapon.spadaScudo,
  int players = 1,
}) => LiteRun(
  seed: 251,
  hero: hero,
  weapon: weapon,
  playerCount: players,
  explorationRoutes: false,
  difficulty: LiteDifficulty.difficile,
);

LiteRun _restore(LiteRun run, {bool wire = false}) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: wire)))
      as Map<String, dynamic>,
);

LiteInventoryEntry _entry(LiteInventoryGrid grid, String id) =>
    grid.entries.singleWhere((entry) => entry.item.id == id);

void main() {
  test('capacity increments per ten and dimension ranks set base 6, 9, 12', () {
    expect([0, 9, 10, 19, 20, 30, 50, 60].map(LiteInventoryGrid.sideForWill), [
      3,
      3,
      4,
      4,
      5,
      6,
      8,
      9,
    ]);
    expect(
      List.generate(
        4,
        (rank) => LiteInventoryGrid.sideForWill(23, dimensionRank: rank),
      ),
      [5, 8, 11, 14],
    );
    final world = _run(players: 2);
    world.addCoopFighter('guest', 'Ospite', LiteHero.ashley, LiteWeapon.arco);
    final player = world.coopFighters.single..experience = 675;
    expect(world.inventoryGrid().side, 3);
    expect(world.inventoryGrid(player).side, 4);
    expect(_restore(world).inventoryGrid().side, 3);
  });

  test('a rotated nonrectangular weapon collides only on occupied cells', () {
    final world = _run(weapon: LiteWeapon.boomerang);
    world.scrolls[LiteScroll.velo.index] = 3;
    final first = world.inventoryGrid();
    expect(first.occupied[const Point(1, 0)], _scroll);
    expect(first.occupied[const Point(1, 1)], _boomerang);
    expect(
      world.placeInventoryItem(_boomerang, (x: 0, y: 0, turns: 1)),
      isFalse,
    );
    expect(world.placeInventoryItem(_scroll, (x: 2, y: 2, turns: 0)), isTrue);
    expect(
      world.placeInventoryItem(_boomerang, (x: 0, y: 0, turns: 1)),
      isTrue,
    );
    expect(world.placeInventoryItem(_scroll, (x: 1, y: 1, turns: 0)), isTrue);
    expect(world.placeInventoryItem(_scroll, (x: 1, y: 1, turns: 2)), isFalse);
    expect(
      world.placeInventoryItem(_boomerang, (x: 2, y: 2, turns: 1)),
      isFalse,
    );
    expect(
      world.placeInventoryItem(_boomerang, (x: -1, y: 0, turns: 0)),
      isFalse,
    );
    final occupied = world.inventoryGrid().occupied;
    expect(occupied[const Point(1, 1)], _scroll);
    expect(occupied[const Point(1, 0)], _boomerang);
    expect(occupied.length, 4);
    expect(world.scrolls[LiteScroll.velo.index], 3);
  });

  test(
    'losing capacity overflows the staff and reload restores its position',
    () {
      final world = _run(hero: LiteHero.ashley)
        ..level = 6
        ..exp = 675;
      world.ownedWeapons.add(LiteWeapon.scettro);
      const staffAt = (x: 3, y: 0, turns: 0);
      expect(world.placeInventoryItem(_staff, staffAt), isTrue);
      world.supply.lunarPieces = 2;
      world
        ..level = 1
        ..exp = 0;
      final smaller = world.inventoryGrid();
      expect(smaller.side, 3);
      expect(smaller.overflow.map((entry) => entry.item.id), [_staff]);
      expect(world.ownedWeapons, contains(LiteWeapon.scettro));
      final resumed = _restore(world);
      expect(resumed.inventoryGrid().overflow.map((entry) => entry.item.id), [
        _staff,
      ]);
      expect(resumed.supply.lunarPieces, 2);
      resumed
        ..level = 6
        ..exp = 675;
      expect(resumed.inventoryGrid().side, 4);
      expect(_entry(resumed.inventoryGrid(), _staff).placement, staffAt);
      expect(resumed.inventoryGrid().overflow, isEmpty);
    },
  );

  test('the original inventory remains the only source of owned objects', () {
    final world = _run();
    world.scrolls[LiteScroll.velo.index] = 2;
    final old = jsonDecode(jsonEncode(world.toJson())) as Map<String, dynamic>;
    expect(old['supplies'], isNull);
    old['supplies'] = {
      'inventoryGrid': {
        'dimensionRank': 2,
        'positions': {
          _staff: [0, 0, 0],
          'lunarFragments': [0, 0, 0],
          _sword: [0, 0, 7],
        },
      },
    };
    final loaded = LiteRun.fromJson(old);
    final grid = loaded.inventoryGrid();
    expect(grid.side, 9);
    expect(grid.dimensionRank, 2);
    expect(grid.entries.map((entry) => entry.item.id), [_sword, _scroll]);
    expect(_entry(grid, _scroll).item.quantity, 2);
    expect(
      grid.spaceFor(LiteInventoryItem.forWeapon(LiteWeapon.spadaScudo)),
      isNull,
    );
    expect(
      grid.spaceFor(LiteInventoryItem.forWeapon(LiteWeapon.scettro)),
      isNotNull,
    );
    expect(_restore(loaded, wire: true).inventoryGrid().dimensionRank, 2);
  });

  test('the Master applies a placement only to the sender’s personal grid', () {
    final world = _run(players: 2);
    world.addCoopFighter(
      'guest',
      'Ospite',
      LiteHero.evasore,
      LiteWeapon.spadaScudo,
    );
    final guest = world.coopFighters.single;
    final host = OculumLiteCoop(
      runId: 'inventario',
      localAccount: 'master',
      send: (_) async => true,
      authority: world,
      epoch: 5,
    );
    addTearDown(host.dispose);
    void submit(String actor, int sequence, String choice) {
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
            'kind': 'inventoryPlace',
            'item': choice,
            'id': sequence,
          },
        },
        account: actor,
        sessionId: 'guest-device',
        verifiedMaster: false,
      );
    }

    final original = _entry(world.inventoryGrid(), _sword).placement;
    const target = (x: 0, y: 2, turns: 1);
    submit('blocked-user', 1, '$_sword/0/2/1');
    expect(_entry(world.inventoryGrid(guest), _sword).placement, original);
    submit('guest', 1, '$_sword/0/2/1');
    submit('guest', 1, '$_sword/0/1/1');
    submit('guest', 2, '$_sword/0/4/1');
    expect(_entry(world.inventoryGrid(guest), _sword).placement, target);
    expect(_entry(world.inventoryGrid(), _sword).placement, original);
    for (final wire in [false, true]) {
      final restored = _restore(world, wire: wire);
      expect(
        _entry(
          restored.inventoryGrid(restored.coopFighters.single),
          _sword,
        ).placement,
        target,
      );
      expect(_entry(restored.inventoryGrid(), _sword).placement, original);
    }
  });

  test('a real trade and fusion keep exactly one entry per owned weapon', () {
    final world = _run(players: 2, weapon: LiteWeapon.chakram)
      ..enemies.clear()
      ..obstacles.clear()
      ..stageClear = true
      ..restHub = true
      ..obser = 500
      ..position = const Point(8, 11);
    world.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco);
    final guest = world.coopFighters.single..position = const Point(9, 11);
    world.ownedWeapons.addAll([LiteWeapon.spadaScudo, LiteWeapon.doppieLame]);
    expect(
      world.fuseWeapons(LiteWeapon.chakram, LiteWeapon.spadaScudo),
      isTrue,
    );
    expect(
      world.inventoryGrid().entries.map((entry) => entry.item.id),
      hasLength(3),
    );
    expect(
      world.proposeAllyTrade(
        0,
        guest.id,
        const LiteTradeItem.weapon(LiteWeapon.doppieLame),
      ),
      isTrue,
    );
    final order = world.allyTrades.single.id;
    expect(world.respondAllyTrade(guest.id, order, accept: true), isTrue);
    expect(world.respondAllyTrade(guest.id, order, accept: true), isFalse);
    final restored = _restore(world);
    expect(restored.fusedWeapon(), LiteWeapon.spadaScudo);
    expect(
      restored.inventoryGrid().entries.map((entry) => entry.item.id),
      unorderedEquals([_sword, 'weapon:chakram']),
    );
    expect(
      restored
          .inventoryGrid(restored.coopFighters.single)
          .entries
          .map((entry) => entry.item.id),
      unorderedEquals(['weapon:doppieLame', 'weapon:arco']),
    );
  });
}
