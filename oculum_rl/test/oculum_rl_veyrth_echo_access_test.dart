import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _entrance = Point<double>(8, 11);
const _bossSite = Point<double>(17, 11);
const _nearEcho = Point<double>(12, 11);
const _sealedEcho = Point<double>(27, 11);

LiteRun _fixture({required bool sealed, bool coop = false}) {
  final run = LiteRun(
    seed: 251,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.spadaScudo,
    biome: LiteBiome.dungeon,
    playerCount: coop ? 2 : 1,
  );
  if (coop) {
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    run.coopFighter('guest')!.position = const Point(9, 12);
  }
  return run
    ..stage = LiteRun.veyrthStage
    ..position = _entrance
    ..obstacles.clear()
    ..fauna.clear()
    ..enemies.clear()
    ..enemies.addAll([
      LiteEnemy(601, LiteEnemyKind.veyrth, _bossSite, 150)
        ..cooldown = 100
        ..beamReadyIn = 100
        ..summonIn = 100,
      LiteEnemy(
        602,
        LiteEnemyKind.minionVeyrth,
        sealed ? _sealedEcho : _nearEcho,
        1,
      )..stunned = .8,
    ])
    ..obstacles.addAll(
      sealed
          ? [LiteObstacle(22, 0, 1, 22, fixedMap: true)]
          : [LiteObstacle(10, 10, 1, 2, fixedMap: true)],
    );
}

LiteRun _restore(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

void _steps(LiteRun run, int count) {
  for (var i = 0; i < count; i++) {
    run.advanceFrame(1 / 120);
  }
}

void main() {
  test(
    'a guest renders the authoritative echo instead of relocating it on decode',
    () {
      final host = _fixture(sealed: true, coop: true);
      final client = OculumLiteCoop(
        runId: 'veyrth-echo-qa',
        localAccount: 'guest',
        send: (_) async => true,
      );
      addTearDown(client.dispose);
      void send(int frame, LiteRun run) => client.receive(
        {
          'kind': 'playState',
          'runId': client.runId,
          'frame': frame,
          'world': run.toJson(includeEffects: true),
        },
        account: 'master',
        sessionId: 'qa-host',
        verifiedMaster: true,
      );
      send(1, host);
      expect(client.run!.enemies.last.position, _sealedEcho);
      final recovered = _restore(host);
      send(2, recovered);
      expect(
        client.run!.enemies.last.position,
        recovered.enemies.last.position,
      );
      expect(client.run!.finalBossTangible, isFalse);
    },
  );

  for (final coop in [false, true]) {
    test(
      'Veyrth recalls a grounded but sealed echo after loading (coop=$coop)',
      () {
        final run = _restore(_fixture(sealed: true, coop: coop));
        final boss = run.enemies.first;
        final echo = run.enemies.last;
        expect(echo.hp, 1);
        expect(echo.position.x, lessThan(22));
        expect(run.finalBossTangible, isFalse);
        final bossHp = boss.hp;
        run.position = boss.position - const Point(1.3, 0);
        expect(run.attack(boss.position), isTrue);
        _steps(run, 45);
        expect(boss.hp, bossHp);

        run.position = echo.position - const Point(1.3, 0);
        expect(run.attack(echo.position), isTrue);
        _steps(run, 56);
        expect(echo.hp, 0);
        expect(run.finalBossTangible, isTrue);
        run.position = boss.position - const Point(1.3, 0);
        expect(run.attack(boss.position), isTrue);
        _steps(run, 55);
        expect(boss.hp, lessThan(bossHp));
      },
    );
  }

  test(
    'normal cover does not teleport a reachable echo or bypass the shield',
    () {
      final run = _restore(_fixture(sealed: false));
      final echo = run.enemies.last;
      _steps(run, 2);
      expect(echo.position, _nearEcho);
      expect(run.finalBossTangible, isFalse);
      run.enemies.remove(echo);
      expect(run.finalBossTangible, isTrue);
      run.enemies.first.summonIn = .001;
      _steps(run, 1);
      expect(run.enemies.last.kind, LiteEnemyKind.minionVeyrth);
      expect(run.finalBossTangible, isFalse);
    },
  );
}
