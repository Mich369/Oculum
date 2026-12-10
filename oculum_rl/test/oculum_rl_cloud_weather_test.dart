import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

import '../tool/misura-superficie.dart' show canReachFromEntrance;

const _exposed = Point<double>(41.8, 27);
const _idle = Point<double>(0, 0);

LiteRun _room(
  int room, {
  int seed = 3,
  bool coop = false,
  bool routed = true,
  LiteWeapon weapon = LiteWeapon.arco,
}) {
  final run = LiteRun(
    seed: seed,
    hero: LiteHero.evasore,
    weapon: weapon,
    explorationRoutes: routed,
    suspendedRoutes: routed,
    compassChambers: routed,
    playerCount: coop ? 2 : 1,
  );
  if (coop) {
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, weapon),
      isTrue,
    );
  }
  run
    ..stage = LiteRun.finalStage
    ..victorious = true
    ..achievements.add('campagna-completata');
  expect(run.enterThirdAct(), isTrue);
  while (run.thirdRoom < room) {
    run
      ..stageClear = true
      ..position = run.portalPosition;
    expect(run.advanceThirdAct(), isTrue);
  }
  return run;
}

void _isolateWeather(LiteRun run) {
  run
    ..stageClear = true
    ..enemies.clear()
    ..shield = 0;
  for (final guest in run.coopFighters) {
    guest.shield = 0;
  }
}

LiteRun _roundTrip(LiteRun run, {bool includeEffects = true}) =>
    LiteRun.fromJson(
      jsonDecode(jsonEncode(run.toJson(includeEffects: includeEffects)))
          as Map<String, dynamic>,
    );

void _advance(LiteRun run, double seconds, {bool keepConnected = true}) {
  final pieces = (seconds * 40).ceil();
  for (var i = 0; i < pieces; i++) {
    if (keepConnected && run.coopFighters.isNotEmpty) {
      final guest = run.coopFighters.single;
      run.setCoopControls(
        guest.account,
        _idle,
        guest.position + const Point(1, 0),
        attack: false,
      );
    }
    run.advanceFrame(seconds / pieces);
  }
}

Object _weatherFrame(LiteRun run) => (
  run.cloudWeatherPhase,
  run.cloudWeatherRemaining,
  run.cloudWeatherPulse,
  run.cloudWeatherFlash,
);

List<(int, Point<double>, double, double)> _shelters(LiteRun run) => [
  for (final bush in run.cloudWeatherShelters)
    (bush.id, bush.center, bush.radiusX, bush.radiusY),
];

