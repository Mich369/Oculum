import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

import '../tool/verifica-ali-sospese.dart' show endOf;

const _raider = 'affogato_razziatore_delle_fronde';
const _crab = 'habitat_affogato_granchio_delle_anfore';
const _guest = 'guest';

LiteRun _wing(
  int seed, {
  bool usePools = true,
  bool coop = false,
  LiteDifficulty difficulty = LiteDifficulty.difficile,
}) {
  final run = LiteRun(
    seed: seed,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    biome: LiteBiome.dungeon,
    difficulty: difficulty,
    explorationRoutes: true,
    suspendedRoutes: true,
    canonicalEncounters: usePools,
    playerCount: coop ? 2 : 1,
  );
  if (coop) {
    expect(
      run.addCoopFighter(_guest, 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
  }
  run.position = endOf(run, LiteMapSector.alaBassa);
  run.step(.015);
  return run;
}

Iterable<LiteEnemy> _local(LiteRun run) => run.enemies.where(
  (enemy) =>
      run.isFloorWingEnemy(enemy) &&
      run.floorWingTerrainAt(enemy.position) ==
          LiteFloorWingTerrain.drownedRealm,
);

String _signature(LiteRun run, LiteEnemy enemy) =>
    '${run.secretRosterMoves(enemy).map((move) => move.id).join(':')}:${run.canonicalOpenFor(enemy)}';

Map<String, dynamic> _wire(LiteRun run, {bool effects = false}) =>
    jsonDecode(jsonEncode(run.toJson(includeEffects: effects)))
        as Map<String, dynamic>;

void main() {
  test('canonical wing groups vary reproducibly without replacing the main encounter', () {
    final kits = <String, Set<String>>{_raider: {}, _crab: {}};
    final encounters = <String>{};
    for (var seed = 186; seed < 206; seed++) {
      final run = _wing(seed);
      final legacy = _wing(seed, usePools: false);
      expect(
        run.enemies
            .where((e) => !run.isFloorWingEnemy(e))
            .map((e) => (e.id, e.kind)),
        legacy.enemies
            .where((e) => !legacy.isFloorWingEnemy(e))
            .map((e) => (e.id, e.kind)),
      );
      final enemies = _local(run).toList();
      expect(enemies.length, _local(legacy).length);
      if (enemies.isEmpty) continue;
      final species = enemies.map(run.secretEnemyId).toList();
      expect(species.toSet().length, species.length);
      if (species.length == 3) expect(species, contains(_crab));
      encounters.add(species.join(':'));
      final replica = LiteRun.fromJson(
        _wire(run, effects: true),
        fromCoopFrame: true,
      );
      expect(_local(replica).map(replica.secretEnemyId), species);
      for (final enemy in enemies) {
        final species = run.secretEnemyId(enemy)!;
        if (!kits.containsKey(species)) continue;
        final active = run
            .secretRosterMoves(enemy)
            .map((move) => move.id)
            .toSet();
        final candidates = run.canonicalSkillCandidates(enemy);
        expect(candidates.toSet(), hasLength(9));
        expect(active, hasLength(3));
        expect(active.difference(candidates.toSet()), isEmpty);
        expect(active, isNot(contains(run.canonicalOpenFor(enemy))));
        final copy = replica.enemies.singleWhere((e) => e.id == enemy.id);
        expect(_signature(replica, copy), _signature(run, enemy));
        kits[species]!.add(_signature(run, enemy));
      }
    }
    expect(encounters.length, greaterThan(1));
    expect(kits.values.map((set) => set.length), everyElement(greaterThan(1)));
  });

  test('legacy runs retain their unchanged roster and Easy has no raider in this wing', () {
    final old = _wing(196, usePools: false);
    expect(old.toJson().containsKey('canonPools'), isFalse);
    final restore = LiteRun.fromJson(_wire(old));
    expect(restore.canonicalEncounters, isFalse);
    expect(_local(restore).map(restore.secretEnemyId).toSet(), {
      'base_affogato_04',
      _crab,
      'eiva_razza_cisterne_variante_natura',
    });
    for (final seed in [192, 196, 204]) {
      final easy = _wing(seed, difficulty: LiteDifficulty.facile);
      expect(_local(easy).map(easy.secretEnemyId), isNot(contains(_raider)));
    }
  });

  test('raider announces an actual hit and the guest sees the same area', () {
    final run = Iterable.generate(20, (i) => _wing(186 + i, coop: true))
        .firstWhere(
          (world) =>
              _local(world).any((e) => world.secretEnemyId(e) == _raider),
        );
    final raider = _local(run)
        .firstWhere((e) => run.secretEnemyId(e) == _raider);
    final tile = run.floorRooms.singleWhere(
      (room) => room.sector == LiteMapSector.alaBassa,
    );
    run.enemies.removeWhere((e) => e != raider);
    run.obstacles.clear();
    run.projectiles.clear();
    raider
      ..position = tile.center
      ..cooldown = 0
      ..combatCycle = 0;
    run.position = tile.center + const Point<double>(1.2, 0);
    run.shield = 0;
    final fighter = run.coopFighter(_guest)!;
    fighter.position = tile.center - const Point<double>(3, 1);
    final hp = run.hp;
    final guestHp = fighter.hp;

    run.step(.04);
    final cue = run.secretRosterCue(raider)!;
    expect(cue.covers(run.position), isTrue);
    expect(cue.covers(fighter.position), isFalse);
    final client = OculumLiteCoop(
      runId: 'pool-frame',
      localAccount: _guest,
      send: (_) async => true,
    );
    addTearDown(client.dispose);
    client.receive(
      {
        'runId': client.runId,
        'kind': 'playState',
        'frame': 1,
        'world': _wire(run, effects: true),
      },
      account: 'master',
      sessionId: 'host',
      verifiedMaster: true,
    );
    final replica = client.run!;
    final guestCue = replica.secretRosterCue(
      replica.enemies.singleWhere((e) => e.id == raider.id),
    )!;
    expect(
      (
        guestCue.id,
        guestCue.origin,
        guestCue.target,
        guestCue.radius,
        guestCue.remaining,
      ),
      (cue.id, cue.origin, cue.target, cue.radius, cue.remaining),
    );
    final resumed = LiteRun.fromJson(_wire(run));
    final same = resumed.enemies.singleWhere((e) => e.id == raider.id);
    expect(resumed.secretRosterCue(same)?.id, cue.id);
    for (var tick = 0; tick < 85 && same.attacking; tick++) {
      resumed.step(.012);
    }
    expect(same.attacking, isFalse);
    expect(resumed.hp, lessThan(hp));
    expect(resumed.coopFighter(_guest)!.hp, guestHp);
  });

  test('crab announces a shell charge but neither crosses cover nor hits through it', () {
    bool hasRam(LiteRun world) => _local(world).any(
      (e) =>
          world.secretEnemyId(e) == _crab &&
          world.secretRosterMoves(e).any((move) => move.id == 'urn-ram'),
    );
    final world = Iterable.generate(
      80,
      (i) => _wing(186 + i),
    ).firstWhere(hasRam);
    final crab = _local(world)
        .firstWhere((e) => world.secretEnemyId(e) == _crab);
    final tile = world.floorRooms.singleWhere(
      (room) => room.sector == LiteMapSector.alaBassa,
    );
    final at = tile.center;
    world.enemies.removeWhere((e) => e != crab);
    world.obstacles.clear();
    world.projectiles.clear();
    world.position = at + const Point<double>(3.45, 0);
    world.shield = 0;
    crab
      ..position = at
      ..combatCycle = world
          .secretRosterMoves(crab)
          .indexWhere((skill) => skill.id == 'urn-ram')
      ..cooldown = 0;
    world.step(.04);
    expect(world.secretRosterCue(crab)?.id, 'urn-ram');
    final snap = _wire(world, effects: true);
    final originalLife = world.hp;
    for (final cover in [false, true]) {
      final run = LiteRun.fromJson(snap);
      final actor = run.enemies.singleWhere((e) => e.id == crab.id);
      if (cover) {
        run.obstacles.add(LiteObstacle(at.x + 1.6, at.y - 1.2, .30, 2.4));
      }
      for (var tick = 0; tick < 85 && actor.attacking; tick++) {
        run.step(.012);
      }
      expect(actor.attacking, isFalse);
      if (cover) {
        expect(actor.position.x, lessThan(at.x + 1.6));
        expect(run.hp, originalLife);
      } else {
        expect(actor.position.x, greaterThan(at.x + 2.8));
        expect(run.hp, lessThan(originalLife));
      }
    }
  });
}
