import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _newRun({
  LiteDifficulty difficulty = LiteDifficulty.medio,
  LiteHero hero = LiteHero.evasore,
  bool coop = false,
  bool cyclic = true,
  bool routes = false,
}) {
  final run = LiteRun(
    seed: 251,
    hero: hero,
    weapon: LiteWeapon.spadaScudo,
    difficulty: difficulty,
    explorationRoutes: routes,
    suspendedRoutes: routes,
    compassChambers: routes,
    canonicalEncounters: routes,
    cyclicFloorEncounters: cyclic,
    playerCount: coop ? 2 : 1,
  );
  if (coop) {
    expect(
      run.addCoopFighter('ospite', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
  }
  return run;
}

LiteRun _atStartOf(
  LiteRun run,
  int floor, {
  LiteBiome biome = LiteBiome.campo,
}) {
  run
    ..stage = floor - 1
    ..stageClear = true
    ..position = run.portalPosition;
  expect(
    run.playerCount > 1 ? run.advanceCoop(biome) : run.advance(biome),
    isTrue,
    reason: 'ingresso al piano $floor',
  );
  return run;
}

List<LiteEnemy> _champions(LiteRun run) =>
    run.enemies.where((enemy) => enemy.chamberSeat == run.stage).toList();

List<LiteEnemy> _openPrincipalEncounter(LiteRun run) {
  final opening = _champions(run);
  if (opening.isNotEmpty) return opening;
  // Simulate clearing the residents to exercise actual reinforcement logic.
  run.enemies.clear();
  run.step(.01);
  return _champions(run);
}

void main() {
  test('piano 0 identico, compresi mappa, missioni e stato casuale', () {
    final newRun = _newRun(routes: true).toJson()..remove('floorCycle');
    expect(newRun, _newRun(cyclic: false, routes: true).toJson());
  });

  for (final difficulty in LiteDifficulty.values) {
    for (final coop in [false, true]) {
      test(
        '${difficulty.name} ${coop ? 'co-op' : 'solo'}: ciclo fisico 1–22',
        () {
          final run = _newRun(difficulty: difficulty, coop: coop, routes: true);
          for (var floor = 1; floor <= 22; floor++) {
            run
              ..stage = floor - 1
              ..stageClear = true;
            final preview = run.previewNextFloor(LiteBiome.campo)!;
            final (category, rank) = switch (floor % 3) {
              1 => (LiteEncounter.elite, LiteThreatRank.elite),
              2 => (LiteEncounter.miniBoss, LiteThreatRank.miniBoss),
              _ => (LiteEncounter.boss, LiteThreatRank.boss),
            };
            expect(preview.encounter, category, reason: 'piano $floor');
            _atStartOf(run, floor);
            expect(run.encounter, category);
            expect(run.quests, hasLength(3));
            expect(run.inExplorationAtrium(run.position), isTrue);
            final defenders = _openPrincipalEncounter(run);
            expect(
              defenders,
              hasLength(coop && (floor == 3 || floor == 9) ? 2 : 1),
              reason: 'piano $floor',
            );
            final spawn = run.position;
            for (final defender in defenders) {
              expect(defender.kind, preview.special);
              expect(run.threatRankFor(defender), rank);
              expect(defender.position.distanceTo(spawn), greaterThan(14));
              if (category == LiteEncounter.boss)
                expect(defender.kind.boss, isTrue);
            }
            final replica = LiteRun.fromJson(
              run.toJson(includeEffects: true),
              fromCoopFrame: coop,
            );
            expect(replica.encounter, category);
            expect(
              _champions(replica).map(replica.threatRankFor),
              List.filled(defenders.length, rank),
            );
          }
        },
      );
    }
  }

  test('vecchio checkpoint non adotta il ciclo al prossimo piano', () {
    final original = _atStartOf(_newRun(cyclic: false, routes: true), 1);
    final frame = original.toJson();
    expect(frame.containsKey('floorCycle'), isFalse);
    final restored = LiteRun.fromJson(frame);
    expect(restored.encounter, LiteEncounter.ordinary);
    expect(_atStartOf(restored, 2).encounter, LiteEncounter.ordinary);
    expect(restored.toJson().containsKey('floorCycle'), isFalse);
    expect(_atStartOf(restored, 6).encounter, LiteEncounter.elite);
  });

  test('Veyrth e Arconte restano incontri distinti', () {
    final run = _newRun(routes: true);
    for (final (floor, kind, category) in [
      (23, LiteEnemyKind.veyrth, LiteEncounter.boss),
      (24, LiteEnemyKind.arconte, LiteEncounter.finalBoss),
    ]) {
      _atStartOf(run, floor);
      expect(run.encounter, category);
      expect(_champions(run).single.kind, kind);
      expect(run.quests, hasLength(3));
    }
  });

  test('campagna solare conserva la visita del Custode al piano 8', () {
    final run = _atStartOf(_newRun(hero: LiteHero.lusierTre), 8);
    expect(run.encounter, LiteEncounter.ordinary);
    expect(_champions(run).single.kind, LiteEnemyKind.custodeLunare);
    expect(run.quests, hasLength(3));
  });

  test('la selezione e gli eventi ordinari restano disponibili a Postea', () {
    final oldRun = _atStartOf(
      _newRun(cyclic: false),
      5,
      biome: LiteBiome.postea,
    );
    final newRun = _atStartOf(_newRun(), 5, biome: LiteBiome.postea);
    expect(newRun.arenaEventKind, LiteArenaEventKind.pressa);
    expect(newRun.arenaEventKind, oldRun.arenaEventKind);
    expect(newRun.arenaTrial, oldRun.arenaTrial);
    expect(
      newRun.quests.map((quest) => quest.id),
      oldRun.quests.map((quest) => quest.id),
    );
  });

  test(
    'i colpi reali completano la prima ondata e la quest maggiore una volta',
    () {
      var run = _atStartOf(_newRun(), 1);
      run
        ..level = 300
        ..hp = run.maxHp;
      run.obstacles.clear();
      final opening = _champions(run).single;
      final initial = run.enemies.length;
      expect(run.quests[0].target, initial);
      final recorded = run.enemies.toList()..remove(opening);
      recorded.insert(0, opening);
      for (final (index, enemy) in recorded.indexed) {
        run.position = const Point(4, 11);
        for (final other in run.enemies) {
          other
            ..cooldown = 100
            ..chamberWait = 100
            ..position = const Point(26, 11);
        }
        enemy.position = const Point(5.5, 11);
        expect(run.attack(enemy.position), isTrue);
        for (var tick = 0; tick < 54; tick++) {
          run.step(1 / 120);
        }
        expect(enemy.hp, lessThanOrEqualTo(0));
        expect(run.quests[0].current, index + 1);
        expect(run.quests[2].complete, index + 1 == initial);
      }
      expect(run.stageClear, isTrue);
      final claims = [run.obser, run.crystals, ...run.achievements];
      run = LiteRun.fromJson(run.toJson());
      run.step(.2);
      expect([run.obser, run.crystals, ...run.achievements], claims);
    },
  );

  test('i nuovi piani Boss conservano bivi, ali, mercanti e trappole', () {
    for (final floor in [6, 12, 18]) {
      final original = _atStartOf(_newRun(cyclic: false, routes: true), floor);
      final redesigned = _atStartOf(_newRun(routes: true), floor);
      expect(redesigned.encounter, LiteEncounter.boss);
      expect(redesigned.hasFloorWings, isTrue);
      expect(redesigned.explorationLandmarks, original.explorationLandmarks);
      expect(redesigned.suspendedChestSites, original.suspendedChestSites);
      expect(redesigned.suspendedTrapSites, original.suspendedTrapSites);
      expect(redesigned.chamberCenter, original.chamberCenter);
      final replica = LiteRun.fromJson(
        redesigned.toJson(),
        fromCoopFrame: true,
      );
      expect(replica.hasFloorWings, isTrue);
      expect(replica.explorationLandmarks, original.explorationLandmarks);
    }
  });

  test('il ciclo rende il preavviso di un’élite successiva più rapido', () {
    final first = _atStartOf(_newRun(), 1);
    final next = _atStartOf(_newRun(), 4);
    double warning(LiteRun run) {
      final champion = _openPrincipalEncounter(run).single;
      run.enemies
        ..clear()
        ..add(champion);
      run.obstacles.clear();
      run.position = const Point(8, 11);
      champion
        ..position = const Point(12, 11)
        ..chamberWait = 0
        ..cooldown = 10;
      run.step(.01);
      return champion.chamberWarning!.remaining;
    }

    expect(warning(next), lessThan(warning(first)));
  });
}
