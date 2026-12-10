import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _run(int seed, LiteBiome biome, {bool compass = true}) => LiteRun(
  seed: seed,
  biome: biome,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.arco,
  explorationRoutes: true,
  suspendedRoutes: true,
  compassChambers: compass,
);

void _walk(LiteRun run, Iterable<Point<double>> path) {
  for (final site in path) {
    for (var i = 0; i < 800 && run.position.distanceTo(site) > .035; i++) {
      run.step(.014, move: (site - run.position) * 3, walk: true);
    }
    expect(run.position.distanceTo(site), lessThanOrEqualTo(.035));
  }
}

void _waitForDash(LiteRun run) {
  for (var i = 0; i < 24; i++) {
    run.step(.05);
  }
}

void _crossGap(LiteRun run, Point<double> aim, LiteFloorPlatform destination) {
  _waitForDash(run);
  expect(run.dash(aim), isTrue);
  _waitForDash(run);
  expect(destination.contains(run.position), isTrue);
}

void main() {
  test('compass chambers keep hidden chest sites outside the public floor', () {
    for (final (seed, biome) in const [
      (12, LiteBiome.postea),
      (36, LiteBiome.campo),
      (131, LiteBiome.campo),
      (161, LiteBiome.campo),
      (387, LiteBiome.campo),
    ]) {
      final previous = _run(seed, biome, compass: false);
      final run = _run(seed, biome);
      expect(run.hiddenTreasureRoute, isNotNull, reason: 'seed $seed');
      expect(run.hiddenTreasureRoute, previous.hiddenTreasureRoute);
      expect(run.hiddenTreasureCombat, previous.hiddenTreasureCombat);
      expect(run.hiddenTreasureRare, previous.hiddenTreasureRare);
      expect(run.secretCachePosition, previous.secretCachePosition);
      expect(
        run.visibleSuspendedPlatforms.any(
          (pad) => pad.contains(run.secretCachePosition),
        ),
        isFalse,
        reason: 'seed $seed',
      );
      final restored = LiteRun.fromJson(run.toJson());
      expect(restored.chamberCenter, run.chamberCenter);
      expect(restored.portalPosition, run.portalPosition);
      expect(restored.secretCachePosition, run.secretCachePosition);
    }
  });

  test(
    'seed 131 crosses the rare Loggia both ways and claims the chest once',
    () {
      final run = _run(131, LiteBiome.campo)
        ..enemies.clear()
        ..fauna.clear()
        ..stageClear = true;
      expect(run.hiddenTreasureRare, isTrue);
      expect(run.secretRoomRevealed, isFalse);
      expect(
        run.suspendedPlatforms.any(
          (pad) => pad.contains(run.secretCachePosition),
        ),
        isTrue,
      );
      final [first, second, loggia] = run.suspendedPlatforms
          .skip(run.suspendedPlatforms.length - 3)
          .toList();
      final westLedge = run.suspendedPlatforms.firstWhere(
        (pad) => pad.contains(const Point(4.5, 23)),
      );
      const approach = [
        Point(31.25, 21.9),
        Point(17.8, 21.9),
        Point(17.8, 27.0),
        Point(11.65, 26.1),
        Point(4.5, 26.1),
        Point(4.5, 22.8),
      ];
      final atrium = run.position;
      _walk(run, approach);
      _crossGap(run, const Point(4.5, 18.5), first);
      _walk(run, const [Point(3.82, 17.98)]);
      _crossGap(run, const Point(2.05, 13.8), second);
      _walk(run, const [Point(2.05, 13.12)]);
      expect(run.secretRoomRevealed, isFalse);
      _crossGap(run, const Point(2.05, 9.0), loggia);
      _walk(run, [run.secretCachePosition]);
      expect(run.secretRoomRevealed, isTrue);
      final before = run.obser;
      expect(run.openFloorChest(), isTrue);
      expect(run.obser, before + 35);
      expect(run.openFloorChest(), isFalse);

      final restored = LiteRun.fromJson(run.toJson());
      expect(restored.obser, before + 35);
      expect(restored.openFloorChest(), isFalse);
      _walk(restored, const [Point(2.05, 9.82)]);
      _crossGap(restored, const Point(2.05, 13.6), second);
      _walk(restored, const [Point(2.45, 14.45)]);
      _crossGap(restored, const Point(4.45, 18.65), first);
      _walk(restored, const [Point(4.5, 19.26)]);
      _crossGap(restored, const Point(4.5, 23.90), westLedge);
      _walk(restored, [...approach.reversed.skip(1), atrium]);
      expect(restored.inExplorationAtrium(restored.position), isTrue);
    },
  );

  test(
    'an existing checkpoint keeps its saved compass and chest locations',
    () {
      final run = _run(131, LiteBiome.campo);
      final restored = LiteRun.fromJson(run.toJson()..['compassChamber'] = 7);
      expect(restored.chamberCenter, const Point(8.15, 7.45));
      expect(restored.secretCachePosition, run.secretCachePosition);
      expect(
        restored.visibleSuspendedPlatforms.any(
          (pad) =>
              pad.sector == LiteMapSector.uscita &&
              pad.contains(restored.secretCachePosition),
        ),
        isTrue,
      );
      expect(restored.hiddenTreasureRare, isTrue);
    },
  );
}
