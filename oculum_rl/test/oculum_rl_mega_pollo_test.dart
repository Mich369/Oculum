import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/services/oculum_lite_progress.dart';
import 'package:oculum_rl/services/oculum_lite_saves.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _mega = LiteEnemyKind.megaPolloBionico;
const _player = Point<double>(11, 12);
const _boss = Point<double>(15, 12);

LiteRun _run({
  LiteHero hero = LiteHero.evasore,
  LiteWeapon weapon = LiteWeapon.arco,
  bool routes = false,
  int players = 1,
}) =>
    LiteRun(
        seed: 13,
        hero: hero,
        weapon: weapon,
        biome: LiteBiome.postea,
        difficulty: LiteDifficulty.medio,
        explorationRoutes: routes,
        playerCount: players,
      )
      ..position = _player
      ..enemies.clear()
      ..fauna.clear()
      ..obstacles.clear();

LiteEnemy _bringBoss(LiteRun run, {double cooldown = 100}) {
  final boss = LiteEnemy(608, _mega, _boss, 380)..cooldown = cooldown;
  run.enemies.add(boss);
  return boss;
}

void _advance(
  LiteRun run,
  double seconds, {
  Point<double> move = const Point(0, 0),
}) {
  for (var tick = 0; tick < (seconds / .01).round(); tick++) {
    run.step(.01, move: move);
  }
}

LiteRun _reload(LiteRun run, {bool replica = false}) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: replica)))
      as Map<String, dynamic>,
);

void _temper(LiteRun run, int rank, [LiteCoopFighter? guest]) {
  run
    ..restHub = true
    ..obser = 200;
  if (guest == null) {
    run.ascensionDust = rank;
  } else {
    guest
      ..obser = 200
      ..ascensionDust = rank;
  }
  for (var step = 0; step < rank; step++) {
    expect(run.buyRestItem(LiteRestItem.tempra, fighter: guest), isTrue);
  }
  run.restHub = false;
}

LiteProjectile _fire(LiteRun run, LiteEnemy boss, [LiteCoopFighter? guest]) {
  if (guest == null) {
    expect(run.attack(boss.position), isTrue);
  } else {
    expect(
      run.setCoopControls(
        guest.account,
        const Point(0, 0),
        boss.position,
        attack: true,
      ),
      isTrue,
    );
  }
  for (
    var tick = 0;
    run.projectiles.every((p) => p.fromEnemy) && tick < 120;
    tick++
  ) {
    run.step(.01);
  }
  final shot = run.projectiles.singleWhere((p) => !p.fromEnemy);
  if (guest != null) {
    run.setCoopControls(
      guest.account,
      const Point(0, 0),
      boss.position,
      attack: false,
    );
  }
  return shot;
}

void _land(LiteRun run, LiteEnemy boss) {
  final before = boss.hp;
  for (var tick = 0; boss.hp == before && tick < 130; tick++) {
    run.step(.01);
  }
  expect(boss.hp, lessThan(before));
}

Iterable<LiteProjectile> _segugio(LiteRun run) => run.projectiles.where(
  (shot) => shot.kind == LiteProjectileKind.megaPolloSegugio,
);

void _nextSegugioWave(LiteRun run) {
  for (var tick = 0; tick < 200; tick++) {
    final existing = _segugio(run).toSet();
    run.step(.005);
    final launched = _segugio(run).where((shot) => !existing.contains(shot));
    if (launched.isEmpty) continue;
    expect(launched, hasLength(6));
    expect(launched.every((shot) => shot.fromEnemy), isTrue);
    return;
  }
  fail('No further Segugio wave before the deadline');
}

