import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

import '../tool/verifica-ali-sospese.dart' as verification;

LiteRun _reload(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson())) as Map<String, dynamic>,
);

LiteRun _desertRun(int seed, {LiteHero hero = LiteHero.evasore}) => LiteRun(
  seed: seed,
  biome: LiteBiome.deserto,
  hero: hero,
  weapon: LiteWeapon.arco,
  explorationRoutes: true,
  suspendedRoutes: true,
  compassChambers: true,
  playerCount: 2,
);

void _enterEye(LiteRun run) {
  final site = run.desertEyePosition!;
  run.position = site + const Point(.95, 0);
  for (var frame = 0; frame < 12 && !run.inDesertEye; frame++) {
    run.step(1 / 120, move: site - run.position);
  }
  expect(run.inDesertEye, isTrue);
}

LiteRun _returnFromEye(LiteRun run, {required bool reload}) {
  if (reload) run = _reload(run);
  run.position = run.portalPosition;
  expect(run.advanceCoop(LiteBiome.deserto), isTrue);
  expect(run.inDesertEye, isFalse);
  return run;
}

void _join(LiteRun run) {
  expect(
    run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
    isTrue,
  );
}

LiteCoopFighter _placeGuest(LiteRun run, Point<double> at) {
  final guest = run.coopFighter('guest')!..position = at;
  expect(
    run.setCoopControls('guest', const Point(0, 0), at, attack: false),
    isTrue,
  );
  return guest;
}

