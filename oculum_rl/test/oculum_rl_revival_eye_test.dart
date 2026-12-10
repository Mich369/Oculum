import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _world(int seed, {int players = 1, bool suspended = false}) => LiteRun(
  seed: seed,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.arco,
  difficulty: LiteDifficulty.difficile,
  biome: LiteBiome.campo,
  playerCount: players,
  explorationRoutes: suspended,
  suspendedRoutes: suspended,
);

LiteRun _roomWithEye({
  int players = 1,
  bool suspended = false,
  int stage = 0,
}) =>
    Iterable.generate(
        80,
        (i) =>
            _world(i + 1, players: players, suspended: suspended)
              ..stage = stage,
      ).firstWhere((run) => run.revivalEyePosition != null)
      ..enemies.clear()
      ..obstacles.clear()
      ..stageClear = true
      ..shield = 0;

LiteRun _roomWithCoffin({int players = 1}) =>
    Iterable.generate(
        80,
        (i) => _world(i + 1, players: players, suspended: true),
      ).firstWhere((run) => run.vampireCoffinPosition != null)
      ..enemies.clear()
      ..stageClear = true;

LiteClone _companion(int id, {bool fallen = true, LiteCompanion? kind}) =>
    LiteClone(
      const Point(8, 11),
      80,
      LiteWeapon.arco,
      id: id,
      companion: kind ?? LiteCompanion.vedetta,
    )..hp = fallen ? 0 : 19;

LiteRun _restore(LiteRun run) => LiteRun.fromJson(run.toJson());

void _shoot(LiteRun run, Point<double> at) {
  run.projectiles.add(
    LiteProjectile(
      position: at,
      direction: const Point(1, 0),
      speed: 6,
      remaining: 3,
      damage: 1000,
      fromEnemy: true,
      kind: LiteProjectileKind.solarRay,
    ),
  );
  run.step(.02);
}

void _keepPresent(LiteRun run, String account) {
  run.setCoopControls(account, const Point(0, 0), run.position, attack: false);
}

LiteRun _enterSecretAct(int seed, {int players = 1}) {
  final run = LiteRun.fromJson(
    _world(seed, players: players).toJson()
      ..['stage'] = LiteRun.finalStage
      ..['thirdRoom'] = LiteThirdAct.rooms.length
      ..['thirdRoute'] = 2
      ..['stageClear'] = true
      ..['victorious'] = true
      ..['achievements'] = ['campagna-completata', 'atto-iii-completato'],
  );
  if (players == 2) {
    expect(
      run.addCoopFighter(
        'reviver',
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.arco,
      ),
      isTrue,
    );
  }
  expect(run.enterSecretAct(), isTrue);
  return run;
}

void _walkSecret(LiteRun run, Point<double> target, {String? guest}) {
  Point<double> position() =>
      guest == null ? run.position : run.coopFighter(guest)!.position;
  for (
    var tick = 0;
    tick < 1000 && position().distanceTo(target) > .08;
    tick++
  ) {
    final delta = target - position();
    if (guest != null) {
      run.setCoopControls(guest, delta, target, attack: false, slow: true);
      run.step(.023);
    } else {
      run.step(.023, move: delta, walk: true);
    }
  }
  expect(position().distanceTo(target), lessThanOrEqualTo(.08));
}

void _walkToSecretRevivalSite(
  LiteRun run,
  Point<double> site, {
  String? guest,
}) {
  for (final waypoint in [
    // The west causeway joins the expanded entrance to the original atrium.
    if (run.usesExpandedSecretFloor) ...const [
      Point<double>(5.2, 52),
      Point<double>(5.2, 33),
      LiteSecretAct.arrival,
    ],
    const Point<double>(27, 27),
    site,
  ]) {
    _walkSecret(run, waypoint, guest: guest);
  }
}

