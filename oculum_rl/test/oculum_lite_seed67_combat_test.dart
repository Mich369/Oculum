import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/game/oculum_lite_tct_match.dart';

const _slice = 1 / 120;
const _host = Point<double>(8, 11);
const _shield = 500.0;

LiteRun _run({
  int seed = 67,
  bool challenge = true,
  LiteDifficulty difficulty = LiteDifficulty.medio,
  int players = 1,
  bool routes = false,
}) => LiteRun(
  seed: seed,
  enableSeed67Challenge: challenge,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.arco,
  difficulty: difficulty,
  playerCount: players,
  explorationRoutes: routes,
);

void _until(LiteRun run, bool Function() condition, [String? guest]) {
  for (var i = 0; i < 360 && !condition(); i++) {
    if (guest != null) {
      expect(
        run.setCoopControls(guest, const Point(0, 0), _host, attack: false),
        isTrue,
      );
    }
    run.step(_slice);
  }
  expect(condition(), isTrue);
}

void _nextFloor(LiteRun run) {
  run
    ..enemies.clear()
    ..stageClear = true
    ..position = run.portalPosition;
  expect(run.advance(), isTrue);
}

({double damage, double windup, double recovery, double playerDamage}) _strike({
  required LiteEnemyKind kind,
  required bool challenge,
  required int floor,
  bool guest = false,
}) {
  final run = _run(challenge: challenge, players: guest ? 2 : 1)
    ..stageClear = true;
  if (guest) {
    expect(
      run.addCoopFighter('ospite', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    run.coopFighters.single
      ..position = _host
      ..shield = _shield;
  }
  run
    ..stage = floor
    ..stageClear = false
    ..position = guest ? const Point(3, 11) : _host
    ..shield = _shield
    ..enemies.clear()
    ..obstacles.clear()
    ..fauna.clear();
  final enemy = LiteEnemy(501, kind, const Point(13, 11), 1000)..cooldown = 0;
  run.enemies.add(enemy);

  _until(run, () => enemy.attacking, guest ? 'ospite' : null);
  final windup = enemy.windup;
  _until(run, () => !enemy.attacking, guest ? 'ospite' : null);
  final recovery = enemy.cooldown;
  double shield() => guest ? run.coopFighters.single.shield : run.shield;
  _until(run, () => shield() < _shield, guest ? 'ospite' : null);
  if (guest) expect(run.shield, _shield);
  return (
    damage: _shield - shield(),
    windup: windup,
    recovery: recovery,
    playerDamage: run.weaponDamage,
  );
}

void main() {
  for (final difficulty in LiteDifficulty.values) {
    test('seed 67 stacks on ${difficulty.label} only once after load', () {
      final base = _run(challenge: false, difficulty: difficulty);
      final harder = _run(difficulty: difficulty);
      expect(harder.toJson()['seed67Challenge'], isTrue);
      expect(base.toJson(), isNot(contains('seed67Challenge')));
      expect(base.enemies, isNotEmpty);
      final resumed = LiteRun.fromJson(harder.toJson());
      final fromOld = LiteRun.fromJson(base.toJson());
      for (final (index, enemy) in base.enemies.indexed) {
        expect(harder.enemies[index].maxHp, closeTo(enemy.maxHp * 1.25, 1e-8));
        expect(resumed.enemies[index].maxHp, harder.enemies[index].maxHp);
        expect(fromOld.enemies[index].maxHp, enemy.maxHp);
      }
      expect(harder.maxHp, base.maxHp);
      expect(
        harder.fauna.map((enemy) => enemy.maxHp),
        base.fauna.map((enemy) => enemy.maxHp),
      );
      _nextFloor(base);
      _nextFloor(fromOld);
      _nextFloor(resumed);
      for (final (index, enemy) in base.enemies.indexed) {
        expect(resumed.enemies[index].maxHp, closeTo(enemy.maxHp * 1.25, 1e-8));
        expect(fromOld.enemies[index].maxHp, enemy.maxHp);
      }
    });
  }

  for (final kind in [
    LiteEnemyKind.ragnoSaldatore,
    LiteEnemyKind.arconte,
    LiteEnemyKind.goblinFango,
  ]) {
    test(
      '${kind.name} scales host and guest damage with unchanged timings',
      () {
        for (final guest in [false, true]) {
          final base = _strike(
            kind: kind,
            challenge: false,
            floor: 8,
            guest: guest,
          );
          final harder = _strike(
            kind: kind,
            challenge: true,
            floor: 8,
            guest: guest,
          );
          final expected = kind == LiteEnemyKind.goblinFango
              ? 7
              : base.damage * 1.25;
          expect(harder.damage, closeTo(expected, 1e-8));
          expect(harder.windup, base.windup);
          expect(harder.recovery, base.recovery);
          expect(harder.playerDamage, base.playerDamage);
        }
      },
    );
  }

  test('Boss Rush consumes the recorded Life without multiplying it again', () {
    final world = _run(routes: true)
      ..stage = 15
      ..stageClear = true
      ..enemies.clear();
    final run = LiteRun.fromJson(
      world.toJson()
        ..['bossDefeats'] = [
          ['arconte', 24, 1250, null, false],
        ],
    );
    run.position = run.bossRushGate;
    expect(run.enterBossRush(), isTrue);
    expect(run.enemies.single.maxHp, 1250);
    expect(LiteRun.fromJson(run.toJson()).enemies.single.maxHp, 1250);
  });

  test('seed 3690 uses the same generation and progression', () {
    final candidate = _run(seed: 3690);
    final base = _run(seed: 3690, challenge: false);
    expect(candidate.toJson(), base.toJson());
    _nextFloor(candidate);
    _nextFloor(base);
    expect(candidate.toJson(), base.toJson());
  });

  test('Tutti contro tutti with seed 67 uses no campaign challenge flag', () {
    final match = LiteTctMatch.start(
      id: 'seed-67',
      hostSlot: 'host',
      mode: LiteTctMode.online,
      admitted: [
        for (final id in ['host', 'guest'])
          LiteTctAdmission(id, const {
            'classic': ['potion'],
          }, profileAccount: id),
      ],
      now: DateTime.utc(2026, 12, 2),
    );
    final run = LiteTctCombat.open(match, {
      for (final id in match.slots)
        id: (name: id, hero: LiteHero.evasore, weapon: LiteWeapon.arco),
    }, seed: 67);
    expect(run.toJson(), isNot(contains('seed67Challenge')));
    expect(
      LiteRun.fromJson(run.toJson()).toJson(),
      isNot(contains('seed67Challenge')),
    );
  });
}