void main() {
  for (final reload in [false, true]) {
    test('Occhio: baule già aperto e percorso segreto (riavvio: $reload)', () {
      var run = _desertRun(1042);
      _join(run);
      expect(run.hiddenTreasureRoute, LiteHiddenTreasureRoute.cripta);
      expect(run.hiddenTreasureCombat, isFalse);
      final cache = run.secretCachePosition;
      final guest = _placeGuest(run, cache);
      run.step(.015);
      expect(run.secretRoomRevealed, isTrue);
      expect(run.openFloorChest(guest), isTrue);
      final chest = run.floorChests.singleWhere(
        (chest) => chest.position == cache,
      );
      expect(chest.state, LiteFloorChestState.open);

      _enterEye(run);
      expect(run.hiddenTreasureRoute, isNull);
      final reward = run.coopFighter('guest')!.obser;
      run = _returnFromEye(run, reload: reload);

      final returned = _placeGuest(run, run.coopFighter('guest')!.position);
      expect(run.hiddenTreasureRoute, LiteHiddenTreasureRoute.cripta);
      expect(run.floorSectorAt(returned.position), LiteMapSector.tesoro);
      expect(
        run.floorChests.singleWhere((chest) => chest.position == cache).state,
        LiteFloorChestState.open,
      );
      expect(run.openFloorChest(returned), isFalse);
      expect(returned.obser, reward);
    });

    test('Occhio: la cripta conserva i suoi custodi (riavvio: $reload)', () {
      var run = _desertRun(1069);
      _join(run);
      expect(run.hiddenTreasureRoute, LiteHiddenTreasureRoute.cripta);
      expect(run.hiddenTreasureCombat, isTrue);
      run.enemies.clear();
      final guest = _placeGuest(run, run.secretCachePosition);
      run.step(.015);
      final guards = run.enemies.map((enemy) => enemy.id).toSet();
      expect(guards, hasLength(3));
      expect(run.hiddenTreasureGuarded, isTrue);
      expect(run.openFloorChest(guest), isFalse);

      _enterEye(run);
      run = _returnFromEye(run, reload: reload);

      final returned = _placeGuest(run, run.coopFighter('guest')!.position);
      expect(run.hiddenTreasureGuarded, isTrue);
      expect(run.openFloorChest(returned), isFalse);
      expect(run.enemies.map((enemy) => enemy.id).toSet(), guards);
      for (final enemy in run.enemies) {
        enemy.hp = 0;
      }
      run.step(.02);
      expect(run.hiddenTreasureGuarded, isFalse);
      expect(run.openFloorChest(returned), isTrue);
      expect(run.openFloorChest(returned), isFalse);
      expect(run.secretRelics(returned), hasLength(1));
    });

    test('Occhio: ripresa della Pignatta (riavvio: $reload)', () {
      var run = _desertRun(27);
      _join(run);
      final event = run.fieldEvent!;
      expect(event.kind, LiteFieldEventKind.waxPinata);
      final guest = _placeGuest(run, event.position);
      expect(run.useFieldEvent(guest), isTrue);
      run.projectiles.add(
        LiteProjectile(
          position: event.position,
          direction: const Point(1, 0),
          speed: 6,
          remaining: .2,
          damage: 1,
          ownerCanHeal: false,
          sourceCloneId: guest.id,
        ),
      );
      run.step(.04);
      expect(event.score, 2);

      _enterEye(run);
      expect(run.fieldEvent, isNull);
      final remaining = event.remaining;
      for (var frame = 0; frame < 20; frame++) {
        run.step(.05);
      }
      run = _returnFromEye(run, reload: reload);

      final restored = run.fieldEvent!;
      expect(restored.phase, LiteFieldEventPhase.active);
      expect(restored.score, 2);
      expect(restored.remaining, closeTo(remaining, 1e-8));
      final beforeReward = run.coopFighter('guest')!.obser;
      final hostBalance = run.obser;
      final returningGuest = run.coopFighter('guest')!;
      for (var frame = 0; frame < 145; frame++) {
        run.setCoopControls(
          'guest',
          const Point(0, 0),
          returningGuest.position,
          attack: false,
        );
        run.step(.05);
      }
      expect(restored.phase, LiteFieldEventPhase.won);
      expect(run.coopFighter('guest')!.obser, beforeReward + 11);
      expect(run.obser, hostBalance);
      run = _reload(run);
      run.step(.05);
      expect(run.coopFighter('guest')!.obser, beforeReward + 11);
    });

    test(
      'Occhio: non ricarica la schivata della Brigante (riavvio: $reload)',
      () {
        var run = _desertRun(41119, hero: LiteHero.brigantePet);
        final safe = run.position;
        final trap = run.suspendedTrapSites.first;
        final sector = run.floorSectorAt(trap)!;
        run.enemies.clear();
        run.position = trap;
        run.aim = const Point(1, 0);
        final health = run.hp;
        run.step(.01);
        expect(run.hp, health);
        expect(run.invulnerable, isTrue);
        expect(run.toJson()['briganteTrapRooms'], [
          [0, sector.name],
        ]);
        run.position = safe;
        for (var frame = 0; frame < 55; frame++) {
          run.step(.05);
        }
        expect(run.invulnerable, isFalse);

        _enterEye(run);
        run = _returnFromEye(run, reload: reload);

        expect(run.toJson()['briganteTrapRooms'], [
          [0, sector.name],
        ]);
        for (var frame = 0; frame < 55 && run.invulnerable; frame++) {
          run.step(.05);
        }
        expect(run.invulnerable, isFalse);
        final healthAfterEye = run.hp;
        run.position = trap;
        run.step(.01);
        expect(run.hp, lessThan(healthAfterEye));
      },
    );

    test(
      'Occhio: la Patalpa non fa sparire il banco di riserva (riavvio: $reload)',
      () {
        var run = _desertRun(12)
          ..stage = LiteRun.secondActEntranceFloor
          ..restHub = true
          ..stageClear = true
          ..shield = 100000;
        run.position = run.portalPosition;
        expect(run.enterSecondAct(LiteRealm.caramella), isTrue);
        run.stageClear = true;
        run.position = run.portalPosition;
        expect(run.advanceActTwo(), isTrue);
        final predator = run.enemies.singleWhere(
          (enemy) => enemy.kind == LiteEnemyKind.patalpa,
        );
        const station = LiteRestStation.tavern;
        final originalCounter = run.restStationPoint(station);
        run.enemies.retainWhere((enemy) => enemy == predator);
        run.fauna.clear();
        predator.position = originalCounter + const Point(.55, 0);
        run.position = run.portalPosition;
        for (
          var frame = 0;
          frame < 240 && !run.patalpaStationReplaced(station);
          frame++
        ) {
          run.step(.012);
        }
        expect(run.patalpaStationReplaced(station), isTrue);
        final reserve = run.restStationPoint(station);
        expect(reserve, const Point<double>(17, 27));
        expect(reserve, isNot(originalCounter));

        _enterEye(run);
        expect(run.desertEyeFortune, 13);
        if (reload) run = _reload(run);
        run.position = run.portalPosition;
        expect(run.advance(), isTrue);

        expect(run.actRoom, 2);
        expect(run.patalpaStationReplaced(station), isTrue);
        expect(run.restStationPoint(station), reserve);
        expect(run.enemies.single.kind, LiteEnemyKind.patalpa);
      },
    );

    test('Occhio: stesso banco dopo il ritorno (riavvio: $reload)', () {
      var run = _desertRun(13);
      _join(run);
      final station = run.explorationMerchant;
      final counter = run.restStationPoint(station);
      expect(station, LiteRestStation.merchant);
      expect(counter, const Point<double>(4.5, 29.4));
      final guest = _placeGuest(run, counter);
      guest.obser = 1000;
      expect(run.canUseRestStation(station, guest), isTrue);
      expect(run.buyRestItem(LiteRestItem.token, fighter: guest), isTrue);

      _enterEye(run);
      expect(run.explorationStations, isEmpty);
      run = _returnFromEye(run, reload: reload);

      final returned = _placeGuest(run, run.coopFighter('guest')!.position);
      expect(run.explorationMerchant, station);
      expect(run.restStationPoint(station), counter);
      expect(run.canUseRestStation(station, returned), isTrue);
      expect(returned.obser, 835);
      expect(returned.supply.token, isTrue);
      expect(run.buyRestItem(LiteRestItem.token, fighter: returned), isFalse);
    });
  }

  for (final reload in [false, true]) {
    test('Occhio: le ali restano visitate al ritorno (riavvio: $reload)', () {
      var run = LiteRun(
        seed: 41119,
        biome: LiteBiome.deserto,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        explorationRoutes: true,
        suspendedRoutes: true,
        compassChambers: true,
        playerCount: 2,
      )..shield = 100000;
      const guest = 'guest';
      expect(
        run.addCoopFighter(guest, 'Ospite', LiteHero.evasore, LiteWeapon.arco),
        isTrue,
      );
      Set<int> defenders() => run.enemies
          .where(run.isFloorWingEnemy)
          .map((enemy) => enemy.id)
          .toSet();
      final north = verification.endOf(run, LiteMapSector.alaAlta);
      final court = verification.endOf(run, LiteMapSector.corteEst);
      run.position = north;
      run.coopFighter(guest)!.position = court;
      expect(
        run.setCoopControls(guest, const Point(0, 0), court, attack: false),
        isTrue,
      );
      run.step(.015);
      final originalDefenders = defenders();
      final wingFrame = run.toJson()['floorWings'] as Map;
      expect((wingFrame['rooms'] as Map).values.toSet(), {0, 2});
      expect(wingFrame['species'], isNotEmpty);

      final site = run.desertEyePosition!;
      run.position = site + const Point(.95, 0);
      for (var frame = 0; frame < 12 && !run.inDesertEye; frame++) {
        run.step(1 / 120, move: site - run.position);
      }
      expect(run.inDesertEye, isTrue);
      if (reload) run = _reload(run);
      run.position = run.portalPosition;
      expect(run.advanceCoop(LiteBiome.deserto), isTrue);
      expect(run.inDesertEye, isFalse);
      expect(run.hasFloorWings, isTrue);
      expect(
        run.floorSectorAt(run.coopFighter(guest)!.position),
        LiteMapSector.corteEst,
      );
      expect(defenders(), originalDefenders);
      final restoredWingFrame = run.toJson()['floorWings'] as Map;
      expect(restoredWingFrame['visited'], wingFrame['visited']);
      expect(restoredWingFrame['rooms'], wingFrame['rooms']);
      expect(restoredWingFrame['species'], wingFrame['species']);

      run.position = north;
      run.step(.015);
      expect(defenders(), originalDefenders);

      final northDefenders = run.enemies
          .where((enemy) => (wingFrame['rooms'] as Map)['${enemy.id}'] == 0)
          .toList();
      final dust = run.ascensionDustOf();
      for (final (index, enemy) in northDefenders.indexed) {
        run.projectiles.add(
          LiteProjectile(
            position: enemy.position,
            direction: const Point(1, 0),
            speed: 6,
            remaining: .2,
            damage: 10000,
            ownerCanHeal: true,
          ),
        );
        run.step(.04);
        expect(
          run.ascensionDustOf(),
          dust + (index == northDefenders.length - 1 ? 1 : 0),
        );
      }
      final remaining = defenders();
      expect(remaining, isNotEmpty);
      run = _reload(run);
      run.step(.05);
      expect(run.ascensionDustOf(), dust + 1);
      expect(defenders(), remaining);
    });
  }

  for (final legacy in [false, true]) {
    test(
      'Occhio: rientro dell’ospite dopo uno scatto interrotto (legacy: $legacy)',
      () {
        var run = LiteRun(
          seed: 41119,
          biome: LiteBiome.deserto,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          explorationRoutes: true,
          suspendedRoutes: true,
          compassChambers: true,
          playerCount: 2,
        );
        const account = 'guest';
        expect(
          run.addCoopFighter(
            account,
            'Ospite',
            LiteHero.evasore,
            LiteWeapon.arco,
          ),
          isTrue,
        );
        final entry = run.position;
        final (launch, landing) = run.suspendedCrossings.last;
        void startDash() {
          run.coopFighter(account)!.position = launch;
          expect(
            run.setCoopControls(
              account,
              landing - launch,
              landing,
              attack: false,
              dash: true,
            ),
            isTrue,
          );
          run.setCoopControls(
            account,
            const Point(0, 0),
            landing,
            attack: false,
          );
        }

        startDash();
        for (var frame = 0; frame < 17; frame++) {
          run.step(1 / 120);
        }
        final airborne = run.coopFighter(account)!.position;
        expect(run.floorSectorAt(airborne), isNull);
        final site = run.desertEyePosition!;
        run.position = site + const Point(.95, 0);
        for (var frame = 0; frame < 12 && !run.inDesertEye; frame++) {
          run.step(1 / 120, move: site - run.position);
        }
        expect(run.inDesertEye, isTrue);
        final reward = run.obser;
        final saved = run.toJson();
        if (legacy) {
          final origin = (saved['desertEye'] as Map)['origin'] as Map;
          final guests = origin['allies'] as Map;
          guests['${run.coopFighter(account)!.id}'] = [airborne.x, airborne.y];
        }
        run = LiteRun.fromJson(
          jsonDecode(jsonEncode(saved)) as Map<String, dynamic>,
        );
        run.position = run.portalPosition;
        expect(run.advanceCoop(LiteBiome.deserto), isTrue);
        expect(run.stage, 0);
        expect(run.coopFighter(account)!.position, legacy ? entry : launch);
        expect(run.obser, reward);
        expect(run.toJson()['padDashes'], isNull);

        if (!legacy) {
          for (var frame = 0; frame < 144; frame++) {
            run.step(1 / 120);
          }
          startDash();
          for (var frame = 0; frame < 50; frame++) {
            run.step(1 / 120);
          }
          expect(run.coopFighter(account)!.position, landing);
          expect(_reload(run).obser, reward + 9);
        }
      },
    );
  }
}
