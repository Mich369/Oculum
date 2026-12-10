import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _account = 'guest-body';
const _bodyId = 800;
const _origin = Point<double>(12, 12);

LiteRun _scene({bool soulEye = false, LiteHero hero = LiteHero.evasore}) {
  final fresh = LiteRun(
    seed: 2,
    hero: hero,
    weapon: LiteWeapon.guanti,
    playerCount: 2,
  );
  expect(fresh.addCoopFighter(
    _account, 'Ospite', LiteHero.ashley, LiteWeapon.guanti,
  ), isTrue);
  final fighter = fresh.coopFighter(_account)!
    ..hp = 0
    ..position = _origin
    ..obser = 650;
  fresh.stage = 5;
  final frame = fresh.toJson()
    ..['eliteReleased'] = true
    ..['ghostVictories'] = <String>['slime:normal']
    ..['ghosts'] = [
      [fighter.id, 12, 0, 0, 0, 0, 0, false, 9],
    ];
  if (soulEye) {
    final guestFrame = (frame['fighters'] as List).single as Map<String, dynamic>;
    guestFrame['supplies'] = {'soulEye': true};
  }
  final world = LiteRun.fromJson(frame)
    ..position = const Point(10, 12)
    ..enemies.clear()
    ..obstacles.clear()
    ..projectiles.clear()
    ..fauna.clear();
  world.enemies.add(LiteEnemy(
    _bodyId, LiteEnemyKind.slime, _origin, 80,
  )..cooldown = 30);
  return world;
}

void _tick(LiteRun world, double seconds, {Point<double>? move}) {
  for (var elapsed = 0.0; elapsed < seconds - 1e-8; elapsed += .025) {
    final fighter = world.coopFighter(_account)!;
    expect(world.setCoopControls(
      _account,
      move ?? const Point(0, 0),
      fighter.position + const Point(1, 0),
      attack: false,
    ), isTrue);
    world.step(min(.025, seconds - elapsed));
  }
}

