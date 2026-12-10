import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _directionWorld() =>
    LiteRun(
        seed: 251,
        hero: LiteHero.luce,
        weapon: LiteWeapon.piccaOssidiana,
        playerCount: 2,
        explorationRoutes: false,
        suspendedRoutes: false,
      )
      ..stageClear = true
      ..enemies.clear()
      ..obstacles.clear()
      ..fauna.clear()
      ..position = const Point(13, 6);

void main() {
  test('all octants survive other heroes and weapons through the frame', () {
    for (final octant in LiteActorFacing.values) {
      final world = _directionWorld();
      expect(
        world.addCoopFighter(
          'ospite',
          'Ospite',
          LiteHero.ombra,
          LiteWeapon.doppieLame,
        ),
        isTrue,
      );
      final guest = world.coopFighters.single..position = const Point(16, 6);
      final opposite = LiteActorFacing.values[(octant.index + 4) % 8];
      expect(
        world.setCoopControls(
          'ospite',
          opposite.direction,
          const Point(25, 6),
          attack: false,
        ),
        isTrue,
      );
      world.step(.16, move: octant.direction, walk: true);
      expect(world.stride.movingFacing, octant);
      expect(guest.stride.movingFacing, opposite);
      final wire = world.toJson(includeEffects: true);
      final received = LiteRun.fromJson(wire);
      expect(received.stride.movingFacing, octant);
      expect(received.coopFighters.single.stride.movingFacing, opposite);
      expect(wire['f'], octant.index);
      expect((wire['stride'] as List), hasLength(3));
      expect(world.toJson().containsKey('strideFacing'), isFalse);
    }
  });

  test(
    'mobs, fauna and companions retain their diagonal stride on the wire',
    () {
      final world = _directionWorld()
        ..stageClear = false
        ..position = const Point(15, 15);
      final mob = LiteEnemy(700, LiteEnemyKind.slime, const Point(18, 12), 200)
        ..cooldown = 100;
      final animal = LiteEnemy(
        702,
        LiteEnemyKind.gambio,
        const Point(12.5, 12.5),
        200,
      );
      final follower = LiteClone(
        const Point(21, 21),
        80,
        LiteWeapon.guanti,
        id: 701,
        companion: LiteCompanion.vedetta,
      );
      world.enemies.add(mob);
      world.fauna.add(animal);
      world.clones.add(follower);
      for (var tick = 0; tick < 3; tick++) {
        world.step(.10);
      }

      expect(mob.stride.movingFacing, LiteActorFacing.southWest);
      expect(animal.stride.movingFacing, LiteActorFacing.southEast);
      expect(follower.stride.movingFacing, LiteActorFacing.northWest);
      final snapshot = world.toJson(includeEffects: true);
      final received = LiteRun.fromJson(snapshot);
      expect(
        received.enemies.single.stride.movingFacing,
        LiteActorFacing.southWest,
      );
      expect(
        received.fauna.single.stride.movingFacing,
        LiteActorFacing.southEast,
      );
      expect(
        received.clones.single.stride.movingFacing,
        LiteActorFacing.northWest,
      );

      final cloneFrame = (snapshot['clones'] as List).single as Map;
      cloneFrame['capturedMonster'] = {'kind': 'slime'};
      final captured = LiteRun.fromJson(snapshot).clones.single;
      final visual = captured.capturedMonster!.visualActor(captured);
      expect(visual.stride.movingFacing, LiteActorFacing.northWest);

      (snapshot['enemies'] as List).single.remove('f');
      (snapshot['fauna'] as List).single.remove('f');
      (snapshot['clones'] as List).single.remove('f');
      final legacy = LiteRun.fromJson(snapshot);
      for (final stride in [
        legacy.enemies.single.stride,
        legacy.fauna.single.stride,
        legacy.clones.single.stride,
      ]) {
        expect(stride.movingFacing, isNull);
        expect(stride.speed, greaterThan(0));
      }
    },
  );
  test('Evasore stride directions follow displacement through co-op frames', () {
    final run = LiteRun(
      seed: 251,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      playerCount: 2,
    )
      ..stageClear = true
      ..enemies.clear()
      ..obstacles.clear()
      ..fauna.clear()
      ..position = const Point(13, 6);
    run.lookAt(const Point(26, 6));
    expect(
      run.addCoopFighter('ospite', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    final guest = run.coopFighters.single..position = const Point(16, 6);
    expect(
      run.setCoopControls(
        guest.account,
        const Point(-.7071, .7071),
        const Point(25, 6),
        attack: false,
        slow: true,
      ),
      isTrue,
    );
    run.step(.16, move: const Point(0, -1), walk: true);
    expect(LiteActorFacing.fromDirection(run.aim), LiteActorFacing.east);
    expect(LiteActorFacing.fromDirection(guest.aim), LiteActorFacing.east);
    expect(run.stride.movingFacing, LiteActorFacing.north);
    expect(guest.stride.movingFacing, LiteActorFacing.southWest);
    expect(run.toJson().containsKey('strideFacing'), isFalse);

    final snapshot = run.toJson(includeEffects: true);
    final fighter = (snapshot['fighters'] as List).single as Map;
    expect(snapshot['strideFacing'], LiteActorFacing.north.index);
    expect(fighter['strideFacing'], LiteActorFacing.southWest.index);
    final received = LiteRun.fromJson(snapshot);
    expect(received.stride.movingFacing, LiteActorFacing.north);
    expect(received.coopFighters.single.stride.movingFacing, LiteActorFacing.southWest);

    snapshot['strideFacing'] = -1;
    fighter.remove('strideFacing');
    final legacy = LiteRun.fromJson(snapshot);
    expect(legacy.stride.movingFacing, isNull);
    expect(legacy.coopFighters.single.stride.movingFacing, isNull);
    expect(legacy.stride.speed, greaterThan(0));
  });

  test('snapshot keeps host and guest gait when their speeds overlap', () {
    final run =
        LiteRun(
            seed: 251,
            hero: LiteHero.luce,
            weapon: LiteWeapon.piccaOssidiana,
            playerCount: 2,
          )
          ..stageClear = true
          ..enemies.clear()
          ..obstacles.clear()
          ..fauna.clear()
          ..position = const Point(13, 6);
    expect(
      run.addCoopFighter(
        'ombra',
        'Ombra',
        LiteHero.ombra,
        LiteWeapon.doppieLame,
      ),
      isTrue,
    );
    run.coopFighters.single.position = const Point(16, 6);
    expect(
      run.setCoopControls(
        'ombra',
        const Point(1, 0),
        const Point(25, 6),
        attack: false,
      ),
      isTrue,
    );
    run.step(.16, move: const Point(1, 0), walk: true);
    final snapshot = run.toJson(includeEffects: true);
    final guest = (snapshot['fighters'] as List).single as Map<String, Object?>;
    expect(snapshot['strideWalking'], isTrue);
    expect(guest['strideWalking'], isFalse);
    final guestStride = guest['stride'] as List;
    guestStride[2] = run.stride.speed;
    final received = LiteRun.fromJson(snapshot);
    expect(received.stride.walking, isTrue);
    expect(received.coopFighters.single.stride.walking, isFalse);
    expect(received.coopFighters.single.stride.speed, received.stride.speed);

    snapshot.remove('strideWalking');
    guest.remove('strideWalking');
    final legacy = LiteRun.fromJson(snapshot);
    expect(legacy.stride.walking, isNull);
    expect(legacy.coopFighters.single.stride.walking, isNull);
    expect(legacy.stride.speed, greaterThan(0));
    expect(legacy.coopFighters.single.stride.speed, legacy.stride.speed);
  });
}
