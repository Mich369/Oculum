import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _account = 'ospite';
const _runId = 'rush-13';

LiteRun _scene({bool suspended = true}) {
  final original =
      LiteRun(
          seed: 13,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          biome: LiteBiome.campo,
          playerCount: 2,
          explorationRoutes: true,
          suspendedRoutes: suspended,
        )
        ..stage = 13
        ..stageClear = true
        ..enemies.clear()
        ..obstacles.clear();
  final run = LiteRun.fromJson({
    ...original.toJson(),
    'bossDefeats': [
      ['diavolo', 6, 1000, null, false],
    ],
  });
  expect(run.hasBossRushGate, isTrue);
  expect(run.usesSuspendedFloor, suspended);
  expect(
    run.addCoopFighter(_account, 'Ospite', LiteHero.evasore, LiteWeapon.arco),
    isTrue,
  );
  return run;
}

void _waitFrames(LiteRun run, int frames) {
  for (var frame = 0; frame < frames; frame++) {
    run.step(1 / 120);
  }
}

LiteRun _restore(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson())) as Map<String, dynamic>,
);

Future<void> _until(bool Function() condition) async {
  final clock = Stopwatch()..start();
  while (!condition()) {
    if (clock.elapsed > const Duration(seconds: 4))
      fail('Frame Boss Rush assente');
    await Future<void>.delayed(const Duration(milliseconds: 15));
  }
}

void main() {
  test(
    'la Boss Rush lascia completare lo scatto dell’ospite sulla stessa mappa',
    () {
      final world = _scene();
      world.position = world.bossRushGate;
      final (launch, landing) = world.suspendedCrossings.last;
      final guest = world.coopFighter(_account)!..position = launch;
      expect(
        world.setCoopControls(
          _account,
          landing - launch,
          landing,
          attack: false,
          dash: true,
        ),
        isTrue,
      );
      world.setCoopControls(
        _account,
        const Point(0, 0),
        landing,
        attack: false,
      );
      _waitFrames(world, 17);
      expect(world.floorSectorAt(guest.position), isNull);
      expect(world.toJson()['padDashes'], isNotNull);

      final reward = world.obser;
      expect(world.enterBossRush(), isTrue);
      final resumed = _restore(world);
      for (final run in [world, resumed]) {
        expect(run.bossRushActive, isTrue);
        final retainedDash = run.toJson()['padDashes'];
        _waitFrames(run, 45);
        expect(run.coopFighter(_account)!.position, landing);
        expect(retainedDash, isNotNull);
        expect(run.obser, reward + 9);
        expect(run.toJson()['padDashes'], isNull);
      }
    },
  );

  test('la pedana di una mappa precedente resta attraversabile', () {
    final world = _scene(suspended: false)
      ..obstacles.add(LiteObstacle(25.75, 0, 2.15, 4.12, dashGap: true));
    world.position = world.bossRushGate;
    final [launch, landing] = world.dashPads;
    final guest = world.coopFighter(_account)!..position = launch;
    expect(
      world.setCoopControls(
        _account,
        landing - launch,
        landing,
        attack: false,
        dash: true,
      ),
      isTrue,
    );
    world.setCoopControls(_account, const Point(0, 0), landing, attack: false);
    _waitFrames(world, 17);
    expect(guest.position.x, inExclusiveRange(25.75, 27.9));
    expect(world.enterBossRush(), isTrue);
    _waitFrames(world, 45);
    expect(guest.position, landing);
  });

  test('l’ospite apre la Boss Rush mentre il Master è in volo', () {
    final world = _scene();
    final (launch, landing) = world.suspendedCrossings.last;
    world.position = launch;
    expect(world.dash(landing), isTrue);
    _waitFrames(world, 17);
    expect(world.floorSectorAt(world.position), isNull);
    final host = OculumLiteCoop(
      runId: _runId,
      localAccount: 'master',
      authority: world,
      send: (_) async => true,
    );
    addTearDown(host.dispose);
    final guest = world.coopFighter(_account)!;
    final gate = world.bossRushGate;
    void request(int sequence, String actionArena) => host.receive(
      {
        'runId': _runId,
        'epoch': 0,
        'kind': 'playInput',
        'stage': world.stage,
        'arena': world.inputArena,
        'input': sequence,
        'control': sequence,
        'move': [0, 0],
        'aim': [gate.x, gate.y],
        'restAction': {
          'id': sequence,
          'kind': 'startBossRush',
          'item': actionArena,
        },
      },
      account: _account,
      sessionId: 'ospite-1',
      verifiedMaster: false,
    );
    guest.position = gate + const Point(2.5, 0);
    request(1, world.inputArena);
    expect(world.bossRushActive, isFalse);
    guest.position = gate;
    request(2, '12');
    expect(world.bossRushActive, isFalse);
    request(3, world.inputArena);
    expect(world.bossRushActive, isTrue);
    expect(world.toJson()['padDashes'], isNotNull);
    final boss = world.enemies.single.id;
    request(4, world.inputArena);
    expect(world.enemies.single.id, boss);
    _waitFrames(world, 45);
    expect(world.position, landing);
  });

  test(
    'il comando del secondo controller porta la Boss Rush in entrambi i frame',
    () async {
      final world = _scene();
      final fighter = world.coopFighter(_account)!;
      fighter.position = world.bossRushGate;
      late final OculumLiteCoop guest;
      final master = OculumLiteCoop(
        runId: _runId,
        localAccount: 'master',
        authority: world,
        send: (packet) async {
          guest.receive(
            packet,
            account: 'master',
            sessionId: 'master-1',
            verifiedMaster: true,
          );
          return true;
        },
      );
      guest = OculumLiteCoop(
        runId: _runId,
        localAccount: _account,
        send: (packet) async {
          master.receive(
            packet,
            account: _account,
            sessionId: 'ospite-1',
            verifiedMaster: false,
          );
          return true;
        },
      );
      addTearDown(guest.dispose);
      addTearDown(master.dispose);
      master.start();
      guest.start();
      await _until(() => guest.canStartBossRush);
      expect(master.canStartBossRush, isFalse);
      expect(guest.startBossRush(), isTrue);
      await _until(() => guest.run?.bossRushActive == true);
      expect(world.bossRushActive, isTrue);
      expect(guest.canStartBossRush, isFalse);
    },
  );
}
