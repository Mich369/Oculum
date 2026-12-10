import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _account = 'ospite';

LiteRun _run() {
  final run =
      LiteRun(
          seed: 61,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.spadaScudo,
          biome: LiteBiome.postea,
          playerCount: 2,
        )
        ..enemies.clear()
        ..obstacles.clear();
  expect(
    run.addCoopFighter(_account, 'Ospite', LiteHero.evasore, LiteWeapon.arco),
    isTrue,
  );
  run.setCoopControls(_account, const Point(0, 0), run.position, attack: false);
  return run;
}

LiteRun _restore(LiteRun run, {bool replica = false}) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: replica)))
      as Map<String, dynamic>,
);

void _fillInventory(LiteRun run, LiteCoopFighter guest) {
  for (final scroll in LiteScroll.values) {
    guest.supply.scrolls[scroll] = 1;
  }
  expect(run.inventoryGrid(guest).occupied, hasLength(9));
}

void main() {
  test(
    'la pergamena cade nella Griglia dell’ospite più vicino una sola volta',
    () {
      var run = _run()..position = const Point(6, 11);
      final guest = run.coopFighter(_account)!..position = const Point(6.7, 11);
      const scroll = LiteScroll.raggioAlPlasma;
      run.loot.add(
        LiteLoot(guest.position, LiteLootKind.scroll, 2, scroll: scroll),
      );
      run.step(.01);
      expect(guest.supply.scrolls[scroll], 2);
      expect(run.scrolls[scroll.index], 0);
      expect(run.loot, isEmpty);
      expect(run.assignQuickScroll(scroll, guest), isTrue);
      final remote = _restore(run, replica: true);
      final remoteGuest = remote.coopFighter(_account)!;
      expect(remote.quickCombatScroll(remoteGuest), scroll);
      expect(
        remote
            .inventoryGrid(remoteGuest)
            .entries
            .any(
              (entry) =>
                  entry.item.id == 'scroll:${scroll.name}' &&
                  entry.placement != null,
            ),
        isTrue,
      );
      run = _restore(run)..step(.1);
      expect(run.coopFighter(_account)!.supply.scrolls[scroll], 2);
      expect(run.scrolls[scroll.index], 0);
    },
  );

  test('spazio e portata determinano chi prende l’arma e il recupero lascia il drop a terra', () {
    var run = _run()..position = const Point(5, 11);
    final guest = run.coopFighter(_account)!..position = const Point(7, 11);
    const blade = LiteWeapon.doppieLame;
    _fillInventory(run, guest);
    run.loot.add(
      LiteLoot(guest.position, LiteLootKind.weapon, 1, weapon: blade),
    );
    run.step(.01);
    expect(guest.ownedWeapons, isNot(contains(blade)));
    expect(run.loot.single.weapon, blade);
    run = _restore(run)..position = const Point(6.35, 11);
    final resumed = run.coopFighter(_account)!;
    run.step(.01);
    expect(run.ownedWeapons.where((weapon) => weapon == blade), hasLength(1));
    expect(resumed.ownedWeapons, isNot(contains(blade)));
    expect(run.loot, isEmpty);
  });

  test('una pila già posata riceve pergamene anche a Griglia piena', () {
    final run = _run()..position = const Point(5, 11);
    final guest = run.coopFighter(_account)!..position = const Point(7, 11);
    _fillInventory(run, guest);
    const scroll = LiteScroll.dardo;
    run.loot.add(
      LiteLoot(guest.position, LiteLootKind.scroll, 2, scroll: scroll),
    );
    run.step(.01);
    expect(guest.supply.scrolls[scroll], 3);
    expect(run.loot, isEmpty);
  });

  test('il Ragno Saldatore lascia l’arma per l’ospite anche se il Master la possiede', () {
    final run = _run()..position = const Point(4.5, 11);
    final guest = run.coopFighter(_account)!..position = const Point(7, 11);
    guest.supply.restore({
      ...guest.supply.frame,
      'inventoryGrid': {'dimensionRank': 1},
    });
    const blade = LiteWeapon.carabinaImpulsi;
    run.ownedWeapons.add(blade);
    const fallenAt = Point<double>(5.5, 11);
    final enemy = LiteEnemy(100, LiteEnemyKind.ragnoSaldatore, fallenAt, 1);
    run.enemies.add(enemy);
    expect(run.attack(fallenAt), isTrue);
    expect(run.loot.where((item) => item.weapon == blade), hasLength(1));

    for (
      var frame = 0;
      frame < 60 && !guest.ownedWeapons.contains(blade);
      frame++
    ) {
      run.setCoopControls(
        _account,
        fallenAt - guest.position,
        fallenAt,
        attack: false,
        slow: true,
      );
      run.step(1 / 120);
    }
    expect(guest.ownedWeapons, contains(blade));
    expect(run.ownedWeapons.where((weapon) => weapon == blade), hasLength(1));
    expect(run.loot.where((item) => item.weapon == blade), isEmpty);
    expect(run.assignQuickWeapon(1, blade, guest), isTrue);
    expect(run.switchCombatWeapon(1, guest), isTrue);
    expect(_restore(run).coopFighter(_account)!.weapon, blade);
  });

  test(
    'la pila ospite al limite conserva il bottino per un altro giocatore',
    () {
      final run = _run()..position = const Point(5, 11);
      final guest = run.coopFighter(_account)!..position = const Point(7, 11);
      const scroll = LiteScroll.raggioAlPlasma;
      guest.supply.scrolls[scroll] = 98;
      run.loot.add(
        LiteLoot(guest.position, LiteLootKind.scroll, 2, scroll: scroll),
      );
      run.step(.01);
      expect(guest.supply.scrolls[scroll], 98);
      expect(run.loot.single.amount, 2);
      run.position = const Point(6.4, 11);
      run.step(.01);
      expect(run.loot, isEmpty);
      final resumed = _restore(run);
      expect(resumed.coopFighter(_account)!.supply.scrolls[scroll], 98);
      expect(resumed.scrolls[scroll.index], 2);
    },
  );

  test('un ospite disconnesso o a terra lascia la pergamena al Master', () {
    for (final disconnected in [true, false]) {
      final run = _run()..position = const Point(6, 11);
      final guest = run.coopFighter(_account)!;
      guest.position = const Point(6.7, 11);
      if (disconnected) {
        run.suspendCoopControls();
      } else {
        guest.hp = 0;
      }
      const scroll = LiteScroll.raggioAlPlasma;
      run.loot.add(
        LiteLoot(guest.position, LiteLootKind.scroll, 1, scroll: scroll),
      );
      run.step(.01);
      expect(guest.supply.scrolls[scroll], isNull);
      expect(run.scrolls[scroll.index], 1);
      expect(run.loot, isEmpty);
    }
  });
}