void main() {
  test('secret coffin is reachable on foot and does not reopen', () {
    final run = _enterSecretAct(1);
    final coffin = run.vampireCoffinPosition;
    expect(coffin, isNotNull);
    expect(run.floorSectorAt(coffin!), LiteMapSector.cuore);
    expect(run.canOpenVampireCoffin(), isFalse);

    _walkToSecretRevivalSite(run, coffin);
    expect(run.useRest(), isTrue);
    expect(run.vampireCoffinOpened, isTrue);
    expect(run.revivalEyeCharges, 11);
    expect(run.unlockedHeroesFor(run.hero), contains(LiteHero.vampiro));
    final restored = _restore(run);
    expect(restored.vampireCoffinPosition, coffin);
    expect(restored.openVampireCoffin(), isFalse);
    expect(restored.revivalEyeCharges, 11);
  });

  test('guest reaches the secret revival plate after checkpoint reload', () {
    final started = _enterSecretAct(2, players: 2);
    final eye = started.revivalEyePosition;
    expect(eye, isNotNull);
    expect(started.floorSectorAt(eye!), LiteMapSector.cuore);
    final run = _restore(started..hp = 0);
    expect(run.hostDown, isTrue);
    expect(run.revivalEyePosition, eye);

    _walkToSecretRevivalSite(run, eye, guest: 'reviver');
    expect(run.hp, closeTo(run.maxHp * .35, 1e-8));
    expect(run.revivalEyeCharges, 11);
    expect(_restore(run).revivalEyeSpent, isTrue);
  });

  test('seed defines a stable reachable plate and may generate no plate', () {
    var placed = 0;
    for (var seed = 1; seed <= 60; seed++) {
      final run = _world(seed, suspended: true);
      final eye = run.revivalEyePosition;
      if (eye == null) continue;
      placed++;
      expect(run.inExplorationAtrium(eye), isFalse);
      expect(eye.distanceTo(run.position), greaterThan(7));
      expect(run.floorSectorAt(eye), isNotNull);
      expect(run.vampireCoffinPosition, isNull);
      expect(
        run.obstacles.any((obstacle) => obstacle.visibleAt(eye, .92)),
        isFalse,
      );
      expect(_restore(run).revivalEyePosition, eye);
    }
    expect(placed, greaterThan(0));
    expect(placed, lessThan(60));
  });

  test('the coffin replaces the plate and is opened once with R', () {
    final run = _roomWithCoffin();
    final at = run.vampireCoffinPosition!;
    expect(run.revivalEyePosition, isNull);
    expect(run.inExplorationAtrium(at), isFalse);
    expect(run.floorSectorAt(at), isNotNull);
    expect(at.distanceTo(run.position), greaterThan(7));
    expect(run.canOpenVampireCoffin(), isFalse);

    run.position = at;
    run.step(.02);
    expect(run.vampireCoffinOpened, isFalse);
    expect(run.useRest(), isTrue);
    expect(run.vampireCoffinOpened, isTrue);
    expect(run.revivalEyeCharges, 11);
    expect(run.unlockedHeroesFor(run.hero), contains(LiteHero.vampiro));

    final restored = _restore(run);
    expect(restored.vampireCoffinPosition, at);
    expect(restored.vampireCoffinOpened, isTrue);
    expect(restored.revivalEyeCharges, 11);
    expect(restored.openVampireCoffin(), isFalse);
    expect(restored.unlockedHeroesFor(run.hero), contains(LiteHero.vampiro));
  });

  test('an authority interaction frees one player and awards both players', () {
    final source = _roomWithCoffin(players: 3);
    for (final account in ['reviver', 'other']) {
      expect(
        source.addCoopFighter(
          account,
          account,
          LiteHero.ashley,
          LiteWeapon.arco,
        ),
        isTrue,
      );
    }
    source.hp = 0;
    source.coopFighter('other')!.hp = 0;
    final run = LiteRun.fromJson({
      ...source.toJson(),
      'ghosts': [
        [0, 500, 0, 0, 0, 0, 0, true],
      ],
    });
    final at = run.vampireCoffinPosition!;
    final reviver = run.coopFighter('reviver')!;
    final other = run.coopFighter('other')!;
    expect(run.isSpectating(), isTrue);
    expect(run.useRest(), isFalse);

    reviver.position = at;
    expect(run.canOpenVampireCoffin(reviver), isTrue);
    expect(
      run.setCoopControls(
        'reviver',
        const Point(0, 0),
        at,
        attack: false,
        rest: true,
      ),
      isTrue,
    );
    expect(run.isSpectating(), isFalse);
    expect(run.hp, closeTo(run.maxHp * .35, 1e-8));
    expect(run.position, at);
    expect(other.hp, 0);
    expect(run.revivalEyeCharges, 11);

    final replica = _restore(run);
    expect(replica.unlockedHeroesFor(replica.hero), contains(LiteHero.vampiro));
    expect(
      replica.unlockedHeroesFor(reviver.hero, guestAccount: 'reviver'),
      contains(LiteHero.vampiro),
    );
    expect(
      replica.unlockedHeroesFor(other.hero, guestAccount: 'other'),
      isNot(contains(LiteHero.vampiro)),
    );
    expect(replica.openVampireCoffin(replica.coopFighter('reviver')), isFalse);
  });

  test('a coffin cannot consume a thirteenth room activation', () {
    final source = _roomWithCoffin();
    final run = LiteRun.fromJson({
      ...source.toJson(),
      'revivalEyeUsed': [
        for (var index = 0; index < 12; index++) 'room-$index',
      ],
    });
    run.position = run.vampireCoffinPosition!;
    expect(run.vampireCoffinOpened, isFalse);
    expect(run.canOpenVampireCoffin(), isFalse);
    expect(run.openVampireCoffin(), isFalse);
    expect(run.revivalEyeCharges, 0);
    expect(run.unlockedHeroesFor(run.hero), isNot(contains(LiteHero.vampiro)));
  });

  test('the coffin skips the active ghost and raises the spectator', () {
    final source = _roomWithCoffin(players: 3)..hp = 0;
    for (final account in ['opener', 'fallen']) {
      source.addCoopFighter(account, account, LiteHero.ashley, LiteWeapon.arco);
    }
    final fallen = source.coopFighter('fallen')!..hp = 0;
    final run = LiteRun.fromJson({
      ...source.toJson(),
      'ghosts': [
        [0, 5, 0, 0, 0, 0, 0, false, 9],
        [fallen.id, 500, 0, 0, 0, 0, 0, true, 9],
      ],
    });
    final opener = run.coopFighter('opener')!
      ..position = run.vampireCoffinPosition!;
    final spectator = run.coopFighter('fallen')!;
    expect(run.isSpectating(spectator), isTrue);
    expect(run.isGhost(), isTrue);

    expect(run.openVampireCoffin(opener), isTrue);
    expect(spectator.hp, closeTo(spectator.maxHp * .35, 1e-8));
    expect(run.hp, 0);
    expect(run.isGhost(), isTrue);
    expect(run.revivalEyeCharges, 11);
  });

  test('walking over an unspent plate raises only eligible fallen NPCs', () {
    var run = _roomWithEye();
    final eye = run.revivalEyePosition!;
    final start = eye + const Point<double>(-1.24, 0);
    run.position = eye;
    run.step(.02);
    expect(run.revivalEyeCharges, 12);
    expect(run.revivalEyeCanAct, isFalse);

    run.position = start;
    run.clones.addAll([
      _companion(91),
      _companion(92, fallen: false),
      _companion(93, kind: LiteCompanion.bunnys),
      LiteClone(
        const Point(8, 8),
        40,
        LiteWeapon.arco,
        id: 94,
        summoned: true,
        expiresAfter: 8,
      )..hp = 0,
    ]);
    run.step(.02);
    expect(run.clones.singleWhere((ally) => ally.id == 91).fallen, isTrue);
    expect(run.clones.singleWhere((ally) => ally.id == 91).down, isFalse);
    expect(run.revivalEyeCanAct, isTrue);
    expect(run.revivalEyeCharges, 12);

    run = _restore(run);
    final down = run.clones.singleWhere((ally) => ally.id == 91);
    final live = run.clones.singleWhere((ally) => ally.id == 92);
    expect(down.fallen, isTrue);
    run.step(.18, move: const Point(1, 0));
    expect(down.hp, closeTo(down.maxHp * .35, 1e-8));
    expect(down.fallen, isFalse);
    expect(live.hp, 19);
    expect(run.clones.any((ally) => ally.id == 93 || ally.id == 94), isFalse);
    expect(run.revivalEyeCharges, 11);
    expect(run.revivalEyeSpent, isTrue);

    run = _restore(run);
    run.clones.add(_companion(95)..downRemaining = 8);
    run.position = eye;
    run.step(.02);
    expect(run.clones.singleWhere((ally) => ally.id == 95).hp, 0);
    expect(run.revivalEyeCharges, 11);
    expect(run.revivalEyePosition, eye);
    expect(run.revivalEyeSpent, isTrue);
    expect(run.revivalEyeCanAct, isFalse);
  });

  test('one co-op footstep raises a pending token and an NPC while a ghost remains', () {
    final run = _roomWithEye(players: 3);
    final eye = run.revivalEyePosition!;
    expect(
      run.addCoopFighter('first', 'Ospite 1', LiteHero.ashley, LiteWeapon.arco),
      isTrue,
    );
    expect(
      run.addCoopFighter(
        'second',
        'Ospite 2',
        LiteHero.duplicatore,
        LiteWeapon.arco,
      ),
      isTrue,
    );
    final first = run.coopFighter('first')!
      ..position = const Point(9, 15)
      ..shield = 0
      ..supply.token = true;
    final second = run.coopFighter('second')!
      ..position = const Point(10, 3)
      ..shield = 0;
    run.position = const Point(9, 6);
    run.clones.add(_companion(96));
    _keepPresent(run, 'first');
    _keepPresent(run, 'second');
    _shoot(run, run.position);

    for (var tick = 0; tick < 62; tick++) {
      _keepPresent(run, 'first');
      _keepPresent(run, 'second');
      run.step(.2);
    }
    expect(run.isGhost(), isTrue);
    _shoot(run, first.position);
    expect(first.hp, 0);
    expect(run.revivalTokenRemaining(first), greaterThan(0));
    run.position = eye;
    run.step(.02);
    expect(run.isGhost(), isTrue);
    expect(run.revivalEyeCharges, 12);

    second.position = eye + const Point<double>(-1.24, 0);
    run.setCoopControls('second', const Point(1, 0), eye, attack: false);
    run.step(.18);
    expect(run.isGhost(), isTrue);
    expect(run.hp, 0);
    expect(first.hp, closeTo(first.maxHp * .35, 1e-8));
    expect(first.supply.token, isTrue);
    expect(run.revivalTokenRemaining(first), 0);
    expect(second.hp, second.maxHp);
    expect(run.clones.singleWhere((ally) => ally.id == 96).hp, 28);
    expect(run.revivalEyeCharges, 11);
  });

  test('an active ghost alone does not consume an Eye charge', () {
    final source = _roomWithEye(players: 2)..hp = 0;
    source.addCoopFighter('guest', 'Ospite', LiteHero.ashley, LiteWeapon.arco);
    final run = LiteRun.fromJson({
      ...source.toJson(),
      'ghosts': [
        [0, 5, 0, 0, 0, 0, 0, false, 9],
      ],
    });
    final guest = run.coopFighter('guest')!..position = run.revivalEyePosition!;
    expect(run.revivalEyeCanAct, isFalse);
    _keepPresent(run, guest.account);
    run.step(.02);
    expect(run.isGhost(), isTrue);
    expect(run.hp, 0);
    expect(run.revivalEyeCharges, 12);
    expect(run.revivalEyeSpent, isFalse);
  });

  test('an unspent plate also brings a defeated spectator back', () {
    final original = _roomWithEye(players: 2);
    original.addCoopFighter(
      'reviver',
      'Ospite',
      LiteHero.ashley,
      LiteWeapon.arco,
    );
    original.hp = 0;
    final run = LiteRun.fromJson({
      ...original.toJson(),
      'ghosts': [
        [0, 500, 0, 0, 0, 0, 0, true],
      ],
    });
    final eye = run.revivalEyePosition!;
    run.coopFighter('reviver')!.position = eye + const Point<double>(-1.24, 0);

    expect(run.isSpectating(), isTrue);
    run.setCoopControls('reviver', const Point(1, 0), eye, attack: false);
    run.step(.18);

    expect(run.hp, closeTo(run.maxHp * .35, 1e-8));
    expect(run.isGhost(), isFalse);
    expect(run.isSpectating(), isFalse);
    expect(run.revivalEyeCharges, 11);
  });

  test('the twelfth charge is the last even after checkpoint reload', () {
    final source = _roomWithEye(stage: 23);
    source.clones.add(_companion(97));
    final run = LiteRun.fromJson({
      ...source.toJson(),
      'revivalEyeUsed': [
        for (var index = 0; index < 11; index++) 'room-$index',
      ],
    });
    final eye = run.revivalEyePosition!;
    final boss = LiteEnemy(200, LiteEnemyKind.veyrth, const Point(27, 11), 320);
    run.enemies.add(boss);
    run.stageClear = false;
    run.position = eye;
    run.step(.02);
    expect(run.clones.singleWhere((ally) => ally.id == 97).hp, 28);
    expect(boss.hp, 320);
    expect(run.stageClear, isFalse);
    expect(run.revivalEyeCharges, 0);

    final resumed = _restore(run);
    final spentStage = resumed.stage;
    final floorCount = resumed.lastStage + 1;
    final nextEyeStage =
        Iterable<int>.generate(floorCount - 1, (index) => index + 1)
            .map((offset) => (spentStage + offset) % floorCount)
            .firstWhere((candidate) {
              resumed.stage = candidate;
              return resumed.revivalEyePosition != null;
            });
    expect(resumed.stage, nextEyeStage);
    expect(resumed.revivalEyeSpent, isFalse);
    resumed.clones.add(_companion(98)..downRemaining = 8);
    resumed.position = resumed.revivalEyePosition!;
    resumed.step(.02);
    expect(resumed.clones.singleWhere((ally) => ally.id == 98).hp, 0);
    expect(resumed.revivalEyeCharges, 0);
    expect(resumed.revivalEyeCanAct, isFalse);
  });

  test('a wipe needs a living player to trigger even if lying on the eye', () {
    final run = _roomWithEye(players: 2);
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.ashley, LiteWeapon.arco),
      isTrue,
    );
    final eye = run.revivalEyePosition!;
    run
      ..position = eye
      ..hp = 0;
    run.coopFighter('guest')!
      ..position = eye
      ..hp = 0;
    run.clones.add(_companion(99));
    run.step(.02);
    expect(run.dead, isTrue);
    expect(run.revivalEyeCharges, 12);
    expect(run.revivalEyeSpent, isFalse);
  });
}
