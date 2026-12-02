import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void _tick(LiteRun run, int frames) {
  for (var frame = 0; frame < frames; frame++) {
    run.step(1 / 120);
  }
}

void main() {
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
          expect(restored.suspendedPlatforms, run.suspendedPlatforms);
        },
      );
    }
  }
}
