import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const hostSpot = Point<double>(5.05, 11);
const guardPost = Point<double>(7.05, 11);
const quietType = LiteEnemyKind.scostubandito;

LiteRun _stage({required bool coop}) {
  final run = LiteRun(
    seed: 251,
    hero: LiteHero.evasore,
    biome: LiteBiome.campo,
    weapon: LiteWeapon.spadaScudo,
    explorationRoutes: true,
    suspendedRoutes: false,
    playerCount: coop ? 2 : 1,
  )..position = hostSpot;
  run.obstacles.clear();
  run.fauna.clear();
  run.enemies
    ..clear()
    ..add(
      LiteEnemy(8000, quietType, guardPost, 3)
        ..guard = (LiteGuard(guardPost)..facing = const Point(1, 0))
        ..cooldown = 100,
    );
  return run;
}

void _step(LiteRun run, int frames) {
  for (var i = 0; i < frames; i++) {
    run.step(.016);
  }
}

void main() {
  test(
    'solo insegna il successivo incontro dopo una vera uccisione furtiva',
    () {
      final run = _stage(coop: false);
      final first = run.enemies.single;
      expect(run.attack(guardPost), isTrue);
      _step(run, 20);
      expect(first.hp, 0);
      expect(run.enemyLearnedTactics(first, 0, LiteObservedTactic.ambush), 0);
      final frame = run.toJson();
      expect(frame['enemyMemory'], isNotEmpty);

      final sequel = LiteRun.fromJson({...frame, 'stage': 1});
      sequel.obstacles.clear();
      final bush = sequel.concealmentBushes.first;
      final at = bush.center + const Point(3, 0);
      final veteran = LiteEnemy(8100, quietType, at, 130)
        ..guard = (LiteGuard(at)..facing = const Point(1, 0))
        ..cooldown = 100;
      sequel
        ..position = bush.center
        ..stageClear = false;
      sequel.enemies
        ..clear()
        ..add(veteran);
      expect(
        sequel.enemyLearnedTactics(veteran, 0, LiteObservedTactic.ambush),
        1,
      );
      _step(sequel, 4);
      expect(veteran.guard!.mode, LiteGuardMode.indaga);
      expect(veteran.guard!.target, bush.center);
      expect(veteran.attackTarget, isNull);
    },
  );

  test('in co-op la specie ricorda l’ospite che ha dato il colpo', () {
    final run = _stage(coop: true);
    final target = run.enemies.single;
    expect(
      run.addCoopFighter(
        'guest-bell',
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.spadaScudo,
      ),
      isTrue,
    );
    final guest = run.coopFighters.single;
    guest.position = const Point(9.05, 11);
    target.guard!.facing = const Point(-1, 0);
    run.position = hostSpot;
    run.setCoopControls(
      guest.account,
      const Point(0, 0),
      guardPost,
      attack: false,
      dodge: false,
    );
    _step(run, 1);
    run.setCoopControls(
      guest.account,
      const Point(0, 0),
      guardPost,
      attack: true,
      dodge: false,
    );
    _step(run, 32);
    expect(target.hp, 0);
    final frame = run.toJson(includeEffects: true);
    final sequel = LiteRun.fromJson({...frame, 'stage': 1});
    final familiar = LiteEnemy(9001, quietType, guardPost, 80);
    final stranger = LiteEnemy(9002, LiteEnemyKind.slime, guardPost, 80);
    expect(
      sequel.enemyLearnedTactics(familiar, 0, LiteObservedTactic.ambush),
      0,
    );
    final learned = LiteObservedTactic.values.where(
      (tactic) => sequel.enemyLearnedTactics(familiar, guest.id, tactic) == 1,
    );
    expect(learned, hasLength(1), reason: '${frame["enemyMemory"]}');
    expect(
      sequel.enemyLearnedTactics(stranger, guest.id, LiteObservedTactic.ambush),
      0,
    );
  });

  test('le ali ospitano nubi e coralli senza mettere ripari sull’atrio', () {
    final run = LiteRun(
      seed: 196,
      hero: LiteHero.evasore,
      biome: LiteBiome.dungeon,
      weapon: LiteWeapon.spadaScudo,
      explorationRoutes: true,
      suspendedRoutes: true,
    );
    expect(run.hasFloorWings, isTrue);
    final bushes = run.concealmentBushes;
    expect(bushes, hasLength(11));
    for (final fresh in bushes.skip(3)) {
      expect(run.inExplorationAtrium(fresh.center), isFalse);
      final sector = run.floorSectorAt(fresh.center);
      if (sector == LiteMapSector.alaAlta || sector == LiteMapSector.alaBassa) {
        expect(
          fresh.kind,
          run.floorWingTerrainAt(fresh.center) ==
                  LiteFloorWingTerrain.flyingIslands
              ? LiteBushKind.nuvola
              : LiteBushKind.corallo,
        );
      }
    }
    expect(
      LiteRun.fromJson(run.toJson()).concealmentBushes.map((bush) => bush.id),
      orderedEquals(bushes.map((bush) => bush.id)),
    );
  });
}
