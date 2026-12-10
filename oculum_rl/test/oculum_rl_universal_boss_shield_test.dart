import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_rl_run_report.dart';

LiteRun _atFloor(int floor, LiteDifficulty difficulty) {
  final run =
      LiteRun(
          seed: 251,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          difficulty: difficulty,
          explorationRoutes: true,
          cyclicFloorEncounters: true,
          bossShieldRules: true,
        )
        ..stage = floor - 1
        ..stageClear = true;
  run.position = run.portalPosition;
  expect(run.advance(LiteBiome.campo), isTrue);
  return run;
}

LiteEnemy _boss(LiteRun run) => run.enemies.singleWhere(
  (enemy) => run.threatRankFor(enemy) == LiteThreatRank.boss,
);

Map<String, dynamic> _enemyFrame(LiteRun run, int id) =>
    (run.toJson()['enemies'] as List).cast<Map<String, dynamic>>().singleWhere(
      (enemy) => enemy['id'] == id,
    );

LiteRun _copy(LiteRun run, {bool effects = false}) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: effects)))
      as Map<String, dynamic>,
  fromCoopFrame: effects,
);

void _strike(LiteRun run, LiteEnemy enemy, double damage) {
  run.projectiles.add(
    LiteProjectile(
      position: enemy.position - const Point<double>(.5, 0),
      direction: const Point(1, 0),
      speed: 60,
      remaining: 3,
      damage: damage,
    ),
  );
  run.step(1 / 120);
}

