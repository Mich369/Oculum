import 'dart:isolate';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _contractSite = Point<double>(12, 11);
const _hostSite = Point<double>(8, 11);

LiteRun _run(LiteHero hero) =>
    LiteRun(
        seed: 251,
        hero: hero,
        weapon: LiteWeapon.fucileScostubandito,
        biome: LiteBiome.campo,
        explorationRoutes: false,
      )
      ..position = _hostSite
      ..obstacles.clear()
      ..enemies.clear()
      ..fauna.clear();

void _advanceMixedSoloOpen(SendPort result) {
  final checkpoint = _run(LiteHero.scostubandito).toJson(includeEffects: true);
  // Two valid scenes in a restored solo frame: the player's final pose is
  // reached before the hostile cinematic that currently owns the camera.
  checkpoint['openScenes'] = [
    [
      'evasore',
      [12, 11],
      [-1, 0],
      0,
      82,
      false,
      .6,
    ],
    [
      'scostubandito',
      [8, 11],
      [1, 0],
      0,
      null,
      false,
      .15,
    ],
  ];
  final run = LiteRun.fromJson(checkpoint);
  final start = run.time;
  run.advanceFrame(.25);
  final hostileContinued =
      run.openScene?.hostile == true &&
      (run.openScene!.remaining - .35).abs() < 1e-8 &&
      run.time == start;
  run.advanceFrame(.5);
  final playerHeld =
      run.openScene?.hero == LiteHero.scostubandito &&
      run.openScene?.remaining == 0 &&
      run.time == start;
  run.advanceFrame(.05, move: const Point(1, 0));
  result.send([
    hostileContinued,
    playerHeld,
    run.openScene == null,
    run.time > start,
  ]);
}

void _exerciseBanditLoadout(SendPort result) {
  const target = Point<double>(22, 11);
  var run = _run(LiteHero.scostubandito);
  var elapsed = 0.0;
  var opens = 0, bombs = 0, infusions = 0, shots = 0, dashes = 0;
  for (var frame = 0; frame < 1800; frame++) {
    // Keep this a repeatable loadout stress fixture, not a campaign bot.
    if (run.finished) throw StateError('The stress arena unexpectedly ended');
    if (run.enemies.every((enemy) => enemy.hp <= 0)) {
      run.enemies.add(
        LiteEnemy(5000 + frame, LiteEnemyKind.slime, target, 400)..stunned = 40,
      );
    }
    if (frame % 90 == 0) {
      run.oculum = run.maxOculum;
      if (run.banditRifleSkill()) infusions++;
    }
    if (frame % 24 == 0 && run.attack(target)) shots++;
    if (frame % 210 == 0 && run.throwBanditBomb(target)) bombs++;
    if (frame % 120 == 36 && run.dash(run.position + const Point(0, 3))) {
      dashes++;
    }
    if (frame % 360 == 0 && run.useOpen(target)) opens++;
    final previous = run.time;
    run.advanceFrame(
      1 / 60,
      move: Point<double>(0, frame % 240 < 120 ? .25 : -.25),
    );
    elapsed += run.time - previous;
    if (!run.position.x.isFinite ||
        !run.position.y.isFinite ||
        run.projectiles.length > 100) {
      throw StateError('Invalid or unbounded arena at frame $frame');
    }
    if (frame % 180 == 179) {
      run = LiteRun.fromJson(run.toJson(includeEffects: true));
    }
  }
  result.send([elapsed, opens, bombs, infusions, shots, dashes]);
}

