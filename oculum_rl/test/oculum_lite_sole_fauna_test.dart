import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _right = Point<double>(12, 11);

void _tick(LiteRun run, double seconds) {
  for (var i = 0; i < (seconds * 120).round(); i++) {
    run.step(1 / 120);
  }
}

LiteRun _run({
  int seed = 242,
  LiteHero hero = LiteHero.evasore,
  LiteDifficulty difficulty = LiteDifficulty.medio,
}) => LiteRun(
  seed: seed,
  hero: hero,
  weapon: LiteWeapon.guanti,
  difficulty: difficulty,
);

void _clear(LiteRun run) {
  run.enemies.clear();
  _tick(run, .02);
  if (!run.stageClear) {
    run.enemies.clear();
    _tick(run, .02);
  }
  expect(run.stageClear, isTrue);
}

void main() {
  test('late cooperative actions cannot cross rooms on the same floor', () {
    final run = LiteRun(
      seed: 246,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      playerCount: 2,
    );
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    run
      ..stage = 11
      ..realm = LiteRealm.inferno
      ..actRoom = 1;
    final session = OculumLiteCoop(
      runId: 'test',
      localAccount: 'master',
      send: (_) async => true,
      authority: run,
    );
    addTearDown(session.dispose);
    final previousArena = run.inputArena;
    run.actRoom = 2;
    void press(String arena) {
      session.receive(
        {
          'kind': 'playInput',
          'runId': 'test',
          'stage': 11,
          'arena': arena,
          'input': 1,
          'move': [0, 0],
          'aim': [12, 11],
          'attack': true,
        },
        account: 'guest',
        sessionId: 'device',
        verifiedMaster: false,
      );
    }

    press(previousArena);
    expect(run.coopFighter('guest')!.firing, isFalse);
    press(run.inputArena);
    expect(run.coopFighter('guest')!.firing, isTrue);
  });

  test('a wounded peaceful animal resumes moving without a stuck pose', () {
    final run = _run();
    final at = const Point<double>(8, 11);
    final animal = LiteEnemy(20555, LiteEnemyKind.pollo, at, 150);
    run.fauna
      ..clear()
      ..add(animal);
    run.enemies.clear();
    run.obstacles.clear();
    run.position = const Point(7.2, 11);
    expect(run.attack(at), isTrue);
    _tick(run, .8);
    expect(animal.hp, lessThan(150));
    expect(animal.hitFlash, 0);
    expect(animal.position.x, greaterThan(at.x));
    expect(run.provokedFaunaRooms, 1);
  });

  test(
    'weapon techniques respect blocking and survive a save with cooldown',
    () {
      for (final weapon in LiteWeapon.values) {
        final run = _run()..weapon = weapon;
        run.obstacles.clear();
        final target = run.position + const Point<double>(1.1, 0);
        final oculum = run.oculum;
        run.setBlocking(true);
        expect(run.useWeaponArt(target), isFalse, reason: weapon.name);
        expect(run.oculum, oculum);
        run.setBlocking(false);
        if (weapon == LiteWeapon.stareyes) {
          expect(run.hasActiveWeaponTechnique(), isFalse);
          expect(run.useWeaponArt(target), isFalse);
          expect(run.oculum, oculum);
          continue;
        }
        expect(run.useWeaponArt(target), isTrue, reason: weapon.name);
        expect(run.oculum, oculum - LiteWeaponArt.weaponArtCost);
        if (weapon == LiteWeapon.arco) {
          expect(run.projectiles, hasLength(3));
          expect(run.arrows, LiteRun.bowCapacity - 3);
        }
        final restored = LiteRun.fromJson(run.toJson());
        expect(restored.weaponArtCooldown, LiteWeaponArt.weaponArtRecovery);
        expect(restored.useWeaponArt(target), isFalse);
      }
    },
  );

  test(
    'a quiet sixth room enters the hub and keeps unique purchases in a save',
    () {
      final run = _run()..stage = 5;
      _clear(run);
      run.position = run.portalPosition;
      expect(run.enterRestHub(), isTrue);
      expect(run.enterRestHub(), isFalse);
      expect(run.fauna, isEmpty);
      run.obser = 600;
      run.supply.restore({
        ...run.supply.frame,
        'inventoryGrid': {'dimensionRank': 1},
      });
      expect(run.rememberRestItem(LiteRestItem.chakram), isFalse);
      expect(run.buyRestItem(LiteRestItem.chakram), isTrue);
      expect(run.weapon, LiteWeapon.chakram);
      expect(run.buyRestItem(LiteRestItem.chakram), isFalse);
      expect(run.buyRestItem(LiteRestItem.spirale), isTrue);
      expect(run.buyRestItem(LiteRestItem.spirale), isTrue);
      expect(run.rememberRestItem(LiteRestItem.spirale), isTrue);
      final reloaded = LiteRun.fromJson(run.toJson());
      expect(reloaded.restHub, isTrue);
      expect(reloaded.supply.promised!.rank, 2);
      final next = _run();
      expect(next.carryRestMemory(reloaded.supply.promised!), isTrue);
      expect(next.carryRestMemory(reloaded.supply.promised!), isFalse);
      expect(next.supply.rank(LiteRestItem.spirale), 2);
    },
  );

  test('the Vaitern symbol pays exactly three pieces of sixty Obser', () {
    final run = _run()..shopOpen = true;
    run.supply.lunarPieces = 3;
    final starting = run.obser;
    for (var i = 0; i < 3; i++) {
      expect(run.exchangeLunarPiece(), isTrue);
    }
    expect(run.exchangeLunarPiece(), isFalse);
    expect(run.obser - starting, 180);
    expect(LiteRun.lunarDropChance(LiteEnemyKind.guardiaSolare), 1);
    expect(LiteRun.lunarDropChance(LiteEnemyKind.eliteSolare), 6);
    expect(LiteRun.lunarDropChance(LiteEnemyKind.guardianoSolare), 12);
  });

  test('evading animals become hostile on the room after the sixth attack', () {
    var run = _run();
    for (var i = 0; i < 6; i++) {
      _clear(run);
      final animal = run.fauna.first;
      final at = animal.position;
      run.position = at - const Point<double>(.6, 0);
      run.obstacles.clear();
      expect(run.attack(at), isTrue);
      _tick(run, .4);
      expect(run.provokedFaunaRooms, i + 1);
      expect(run.faunaAggressive, isFalse);
      run = LiteRun.fromJson(run.toJson());
      run.position = run.portalPosition;
      expect(run.advance(LiteBiome.campo), isTrue);
    }
    expect(run.stage, 6);
    expect(run.faunaAggressive, isTrue);
    expect(run.achievements, contains('fauna-in-allarme'));
    expect(LiteRun.fromJson(run.toJson()).faunaAggressive, isTrue);
  });

  test(
    'sparing wildlife unlocks playable animals through ordinary portals',
    () {
      final run = _run();
      for (final destination in [
        LiteBiome.orea,
        LiteBiome.dungeon,
        LiteBiome.foresta,
        LiteBiome.postea,
        LiteBiome.campo,
      ]) {
        _clear(run);
        run.position = run.portalPosition;
        expect(run.advance(destination), isTrue);
      }
      expect(run.sparedFaunaRooms, 5);
      expect(
        run.unlockedHeroesFor(run.hero),
        containsAll([LiteHero.pollo, LiteHero.raganella, LiteHero.pipistrello]),
      );
    },
  );

  test('three eggs travel backwards and their ground fuses survive a save', () {
    final run = _run(hero: LiteHero.pollo)
      ..position = const Point<double>(10, 11)
      ..oculum = 20;
    run.enemies.clear();
    run.fauna.clear();
    run.obstacles.clear();
    expect(run.useOpen(_right), isTrue);
    expect(run.projectiles.length, 3);
    expect(run.projectiles.every((shot) => shot.direction.x < 0), isTrue);
    _tick(run, .40);
    expect(run.projectiles.every((shot) => shot.eggFuse != null), isTrue);
    final snapshot = LiteRun.fromJson(run.toJson());
    _tick(snapshot, .75);
    expect(snapshot.projectiles.length, 3);
    _tick(snapshot, .18);
    expect(
      snapshot.projectiles.where((shot) => shot.kind == LiteProjectileKind.egg),
      isEmpty,
    );
  });

  test(
    'animal loss can unlock Doppelganger and rescales life by difficulty',
    () {
      for (final (difficulty, ratio) in [
        (LiteDifficulty.medio, .65),
        (LiteDifficulty.difficile, .30),
      ]) {
        var changed = 0;
        for (var seed = 200; seed < 290; seed++) {
          final run = _run(
            seed: seed,
            hero: LiteHero.pollo,
            difficulty: difficulty,
          );
          run.enemies.clear();
          run.obstacles.clear();
          run.shield = 0;
          run.projectiles.add(
            LiteProjectile(
              position: run.position,
              direction: const Point<double>(0, 0),
              speed: 1,
              remaining: 1,
              damage: 10000,
              fromEnemy: true,
            ),
          );
          _tick(run, .02);
          if (run.hero != LiteHero.doppelganger) continue;
          changed++;
          expect(run.hp, closeTo(run.maxHp * ratio, .00001));
          expect(
            run.unlockedHeroesFor(run.hero),
            contains(LiteHero.doppelganger),
          );
        }
        expect(changed, inInclusiveRange(3, 22));
      }
    },
  );

  test('solar stairs, four companions, rest and boss keep their state', () {
    var run = _run(seed: 240);
    for (var i = 0; i < 2; i++) {
      _clear(run);
      run.position = run.portalPosition;
      expect(run.advance(LiteBiome.dungeon), isTrue);
    }
    _clear(run);
    final gate = run.obstacles.singleWhere((wall) => wall.solarGate);
    gate.hp = 1;
    run.position = gate.center - const Point<double>(1, 0);
    expect(run.attack(gate.center), isTrue);
    _tick(run, .4);
    expect(run.solarStairs, gate.center);
    expect(run.enterSolarDungeon(), isTrue);
    expect(run.solarPhase, LiteSolarPhase.courtyard);
    expect(
      run.enemies.where((enemy) => enemy.kind == LiteEnemyKind.solrel),
      hasLength(1),
    );
    run.enemies.clear();
    _tick(run, .02);
    expect(
      run.enemies.map((enemy) => enemy.kind),
      unorderedEquals([
        LiteEnemyKind.eliteSolare,
        LiteEnemyKind.guardiaSolare,
        LiteEnemyKind.guardiaSolare,
        LiteEnemyKind.aberrazioneSolare,
      ]),
    );
    final gold = run.obser;
    run.enemies.clear();
    _tick(run, .02);
    expect(run.obser, gold + 72);
    run = LiteRun.fromJson(run.toJson());
    expect(run.solarBossWaiting && run.restHub, isTrue);
    _tick(run, 1);
    expect(run.obser, gold + 72);
    run.position = run.portalPosition;
    expect(run.enterSolarBoss(), isTrue);
    expect(run.enemies.single.kind, LiteEnemyKind.guardianoSolare);
    expect(run.enterSolarBoss(), isFalse);
    run.enemies.clear();
    _tick(run, .02);
    expect(run.obser, gold + 72 + 96);
    expect(run.solarPhase, LiteSolarPhase.cleared);
    expect(run.unlockedHeroesFor(run.hero), contains(LiteHero.guardianoSolare));
  });

  test('a solar hero faces the exact lunar formation in room nine', () {
    final run = LiteRun(
      seed: 242,
      hero: LiteHero.guardiaSolare,
      weapon: LiteWeapon.spadaScudo,
      biome: LiteBiome.dungeon,
    );
    expect(
      run.enemies.map((enemy) => enemy.kind),
      containsAll([LiteEnemyKind.guardiaLunare, LiteEnemyKind.slime]),
    );
    for (var i = 0; i < 8; i++) {
      _clear(run);
      run.position = run.portalPosition;
      expect(run.advance(), isTrue);
    }
    expect(run.stage, 8);
    expect(
      run.enemies.map((actor) => actor.kind),
      unorderedEquals([
        LiteEnemyKind.custodeLunare,
        LiteEnemyKind.eliteLunare,
        LiteEnemyKind.eliteLunare,
        LiteEnemyKind.guardiaLunare,
        LiteEnemyKind.guardiaLunare,
        LiteEnemyKind.guardiaLunare,
      ]),
    );
  });

  test('the second act survives reloads and grants each room reward once', () {
    var run = _run()..stage = 11;
    _clear(run);
    run.position = run.portalPosition;
    expect(run.enterRestHub(), isTrue);
    run.position = run.portalPosition;
    expect(run.enterSecondAct(LiteRealm.inferno), isTrue);
    expect(run.enterSecondAct(LiteRealm.inferno), isFalse);
    expect(run.arenaSpeed, closeTo(1.4, .000001));
    final start = run.obser;
    for (var visit = 1; visit <= LiteSecondAct.actTwoRooms; visit++) {
      _clear(run);
      expect(run.actRoom, visit);
      final cleared = run.obser;
      run = LiteRun.fromJson(run.toJson());
      expect(run.realm, LiteRealm.inferno);
      expect(run.arenaSpeed, closeTo(1.4, .000001));
      _tick(run, .2);
      expect(run.obser, cleared);
      if (visit == LiteSecondAct.actTwoRooms) break;
      expect(
        run.takeActRelic(
          [
            LiteActRelic.fendente,
            LiteActRelic.custodia,
            LiteActRelic.iride,
          ][visit - 1],
        ),
        isTrue,
      );
      expect(run.takeActRelic(LiteActRelic.fendente), isFalse);
      run.position = run.portalPosition;
      expect(run.advanceActTwo(), isTrue);
    }
    expect(run.obser, start + 3 * 24 + 62);
    expect(run.relicDamage, closeTo(.04, .0001));
    expect(run.moveActRelic(2, -1), isTrue);
    expect(run.relicDamage, closeTo(.07, .0001));
    expect(run.relicMana, closeTo(.40, .0001));
    expect(run.relicProtection, closeTo(.08, .0001));
    expect(
      run.unlockedHeroesFor(run.hero),
      containsAll([
        LiteHero.demoneMinore,
        LiteHero.demoneIntermedio,
        LiteHero.demoneMaggiore,
        LiteHero.diavolo,
      ]),
    );
    run.position = run.portalPosition;
    expect(run.advance(), isTrue);
    expect(run.stage, 12);
    expect(run.inActTwo, isFalse);
    expect(run.actRelics, hasLength(3));
  });

  test('Divoramitu only accepts hits during its leap', () {
    final run = _run();
    final beast = LiteEnemy(
      800,
      LiteEnemyKind.divoramitu,
      const Point<double>(16, 11),
      280,
    );
    run.obstacles.clear();
    run.enemies
      ..clear()
      ..add(beast);
    void shoot() {
      run.projectiles.add(
        LiteProjectile(
          position: beast.position,
          direction: const Point(0, 0),
          speed: 1,
          remaining: .21,
          damage: 25,
          magic: true,
        ),
      );
    }

    shoot();
    _tick(run, .3);
    expect(beast.hp, beast.maxHp);
    for (var i = 0; i < 360 && !beast.burrow!.exposed; i++) {
      _tick(run, 1 / 120);
    }
    expect(beast.burrow!.exposed, isTrue);
    final axis = beast.hitboxAxis;
    final transverse = Point<double>(-axis.y, axis.x);
    expect(
      beast.hitboxContains(
        beast.position + axis * (beast.hitboxHalfLength + .5),
      ),
      isTrue,
    );
    expect(
      beast.hitboxContains(
        beast.position + transverse * (beast.hitboxRadius + .1),
      ),
      isFalse,
    );
    shoot();
    _tick(run, .035);
    expect(beast.hp, lessThan(beast.maxHp));
  });
}
