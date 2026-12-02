import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _poison = LiteCondition.avvelenato;
const _corrosion = LiteCondition.corrosione;

LiteRun _run({
  LiteHero hero = LiteHero.curatorePeste,
  LiteWeapon weapon = LiteWeapon.scettro,
  int players = 1,
}) => LiteRun(seed: 251, hero: hero, weapon: weapon, playerCount: players)
  ..position = const Point(8, 12)
  ..enemies.clear()
  ..obstacles.clear()
  ..fauna.clear();

LiteRun _restore(LiteRun run, {bool effects = false}) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: effects)))
      as Map<String, dynamic>,
);

void _for(
  LiteRun run,
  double seconds, {
  Point<double> move = const Point(0, 0),
}) {
  final ticks = (seconds / .01).round();
  for (var i = 0; i < ticks; i++) {
    run.step(.01, move: move);
  }
}

LiteProjectile _dart(
  Point<double> target, {
  bool hostile = false,
  bool acidic = false,
  double damage = 6,
}) => LiteProjectile(
  position: target - const Point(.17, 0),
  direction: const Point(1, 0),
  speed: 15,
  remaining: 1,
  damage: damage,
  magic: true,
  fromEnemy: hostile,
  kind: acidic
      ? LiteProjectileKind.plagueAcidDart
      : LiteProjectileKind.plagueDart,
);