void main() {
  test('the bandit loadout keeps advancing across repeated restores', () async {
    final result = ReceivePort();
    final worker = await Isolate.spawn(
      _exerciseBanditLoadout,
      result.sendPort,
      onError: result.sendPort,
      errorsAreFatal: true,
    );
    try {
      final data = await result.first.timeout(const Duration(seconds: 12));
      expect(data, [
        greaterThan(20),
        greaterThan(0),
        greaterThan(0),
        greaterThan(0),
        greaterThan(0),
        greaterThan(0),
      ]);
    } finally {
      worker.kill(priority: Isolate.immediate);
      result.close();
    }
  });

  for (final guest in [false, true]) {
    test(
      'a successful pad dash spends the infused rifle dodge (guest=$guest)',
      () {
        const account = 'ospite';
        final run = LiteRun(
          seed: 251,
          hero: LiteHero.scostubandito,
          weapon: LiteWeapon.fucileScostubandito,
          biome: LiteBiome.campo,
          explorationRoutes: true,
          playerCount: guest ? 2 : 1,
        );
        final [launch, landing] = run.dashPads;
        run.position = launch;
        if (guest) {
          expect(
            run.addCoopFighter(
              account,
              'Ospite',
              LiteHero.scostubandito,
              LiteWeapon.fucileScostubandito,
            ),
            isTrue,
          );
          run.coopFighter(account)!.position = launch;
        }
        final snapshot = run.toJson();
        final actor = guest
            ? (snapshot['fighters'] as List).single as Map
            : snapshot;
        final skills = (actor['banditSkills'] as List).toList()..[1] = true;
        actor['banditSkills'] = skills;
        final world = LiteRun.fromJson(snapshot);
        final fighter = world.coopFighter(account);
        bool ready(LiteRun current) => guest
            ? current.coopFighter(account)!.banditDodgeReady
            : current.banditDodgeReady;
        expect(ready(world), isTrue);
        expect(
          guest
              ? world.setCoopControls(
                  account,
                  const Point(0, 0),
                  landing,
                  attack: false,
                  dash: true,
                )
              : world.dash(landing),
          isTrue,
        );
        expect(ready(world), isFalse);
        final resumed = LiteRun.fromJson(world.toJson());
        expect(ready(resumed), isFalse);
        for (var i = 0; i < 45; i++) {
          world.step(1 / 120);
        }
        expect(fighter?.position ?? world.position, landing);
      },
    );
  }

  test('a restored zero-direction projectile cannot linger in the arena', () {
    final initial = _run(LiteHero.scostubandito);
    initial.enemies.add(
      LiteEnemy(82, LiteEnemyKind.costrutto, const Point(24, 11), 100)
        ..stunned = 20,
    );
    initial.projectiles.add(
      LiteProjectile(
        position: const Point(16, 11),
        direction: const Point(0, 0),
        speed: 26,
        remaining: 12,
        damage: 10,
        kind: LiteProjectileKind.rifleBullet,
      ),
    );
    final run = LiteRun.fromJson(initial.toJson());
    expect(run.projectiles, hasLength(1));
    run.step(1 / 120);
    expect(run.projectiles, isEmpty);
  });

  test('a held bandit Open cannot stall the hostile cinematic clock', () async {
    // A stuck presentation loop must fail this test rather than hang the suite.
    final result = ReceivePort();
    final worker = await Isolate.spawn(_advanceMixedSoloOpen, result.sendPort);
    try {
      expect(await result.first.timeout(const Duration(seconds: 4)), [
        true,
        true,
        true,
        true,
      ]);
    } finally {
      worker.kill(priority: Isolate.immediate);
      result.close();
    }
  });

  test(
    'solo ally hit can recruit a companion through bandit shield retaliation',
    () {
      final run = _run(LiteHero.evasore);
      final bandit = LiteCoopFighter(
        'contratto-81',
        'Scostubandito',
        LiteHero.scostubandito,
        _contractSite,
        100,
        LiteWeapon.fucileScostubandito,
        id: 81,
        hiredUntilRoom: 4,
      )..shield = 8;
      run.clones.add(bandit);
      final recruitable =
          LiteEnemy(82, LiteEnemyKind.costrutto, const Point(13, 11), 100)
            ..hp = 1
            ..stunned = 10;
      run.enemies.add(recruitable);
      final shot = LiteProjectile(
        position: _contractSite - const Point(.15, 0),
        direction: const Point(1, 0),
        speed: 12,
        remaining: 3,
        damage: 3,
        kind: LiteProjectileKind.scythe,
        fromEnemy: true,
        boomerang: true,
      );
      run.projectiles.add(shot);

      run.step(1 / 120);

      expect(bandit.hp, 100);
      expect(bandit.shield, inExclusiveRange(0, 8));
      expect(recruitable.hp, 0);
      expect(
        run.clones.where((ally) => ally.companion == LiteCompanion.sentinella),
        hasLength(1),
      );
      expect(shot.hit, isNot(contains(-run.clones.last.id - 2)));
      final time = run.time;
      run.step(.1);
      expect(run.time, greaterThan(time));
    },
  );

  test('Shift resumes the final pose without skipping dash recovery', () {
    final run = _run(LiteHero.scostubandito)..oculum = 10;
    const target = Point<double>(17, 11);
    expect(run.dash(target), isTrue);
    run.advanceFrame(.25);
    expect(run.useOpen(target), isTrue);

    run.advanceFrame(.4);
    expect(run.dash(target), isFalse);
    expect(run.openScene!.remaining, greaterThan(0));
    run.advanceFrame(.4);
    expect(run.openScene!.remaining, 0);
    expect(run.invulnerable, isTrue);

    final time = run.time;
    final position = run.position;
    final state = run.toJson();
    expect(state['dashCooldown'], greaterThan(0));
    expect(run.dash(target), isFalse);
    expect(run.openScene, isNull);
    expect(run.position, position);
    expect(run.time, time);
    expect(run.toJson()['dashCooldown'], state['dashCooldown']);
    expect(run.toJson()['invulnerability'], state['invulnerability']);
    expect(run.invulnerable, isFalse);

    run.advanceFrame(1 / 60);
    expect(run.time, greaterThan(time));
    expect(run.position, position);
    expect(run.dash(target), isFalse);
  });

  test(
    'solo playable bandit Open holds its final pose and resumes on movement',
    () {
      final run = _run(LiteHero.scostubandito)..oculum = 10;
      expect(run.useOpen(_hostSite + const Point(2, 0)), isTrue);
      expect(
        run.clones.where(
          (ally) => ally.companion == LiteCompanion.granScostumato,
        ),
        hasLength(1),
      );
      final time = run.time;
      run.advanceFrame(1);
      expect(run.openScene?.remaining, 0);
      expect(run.time, time);
      run.advanceFrame(.05, move: const Point(1, 0));
      expect(run.openScene, isNull);
      expect(run.time, greaterThan(time));
      expect(run.position.x, greaterThan(_hostSite.x));
    },
  );
}
