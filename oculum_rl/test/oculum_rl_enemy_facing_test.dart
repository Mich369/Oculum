import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _center = Point<double>(15, 11);

LiteRun _arena({int players = 1}) =>
    LiteRun(
        seed: 251,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        playerCount: players,
      )
      ..enemies.clear()
      ..obstacles.clear()
      ..fauna.clear();

Map<String, dynamic> _frame(LiteRun run, {bool effects = true}) =>
    jsonDecode(jsonEncode(run.toJson(includeEffects: effects)))
        as Map<String, dynamic>;

Map<String, dynamic> _enemyEntry(Map<String, dynamic> frame) =>
    (frame['enemies'] as List).single as Map<String, dynamic>;

LiteEnemy _bandit(LiteRun run, {double cooldown = 0}) {
  final enemy = LiteEnemy(702, LiteEnemyKind.scostubandito, _center, 200)
    ..cooldown = cooldown;
  run.enemies.add(enemy);
  return enemy;
}

void main() {
  for (final facing in LiteActorFacing.values) {
    test(
      'bandit ${facing.name} faces his real rifle shot in the guest frame',
      () {
        final run = _arena(players: 2)..position = const Point(2, 2);
        final mark = _center + facing.direction * 4;
        expect(
          run.addCoopFighter(
            'guest',
            'Ospite',
            LiteHero.evasore,
            LiteWeapon.arco,
          ),
          isTrue,
        );
        run.coopFighter('guest')!.position = mark;
        run.setCoopControls('guest', const Point(0, 0), mark, attack: false);
        final bandit = _bandit(run);
        run.step(1 / 120);

        expect(bandit.attacking, isTrue);
        expect(bandit.attackTarget, mark);
        expect(bandit.poseFacing, facing);
        expect(
          LiteRun.fromJson(_frame(run, effects: false))
              .enemies
              .single
              .poseFacing,
          facing,
        );

        final guest = OculumLiteCoop(
          runId: 'direction-fixture',
          localAccount: 'guest',
          send: (_) async => true,
        );
        addTearDown(guest.dispose);
        void receive(int sequence) => guest.receive(
          {
            'kind': 'playState',
            'runId': guest.runId,
            'frame': sequence,
            'world': _frame(run),
          },
          account: 'master',
          sessionId: 'master-session',
          verifiedMaster: true,
        );

        receive(1);
        expect(guest.run!.enemies.single.poseFacing, facing);

        // Changing target position cannot turn a shot already in windup.
        run.coopFighter('guest')!.position = _center - facing.direction * 4;
        run.step(bandit.windup / 2);
        expect(bandit.poseFacing, facing);
        for (var i = 0; i < 120 && bandit.attacking; i++) {
          run.step(1 / 120);
        }
        expect(bandit.strikePose, isPositive);
        final shot = run.projectiles.singleWhere(
          (shot) => shot.kind == LiteProjectileKind.rifleBullet,
        );
        expect(shot.direction.distanceTo(facing.direction), lessThan(1e-9));
        receive(2);
        expect(guest.run!.enemies.single.poseFacing, facing);
      },
    );
  }

  test(
    'an ordinary bandit faces the walked lane and remembers it when stunned',
    () {
      final run = _arena()..position = const Point(28, 11);
      final bandit = _bandit(run, cooldown: 2);
      // The target is due east but collision makes the bandit travel south.
      run.obstacles.add(
        LiteObstacle(_center.x + bandit.radius + .001, 8, 1.2, 6),
      );
      run.step(1 / 120);
      expect(bandit.position.x, _center.x);
      expect(bandit.stride.movingFacing, LiteActorFacing.south);
      expect(bandit.poseFacing, LiteActorFacing.south);

      bandit.stunned = .5;
      run.step(1 / 120);
      expect(bandit.stride.speed, 0);
      expect(bandit.poseFacing, LiteActorFacing.south);
      for (final effects in [false, true]) {
        final resumed = LiteRun.fromJson(_frame(run, effects: effects));
        expect(resumed.enemies.single.poseFacing, LiteActorFacing.south);
      }
    },
  );

  test('legacy headings are read without a new save version', () {
    final run = _arena();
    _bandit(run);
    final frame = _frame(run);
    final body = _enemyEntry(frame);
    body['bodyFacingRight'] = false;
    expect(
      LiteRun.fromJson(frame).enemies.single.poseFacing,
      LiteActorFacing.west,
    );

    body
      ..['af'] = 99
      ..['attackTarget'] = [_center.x + 3, _center.y - 3]
      ..['windup'] = .2;
    expect(
      LiteRun.fromJson(frame).enemies.single.poseFacing,
      LiteActorFacing.northEast,
    );
  });
}
