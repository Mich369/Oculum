import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _campaign(
  int seats, {
  bool revised = true,
  bool quantity = false,
  bool routed = true,
  int seed = 251,
  LiteHero hero = LiteHero.evasore,
  LiteDifficulty difficulty = LiteDifficulty.medio,
}) => LiteRun(
  seed: seed,
  hero: hero,
  weapon: LiteWeapon.arco,
  difficulty: difficulty,
  biome: LiteBiome.campo,
  playerCount: seats,
  explorationRoutes: routed,
  suspendedRoutes: routed,
  compassChambers: routed,
  canonicalEncounters: true,
  cyclicFloorEncounters: true,
  bossShieldRules: true,
  coopOpeningLifeBalance: revised,
  coopOpeningQuantityBalance: quantity,
);

LiteRun _roundTrip(LiteRun run, {bool replica = false}) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: replica)))
      as Map<String, dynamic>,
  fromCoopFrame: replica,
);

void _enter(LiteRun run, int floor, LiteBiome biome) {
  run
    ..stage = floor - 1
    ..stageClear = true
    ..position = run.portalPosition;
  expect(run.advanceCoop(biome), isTrue);
  expect(run.stage, floor);
}

List<double> _life(LiteRun run) =>
    run.enemies.map((enemy) => enemy.maxHp).toList();

