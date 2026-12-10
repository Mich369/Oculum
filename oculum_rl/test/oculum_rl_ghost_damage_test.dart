import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _world({required bool hostGhost, double? age}) {
  final original =
      LiteRun(
          seed: 104,
          hero: LiteHero.ashley,
          weapon: LiteWeapon.guanti,
          difficulty: LiteDifficulty.difficile,
          playerCount: 2,
        )
        ..enemies.clear()
        ..obstacles.clear()
        ..position = const Point(8, 10);
  original.addCoopFighter(
    'guest',
    'Ospite',
    LiteHero.scostubandito,
    LiteWeapon.fucileScostubandito,
  );
  final guest = original.coopFighter('guest')!..position = const Point(10, 5);
  if (hostGhost) {
    original.hp = 0;
  } else {
    guest.hp = 0;
  }
  return LiteRun.fromJson({
    ...original.toJson(),
    'ghosts': [
      [
        hostGhost ? 0 : guest.id,
        0,
        0,
        0,
        0,
        0,
        0,
        if (age != null) ...[false, age],
      ],
    ],
  });
}

void _shoot(LiteRun run, Point<double> at, double damage) {
  run.projectiles.add(
    LiteProjectile(
      position: at,
      direction: const Point(1, 0),
      speed: 6,
      remaining: 2.5,
      damage: damage,
      fromEnemy: true,
    ),
  );
  run.step(.02);
}

