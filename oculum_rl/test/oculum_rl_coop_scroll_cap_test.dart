import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _account = 'ospite';

LiteRun _world() {
  final run =
      LiteRun(
          seed: 251,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.spadaScudo,
          playerCount: 2,
          explorationRoutes: false,
        )
        ..obstacles.clear()
        ..enemies.clear()
        ..position = const Point(8, 11);
  expect(
    run.addCoopFighter(_account, 'Ospite', LiteHero.evasore, LiteWeapon.arco),
    isTrue,
  );
  run.coopFighter(_account)!.position = run.position;
  return run;
}

LiteRun _restore(LiteRun run, {required bool wire}) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: wire)))
      as Map<String, dynamic>,
);

void main() {
  test('a guest pickup over 99 keeps the full stack on the ground', () {
    final world = _world();
    final guest = world.coopFighter(_account)!;
    const scroll = LiteScroll.velo;
    world.scrolls[scroll.index] = 2;
    expect(world.dropInventoryItem('scroll:velo'), isTrue);
    world.hp = 0;
    guest.supply.scrolls[scroll] = 98;
    final drop = world.inventoryDrops.single;

    expect(world.pickUpInventoryDrop(drop.id, guest), isFalse);
    expect(world.inventoryDrops.single.item.quantity, 2);
    expect(guest.supply.scrolls[scroll], 98);
    final interrupted = _restore(world, wire: true);
    expect(interrupted.inventoryDrops.single.item.quantity, 2);
    expect(interrupted.coopFighter(_account)!.supply.scrolls[scroll], 98);

    guest.supply.scrolls[scroll] = 97;
    expect(world.pickUpInventoryDrop(drop.id, guest), isTrue);
    expect(world.pickUpInventoryDrop(drop.id, guest), isFalse);
    expect(world.inventoryDrops, isEmpty);
    expect(guest.supply.scrolls[scroll], 99);
    expect(
      _restore(
        world,
        wire: false,
      ).coopFighter(_account)!.supply.scrolls[scroll],
      99,
    );
  });

  test('a guest purchase debits the 99th scroll and refuses the 100th', () {
    final world = _world()..restHub = true;
    final guest = world.coopFighter(_account)!
      ..position = LiteRestStation.merchant.position
      ..obser = 1000;
    const item = LiteRestItem.brace;
    final scroll = item.scroll!;
    guest.supply.scrolls[scroll] = 98;
    final original = guest.obser;
    final price = world.restPrice(item, fighter: guest);

    expect(world.buyRestItem(item, fighter: guest), isTrue);
    expect(guest.supply.scrolls[scroll], 99);
    expect(guest.obser, original - price);
    final placement = world.inventoryGrid(guest).occupied;
    expect(world.canBuyRestItem(item, fighter: guest), isFalse);
    expect(world.buyRestItem(item, fighter: guest), isFalse);
    expect(guest.obser, original - price);
    expect(guest.supply.scrolls[scroll], 99);
    expect(world.inventoryGrid(guest).occupied, placement);
    expect(
      _restore(world, wire: true).coopFighter(_account)!.supply.scrolls[scroll],
      99,
    );
  });

  test('the Master retains scroll quantities above 99 through both frames', () {
    final world = _world()..restHub = true;
    world.position = LiteRestStation.merchant.position;
    world.obser = 1000;
    const item = LiteRestItem.brace;
    final scroll = item.scroll!;
    world.scrolls[scroll.index] = 99;
    expect(world.buyRestItem(item), isTrue);
    expect(world.scrolls[scroll.index], 100);
    expect(world.dropInventoryItem('scroll:${scroll.name}'), isTrue);
    expect(world.pickUpInventoryDrop(world.inventoryDrops.single.id), isTrue);
    for (final wire in [false, true]) {
      expect(_restore(world, wire: wire).scrolls[scroll.index], 100);
    }
  });
}
