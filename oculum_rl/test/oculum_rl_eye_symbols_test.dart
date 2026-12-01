import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _scene({
  int players = 1,
  bool exploration = false,
  LiteDifficulty difficulty = LiteDifficulty.moltoFacile,
}) => LiteRun(
  seed: 13,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.spadaScudo,
  playerCount: players,
  difficulty: difficulty,
  explorationRoutes: exploration,
)..shield = 100000;

LiteRun _restore(LiteRun run, {bool effects = false}) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: effects)))
      as Map<String, dynamic>,
);

void _tick(LiteRun run, double seconds) {
  final frames = (seconds * 120).ceil();
  for (var i = 0; i < frames; i++) {
    run.step(seconds / frames);
  }
}

LiteEnemy _standalone(LiteRun run, LiteEnemyKind kind, int id) {
  run
    ..stageClear = false
    ..obstacles.clear()
    ..enemies.clear()
    ..projectiles.clear()
    ..position = const Point(13, 11);
  final enemy = LiteEnemy(id, kind, const Point(14.5, 11), 9)..cooldown = 100;
  run.enemies.add(enemy);
  return enemy;
}

void _landProjectile(
  LiteRun run,
  LiteEnemy enemy, {
  LiteCoopFighter? source,
  double damage = 5000,
}) {
  run.projectiles.add(
    LiteProjectile(
      position: enemy.position - const Point<double>(.5, 0),
      direction: const Point(1, 0),
      speed: 60,
      remaining: 3,
      damage: damage,
      ownerCanHeal: source == null,
      sourceCloneId: source?.id,
    ),
  );
  run.step(1 / 120);
}

void _activate(LiteRun run, LiteCoopFighter guest) {
  run.setCoopControls(
    guest.account,
    const Point(0, 0),
    guest.position + const Point(1, 0),
    attack: false,
  );
  expect(guest.connected, isTrue);
}