void main() {
  test('the base staff fires one poison dart only for the Plague Doctor', () {
    for (final hero in [LiteHero.curatorePeste, LiteHero.veyrth]) {
      final run = _run(hero: hero);
      expect(run.attack(run.position + const Point(9, 0)), isTrue);
      for (var i = 0; run.projectiles.isEmpty && i < 120; i++) {
        run.step(.01);
      }
      expect(run.projectiles, hasLength(1));
      expect(
        run.projectiles.single.kind,
        hero == LiteHero.curatorePeste
            ? LiteProjectileKind.plagueDart
            : LiteProjectileKind.normal,
      );
      expect(
        _restore(run).projectiles.single.kind,
        run.projectiles.single.kind,
      );
    }
    final variant = _run()
      ..ownedWeapons.add(LiteWeapon.vergaCorvina)
      ..weapon = LiteWeapon.vergaCorvina;
    expect(variant.attack(variant.position + const Point(9, 0)), isTrue);
    for (var i = 0; variant.projectiles.isEmpty && i < 120; i++) {
      variant.step(.01);
    }
    expect(variant.projectiles.single.kind, LiteProjectileKind.inkEmber);
  });

  test('a guest Plague Doctor fires the same single dart', () {
    final run = _run(hero: LiteHero.evasore, players: 2);
    run.addCoopFighter(
      'medico',
      'Medico',
      LiteHero.curatorePeste,
      LiteWeapon.scettro,
    );
    final guest = run.coopFighters.single..position = run.position;
    run.setCoopControls(
      'medico',
      const Point(0, 0),
      guest.position + const Point(9, 0),
      attack: true,
    );
    for (var i = 0; run.projectiles.isEmpty && i < 110; i++) {
      run.step(.01);
    }
    expect(run.projectiles.single.kind, LiteProjectileKind.plagueDart);
    expect(run.projectiles.single.sourceCloneId, guest.id);
  });

  for (final asGuest in [false, true]) {
    test(
      'Tempra III adds acid to a real ${asGuest ? 'guest' : 'solo'} staff attack',
      () {
        for (final rank in [2, 3, 4]) {
          final run = asGuest
              ? _run(
                  hero: LiteHero.evasore,
                  weapon: LiteWeapon.guanti,
                  players: 2,
                )
              : _run();
          LiteCoopFighter? guest;
          if (asGuest) {
            expect(
              run.addCoopFighter(
                'medico',
                'Medico',
                LiteHero.curatorePeste,
                LiteWeapon.scettro,
              ),
              isTrue,
            );
            guest = run.coopFighters.single
              ..position = run.position
              ..obser = 200
              ..ascensionDust = rank;
          }
          run
            ..restHub = true
            ..obser = 200
            ..ascensionDust = rank;
          for (var level = 0; level < rank; level++) {
            expect(
              run.buyRestItem(LiteRestItem.tempra, fighter: guest),
              isTrue,
            );
            expect(
              run.message.contains('Dardo corrosivo sbloccato'),
              level == 2,
            );
          }
          expect(
            (guest?.supply ?? run.supply).forgeRank(LiteWeapon.scettro),
            rank,
          );
          run.restHub = false;
          final enemy =
              LiteEnemy(603, LiteEnemyKind.slime, const Point(14, 12), 200)
                // Isolate a landed hit while the enemy cannot raise Guard.
                ..stunned = .9
                ..cooldown = 100;
          run.enemies.add(enemy);

          if (guest == null) {
            expect(run.attack(enemy.position), isTrue);
          } else {
            expect(
              run.setCoopControls(
                'medico',
                const Point(0, 0),
                enemy.position,
                attack: true,
              ),
              isTrue,
            );
          }
          for (var tick = 0; run.projectiles.isEmpty && tick < 120; tick++) {
            run.step(.01);
          }
          final dart = run.projectiles.single;
          final acidic = rank >= 3;
          expect(
            dart.kind,
            acidic
                ? LiteProjectileKind.plagueAcidDart
                : LiteProjectileKind.plagueDart,
          );
          expect(dart.sourceCloneId, guest?.id);
          expect(_restore(run).projectiles.single.kind, dart.kind);
          if (guest != null) {
            run.setCoopControls(
              'medico',
              const Point(0, 0),
              enemy.position,
              attack: false,
            );
          }
          for (var tick = 0; enemy.hp == 200 && tick < 100; tick++) {
            run.step(.01);
          }
          expect(run.projectiles, isEmpty);
          final onImpact = 200 - dart.damage;
          expect(enemy.hp, closeTo(onImpact, 1e-8));
          expect(enemy.conditions.remaining(_poison), closeTo(3, .01));
          expect(enemy.conditions.grade(_corrosion), acidic ? 1 : 0);

          for (final restored in [
            _restore(run),
            _restore(run, effects: true),
          ]) {
            final target = restored.enemies.single..erratoWard = 50;
            // Keep the passive Staff shock out of the corrosion measurement.
            restored.position = const Point(3, 3);
            restored.coopFighters.firstOrNull?.position = restored.position;
            _for(restored, .99);
            expect(target.hp, closeTo(onImpact, 1e-8));
            _for(restored, .02);
            expect(target.hp, closeTo(onImpact - (acidic ? 2 : 0), 1e-8));
            _for(restored, 2.01);
            expect(target.hp, closeTo(onImpact - (acidic ? 6 : 0), 1e-8));
            expect(target.erratoWard, 50);
            expect(target.conditions.grade(_poison), 0);
            expect(target.conditions.grade(_corrosion), 0);
          }
        }
      },
    );
  }

  test('a distant acid dart can be guarded while a close dart lands', () {
    for (final distance in [6.0, 3.1]) {
      final run = _run()
        ..restHub = true
        ..obser = 200
        ..ascensionDust = 3;
      for (var level = 0; level < 3; level++) {
        expect(run.buyRestItem(LiteRestItem.tempra), isTrue);
      }
      run.restHub = false;
      final enemy =
          LiteEnemy(
              603,
              LiteEnemyKind.slime,
              run.position + Point(distance, 0),
              200,
            )
            ..attackTarget = run.position
            ..windup = 1.1
            ..cooldown = 30;
      run.enemies.add(enemy);
      expect(run.attack(enemy.position), isTrue);
      final dart = run.projectiles.single;
      expect(dart.kind, LiteProjectileKind.plagueAcidDart);
      var guardedImpact = false;
      for (var tick = 0; tick < 120 && run.projectiles.isNotEmpty; tick++) {
        run.step(.005);
        guardedImpact |= (enemy.guardVisual?.impact ?? 0) > 0;
      }
      expect(run.projectiles, isEmpty);
      final guarded = distance == 6;
      expect(guardedImpact, guarded);
      expect(enemy.hp, closeTo(guarded ? 200 : 200 - dart.damage, 1e-8));
      expect(enemy.conditions.grade(_poison), guarded ? 0 : 1);
      expect(enemy.conditions.grade(_corrosion), guarded ? 0 : 1);
    }
  });

  test(
    'landed poison caps at grade III, persists and has no damage over time',
    () {
      final run = _run(weapon: LiteWeapon.guanti);
      final enemy = LiteEnemy(
        601,
        LiteEnemyKind.slime,
        const Point(19, 12),
        120,
      )..cooldown = 30;
      run.enemies.add(enemy);
      for (var hit = 1; hit <= 4; hit++) {
        run.projectiles.add(_dart(enemy.position));
        run.step(.01);
        expect(enemy.conditions.grade(_poison), min(hit, 3));
        expect(enemy.conditions.remaining(_poison), closeTo(3, .02));
      }
      expect(enemy.hp, 96);
      final checkpoint = _restore(run);
      final replica = _restore(run, effects: true);
      expect(
        replica.enemies.single.conditions.remaining(_poison),
        checkpoint.enemies.single.conditions.remaining(_poison),
      );
      final copy = checkpoint.enemies.single;
      final hp = copy.hp;
      _for(checkpoint, 2.8);
      expect(copy.conditions.grade(_poison), 3);
      expect(copy.conditions.remaining(_poison), closeTo(.2, .03));
      _for(checkpoint, .25);
      expect(copy.conditions.grade(_poison), 0);
      expect(copy.hp, hp);
    },
  );

  test('a poisoned fighter moves at the corresponding graded pace', () {
    final run = _run(hero: LiteHero.assassino, weapon: LiteWeapon.guanti);
    final neutral = _restore(run);
    run.projectiles.add(_dart(run.position, hostile: true));
    run.step(.01);
    expect(run.conditions.grade(_poison), 1);
    final before = run.position;
    final direction = const Point<double>(1, 0);
    _for(run, .4, move: direction);
    _for(neutral, .4, move: direction);
    expect(
      run.position.distanceTo(before) / neutral.position.distanceTo(before),
      closeTo(.9, 1e-6),
    );
  });

  test('a hostile copied staff casts the same poison dart', () {
    final run = _run(hero: LiteHero.evasore, weapon: LiteWeapon.guanti);
    final mirror = LiteEnemy(601, LiteEnemyKind.ombra, const Point(12, 12), 120)
      ..mirror = LiteMirrorBuild(
        hero: LiteHero.curatorePeste,
        weapon: LiteWeapon.scettro,
        slots: [],
        quantities: [],
        learned: {},
        damage: 8,
        oculum: 0,
        shield: 0,
        powers: {},
      )
      ..windup = .02
      ..cooldown = 30
      ..attackTarget = run.position;
    run.enemies.add(mirror);
    _for(run, .06);
    expect(run.projectiles.single.kind, LiteProjectileKind.plagueDart);
    expect(run.projectiles.single.fromEnemy, isTrue);
    _for(run, .34);
    expect(run.conditions.grade(_poison), 1);
    expect(_restore(run).conditions.grade(_poison), 1);
  });

  test('a hostile copy retains the Plague Doctor’s Tempra III', () {
    final run = _run(hero: LiteHero.evasore, weapon: LiteWeapon.guanti);
    run.enemies.add(
      LiteEnemy(605, LiteEnemyKind.ombra, const Point(12, 12), 120)
        ..mirror = LiteMirrorBuild(
          hero: LiteHero.curatorePeste,
          weapon: LiteWeapon.scettro,
          slots: [],
          quantities: [],
          learned: {},
          damage: 8,
          oculum: 0,
          shield: 0,
          powers: {},
          forgeRank: 3,
        )
        ..windup = .02
        ..cooldown = 30
        ..attackTarget = run.position,
    );
    _for(run, .06);
    expect(run.projectiles.single.kind, LiteProjectileKind.plagueAcidDart);
    expect(run.projectiles.single.fromEnemy, isTrue);
    _for(run, .34);
    expect(run.conditions.grade(_poison), 1);
    expect(run.conditions.grade(_corrosion), 1);
  });

  test('enemy darts apply to pets and guests, with checkpoint parity and no friendly fire', () {
    final run = _run(
      hero: LiteHero.evasore,
      weapon: LiteWeapon.guanti,
      players: 2,
    );
    run.addCoopFighter('ally', 'Ospite', LiteHero.evasore, LiteWeapon.guanti);
    final guest = run.coopFighters.single..position = const Point(13, 12);
    run.setCoopControls(
      'ally',
      const Point(0, 0),
      guest.position,
      attack: false,
    );
    final pet = LiteClone(const Point(11, 16), 60, LiteWeapon.guanti, id: 602);
    run.clones.add(pet);
    run.projectiles.addAll([_dart(guest.position), _dart(pet.position)]);
    run.step(.01);
    expect(guest.conditions.grade(_poison), 0);
    expect(pet.conditions.grade(_poison), 0);
    run.projectiles.clear();
    run.projectiles.addAll([
      _dart(guest.position, hostile: true),
      _dart(pet.position, hostile: true),
    ]);
    run.step(.01);
    expect(guest.conditions.grade(_poison), 1);
    expect(pet.conditions.grade(_poison), 1);
    for (final restored in [_restore(run), _restore(run, effects: true)]) {
      expect(restored.coopFighters.single.conditions.grade(_poison), 1);
      expect(restored.clones.single.conditions.grade(_poison), 1);
      _for(restored, 3.01);
      expect(restored.coopFighters.single.conditions.grade(_poison), 0);
      expect(restored.clones.single.conditions.grade(_poison), 0);
    }
  });

  test('shields, intangibility and lethal hits intercept or clear poison', () {
    final host = _run(hero: LiteHero.evasore)..shield = 100;
    host.projectiles.add(_dart(host.position, hostile: true));
    host.step(.01);
    expect(host.shield, 94);
    expect(host.conditions.grade(_poison), 0);

    final enemy = LiteEnemy(601, LiteEnemyKind.slime, const Point(19, 12), 120)
      ..cooldown = 30
      ..clashRemaining = .6;
    host.enemies.add(enemy);
    host.projectiles.add(_dart(enemy.position));
    host.step(.01);
    expect(enemy.hp, 120);
    expect(enemy.conditions.grade(_poison), 0);
    host.projectiles.clear();
    enemy.clashRemaining = 0;
    host.projectiles.add(_dart(enemy.position));
    host.step(.01);
    expect(enemy.conditions.grade(_poison), 1);
    host.projectiles.add(_dart(enemy.position, damage: 1000));
    host.step(.01);
    expect(enemy.hp, 0);
    expect(enemy.conditions.grade(_poison), 0);
  });

  test('a poison hit deferred by Pocket Watch survives a checkpoint', () {
    final model = _run(weapon: LiteWeapon.guanti);
    final enemy = LiteEnemy(601, LiteEnemyKind.slime, const Point(19, 12), 120)
      ..cooldown = 30;
    model.enemies.add(enemy);
    final pending = LiteRun.fromJson(
      model.toJson()..['pocketWatch'] = {'remaining': .15, 'frozenAt': 0},
    );
    pending.projectiles.add(_dart(pending.enemies.single.position));
    pending.step(.01);
    expect(pending.enemies.single.hp, 120);
    expect(pending.enemies.single.conditions.grade(_poison), 0);
    final checkpoint = _restore(pending);
    _for(checkpoint, .17);
    expect(checkpoint.enemies.single.hp, 114);
    expect(checkpoint.enemies.single.conditions.grade(_poison), 1);
    expect(
      checkpoint.enemies.single.conditions.remaining(_poison),
      greaterThan(2.9),
    );
  });

  test('acid and poison survive a deferred collision together', () {
    final model = _run(weapon: LiteWeapon.guanti);
    model.enemies.add(
      LiteEnemy(604, LiteEnemyKind.slime, const Point(19, 12), 120)
        ..cooldown = 30,
    );
    final pending = LiteRun.fromJson(
      model.toJson()..['pocketWatch'] = {'remaining': .15, 'frozenAt': 0},
    );
    final enemy = pending.enemies.single;
    pending.projectiles.add(_dart(enemy.position, acidic: true));
    pending.step(.01);
    expect(enemy.hp, 120);
    expect(enemy.conditions.grade(_poison), 0);
    expect(enemy.conditions.grade(_corrosion), 0);
    final restored = _restore(pending);
    final target = restored.enemies.single;
    _for(restored, .17);
    expect(target.hp, 114);
    expect(target.conditions.grade(_poison), 1);
    expect(target.conditions.grade(_corrosion), 1);
    _for(restored, 1);
    expect(target.hp, 112);
  });

  test('hostile acid pulses bypass shields for the party and pets', () {
    final run = _run(
      hero: LiteHero.evasore,
      weapon: LiteWeapon.guanti,
      players: 2,
    );
    run.addCoopFighter('ally', 'Ospite', LiteHero.evasore, LiteWeapon.guanti);
    final guest = run.coopFighters.single
      ..position = const Point(13, 12)
      ..shield = 0;
    run.setCoopControls(
      'ally',
      const Point(0, 0),
      guest.position,
      attack: false,
    );
    run.shield = 0;
    final pet = LiteClone(const Point(11, 16), 60, LiteWeapon.guanti, id: 604);
    run.clones.add(pet);
    run.projectiles.addAll([
      for (final at in [run.position, guest.position, pet.position])
        _dart(at, hostile: true, acidic: true),
    ]);
    run.step(.01);
    for (final statuses in [run.conditions, guest.conditions, pet.conditions]) {
      expect(statuses.grade(_poison), 1);
      expect(statuses.grade(_corrosion), 1);
    }
    final before = (run.hp, guest.hp, pet.hp);
    run.shield = 30;
    guest.shield = 30;
    pet.erratoWard = 30;
    _for(run, 1.01);
    expect(
      (run.hp, guest.hp, pet.hp),
      (before.$1 - 2, before.$2 - 2, before.$3 - 2),
    );
    expect((run.shield, guest.shield, pet.erratoWard), (30, 30, 30));
  });

  test(
    'refreshing corrosion preserves the pulse clock and the damage per tick',
    () {
      final run = _run(weapon: LiteWeapon.guanti);
      final target = LiteEnemy(
        606,
        LiteEnemyKind.slime,
        const Point(19, 12),
        120,
      )..cooldown = 30;
      run.enemies.add(target);
      run.projectiles.add(_dart(target.position, acidic: true));
      run.step(.01);
      expect(target.hp, 114);
      _for(run, .6);
      run.projectiles.add(_dart(target.position, acidic: true));
      run.step(.01);
      expect(target.hp, 108);
      expect(target.conditions.grade(_poison), 2);
      expect(target.conditions.grade(_corrosion), 1);
      _for(run, .41);
      expect(target.hp, 106);
      _for(run, 2.61);
      expect(target.hp, 102);
      expect(target.conditions.grade(_corrosion), 0);
    },
  );
}
