import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const guestAccount = 'qa-guest';

LiteRun room({int players = 2, int seed = 251}) =>
    LiteRun(
        seed: seed,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.spadaScudo,
        explorationRoutes: false,
        suspendedRoutes: false,
        playerCount: players,
      )
      ..enemies.clear()
      ..obstacles.clear()
      ..stageClear = true
      ..position = const Point(8, 11)
      ..obser = 1000;

LiteCoopFighter guestIn(LiteRun run) {
  expect(
    run.addCoopFighter(
      guestAccount,
      'Ospite',
      LiteHero.evasore,
      LiteWeapon.spadaScudo,
    ),
    isTrue,
  );
  return run.coopFighters.single
    ..position = const Point(9, 11)
    ..obser = 200;
}

void fill(LiteRun run, [LiteCoopFighter? fighter]) {
  final stock = fighter?.supply ?? run.supply;
  for (final scroll in LiteScroll.values) {
    if (fighter == null) {
      run.scrolls[scroll.index] = 1;
    } else {
      stock.scrolls[scroll] = 1;
    }
  }
  stock
    ..token = true
    ..lunarPieces = 2;
}

LiteRun checkpoint(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

void main() {
  test('host purchase and cast update the grid through a checkpoint', () {
    final world = room(players: 1)..restHub = true;
    const item = LiteRestItem.brace;
    final scroll = item.scroll!;
    final id = 'scroll:${scroll.name}';
    int? count(LiteRun run) => run.inventoryGrid().entries
        .where((entry) => entry.item.id == id)
        .firstOrNull
        ?.item.quantity;

    world.position = LiteRestStation.merchant.position;
    expect(world.buyRestItem(item), isTrue);
    expect(world.buyRestItem(item), isTrue);
    expect(count(world), 2);
    expect(world.supply.scrolls[scroll], isNull);

    final resumed = checkpoint(world)
      ..restHub = false
      ..shopOpen = false
      ..oculum = 100;
    expect(count(resumed), 2);
    expect(resumed.equipScroll(0, scroll), isTrue);
    expect(resumed.castScroll(0, const Point(10, 10)), isTrue);
    expect(count(resumed), 1);
    expect(resumed.scrolls[scroll.index], 1);
  });

  test('shop rolls back a new stack and token while increasing a placed stack', () {
    final world = room(players: 1)..restHub = true;
    world.position = LiteRestStation.merchant.position;
    const existing = LiteRestItem.brace;
    const arriving = LiteRestItem.faglia;
    final scroll = existing.scroll!;
    world.scrolls[scroll.index] = 1;
    final stackId = 'scroll:${scroll.name}';
    const stackPosition = (x: 2, y: 2, turns: 0);
    expect(world.placeInventoryItem(stackId, stackPosition), isTrue);
    fill(world);
    world.scrolls[arriving.scroll!.index] = 0;
    world.supply.token = false;
    final before = world.inventoryGrid();
    expect(before.occupied, hasLength(before.side * before.side));
    final money = world.obser;
    expect(world.buyRestItem(arriving), isFalse);
    expect(world.buyRestItem(LiteRestItem.token), isFalse);
    expect(world.obser, money);
    expect(world.supply.token, isFalse);
    expect(world.inventoryGrid().occupied, before.occupied);
    expect(world.buyRestItem(existing), isTrue);
    expect(world.obser, money - world.restPrice(existing));
    expect(world.scrolls[scroll.index], 2);
    expect(world.inventoryGrid().occupied, before.occupied);

    final resumed = checkpoint(world)..restHub = true;
    resumed.position = LiteRestStation.merchant.position;
    resumed.supply.lunarPieces = 0;
    resumed.scrolls.fillRange(0, LiteScroll.values.length, 0);
    final cleared = resumed.inventoryGrid();
    expect(cleared.occupied.length, lessThan(cleared.side * cleared.side - 1));
    expect(resumed.buyRestItem(arriving), isTrue);
    expect(resumed.buyRestItem(LiteRestItem.token), isTrue);
    final after = resumed.inventoryGrid();
    for (final entry in cleared.occupied.entries) {
      expect(after.occupied[entry.key], entry.value);
    }
    expect(after.overflow, isEmpty);
    expect(checkpoint(resumed).inventoryGrid().occupied, after.occupied);
  });

  test('an overflowed scroll stack needs a free slot before it can grow', () {
    const item = LiteRestItem.brace;
    final scroll = item.scroll!;
    final id = 'scroll:${scroll.name}';
    const oldPosition = (x: 3, y: 3, turns: 0);
    final prepared =
        LiteRun(
            seed: 251,
            hero: LiteHero.ashley,
            weapon: LiteWeapon.spadaScudo,
            explorationRoutes: false,
          )
          ..restHub = true
          ..stageClear = true
          ..level = 6
          ..exp = 675
          ..obser = 100
          ..position = LiteRestStation.merchant.position;
    prepared.scrolls.fillRange(0, LiteScroll.values.length, 1);
    expect(prepared.inventoryGrid().side, 4);
    expect(prepared.placeInventoryItem(id, oldPosition), isTrue);
    prepared
      ..level = 1
      ..exp = 0;
    final world = checkpoint(prepared);
    LiteInventoryEntry stack() => world.inventoryGrid().entries.singleWhere(
      (entry) => entry.item.id == id,
    );
    final savedLayout = (world.toJson()['supplies'] as Map)['inventoryGrid'];
    final price = world.restPrice(item);
    expect(world.inventoryGrid().side, 3);
    expect(world.inventoryGrid().occupied, hasLength(9));
    expect(stack().placement, isNull);
    expect(world.canBuyRestItem(item), isTrue);
    expect(world.canFitRestItem(item), isFalse);
    expect(world.buyRestItem(item), isFalse);
    expect(world.obser, 100);
    expect(stack().item.quantity, 1);
    expect((world.toJson()['supplies'] as Map)['inventoryGrid'], savedLayout);

    world.scrolls[LiteScroll.dardo.index] = 0;
    final occupiedBeforePurchase = world.inventoryGrid().occupied;
    expect(occupiedBeforePurchase, hasLength(8));
    expect(world.canFitRestItem(item), isTrue);
    world.obser = price;
    expect(world.buyRestItem(item), isTrue);
    expect(world.obser, 0);
    final restoredPosition = stack().placement!;
    expect(world.inventoryGrid().occupied, {
      ...occupiedBeforePurchase,
      Point(restoredPosition.x, restoredPosition.y): id,
    });
    expect(stack().item.quantity, 2);

    world
      ..restHub = false
      ..stageClear = false
      ..oculum = 100
      ..position = const Point(10, 11)
      ..enemies.clear()
      ..obstacles.clear()
      ..fauna.clear();
    final enemy = LiteEnemy(
      5000,
      LiteEnemyKind.slime,
      const Point(14, 11),
      9000,
    )..stunned = 60;
    world.enemies.add(enemy);
    expect(world.equipScroll(0, scroll), isTrue);
    expect(world.castScroll(0, enemy.position), isTrue);
    expect(world.oculum, 100 - scroll.cost);
    for (var tick = 0; tick < 40; tick++) {
      world.step(.02);
    }
    expect(enemy.hp, lessThan(enemy.maxHp));
    expect(stack().item.quantity, 1);
    expect(stack().placement, restoredPosition);
  });

  test('the Master rejects a guest purchase of an unplaced scroll stack', () {
    final world = room()..restHub = true;
    expect(
      world.addCoopFighter(
        guestAccount,
        'Ospite',
        LiteHero.ashley,
        LiteWeapon.arco,
      ),
      isTrue,
    );
    final guest = world.coopFighters.single
      ..experience = 675
      ..position = LiteRestStation.merchant.position
      ..obser = 100;
    const item = LiteRestItem.brace;
    final scroll = item.scroll!;
    final id = 'scroll:${scroll.name}';
    guest.supply.scrolls[scroll] = 1;
    expect(world.placeInventoryItem(id, (x: 3, y: 3, turns: 0), guest), isTrue);
    guest.experience = 0;
    for (final other in LiteScroll.values.where((value) => value != scroll)) {
      guest.supply.scrolls[other] = 1;
    }
    expect(world.inventoryGrid(guest).occupied, hasLength(9));
    expect(
      world.inventoryGrid(guest).overflow.map((entry) => entry.item.id),
      contains(id),
    );
    expect(world.canBuyRestItem(item, fighter: guest), isTrue);
    final layout = world.inventoryGrid(guest).occupied;
    final master = OculumLiteCoop(
      runId: 'qa-market-overflow',
      localAccount: 'master',
      authority: world,
      epoch: 11,
      send: (_) async => true,
    );
    addTearDown(master.dispose);
    master.receive(
      {
        'runId': master.runId,
        'epoch': 11,
        'kind': 'playInput',
        'stage': world.stage,
        'arena': world.inputArena,
        'input': 1,
        'move': [0, 0],
        'aim': [10, 10],
        'restAction': {'kind': 'buy', 'item': item.name, 'id': 1},
      },
      account: guestAccount,
      sessionId: 'guest-device',
      verifiedMaster: false,
    );
    expect(guest.obser, 100);
    expect(guest.supply.scrolls[scroll], 1);
    expect(world.inventoryGrid(guest).occupied, layout);
    expect(world.obser, 1000);
  });

  test('a paid trade rechecks space before applying a saved offer', () {
    final world = room();
    final guest = guestIn(world);
    const axe = LiteWeapon.doppieLame;
    world.ownedWeapons.add(axe);
    bool propose() => world.proposeAllyTrade(
      0,
      guest.id,
      const LiteTradeItem.weapon(axe),
      const LiteTradeItem.obser(30),
    );
    expect(propose(), isTrue);
    final order = world.allyTrades.single.id;
    guest.ownedWeapons.add(LiteWeapon.guanti);
    fill(world, guest);
    final before = world.inventoryGrid(guest);
    expect(before.occupied, hasLength(before.side * before.side));
    expect(before.spaceFor(LiteInventoryItem.forWeapon(axe)), isNull);
    expect(propose(), isFalse);

    final reopened = checkpoint(world);
    final again = reopened.coopFighters.single;
    expect(reopened.respondAllyTrade(again.id, order, accept: true), isFalse);
    expect(reopened.message, contains('Manca spazio'));
    expect(again.obser, 200);
    expect(reopened.obser, 1000);
    expect(reopened.ownedWeapons, contains(axe));
    expect(again.ownedWeapons, isNot(contains(axe)));
    expect(reopened.inventoryGrid(again).occupied, before.occupied);
  });

  test(
    'classic shop protects old positions and only charges after space is made',
    () {
      final world = room(players: 1);
      world.ownedWeapons.add(LiteWeapon.guanti);
      fill(world);
      world.position = world.shopPosition;
      expect(world.interact(), isTrue);
      final candidate = world.shopWeapons.firstWhere(
        (item) => !world.ownedWeapons.contains(item),
      );
      final before = world.inventoryGrid();
      expect(
        before.entries
            .singleWhere((entry) => entry.item.id == 'weapon:guanti')
            .placement,
        isNotNull,
      );
      expect(before.spaceFor(LiteInventoryItem.forWeapon(candidate)), isNull);
      final price = world.priceForWeapon(candidate);
      expect(world.buyWeapon(candidate), isFalse);
      expect(world.obser, 1000);
      expect(world.message, contains('Fai spazio'));
      expect(world.inventoryGrid().occupied, before.occupied);
      world
        ..ownedWeapons.remove(LiteWeapon.guanti)
        ..scrolls.fillRange(0, LiteScroll.values.length, 0);
      final cleared = world.inventoryGrid();
      final planned = cleared.spaceFor(LiteInventoryItem.forWeapon(candidate));
      expect(planned, isNotNull);
      expect(world.buyWeapon(candidate), isTrue);
      expect(world.obser, 1000 - price);
      final after = world.inventoryGrid();
      expect(
        after.entries
            .singleWhere((entry) => entry.item.id == 'weapon:${candidate.name}')
            .placement,
        planned,
      );
      for (final entry in cleared.occupied.entries) {
        expect(after.occupied[entry.key], entry.value);
      }
      expect(checkpoint(world).inventoryGrid().occupied, after.occupied);
    },
  );

  test('a barter may reuse only the shapes of the outgoing weapons', () {
    final world = room();
    final guest = guestIn(world);
    const give = LiteWeapon.doppieLame, take = LiteWeapon.pistolaRicognitore;
    world.ownedWeapons.add(give);
    guest.ownedWeapons.add(take);
    fill(world);
    fill(world, guest);
    expect(
      world.inventoryGrid().spaceFor(LiteInventoryItem.forWeapon(take)),
      isNull,
    );
    expect(
      world.inventoryGrid(guest).spaceFor(LiteInventoryItem.forWeapon(give)),
      isNull,
    );
    expect(
      world.proposeAllyTrade(
        0,
        guest.id,
        const LiteTradeItem.weapon(give),
        const LiteTradeItem.weapon(take),
      ),
      isTrue,
    );
    final order = world.allyTrades.single.id;
    expect(world.respondAllyTrade(guest.id, order, accept: true), isTrue);
    expect(world.ownedWeapons, contains(take));
    expect(guest.ownedWeapons, contains(give));
    expect(
      world.inventoryGrid().overflow.map((entry) => entry.item.id),
      isNot(contains('weapon:pistolaRicognitore')),
    );
    expect(
      world.inventoryGrid(guest).overflow.map((entry) => entry.item.id),
      isNot(contains('weapon:doppieLame')),
    );
  });

  test(
    'the rest forge and signature shop both reject weapons without space',
    () {
      final world = room()..restHub = true;
      final guest = guestIn(world);
      guest.ownedWeapons.add(LiteWeapon.guanti);
      fill(world, guest);
      expect(world.canBuySignature(LiteWeapon.chakram, guest), isTrue);
      expect(world.buySignature(LiteWeapon.chakram, guest), isFalse);
      expect(world.canBuyRestItem(LiteRestItem.lame, fighter: guest), isTrue);
      expect(world.buyRestItem(LiteRestItem.lame, fighter: guest), isFalse);
      expect(guest.obser, 200);
      expect(guest.ownedWeapons, isNot(contains(LiteWeapon.chakram)));
      expect(guest.ownedWeapons, isNot(contains(LiteWeapon.doppieLame)));
    },
  );

  test('an old Goblin quote cannot debit twice after rejoin', () {
    final world = room(seed: 109)..restHub = true;
    final guest = guestIn(world);
    final quote = world.inventoryExpansionOffer(guest)!;
    final master = OculumLiteCoop(
      runId: 'qa-market',
      localAccount: 'master',
      authority: world,
      epoch: 11,
      send: (_) async => true,
    );
    addTearDown(master.dispose);
    void submit(
      OculumLiteCoop server,
      int epoch,
      int seq,
      int rank,
      String arena,
    ) {
      final world = server.authority!;
      server.receive(
        {
          'kind': 'playInput',
          'runId': server.runId,
          'epoch': epoch,
          'stage': world.stage,
          'arena': world.inputArena,
          'input': seq,
          'move': [0, 0],
          'aim': [14, 11],
          'restAction': {
            'kind': 'inventoryExpansion',
            'item': '$rank/$arena',
            'id': seq,
          },
        },
        account: guestAccount,
        sessionId: 'qa-device-${server.epoch}',
        verifiedMaster: false,
      );
    }

    submit(master, 11, 1, quote.rank, quote.arena);
    expect(guest.obser, 200 - quote.price);
    expect(world.inventoryGrid(guest).dimensionRank, 1);

    final resumed = checkpoint(world)..suspendCoopControls();
    final replacement = OculumLiteCoop(
      runId: master.runId,
      localAccount: 'master',
      authority: resumed,
      epoch: 12,
      send: (_) async => true,
    );
    addTearDown(replacement.dispose);
    submit(replacement, 11, 1, quote.rank, quote.arena);
    submit(replacement, 12, 1, quote.rank, quote.arena);
    submit(replacement, 12, 2, quote.rank + 1, quote.arena);
    final rejoined = resumed.coopFighters.single;
    expect(rejoined.obser, 200 - quote.price);
    expect(resumed.inventoryGrid(rejoined).dimensionRank, 1);
    expect(resumed.inventoryExpansionOffer(rejoined), isNull);
  });

  test('the original boss instance cannot award the Eye Symbol again after restore', () {
    final world = room();
    guestIn(world);
    void defeatSameInstance(LiteRun run) {
      final ally = run.coopFighters.single;
      expect(
        run.setCoopControls(
          ally.account,
          const Point(0, 0),
          ally.position,
          attack: false,
        ),
        isTrue,
      );
      final enemy = LiteEnemy(
        10000,
        LiteEnemyKind.luce,
        const Point(18, 11),
        80,
      )..stunned = 15;
      run.enemies.add(enemy);
      run.projectiles.add(
        LiteProjectile(
          position: enemy.position - const Point<double>(.25, 0),
          direction: const Point(1, 0),
          speed: 9,
          remaining: 1,
          damage: 10000,
        ),
      );
      run.step(.125);
      expect(enemy.hp, 0);
    }

    defeatSameInstance(world);
    expect(world.eyeSymbolsOf(), 1);
    expect(world.eyeSymbolsOf(world.coopFighters.single), 1);
    final reopened = checkpoint(world);
    defeatSameInstance(reopened);
    expect(reopened.eyeSymbolsOf(), 1);
    expect(reopened.eyeSymbolsOf(reopened.coopFighters.single), 1);
  });
}