void main() {
  for (final hostGhost in [true, false]) {
    test(
      'spectral damage matters beyond 100 and survives reload ($hostGhost)',
      () {
        final run = _world(hostGhost: hostGhost);
        final guest = run.coopFighter('guest')!;
        final fighter = hostGhost ? null : guest;
        final at = fighter?.position ?? run.position;
        run.setCoopControls('guest', const Point(0, 0), at, attack: false);
        _shoot(run, at, 100);
        expect(run.ghostStatus(fighter)!.damageTaken, 100);
        expect(run.ghostStatus(fighter)!.weakened, isFalse);
        expect(run.ghostPunch(at + const Point(1, 0), fighter), isTrue);
        expect(run.ghostStatus(fighter)!.punchRemaining, 1);
        expect(run.ghostTalent(at + const Point(1, 0), fighter), isTrue);
        for (var i = 0; i < 3; i++) {
          run.step(.20);
        }
        final before = run.ghostStatus(fighter)!;
        run.setCoopControls('guest', const Point(0, 0), at, attack: false);
        _shoot(run, at, 1);
        final weakened = run.ghostStatus(fighter)!;
        expect(weakened.damageTaken, 101);
        expect(weakened.weakened, isTrue);
        expect(
          weakened.talentRemaining,
          closeTo((before.talentRemaining - .02) * 2, .03),
        );
        expect(run.finished, isFalse);
        expect(fighter?.hp ?? run.hp, 0);

        final restored = LiteRun.fromJson(run.toJson());
        final restoredFighter = hostGhost
            ? null
            : restored.coopFighter('guest');
        final saved = restored.ghostStatus(restoredFighter)!;
        expect(saved.weakened, isTrue);
        expect(saved.talentRemaining, weakened.talentRemaining);
        for (var i = 0; i < 10; i++) {
          restored.step(.20);
        }
        if (!hostGhost) {
          restored.setCoopControls(
            'guest',
            const Point(0, 0),
            at,
            attack: false,
          );
        }
        expect(
          restored.ghostPunch(at + const Point(1, 0), restoredFighter),
          isTrue,
        );
        expect(restored.ghostStatus(restoredFighter)!.punchRemaining, 2);
      },
    );
  }

  for (final hostGhost in [true, false]) {
    for (final defeated in [true, false]) {
      test(
        'manual rescue requires a spectator (host=$hostGhost, spectator=$defeated)',
        () {
          var run = _world(hostGhost: hostGhost);
          var guest = run.coopFighter('guest')!;
          var fighter = hostGhost ? null : guest;

          if (defeated) {
            final at = fighter?.position ?? run.position;
            run.setCoopControls('guest', const Point(0, 0), at, attack: false);
            final limit = 100 + max(run.maxHp, guest.maxHp);
            expect(run.ghostStatus(fighter)!.damageLimit, limit);
            _shoot(run, at, limit - 1);
            expect(run.isGhost(fighter), isTrue);
            expect(run.ghostStatus(fighter)!.damageTaken, limit - 1);
            for (var i = 0; i < 3; i++) {
              run.step(.2);
            }
            run.setCoopControls('guest', const Point(0, 0), at, attack: false);
            _shoot(run, at, 1);
            expect(run.isSpectating(fighter), isTrue);
            expect(run.isGhost(fighter), isFalse);
            expect(run.ghostPunch(at + const Point(1, 0), fighter), isFalse);
            run = LiteRun.fromJson(run.toJson());
            guest = run.coopFighter('guest')!;
            fighter = hostGhost ? null : guest;
            expect(run.isSpectating(fighter), isTrue);
          }

          final at = fighter?.position ?? run.position;
          final nearby = at + const Point<double>(0, 1);
          if (hostGhost) {
            guest.position = nearby;
          } else {
            run.position = nearby;
            expect(run.beginRescue(), defeated);
          }
          expect(run.canRescueNearby(hostGhost ? guest : null), defeated);
          run.projectiles.clear();
          for (var i = 0; i < 7; i++) {
            run.setCoopControls(
              'guest',
              const Point(0, 0),
              at,
              attack: false,
              rescue: hostGhost,
            );
            run.step(.2);
          }
          expect(fighter?.hp ?? run.hp, defeated ? greaterThan(0) : 0);
          expect(run.isSpectating(fighter), isFalse);
          expect(run.isGhost(fighter), !defeated);
        },
      );
    }
  }

  test(
    'the Goblin King can raise a spectator while an active ghost stays dead',
    () {
      final source = LiteRun(
        seed: 104,
        hero: LiteHero.reGoblin,
        weapon: LiteWeapon.guanti,
        playerCount: 2,
      );
      source.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.ashley,
        LiteWeapon.arco,
      );
      final downed = source.coopFighter('guest')!
        ..position = source.position
        ..hp = 0;
      source.oculum = 10;

      LiteRun restore({required bool spectator}) => LiteRun.fromJson({
        ...source.toJson(),
        'ghosts': [
          [downed.id, 0, 0, 0, 0, 0, 0, spectator, 9],
        ],
      });
      final activeRun = restore(spectator: false);
      final active = activeRun.coopFighter('guest')!;
      expect(activeRun.isGhost(active), isTrue);
      expect(activeRun.royalCall(), isFalse);
      expect(active.hp, 0);
      expect(activeRun.oculum, 10);

      final spectatorRun = restore(spectator: true);
      final spectator = spectatorRun.coopFighter('guest')!;
      expect(spectatorRun.isSpectating(spectator), isTrue);
      expect(spectatorRun.royalCall(), isTrue);
      expect(spectator.hp, spectator.maxHp * .5);
      expect(spectatorRun.oculum, 6);
    },
  );

  test('a spectator survives a floor transition without being revived', () {
    var run = _world(hostGhost: true);
    run = LiteRun.fromJson({
      ...run.toJson(),
      'ghosts': [
        [0, 500, 0, 0, 0, 0, 0, true],
      ],
    });
    final guest = run.coopFighter('guest')!;
    run.stageClear = true;
    expect(run.canHostUsePortal, isFalse);
    guest.position = run.portalPosition;
    run.setCoopControls(
      'guest',
      const Point(0, 0),
      guest.position,
      attack: false,
    );
    expect(run.canHostUsePortal, isTrue);
    final stage = run.stage;
    expect(run.advanceCoop(LiteBiome.campo), isTrue);
    expect(run.stage, stage + 1);
    expect(run.isSpectating(), isTrue);
    expect(run.hp, 0);
  });

  test('a party level-up does not revive the spectating host', () {
    final source = _world(hostGhost: true);
    final run = LiteRun.fromJson({
      ...source.toJson(),
      'ghosts': [
        [0, 500, 0, 0, 0, 0, 0, true],
      ],
    });
    final guest = run.coopFighter('guest')!;
    final at = guest.position + const Point<double>(.7, 0);
    run.enemies.add(LiteEnemy(501, LiteEnemyKind.scostubandito, at, 1));
    run.exp = run.level * 45 - 1;
    final level = run.level;
    run.setCoopControls('guest', const Point(0, 0), at, attack: false);
    run.projectiles.add(
      LiteProjectile(
        position: at,
        direction: const Point(1, 0),
        speed: 6,
        remaining: 1,
        damage: 100,
      ),
    );
    run.step(.02);

    expect(run.level, level + 1);
    expect(run.hp, 0);
    expect(run.isSpectating(), isTrue);
  });

  test('ordinary bullets travel through a ghost on the way to the living', () {
    final run = _world(hostGhost: true);
    final guest = run.coopFighter('guest')!
      ..position = run.position + const Point(.9, 0)
      ..shield = 0;
    final startingLife = guest.hp;
    _shoot(run, run.position, 10);
    run.step(.15);
    expect(run.ghostStatus()!.damageTaken, 10);
    expect(guest.hp, lessThan(startingLife));
  });

  for (final hostGhost in [true, false]) {
    test(
      'new ghost keeps the 6 s immunity and 9 s defense after restore ($hostGhost)',
      () {
        var run = _world(hostGhost: hostGhost, age: 0)..stageClear = true;
        LiteCoopFighter? fighter() =>
            hostGhost ? null : run.coopFighter('guest');
        LiteGhostStatus status() => run.ghostStatus(fighter())!;
        Point<double> location() => fighter()?.position ?? run.position;
        void elapsed(double seconds) {
          while (seconds > .01) {
            final slice = min(.19, seconds);
            run.setCoopControls(
              'guest',
              const Point(0, 0),
              location(),
              attack: false,
            );
            run.step(slice);
            seconds -= slice;
          }
        }

        expect(status().invulnerabilityRemaining, 6);
        expect(status().bonusDamageRemaining, 3);
        _shoot(run, location(), 4000);
        expect(status().damageTaken, 0);
        expect(status().weakened, isFalse);
        elapsed(5.80);
        run = LiteRun.fromJson(run.toJson());
        expect(status().age, closeTo(5.82, .01));
        _shoot(run, location(), 4000);
        expect(status().damageTaken, 0);
        elapsed(.20);
        expect(status().invulnerabilityRemaining, 0);
        expect(status().defenseRemaining, greaterThan(0));
        _shoot(run, location(), 120);
        expect(status().damageTaken, 90);
        expect(status().weakened, isFalse);
        expect(run.combatImpacts.last.life, 90);

        elapsed(.55);
        _shoot(run, location(), 16);
        expect(status().damageTaken, 102);
        expect(status().weakened, isTrue);

        elapsed(3);
        expect(status().defenseRemaining, 0);
        _shoot(run, location(), 10);
        expect(status().damageTaken, 112);
        expect(run.combatImpacts.last.life, 10);
      },
    );

    test(
      'permanent spectral death uses damage after reduction ($hostGhost)',
      () {
        final run = _world(hostGhost: hostGhost, age: 6.12)..stageClear = true;
        final fighter = hostGhost ? null : run.coopFighter('guest');
        final at = fighter?.position ?? run.position;
        final limit = run.ghostStatus(fighter)!.damageLimit;
        run.setCoopControls('guest', const Point(0, 0), at, attack: false);
        _shoot(run, at, limit);
        expect(run.isGhost(fighter), isTrue);
        expect(run.ghostStatus(fighter)!.damageTaken, limit * .75);
        for (var i = 0; i < 3; i++) {
          run.step(.2);
        }
        run.setCoopControls('guest', const Point(0, 0), at, attack: false);
        _shoot(run, at, limit / 3);
        expect(run.isSpectating(fighter), isTrue);
        expect(run.isGhost(fighter), isFalse);
        final resumed = LiteRun.fromJson(run.toJson());
        expect(
          resumed.isSpectating(hostGhost ? null : resumed.coopFighter('guest')),
          isTrue,
        );
      },
    );
  }

  test('conversion after the live-game rescue window begins at age zero', () {
    final raw = _world(hostGhost: true).toJson()..remove('ghosts');
    final run = LiteRun.fromJson(raw)
      ..hp = 12
      ..stageClear = true;
    _shoot(run, run.position, 200);
    expect(run.isGhost(), isFalse);
    for (var i = 0; i < 75 && !run.isGhost(); i++) {
      run.setCoopControls(
        'guest',
        const Point(0, 0),
        run.position,
        attack: false,
      );
      run.step(.20);
    }
    expect(run.isGhost(), isTrue);
    expect(run.ghostStatus()!.age, lessThan(.20));
    _shoot(run, run.position, 200);
    expect(run.ghostStatus()!.damageTaken, 0);
  });

  test('old ghost rows resume with neither immunity nor an offense bonus', () {
    final run = _world(hostGhost: true);
    expect(run.ghostStatus()!.invulnerabilityRemaining, 0);
    expect(run.ghostStatus()!.bonusDamageRemaining, 0);
    expect(run.ghostStatus()!.defenseRemaining, 0);
  });
}
