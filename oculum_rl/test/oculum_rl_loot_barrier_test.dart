import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _left = Point<double>(12, 10);
const _drop = Point<double>(12.78, 10);
const _right = Point<double>(13.43, 10.36);
const _tick = 1 / 120;
const _guest = 'ospite';

LiteRun _run({int players = 1}) =>
    LiteRun(
        seed: 251,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.guanti,
        explorationRoutes: false,
        playerCount: players,
      )
      ..position = _left
      ..hp = 40
      ..enemies.clear()
      ..fauna.clear()
      ..loot.clear()
      ..obstacles.clear()
      ..obstacles.add(LiteObstacle(12.36, 8, .12, 4, fixedMap: true));

void main() {
  test('solo loot stays behind cover across a checkpoint', () {
    var run = _run();
    final oldScrolls = run.scrolls[LiteScroll.velo.index];
    run.loot.addAll([
      LiteLoot(_drop, LiteLootKind.scroll, 1, scroll: LiteScroll.velo),
      LiteLoot(_drop, LiteLootKind.weapon, 1, weapon: LiteWeapon.arco),
      LiteLoot(_drop, LiteLootKind.greenStone, 1),
      LiteLoot(_drop, LiteLootKind.lunarSymbol, 3),
    ]);

    run.step(_tick);
    expect(run.loot, hasLength(4), reason: 'Una parete separa il bottino.');
    expect(run.hp, 40);
    expect(run.scrolls[LiteScroll.velo.index], oldScrolls);
    expect(run.ownedWeapons, isNot(contains(LiteWeapon.arco)));
    expect(run.supply.lunarPieces, 0);

    run = LiteRun.fromJson(run.toJson());
    run.step(_tick);
    expect(run.loot, hasLength(4));
    run.position = _right;
    run.step(_tick);
    expect(run.loot, isEmpty);
    expect(run.hp, 60);
    expect(run.scrolls[LiteScroll.velo.index], oldScrolls + 1);
    expect(run.ownedWeapons, contains(LiteWeapon.arco));
    expect(run.supply.lunarPieces, 3);
    run.step(_tick);
    expect(run.supply.lunarPieces, 3);
  });

  test('co-op selects the nearest player on the reachable side', () {
    var run = _run(players: 2);
    expect(
      run.addCoopFighter(_guest, 'Ospite', LiteHero.evasore, LiteWeapon.guanti),
      isTrue,
    );
    run.coopFighter(_guest)!
      ..position = _left
      ..hp = 40;
    run.position = _drop + const Point(.82, 0);
    run.loot.addAll([
      LiteLoot(_drop, LiteLootKind.greenStone, 1),
      LiteLoot(_drop, LiteLootKind.lunarSymbol, 3),
    ]);
    run = LiteRun.fromJson(run.toJson());
    final guest = run.coopFighter(_guest)!;
    run.setCoopControls(_guest, const Point(0, 0), _drop, attack: false);
    expect(
      guest.position.distanceTo(_drop),
      lessThan(run.position.distanceTo(_drop)),
    );

    run.step(_tick);
    expect(run.loot, isEmpty);
    expect(guest.hp, 40, reason: 'Il giocatore più vicino è dietro al muro.');
    expect(guest.supply.lunarPieces, 0);
    expect(run.hp, 60);
    expect(run.supply.lunarPieces, 3);
    run.step(_tick);
    expect(run.supply.lunarPieces, 3);
  });
}
