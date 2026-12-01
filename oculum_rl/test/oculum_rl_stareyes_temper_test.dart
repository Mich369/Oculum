import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

final _base = LiteRestItem.tempra.basePrice;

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
      ..obser = 2000;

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

  test(
    'one joint charge upgrades only the active pair, then one at base price',
    () {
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
      expect(pair.price, ((_base + 55) * 1.35).ceil());
      expect(world.buyWeaponTemper(pair.stamp), isTrue);
      expect(world.obser, initial - pair.price);
      expect(world.effectiveForgeRank(LiteWeapon.stareyes), 12);
      expect(world.effectiveForgeRank(LiteWeapon.spadaScudo), 11);
      expect(world.effectiveForgeRank(LiteWeapon.arco), 8);

      final single = world.weaponTemperOffer()!;
      expect(single.joint, isFalse);
      expect(single.upgrades.single.weapon, LiteWeapon.spadaScudo);
      expect(single.price, _base + 55);
      expect(world.buyWeaponTemper(pair.stamp), isFalse);
      expect(world.buyWeaponTemper(single.stamp), isTrue);
      expect(world.obser, initial - pair.price - single.price);
      expect(world.effectiveForgeRank(LiteWeapon.spadaScudo), 12);
      expect(world.weaponTemperOffer(), isNull);
      expect(world.buyRestItem(LiteRestItem.tempra), isFalse);
    },
  );

  test(
    'a capped secondary costs one normal purchase and checks the balance',
    () {
      final setup = _forge();
      setup.ownedWeapons.add(LiteWeapon.spadaScudo);
      expect(
        setup.fuseWeapons(LiteWeapon.stareyes, LiteWeapon.spadaScudo),
        isTrue,
      );
      final world = _restore(setup, ranks: {'stareyes': 11, 'spadaScudo': 12});
      final offer = world.weaponTemperOffer()!;
      expect(offer.price, _base + 55);
      expect(offer.upgrades.single.weapon, LiteWeapon.stareyes);
      world.obser = offer.price - 1;
      expect(world.buyWeaponTemper(offer.stamp), isFalse);
      expect(world.effectiveForgeRank(LiteWeapon.stareyes), 11);
      world.obser = offer.price;
      expect(world.buyWeaponTemper(offer.stamp), isTrue);
      expect(world.obser, 0);
      expect(world.weaponTemperOffer(), isNull);
    },
  );

  test(
    'an unrelated fusion and an inactive Stareyes keep ordinary tempering',
    () {
      final world = _forge();
      world.ownedWeapons.addAll([LiteWeapon.spadaScudo, LiteWeapon.arco]);
      expect(world.fuseWeapons(LiteWeapon.spadaScudo, LiteWeapon.arco), isTrue);
      final ordinary = world.weaponTemperOffer()!;
      expect(ordinary.members.single.weapon, LiteWeapon.spadaScudo);
      expect(ordinary.price, _base);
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
      final guest = setup.coopFighters.single..obser = 800;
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
      expect(resumed.effectiveForgeRank(LiteWeapon.stareyes, survivor), 11);
      expect(resumed.effectiveForgeRank(LiteWeapon.spadaScudo, survivor), 12);
      expect(resumed.effectiveForgeRank(LiteWeapon.stareyes), 0);
    },
  );
}