void main() {
  test('the forecast is per seed and only in the Rocky Clouds', () {
    final sunny = _room(9, seed: 67)..position = _exposed;
    final otherRegion = _room(8)..position = _exposed;
    final legacy = LiteRun.fromJson(_room(9).toJson()..remove('cloudWeather'))
      ..position = _exposed;
    for (final run in [sunny, otherRegion, legacy]) {
      _isolateWeather(run);
      final life = run.hp;
      _advance(run, 8);
      expect(run.cloudWeatherPhase, LiteCloudWeatherPhase.quiet);
      expect(run.cloudWeatherPulse, 0);
      expect(run.hp, life);
    }
    for (final (seed, room) in [(3, 9), (251, 10), (5, 11)]) {
      final world = _room(room, seed: seed);
      final same = _room(room, seed: seed, coop: true);
      expect(world.toJson(), contains('cloudWeather'));
      expect(_shelters(world), _shelters(same));
      expect(world.enemies.map((enemy) => enemy.kind), [
        ...world.thirdEncounter!.enemies,
      ]);
      _isolateWeather(world);
      world.position = _exposed;
      _advance(world, 4);
      expect(world.cloudWeatherPulse, 1);
    }
  });

  test(
    'the indicated silk clouds use reachable concealment bush footprints',
    () {
      for (final (seed, room, routed) in [
        (3, 9, true),
        (251, 10, true),
        (5, 11, true),
        (3, 9, false),
      ]) {
        final run = _room(room, seed: seed, routed: routed);
        expect(run.cloudWeatherShelters.length, greaterThanOrEqualTo(2));
        expect(run.cloudWeatherShelters, same(run.concealmentBushes));
        for (final bush in run.cloudWeatherShelters) {
          expect(bush.kind, LiteBushKind.nuvola);
          expect(run.bushAt(bush.center), bush.id);
          expect(
            canReachFromEntrance(run, bush.center, cell: .35),
            isTrue,
            reason:
                'Seed $seed, room $room, cloud ${bush.id} at ${bush.center}',
          );
        }
        expect(
          _shelters(_roundTrip(run, includeEffects: false)),
          _shelters(run),
        );
      }
    },
  );

  test('the atrium, market and pause leave time to act on the warning', () {
    var run = _room(9);
    _isolateWeather(run);
    final total = run.hp;
    expect(run.inExplorationAtrium(run.position), isTrue);
    _advance(run, 5);
    run.position = run.thirdMarket!.$2;
    _advance(run, 5);
    expect(run.cloudWeatherPhase, LiteCloudWeatherPhase.quiet);
    expect(run.cloudWeatherPulse, 0);
    run.position = _exposed;
    _advance(run, 2.75);
    expect(run.cloudWeatherPhase, LiteCloudWeatherPhase.warning);
    expect(run.cloudWeatherRemaining, closeTo(.85, .01));
    final warning = _weatherFrame(run);
    run = _roundTrip(run, includeEffects: false)..shopOpen = true;
    _advance(run, 5);
    expect(_weatherFrame(run), warning);
    expect(run.hp, total);
    run.shopOpen = false;
    _advance(run, .89);
    expect(run.cloudWeatherPhase, LiteCloudWeatherPhase.storm);
    expect(run.cloudWeatherPulse, 0);
    _advance(run, .24);
    expect(run.cloudWeatherPulse, 1);
    expect(run.hp, lessThan(total));
  });

  test('inside is immune and crossing the bush edge restores exposure', () {
    final run = _room(9);
    _isolateWeather(run);
    final bush = run.cloudWeatherShelters.firstWhere((bush) => bush.id >= 90);
    final inside = bush.center + Point(0, bush.radiusY - .03);
    final outside = bush.center + Point(0, bush.radiusY + .03);
    expect(run.bushAt(inside), bush.id);
    expect(run.bushAt(outside), isNull);
    expect(run.isCloudWeatherSheltered(inside), isTrue);
    expect(run.isCloudWeatherSheltered(outside), isFalse);

    run.position = inside;
    final life = run.hp;
    _advance(run, 3.9);
    expect(run.cloudWeatherPulse, 1);
    expect(run.hp, life);
    expect(run.cloudWeatherStrikes, isEmpty);
    run.position = outside;
    _advance(run, 1);
    expect(run.cloudWeatherPulse, 2);
    expect(run.hp, lessThan(life));
    expect(run.cloudWeatherStrikes, [outside]);
    expect(run.combatImpacts.single.element, LiteDamageElement.fulmine);
    final exposedLife = run.hp;
    run.position = inside;
    _advance(run, 1);
    expect(run.cloudWeatherPulse, 3);
    expect(run.hp, exposedLife);
  });

  test(
    'both human seats use authoritative pulses and resume without replay',
    () {
      final run = _room(9, coop: true);
      _isolateWeather(run);
      final guest = run.coopFighters.single;
      final cloud = run.cloudWeatherShelters.first.center;
      run.position = _exposed;
      guest.position = cloud;
      final hostLife = run.hp;
      final guestLife = guest.hp;
      _advance(run, 3.9);
      expect(run.cloudWeatherPulse, 1);
      expect(run.cloudWeatherStrikes, [_exposed]);
      expect(run.hp, lessThan(hostLife));
      expect(guest.hp, guestLife);
      expect(run.hitProtectionRemaining, greaterThan(1));

      final checkpoint = _roundTrip(run, includeEffects: false);
      final replica = _roundTrip(run);
      for (final copy in [checkpoint, replica]) {
        expect(_weatherFrame(copy), _weatherFrame(run));
        expect(copy.cloudWeatherStrikes, run.cloudWeatherStrikes);
        expect(copy.hp, run.hp);
        _advance(copy, .2);
        expect(copy.hp, run.hp);
        expect(copy.cloudWeatherPulse, 1);
        expect(copy.cloudWeatherStrikes, isEmpty);
      }
      _advance(run, .2);
      for (final world in [run, checkpoint, replica]) {
        world.position = cloud;
        final fighter = world.coopFighters.single..position = _exposed;
        final shelteredLife = world.hp;
        _advance(world, .8);
        expect(world.cloudWeatherPulse, 2);
        expect(world.cloudWeatherStrikes, [_exposed]);
        expect(world.hp, shelteredLife);
        expect(fighter.hp, lessThan(guestLife));

        final afterFirstGuestHit = fighter.hp;
        _advance(world, 1);
        expect(world.cloudWeatherPulse, 3);
        expect(fighter.hp, lessThan(afterFirstGuestHit));

        final afterSecondGuestHit = fighter.hp;
        _advance(world, 1.8, keepConnected: false);
        expect(world.cloudWeatherPhase, LiteCloudWeatherPhase.quiet);
        expect(world.cloudWeatherPulse, 4);
        expect(fighter.hp, afterSecondGuestHit);
      }
      expect(_weatherFrame(checkpoint), _weatherFrame(replica));
      expect(checkpoint.coopFighters.single.hp, run.coopFighters.single.hp);
    },
  );

  test(
    'guard still absorbs damage and active guest evasion still protects',
    () {
      final guarded = _room(9, weapon: LiteWeapon.spadaScudo)
        ..position = _exposed;
      final open = _room(9, weapon: LiteWeapon.spadaScudo)..position = _exposed;
      for (final run in [guarded, open]) {
        _isolateWeather(run);
        _advance(run, 3.8);
      }
      guarded.setBlocking(true);
      final resistance = guarded.blockResistance;
      _advance(guarded, .1);
      _advance(open, .1);
      expect(guarded.blockResistance, lessThan(resistance));
      expect(guarded.hp, greaterThan(open.hp));

      final coop = _room(9, coop: true);
      _isolateWeather(coop);
      coop.position = _exposed;
      final guest = coop.coopFighters.single..position = _exposed;
      _advance(coop, 3.8);
      final life = guest.hp;
      expect(
        coop.setCoopControls(
          guest.account,
          _idle,
          guest.position + const Point(1, 0),
          attack: false,
          dodge: true,
        ),
        isTrue,
      );
      final replica = _roundTrip(coop);
      _advance(replica, .09);
      expect(replica.cloudWeatherPulse, 1);
      expect(replica.cloudWeatherStrikes, hasLength(2));
      expect(replica.coopFighters.single.hp, life);
      expect(replica.hp, lessThan(coop.hp));
    },
  );
}
