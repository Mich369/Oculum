import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _party(
  LiteHero host,
  List<LiteHero> guests, {
  LiteBiome area = LiteBiome.campo,
  int seed = 251,
}) {
  final run =
      LiteRun(
          seed: seed,
          hero: host,
          weapon: LiteWeapon.arco,
          difficulty: LiteDifficulty.difficile,
          biome: area,
          playerCount: guests.length + 1,
        )
        ..enemies.clear()
        ..fauna.clear()
        ..obstacles.clear()
        ..position = const Point(13, 6)
        ..obser = 100
        ..hp = 12;
  for (final (index, hero) in guests.indexed) {
    final account = 'guest-$index';
    expect(
      run.addCoopFighter(account, hero.name, hero, LiteWeapon.arco),
      isTrue,
    );
    final guest = run.coopFighter(account)!;
    guest.position = Point(14 + index * 3.0, 15);
    guest.hp = 12;
    guest.obser = 100;
    run.setCoopControls(
      account,
      const Point(0, 0),
      guest.position,
      attack: false,
    );
  }
  return run;
}

LiteProjectile _fatal(Point<double> at, {bool banditShot = false}) =>
    LiteProjectile(
      position: at,
      direction: const Point(1, 0),
      speed: 1,
      remaining: 4,
      damage: 900,
      fromEnemy: true,
      banditCapture: banditShot,
    );

void _fallTogether(LiteRun run, {bool banditShot = false}) {
  run.projectiles.addAll([
    _fatal(run.position, banditShot: banditShot),
    for (final guest in run.coopFighters)
      _fatal(guest.position, banditShot: banditShot),
  ]);
  run.step(.024);
}

LiteRun _reload(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

void main() {
  test(
    'any final hit captures a wiped Campo party with a connected bandit',
    () {
      final run = _party(LiteHero.duplicatore, [LiteHero.scostubandito]);
      final guest = run.coopFighter('guest-0')!;
      run.projectiles.add(_fatal(run.position));
      run.step(.024);
      expect(run.inBanditEscape, isFalse, reason: 'one player is still up');
      run.projectiles.add(_fatal(guest.position));
      run.step(.024);
      expect(run.inBanditEscape, isTrue);
      expect(run.banditEscapeRoom, 0);
      expect(run.hp, closeTo(run.maxHp * .25, 1e-8));
      expect(guest.hp, closeTo(guest.maxHp * .25, 1e-8));
      expect(run.obser, 40);
      expect(guest.obser, 100);
      expect(run.banditRopes(), 2);
      expect(run.banditRopes(guest), 1);
      expect(run.fightBanditRopes(), isTrue);
      final helperId = run.clones.singleWhere((clone) => clone.summoned).id;
      expect(run.banditRopes(), 1);
      final restored = _reload(run);
      final replica = restored.coopFighter('guest-0')!;
      expect(restored.obser, 40);
      expect(
        restored.clones.where((clone) => clone.id == helperId),
        hasLength(1),
      );
      expect(restored.fightBanditRopes(), isTrue);
      expect(restored.clones.where((clone) => clone.id == helperId), isEmpty);
      expect(restored.fightBanditRopes(), isFalse);
      expect(restored.fightBanditRopes(replica), isTrue);
      expect(restored.banditEscapeRoom, 1);
      expect(restored.banditRopes(replica), 0);
      expect(restored.clones.where((clone) => clone.id == helperId), isEmpty);
    },
  );

  for (final liberator in [
    LiteHero.granScostumato,
    LiteHero.vampiro,
    LiteHero.brigantePet,
  ]) {
    test('${liberator.name} frees every teammate in one R', () {
      final run = _party(LiteHero.scostubandito, [LiteHero.ashley, liberator]);
      _fallTogether(run);
      expect(run.banditEscapeRoom, 0);
      final ashley = run.coopFighter('guest-0')!;
      final guest = run.coopFighter('guest-1')!;
      expect(run.banditRopes(), 1);
      expect(run.banditRopes(ashley), 2);
      expect(run.fightBanditRopes(ashley), isTrue);
      expect(run.banditRopes(ashley), 1);
      expect(run.banditRopes(guest), 1);
      expect(run.fightBanditRopes(guest), isTrue);
      expect(run.banditEscapeRoom, 1);
      expect(run.banditRopes(), 0);
      expect(run.banditRopes(ashley), 0);
      expect(run.banditRopes(guest), 0);
    });
  }

  test(
    'Pyrel and a peaceful animal start free; an individual hunter has ropes',
    () {
      final peaceful = _party(LiteHero.scostubandito, [
        LiteHero.pyrel,
        LiteHero.pollo,
      ]);
      _fallTogether(peaceful);
      expect(peaceful.banditRopes(peaceful.coopFighter('guest-0')), 0);
      expect(peaceful.banditRopes(peaceful.coopFighter('guest-1')), 0);

      final setup = _party(LiteHero.scostubandito, [
        LiteHero.pollo,
        LiteHero.raganella,
      ]);
      final chicken = setup.coopFighter('guest-0')!;
      final frog = setup.coopFighter('guest-1')!;
      LiteRun removeBandits(
        LiteRun world,
        LiteCoopFighter owner,
        int n,
        LiteEnemyKind kind,
      ) {
        for (var i = 0; i < n; i++) {
          world.enemies.add(
            LiteEnemy(9000 + i, kind, owner.position + const Point(1.8, 0), 1),
          );
          world.projectiles.add(
            LiteProjectile(
              position: owner.position + const Point(1.75, 0),
              direction: const Point(1, 0),
              speed: 1,
              remaining: 4,
              damage: 15,
              fromEnemy: false,
              ownerCanHeal: false,
              sourceCloneId: owner.id,
            ),
          );
          world.step(.02);
        }
        return world;
      }

      removeBandits(setup, chicken, 2, LiteEnemyKind.scostubandito);
      removeBandits(setup, frog, 1, LiteEnemyKind.granScostumato);
      final hunting = _reload(setup);
      removeBandits(
        hunting,
        hunting.coopFighter('guest-0')!,
        1,
        LiteEnemyKind.scostubandito,
      );
      final credit = hunting.toJson()['banditHunt'] as Map;
      expect(credit['kills'], {
        'guest-0': [3, false],
        'guest-1': [0, true],
      });
      hunting.projectiles.clear();
      hunting.enemies.clear();
      for (final fallen in hunting.coopFighters) {
        fallen.hp = 0;
        hunting.setCoopControls(
          fallen.account,
          const Point(0, 0),
          fallen.position,
          attack: false,
        );
      }
      hunting.projectiles.add(_fatal(hunting.position));
      hunting.step(.02);
      expect(hunting.inBanditEscape, isTrue);
      expect(hunting.banditRopes(hunting.coopFighter('guest-0')), 5);
      expect(hunting.banditRopes(hunting.coopFighter('guest-1')), 5);
    },
  );

  test(
    'the token still has priority and a normal party needs the old bandit hit',
    () {
      final protected = _party(LiteHero.scostubandito, [LiteHero.duplicatore]);
      protected.supply.token = true;
      _fallTogether(protected);
      expect(protected.inBanditEscape, isFalse);
      expect(protected.dead, isFalse);

      final ordinary = _party(LiteHero.evasore, []);
      _fallTogether(ordinary);
      expect(ordinary.inBanditEscape, isFalse);
      expect(ordinary.dead, isTrue);
      final captured = _party(LiteHero.evasore, []);
      _fallTogether(captured, banditShot: true);
      expect(captured.inBanditEscape, isTrue);
      expect(captured.obser, 40);
    },
  );
}
