import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const start = Point<double>(5.05, 11);
const mark = Point<double>(6.25, 11);

LiteRun _arena(int seed, LiteHero hero, {int rank = 3}) {
  final run = LiteRun(
    seed: seed,
    hero: hero,
    weapon: LiteWeapon.spadaScudo,
    biome: LiteBiome.campo,
    suspendedRoutes: false,
  )..position = start;
  run.obstacles.clear();
  run.fauna.clear();
  run.enemies
    ..clear()
    ..add(LiteEnemy(8000, LiteEnemyKind.slime, mark, 650)..cooldown = 120);
  return LiteRun.fromJson({
    ...run.toJson(),
    'powers': {'rintocco': rank},
  });
}

bool _strike(LiteRun run) {
  final victim = run.enemies.single;
  final before = victim.hp;
  expect(run.attack(victim.position), isTrue);
  for (var tick = 0; tick < 24 && victim.hp == before; tick++) {
    run.step(1 / 120);
  }
  expect(victim.hp, lessThan(before));
  return victim.stunned > 0;
}

void main() {
  test('tutti i PG hanno un grado e i S/A crescono meno dei B/C', () {
    const chancesByTier = {
      LiteHeroTier.s: [4, 7, 10],
      LiteHeroTier.a: [6, 11, 15],
      LiteHeroTier.b: [8, 14, 20],
      LiteHeroTier.c: [10, 17, 25],
    };
    expect(LiteHeroTier.values, orderedEquals(chancesByTier.keys));
    for (final hero in LiteHero.values) {
      final chances = chancesByTier[hero.balanceTier]!;
      expect(
        [for (var rank = 0; rank <= 4; rank++) hero.bellChance(rank)],
        orderedEquals([0, ...chances, chances.last]),
        reason: hero.name,
      );
    }
    expect(LiteHero.brigantePet.balanceTier, LiteHeroTier.s);
    expect(LiteHero.hires.balanceTier, LiteHeroTier.a);
    expect(LiteHero.moscaCampana.bellChance(3), 25);
    expect(LitePowerUp.rintocco.shared, isTrue);
    expect(
      LitePowerUp.rintocco.descriptionAt(3, hero: LiteHero.pyrel),
      startsWith('10%'),
    );
  });

  test(
    'i colpi veri possono stordire con il potere e il tempo viene salvato',
    () {
      LiteRun? landed;
      for (var seed = 1; seed <= 50 && landed == null; seed++) {
        expect(_strike(_arena(seed, LiteHero.guardiaSolare, rank: 0)), isFalse);
        final run = _arena(seed, LiteHero.guardiaSolare);
        if (_strike(run)) landed = run;
      }
      expect(landed, isNotNull);
      final instant = landed!;
      final target = instant.enemies.single;
      expect(target.stunned, inInclusiveRange(.50, .55));
      expect(
        instant.combatImpacts.any(
          (impact) => impact.target == LiteImpactTarget.bellResonance,
        ),
        isTrue,
      );
      final reload = LiteRun.fromJson(instant.toJson(includeEffects: true));
      final checkpoint = reload.toJson();
      expect(reload.enemies.single.stunned, closeTo(target.stunned, 1e-6));
      expect(
        (checkpoint['enemies'] as List).single['bellReadyAt'],
        greaterThan(reload.time + 1),
      );
      for (var tick = 0; tick < 76; tick++) {
        reload.step(1 / 120);
      }
      expect(reload.enemies.single.stunned, 0);
    },
  );

  test(
    'Luce e Ombra conservano la risonanza del personaggio nel proiettile',
    () {
      for (final kind in [LiteEnemyKind.luce, LiteEnemyKind.ombra]) {
        final run = _arena(24, LiteHero.evasore, rank: 0);
        final mirror = LiteMirrorBuild(
          hero: LiteHero.ashley,
          weapon: LiteWeapon.arco,
          slots: [],
          quantities: [],
          learned: {},
          oculum: 0,
          damage: 5,
          shield: 0,
          powers: {LitePowerUp.rintocco: 3},
        );
        run.enemies
          ..clear()
          ..add(
            LiteEnemy(8120, kind, const Point(9, 11), 500)
              ..attackTarget = start
              ..windup = .006
              ..mirror = mirror,
          );
        run.step(.01);
        final checkpoint = run.toJson(includeEffects: true);
        final shot = (checkpoint['projectiles'] as List)
            .where((entry) => entry['fromEnemy'] == true)
            .first;
        expect(shot['bellStrike'], [8120, 15]);
        final guest = LiteRun.fromJson(checkpoint);
        expect(guest.enemies.single.mirror!.powers[LitePowerUp.rintocco], 3);
        expect(
          (guest.toJson(includeEffects: true)['projectiles'] as List)
              .first['bellStrike'],
          [8120, 15],
        );
      }
    },
  );
}
