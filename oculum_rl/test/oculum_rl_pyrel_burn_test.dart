import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _burn = LiteCondition.ustione;

LiteRun _run({
  int seed = 251,
  int braci = 0,
  LiteHero hero = LiteHero.pyrel,
  LiteWeapon weapon = LiteWeapon.scettro,
  int players = 1,
}) {
  final draft =
      LiteRun(seed: seed, hero: hero, weapon: weapon, playerCount: players)
        ..position = const Point(8, 12)
        ..enemies.clear()
        ..obstacles.clear()
        ..fauna.clear();
  return LiteRun.fromJson(draft.toJson()..['powers'] = {'braci': braci});
}

LiteRun _restore(LiteRun run, {bool effects = false}) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: effects)))
      as Map<String, dynamic>,
);

void _for(LiteRun run, double seconds) {
  for (var i = 0; i < (seconds / .01).round(); i++) {
    run.step(.01);
  }
}

bool _ignites(LiteRun run) =>
    (run.toJson()['projectiles'] as List).single['ignites'] == true;

LiteProjectile _firstStaffShot(LiteRun run, {String? guest}) {
  final fighter = guest == null ? null : run.coopFighter(guest);
  final target =
      (fighter?.position ?? run.position) + const Point<double>(9, 0);
  if (guest == null) {
    expect(run.attack(target), isTrue);
  } else {
    expect(
      run.setCoopControls(guest, const Point(0, 0), target, attack: true),
      isTrue,
    );
  }
  for (var i = 0; run.projectiles.isEmpty && i < 90; i++) {
    run.step(.01);
  }
  return run.projectiles.single;
}

LiteProjectile _flame(
  Point<double> target, {
  bool ignites = true,
  bool hostile = false,
  double damage = 6,
}) => LiteProjectile(
  position: target - const Point(.17, 0),
  direction: const Point(1, 0),
  speed: 15,
  remaining: 1.1,
  damage: damage,
  magic: true,
  kind: LiteProjectileKind.fireball,
  ignites: ignites,
  fromEnemy: hostile,
);

