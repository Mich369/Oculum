import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _room(int seed, {required bool rare, required bool suspended}) =>
    LiteRun(
      seed: seed,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      biome: LiteBiome.campo,
      explorationRoutes: suspended,
      suspendedRoutes: suspended,
      rareRevivalSites: rare,
    );

typedef _RevivalLayout = (Point<double>? eye, Point<double>? coffin);

_RevivalLayout _layout(LiteRun run) =>
    (run.revivalEyePosition, run.vampireCoffinPosition);

LiteRun _restore(LiteRun run, {bool effects = false}) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: effects)))
      as Map<String, dynamic>,
  fromCoopFrame: effects,
);

void main() {
  test('rarity only removes selected revival sites from the same seed', () {
    final wells = <({LiteRun legacy, LiteRun rare})>[];
    var oldEyes = 0, oldCoffins = 0, newEyes = 0, newCoffins = 0;
    for (var seed = 1; seed <= 256; seed++) {
      final suspended = seed.isEven;
      final legacy = _room(seed, rare: false, suspended: suspended);
      final rare = _room(seed, rare: true, suspended: suspended);
      final old = _layout(legacy), current = _layout(rare);
      if (old.$1 != null) oldEyes++;
      if (old.$2 != null) oldCoffins++;
      if (current.$1 != null) newEyes++;
      if (current.$2 != null) newCoffins++;
      if (current != (null, null)) {
        expect(current, old, reason: 'seed $seed');
      }

      if (old != (null, null) &&
          !wells.any(
            (sample) =>
                (_layout(sample.legacy).$2 != null) == (old.$2 != null) &&
                (_layout(sample.rare) == (null, null)) ==
                    (current == (null, null)),
          )) {
        wells.add((legacy: legacy, rare: rare));
      }
    }
    expect(newEyes, allOf(greaterThan(0), lessThan(oldEyes)));
    expect(newCoffins, allOf(greaterThan(0), lessThan(oldCoffins)));
    expect(wells, hasLength(4));

    for (final (legacy: legacy, rare: rare) in wells) {
      expect(rare.toJson()['rng'], legacy.toJson()['rng']);
      for (final effects in [false, true]) {
        final oldCopy = _restore(legacy, effects: effects);
        final copy = _restore(rare, effects: effects);
        expect(oldCopy.rareRevivalSites, isFalse);
        expect(copy.rareRevivalSites, isTrue);
        expect(_layout(oldCopy), _layout(legacy));
        expect(_layout(copy), _layout(rare));
        expect(copy.revivalEyeCharges, rare.revivalEyeCharges);
      }
    }
  });
}
