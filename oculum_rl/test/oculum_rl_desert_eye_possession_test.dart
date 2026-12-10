import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _scene({required bool withPossessor}) {
  final fresh = LiteRun(
    seed: 41119,
    biome: LiteBiome.deserto,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    playerCount: 3,
    explorationRoutes: true,
    suspendedRoutes: true,
    compassChambers: true,
  )..hp = 0;
  expect(
    fresh.addCoopFighter(
      'falling',
      'Ospite alla fenditura',
      LiteHero.duplicatore,
      LiteWeapon.arco,
    ),
    isTrue,
  );
  final site = fresh.desertEyePosition!;
  fresh.coopFighter('falling')!
    ..hp = .1
    ..position = site;
  final safe = site + const Point<double>(2, 0);
  expect(fresh.inExplorationAtrium(safe), isFalse);
  if (withPossessor) {
    expect(
      fresh.addCoopFighter(
        'possessor',
        'Ospite in un corpo',
        LiteHero.ashley,
        LiteWeapon.guanti,
      ),
      isTrue,
    );
    final guest = fresh.coopFighter('possessor')!
      ..hp = 0
      ..position = safe;
    final run =
        LiteRun.fromJson(
            fresh.toJson(includeEffects: true)
              ..['ghostVictories'] = <String>['slime:normal']
              ..['ghosts'] = [
                [guest.id, 12, 0, 0, 0, 0, 0, false, 9],
              ],
          )
          ..enemies.clear()
          ..obstacles.clear()
          ..fauna.clear();
    final controlling = run.coopFighter('possessor')!;
    run.enemies.add(
      LiteEnemy(800, LiteEnemyKind.slime, safe, 80)..cooldown = 30,
    );
    for (var press = 0; press < 6; press++) {
      expect(run.tapGhostPossession(controlling), isTrue);
    }
    return run;
  }
  return fresh
    ..enemies.clear()
    ..obstacles.clear()
    ..fauna.clear();
}

void _positionFallingGuest(LiteRun run) {
  final site = run.desertEyePosition!;
  final falling = run.coopFighter('falling')!..position = site;
  expect(falling.connected, isTrue);
  expect(
    run.setCoopControls('falling', const Point(0, 0), site, attack: false),
    isTrue,
  );
}

void main() {
  test('a controlled body keeps the whole party alive at the Desert Eye', () {
    final run = _scene(withPossessor: true);
    final controlling = run.coopFighter('possessor')!;
    expect(run.hostDown, isTrue);
    expect(controlling.hp, 0);
    expect(run.canActAsFighter(controlling), isTrue);
    _positionFallingGuest(run);
    run.step(.012);
    expect(run.coopFighter('falling')!.hp, 0);
    expect(run.finished, isFalse, reason: 'One controlled body is still alive');
    expect(run.inDesertEye, isTrue);
    expect(run.desertEyeCut, inInclusiveRange(1, 12));
    run.step(.012);
    final restored = LiteRun.fromJson(
      jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
          as Map<String, dynamic>,
    );
    final guest = restored.coopFighter('possessor')!;
    expect(restored.inDesertEye, isTrue);
    expect(restored.canActAsFighter(guest), isTrue);
    final body = restored.visibleFightBodies.singleWhere(
      (enemy) => enemy.id == 800,
    );
    expect(body.position.distanceTo(guest.position), closeTo(0, 1e-8));
    expect(
      restored.setCoopControls(
        'possessor',
        const Point(1, 0),
        guest.position + const Point(1, 0),
        attack: false,
      ),
      isTrue,
    );
    final before = guest.position;
    restored.step(.04);
    expect(guest.position.distanceTo(before), greaterThan(.01));
    expect(body.position.distanceTo(guest.position), closeTo(0, 1e-8));
  });

  test('a fatal cut still ends the run when nobody can act', () {
    final run = _scene(withPossessor: false);
    expect(run.hostDown, isTrue);
    _positionFallingGuest(run);
    run.step(.012);
    expect(run.coopFighter('falling')!.hp, 0);
    expect(run.finished, isTrue);
    expect(run.inDesertEye, isFalse);
  });
}
