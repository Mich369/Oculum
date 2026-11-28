import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _origin = Point<double>(14, 10);
const _east = Point<double>(1, 0);

LiteRun _arena(LiteHero hero, {int players = 1}) =>
    LiteRun(
        seed: 8636,
        hero: hero,
        weapon: LiteWeapon.spadaScudo,
        biome: LiteBiome.dungeon,
        playerCount: players,
      )
      ..position = _origin
      ..enemies.clear()
      ..fauna.clear()
      ..obstacles.clear()
      ..loot.clear();

void main() {
  test('Pustryth casts three lanes and only hostile targets are slowed', () {
    final run = _arena(LiteHero.pustryth);
    final victim = LiteEnemy(
      3601,
      LiteEnemyKind.slime,
      _origin + _east * 3,
      300,
    )..cooldown = 10;
    final offLane = LiteEnemy(
      3602,
      LiteEnemyKind.slime,
      _origin + const Point<double>(2.5, -.92),
      300,
    )..cooldown = 10;
    run.enemies.addAll([victim, offLane]);

    expect(run.weapon, LiteWeapon.armamentoNaturale);
    expect(run.useWeaponArt(victim.position), isFalse);
    expect(run.special(victim.position), isTrue);
    expect(victim.hp, lessThan(victim.maxHp));
    expect(offLane.hp, offLane.maxHp);
    expect(run.projectiles, isEmpty);
    final webs = run.groundShots.where((floor) => floor.miasma).toList();
    expect(webs, hasLength(3));
    final point = webs[1].position;
    expect(run.terrainSpeedAt(point, enemy: true), .46);
    expect(run.terrainSpeedAt(point, enemy: false), greaterThan(.46));

    final snapshot = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(snapshot.groundShots.where((floor) => floor.miasma), hasLength(3));
    expect(snapshot.terrainSpeedAt(point, enemy: true), .46);
    expect(
      snapshot.combatImpacts.where(
        (hit) => hit.target == LiteImpactTarget.bestiaryCast,
      ),
      hasLength(3),
    );
  });

  test(
    'Pustryth signals the same three marked lanes before dealing damage',
    () {
      final run = _arena(LiteHero.evasore);
      final spider = LiteEnemy(
        3603,
        LiteEnemyKind.pustryth,
        _origin - _east * 3,
        LiteEnemyKind.pustryth.health.toDouble(),
      )..cooldown = 0;
      run.enemies.add(spider);

      final previousHp = run.hp;
      run.step(.025);
      expect(spider.windup, closeTo(litePustrythWindup, .025));
      expect(run.pustrythWarningEnds(spider), hasLength(3));
      expect(run.hp, previousHp);
      expect(run.groundShots, isEmpty);
      for (var tick = 0; tick < 30; tick++) {
        run.step(.025);
      }
      expect(run.hp, lessThan(previousHp));
      expect(run.groundShots.where((floor) => floor.miasma), hasLength(3));
      expect(
        run.terrainSpeedAt(run.groundShots[1].position, enemy: false),
        .46,
      );
    },
  );

  test('a guest who defeats Pustryth owns the unlock after reloading', () {
    final run = _arena(LiteHero.evasore, players: 2);
    run.addCoopFighter(
      'pustryth-qa',
      'Ospite',
      LiteHero.evasore,
      LiteWeapon.spadaScudo,
    );
    final guest = run.coopFighter('pustryth-qa')!
      ..position = const Point<double>(13, 14)
      ..cooldown = 0;
    final spider = LiteEnemy(
      3604,
      LiteEnemyKind.pustryth,
      guest.position + _east * 1.8,
      1,
    )..cooldown = 10;
    run.enemies.add(spider);

    expect(
      run.setCoopControls(
        'pustryth-qa',
        const Point<double>(0, 0),
        spider.position,
        attack: true,
      ),
      isTrue,
    );
    run.step(.08);
    final saved = LiteRun.fromJson(run.toJson());
    expect(
      saved.unlockedHeroesFor(run.hero),
      isNot(contains(LiteHero.pustryth)),
    );
    expect(
      saved.unlockedHeroesFor(guest.hero, guestAccount: 'pustryth-qa'),
      contains(LiteHero.pustryth),
    );
  });
}
