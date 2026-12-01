import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/services/oculum_lite_saves.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _hero = LiteHero.evasore;
const _difficulty = LiteDifficulty.difficile;
const _host = Point<double>(11, 12);
const _boss = Point<double>(15, 12);

Future<LiteRun> _attempt(OculumLiteSaveStore store, String id) async {
  final token = await store.prepareEnemyMemory(
    0,
    id,
    _hero,
    false,
    _difficulty,
  );
  return LiteRun(
      seed: 13,
      hero: _hero,
      difficulty: _difficulty,
      progressId: id,
      biome: LiteBiome.postea,
      weapon: LiteWeapon.arco,
    )
    ..startEnemyMemory(token)
    ..position = _host
    ..enemies.clear()
    ..fauna.clear()
    ..obstacles.clear();
}

LiteRun _reload(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

void _tick(LiteRun run, double seconds) {
  for (var i = 0; i < (seconds / .01).round(); i++) {
    run.step(.01);
  }
}

LiteProjectile _arrow(LiteRun run, LiteEnemy boss) {
  // Phase transitions require a life hit. Exercise a real shot during a stun.
  boss.stunned = .85;
  expect(run.attack(boss.position), isTrue);
  for (var i = 0; i < 120 && run.projectiles.every((p) => p.fromEnemy); i++) {
    run.step(.01);
  }
  return run.projectiles.singleWhere((p) => !p.fromEnemy);
}

void _awaitHit(LiteRun run, LiteEnemy boss) {
  final before = boss.hp;
  for (var i = 0; i < 130 && boss.hp == before; i++) {
    run.step(.01);
  }
  expect(boss.hp, isNot(before));
}

Iterable<List<dynamic>> _entries(LiteRun run, String field) =>
    (run.enemyMemoryCheckpoint?[field] as List).cast<List<dynamic>>();

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final (kind, phase) in [
    (LiteEnemyKind.megaPolloBionico, 2),
    (LiteEnemyKind.aerovyr, 3),
  ]) {
    test(
      '${kind.name} only records the final defeat across a phase checkpoint',
      () async {
        final store = OculumLiteSaveStore(
          await SharedPreferences.getInstance(),
        );
        final first = await _attempt(store, 'phase-a');
        final boss = LiteEnemy(608, kind, _boss, 380)..cooldown = 100;
        if (kind == LiteEnemyKind.aerovyr) {
          first
            ..stage = LiteRun.finalStage
            ..thirdRoom = LiteThirdAct.rooms.length;
        }
        first.enemies.add(boss);

        final arrow = _arrow(first, boss);
        boss.hp = boss.maxHp / 2 + arrow.damage;
        _awaitHit(first, boss);
        expect(boss.hp, boss.maxHp / 2);
        expect(
          kind == LiteEnemyKind.aerovyr
              ? first.aerovyrPhase(boss)
              : boss.megaPolloPhase,
          2,
        );
        expect(_entries(first, 'observed'), isEmpty);

        final preFinal = _reload(first);
        final active = preFinal.enemies.single;
        active.cooldown = 100;
        _tick(preFinal, .7);
        if (kind == LiteEnemyKind.aerovyr) {
          _arrow(preFinal, active);
          active.hp = 6;
          _awaitHit(preFinal, active);
          expect(active.hp, active.maxHp / 2);
          expect(preFinal.aerovyrPhase(active), phase);
          expect(_entries(preFinal, 'observed'), isEmpty);
          active.cooldown = 100;
          _tick(preFinal, .7);
        }
        await store.recordEnemyMemory(
          0,
          preFinal,
          preFinal.enemyMemoryCheckpoint,
        );
        final finalRun = _reload(preFinal);
        final victim = finalRun.enemies.single..cooldown = 100;
        expect(
          kind == LiteEnemyKind.aerovyr
              ? finalRun.aerovyrPhase(victim)
              : victim.megaPolloPhase,
          phase,
        );
        _arrow(finalRun, victim);
        victim.hp = 6;
        _awaitHit(finalRun, victim);
        expect(victim.hp, 0);
        expect(_entries(finalRun, 'observed').single[1], kind.name);
        await store.recordEnemyMemory(
          0,
          finalRun,
          finalRun.enemyMemoryCheckpoint,
        );
        await store.recordEnemyMemory(
          0,
          finalRun,
          finalRun.enemyMemoryCheckpoint,
        );
        final next = await _attempt(store, 'phase-b');
        final learned = _entries(next, 'initial').single;
        expect(learned[0], kind.name);
        expect(learned[3], 1);
      },
    );
  }
}
