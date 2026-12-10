import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _target = Point<double>(24, 11);

LiteRun _opening(int seed, int players) =>
    LiteRun(
        seed: seed,
        hero: LiteHero.scostubandito,
        weapon: LiteWeapon.fucileScostubandito,
        biome: LiteBiome.campo,
        playerCount: players,
      )
      ..position = const Point(4, 11)
      ..obstacles.clear()
      ..enemies.clear()
      ..fauna.clear()
      ..enemies.add(
        LiteEnemy(400, LiteEnemyKind.costrutto, _target, 200)..stunned = 20,
      );

Map<String, dynamic> _wire(Map<String, dynamic> frame) =>
    jsonDecode(jsonEncode(frame)) as Map<String, dynamic>;

int _randomState(LiteRun run) => run.toJson()['rng'] as int;

void _drawWithPunch(LiteRun run) {
  // An actual Bandit punch rolls for a critical even with no target in reach.
  expect(run.special(_target), isTrue);
}

void main() {
  for (final players in [1, 2]) {
    test('zero RNG recovers and advances in a $players-player frame', () {
      final original = _opening(251, players);
      final validState = _randomState(original);
      final frame = original.toJson(includeEffects: players > 1)..['rng'] = 0;
      final restored = LiteRun.fromJson(_wire(frame));
      final peer = LiteRun.fromJson(_wire(frame));
      expect(restored.position, original.position);
      expect(restored.hero, original.hero);
      expect(restored.stage, original.stage);
      expect(restored.enemies.single.id, original.enemies.single.id);

      _drawWithPunch(restored);
      _drawWithPunch(peer);
      expect(_randomState(restored), isPositive);
      expect(_randomState(restored), _randomState(peer));
      _drawWithPunch(original);
      expect(_randomState(restored), _randomState(original));
      expect(_randomState(restored), isNot(validState));

      final nextCheckpoint = LiteRun.fromJson(_wire(restored.toJson()));
      expect(_randomState(nextCheckpoint), _randomState(restored));
    });
  }

  test('recovery keeps distinct seeds and preserves valid saved cursors', () {
    final recoveredStates = <int>{};
    for (final seed in [0, 251, 6141]) {
      final original = _opening(seed, 1);
      for (final invalid in [null, -1, 0, .5, 1.5, '1', 2147483647]) {
        final frame = original.toJson()..['rng'] = invalid;
        final recovered = LiteRun.fromJson(_wire(frame));
        expect(
          _randomState(recovered),
          _randomState(original),
          reason: '$invalid',
        );
      }
      final zero = LiteRun.fromJson(_wire(original.toJson()..['rng'] = 0));
      _drawWithPunch(zero);
      recoveredStates.add(_randomState(zero));
    }
    expect(recoveredStates, hasLength(3));

    final source = _opening(251, 1);
    for (final saved in [1.0, 30000, 2147483646]) {
      final restored = LiteRun.fromJson(
        _wire(source.toJson()..['rng'] = saved),
      );
      expect(_randomState(restored), saved);
      _drawWithPunch(restored);
      expect(_randomState(restored), saved * 48271 % 2147483647);
    }
  });
}
