import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _forge({LiteHero hero = LiteHero.evasore, bool coOp = false}) =>
    LiteRun(
        seed: 251,
        hero: hero,
        weapon: LiteWeapon.stareyes,
        playerCount: coOp ? 2 : 1,
        explorationRoutes: false,
        difficulty: LiteDifficulty.difficile,
      )
      ..restHub = true
      ..stageClear = true
      ..obser = 2000
      ..ascensionDust = 23;

LiteRun _restore(LiteRun run, {Map<String, int>? ranks, bool guest = false}) {
  final frame = jsonDecode(
    jsonEncode(run.toJson(includeEffects: true)),
  ) as Map<String, dynamic>;
  if (ranks != null) {
    final actor = guest ? (frame['fighters'] as List).single as Map : frame;
    final supplies =
        actor.putIfAbsent('supplies', () => <String, Object>{}) as Map;
    supplies['forge'] = ranks;
  }
  return LiteRun.fromJson(frame);
}

void main() {
  test('la campagna applica entrambe le tariffe a tutti i gradi', () {
    final run = _forge()..obser = 2000;
    const raw = [25, 40, 55, 70, 90, 115, 145, 180, 220, 270, 330, 400];
    const dust = [1, 1, 1, 1, 2, 2, 2, 2, 2, 3, 3, 3];
    for (final (rank, price) in raw.indexed) {
      final quote = run.weaponTemperOffer()!;
      expect(quote.price, price);
      expect(quote.dust, dust[rank]);
      final before = run.obser;
      final beforeDust = run.ascensionDust;
      expect(run.buyWeaponTemper(quote.stamp), isTrue);
      expect(run.effectiveForgeRank(LiteWeapon.stareyes), rank + 1);
      expect(run.obser, before - price);
      expect(run.ascensionDust, beforeDust - dust[rank]);
    }
    expect(run.obser, 60);
    expect(run.ascensionDust, 0);
    expect(run.weaponTemperOffer(), isNull);
  });

  test(
    'Pyrel starts with seven stars per wave immediately after equipping',
    () {
      final world = _forge(hero: LiteHero.pyrel);
      world.ownedWeapons.add(LiteWeapon.stareyes);
      if (world.weapon != LiteWeapon.stareyes) {
        expect(world.equipFromForge(LiteWeapon.stareyes), isTrue);
      }
      const target = Point<double>(15, 11);
      world
        ..restHub = false
        ..stageClear = false
        ..obstacles.clear()
        ..enemies.clear()
        ..position = const Point<double>(10, 11);
      world.enemies.add(
        LiteEnemy(1001, LiteEnemyKind.slime, target, 2000)..stunned = 60,
      );
      for (var swing = 0; swing < 3; swing++) {
        expect(world.attack(target), isTrue);
        if (swing < 2) {
          for (var tick = 0; tick < 6; tick++) {
            world.step(.10);
          }
        }
      }
      expect(world.stareyesWaves.map((wave) => wave.rank), [3, 3, 3]);
      expect(world.stareyesWaves.map((wave) => wave.points.length), [7, 7, 7]);
    },
  );

  test('the original grade follows each eligible owner without leaking', () {
    for (final (hero, expected) in [
      (LiteHero.pyrel, 3),
      (LiteHero.demoneMaggiore, 3),
      (LiteHero.cavaliereLunare, 3),
      (LiteHero.demoneIntermedio, 2),
      (LiteHero.demoneMinore, 1),
      (LiteHero.evasore, 0),
    ]) {
      final world = _forge(hero: hero);
      world.ownedWeapons.remove(LiteWeapon.stareyes);
      expect(world.effectiveForgeRank(LiteWeapon.stareyes), 0);
      world.ownedWeapons.add(LiteWeapon.stareyes);
      expect(world.effectiveForgeRank(LiteWeapon.stareyes), expected);
      final restored = _restore(world);
      expect(restored.effectiveForgeRank(LiteWeapon.stareyes), expected);
    }

    final world = _forge(coOp: true);
    expect(
      world.addCoopFighter(
        'pyrel',
        'Pyrel',
        LiteHero.pyrel,
        LiteWeapon.scettro,
      ),
      isTrue,
    );
    final guest = world.coopFighters.single;
    guest.ownedWeapons.add(LiteWeapon.stareyes);
    expect(world.effectiveForgeRank(LiteWeapon.stareyes, guest), 3);
    expect(world.effectiveForgeRank(LiteWeapon.scettro, guest), 0);
    expect(world.effectiveForgeRank(LiteWeapon.stareyes), 0);
  });

  test('a fused pair keeps its surcharge when only one member can advance', () {
    final setup = _forge();
    setup.ownedWeapons.addAll([LiteWeapon.spadaScudo, LiteWeapon.arco]);
    expect(
      setup.fuseWeapons(LiteWeapon.stareyes, LiteWeapon.spadaScudo),
      isTrue,
    );
    final world = _restore(
      setup,
      ranks: {'stareyes': 11, 'spadaScudo': 10, 'arco': 8},
    );
    final initial = world.obser;
    final pair = world.weaponTemperOffer()!;
    expect(pair.joint, isTrue);
    expect(pair.price, 540);
    expect(pair.dust, 3);
    expect(world.buyWeaponTemper(pair.stamp), isTrue);
    expect(world.ascensionDust, 20);
    expect(world.obser, initial - pair.price);
    expect(world.effectiveForgeRank(LiteWeapon.stareyes), 12);
    expect(world.effectiveForgeRank(LiteWeapon.spadaScudo), 11);
    expect(world.effectiveForgeRank(LiteWeapon.arco), 8);

    final single = world.weaponTemperOffer()!;
    expect(single.joint, isFalse);
    expect(single.upgrades.single.weapon, LiteWeapon.spadaScudo);
    expect(single.price, 540);
    expect(single.dust, 3);
    expect(world.buyWeaponTemper(pair.stamp), isFalse);
    expect(world.buyWeaponTemper(single.stamp), isTrue);
    expect(world.obser, initial - pair.price - single.price);
    expect(world.ascensionDust, 17);
    expect(world.effectiveForgeRank(LiteWeapon.spadaScudo), 12);
    expect(world.weaponTemperOffer(), isNull);
    expect(world.buyRestItem(LiteRestItem.tempra), isFalse);
  });

  test(
    'a capped secondary keeps the fusion surcharge and checks the balance',
    () {
      final setup = _forge();
      setup.ownedWeapons.add(LiteWeapon.spadaScudo);
      expect(
        setup.fuseWeapons(LiteWeapon.stareyes, LiteWeapon.spadaScudo),
        isTrue,
      );
      final world = _restore(setup, ranks: {'stareyes': 11, 'spadaScudo': 12});
      final offer = world.weaponTemperOffer()!;
      expect(offer.price, 540);
      expect(offer.upgrades.single.weapon, LiteWeapon.stareyes);
      world.obser = offer.price - 1;
      expect(world.buyWeaponTemper(offer.stamp), isFalse);
      expect(world.effectiveForgeRank(LiteWeapon.stareyes), 11);
      world.obser = offer.price;
      world.ascensionDust = offer.dust - 1;
      world.crystals = 20;
      expect(world.canBuyRestItem(LiteRestItem.tempra), isFalse);
      expect(world.buyWeaponTemper(offer.stamp), isFalse);
      expect(world.obser, offer.price);
      expect(world.effectiveForgeRank(LiteWeapon.stareyes), 11);
      world.ascensionDust = offer.dust;
      expect(world.buyWeaponTemper(offer.stamp), isTrue);
      expect(world.ascensionDust, 0);
      expect(world.crystals, 20);
      expect(world.obser, 0);
      expect(world.weaponTemperOffer(), isNull);
    },
  );

  test(
    'a fusion without Stareyes prices the active weapon with the surcharge',
    () {
      final world = _forge();
      world.ownedWeapons.addAll([LiteWeapon.spadaScudo, LiteWeapon.arco]);
      expect(world.fuseWeapons(LiteWeapon.spadaScudo, LiteWeapon.arco), isTrue);
      final ordinary = world.weaponTemperOffer()!;
      expect(ordinary.members.single.weapon, LiteWeapon.spadaScudo);
      expect(ordinary.price, 34);
      expect(ordinary.dust, 1);
      expect(world.buyRestItem(LiteRestItem.tempra), isTrue);
      expect(world.effectiveForgeRank(LiteWeapon.spadaScudo), 1);
      expect(world.effectiveForgeRank(LiteWeapon.arco), 0);
      expect(world.effectiveForgeRank(LiteWeapon.stareyes), 0);
    },
  );

  test(
    'the Master accepts only the current personal quote, once across rejoin',
    () {
      final setup = _forge(coOp: true);
      setup.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.stareyes,
      );
      final guest = setup.coopFighters.single
        ..obser = 800
        ..ascensionDust = 5;
      guest.ownedWeapons.add(LiteWeapon.spadaScudo);
      expect(
        setup.fuseWeapons(LiteWeapon.stareyes, LiteWeapon.spadaScudo, guest),
        isTrue,
      );
      final world = _restore(
        setup,
        ranks: {'stareyes': 10, 'spadaScudo': 11},
        guest: true,
      );
      final quote = world.weaponTemperOffer(world.coopFighters.single)!;

      void submit(
        LiteRun authority,
        int epoch,
        int input,
        String kind,
        String data,
      ) {
        final master = OculumLiteCoop(
          runId: 'stareyes-temper',
          localAccount: 'host',
          epoch: epoch,
          authority: authority,
          send: (_) async => true,
        );
        addTearDown(master.dispose);
        master.receive(
          {
            'runId': master.runId,
            'epoch': epoch,
            'kind': 'playInput',
            'stage': authority.stage,
            'arena': authority.inputArena,
            'input': input,
            'move': [0, 0],
            'aim': [14, 11],
            'restAction': {'kind': kind, 'item': data, 'id': input},
          },
          account: 'guest',
          sessionId: 'device-$epoch',
          verifiedMaster: false,
        );
      }

      submit(world, 7, 1, 'buy', 'tempra');
      expect(world.coopFighters.single.obser, 710);
      submit(world, 7, 2, 'weaponTemper', quote.stamp);
      final resumed = _restore(world)..suspendCoopControls();
      submit(resumed, 8, 1, 'weaponTemper', quote.stamp);
      final survivor = resumed.coopFighters.single;
      expect(survivor.obser, 710 - quote.price);
      expect(survivor.ascensionDust, 5 - quote.dust);
      expect(resumed.ascensionDust, 23);
      expect(resumed.effectiveForgeRank(LiteWeapon.stareyes, survivor), 11);
      expect(resumed.effectiveForgeRank(LiteWeapon.spadaScudo, survivor), 12);
      expect(resumed.effectiveForgeRank(LiteWeapon.stareyes), 0);
    },
  );
}
