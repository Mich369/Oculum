import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _enter(int seed, {int players = 1}) {
  final base = LiteRun(
    seed: seed,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    difficulty: LiteDifficulty.difficile,
    playerCount: players,
  );
  final run = LiteRun.fromJson(
    base.toJson()
      ..['stage'] = LiteRun.finalStage
      ..['thirdRoom'] = LiteThirdAct.rooms.length
      ..['thirdRoute'] = 2
      ..['stageClear'] = true
      ..['victorious'] = true
      ..['achievements'] = ['campagna-completata', 'atto-iii-completato'],
  );
  if (players > 1) {
    expect(
      run.addCoopFighter('ospite', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
  }
  expect(run.enterSecretAct(), isTrue);
  return run;
}

LiteRun _reload(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

bool _supported(LiteRun run, Point<double> at, double radius) =>
    Iterable.generate(8, (index) => index * pi / 4).every(
      (angle) =>
          run.floorSectorAt(at + Point(cos(angle), sin(angle)) * radius) !=
          null,
    ) &&
    run.floorSectorAt(at) != null;

void _clearWave(LiteRun run) {
  for (final enemy in run.enemies) {
    enemy.hp = 0;
  }
  run.step(.065);
}

void _next(LiteRun run) {
  while (!run.stageClear) {
    _clearWave(run);
  }
  run.position = run.portalPosition;
  expect(run.advance(), isTrue);
}

void _walk(LiteRun run, Point<double> target) {
  for (var i = 0; i < 800 && run.position.distanceTo(target) > .08; i++) {
    run.step(.023, move: target - run.position, walk: true);
  }
  expect(run.position.distanceTo(target), lessThanOrEqualTo(.08));
}

const _secretApproach = [Point<double>(5.2, 54), Point<double>(5.2, 30)];

void main() {
  test('33 piani, 4 seed: piazzole integre in ogni ondata e al ripristino', () {
    for (final seed in [251, 252, 72241, 41119]) {
      final run = _enter(seed, players: 2);
      for (var depth = 1; depth <= LiteSecretAct.stageCount; depth++) {
        expect(run.secretDepth, depth);
        final detail = 'seed $seed, piano $depth';
        expect(run.position, run.secretFloorArrival);
        expect(_supported(run, run.position, .42), isTrue, reason: detail);
        for (final fighter in run.coopFighters) {
          expect(
            _supported(run, fighter.position, .42),
            isTrue,
            reason: detail,
          );
        }
        expect(run.suspendedChestSites, hasLength(2));
        expect(run.suspendedTrapSites, hasLength(3));
        expect(
          _supported(run, run.portalPosition, .42),
          isTrue,
          reason: detail,
        );
        for (final site in run.suspendedChestSites) {
          expect(_supported(run, site, .60), isTrue, reason: detail);
        }
        for (final site in run.suspendedTrapSites) {
          expect(_supported(run, site, .67), isTrue, reason: detail);
        }
        while (!run.stageClear) {
          for (final enemy in run.enemies.where((enemy) => enemy.hp > 0)) {
            expect(
              _supported(run, enemy.position, enemy.radius),
              isTrue,
              reason:
                  '$detail · ${run.secretEnemyName(enemy)} ${enemy.position}',
            );
          }
          _clearWave(run);
        }
        final restored = _reload(run);
        expect(restored.suspendedChestSites, run.suspendedChestSites);
        expect(restored.suspendedTrapSites, run.suspendedTrapSites);
        for (final station in run.restStations) {
          final site = run.restStationPoint(station);
          expect(_supported(run, site, 1.1), isTrue, reason: detail);
          expect(restored.restStationPoint(station), site, reason: detail);
          final host = run.position;
          final guest = run.coopFighters.single;
          final lastGuest = guest.position;
          run.position = guest.position = site + const Point(.75, 0);
          expect(run.setCoopControls(guest.account, const Point(0, 0), site,
              attack: false), isTrue, reason: detail);
          expect(run.restStationNearby(), station, reason: detail);
          expect(run.restStationNearby(guest), station, reason: detail);
          run.position = host;
          guest.position = lastGuest;
        }
        if (depth == LiteSecretAct.stageCount) break;
        run.position = run.portalPosition;
        expect(run.advance(), isTrue, reason: detail);
      }
    }
  });

  test(
    'Galleria della resina fredda: attraversamento a piedi e mappa reale',
    () {
      final run = _enter(251);
      _next(run);
      expect(run.secretFloor!.label, 'Galleria della resina fredda');
      expect(run.restStations, isEmpty);
      expect(run.explorationLandmarks.map((landmark) => landmark.site), [
        LiteFloorSite.atrio,
        LiteFloorSite.arena,
      ]);
      while (!run.stageClear) {
        _clearWave(run);
      }
      for (final at in [
        ..._secretApproach,
        LiteSecretAct.arrival,
        const Point<double>(35, 27),
        const Point<double>(35, 22.5),
        const Point<double>(55, 22.5),
        const Point<double>(55, 27),
        run.portalPosition,
      ]) {
        _walk(run, at);
      }
      expect(run.hasPortalNearby, isTrue);
      expect(run.advance(), isTrue);
    },
  );

  test(
    'la Pittrice della Galleria è raggiungibile anche dopo il ripristino',
    () {
      final gallery = _enter(254);
      _next(gallery);
      expect(gallery.secretDepth, 2);
      while (!gallery.stageClear) {
        _clearWave(gallery);
      }
      gallery.obser = 200;
      final current = gallery.toJson();
      final previous = gallery.toJson();
      (previous['secret'] as Map).remove('placementVersion');

      for (final frame in [current, previous]) {
        final run = LiteRun.fromJson(frame);
        const station = LiteRestStation.art;
        const lesson = LiteRestItem.artPlasma;
        expect(run.restStations, [station]);
        expect(run.secretMarketOpen, isFalse);
        expect(run.restStationName(station), 'Pittrice di Art');
        final site = run.restStationPoint(station);
        expect(_supported(run, site, 1.1), isTrue);
        expect(
          run.explorationLandmarks
              .where((landmark) => landmark.site == LiteFloorSite.art)
              .single
              .position,
          site,
        );
        expect(run.buyRestItem(lesson), isFalse);

        for (final at in [
          ..._secretApproach,
          LiteSecretAct.arrival,
          const Point<double>(35, 27),
          const Point<double>(35, 22.5),
          const Point<double>(55, 22.5),
          const Point<double>(55, 27),
          Point<double>(site.x, 27),
          site - const Point<double>(.8, 0),
        ]) {
          _walk(run, at);
        }
        expect(run.restStationNearby(), station);
        final price = run.restPrice(lesson);
        expect(run.buyRestItem(lesson), isTrue);
        expect(run.obser, 200 - price);

        final restored = _reload(run);
        expect(restored.restStations, [station]);
        expect(restored.restStationPoint(station), site);
        expect(restored.restStationNearby(), station);
        expect(restored.activeArt(), LiteLearnedArt.plasma);
        expect(restored.obser, 200 - price);
      }
    },
  );

  test('Secret 6: R apre il banco raggiungibile più vicino', () {
    final run = _enter(2, players: 2);
    while (run.secretDepth < 6) {
      _next(run);
    }
    while (!run.stageClear) {
      _clearWave(run);
    }
    for (final at in const [
      ..._secretApproach,
      LiteSecretAct.arrival,
      Point<double>(35, 27),
      Point<double>(35, 22.5),
      Point<double>(55, 22.5),
      Point<double>(55, 27),
      Point<double>(63, 27),
      Point<double>(64, 22.1),
    ]) {
      _walk(run, at);
    }
    final remote = run.coopFighters.single;
    expect(
      run.setCoopControls(
        remote.account,
        const Point(0, 0),
        run.position,
        attack: false,
      ),
      isTrue,
    );
    expect(remote.connected, isTrue);
    remote.position = run.position;
    final legacy = run.toJson();
    (legacy['secret'] as Map).remove('placementVersion');

    for (final world in [run, _reload(run), LiteRun.fromJson(legacy)]) {
      final guest = world.coopFighters.single;
      expect(world.bountyHunterPosition, run.bountyHunterPosition);
      expect(_supported(world, world.bountyHunterPosition!, 1.05), isTrue);
      expect(world.restStationNearby(), LiteRestStation.forge);
      expect(world.restStationNearby(guest), LiteRestStation.forge);
      expect(world.canSpeakToBountyHunter(), isFalse);
      expect(world.canSpeakToBountyHunter(guest), isFalse);

      guest.position = const Point(64, 22.3);
      expect(world.restStationNearby(guest), LiteRestStation.forge);
      expect(world.canSpeakToBountyHunter(guest), isTrue);
    }
  });

  test('Galleria: scatto libero e checkpoint a mezz’aria in co-op', () {
    var run = _enter(252, players: 2);
    _next(run);
    while (!run.stageClear) {
      _clearWave(run);
    }
    expect(run.secretDepth, 2);
    expect(run.dashPads, isEmpty);
    final guest = run.coopFighters.single;
    const edge = Point<double>(36.4, 26.4);
    for (final at in const [..._secretApproach, LiteSecretAct.arrival, edge]) {
      for (var i = 0; i < 800 && guest.position.distanceTo(at) > .08; i++) {
        run.setCoopControls(
          guest.account,
          at - guest.position,
          at,
          attack: false,
          slow: true,
        );
        run.step(.023);
      }
      expect(guest.position.distanceTo(at), lessThanOrEqualTo(.08));
    }
    run.setCoopControls(guest.account, const Point(0, 0), edge, attack: false);
    for (final at in const [
      ..._secretApproach,
      LiteSecretAct.arrival,
      Point<double>(36.4, 27),
    ]) {
      _walk(run, at);
    }
    final hostObser = run.obser;
    final guestObser = guest.obser;
    final achievements = run.achievements.toSet();

    void tick(int frames) {
      for (var index = 0; index < frames; index++) {
        run.step(.016);
      }
    }

    void dashBoth(double x) {
      tick(1);
      expect(run.dash(Point(x, run.position.y)), isTrue);
      final guest = run.coopFighters.single;
      expect(
        run.setCoopControls(
          guest.account,
          const Point(0, 0),
          Point(x, guest.position.y),
          attack: false,
          dash: true,
        ),
        isTrue,
      );
    }

    dashBoth(42);
    tick(10);
    expect(run.floorSectorAt(run.position), isNull);
    expect(run.floorSectorAt(run.coopFighters.single.position), isNull);
    expect(run.toJson()['padDashes'], hasLength(2));
    run = _reload(run);
    expect(run.toJson()['padDashes'], hasLength(2));
    tick(15);
    expect(run.position.x, greaterThan(40.4));
    expect(run.coopFighters.single.position.x, greaterThan(40.4));
    expect(_supported(run, run.position, .42), isTrue);
    expect(_supported(run, run.coopFighters.single.position, .42), isTrue);

    tick(75);
    dashBoth(34);
    tick(10);
    expect(run.floorSectorAt(run.position), isNull);
    run = _reload(run);
    tick(15);
    expect(run.position.x, lessThan(36.6));
    expect(run.coopFighters.single.position.x, lessThan(36.6));
    expect(_supported(run, run.position, .42), isTrue);
    expect(_supported(run, run.coopFighters.single.position, .42), isTrue);
    expect(run.obser, hostObser);
    expect(run.coopFighters.single.obser, guestObser);
    expect(run.achievements, achievements);
  });

  test('Galleria: recupera un checkpoint risalvato con atterraggio perso', () {
    final run = _enter(251, players: 2);
    _next(run);
    final hostHp = run.hp;
    final guest = run.coopFighters.single;
    final guestHp = guest.hp;
    final wave = run.enemies.map((enemy) => enemy.id).toList();
    // Forma prodotta risalvando dopo il ripristino 0.9.74, che perdeva
    // padDashes e lasciava nel vuoto le coordinate dell'attore.
    final legacy = run.toJson()
      ..remove('padDashes')
      ..['position'] = [38.4, 27]
      ..['burstTime'] = .18;
    (legacy['fighters'] as List).single['position'] = [38.4, 26.4];
    (legacy['fighters'] as List).single['dashRemaining'] = .18;
    final recovered = LiteRun.fromJson(legacy);
    expect(recovered.secretDepth, 2);
    expect(recovered.enemies.map((enemy) => enemy.id), wave);
    expect(recovered.hp, hostHp);
    expect(recovered.coopFighters.single.hp, guestHp);
    expect(_supported(recovered, recovered.position, .42), isTrue);
    expect(
      _supported(recovered, recovered.coopFighters.single.position, .42),
      isTrue,
    );
    final repairedPosition = recovered.position;
    expect(_reload(recovered).position, repairedPosition);
    _walk(recovered, const Point(35, 27));
  });

  test('il ripristino 0.9.69 ricolloca nemico e premio nel vuoto', () {
    final run = _enter(252);
    _next(run);
    final enemy = run.enemies.first;
    final frame = run.toJson();
    (frame['secret'] as Map).remove('placementVersion');
    final savedEnemy = (frame['enemies'] as List).first as Map;
    const voidSite = Point<double>(29, 49);
    expect(run.floorSectorAt(voidSite), isNull);
    savedEnemy['position'] = [voidSite.x, voidSite.y];
    frame['loot'] = [
      <String, dynamic>{
        'position': [voidSite.x, voidSite.y],
        'kind': LiteLootKind.obser.name,
        'amount': 23,
      },
    ];
    final restored = LiteRun.fromJson(frame);
    final migrated = restored.enemies.first;
    expect(migrated.id, enemy.id);
    expect(migrated.hp, enemy.hp);
    expect(_supported(restored, migrated.position, migrated.radius), isTrue);
    expect(restored.loot.single.amount, 23);
    expect(_supported(restored, restored.loot.single.position, .18), isTrue);
    expect(_reload(restored).enemies.first.position, migrated.position);
    expect(
      _reload(restored).loot.single.position,
      restored.loot.single.position,
    );
  });

  test(
    'il colpo ambientale conserva la forma a terra al momento del danno',
    () {
      final run = _enter(251);
      _next(run);
      for (final enemy in run.enemies) {
        enemy.cooldown = 1000;
      }
      const floor = Point<double>(48, 20.5);
      run.position = floor;
      for (var i = 0; i < 110 && run.secretTerrainCue == null; i++) {
        run.step(.025);
      }
      final cue = run.secretTerrainCue!;
      expect(cue.shape, 'ring');
      expect(_supported(run, cue.target, .42), isTrue);
      expect(cue.covers(floor), isTrue);
      final before = run.hp;
      for (var i = 0; i < 110 && run.hp == before; i++) {
        run.step(.025);
      }
      expect(run.hp, lessThan(before));
      expect(run.secretTerrainCue?.target, cue.target);
      expect(run.secretTerrainCue?.remaining, 0);
      expect(_reload(run).secretTerrainCue?.target, cue.target);
      final after = run.hp;
      run.step(.03);
      expect(run.hp, after);
    },
  );
}
