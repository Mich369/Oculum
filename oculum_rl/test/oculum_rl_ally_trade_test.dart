import 'dart:convert';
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
  test('split Stareyes transfers its rank and charge through a checkpoint', () {
    final world = _tradeRoom()..restHub = true;
    final guest = world.coopFighters.single;
    const sword = LiteWeapon.stareyes;
    const offer = LiteTradeItem.weapon(sword);
    world.position = world.restStationPoint(LiteRestStation.forge);
    guest.position = world.position;
    world
      ..obser = 200
      ..ownedWeapons.add(sword);
    world.supply.restore({
      'forge': {'stareyes': 7},
    });
    expect(world.fuseWeapons(LiteWeapon.arco, sword), isTrue);
    expect(world.fusedWeapon(), sword);

    const target = Point<double>(15, 11);
    world
      ..restHub = false
      ..stageClear = false
      ..position = const Point<double>(10, 11)
      ..enemies.add(
        LiteEnemy(1001, LiteEnemyKind.slime, target, 2000)..stunned = 60,
      );
    for (var swing = 0; swing < 2; swing++) {
      expect(world.attack(target), isTrue);
      for (var tick = 0; tick < 25; tick++) {
        world.step(.05);
      }
    }
    expect(world.stareyesWaves, isEmpty);
    expect(world.toJson()['supplies']['stareyesSwings'], 2);

    world
      ..restHub = true
      ..stageClear = true
      ..enemies.clear()
      ..position = world.restStationPoint(LiteRestStation.forge);
    guest.position = world.position;
    expect(
      world.setCoopControls('guest', const Point(0, 0), target, attack: false),
      isTrue,
    );
    expect(world.proposeAllyTrade(0, guest.id, offer), isFalse);
    expect(world.splitWeapons(), isTrue);
    expect(world.proposeAllyTrade(0, guest.id, offer), isTrue);
    final id = world.allyTrades.single.id;
    expect(world.respondAllyTrade(guest.id, id, accept: true), isTrue);
    expect(world.respondAllyTrade(guest.id, id, accept: true), isFalse);

    final copy = LiteRun.fromJson(
      jsonDecode(jsonEncode(world.toJson())) as Map<String, dynamic>,
    );
    final restored = copy.coopFighters.single;
    expect(copy.weaponFusion(), isNull);
    expect(copy.ownedWeapons, isNot(contains(sword)));
    expect(copy.supply.forgeRank(sword), 0);
    expect(restored.ownedWeapons, contains(sword));
    expect(restored.supply.forgeRank(sword), 7);
    expect(copy.toJson()['supplies']['stareyesSwings'], isNull);
    expect(copy.toJson()['fighters'].single['supplies']['stareyesSwings'], 2);

    expect(copy.equipFromForge(sword, restored), isTrue);
    restored.position = const Point<double>(10, 11);
    copy
      ..restHub = false
      ..stageClear = false
      ..enemies.add(
        LiteEnemy(1001, LiteEnemyKind.slime, target, 2000)..stunned = 60,
      );
    expect(
      copy.setCoopControls('guest', const Point(0, 0), target, attack: true),
      isTrue,
    );
    copy.step(.02);
    expect(
      copy.stareyesWaves.map((wave) => (wave.caster, wave.rank)),
      hasLength(3),
    );
    expect(
      copy.stareyesWaves.every(
        (wave) => wave.caster == restored.id && wave.rank == 7,
      ),
      isTrue,
    );
  });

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
