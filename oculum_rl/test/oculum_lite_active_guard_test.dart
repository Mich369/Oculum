import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _arena({
  LiteDifficulty difficulty = LiteDifficulty.moltoFacile,
  int floor = 0,
  int playerCount = 1,
}) =>
    LiteRun(
        seed: 241,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        biome: LiteBiome.campo,
        difficulty: difficulty,
        playerCount: playerCount,
      )
      ..position = const Point(4, 11)
      ..stage = floor
      ..enemies.clear()
      ..fauna.clear()
      ..obstacles.clear();

void _shot(
  LiteRun run,
  Point<double> from,
  double damage, {
  bool hostile = false,
  double speed = 10,
  Point<double> direction = const Point(1, 0),
  LiteCoopFighter? guest,
}) {
  run.projectiles.add(
    LiteProjectile(
      position: from,
      direction: direction,
      speed: speed,
      remaining: 10,
      damage: damage,
      fromEnemy: hostile,
      ownerCanHeal: guest == null,
      sourceCloneId: guest?.id,
    ),
  );
}

void main() {
  test(
    'a boss can guard a visible guest shot using the authority simulation',
    () {
      final run = _arena(difficulty: LiteDifficulty.oculum, playerCount: 2);
      expect(
        run.addCoopFighter(
          'ospite',
          'Ospite',
          LiteHero.evasore,
          LiteWeapon.arco,
        ),
        isTrue,
      );
      final guest = run.coopFighter('ospite')!..position = const Point(4, 11);
      run.stage = 30;
      expect(
        run.setCoopControls(
          'ospite',
          const Point(0, 0),
          const Point(9, 11),
          attack: false,
        ),
        isTrue,
      );
      final boss = LiteEnemy(41, LiteEnemyKind.arconte, const Point(8, 11), 600)
        ..attackTarget = guest.position
        ..windup = 4;
      run.enemies.add(boss);
      _shot(run, guest.position, 130, guest: guest);
      run.step(.14);
      expect(boss.kind.boss, isTrue);
      expect(boss.blocking, isTrue);
      run.step(.23);
      expect(boss.hp, greaterThan(560));
      expect(boss.guardVisual?.broken, greaterThan(0));
    },
  );

  test('optional bandits close their guard faster against a visible shot', () {
    final run = LiteRun(
      seed: 204,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      biome: LiteBiome.campo,
      difficulty: LiteDifficulty.difficile,
      explorationRoutes: true,
      suspendedRoutes: true,
    );
    final center = run.explorationLandmarks
        .singleWhere(
          (site) => run.floorSectorAt(site.position) == LiteMapSector.corteEst,
        )
        .position;
    run.position = center;
    run.step(.015);
    final enemy = run.enemies.firstWhere(run.isFloorWingEnemy);
    run.enemies.removeWhere((other) => other.id != enemy.id);
    final post = center + const Point(3, 0);
    run.position = center - const Point(3, 0);
    enemy
      ..position = post
      ..hp = 200
      ..guard = (LiteGuard(post)
        ..mode = LiteGuardMode.allerta
        ..facing = const Point(-1, 0))
      ..attackTarget = run.position
      ..windup = 4;
    _shot(run, run.position, 130, speed: 18);
    run.step(.22);
    expect(enemy.blocking, isFalse);
    run.step(.04);
    expect(enemy.blocking, isTrue);
    expect(enemy.hp, 200);
  });

  test('an enemy cannot raise guard by reading an attacker behind cover', () {
    final run = _arena(difficulty: LiteDifficulty.oculum, floor: 32);
    final enemy =
        LiteEnemy(43, LiteEnemyKind.scostubandito, const Point(8, 11), 200)
          ..attackTarget = const Point(8, 12)
          ..windup = 4;
    run.enemies.add(enemy);
    run.obstacles.add(LiteObstacle(5, 9.5, .8, 3));
    // This projectile is already beyond the cover. The shooter is still hidden.
    _shot(run, const Point(6.4, 11), 40);
    run.step(.21);
    expect(enemy.hp, 160);
    expect(enemy.blocking, isFalse);
    expect(enemy.guardVisual, isNull);
  });

  test('host guard breaks on the exact final point and stuns once', () {
    final run = _arena()..setBlocking(true);
    _shot(run, run.position, 100, hostile: true);
    run.step(.01);
    expect(run.hp, run.maxHp);
    expect(run.blocking, isFalse);
    expect(run.blockResistance, 0);
    expect(run.guardVisual?.broken, closeTo(1, .02));
    final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(restored.guardVisual, run.guardVisual);
    expect(restored.attack(const Point(6, 11)), isFalse);
    final origin = restored.position;
    restored.step(.20, move: const Point(1, 0));
    expect(restored.position, origin);
    expect(restored.guardVisual?.broken, closeTo(.5, .04));
    _shot(restored, restored.position, 10, hostile: true);
    restored.step(.15);
    expect(restored.guardVisual?.broken, lessThan(.15));
    restored.step(.07, move: const Point(1, 0));
    expect(restored.position.x, greaterThan(origin.x));
    expect(restored.guardVisual, isNull);
  });

  test('guest F breaks and synchronizes its own resistance and stun', () {
    final run = _arena(playerCount: 2);
    expect(
      run.addCoopFighter(
        'ospite',
        'Ospite',
        LiteHero.ashley,
        LiteWeapon.spadaScudo,
      ),
      isTrue,
    );
    final guest = run.coopFighter('ospite')!..position = const Point(10, 11);
    expect(
      run.setCoopControls(
        'ospite',
        const Point(0, 0),
        const Point(12, 11),
        attack: false,
        block: true,
      ),
      isTrue,
    );
    _shot(run, guest.position, 160, hostile: true);
    run.step(.01);
    expect(guest.guardVisual?.broken, closeTo(1, .02));
    expect(guest.hp, guest.maxHp);
    expect(run.blockResistance, 100);
    expect(run.guardVisual, isNull);
    final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
    final mirror = restored.coopFighter('ospite')!;
    expect(mirror.guardVisual, guest.guardVisual);
    expect(
      restored.setCoopControls(
        'ospite',
        const Point(1, 0),
        const Point(12, 11),
        attack: true,
        block: true,
      ),
      isFalse,
    );
    restored.step(.20);
    expect(mirror.position, guest.position);
    expect(mirror.guardVisual?.broken, closeTo(.5, .04));
  });

  test('condition pulses and an unheld F do not cause guard break', () {
    final initial = _arena();
    final run = LiteRun.fromJson({
      ...initial.toJson(),
      'conditions': [
        ['corrosione', 1, 2.0, .005],
      ],
      'blockWear': [99, 0],
    })..setBlocking(true);
    run.step(.01);
    expect(run.hp, run.maxHp - 2);
    expect(run.blockResistance, 1);
    expect(run.guardVisual?.broken, 0);
    run.setBlocking(false);
    _shot(run, run.position, 10, hostile: true);
    run.step(.01);
    expect(run.guardVisual, isNull);
    expect(run.blockResistance, 1);
  });

  test(
    'progress and difficulty make an enemy react sooner to a visible shot',
    () {
      LiteEnemy target(LiteRun run) {
        final enemy =
            LiteEnemy(50, LiteEnemyKind.scostubandito, const Point(8, 11), 200)
              ..attackTarget = run.position
              ..windup = 4;
        run.enemies.add(enemy);
        _shot(run, run.position, 130);
        return enemy;
      }

      final start = _arena();
      final later = _arena(difficulty: LiteDifficulty.oculum, floor: 32);
      final novice = target(start);
      final seasoned = target(later);
      start.step(.14);
      later.step(.14);
      expect(novice.blocking, isFalse);
      expect(seasoned.blocking, isTrue);
      final resumed = LiteRun.fromJson(later.toJson(includeEffects: true));
      expect(resumed.enemies.single.guardVisual, seasoned.guardVisual);
      resumed.step(.22);
      expect(resumed.enemies.single.hp, 170);
      expect(resumed.enemies.single.guardVisual?.broken, greaterThan(.8));
      expect(resumed.enemies.single.windup, 0);
    },
  );

  test('a veteran pet guards faster and breaks independently of its owner', () {
    LiteClone addPet(LiteRun run) {
      final pet = LiteClone(
        const Point(5.48, 11),
        200,
        LiteWeapon.spadaScudo,
        id: 80,
        companion: LiteCompanion.lupoAlleato,
      );
      run.clones.add(pet);
      _shot(
        run,
        const Point(9.48, 11),
        130,
        hostile: true,
        direction: const Point(-1, 0),
      );
      return pet;
    }

    final noviceRun = _arena();
    final profile = _arena();
    final veteranRun = LiteRun.fromJson({...profile.toJson(), 'level': 21});
    final novice = addPet(noviceRun);
    final veteran = addPet(veteranRun);
    noviceRun.step(.14);
    veteranRun.step(.14);
    expect(veteran.level, greaterThan(novice.level));
    expect(novice.blocking, isFalse);
    expect(veteran.blocking, isTrue);
    expect(veteran.guardVisual?.resistance, 1);
    final life = veteran.hp;
    veteranRun.step(.23);
    expect(veteran.hp, closeTo(life - 30, .001));
    expect(veteran.guardVisual?.broken, greaterThan(.8));
    expect(veteranRun.blockResistance, 100);
    expect(veteranRun.guardVisual, isNull);
  });

  test(
    'Gambio raises a defensive guard without preparing a hostile strike',
    () {
      final run = _arena(difficulty: LiteDifficulty.oculum, floor: 32);
      run.enemies.add(
        LiteEnemy(40, LiteEnemyKind.slime, const Point(4, 5), 200),
      );
      final animal = LiteEnemy(
        42,
        LiteEnemyKind.gambio,
        const Point(8, 11),
        180,
      );
      run.fauna.add(animal);
      _shot(run, run.position, 60);
      run.step(.14);
      expect(animal.blocking, isTrue);
      expect(animal.attacking, isFalse);
      run.step(.23);
      expect(animal.hp, 180);
      expect(animal.guardVisual?.impact, greaterThan(0));
      final saved = (run.toJson()['fauna'] as List).single as Map;
      expect(saved['activeGuard']['wear'][0], closeTo(60, 2));
      expect(animal.attacking, isFalse);
    },
  );
}
