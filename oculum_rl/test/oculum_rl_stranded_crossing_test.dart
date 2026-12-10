import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

Iterable<(LiteMapSector, double, double, double, double, bool)> _geometry(
  List<LiteFloorPlatform> platforms,
) => platforms.map(
  (p) => (p.sector, p.left, p.top, p.right, p.bottom, p.bridge),
);

void _tick(LiteRun run, int frames) {
  for (var frame = 0; frame < frames; frame++) {
    run.step(1 / 120);
  }
}

LiteRun _flatCamp({int seats = 1}) => LiteRun(
  seed: 251,
  hero: LiteHero.assassino,
  weapon: LiteWeapon.doppieLame,
  difficulty: LiteDifficulty.facile,
  explorationRoutes: true,
  playerCount: seats,
);

void _walkTo(LiteRun run, Point<double> target) {
  for (var frame = 0; frame < 1400; frame++) {
    final delta = target - run.position;
    if (delta.magnitude < .06) return;
    run.step(1 / 120, move: delta * min(1.0, 1.0 / delta.magnitude));
  }
  fail('Could not walk from ${run.position} to $target');
}

void _flatCampTests() {
  test('Campo 251: un attacco con Doppie Lame non interrompe la pedana', () {
    final run = _flatCamp();
    final [launch, landing] = run.dashPads;
    final start = run.position;
    final balance = run.obser;
    final reward = 'passaggio-scatto-${run.inputArena}';

    _walkTo(run, Point(start.x, launch.y));
    _walkTo(run, launch);
    _tick(run, 2);
    expect(run.dash(landing), isTrue);
    _tick(run, 18);
    final gap = run.obstacles.singleWhere((wall) => wall.dashGap);
    expect(gap.visibleAt(run.position, .42), isTrue);

    expect(run.attack(landing), isTrue);
    expect(run.toJson()['padDashes'], hasLength(1));
    final restored = LiteRun.fromJson(run.toJson());
    for (final world in [run, restored]) {
      _tick(world, 132);
      expect(world.position, landing);
      expect(world.obser, balance + 9);
      expect(world.achievements, contains(reward));

      expect(world.dash(launch), isTrue);
      _tick(world, 18);
      expect(gap.visibleAt(world.position, .42), isTrue);
      expect(world.attack(launch), isTrue);
      _tick(world, 132);
      expect(world.position, launch);
      expect(world.obser, balance + 9);

      _walkTo(world, Point(start.x, launch.y));
      _walkTo(world, start);
    }
  });

  test('Campo 251: recupera un checkpoint legacy dentro la pedana', () {
    const account = 'ospite';
    final run = _flatCamp(seats: 2);
    expect(
      run.addCoopFighter(
        account,
        'Ospite',
        LiteHero.assassino,
        LiteWeapon.doppieLame,
      ),
      isTrue,
    );
    final [launch, landing] = run.dashPads;
    run.position = launch;
    final guest = run.coopFighters.single..position = launch;
    expect(run.dash(landing), isTrue);
    expect(
      run.setCoopControls(
        account,
        const Point(0, 0),
        landing,
        attack: false,
        dash: true,
      ),
      isTrue,
    );
    _tick(run, 18);
    final gap = run.obstacles.singleWhere((wall) => wall.dashGap);
    expect(gap.visibleAt(run.position, .42), isTrue);
    expect(gap.visibleAt(guest.position, .42), isTrue);

    final legacy = run.toJson()
      ..remove('padDashes')
      ..['burstTime'] = 0;
    (legacy['fighters'] as List).single['dashRemaining'] = 0;
    final restored = LiteRun.fromJson(legacy);
    final recoveredGuest = restored.coopFighters.single;
    expect(restored.position, launch);
    expect(recoveredGuest.position, launch);
    expect(restored.hp, run.hp);
    expect(recoveredGuest.hp, guest.hp);
    expect(restored.obser, run.obser);
    expect(recoveredGuest.obser, guest.obser);
    expect(restored.inputArena, run.inputArena);
    expect(restored.stageClear, run.stageClear);
    expect(restored.achievements, run.achievements);
    expect(restored.toJson()['padDashes'], isNull);
    expect(LiteRun.fromJson(restored.toJson()).position, launch);

    _tick(restored, 132);
    expect(restored.dash(landing), isTrue);
    _tick(restored, 42);
    expect(restored.position, landing);
    expect(restored.obser, run.obser + 9);
  });
}

