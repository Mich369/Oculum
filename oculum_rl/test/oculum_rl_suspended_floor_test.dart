import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

Iterable<(LiteMapSector, double, double, double, double, bool)> _geometry(
  List<LiteFloorPlatform> platforms,
) => platforms.map(
  (p) => (p.sector, p.left, p.top, p.right, p.bottom, p.bridge),
);

LiteRun _run(int seed, {bool suspended = true, int players = 1}) => LiteRun(
  seed: seed,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.arco,
  biome: LiteBiome.startingZone(seed),
  explorationRoutes: true,
  suspendedRoutes: suspended,
  playerCount: players,
)..shield = 100000;

void _walk(LiteRun run, Iterable<Point<double>> waypoints) {
  for (final target in waypoints) {
    for (
      var tick = 0;
      tick < 500 && run.position.distanceTo(target) > .12;
      tick++
    ) {
      run.step(.02, move: target - run.position, walk: true);
    }
    expect(
      run.position.distanceTo(target),
      lessThanOrEqualTo(.12),
      reason: 'Ponte fra la posizione ${run.position} e $target',
    );
  }
}

void _wait(LiteRun run, double seconds) {
  for (var frames = 0; frames < (seconds * 60).ceil(); frames++) {
    run.step(1 / 60);
  }
}

List<Point<double>> _exitWaypoints(bool northern, Point<double> finish) {
  final latitude = northern ? 18.18 : 35.82;
  return [
    const Point(64.85, 27),
    Point(64.85, latitude),
    Point(74.4, latitude),
    const Point(74.4, 27),
    finish,
  ];
}