void main() {
  test('boss shield is scaled by difficulty and campaign floor', () {
    const coefficients = [60, 60, 70, 80, 90];
    for (final (index, difficulty) in LiteDifficulty.values.indexed) {
      final run = _atFloor(3, difficulty);
      expect(run.visibleCampaignFloor, 3);
      expect(run.enemies.every((enemy) => enemy.bossShield == 0), isTrue);
      // The scripted boss wave starts after the arena's first wave is clear.
      run.enemies.clear();
      run.step(1 / 120);
      final boss = _boss(run);
      final shield = coefficients[index] * run.visibleCampaignFloor;
      expect(_enemyFrame(run, boss.id)['bossShield'], [shield, shield]);
      for (final ordinary in run.enemies.where((enemy) => enemy != boss)) {
        expect(_enemyFrame(run, ordinary.id)['bossShield'], isNull);
      }
    }
  });

  test(
    'damage depletes shield once and an old active boss stays unchanged',
    () {
      final spawned = _atFloor(LiteRun.finalStage, LiteDifficulty.medio);
      final spawnedBoss = _boss(spawned);
      final capacity = 70 * LiteRun.finalStage;
      expect(_enemyFrame(spawned, spawnedBoss.id)['bossShield'], [
        capacity,
        capacity,
      ]);
      final setup = spawned.toJson()
        ..['position'] = [20, 11]
        ..['obstacles'] = []
        ..['reachedChamber'] = true;
      final actor = (setup['enemies'] as List).single as Map;
      actor['position'] = [14, 11];
      actor['cooldown'] = 100;
      actor['maxHp'] = 1000;
      actor['hp'] = 560;
      actor.remove('chamberSeat');

      final run = LiteRun.fromJson(setup);
      final enemy = _boss(run);
      final initialLife = enemy.hp;
      _strike(run, enemy, 100);
      expect(enemy.hp, initialLife);
      expect(_enemyFrame(run, enemy.id)['bossShield'], [
        capacity,
        capacity - 100,
      ]);
      expect(enemy.archonPhase, 1);
      expect(
        run.combatImpacts.lastWhere((hit) => hit.subjectId == enemy.id).shield,
        100,
      );

      final checkpoint = _copy(run);
      final follower = _copy(run, effects: true);
      for (final resumed in [checkpoint, follower]) {
        final boss = _boss(resumed);
        expect(_enemyFrame(resumed, boss.id)['bossShield'], [
          capacity,
          capacity - 100,
        ]);
        _strike(resumed, boss, capacity.toDouble());
        expect(boss.hp, initialLife - 100);
        expect(boss.archonPhase, 2);
        expect(_enemyFrame(resumed, boss.id)['bossShield'], [capacity, 0]);
        expect(_enemyFrame(_copy(resumed), boss.id)['bossShield'], [
          capacity,
          0,
        ]);
      }

      actor.remove('bossShield');
      setup.remove('bossShieldRules');
      final legacy = LiteRun.fromJson(setup);
      final legacyBoss = _boss(legacy);
      _strike(legacy, legacyBoss, 100);
      expect(legacyBoss.hp, initialLife - 100);
      expect(_enemyFrame(_copy(legacy), legacyBoss.id)['bossShield'], isNull);
      expect(_copy(legacy).bossShieldRules, isFalse);
    },
  );

  test('Act II visits do not change the campaign floor of the Postea boss', () {
    final run = _atFloor(LiteRun.secondActEntranceFloor, LiteDifficulty.medio)
      ..realm = LiteRealm.postea
      ..actRoom = LiteSecondAct.actTwoRooms - 1
      ..stageClear = true;
    run.position = run.portalPosition;
    expect(run.advanceActTwo(), isTrue);
    final boss = run.enemies.singleWhere(
      (enemy) =>
          enemy.chamberSeat != null && enemy.kind == LiteEnemyKind.costrutto,
    );
    expect(run.actRoom, 4);
    expect(boss.bossShield, 70 * LiteRun.secondActEntranceFloor);
  });

  test('Aerovyr receives the true floor 36 shield and never refills it', () {
    final spawned = _atFloor(LiteRun.finalStage, LiteDifficulty.medio)
      ..thirdRoom = LiteThirdAct.rooms.length - 1
      ..stageClear = true;
    spawned.position = spawned.portalPosition;
    expect(spawned.advanceThirdAct(), isTrue);
    final spawnedBoss = _boss(spawned);
    expect(spawnedBoss.kind, LiteEnemyKind.aerovyr);
    expect(spawned.visibleCampaignFloor, 36);
    expect(spawnedBoss.bossShieldCapacity, 70 * 36);

    final setup = spawned.toJson()
      ..['position'] = [20, 11]
      ..['obstacles'] = []
      ..['reachedChamber'] = true;
    final actor =
        (setup['enemies'] as List).cast<Map<String, dynamic>>().singleWhere(
            (enemy) => enemy['id'] == spawnedBoss.id,
          )
          ..['position'] = [14, 11]
          ..['cooldown'] = 100
          ..['hp'] = 1000
          ..['maxHp'] = 1000;
    setup['enemies'] = [actor];

    final run = LiteRun.fromJson(setup);
    final enemy = _boss(run);
    _strike(run, enemy, enemy.bossShield + 600);
    expect(run.aerovyrPhase(enemy), 2);
    expect(enemy.hp, 400);
    expect(enemy.bossShield, 0);
    _strike(run, enemy, 1000);
    expect(run.aerovyrPhase(enemy), 3);
    expect(enemy.hp, 500);
    expect(enemy.bossShield, 0);
    expect(_boss(_copy(run, effects: true)).bossShield, 0);
  });

  test('secret campaign bosses use the numbered floor past Act III', () {
    final frame =
        _atFloor(LiteRun.finalStage, LiteDifficulty.difficile).toJson()
          ..['thirdRoom'] = LiteThirdAct.rooms.length
          ..['thirdRoute'] = 2
          ..['stageClear'] = true
          ..['achievements'] = ['campagna-completata', 'atto-iii-completato']
          ..['enemies'] = []
          ..['secret'] = {
            'version': LiteSecretAct.planVersion,
            'depth': LiteSecretAct.stageCount - 1,
            'wave': 0,
            'actors': <String, String>{},
          };
    final run = LiteRun.fromJson(frame);
    run.position = run.portalPosition;
    expect(run.advanceSecretAct(), isTrue);
    final boss = _boss(run);
    expect(run.visibleCampaignFloor, 69);
    expect(boss.bossShieldCapacity, 80 * 69);
    expect(_boss(_copy(run, effects: true)).bossShield, boss.bossShield);
  });

  test(
    'Veyrth echoes preserve the intangible gate and absorb no boss shield',
    () {
      final run = _atFloor(LiteRun.veyrthStage, LiteDifficulty.medio)
        ..obstacles.clear();
      final boss = _boss(run)
        ..position = const Point(20, 11)
        ..cooldown = 100
        ..summonIn = 1 / 120;
      run.position = const Point(16, 11);
      run.step(1 / 120);
      expect(run.finalBossTangible, isFalse);
      final echo = run.enemies.singleWhere((enemy) => enemy.kind.echo)
        ..position = const Point(20, 14);
      final capacity = boss.bossShieldCapacity;
      final initialLife = boss.hp;
      expect(capacity, 70 * LiteRun.veyrthStage);
      expect(echo.bossShieldCapacity, 0);
      _strike(run, boss, 100);
      expect(boss.bossShield, capacity);
      expect(boss.hp, initialLife);
      for (final view in [run, _copy(run, effects: true)]) {
        final impacts = view.toJson(includeEffects: true)['impacts'] as List;
        final denial = impacts.cast<List>().singleWhere(
          (entry) => entry[1] == boss.id && entry[7] == true,
        );
        expect(denial.last, containsPair('intangibility', 'veyrthEchoes'));
        expect(
          oculumRlRunReport(view, role: OculumRlReportRole.host),
          contains('Veyrth · Echi attivi'),
        );
      }
      expect(_copy(run).combatImpacts, isEmpty);
      run.projectiles.clear();
      _strike(run, echo, 100);
      expect(echo.hp, 0);
      expect(run.finalBossTangible, isTrue);
      _strike(run, boss, 100);
      expect(boss.bossShield, capacity - 100);
      expect(boss.hp, initialLife);
    },
  );

  test('the optional Boss Rush reuses each boss original floor', () {
    final frame = _atFloor(15, LiteDifficulty.medio).toJson()
      ..['stageClear'] = true
      ..['enemies'] = []
      ..['bossDefeats'] = [
        ['luce', 3, 250, null, false],
        ['guardianoSolare', 6, 250, null, false],
        ['ombra', 9, 250, null, false],
      ];
    final run = LiteRun.fromJson(frame);
    run.position = run.bossRushGate;
    expect(run.enterBossRush(), isTrue);
    final boss = run.enemies.single;
    expect(run.visibleCampaignFloor, 15);
    expect(boss.kind, LiteEnemyKind.luce);
    expect(boss.bossShieldCapacity, 70 * 3);
    expect(_copy(run).enemies.single.bossShieldCapacity, 70 * 3);
  });
}
