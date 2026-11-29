import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _tradeRoom() {
  final world =
      LiteRun(
          seed: 251,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          playerCount: 2,
        )
        ..enemies.clear()
        ..obstacles.clear()
        ..stageClear = true
        ..position = const Point(8, 11)
        ..obser = 100;
  world.addCoopFighter(
    'guest',
    'Ospite',
    LiteHero.evasore,
    LiteWeapon.spadaScudo,
  );
  world.coopFighters.single
    ..position = const Point(9, 11)
    ..obser = 40;
  return world;
}

void main() {
  test('an offer requires acceptance and the host applies it exactly once', () {
    final world = _tradeRoom();
    final master = OculumLiteCoop(
      runId: 'run',
      localAccount: 'host',
      authority: world,
      send: (_) async => true,
    );
    addTearDown(master.dispose);
    final guest = world.coopFighters.single;
    guest.ownedWeapons.add(LiteWeapon.chakram);
    master.proposeTrade(
      guest.id,
      const LiteTradeItem.obser(25),
      const LiteTradeItem.weapon(LiteWeapon.chakram),
    );
    expect(world.obser, 100);
    expect(guest.obser, 40);
    final offer = world.allyTrades.single;
    expect(
      LiteRun.fromJson(world.toJson(includeEffects: true))
          .allyTrades
          .single
          .give
          .label,
      '25 Obser',
    );
    master.respondTrade(offer.id, accept: true);
    expect(
      world.allyTrades,
      hasLength(1),
      reason: 'the sender cannot self-accept',
    );
    for (var input = 1; input <= 2; input++) {
      master.receive(
        {
          'runId': 'run',
          'kind': 'playInput',
          'stage': world.stage,
          'arena': world.inputArena,
          'input': input,
          'move': [0, 0],
          'aim': [9, 11],
          'restAction': {'id': 1, 'kind': 'allyAccept', 'item': '${offer.id}'},
        },
        account: 'guest',
        sessionId: 'guest-seat',
        verifiedMaster: false,
      );
    }
    expect(world.allyTrades, isEmpty);
    expect(world.obser, 75);
    expect(guest.obser, 65);
    expect(world.ownedWeapons, contains(LiteWeapon.chakram));
    expect(guest.ownedWeapons, isNot(contains(LiteWeapon.chakram)));
    final restored = LiteRun.fromJson(world.toJson());
    expect(restored.obser + restored.coopFighters.single.obser, 140);
    expect(restored.ownedWeapons, contains(LiteWeapon.chakram));
  });

  test('a learned Art moves once and removes its old Grimoire binding', () {
    final world = _tradeRoom();
    final guest = world.coopFighters.single;
    const art = LiteLearnedArt.basalto;
    const action = LiteGrimoireAction.art(art);
    world.restoreProfileGrimoire([art], null);
    expect(world.assignGrimoire(4, action), isTrue);
    expect(
      world.proposeAllyTrade(0, guest.id, const LiteTradeItem.art(art)),
      isFalse,
      reason: 'the receiving player needs the Grimoire',
    );
    guest.supply.hasGrimoire = true;
    expect(
      world.proposeAllyTrade(0, guest.id, const LiteTradeItem.art(art)),
      isTrue,
    );
    expect(
      world.respondAllyTrade(
        guest.id,
        world.allyTrades.single.id,
        accept: true,
      ),
      isTrue,
    );
    expect(world.grimoireArts(), isNot(contains(art)));
    expect(world.grimoireSlots()[4], isNull);
    expect(world.grimoireArts(guest), contains(art));
    expect(world.assignGrimoire(4, action, guest), isTrue);
  });

  test('an ally cannot take an equipped weapon or accept an offer after moving away', () {
    final world = _tradeRoom();
    final guest = world.coopFighters.single;
    expect(
      world.proposeAllyTrade(
        0,
        guest.id,
        const LiteTradeItem.weapon(LiteWeapon.arco),
      ),
      isFalse,
    );
    expect(
      world.proposeAllyTrade(0, guest.id, const LiteTradeItem.obser(100)),
      isTrue,
    );
    guest.position = const Point(17, 11);
    expect(
      world.respondAllyTrade(
        guest.id,
        world.allyTrades.single.id,
        accept: true,
      ),
      isFalse,
    );
    expect(world.obser, 100);
    expect(guest.obser, 40);
  });
}
