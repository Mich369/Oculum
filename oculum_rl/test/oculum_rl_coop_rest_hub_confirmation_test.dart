import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void main() {
  test('the living Master requests Ristoro and waits for the guest', () {
    final world =
        LiteRun(
            seed: 13,
            biome: LiteBiome.campo,
            hero: LiteHero.evasore,
            weapon: LiteWeapon.arco,
            playerCount: 2,
          )
          ..stage = 5
          ..enemies.clear()
          ..stageClear = true;
    final exit = world.portalPosition;
    world.position = exit;
    expect(
      world.addCoopFighter('guest', 'Guest', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    final fighter = world.coopFighter('guest')!..position = exit;
    expect(fighter.connected, isTrue);
    expect(world.awaitsRestHub, isTrue);

    final master = OculumLiteCoop(
      runId: 'rest-hub-quorum',
      localAccount: 'master',
      authority: world,
      send: (_) async => true,
    );
    final guest = OculumLiteCoop(
      runId: master.runId,
      localAccount: 'guest',
      send: (packet) async {
        master.receive(
          packet,
          account: 'guest',
          sessionId: 'guest-seat',
          verifiedMaster: false,
        );
        return true;
      },
    );
    addTearDown(master.dispose);
    addTearDown(guest.dispose);

    // Hosts may see the normal campaign portal at 2.2 m. The Ristoro entry
    // needs the host within 2 m, so a failed approach must not produce a vote.
    world.position = exit + const Point<double>(2.1, 0);
    master.enterRestHub();
    expect(master.nearPortal('master'), isFalse);
    expect(master.readyCount, 0);

    world.position = exit;
    master.setTransportReady(false);
    master.enterRestHub();
    expect(world.restHub, isFalse);
    expect(master.readyCount, 0);

    master.setTransportReady(true);
    expect(
      world.setCoopControls('guest', const Point(0, 0), exit, attack: false),
      isTrue,
    );
    fighter.position = exit;
    master.enterRestHub();
    master.enterRestHub();
    expect(world.restHub, isFalse);
    expect(master.readyCount, 1);
    expect(fighter.position, exit);

    guest.receive(
      {
        'runId': master.runId,
        'kind': 'playState',
        'frame': 1,
        'world': world.toJson(includeEffects: true),
        'destination': master.destination?.name,
        'acks': <String, Object>{},
      },
      account: 'master',
      sessionId: 'host-seat',
      verifiedMaster: true,
    );
    expect(guest.canAct, isTrue);
    guest.confirmPortal();
    expect(world.restHub, isTrue);
    expect(world.stage, 5);
    expect(master.readyCount, 0);
    final spawn = fighter.position;
    guest.confirmPortal();
    expect(fighter.position, spawn);
    expect(master.readyCount, 0);
  });

  test('a fallen Master keeps the guests’ pending Ristoro quorum', () {
    final world =
        LiteRun(
            seed: 13,
            biome: LiteBiome.campo,
            hero: LiteHero.evasore,
            weapon: LiteWeapon.arco,
            playerCount: 3,
          )
          ..stage = 5
          ..hp = 0
          ..enemies.clear()
          ..stageClear = true;
    final exit = world.portalPosition;
    for (final account in ['first', 'second']) {
      expect(
        world.addCoopFighter(
          account,
          account,
          LiteHero.evasore,
          LiteWeapon.arco,
        ),
        isTrue,
      );
      world.coopFighter(account)!.position = exit;
    }
    final master = OculumLiteCoop(
      runId: 'rest-hub-fallen-master',
      localAccount: 'master',
      authority: world,
      send: (_) async => true,
    );
    addTearDown(master.dispose);

    void guestVotes(String account) {
      master.receive(
        {
          'runId': master.runId,
          'kind': 'playVote',
          'stage': world.stage,
          'arena': world.inputArena,
        },
        account: account,
        sessionId: 'seat-$account',
        verifiedMaster: false,
      );
    }

    expect(master.nearPortal('master'), isTrue);
    guestVotes('first');
    final pendingDestination = master.destination;
    expect(pendingDestination, isNotNull);
    expect(pendingDestination, isNot(world.biome));
    expect(master.readyCount, 1);

    master.enterRestHub();
    expect(world.restHub, isFalse);
    expect(master.destination, pendingDestination);
    expect(master.readyCount, 1);

    guestVotes('second');
    expect(world.restHub, isTrue);
    expect(world.hostDown, isTrue);
    expect(master.readyCount, 0);
  });
}