void main() {
  for (final seed in [251, 72241, 41119, 60803]) {
    test(
      'seed $seed: atrio sicuro, anello a piedi e portale raggiungibile',
      () {
        final run = _run(seed);
        expect(run.usesSuspendedFloor, isTrue);
        expect(run.width, 132);
        expect(run.height, 54);
        expect(run.inExplorationAtrium(run.position), isTrue);
        expect(run.floorSectorAt(const Point(8, 17)), isNull);
        expect(run.explorationLandmarks, hasLength(9));
        // Bypass the Eye's entrance at (20.2, 27) when passing the desert wing.
        _walk(run, const [
          Point(31.25, 21.9),
          Point(22, 21.9),
          Point(22, 32),
          Point(31.25, 32),
          Point(31.25, 27),
        ]);
        expect(run.inExplorationAtrium(run.position), isTrue);
        expect(run.hasMapped(LiteMapSector.fianco), isTrue);
        expect(run.hasMapped(LiteMapSector.retro), isTrue);
        _walk(run, [
          const Point(31.25, 21.9),
          const Point(38, 21.9),
          const Point(38, 21.48),
          const Point(42.1, 21.48),
          const Point(44.5, 27),
          ..._exitWaypoints(seed.isOdd, run.portalPosition),
        ]);
        expect(run.advance(), isFalse);
        expect(run.floorSectorAt(run.position), LiteMapSector.varco);
      },
    );
  }

  test('i seed variano i sentieri e collocano i banchi fuori dall’atrio', () {
    final layouts = <String>{};
    final merchants = <LiteRestStation>{};
    for (var seed = 180; seed < 216; seed++) {
      final run = _run(seed);
      merchants.add(run.explorationMerchant);
      final platforms = run.suspendedPlatforms;
      layouts.add(platforms.map((tile) => (tile.left, tile.top)).join(';'));
      expect(run.restStationNearby(), isNull);
      for (final station in run.restStations) {
        final location = run.restStationPoint(station);
        expect(run.inExplorationAtrium(location), isFalse);
        expect(location.distanceTo(run.position), greaterThan(9));
        expect(run.floorSectorAt(location), isNotNull);
      }
      expect(run.suspendedPlatforms, same(platforms));
      final reloaded = LiteRun.fromJson(run.toJson());
      expect(_geometry(reloaded.suspendedPlatforms), _geometry(platforms));
      expect(
        reloaded.restStationPoint(LiteRestStation.art),
        run.restStationPoint(LiteRestStation.art),
      );
    }
    expect(layouts.length, greaterThanOrEqualTo(6));
    expect(
      merchants,
      containsAll([
        LiteRestStation.forge,
        LiteRestStation.tavern,
        LiteRestStation.merchant,
        LiteRestStation.seer,
      ]),
    );
  });

  test('ogni area ha una deviazione distinta con uno dei due bauli', () {
    final sites = <Point<double>>{};
    final titles = <String>{};
    for (final biome in LiteBiome.values) {
      final run = LiteRun(
        seed: 251,
        biome: biome,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        explorationRoutes: true,
        suspendedRoutes: true,
      );
      final first = run.suspendedChestSites.first;
      expect(run.suspendedChestSites, hasLength(2));
      expect(
        run.floorSectorAt(first),
        LiteMapSector.deviazione,
        reason: biome.name,
      );
      sites.add(first);
      titles.add(
        run.floorRooms
            .singleWhere((room) => room.sector == LiteMapSector.deviazione)
            .label,
      );
    }
    expect(sites, hasLength(LiteBiome.values.length));
    expect(titles, hasLength(LiteBiome.values.length));
  });

  test('il percorso centrale del varco funziona con due scatti', () {
    final run = _run(251)
      ..enemies.clear()
      ..stageClear = true
      ..position = const Point(65.35, 27);
    expect(run.floorSectorAt(const Point<double>(66.8, 27)), isNull);
    expect(run.dash(const Point<double>(79, 27)), isTrue);
    _wait(run, 1.2);
    expect(run.position.x, inInclusiveRange(68, 69));
    _walk(run, const [Point(70.1, 27)]);
    expect(run.dash(const Point<double>(79, 27)), isTrue);
    _wait(run, 1.2);
    expect(run.position.x, inInclusiveRange(73.1, 74));
    _walk(run, [run.portalPosition]);
    expect(run.hasPortalNearby, isTrue);
  });

  test(
    'la barriera ferma il passaggio, si rompe con l’arco e resta aperta',
    () {
      var run = _run(251)
        ..enemies.clear()
        ..stageClear = true;
      final barrier = run.obstacles.singleWhere((wall) => wall.atriumBarrier);
      run.position = const Point(35.2, 27);
      for (var frame = 0; frame < 35; frame++) {
        run.step(.02, move: const Point(1, 0));
      }
      expect(run.position.x, lessThan(barrier.left));
      for (var i = 0; i < 4 && run.obstacles.contains(barrier); i++) {
        expect(run.attack(barrier.center), isTrue);
        _wait(run, 1.0);
      }
      expect(run.obstacles.contains(barrier), isFalse);
      run = LiteRun.fromJson(run.toJson());
      expect(run.obstacles.any((wall) => wall.atriumBarrier), isFalse);
      _walk(run, const [Point(40, 27)]);
      expect(run.inExplorationAtrium(run.position), isFalse);
    },
  );

  test('Postea: il campione aspetta in fondo anche dopo la barriera', () {
    var run = LiteRun(
      seed: 25,
      biome: LiteBiome.postea,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      explorationRoutes: true,
      suspendedRoutes: true,
      playerCount: 2,
    )..shield = 100000;
    run.addCoopFighter('ospite', 'Ospite', LiteHero.evasore, LiteWeapon.arco);
    expect(run.encounter, LiteEncounter.elite);
    expect(run.enemies.every((enemy) => enemy.position.x > 51), isTrue);
    run.enemies.clear();
    _wait(run, 1 / 60);
    final championId = run.enemies
        .singleWhere((unit) => unit.chamberSeat != null)
        .id;
    LiteEnemy champion() =>
        run.enemies.singleWhere((unit) => unit.id == championId);
    final spawn = champion().position;
    expect(spawn.distanceTo(run.position), greaterThan(25));
    expect(spawn, run.chamberCenter);
    expect(run.floorSectorAt(spawn), LiteMapSector.uscita);
    run.position = const Point(42, 27);
    _wait(run, 4);
    expect(champion().position, spawn);
    expect(champion().chamberWait, 3.3);

    run = LiteRun.fromJson(run.toJson());
    expect(champion().position, spawn);
    final guest = run.coopFighters.single..position = const Point(53, 27);
    run.setCoopControls(
      'ospite',
      const Point(0, 0),
      spawn,
      attack: false,
      dodge: false,
    );
    _wait(run, .4);
    expect(champion().chamberWait, lessThan(3.3));
    expect(run.toJson()['reachedChamber'], isTrue);
    expect(guest.hp, greaterThan(0));

    run = LiteRun.fromJson(run.toJson());
    final previous = champion().chamberWait;
    _wait(run, .25);
    expect(champion().chamberWait, lessThan(previous));
  });

  test('dalla galleria e dal ponte il difensore resta protetto', () {
    final run = LiteRun(
      seed: 72241,
      biome: LiteBiome.postea,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      explorationRoutes: true,
      suspendedRoutes: true,
    )..shield = 100000;
    run.enemies.clear();
    _wait(run, 1 / 60);
    final defender = run.enemies.single;
    final life = defender.hp;
    final start = defender.position;

    final gallery = run.suspendedPlatforms.singleWhere(
      (pad) => pad.sector == LiteMapSector.galleria && !pad.bridge,
    );
    run.position = Point(55, (gallery.top + gallery.bottom) / 2);
    _wait(run, 1);
    expect(run.toJson()['reachedChamber'], isNull);
    expect(defender.position, start);

    run.obstacles.clear();
    run.position = const Point(51.8, 27);
    expect(run.attack(defender.position), isTrue);
    LiteCombatImpact? denial;
    for (var frame = 0; frame < 120 && denial == null; frame++) {
      run.step(1 / 120);
      denial = run.combatImpacts.where((hit) => hit.intangible).firstOrNull;
    }
    expect(denial?.subjectId, defender.id);
    expect(denial?.intangibility, LiteEnemyIntangibility.closedChamber);
    _wait(run, 1);
    expect(defender.hp, life);
    expect(run.toJson()['reachedChamber'], isNull);

    run.position = const Point(54, 27);
    _wait(run, .05);
    expect(run.toJson()['reachedChamber'], isTrue);
    expect(run.attack(defender.position), isTrue);
    _wait(run, .7);
    expect(defender.hp, lessThan(life));
  });

  test(
    'le arene delle aree tengono il difensore oltre il percorso centrale',
    () {
      for (final biome in LiteBiome.values) {
        for (final seed in [25, 251, 60803, 72241]) {
          final run = LiteRun(
            seed: seed,
            biome: biome,
            hero: LiteHero.evasore,
            weapon: LiteWeapon.arco,
            explorationRoutes: true,
            suspendedRoutes: true,
          );
          run.enemies.clear();
          _wait(run, 1 / 60);
          final boss = run.enemies.singleWhere(
            (unit) => unit.chamberSeat != null,
          );
          expect(boss.position.distanceTo(run.position), greaterThan(25));
          expect(run.floorSectorAt(boss.position), LiteMapSector.uscita);
        }
      }
    },
  );

  test('le gallerie laterali offrono una via a piedi su entrambi i lati', () {
    final sides = <bool>{};
    for (final seed in [251, 72242]) {
      final run = _run(seed)..enemies.clear();
      run.position = const Point(46.5, 27);
      final gallery = run.floorRooms.singleWhere(
        (room) => room.sector == LiteMapSector.galleria,
      );
      final north = gallery.center.y < 27;
      sides.add(north);
      final corridorY = north ? 18.7 : 35.3;
      _walk(run, [
        Point(46.5, corridorY),
        Point(55.2, corridorY),
        Point(55.2, north ? 22.5 : 31.5),
        const Point(55.2, 27),
      ]);
      expect(run.hasMapped(LiteMapSector.galleria), isTrue);
      expect(run.floorSectorAt(run.position), LiteMapSector.uscita);
    }
    expect(sides, {false, true});
  });

  test(
    'il Fabbro del Campo si raggiunge a piedi oltre la seconda passerella',
    () {
      final run = _run(251);
      final forge = run.restStationPoint(LiteRestStation.forge);
      expect(forge.distanceTo(run.position), greaterThan(25));
      final path = <Point<double>>[
        const Point(31.25, 27),
        const Point(31.25, 21.9),
        const Point(17.8, 21.9),
        const Point(17.8, 26.14),
        const Point(11.65, 26.14),
        const Point(11.65, 29.4),
        forge,
      ];
      final health = run.hp;
      _walk(run, path);
      expect(run.hp, health);
      expect(run.restStationNearby(), LiteRestStation.forge);
      expect(run.canUseRestStation(LiteRestStation.forge), isTrue);
      expect(run.canUseRestStation(LiteRestStation.art), isFalse);

      final frame = run.toJson();
      final restored = LiteRun.fromJson(frame);
      expect(restored.restStationPoint(LiteRestStation.forge), forge);
      expect(restored.canUseRestStation(LiteRestStation.forge), isTrue);
      _walk(restored, path.reversed);
      expect(restored.inExplorationAtrium(restored.position), isTrue);

      final legacy = LiteRun.fromJson(
        {...frame}..remove('explorationMerchantSite'),
      );
      expect(legacy.restStationPoint(LiteRestStation.forge).x, greaterThan(17));
      final badSite = LiteRun.fromJson({
        ...frame,
        'explorationMerchantSite': [
          run.inputArena,
          [-2, -2],
        ],
      });
      expect(
        badSite.restStationPoint(LiteRestStation.forge),
        legacy.restStationPoint(LiteRestStation.forge),
      );
    },
  );

  test(
    'il piano di un boss inizia lontano dallo scontro e resta tale al reload',
    () {
      final source = _run(251);
      var run = LiteRun.fromJson({
        ...source.toJson(),
        'stage': 2,
        'stageClear': true,
      });
      run.position = run.portalPosition;
      expect(run.advance(), isTrue);
      expect(run.encounter, LiteEncounter.boss);
      expect(run.usesSuspendedFloor, isTrue);
      final arrival = run.position;
      final enemyPositions = run.enemies
          .map((enemy) => enemy.position)
          .toList();
      expect(run.inExplorationAtrium(arrival), isTrue);
      expect(run.chamberCenter.distanceTo(arrival), greaterThan(60));
      _wait(run, 2);
      expect(run.enemies.map((enemy) => enemy.position), enemyPositions);
      expect(run.projectiles, isEmpty);

      run = LiteRun.fromJson(run.toJson());
      expect(run.position, arrival);
      expect(run.enemies.map((enemy) => enemy.position), enemyPositions);
      _walk(run, const [
        Point(31.25, 21.9),
        Point(38, 21.9),
        Point(38, 21.48),
        Point(42.1, 21.48),
      ]);
      expect(run.hasMapped(LiteMapSector.galleria), isTrue);
      expect(run.hasMapped(LiteMapSector.uscita), isFalse);
      expect(run.advance(), isFalse);
      run.enemies.clear();
      _wait(run, .05);
      expect(
        run.enemies.map((enemy) => enemy.kind),
        contains(LiteEnemyKind.luce),
      );
      final mirrorPosition = run.enemies.first.position;
      expect(mirrorPosition.distanceTo(arrival), greaterThan(60));
      expect(run.floorSectorAt(mirrorPosition), LiteMapSector.uscita);
    },
  );

  test('la Boss Rush è sul ramo dell’arena, dopo aver ripulito il piano', () {
    final source = _run(13);
    final run = LiteRun.fromJson({
      ...source.toJson(),
      'stage': 12,
      'stageClear': true,
      'bossDefeats': [
        [LiteEnemyKind.luce.name, 3, 150.0, null, false],
      ],
    });
    run.position = run.portalPosition;
    expect(run.advance(), isTrue);
    expect(run.stage, 13);
    final safeArrival = run.position;
    run.stageClear = true;
    run.enemies.clear();
    expect(run.hasBossRushGate, isTrue);
    expect(run.canEnterBossRush, isFalse);
    expect(run.bossRushGate.distanceTo(safeArrival), greaterThan(14));
    _walk(run, [
      const Point(31.25, 21.9),
      const Point(38, 21.9),
      const Point(38, 21.48),
      const Point(42.1, 21.48),
      const Point(42.1, 25.3),
      const Point(46.8, 28.7),
      const Point(46.8, 27),
      ..._exitWaypoints(false, run.bossRushGate),
    ]);
    expect(run.canEnterBossRush, isTrue);
    expect(run.enterBossRush(), isTrue);
    expect(run.coopPortalOpen, isFalse);
  });

  test('partenza protetta e difensori lontani negli Atti II e III', () {
    final source = _run(251);
    final second = LiteRun.fromJson({
      ...source.toJson(),
      'stage': LiteRun.secondActEntranceFloor,
      'restHub': true,
      'stageClear': true,
    });
    second.position = second.portalPosition;
    expect(second.enterSecondAct(LiteRealm.postea), isTrue);
    expect(second.inActTwo, isTrue);

    final third =
        LiteRun.fromJson({...source.toJson(), 'stage': LiteRun.finalStage})
          ..victorious = true
          ..achievements.add('campagna-completata');
    expect(third.enterThirdAct(), isTrue);
    expect(third.inThirdAct, isTrue);

    for (final run in [second, third]) {
      expect(run.usesSuspendedFloor, isTrue);
      expect(run.inExplorationAtrium(run.position), isTrue);
      expect(run.restStationNearby(), isNull);
      expect(run.chamberCenter.distanceTo(run.position), greaterThan(22));
      final positions = run.enemies.map((enemy) => enemy.position).toList();
      expect(
        positions.every((at) => at.x > 46),
        isTrue,
        reason: [run.inputArena, positions].toString(),
      );
      final recovered = LiteRun.fromJson(run.toJson());
      _wait(recovered, 1.5);
      expect(recovered.enemies.map((enemy) => enemy.position), positions);
      expect(recovered.projectiles, isEmpty);
    }
  });

  for (final seed in [251, 72242]) {
    test(
      'seed $seed: due vuoti, scatti in entrambe le direzioni e premio una volta',
      () {
        var run = _run(seed);
        final [first, second] = run.suspendedCrossings;
        final entrance = run.inputArena;
        final veryStart = run.position;
        final initialBalance = run.obser;
        expect(run.floorSectorAt((first.$1 + first.$2) * .5), isNull);
        expect(run.floorSectorAt((second.$1 + second.$2) * .5), isNull);
        _walk(run, [first.$1]);
        for (var i = 0; i < 120; i++) {
          run.step(1 / 120, move: first.$2 - run.position);
        }
        expect(run.position.distanceTo(first.$2), greaterThan(1.3));
        _walk(run, [first.$1]);
        // An idle touch player can use the rune without specifying direction.
        _wait(run, .04);
        expect(run.dash(run.position), isTrue);
        _wait(run, .12);
        run = LiteRun.fromJson(run.toJson(includeEffects: true));
        expect(run.suspendedCrossings, [first, second]);
        _wait(run, 1.2);
        expect(run.position, first.$2);
        _walk(run, [second.$1]);
        expect(run.dash(second.$2), isTrue);
        _wait(run, 1.2);
        expect(run.position, second.$2);
        expect(run.obser, initialBalance + 9);
        expect(run.hasMapped(LiteMapSector.parkour), isTrue);
        run.markMapPoint(second.$2);
        expect(run.mapWaypoint, second.$2);
        run.markMapPoint((second.$1 + second.$2) * .5);
        expect(run.mapWaypoint, second.$2);
        expect(run.dash(second.$1), isTrue);
        _wait(run, 1.2);
        _walk(run, [first.$2]);
        expect(run.dash(first.$1), isTrue);
        _wait(run, 1.2);
        _walk(run, [veryStart]);
        expect(run.inputArena, entrance);
        expect(run.obser, initialBalance + 9);
      },
    );
  }

  test('un bordo senza rune trova la prima isola e lo scatto sopravvive al checkpoint', () {
    var run = _run(251);
    const from = Point<double>(29.6, 38.2);
    const destination = Point<double>(29.6, 49.2);
    run.position = from;
    expect(run.nearDashPad(), isFalse);
    final worldBefore = run.inputArena;
    final obser = run.obser;
    expect(run.dash(destination), isTrue);
    _wait(run, .17);
    expect(run.floorSectorAt(run.position), isNull);
    run = LiteRun.fromJson(run.toJson(includeEffects: true));
    _wait(run, .48);
    expect(run.position.x, closeTo(from.x, .05));
    expect(run.position.y, inInclusiveRange(41.25, 41.6));
    expect(run.floorSectorAt(run.position), LiteMapSector.parkour);
    expect(run.inputArena, worldBefore);
    expect(run.obser, obser);
  });

  test(
    'anche il fianco dell’arena permette di saltare al varco entro la portata',
    () {
      final run = _run(251)..position = const Point(48.32, 24);
      expect(run.nearDashPad(), isFalse);
      expect(run.dash(const Point(60, 24)), isTrue);
      expect(run.toJson()['padDashes'], isList);
      _wait(run, .5);
      expect(run.position.x, closeTo(53.02, .005));
      expect(run.floorSectorAt(run.position), LiteMapSector.uscita);
      expect(run.inputArena, '0');
    },
  );

  test('un ponte o il vuoto senza sbocco non attivano lo scatto sospeso', () {
    final bridge = _run(251)..position = const Point(14, 27);
    expect(bridge.dash(const Point(21, 27)), isTrue);
    expect(bridge.toJson()['padDashes'], isNull);
    _wait(bridge, .45);
    expect(bridge.position.x, greaterThan(15.2));
    final alone = _run(251)..position = const Point(30, 51.9);
    expect(alone.dash(const Point(30, 60)), isTrue);
    expect(alone.toJson()['padDashes'], isNull);
    _wait(alone, .5);
    expect(alone.floorSectorAt(alone.position), LiteMapSector.parkour);
    expect(alone.position.y, lessThan(52.8));
  });

  test('lo scatto rispetta la direzione e si ferma davanti a un muro in atterraggio', () {
    final backwards = _run(251)..position = const Point(31.25, 37.8);
    expect(backwards.dash(const Point(31.25, 33)), isTrue);
    expect(backwards.toJson()['padDashes'], isNull);
    _wait(backwards, .52);
    expect(backwards.position.y, lessThan(37.8));
    final walled = _run(251)..position = const Point(29.6, 38.2);
    walled.obstacles.add(LiteObstacle(29, 40.81, 2, .68));
    expect(walled.dash(const Point(29.6, 43)), isTrue);
    expect(walled.toJson()['padDashes'], isNull);
    _wait(walled, .52);
    expect(walled.position.y, lessThan(39));
  });

  test('l’ospite riprende anche uno scatto libero da un bordo', () {
    var run = _run(251, players: 2);
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.ashley, LiteWeapon.guanti),
      isTrue,
    );
    final guest = run.coopFighter('guest')!..position = const Point(29.6, 38.2);
    expect(
      run.setCoopControls(
        'guest',
        const Point(0, 1),
        const Point(29.6, 32),
        attack: false,
        dash: true,
      ),
      isTrue,
    );
    _wait(run, .17);
    expect(run.floorSectorAt(guest.position), isNull);
    run = LiteRun.fromJson(run.toJson(includeEffects: true));
    _wait(run, .51);
    final grounded = run.coopFighter('guest')!.position;
    expect(grounded.y, inInclusiveRange(41.25, 44.43));
    expect(run.floorSectorAt(grounded), LiteMapSector.parkour);
    expect(run.toJson()['padDashes'], isNull);
    expect(run.position, const Point(31.25, 27));
  });

  test('un checkpoint precedente conserva mappa e posizione fino al piano seguente', () {
    final old = _run(251, suspended: false);
    final snapshot = old.toJson()..remove('suspendedRoutes');
    final restored = LiteRun.fromJson(snapshot);
    expect(restored.suspendedRoutes, isTrue);
    expect(restored.usesSuspendedFloor, isFalse);
    expect(restored.position, old.position);
    expect(restored.portalPosition, old.portalPosition);
    restored.position = restored.portalPosition;
    restored.enemies.clear();
    restored.stageClear = true;
    expect(restored.advance(), isTrue);
    expect(restored.usesSuspendedFloor, isTrue);
    expect(restored.inExplorationAtrium(restored.position), isTrue);
  });

  test('l’ospite riprende uno scatto a metà con la geometria del Master', () {
    var run = _run(60803, players: 2);
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.ashley, LiteWeapon.guanti),
      isTrue,
    );
    final (start, finish) = run.suspendedCrossings.first;
    run.coopFighter('guest')!.position = start;
    expect(
      run.setCoopControls(
        'guest',
        const Point(0, 0),
        finish,
        attack: false,
        dash: true,
      ),
      isTrue,
    );
    _wait(run, .09);
    run = LiteRun.fromJson(run.toJson(includeEffects: true));
    _wait(run, .45);
    expect(run.coopFighter('guest')!.position, finish);
    expect(run.position, const Point(31.25, 27));
  });
}