LiteRun _restore(LiteRun world) => LiteRun.fromJson(
  jsonDecode(jsonEncode(world.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

void _possess(LiteRun world) {
  final fighter = world.coopFighter(_account)!;
  for (var press = 0; press < 6; press++) {
    expect(world.tapGhostPossession(fighter), isTrue);
  }
}

void main() {
  for (final (hero, battle) in [
    (LiteHero.evasore, 'ordinary battle'),
    (LiteHero.scostubandito, 'Bandit capture terrain'),
  ]) {
    test('a living guest body keeps $battle going when the Master falls', () {
      final world = _scene(hero: hero);
      _possess(world);
      final guest = world.coopFighter(_account)!;
      final arena = world.inputArena;
      final obser = guest.obser;
      world.enemies.add(
        LiteEnemy(801, LiteEnemyKind.slime, const Point(25, 12), 80)
          ..stunned = 30,
      );
      expect(world.biome, LiteBiome.campo);
      expect(guest.hp, 0);
      expect(world.canActAsFighter(guest), isTrue);
      world.projectiles.add(
        LiteProjectile(
          position: world.position,
          direction: const Point(1, 0),
          speed: 1,
          remaining: 1,
          damage: 1000,
          fromEnemy: true,
        ),
      );
      _tick(world, .025);
      expect(world.hostDown, isTrue);
      expect(world.finished, isFalse);
      expect(world.inBanditEscape, isFalse);
      expect(world.inputArena, arena);
      expect(world.downedCoopRemaining(), greaterThan(0));

      // Start close to the end of the rescue window in the restored run.
      final saved =
          jsonDecode(jsonEncode(world.toJson())) as Map<String, dynamic>;
      saved['downedCoop'] = {'0': .4};
      final resumed = LiteRun.fromJson(saved)..suspendCoopControls();
      final resumedGuest = resumed.coopFighter(_account)!;
      expect(resumed.downedCoopRemaining(), closeTo(.4, 1e-8));
      expect(resumedGuest.obser, obser);
      expect(resumedGuest.connected, isFalse);
      resumed.step(.025);
      expect(resumed.inputArena, arena);
      expect(resumed.finished, isFalse);
      final body = resumed.ghostPossessionStatus(resumedGuest)!;
      final beforeMove = resumedGuest.position;
      _tick(resumed, .2, move: const Point(1, 0));
      expect(resumedGuest.position.x, greaterThan(beforeMove.x));
      expect(resumed.downedCoopRemaining(), inExclusiveRange(0, .4));
      expect(
        resumed.ghostPossessionStatus(resumedGuest)?.targetId,
        body.targetId,
      );
      _tick(resumed, .25);
      expect(resumed.isGhost(), isTrue);
      expect(resumed.finished, isFalse);
      expect(resumedGuest.obser, obser);

      expect(resumed.tapGhostPossession(resumedGuest), isTrue);
      _tick(resumed, .025);
      if (hero == LiteHero.scostubandito) {
        expect(resumed.inBanditEscape, isTrue);
      } else {
        expect(resumed.dead, isTrue);
      }
    });
  }

  test('a controlled last enemy clears the arena and follows into Ristoro', () {
    var world = _scene();
    _possess(world);
    var ghost = world.coopFighter(_account)!;
    expect(world.enemies, isEmpty);
    expect(world.visibleFightBodies.single.kind, LiteEnemyKind.slime);
    expect(world.canActAsFighter(ghost), isTrue);
    _tick(world, .1);
    expect(world.stageClear, isTrue);
    expect(world.coopPortalOpen, isTrue);
    expect(world.awaitsRestHub, isTrue);
    final life = world.ghostPossessionStatus(ghost)!.bodyLife;

    world.position = world.portalPosition;
    ghost.position = world.portalPosition;
    expect(world.enterRestHub(), isTrue);
    _tick(world, 1.4);
    expect(world.ghostPossessionStatus(ghost)?.bodyLife, closeTo(life, 1e-6));
    final body = world.visibleFightBodies.singleWhere((enemy) => enemy.id == _bodyId);
    expect(ghost.position.distanceTo(body.position), lessThan(1e-6));
    world = _restore(world);
    ghost = world.coopFighter(_account)!;
    expect(world.restHub, isTrue);
    expect(world.ghostPossessionStatus(ghost)?.bodyLife, closeTo(life, 1e-6));
    expect(world.visibleFightBodies.any((enemy) => enemy.id == _bodyId), isTrue);

    world.position = world.portalPosition;
    expect(world.advance(), isTrue);
    _tick(world, .4);
    expect(world.stage, 6);
    expect(world.ghostPossessionStatus(ghost)?.bodyLife, closeTo(life - .4, .05));
    expect(world.enemies.any((enemy) => enemy.id == _bodyId), isFalse);
    expect(world.visibleFightBodies.any((enemy) => enemy.id == _bodyId), isTrue);
    expect(ghost.hp, 0);
  });

  test('one stabilized body survives checkout and a following floor', () {
    var world = _scene(soulEye: true);
    _possess(world);
    var ghost = world.coopFighter(_account)!;
    expect(world.stabilizeGhostBody(ghost), isTrue);
    expect(ghost.supply.soulEyeSpent, isTrue);
    _tick(world, .3);
    world.position = world.portalPosition;
    expect(world.enterRestHub(), isTrue);
    _tick(world, .1);
    world = _restore(world);
    ghost = world.coopFighter(_account)!;
    final before = world.ghostPossessionStatus(ghost)!;
    expect(before.bodyStabilized, isTrue);
    expect(ghost.supply.soulEyeSpent, isTrue);
    world.position = world.portalPosition;
    expect(world.advance(), isTrue);
    _tick(world, 1.4);
    final after = world.ghostPossessionStatus(ghost)!;
    expect(after.targetId, before.targetId);
    expect(after.bodyLife, before.bodyLife);
    expect(ghost.supply.hasSoulEye, isFalse);
    expect(world.canActAsFighter(ghost), isTrue);
  });
}