void main() {
  _flatCampTests();

  for (final guest in [false, true]) {
    for (final recovery in ['complete', 'missing', 'blocked', 'free', 'dead']) {
      test(
        'suspended crossing restore for ${guest ? 'guest' : 'host'}: $recovery',
        () {
          final run = LiteRun(
            seed: 251,
            biome: LiteBiome.startingZone(251),
            hero: LiteHero.evasore,
            weapon: LiteWeapon.arco,
            explorationRoutes: true,
            suspendedRoutes: true,
            compassChambers: true,
            playerCount: guest ? 2 : 1,
          );
          if (guest) {
            expect(
              run.addCoopFighter(
                'guest',
                'Ospite',
                LiteHero.evasore,
                LiteWeapon.arco,
              ),
              isTrue,
            );
          }
          LiteCoopFighter? visitor(LiteRun world) =>
              guest ? world.coopFighter('guest') : null;
          Point<double> actor(LiteRun world) =>
              visitor(world)?.position ?? world.position;

          final entry = actor(run);
          final (start, target) = recovery == 'free'
              ? (const Point<double>(29.6, 15.8), const Point<double>(29.6, 11))
              : run.suspendedCrossings.last;
          if (visitor(run) case final fighter?) {
            fighter.position = start;
            expect(
              run.setCoopControls(
                'guest',
                target - start,
                target,
                attack: false,
                dash: true,
              ),
              isTrue,
            );
          } else {
            run.position = start;
            expect(run.dash(target), isTrue);
          }
          _tick(run, 19);
          final airborne = actor(run);
          expect(run.floorSectorAt(airborne), isNull);
          final saved = run.toJson();
          final frame = (saved['padDashes'] as List).single as List;
          final ends = frame[1] as List;
          final landing = Point<double>(
            (ends[0] as num).toDouble(),
            (ends[1] as num).toDouble(),
          );
          if (recovery == 'missing' || recovery == 'dead') {
            saved.remove('padDashes');
          }
          if (recovery == 'dead') {
            if (guest) {
              ((saved['fighters'] as List).single as Map)['hp'] = 0;
            } else {
              saved['hp'] = 0;
            }
          }
          if (recovery == 'blocked' || recovery == 'free') {
            expect(frame, hasLength(recovery == 'free' ? 4 : 3));
            (saved['obstacles'] as List).add({
              'left': landing.x - .3,
              'top': landing.y - .3,
              'width': .6,
              'height': .6,
            });
          }
          final restored = LiteRun.fromJson(saved)..suspendCoopControls();
          if (recovery == 'dead') {
            expect(visitor(restored)?.hp ?? restored.hp, 0);
            expect(actor(restored), airborne);
            return;
          } else if (recovery == 'complete') {
            expect(actor(restored), airborne);
            _tick(restored, 82);
            expect(actor(restored), landing);
            expect(restored.obser, run.obser + 9);
          } else {
            expect(actor(restored), recovery == 'missing' ? entry : start);
            expect(restored.toJson()['padDashes'], isNull);
            expect(restored.obser, run.obser);
            expect(
              restored.achievements,
              isNot(contains('passaggio-scatto-${run.inputArena}')),
            );
          }
          expect(restored.floorSectorAt(actor(restored)), isNotNull);
          expect(
            _geometry(restored.suspendedPlatforms),
            _geometry(run.suspendedPlatforms),
          );
        },
      );
    }
  }
}