Iterable<Map<String, dynamic>> _seekingFrames(LiteRun run) =>
    (run.toJson()['projectiles'] as List)
        .cast<Map<String, dynamic>>()
        .where(
          (shot) => shot['kind'] == LiteProjectileKind.megaPolloSegugio.name,
        )
        .map((shot) => (shot['staffSeek'] as Map).cast<String, dynamic>());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the original bow hit reaches 50% and leaves nine stable fragments', () {
    final world = _run();
    final boss = _bringBoss(world);
    expect(boss.radius, closeTo(3 * LiteEnemyKind.pollo.radius, 1e-8));
    final arrow = _fire(world, boss);
    boss.hp = boss.maxHp / 2 + arrow.damage;
    expect(world.megaPolloFragments(boss), isEmpty);
    _land(world, boss);
    expect(boss.hp, 190);
    expect(boss.megaPolloPhase, 2);
    final flight = world.megaPolloFragments(boss).toList();
    expect(flight, hasLength(9));
    expect(flight.every((fragment) => fragment.height > 0), isTrue);
    expect(world.bossStatus, contains('Mega Pollo Bionico 2/2'));

    for (final replica in [false, true]) {
      final restored = _reload(world, replica: replica);
      final recovered = restored.enemies.single;
      expect(recovered.megaPolloPhase, 2);
      expect(restored.megaPolloFragments(recovered), flight);
      recovered
        ..hp = 260
        ..cooldown = 100
        ..windup = 0;
      _advance(restored, 1.1);
      expect(recovered.megaPolloPhase, 2);
      final landed = restored.megaPolloFragments(recovered).toList();
      expect(landed.every((fragment) => fragment.height == 0), isTrue);
      expect(landed.map((fragment) => fragment.ground).toSet(), hasLength(9));
      _fire(restored, recovered);
      _land(restored, recovered);
      expect(restored.megaPolloFragments(recovered), landed);
    }
  });

  for (final asGuest in [false, true]) {
    test(
      'actual rank II and III staff damage as ${asGuest ? 'guest' : 'host'}',
      () {
        for (final armored in [true, false]) {
          for (final rank in [2, 3]) {
            final world = asGuest
                ? _run(players: 2)
                : _run(
                    hero: LiteHero.curatorePeste,
                    weapon: LiteWeapon.scettro,
                  );
            LiteCoopFighter? guest;
            if (asGuest) {
              world.addCoopFighter(
                'medico',
                'Medico',
                LiteHero.curatorePeste,
                LiteWeapon.scettro,
              );
              guest = world.coopFighters.single..position = _player;
            }
            _temper(world, rank, guest);
            final boss = _bringBoss(world);
            if (!armored) {
              boss.hp = boss.maxHp / 2;
              _advance(world, .01);
            }
            final shot = _fire(world, boss, guest);
            final before = boss.hp;
            _land(world, boss);
            final multiplier = armored ? (rank == 3 ? 2 : .5) : 1;
            expect(before - boss.hp, closeTo(shot.damage * multiplier, 1e-8));
            expect(boss.conditions.grade(LiteCondition.avvelenato), 1);
            expect(
              boss.conditions.grade(LiteCondition.corrosione),
              rank == 3 ? 1 : 0,
            );
            final afterImpact = boss.hp;
            boss
              ..cooldown = 100
              ..windup = 0;
            _advance(world, 1.01);
            expect(boss.hp, closeTo(afterImpact - (rank == 3 ? 2 : 0), 1e-8));
          }
        }
      },
    );
  }

  test(
    'Pocket Watch retains the hit element and applies the weakness once',
    () {
      final start = _run(
        hero: LiteHero.curatorePeste,
        weapon: LiteWeapon.scettro,
      );
      _temper(start, 3);
      _bringBoss(start);
      final stopped = LiteRun.fromJson(
        start.toJson()..['pocketWatch'] = {'remaining': 1.6, 'frozenAt': 0},
      );
      final boss = stopped.enemies.single;
      final dart = _fire(stopped, boss);
      _advance(stopped, .3);
      expect(boss.hp, boss.maxHp);
      expect(stopped.pocketWatchActive, isTrue);
      expect(stopped.projectiles, isEmpty);
      final resumed = _reload(stopped);
      final target = resumed.enemies.single;
      _advance(resumed, resumed.pocketWatchRemaining + .02);
      expect(target.hp, closeTo(target.maxHp - dart.damage * 2, 1e-8));
      expect(target.conditions.grade(LiteCondition.corrosione), 1);
    },
  );

  test('telegraphed fan can be saved before release and returns as nine faster bolts', () {
    final world = _run()..shield = 300;
    final boss = _bringBoss(world, cooldown: 0);
    _advance(world, .01);
    expect(boss.megaPolloCue?.attack, LiteMegaPolloAttack.raffica);
    final restored = _reload(world, replica: true);
    final copy = restored.enemies.single;
    expect(copy.attackTarget, _player);
    expect(copy.megaPolloCue?.windup, .72);
    _advance(restored, .70);
    expect(restored.projectiles, isEmpty);
    _advance(restored, .03);
    expect(restored.projectiles.where((shot) => shot.fromEnemy), hasLength(9));
    expect(copy.megaPolloCue, isNull);
  });

  for (final fractured in [false, true]) {
    test(
      'Segugio has exactly three persisted waves (fractured: $fractured)',
      () {
        final world = _run(players: 2)..shield = 300;
        expect(
          world.addCoopFighter(
            'guest',
            'Ospite',
            LiteHero.evasore,
            LiteWeapon.arco,
          ),
          isTrue,
        );
        world.coopFighters.single.position = const Point(8, 15);
        final boss = _bringBoss(world, cooldown: 0)
          ..combatCycle = fractured ? 2 : 3
          ..hp = fractured ? 190 : 380;
        _advance(world, .01);
        expect(boss.megaPolloCue?.attack, LiteMegaPolloAttack.segugio);
        expect(boss.megaPolloCue?.segugioWave, 1);
        expect(_segugio(world), isEmpty);
        _nextSegugioWave(world);
        expect(boss.megaPolloCue?.segugioWave, 2);
        final wait = boss.windup;
        final wire = world.toJson(includeEffects: true);
        final replica = OculumLiteCoop(
          runId: 'mega-segugio',
          localAccount: 'guest',
          send: (_) async => true,
        );
        addTearDown(replica.dispose);
        replica.receive(
          {
            'kind': 'playState',
            'runId': 'mega-segugio',
            'frame': 1,
            'world': wire,
          },
          account: 'master',
          sessionId: 'master-transport',
          verifiedMaster: true,
        );
        expect(replica.run?.enemies.single.megaPolloCue?.segugioWave, 2);
        expect(_segugio(replica.run!), hasLength(6));
        final restored = LiteRun.fromJson(
          wire..['pocketWatch'] = {'remaining': .3, 'frozenAt': world.time},
        );
        final copy = restored.enemies.single;
        _advance(restored, .21);
        expect(restored.pocketWatchActive, isTrue);
        expect(copy.windup, wait);
        expect(copy.megaPolloCue?.segugioWave, 2);
        expect(_segugio(restored).every((shot) => shot.age > .1), isTrue);

        _nextSegugioWave(restored);
        expect(copy.megaPolloCue?.segugioWave, 3);
        final resumed = _reload(restored);
        _nextSegugioWave(resumed);
        expect(resumed.enemies.single.megaPolloCue, isNull);
        for (var tick = 0; tick < 240; tick++) {
          final existing = _segugio(resumed).toSet();
          resumed.step(.005);
          expect(_segugio(resumed).every(existing.contains), isTrue);
        }
      },
    );
  }

  for (final (label, companion) in [
    ('pet Bunnys', LiteCompanion.bunnys),
    ('Postea drone', LiteCompanion.drone),
    ('co-op guest', null),
  ]) {
    test('Segugio can acquire, curve and damage a $label', () {
      final world = _run(players: companion == null ? 2 : 1);
      final LiteClone ally;
      const at = Point<double>(10.0, 10.83);
      if (companion == null) {
        expect(
          world.addCoopFighter(
            'guest',
            'Ospite',
            LiteHero.evasore,
            LiteWeapon.arco,
          ),
          isTrue,
        );
        ally = world.coopFighters.single..position = at;
      } else {
        ally = LiteClone(at, 52, LiteWeapon.arco, id: 901, companion: companion)
          ..cooldown = 100;
        world.clones.add(ally);
      }
      final boss = _bringBoss(world)..combatCycle = 3;
      boss.cooldown = 0;
      _advance(world, .01);
      expect(boss.attackTarget, _player);
      expect(boss.megaPolloCue?.attack, LiteMegaPolloAttack.segugio);
      world.position = const Point(8.7, 9.0);
      var curved = false;
      final before = ally.hp;
      for (var tick = 0; tick < 301 && ally.hp == before; tick++) {
        ally.position = at;
        if (ally is LiteCoopFighter) {
          expect(
            world.setCoopControls(
              ally.account,
              const Point(0, 0),
              boss.position,
              attack: false,
            ),
            isTrue,
          );
        }
        world.step(.005);
        curved |= _seekingFrames(world).any(
          (seek) =>
              seek['target'] == -ally.id - 2 &&
              (seek['turned'] as num? ?? 0) > .015,
        );
      }
      expect(curved, isTrue, reason: 'Curva osservata verso id ${ally.id}');
      expect(ally.hp, lessThan(before));
    });
  }

  for (final fractured in [false, true]) {
    test(
      'marked eggs hatch into one explosion after a saved fuse (fractured: $fractured)',
      () {
        final world = _run();
        final boss = _bringBoss(world, cooldown: 0)
          ..combatCycle = 4
          ..hp = fractured ? 190 : 380;
        _advance(world, .01);
        final cue = boss.megaPolloCue!;
        expect(cue.attack, LiteMegaPolloAttack.uova);
        expect(cue.eggMarks, hasLength(fractured ? 5 : 3));
        final warned = _reload(world, replica: true);
        expect(
          warned.enemies.single.megaPolloCue?.eggMarks,
          orderedEquals(cue.eggMarks),
        );
        _advance(warned, cue.windup + .45);
        final eggs = warned.projectiles
            .where((shot) => shot.isMegaPolloEgg)
            .toList();
        expect(eggs, hasLength(cue.eggMarks.length));
        for (final (index, egg) in eggs.indexed) {
          expect(egg.position.distanceTo(cue.eggMarks[index]), lessThan(.001));
          expect(egg.eggFuse, greaterThan(0));
        }
        warned.enemies.single.cooldown = 100;
        final still = _reload(warned, replica: true);
        final moved = _reload(warned)..position = const Point(11, 16);
        final life = still.hp;
        _advance(still, .50);
        expect(still.hp, life);
        _advance(still, .46);
        _advance(moved, .96);
        expect(still.hp, lessThan(life));
        expect(moved.hp, life);
        expect(still.enemies.single.hp, boss.hp);
        expect(still.projectiles.where((shot) => shot.isMegaPolloEgg), isEmpty);
        expect(
          still.combatImpacts.where(
            (hit) => hit.target == LiteImpactTarget.explosion,
          ),
          hasLength(eggs.length),
        );
        final after = still.hp;
        _advance(still, .3);
        expect(still.hp, after);
      },
    );
  }

  test('fractured charge can be evaded and its follow-up fires faster', () {
    final world = _run();
    final boss = _bringBoss(world, cooldown: 0)..hp = 190;
    _advance(world, .01);
    final cue = boss.megaPolloCue!;
    expect(cue.attack, LiteMegaPolloAttack.carica);
    expect(cue.windup, lessThan(LiteMegaPolloAttack.carica.windup));
    final lane = world.megaPolloChargeLane(boss, cue);
    final still = _reload(world);
    final before = world.hp;
    _advance(world, .76, move: const Point(0, 1));
    _advance(still, .76);
    expect(world.hp, before);
    expect(still.hp, lessThan(before));
    expect(boss.position.distanceTo(lane.$2), lessThan(.12));
    _advance(world, .64);
    expect(boss.megaPolloCue?.attack, LiteMegaPolloAttack.raffica);
    expect(boss.megaPolloCue?.shotCount, 13);
  });

  test(
    'the engine strike damages the announced ground and respects evasion',
    () {
      final world = _run();
      final boss = _bringBoss(world, cooldown: 0)..combatCycle = 2;
      _advance(world, .01);
      expect(boss.megaPolloCue?.attack, LiteMegaPolloAttack.schianto);
      expect(boss.attackTarget, _player);
      final still = _reload(world);
      final before = world.hp;
      _advance(world, 1.07, move: const Point(0, -1));
      _advance(still, 1.07);
      expect(world.hp, before);
      expect(still.hp, lessThan(before));
    },
  );

  test('the Rush recalls the real kill with both phases and no new unlock', () {
    var world = _run(routes: true);
    final boss = _bringBoss(world)..hp = 6;
    _fire(world, boss);
    _land(world, boss);
    expect(boss.hp, 0);
    expect(world.achievements, contains(LiteMegaPolloCombat.defeatKey));
    final history = world.toJson()['bossDefeats'];
    expect((history as List).single.first, _mega.name);
    world
      ..stage = 13
      ..stageClear = true
      ..position = world.bossRushGate;
    world.achievements.remove(LiteMegaPolloCombat.defeatKey);
    world.enemies.clear();
    final before = world.crystals;
    expect(world.enterBossRush(), isTrue);
    world = _reload(world);
    final replica = world.enemies.single;
    expect(replica.kind, _mega);
    expect(replica.maxHp, boss.maxHp);
    expect(replica.megaPolloPhase, 1);
    replica.cooldown = 100;
    world
      ..obstacles.clear()
      ..position = replica.position - const Point(4, 0);
    _advance(world, .9);
    final arrow = _fire(world, replica);
    replica.hp = replica.maxHp / 2 + arrow.damage;
    _land(world, replica);
    expect(replica.megaPolloPhase, 2);
    replica.cooldown = 100;
    _advance(world, 1.2);
    _fire(world, replica);
    replica.hp = 6;
    _land(world, replica);
    expect(world.bossRushActive, isFalse);
    expect(world.achievements, isNot(contains(LiteMegaPolloCombat.defeatKey)));
    expect(world.toJson()['bossDefeats'], history);
    expect(world.crystals, before);
  });

  test(
    'the real win persists across slot receipts, repair and new runs',
    () async {
      final world = _run();
      final boss = _bringBoss(world)..hp = 6;
      const empty = OculumLiteProgress();
      final before = OculumLiteProgress.decode(empty.encode());
      expect(before.megaPolloDefeated, isFalse);

      _fire(world, boss);
      _land(world, boss);
      final completed = before.recordRun(_reload(world));
      expect(completed.megaPolloDefeated, isTrue);
      expect(completed.recordRun(_run()).megaPolloDefeated, isTrue);
      expect(
        OculumLiteProgress.decode(completed.encode()).megaPolloDefeated,
        isTrue,
      );

      SharedPreferences.setMockInitialValues({});
      final store = await OculumLiteSaveStore.open();
      await store.recordSlotRunReceipt(0, 'mega-pollo-win', completed);
      await store.recordSlotRunReceipt(0, 'mega-pollo-win', before);
      final recovered = await store.reviewSlotUnlocks(0);
      expect(recovered.after.megaPolloDefeated, isTrue);
      expect((await store.readSlotProgress(1)).megaPolloDefeated, isFalse);
    },
  );
}
