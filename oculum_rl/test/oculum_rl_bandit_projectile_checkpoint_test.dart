import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _account = 'ospite';
const _hostAt = Point<double>(8, 11);
const _guestAt = Point<double>(8, 15);

LiteRun _campo({required bool coop}) {
  final run =
      LiteRun(
          seed: 251,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          biome: LiteBiome.campo,
          difficulty: LiteDifficulty.difficile,
          explorationRoutes: false,
          playerCount: coop ? 2 : 1,
        )
        ..position = _hostAt
        ..hp = 1
        ..shield = 0
        ..obser = 100
        ..enemies.clear()
        ..fauna.clear()
        ..obstacles.clear();
  if (coop) {
    expect(
      run.addCoopFighter(
        _account,
        'Ospite',
        LiteHero.duplicatore,
        LiteWeapon.arco,
      ),
      true,
    );
    run.coopFighter(_account)!
      ..position = _guestAt
      ..hp = 1
      ..shield = 0
      ..obser = 100;
    expect(
      run.setCoopControls(_account, const Point(0, 0), _guestAt, attack: false),
      true,
    );
  }
  return run;
}

LiteRun _realShots({required bool coop}) {
  final run = _campo(coop: coop);
  run.enemies.addAll([
    LiteEnemy(501, LiteEnemyKind.scostubandito, const Point(12, 11), 200)
      ..windup = .005
      ..attackTarget = _hostAt,
    if (coop)
      LiteEnemy(502, LiteEnemyKind.granScostumato, const Point(15, 15), 200)
        ..windup = .005
        ..attackTarget = _guestAt,
  ]);
  run.step(.025);
  expect(run.projectiles.length, coop ? 2 : 1);
  expect(run.projectiles.every((shot) => shot.banditCapture), true);
  expect(run.hp, 1.0);
  if (coop) expect(run.coopFighter(_account)!.hp, 1.0);
  return run;
}

Map<String, dynamic> _checkpoint(LiteRun run, {bool wire = false}) =>
    jsonDecode(jsonEncode(run.toJson(includeEffects: wire)))
        as Map<String, dynamic>;

void _advanceUntilCapture(LiteRun run) {
  for (var tick = 0; tick < 100 && !run.inBanditEscape; tick++) {
    run.step(.018);
  }
}

void _assertCapture(LiteRun run, {required bool coop}) {
  _advanceUntilCapture(run);
  expect(run.inBanditEscape, true);
  expect(run.banditEscapeRoom, 0);
  expect(run.obser, 40);
  expect((run.hp - run.maxHp * .25).abs() < 1e-8, true);
  if (coop) {
    final guest = run.coopFighter(_account)!;
    expect(guest.obser, 40);
    expect((guest.hp - guest.maxHp * .25).abs() < 1e-8, true);
  }
}

void main() {
  test('the original bandit shot captures before any checkpoint', () {
    _assertCapture(_realShots(coop: false), coop: false);
    _assertCapture(_realShots(coop: true), coop: true);
  });

  test(
    'in-flight capture shots survive a solo checkpoint and a co-op frame',
    () {
      for (final (coop, wire) in [
        (false, false),
        (true, false),
        (true, true),
      ]) {
        final saved = _checkpoint(_realShots(coop: coop), wire: wire);
        final shots = (saved['projectiles'] as List).cast<Map>();
        expect(shots.every((shot) => shot['banditCapture'] == true), true);
        final restored = LiteRun.fromJson(saved);
        expect(restored.projectiles.every((shot) => shot.banditCapture), true);
        _assertCapture(restored, coop: coop);
      }
    },
  );

  test(
    'older checkpoints recover capture only for a matching bandit source',
    () {
      final saved = _checkpoint(_realShots(coop: true));
      for (final shot in (saved['projectiles'] as List).cast<Map>()) {
        shot.remove('banditCapture');
      }
      final restored = LiteRun.fromJson(saved);
      expect(restored.projectiles.every((shot) => shot.banditCapture), true);
      _assertCapture(restored, coop: true);

      final ordinary = _checkpoint(_realShots(coop: false));
      final shot = (ordinary['projectiles'] as List).single as Map;
      shot.remove('banditCapture');
      shot['enemySource'] = 9999;
      final lackingSource = LiteRun.fromJson(ordinary);
      expect(lackingSource.projectiles.single.banditCapture, false);
      _advanceUntilCapture(lackingSource);
      expect(lackingSource.inBanditEscape, false);
      expect(lackingSource.dead, true);

      final declaredOrdinary = _checkpoint(_realShots(coop: false));
      final explicit = (declaredOrdinary['projectiles'] as List).single as Map;
      explicit['banditCapture'] = false;
      final restoredOrdinary = LiteRun.fromJson(declaredOrdinary);
      expect(restoredOrdinary.projectiles.single.banditCapture, false);
      expect(
        LiteRun.fromJson(_checkpoint(restoredOrdinary))
            .projectiles
            .single
            .banditCapture,
        false,
      );
      final reencoded = _checkpoint(restoredOrdinary, wire: true);
      final ordinaryWireShot = (reencoded['projectiles'] as List).single as Map;
      expect(ordinaryWireShot.containsKey('banditCapture'), false);
    },
  );

  test(
    'legacy inference needs an enemy, the right ammo and an eligible arena',
    () {
      final cases = [
        (Map<String, dynamic> saved, Map shot) => shot['fromEnemy'] = false,
        (Map<String, dynamic> saved, Map shot) => shot['kind'] = 'plasma',
        (Map<String, dynamic> saved, Map shot) => saved['restHub'] = true,
        (Map<String, dynamic> saved, Map shot) => saved['dead'] = true,
      ];
      for (final change in cases) {
        final saved = _checkpoint(_realShots(coop: false));
        final shot = (saved['projectiles'] as List).single as Map;
        shot.remove('banditCapture');
        change(saved, shot);
        expect(LiteRun.fromJson(saved).projectiles.single.banditCapture, false);
      }
    },
  );
}