void main() {
  test(
    'a real sword death yields one Eye Symbol and ordinary/mini bosses do not',
    () {
      var run = _scene();
      for (final (kind, id) in [
        (LiteEnemyKind.scostubandito, 10001),
        (LiteEnemyKind.forestDemon, 10002),
        (LiteEnemyKind.reGoblin, 10003),
        (LiteEnemyKind.reGoblin, 10004),
      ]) {
        final enemy = _standalone(run, kind, id);
        expect(run.attack(enemy.position), isTrue);
        _tick(run, 1.15);
        expect(enemy.hp, 0, reason: kind.name);
        expect(run.eyeSymbolsOf(), max(0, id - 10002), reason: 'Enemy $id');
      }
      run = _restore(run);
      expect(run.eyeSymbolsOf(), 2);
      expect(run.toJson()['eyeSymbolBosses'], [10003, 10004]);
      final duplicate = _standalone(run, LiteEnemyKind.reGoblin, 10004);
      _landProjectile(run, duplicate);
      expect(duplicate.hp, 0);
      expect(run.eyeSymbolsOf(), 2);
      expect(run.toJson()['eyeSymbolBosses'], [10003, 10004]);
    },
  );

  test(
    'co-op pays each present actor and only future kills after a rejoin',
    () {
      var run = _scene(players: 4)..stageClear = true;
      for (final id in ['down', 'absent']) {
        expect(
          run.addCoopFighter(id, id, LiteHero.evasore, LiteWeapon.arco),
          isTrue,
        );
      }
      run.suspendCoopControls();
      final down = run.coopFighter('down')!..hp = 0;
      _activate(run, down);
      final boss = _standalone(run, LiteEnemyKind.reGoblin, 10009);
      expect(run.attack(boss.position), isTrue);
      _tick(run, .45);
      expect(boss.hp, 0);
      expect(run.eyeSymbolsOf(), 1);
      expect(run.eyeSymbolsOf(down), 1);
      expect(run.eyeSymbolsOf(run.coopFighter('absent')), 0);

      for (final observer in [_restore(run), _restore(run, effects: true)]) {
        expect(observer.eyeSymbolsOf(), 1);
        expect(observer.eyeSymbolsOf(observer.coopFighter('down')), 1);
        expect(observer.eyeSymbolsOf(observer.coopFighter('absent')), 0);
      }
      run = _restore(run, effects: true)..stageClear = true;
      final rejoined = run.coopFighter('absent')!;
      _activate(run, rejoined);
      expect(
        run.addCoopFighter('late', 'late', LiteHero.evasore, LiteWeapon.arco),
        isTrue,
      );
      final late = run.coopFighter('late')!;
      _activate(run, late);
      expect(run.eyeSymbolsOf(rejoined), 0);
      expect(run.eyeSymbolsOf(late), 0);

      run.suspendCoopControls();
      _activate(run, rejoined);
      _activate(run, late);
      final second = _standalone(run, LiteEnemyKind.reGoblin, 10010);
      run.hp = 0;
      _landProjectile(run, second, source: rejoined);
      expect(second.hp, 0);
      expect(run.hostDown, isTrue);
      expect(run.eyeSymbolsOf(), 2);
      expect(run.eyeSymbolsOf(rejoined), 1);
      expect(run.eyeSymbolsOf(late), 1);
      expect(run.eyeSymbolsOf(run.coopFighter('down')), 1);
    },
  );

  test(
    'Aerovyr phase crossing and revival pay only the actual final death',
    () {
      var run = _scene(players: 2)..stageClear = true;
      expect(
        run.addCoopFighter('guest', 'Guest', LiteHero.evasore, LiteWeapon.arco),
        isTrue,
      );
      _standalone(run, LiteEnemyKind.aerovyr, 10011);
      final original = LiteEnemy(
        10011,
        LiteEnemyKind.aerovyr,
        const Point(14.5, 11),
        1000,
      )..cooldown = 50;
      run
        ..stage = LiteRun.finalStage
        ..thirdRoom = LiteThirdAct.rooms.length
        ..enemies.clear()
        ..enemies.add(original);
      _activate(run, run.coopFighters.single);
      _landProjectile(run, original, damage: 510);
      expect(run.aerovyrPhase(original), 2);
      expect(run.eyeSymbolsOf(), 0);
      _landProjectile(run, original);
      expect(run.enemies.single.id, original.id);
      expect(run.aerovyrPhase(original), 3);
      expect(original.hp, original.maxHp * .5);
      expect(run.eyeSymbolsOf(), 0);
      expect(run.eyeSymbolsOf(run.coopFighters.single), 0);
      expect(run.toJson()['eyeSymbolBosses'], isNull);

      run = _restore(run, effects: true);
      expect(run.aerovyrPhase(run.enemies.single), 3);
      _activate(run, run.coopFighters.single);
      _landProjectile(run, run.enemies.single);
      expect(run.victorious, isTrue);
      expect(run.eyeSymbolsOf(), 1);
      expect(run.eyeSymbolsOf(run.coopFighters.single), 1);
      expect(run.toJson()['eyeSymbolBosses'], [original.id]);
      run = _restore(run);
      _tick(run, .5);
      expect(run.eyeSymbolsOf(), 1);
      expect(run.eyeSymbolsOf(run.coopFighters.single), 1);
    },
  );

  test(
    'the Postea final chamber construct counts as a boss through its role',
    () {
      final run = _scene()
        ..stage = LiteRun.secondActEntranceFloor
        ..stageClear = true
        ..restHub = true;
      run.position = run.portalPosition;
      expect(run.enterSecondAct(LiteRealm.postea), isTrue);
      while (run.actRoom < LiteSecondAct.actTwoRooms) {
        // Set up the final encounter using the normal act transition.
        run.enemies.clear();
        run.step(1 / 120);
        run.position = run.portalPosition;
        expect(run.advanceActTwo(), isTrue);
      }
      final enemy = run.enemies.singleWhere(
        (enemy) =>
            enemy.kind == LiteEnemyKind.costrutto && enemy.chamberSeat != null,
      );
      expect(enemy.kind.boss, isFalse);
      run.obstacles.clear();
      run.enemies.removeWhere((other) => other.id != enemy.id);
      enemy.position = const Point(14.5, 11);
      _landProjectile(run, enemy);
      expect(enemy.hp, 0);
      expect(run.eyeSymbolsOf(), 1);
    },
  );

  test(
    'real secret boss settles at its death and regular wave keeps its value',
    () {
      var run = _scene(difficulty: LiteDifficulty.difficile);
      final frame = run.toJson()
        ..['stage'] = LiteRun.finalStage
        ..['thirdRoom'] = LiteThirdAct.rooms.length
        ..['thirdRoute'] = 2
        ..['stageClear'] = true
        ..['victorious'] = true
        ..['achievements'] = ['campagna-completata', 'atto-iii-completato'];
      run = LiteRun.fromJson(frame);
      expect(run.enterSecretAct(), isTrue);
      while (run.secretDepth < 3) {
        for (var i = 0; !run.stageClear && i < 10; i++) {
          for (final enemy in run.enemies) enemy.hp = 0;
          run.step(.05);
        }
        run.position = run.portalPosition;
        expect(run.advance(), isTrue);
      }
      expect(run.secretDepth, 3);
      expect(run.eyeSymbolsOf(), 0);
      final boss = run.enemies.single;
      expect(run.secretEnemyName(boss), isNotNull);
      _landProjectile(run, boss);
      expect(boss.hp, 0);
      expect(run.eyeSymbolsOf(), 1);
      expect(_restore(run).eyeSymbolsOf(), 1);
    },
  );

  test(
    'Boss Rush real projectile defeats give no more symbols after resume',
    () {
      var run = _scene(exploration: true);
      for (final (index, kind) in [
        LiteEnemyKind.luce,
        LiteEnemyKind.ombra,
      ].indexed) {
        final boss = _standalone(run, kind, 10013 + index);
        _landProjectile(run, boss);
        expect(boss.hp, 0);
      }
      expect(run.eyeSymbolsOf(), 2);
      run.enemies.clear();
      run.loot.clear();
      run
        ..stage = 13
        ..stageClear = true
        ..position = run.bossRushGate;
      final previousLevel = run.level;
      expect(run.enterBossRush(), isTrue);
      run = _restore(run, effects: true);
      for (var i = 0; i < 2; i++) {
        final replica = run.enemies.single;
        _landProjectile(run, replica);
        expect(replica.hp, 0);
        expect(run.eyeSymbolsOf(), 2);
      }
      expect(run.bossRushActive, isFalse);
      expect(run.level, previousLevel + 1);
      expect(_restore(run).eyeSymbolsOf(), 2);
    },
  );

  test(
    'legacy checkpoints load at zero without backfilling recent boss history',
    () {
      var run = _scene();
      final boss = _standalone(run, LiteEnemyKind.reGoblin, 10016);
      _landProjectile(run, boss);
      final old = run.toJson()
        ..remove('eyeSymbols')
        ..remove('eyeSymbolBosses');
      expect(old['bossDefeats'], hasLength(1));
      run = LiteRun.fromJson(old);
      expect(run.eyeSymbolsOf(), 0);
      expect(run.toJson()['eyeSymbolBosses'], isNull);
      final newBoss = _standalone(run, LiteEnemyKind.reGoblin, 10017);
      _landProjectile(run, newBoss);
      expect(run.eyeSymbolsOf(), 1);
    },
  );
}
