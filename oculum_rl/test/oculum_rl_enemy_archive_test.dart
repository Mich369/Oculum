import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/services/oculum_lite_saves.dart';
import 'package:oculum_rl/widgets/oculum_lite_appearance.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _hero = LiteHero.evasore;
const _hard = LiteDifficulty.difficile;
const _kind = LiteEnemyKind.scostubandito;
const _site = Point<double>(7.05, 11);
const _style = LiteObservedTactic.ambush;

LiteEnemy _guard(int id) => LiteEnemy(id, _kind, _site, 3)
  ..guard = (LiteGuard(_site)..facing = const Point(1, 0))
  ..cooldown = 100;

Future<LiteRun> _start(
  OculumLiteSaveStore store,
  String id, {
  int slot = 0,
  LiteHero hero = _hero,
  LiteDifficulty difficulty = _hard,
  bool custom = false,
}) async {
  final prepared = await store.prepareEnemyMemory(
    slot,
    id,
    hero,
    custom,
    difficulty,
  );
  return LiteRun(
    seed: 251,
    hero: hero,
    customAttributes: custom,
    biome: LiteBiome.campo,
    weapon: LiteWeapon.spadaScudo,
    explorationRoutes: true,
    suspendedRoutes: false,
    difficulty: difficulty,
    progressId: id,
  )..startEnemyMemory(prepared);
}

Future<void> _record(OculumLiteSaveStore store, LiteRun run, [int slot = 0]) =>
    store.recordEnemyMemory(slot, run, run.enemyMemoryCheckpoint);

Future<void> _save(OculumLiteSaveStore store, LiteRun run, [int slot = 0]) =>
    store.write(
      slot,
      OculumLiteSaveSlot(
        run: run,
        name: 'Prova',
        appearance: const OculumLiteAppearance(),
        attempt: 1,
        startingWeapon: LiteWeapon.spadaScudo,
        startingBiome: LiteBiome.campo,
      ).encode(),
    );

void _defeat(LiteRun run, int enemyId) {
  final enemy = _guard(enemyId);
  run
    ..position = const Point(5.05, 11)
    ..stageClear = false
    ..obstacles.clear()
    ..fauna.clear();
  run.enemies
    ..clear()
    ..add(enemy);
  for (var i = 0; i < 30; i++) {
    run.step(.016);
  }
  expect(run.attack(_site), isTrue);
  for (var i = 0; i < 20; i++) {
    run.step(.016);
  }
  expect(enemy.hp, 0);
}

int _remembered(LiteRun run) => run.enemyLearnedTactics(_guard(900), 0, _style);