({int shots, int ticks}) _defeatOpeningFoe(int seats, {required bool revised}) {
  final run = _campaign(seats, revised: revised, routed: false);
  final target = run.enemies.first;
  // Isolate the same ranged encounter while retaining its generated Life.
  run.enemies.retainWhere((foe) => foe == target);
  run.obstacles.clear();
  run.position = const Point(13, 11);
  target
    ..position = const Point(17, 11)
    ..stunned = 12;
  for (var seat = 1; seat < seats; seat++) {
    final account = 'archer-$seat';
    expect(
      run.addCoopFighter(account, account, LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    run.coopFighter(account)!.position = Point(13, 11 + (seat - 3) * .3);
  }

  const step = 1 / 120;
  for (var tick = 0; tick < 1200; tick++) {
    if (tick % 90 == 0) {
      expect(run.attack(target.position), isTrue);
      for (var seat = 1; seat < seats; seat++) {
        expect(
          run.setCoopControls(
            'archer-$seat',
            const Point(0, 0),
            target.position,
            attack: true,
          ),
          isTrue,
        );
      }
    }
    run.step(step);
    if (target.hp <= 0) {
      final guests = run.coopFighters.fold<int>(0, (shots, fighter) {
        expect(fighter.arrows, lessThan(LiteRun.bowCapacity));
        return shots + LiteRun.bowCapacity - fighter.arrows;
      });
      return (
        shots: LiteRun.bowCapacity - run.arrows + guests,
        ticks: tick + 1,
      );
    }
  }
  fail('Il gruppo non ha abbattuto il bersaglio entro 10 secondi.');
}

void _step(LiteRun run, int ticks) {
  for (var tick = 0; tick < ticks; tick++) {
    run.step(1 / 120);
  }
}

enum _HitRecipient { host, guest, summon }

double _openingHit(
  int seats,
  LiteBiome biome,
  _HitRecipient recipient, {
  required bool revised,
  bool restoreShot = false,
}) {
  final original = LiteRun(
    seed: 251,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    difficulty: LiteDifficulty.medio,
    biome: biome,
    playerCount: seats,
    coopOpeningLifeBalance: true,
    coopOpeningQuantityBalance: true,
    coopOpeningDamageBalance: revised,
  );
  final ranged = biome == LiteBiome.campo;
  final target = Point<double>(ranged ? 12.35 : 11.12, 11);
  original
    ..shield = 200
    ..position = recipient == _HitRecipient.host ? target : const Point(3, 11);
  original.obstacles.clear();
  original.fauna.clear();
  final enemy = original.enemies.first;
  original.enemies.retainWhere((foe) => foe == enemy);
  enemy
    ..position = const Point(10, 11)
    ..guard = null
    ..attackTarget = target
    ..windup = .001;
  if (recipient == _HitRecipient.guest) {
    expect(
      original.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.arco,
      ),
      isTrue,
    );
    original.coopFighters.single
      ..position = target
      ..shield = 200;
  } else if (recipient == _HitRecipient.summon) {
    original.clones.add(
      LiteClone(target, 200, LiteWeapon.guanti, summoned: true, id: 880)
        ..cooldown = 100,
    );
  }

  void acknowledgeGuestInput(LiteRun run) {
    if (recipient != _HitRecipient.guest) return;
    expect(
      run.setCoopControls('guest', const Point(0, 0), target, attack: false),
      isTrue,
    );
  }

  LiteRun run = original;
  acknowledgeGuestInput(run);
  if (restoreShot) {
    run.step(1 / 120);
    expect(run.projectiles, hasLength(1));
    expect(run.projectiles.single.fromEnemy, isTrue);
    // The enemy can die while the shot is in the air.
    run.enemies.clear();
    run = _roundTrip(run, replica: true);
    acknowledgeGuestInput(run);
  }
  for (var tick = 0; tick < 50; tick++) {
    final remaining = switch (recipient) {
      _HitRecipient.host => run.shield,
      _HitRecipient.guest => run.coopFighters.single.shield,
      _HitRecipient.summon => run.clones.single.hp,
    };
    if (remaining < 200) return 200 - remaining;
    if (recipient == _HitRecipient.summon) run.clones.single.position = target;
    run.step(1 / 120);
  }
  fail('No enemy hit for ${biome.name}: ${recipient.name}.');
}

void main() {
  test(
    'the opening wave scales Life from the admitted seats before a join',
    () {
      const table = [1.0, 2.3, 3.6, 5.0, 6.4, 7.8];
      for (final routed in [false, true]) {
        final solo = _campaign(1, routed: routed);
        expect(solo.enemies, hasLength(3));
        for (final (index, factor) in table.indexed) {
          final run = _campaign(index + 1, routed: routed);
          expect(run.coopFighters, isEmpty);
          expect(run.enemies, hasLength(solo.enemies.length));
          expect(run.quests.first.target, solo.quests.first.target);
          for (final (slot, foe) in run.enemies.indexed) {
            final original = solo.enemies[slot];
            expect(run.threatRankFor(foe), LiteThreatRank.normal);
            expect(foe.kind, original.kind);
            expect(foe.position, original.position);
            final base =
                original.kind.health * LiteDifficulty.medio.enemyStrength;
            final balance = original.maxHp / base.roundToDouble();
            expect(
              foe.maxHp,
              closeTo((base * factor).roundToDouble() * balance, 1e-8),
              reason: 'Indice squadra $index, slot $slot, percorsi $routed',
            );
          }
        }
      }
    },
  );

  test('standard solo waves leave room for every body in Difficile', () {
    for (final suspended in [false, true]) {
      for (final biome in [
        LiteBiome.dungeon,
        LiteBiome.foresta,
        LiteBiome.postea,
      ]) {
        final run = LiteRun(
          seed: 3,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          difficulty: LiteDifficulty.difficile,
          biome: biome,
          explorationRoutes: true,
          suspendedRoutes: suspended,
          compassChambers: suspended,
          cyclicFloorEncounters: true,
          canonicalEncounters: suspended,
          bossShieldRules: suspended,
        );
        run
          ..stage = 15
          ..stageClear = true
          ..position = run.portalPosition;
        expect(run.advance(biome), isTrue);
        expect(run.stage, 16);
        expect(run.arenaTrial, isNull);

        final formation = run.enemies.toList();
        expect(formation, hasLength(7));
        expect(run.quests.first.target, formation.length);
        for (final (index, enemy) in formation.indexed) {
          for (final other in formation.skip(index + 1)) {
            expect(
              enemy.position.distanceTo(other.position),
              greaterThanOrEqualTo(enemy.radius + other.radius),
              reason:
                  'Geometry $suspended, ${biome.name}: '
                  '${enemy.kind.name} and ${other.kind.name} overlap',
            );
          }
        }
        final saved = _roundTrip(run);
        expect(
          saved.enemies.map((enemy) => enemy.position),
          formation.map((enemy) => enemy.position),
        );
      }
    }
  });

  test('the floor 8 opening wave spawns with space around each body', () {
    for (final (seed, savedRng) in [(251, 1501), (466, null)]) {
      LiteRun campaign({required bool revised}) {
        final run = _campaign(6, seed: seed, revised: revised);
        if (savedRng != null) {
          return LiteRun.fromJson(run.toJson()..['rng'] = savedRng);
        }
        return run;
      }

      final run = campaign(revised: true);
      final previous = campaign(revised: false);
      _enter(run, 8, LiteBiome.campo);
      _enter(previous, 8, LiteBiome.campo);
      expect(run.arenaTrial, isNull);
      expect(run.enemies, hasLength(7));
      expect(run.quests.first.target, run.enemies.length);

      final formation = run.enemies.toList();
      for (final (index, enemy) in formation.indexed) {
        final oldEnemy = previous.enemies[index];
        expect((enemy.id, enemy.kind), (oldEnemy.id, oldEnemy.kind));
        if (enemy.chamberSeat != null) {
          expect(enemy.position, oldEnemy.position);
        }
        if (enemy.guard case final guard?) {
          expect(guard.post, enemy.position);
        }
        final samples = [
          enemy.position,
          for (final facing in LiteActorFacing.values)
            enemy.position + facing.direction * enemy.radius,
        ];
        for (final sample in samples) {
          expect(
            run.suspendedPlatforms.any((slab) => slab.contains(sample)),
            isTrue,
          );
        }
        expect(
          run.obstacles.any(
            (wall) => wall.visibleAt(enemy.position, enemy.radius),
          ),
          isFalse,
        );
        for (final other in formation.skip(index + 1)) {
          expect(
            enemy.position.distanceTo(other.position),
            greaterThanOrEqualTo(enemy.radius + other.radius),
            reason:
                'Seed $seed: opening enemies ${enemy.id} and ${other.id} overlap',
          );
        }
      }

      expect(run.toJson()['rng'], previous.toJson()['rng']);
      for (final replica in [true, false]) {
        final restored = _roundTrip(run, replica: replica);
        expect(
          restored.enemies.map((enemy) => enemy.position),
          formation.map((enemy) => enemy.position),
        );
      }
    }
  });

  test('a dungeon opening elite leaves space for the champion pups', () {
    final current = _campaign(6, seed: 2);
    final previous = _campaign(6, seed: 2, revised: false);
    for (final run in [current, previous]) {
      _enter(run, 1, LiteBiome.dungeon);
      _enter(run, 2, LiteBiome.dungeon);
      expect(run.arenaTrial, isNull);
    }

    final elite = current.enemies.singleWhere(
      (enemy) => enemy.kind == LiteEnemyKind.pustryth,
    );
    final oldElite = previous.enemies.singleWhere(
      (enemy) => enemy.id == elite.id,
    );
    expect(elite.maxHp, oldElite.maxHp);
    expect(elite.position, oldElite.position);
    final boss = current.enemies.singleWhere(
      (enemy) => enemy.chamberSeat != null,
    );
    final pups = current.enemies.where((enemy) => enemy.pupParent == boss.id);
    expect(pups, hasLength(2));
    for (final pup in pups) {
      expect(
        pup.position,
        previous.enemies.singleWhere((enemy) => enemy.id == pup.id).position,
      );
      expect(
        pup.position.distanceTo(elite.position),
        greaterThanOrEqualTo(pup.radius + elite.radius),
      );
    }
    expect(current.quests.first.target, previous.quests.first.target);
  });

  test('actual host and guest arrows defeat the opening foe', () {
    for (final seats in [2, 6]) {
      final legacy = _defeatOpeningFoe(seats, revised: false);
      final current = _defeatOpeningFoe(seats, revised: true);
      expect(current.shots, greaterThanOrEqualTo(legacy.shots));
      expect(current.ticks, greaterThan(legacy.ticks));
    }
  });

  test('new Medio parties get the proposed ordinary enemy quantity', () {
    const expected = [3, 4, 5, 5, 6, 7];
    for (final (index, count) in expected.indexed) {
      final run = _campaign(index + 1, quantity: true);
      expect(run.enemies, hasLength(count));
      expect(run.quests.first.target, count);
      expect(run.enemies.every((enemy) => enemy.chamberSeat == null), isTrue);
      for (final (slot, foe) in run.enemies.indexed) {
        expect(foe.kind, LiteEnemyKind.scostubandito);
        expect(foe.maxHp, run.enemies.first.maxHp);
        expect(run.inExplorationAtrium(foe.position), isFalse);
        for (final other in run.enemies.skip(slot + 1)) {
          expect(
            foe.position.distanceTo(other.position),
            greaterThanOrEqualTo(foe.radius + other.radius),
          );
        }
      }
    }
  });

  test('preview, ordinary reinforcements and restored quests agree', () {
    final current = _campaign(6, quantity: true, seed: 2);
    final old = _campaign(6, seed: 2);
    final snapshots = [_roundTrip(current), _roundTrip(current, replica: true)];
    for (final run in [current, old, ...snapshots]) {
      _enter(run, 1, LiteBiome.dungeon);
      final preview = run.previewNextFloor(LiteBiome.dungeon)!;
      expect(preview.trial, isNull);
      expect(preview.openingEnemies, 4);
      expect(preview.openingReinforcements, run == old ? 0 : 3);
      _enter(run, 2, LiteBiome.dungeon);
      expect(
        run.quests.first.target,
        preview.openingEnemies + preview.openingReinforcements,
      );
      expect(run.enemies.where((foe) => foe.chamberSeat != null), hasLength(1));
      expect(
        run.enemies.where((foe) => foe.kind == LiteEnemyKind.pustryth),
        hasLength(1),
      );
      expect(run.enemies.where((foe) => foe.pupParent != null), hasLength(2));
    }
    for (final replica in snapshots) {
      expect(
        replica.enemies.map((foe) => (foe.id, foe.position)),
        current.enemies.map((foe) => (foe.id, foe.position)),
      );
    }
    expect(
      _roundTrip(old).toJson().containsKey('coopOpeningQuantity'),
      isFalse,
    );
  });

  test('real hits complete reinforced opening missions once', () {
    for (final floor in [0, 1]) {
      final run = _campaign(6, quantity: true, routed: false);
      if (floor != 0) _enter(run, floor, LiteBiome.campo);
      run
        ..level = 300
        ..hp = run.maxHp;
      run.obstacles.clear();
      final initial = run.enemies.toList();
      final quest = run.quests.first;
      expect(quest.target, greaterThan(_campaign(6).enemies.length));
      final startingObser = run.obser;
      final target = quest.target;
      expect(initial, hasLength(target));
      for (final (index, foe) in initial.indexed) {
        run.position = const Point(4, 11);
        for (final aside in run.enemies) {
          aside
            ..cooldown = 100
            ..chamberWait = 100
            ..position = const Point(26, 11);
        }
        foe.position = const Point(5.5, 11);
        expect(run.attack(foe.position), isTrue);
        _step(run, 144);
        expect(foe.hp, lessThanOrEqualTo(0));
        expect(quest.current, index + 1);
      }
      expect(quest.complete, isTrue);
      expect(run.obser, greaterThanOrEqualTo(startingObser + quest.reward));
      final resumed = _roundTrip(run);
      final claims = [resumed.obser, ...resumed.achievements];
      _step(resumed, 18);
      expect([resumed.obser, ...resumed.achievements], claims);
    }
  });

  test('ordinary hostile melee and rifle hits scale against human players', () {
    const factors = [1.0, 1.15, 1.25, 1.35, 1.45, 1.55];
    for (final biome in [LiteBiome.campo, LiteBiome.dungeon]) {
      for (final (index, factor) in factors.indexed) {
        for (final recipient in [
          _HitRecipient.host,
          if (index > 0) _HitRecipient.guest,
        ]) {
          final old = _openingHit(index + 1, biome, recipient, revised: false);
          final revised = _openingHit(
            index + 1,
            biome,
            recipient,
            revised: true,
          );
          expect(revised, closeTo(old * factor, 1e-8));
        }
      }
    }
  });

  test(
    'a tagged shot keeps its factor after a checkpoint without the shooter',
    () {
      for (final person in [_HitRecipient.host, _HitRecipient.guest]) {
        final original = _openingHit(
          6,
          LiteBiome.campo,
          person,
          revised: false,
          restoreShot: true,
        );
        expect(
          _openingHit(
            6,
            LiteBiome.campo,
            person,
            revised: true,
            restoreShot: true,
          ),
          closeTo(original * 1.55, 1e-8),
        );
      }
      for (final biome in [LiteBiome.campo, LiteBiome.dungeon]) {
        final base = _openingHit(
          6,
          biome,
          _HitRecipient.summon,
          revised: false,
        );
        expect(
          _openingHit(6, biome, _HitRecipient.summon, revised: true),
          closeTo(base, 1e-8),
        );
      }
    },
  );

  test('saved parties keep their balance while guests are disconnected', () {
    final run = _campaign(6);
    for (var seat = 1; seat < 6; seat++) {
      expect(
        run.addCoopFighter(
          'player-$seat',
          'Ospite $seat',
          LiteHero.evasore,
          LiteWeapon.arco,
        ),
        isTrue,
      );
    }
    run.suspendCoopControls();
    expect(run.coopFighters.every((fighter) => !fighter.connected), isTrue);
    final frame = _roundTrip(run, replica: true);
    final resumed = _roundTrip(run)..suspendCoopControls();
    expect(frame.playerCount, 6);
    expect(resumed.playerCount, 6);
    expect(_life(frame), _life(run));
    expect(_life(resumed), _life(run));
    expect(resumed.toJson()['coopOpeningLife'], 1);
    _enter(resumed, 1, LiteBiome.campo);
    _enter(run, 1, LiteBiome.campo);
    expect(_life(resumed), _life(run));

    final old = LiteRun.fromJson(resumed.toJson()..remove('coopOpeningLife'));
    _enter(old, 1, LiteBiome.campo);
    expect(_life(old), isNot(_life(resumed)));
    expect(old.toJson().containsKey('coopOpeningLife'), isFalse);
  });

  test('other difficulties and authored Solar or seed 67 waves keep Life', () {
    for (final difficulty in LiteDifficulty.values) {
      if (difficulty == LiteDifficulty.medio) continue;
      expect(
        _life(_campaign(6, difficulty: difficulty)),
        _life(_campaign(6, difficulty: difficulty, revised: false)),
      );
    }
    expect(
      _life(_campaign(6, seed: 67)),
      _life(_campaign(6, seed: 67, revised: false)),
    );
    final solar = _campaign(6, hero: LiteHero.guardianoSolare);
    final previous = _campaign(
      6,
      hero: LiteHero.guardianoSolare,
      revised: false,
    );
    _enter(solar, 8, LiteBiome.campo);
    _enter(previous, 8, LiteBiome.campo);
    expect(_life(solar), _life(previous));
  });

  test('seated champions, authored trials and the final shield keep Life', () {
    final enabled = _campaign(6);
    final previous = _campaign(6, revised: false);
    _enter(enabled, 1, LiteBiome.campo);
    _enter(previous, 1, LiteBiome.campo);
    final champion = enabled.enemies.singleWhere(
      (enemy) => enemy.chamberSeat != null,
    );
    final oldChampion = previous.enemies.singleWhere(
      (enemy) => enemy.chamberSeat != null,
    );
    expect(champion.maxHp, oldChampion.maxHp);
    expect(champion.position, oldChampion.position);
    expect(
      enabled.enemies.first.maxHp,
      greaterThan(previous.enemies.first.maxHp),
    );

    for (final floor in [LiteRun.veyrthStage, LiteRun.finalStage]) {
      final current = _campaign(6);
      final old = _campaign(6, revised: false);
      _enter(current, floor, LiteBiome.campo);
      _enter(old, floor, LiteBiome.campo);
      expect(_life(current), _life(old));
      expect(
        current.enemies.first.bossShieldCapacity,
        old.enemies.first.bossShieldCapacity,
      );
    }
    final fixture = _campaign(6);
    final trial =
        [
          for (var floor = 2; floor < LiteRun.veyrthStage; floor++)
            for (final biome in LiteBiome.values) (floor: floor, biome: biome),
        ].firstWhere((entry) {
          fixture.stage = entry.floor - 1;
          return fixture.previewNextFloor(entry.biome)?.trial != null;
        });
    final trialOld = _campaign(6, revised: false);
    _enter(fixture, trial.floor, trial.biome);
    _enter(trialOld, trial.floor, trial.biome);
    expect(fixture.arenaTrial, isNotNull);
    expect(_life(fixture), _life(trialOld));
  });
}
