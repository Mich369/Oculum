import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _attacker = Point<double>(16, 11);

LiteEnemy _patalpa(LiteRun run) =>
    run.enemies.singleWhere((enemy) => enemy.kind == LiteEnemyKind.patalpa);

LiteRun _clash(bool guestAttacks) {
  final floor =
      LiteRun(
          seed: 991,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.spadaScudo,
          playerCount: guestAttacks ? 2 : 1,
          explorationRoutes: false,
        )
        ..stage = LiteRun.secondActEntranceFloor
        ..restHub = true
        ..stageClear = true;
  if (guestAttacks) {
    expect(
      floor.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.spadaScudo,
      ),
      isTrue,
    );
  }
  floor.position = floor.portalPosition;
  expect(floor.enterSecondAct(LiteRealm.caramella), isTrue);
  floor.stageClear = true;
  floor.position = floor.portalPosition;
  expect(floor.advanceActTwo(), isTrue);
  const prey = Point<double>(17.8, 11);
  floor
    ..obstacles.clear()
    ..position = guestAttacks ? prey : _attacker;
  if (guestAttacks) {
    floor.coopFighter('guest')!
      ..position = _attacker
      ..cooldown = 0;
  }
  final enemy = _patalpa(floor)
    ..position = const Point(17, 11)
    ..windup = .08
    ..attackTarget = _attacker;
  floor.enemies.retainWhere((foe) => foe == enemy);
  floor.fauna.removeWhere(
    (animal) => guestAttacks || animal.kind != LiteEnemyKind.pollo,
  );
  for (final animal in floor.fauna) {
    animal.position = prey;
  }
  final saved = floor.toJson();
  ((saved['enemies'] as List).single as Map)['patalpa'] = [
    0,
    'bipede',
    0,
    0,
    null,
    null,
  ];
  final run = LiteRun.fromJson(saved);
  final target = _patalpa(run).position;
  expect(
    guestAttacks
        ? run.setCoopControls('guest', const Point(0, 0), target, attack: true)
        : run.attack(target),
    isTrue,
  );
  run.step(.01);
  if (guestAttacks) {
    run.setCoopControls('guest', const Point(0, 0), target, attack: false);
  }
  expect(
    run.combatImpacts.where(
      (impact) => impact.target == LiteImpactTarget.clash,
    ),
    hasLength(1),
  );
  return run;
}

void _hit(LiteRun run, LiteEnemy enemy) {
  run.projectiles.add(
    LiteProjectile(
      position: enemy.position,
      direction: const Point(0, 0),
      speed: 1,
      remaining: .21,
      damage: 10,
      magic: true,
    ),
  );
  run.step(.01);
}

void main() {
  for (final guestAttacks in [false, true]) {
    for (final effects in [null, false, true]) {
      test(
        'Patalpa finishes Clash before hunting (guest $guestAttacks, effects $effects)',
        () {
          final scene = _clash(guestAttacks);
          final run = effects == null
              ? scene
              : LiteRun.fromJson(
                  jsonDecode(jsonEncode(scene.toJson(includeEffects: effects)))
                      as Map<String, dynamic>,
                );
          final enemy = _patalpa(run);
          final start = enemy.position;
          final life = enemy.hp;
          expect(enemy.clashRemaining, greaterThan(0));
          _hit(run, enemy);
          expect(enemy.hp, life);
          for (var frame = 0; frame < 32; frame++) {
            run.step(.01);
          }
          expect(enemy.clashRemaining, 0);
          expect(enemy.position.distanceTo(start), greaterThan(1));
          _hit(run, enemy);
          expect(enemy.hp, life - 10);
        },
      );
    }
  }
}