LiteRun _restored(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('saved hard defeat changes a new hard run and deduplicates replayed checkpoints', () async {
    final store = OculumLiteSaveStore(await SharedPreferences.getInstance());
    final first = await _start(store, 'solo-a');
    final beforeDefeat = _restored(first);
    expect(_remembered(first), 0);

    _defeat(first, 800);
    await _save(store, first);
    await _record(store, first);
    await _record(store, _restored(first));
    _defeat(beforeDefeat, 800);
    await _record(store, beforeDefeat);
    expect(first.enemyMemoryCheckpoint?['observed'], hasLength(1));

    final second = await _start(store, 'solo-b');
    expect(_remembered(second), 1);
    expect(second.enemyMemoryCheckpoint?['initial'], hasLength(1));
    expect(_remembered(_restored(second)), 1);
    final scoutRun = LiteRun.fromJson({...second.toJson(), 'stage': 1});
    scoutRun.obstacles.clear();
    final bush = scoutRun.concealmentBushes.first;
    final post = bush.center + const Point(3, 0);
    final scout = LiteEnemy(8100, _kind, post, 80)
      ..guard = (LiteGuard(post)..facing = const Point(1, 0))
      ..cooldown = 100;
    scoutRun
      ..position = bush.center
      ..stageClear = false;
    scoutRun.enemies
      ..clear()
      ..add(scout);
    for (var tick = 0; tick < 4; tick++) {
      scoutRun.step(.016);
    }
    expect(scout.guard?.mode, LiteGuardMode.indaga);
    expect(scout.guard?.target, bush.center);

    await _record(store, second);
    _defeat(first, 801);
    await _record(
      store,
      first,
    ); // Replaced attempt has lost archival authority.
    final third = await _start(store, 'solo-c');
    expect(_remembered(third), 1);
  });

  test(
    'archives isolate profile scope, slot, hero, custom and difficulty',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final store = OculumLiteSaveStore(prefs);
      final first = await _start(store, 'solo-a');
      _defeat(first, 800);
      await _record(store, first);
      final keys = prefs.getKeys().toSet();
      for (final mode in [
        LiteDifficulty.moltoFacile,
        LiteDifficulty.facile,
        LiteDifficulty.medio,
      ]) {
        final easier = await _start(store, 'solo-lower', difficulty: mode);
        expect(easier.enemyMemoryCheckpoint, isNull);
        expect(_remembered(easier), 0);
        await _record(store, easier);
      }
      expect(prefs.getKeys(), keys);
      for (final other in [
        await _start(store, 'solo-slot', slot: 1),
        await _start(store, 'solo-other', hero: LiteHero.duplicatore),
        await _start(store, 'solo-custom', custom: true),
        await _start(store, 'solo-oculum', difficulty: LiteDifficulty.oculum),
      ]) {
        expect(_remembered(other), 0);
      }
      final foreign = LiteEnemyMemoryCheckpoint.read(
        first.enemyMemoryCheckpoint,
      )!;
      expect(
        LiteEnemyMemoryArchive('foreign-build-profile').reconcile(foreign),
        isFalse,
      );
      await _record(store, first, 1);
      expect(_remembered(await _start(store, 'solo-fresh-slot', slot: 1)), 0);
      expect(_remembered(await _start(store, 'solo-next')), 1);
    },
  );

  test(
    'preparation recovers uncredited saved observations and ages idle records',
    () async {
      final store = OculumLiteSaveStore(await SharedPreferences.getInstance());
      final first = await _start(store, 'solo-a');
      _defeat(first, 800);
      await _save(
        store,
        first,
      ); // Slot survived an interruption before archive write.
      final second = await _start(store, 'solo-b');
      expect(_remembered(second), 1);
      await _save(store, second);
      await _record(store, second);
      final third = await _start(store, 'solo-c');
      expect(_remembered(third), 1);
      await _save(store, third);
      await _record(store, third);
      final fourth = await _start(store, 'solo-d');
      expect(_remembered(fourth), 0);
    },
  );

  test('legacy hard checkpoint keeps its run memory without enrolling into an archive', () async {
    final store = OculumLiteSaveStore(await SharedPreferences.getInstance());
    final legacy = LiteRun(
      seed: 251,
      hero: _hero,
      weapon: LiteWeapon.spadaScudo,
      explorationRoutes: true,
      difficulty: _hard,
    );
    _defeat(legacy, 800);
    final data = legacy.toJson()..['stage'] = 1;
    final resumed = LiteRun.fromJson(data);
    expect(_remembered(resumed), 1);
    expect(resumed.enemyMemoryCheckpoint, isNull);
    await _save(store, resumed);
    expect(_remembered(await _start(store, 'solo-d')), 0);
  });

  test('Oculum records observations and clearing one slot removes only its archive', () async {
    final store = OculumLiteSaveStore(await SharedPreferences.getInstance());
    final first = await _start(
      store,
      'solo-a',
      difficulty: LiteDifficulty.oculum,
    );
    final second = await _start(
      store,
      'solo-b',
      slot: 1,
      difficulty: LiteDifficulty.oculum,
    );
    for (final (slot, run) in [(0, first), (1, second)]) {
      _defeat(run, 8100);
      await _record(store, run, slot);
    }
    await store.deleteSlot(0);
    expect(
      _remembered(
        await _start(store, 'solo-c', difficulty: LiteDifficulty.oculum),
      ),
      0,
    );
    expect(
      _remembered(
        await _start(
          store,
          'solo-d',
          slot: 1,
          difficulty: LiteDifficulty.oculum,
        ),
      ),
      1,
    );
  });

  test('co-op cannot attach a solo archive checkpoint to its world', () async {
    final store = OculumLiteSaveStore(await SharedPreferences.getInstance());
    final first = await _start(store, 'solo-a');
    _defeat(first, 8100);
    await _record(store, first);
    final token = await store.prepareEnemyMemory(
      0,
      'shared',
      _hero,
      false,
      _hard,
    );
    final coop = LiteRun(
      seed: 251,
      hero: _hero,
      weapon: LiteWeapon.spadaScudo,
      progressId: 'shared',
      difficulty: _hard,
      playerCount: 2,
    )..startEnemyMemory(token);
    expect(coop.enemyMemoryCheckpoint, isNull);
    expect(_remembered(coop), 0);
  });
}
