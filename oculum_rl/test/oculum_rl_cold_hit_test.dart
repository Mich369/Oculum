import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _crab = 'habitat_ghiaccio_granchio_del_lago_cieco';
const _chill = LiteCondition.rallentamentoGelido;

LiteRun _restore(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

(LiteRun, LiteEnemy) _atCrab({bool coop = false}) {
  final base = LiteRun(
    seed: 251,
    hero: LiteHero.duplicatore,
    weapon: LiteWeapon.spadaScudo,
    playerCount: coop ? 2 : 1,
    difficulty: LiteDifficulty.difficile,
  );
  final run = LiteRun.fromJson(
    base.toJson()
      ..['stage'] = LiteRun.finalStage
      ..['thirdRoom'] = LiteThirdAct.rooms.length
      ..['thirdRoute'] = 2
      ..['stageClear'] = true
      ..['victorious'] = true
      ..['achievements'] = ['campagna-completata', 'atto-iii-completato'],
  );
  if (coop) {
    expect(
      run.addCoopFighter('ospite', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
  }
  expect(run.enterSecretAct(), isTrue);
  while (run.secretDepth < 16) {
    while (!run.stageClear) {
      for (final enemy in run.enemies) {
        enemy.hp = 0;
      }
      run.step(.065);
    }
    run.position = run.portalPosition;
    expect(run.advance(), isTrue);
  }
  final crab = run.enemies.firstWhere(
    (enemy) => run.secretEnemyId(enemy) == _crab,
  );
  run.enemies.removeWhere((enemy) => enemy != crab);
  run.obstacles.clear();
  run.fauna.clear();
  run.projectiles.clear();
  crab.position = const Point(64, 27);
  run.position = const Point(68, 27);
  return (run, crab);
}

void _advance(
  LiteRun run,
  double seconds, {
  Point<double> move = const Point(0, 0),
}) {
  for (var tick = 0; tick < (seconds / .02).round(); tick++) {
    run.step(.02, move: move);
  }
}

void _armSpike(LiteRun run, LiteEnemy crab) {
  crab
    ..combatCycle = 0
    ..cooldown = 0
    ..windup = 0
    ..attackTarget = null;
  run.step(.02);
  expect(run.secretRosterCue(crab)?.id, '${_crab}_strike');
  for (var tick = 0; tick < 100 && run.projectiles.isEmpty; tick++) {
    run.step(.02);
  }
  expect(run.projectiles.single.kind, LiteProjectileKind.frostBolt);
  crab.cooldown = 10;
}

void _hitWithSpike(LiteRun run, LiteEnemy crab) {
  _armSpike(run, crab);
  _advance(run, .40);
  expect(run.projectiles, isEmpty);
}

LiteProjectile _frostAt(
  Point<double> at, {
  bool enemy = false,
  bool chill = true,
}) => LiteProjectile(
  position: at - const Point(.10, 0),
  direction: const Point(1, 0),
  speed: 10,
  remaining: 1,
  damage: 2,
  fromEnemy: enemy,
  kind: LiteProjectileKind.frostBolt,
  carriesChill: chill,
);

void main() {
  test(
    'the actual crab spike freezes on hit three and thaws after reloading',
    () {
      final (run, crab) = _atCrab();
      for (var hit = 1; hit <= 3; hit++) {
        run.hp = run.maxHp;
        run.shield = 0;
        run.position = const Point(68, 27);
        crab.position = const Point(64, 27);
        final hp = run.hp;
        _hitWithSpike(run, crab);
        expect(run.hp, lessThan(hp), reason: 'spina $hit');
        expect(run.conditions.grade(_chill), hit);
        if (hit < 3) {
          expect(run.conditions.frozen, isFalse);
          _advance(run, 1.55);
        }
      }
      expect(run.conditions.frozen, isTrue);
      final resumed = _restore(run);
      expect(
        resumed.conditions.remaining(LiteCondition.congelamento),
        closeTo(run.conditions.remaining(LiteCondition.congelamento), 1e-8),
      );
      expect(resumed.attack(const Point(64, 27)), isFalse);
      expect(resumed.dash(const Point(69, 27)), isFalse);
      final before = resumed.position;
      _advance(resumed, .12, move: const Point(1, 0));
      expect(resumed.position, before);
      _advance(resumed, .58, move: const Point(1, 0));
      expect(resumed.conditions.frozen, isFalse);
      expect(resumed.position.distanceTo(before), greaterThan(.8));

      final restoredCrab = resumed.enemies.single;
      _advance(resumed, .85);
      resumed.hp = resumed.maxHp;
      resumed.position = const Point(68, 27);
      restoredCrab.position = const Point(64, 27);
      _hitWithSpike(resumed, restoredCrab);
      expect(resumed.conditions.grade(_chill), 3);
      expect(resumed.conditions.frozen, isFalse);
      _advance(resumed, 3.10);
      expect(resumed.conditions.grade(_chill), 0);
    },
  );

  test(
    'the crab strike persists in flight and slows only the remote victim',
    () {
      final (run, crab) = _atCrab(coop: true);
      final guest = run.coopFighter('ospite')!
        ..position = const Point(73, 27)
        ..shield = 0;
      _armSpike(run, crab);
      guest.position = const Point(66, 27);
      final restored = _restore(run);
      final rejoined = restored.coopFighter('ospite')!;
      expect(
        restored.setCoopControls(
          'ospite',
          const Point(0, 0),
          rejoined.position + const Point(1, 0),
          attack: false,
        ),
        isTrue,
      );
      expect(rejoined.connected, isTrue);
      final hp = rejoined.hp;
      _advance(restored, .30);
      expect(rejoined.hp, lessThan(hp));
      expect(rejoined.conditions.grade(_chill), 1);
      expect(restored.conditions.grade(_chill), 0);
      expect(guest.conditions.grade(_chill), 0);
    },
  );

  test('a common monster freezes while a boss can still act at grade two', () {
    for (final (kind, isBoss) in [
      (LiteEnemyKind.slime, false),
      (LiteEnemyKind.reGoblin, true),
    ]) {
      final run =
          LiteRun(
              seed: 251,
              hero: LiteHero.duplicatore,
              weapon: LiteWeapon.spadaScudo,
            )
            ..position = const Point(8, 12)
            ..enemies.clear()
            ..obstacles.clear()
            ..fauna.clear();
      final enemy = LiteEnemy(85, kind, const Point(13, 12), 300)..cooldown = 2;
      run.enemies.add(enemy);
      for (var hit = 0; hit < 4; hit++) {
        run.projectiles.add(_frostAt(enemy.position));
        _advance(run, .02);
      }
      expect(enemy.hp, lessThan(300));
      expect(enemy.conditions.frozen, !isBoss);
      expect(enemy.conditions.grade(_chill), isBoss ? 2 : 3);
      final cooldown = enemy.cooldown;
      _advance(run, .16);
      if (isBoss) {
        expect(enemy.cooldown, lessThan(cooldown));
      } else {
        expect(enemy.cooldown, cooldown);
      }
    }
  });

  test('old frost bolts retain their hit and do not become chill sources', () {
    final run =
        LiteRun(
            seed: 251,
            hero: LiteHero.duplicatore,
            weapon: LiteWeapon.spadaScudo,
          )
          ..enemies.clear()
          ..obstacles.clear()
          ..shield = 0;
    final hp = run.hp;
    run.projectiles.add(_frostAt(run.position, enemy: true, chill: false));
    _advance(run, .04);
    expect(run.hp, lessThan(hp));
    expect(run.conditions.grade(_chill), 0);
  });
}