void main() {
  test(
    'Pyrel launches the established flame from his starter staff in both seats',
    () {
      final solo = _run();
      final original = _firstStaffShot(solo);
      expect(original.kind, LiteProjectileKind.fireball);
      expect(original.origin, solo.position);
      expect(original.bounces, 0);
      expect(original.magic, isTrue);

      final host = _run(
        hero: LiteHero.evasore,
        weapon: LiteWeapon.guanti,
        players: 2,
      );
      host.addCoopFighter('pyrel', 'Pyrel', LiteHero.pyrel, LiteWeapon.scettro);
      final guest = host.coopFighter('pyrel')!..position = const Point(13, 12);
      final cooperative = _firstStaffShot(host, guest: 'pyrel');
      expect(cooperative.origin, guest.position);
      expect(cooperative.sourceCloneId, guest.id);
      expect(cooperative.kind, LiteProjectileKind.fireball);
      expect(cooperative.damage, closeTo(original.damage, 1e-6));
    },
  );

  test('fire upgrades increase ignition chance without changing the direct staff hit', () {
    var base = 0;
    var upgraded = 0;
    for (var seed = 251; seed < 379; seed++) {
      final normal = _run(seed: seed);
      final braci = _run(seed: seed, braci: 3);
      final plain = _firstStaffShot(normal);
      final fire = _firstStaffShot(braci);
      expect(fire.damage, plain.damage);
      if (_ignites(normal)) {
        base++;
        expect(_ignites(braci), isTrue);
      }
      if (_ignites(braci)) upgraded++;
      expect(_ignites(_restore(braci)), _ignites(braci));
    }
    expect(base, greaterThan(10));
    expect(upgraded, greaterThan(base));
    expect(upgraded, lessThan(90));
    expect(
      LitePowerUp.braci.descriptionAt(3, hero: LiteHero.pyrel),
      contains('15 punti percentuali'),
    );
  });

  test(
    'all four orbit points follow the fighter and fire only on engagement',
    () {
      final run = _run();
      final from = run.emberOrbit().toList();
      expect(from.toSet(), hasLength(4));
      const shift = Point<double>(2, 1);
      run.position += shift;
      final after = run.emberOrbit().toList();
      for (var i = 0; i < 4; i++) {
        expect(after[i].distanceTo(from[i] + shift), closeTo(0, 1e-7));
      }
      final foe =
          LiteEnemy(
              620,
              LiteEnemyKind.slime,
              run.position + const Point(5, 0),
              100,
            )
            ..guard = (LiteGuard(run.position + const Point(5, 0))
              ..facing = const Point(1, 0))
            ..cooldown = 100;
      run.enemies.add(foe);
      _for(run, .06);
      expect(run.projectiles, isEmpty);
      foe
        ..guard = null
        ..windup = 100
        ..attackTarget = run.position;
      for (var slot = 0; slot < 4; slot++) {
        for (var i = 0; run.projectiles.isEmpty && i < 80; i++) {
          run.step(.01);
        }
        final shot = run.projectiles.single;
        expect(shot.kind, LiteProjectileKind.fireball);
        expect(
          run.emberOrbit().elementAt(slot).distanceTo(shot.origin),
          closeTo(0, .02),
        );
        run.projectiles.clear();
      }
    },
  );

  test(
    'a landed burn pulses once per second and a refresh keeps the pulse clock',
    () {
      final run = _run(hero: LiteHero.evasore, weapon: LiteWeapon.guanti);
      final target = LiteEnemy(
        621,
        LiteEnemyKind.slime,
        const Point(22, 12),
        500,
      )..cooldown = 100;
      run.enemies.add(target);
      run.projectiles.add(_flame(target.position));
      run.step(.01);
      expect(target.hp, 494);
      expect(target.conditions.grade(_burn), 1);
      _for(run, .6);
      expect(target.hp, 494);
      run.projectiles.add(_flame(target.position));
      run.step(.01);
      expect(target.conditions.grade(_burn), 2);
      expect(target.hp, 488);

      for (final rebuilt in [_restore(run), _restore(run, effects: true)]) {
        final copy = rebuilt.enemies.single;
        _for(rebuilt, .41);
        expect(copy.hp, 482);
        _for(rebuilt, 2.05);
        expect(copy.hp, 470);
        _for(rebuilt, .65);
        expect(copy.conditions.grade(_burn), 0);
        expect(copy.hp, 470);
      }
    },
  );

  test(
    'ignition requires a successful hit and does not spill onto friendly pets',
    () {
      final host = _run(hero: LiteHero.evasore, weapon: LiteWeapon.guanti)
        ..shield = 100;
      final pet = LiteClone(
        const Point(11, 16),
        80,
        LiteWeapon.guanti,
        id: 622,
      );
      host.clones.add(pet);
      host.projectiles.addAll([
        _flame(host.position, hostile: true),
        _flame(pet.position),
      ]);
      host.step(.01);
      expect(host.shield, 94);
      expect(host.conditions.grade(_burn), 0);
      expect(pet.conditions.grade(_burn), 0);
      host.projectiles.clear();
      host.projectiles.add(_flame(pet.position, hostile: true));
      host.step(.01);
      expect(pet.conditions.grade(_burn), 1);
      expect(pet.hp, 74);
      for (var tick = 0; tick < 302; tick++) {
        // Keep the test isolated from the automatic Campo boss encounter.
        host.enemies.clear();
        host.projectiles.clear();
        host.step(.01);
      }
      expect(pet.hp, 71);
      expect(pet.conditions.grade(_burn), 0);
    },
  );

  test('ordinary fireballs cannot ignite without the Pyrel roll', () {
    final run = _run(hero: LiteHero.evasore, weapon: LiteWeapon.guanti);
    final target = LiteEnemy(623, LiteEnemyKind.slime, const Point(22, 12), 100)
      ..cooldown = 100;
    run.enemies.add(target);
    run.projectiles.add(_flame(target.position, ignites: false));
    run.step(.01);
    expect(target.hp, 94);
    expect(target.conditions.grade(_burn), 0);
    _for(run, 3.02);
    expect(target.hp, 94);
  });

  test('both shared conditions coexist with capped grade III fire damage', () {
    final run = _run(hero: LiteHero.evasore, weapon: LiteWeapon.guanti);
    final target = LiteEnemy(625, LiteEnemyKind.slime, const Point(22, 12), 500)
      ..cooldown = 100;
    run.enemies.add(target);
    for (var hit = 0; hit < 4; hit++) {
      run.projectiles.add(_flame(target.position));
      run.step(.01);
    }
    run.projectiles.add(
      LiteProjectile(
        position: target.position - const Point(.17, 0),
        direction: const Point(1, 0),
        speed: 15,
        remaining: 1.1,
        damage: 6,
        kind: LiteProjectileKind.plagueDart,
      ),
    );
    run.step(.01);
    final checkpoint = _restore(run);
    final copy = checkpoint.enemies.single;
    expect(copy.hp, 470);
    expect(copy.conditions.grade(_burn), 3);
    expect(copy.conditions.grade(LiteCondition.avvelenato), 1);
    _for(checkpoint, 1.04);
    expect(copy.hp, 458);
    _for(checkpoint, 2.04);
    expect(copy.hp, 434);
    expect(copy.conditions.grade(_burn), 0);
    expect(copy.conditions.grade(LiteCondition.avvelenato), 0);
  });

  test('a burn deferred by Pocket Watch survives a checkpoint', () {
    final model = _run(hero: LiteHero.evasore, weapon: LiteWeapon.guanti);
    final target = LiteEnemy(626, LiteEnemyKind.slime, const Point(22, 12), 120)
      ..cooldown = 100;
    model.enemies.add(target);
    final pending = LiteRun.fromJson(
      model.toJson()..['pocketWatch'] = {'remaining': .15, 'frozenAt': 0},
    );
    pending.projectiles.add(_flame(pending.enemies.single.position));
    pending.step(.01);
    expect(pending.enemies.single.hp, 120);
    expect(pending.enemies.single.conditions.grade(_burn), 0);
    final checkpoint = _restore(pending);
    _for(checkpoint, .17);
    expect(checkpoint.enemies.single.hp, 114);
    expect(checkpoint.enemies.single.conditions.grade(_burn), 1);
  });

  test(
    'burn damage can defeat a monster and does not pay the reward twice',
    () {
      final run = _run(hero: LiteHero.evasore, weapon: LiteWeapon.guanti);
      final target = LiteEnemy(624, LiteEnemyKind.slime, const Point(22, 12), 7)
        ..cooldown = 100;
      run.enemies.add(target);
      final before = run.exp;
      run.projectiles.add(_flame(target.position));
      run.step(.01);
      expect(target.hp, 1);
      expect(run.exp, before);
      final recovered = _restore(run);
      _for(recovered, 1.02);
      expect(recovered.exp, greaterThan(before));
      final after = recovered.exp;
      _for(recovered, 2.08);
      expect(recovered.exp, after);
    },
  );
}
