import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void main() {
  late LiteRun world;
  late OculumLiteCoop master;
  var snapshot = 0;

  setUp(() {
    world = LiteRun(
      seed: 251,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      difficulty: LiteDifficulty.difficile,
      playerCount: 3,
    );
    for (final account in ['uno', 'due']) {
      expect(
        world.addCoopFighter(
          account,
          account,
          LiteHero.evasore,
          LiteWeapon.arco,
        ),
        isTrue,
      );
    }
    world.hp = 0;
    world = LiteRun.fromJson({
      ...world.toJson(),
      'ghosts': [
        [0, 500, 0, 0, 0, 0, 0, true],
      ],
    });
    expect(world.isSpectating(), isTrue);
    master = OculumLiteCoop(
      runId: 'run',
      localAccount: 'master',
      authority: world,
      send: (_) async => true,
    );
  });
  tearDown(() => master.dispose());

  void refresh(OculumLiteCoop guest) {
    guest.receive(
      {
        'kind': 'playState',
        'runId': master.runId,
        'frame': ++snapshot,
        'world': world.toJson(includeEffects: true),
        'acks': <String, Object>{},
      },
      account: 'master',
      sessionId: 'host',
      verifiedMaster: true,
    );
  }

  OculumLiteCoop connect(String account) {
    final guest = OculumLiteCoop(
      runId: master.runId,
      localAccount: account,
      send: (packet) async {
        master.receive(
          packet,
          account: account,
          sessionId: 'seat-$account',
          verifiedMaster: false,
        );
        return true;
      },
    );
    addTearDown(guest.dispose);
    refresh(guest);
    return guest;
  }

  void clearFloor() {
    world
      ..enemies.clear()
      ..stageClear = true
      ..hp = 0;
  }

  void moveTeamToPortal() {
    for (final fighter in world.coopFighters) {
      fighter.position = world.portalPosition;
    }
  }

  test('living guests choose a valid route together with a fallen Master', () {
    clearFloor();
    moveTeamToPortal();
    final guestOne = connect('uno');
    final guestTwo = connect('due');
    final next = world.routeBiomes.first;
    expect(guestOne.nearPortal('uno'), isTrue);
    expect(guestTwo.nearPortal('due'), isTrue);
    guestOne.confirmPortal();
    guestOne.confirmPortal();
    expect(world.stage, 0);
    expect(master.readyCount, 1);
    world.coopFighter('due')!.position = const Point(3, 5);
    guestTwo.confirmPortal();
    expect(world.stage, 0);
    world.coopFighter('due')!.position = world.portalPosition;
    world.coopFighter('uno')!.position = const Point(3, 5);
    refresh(guestTwo);
    guestTwo.confirmPortal();
    expect(world.stage, 0);
    expect(master.readyCount, 1);
    world.coopFighter('uno')!.position = world.portalPosition;
    refresh(guestOne);
    guestOne.confirmPortal();
    expect(world.stage, 1);
    expect(world.biome, next);
    expect(world.hostDown, isTrue);
    expect(world.dead, isFalse);
    guestOne.confirmPortal();
    expect(world.stage, 1);
  });

  test('a guest clears the fight and advances while the Master spectates', () {
    world
      ..stage = 1
      ..obstacles.clear()
      ..enemies.clear()
      ..position = const Point(3, 5);
    world.coopFighter('due')!.hp = 0;
    final actor = world.coopFighter('uno')!..position = const Point(7, 11);
    final target = const Point<double>(8, 11);
    world.enemies.add(LiteEnemy(1751, LiteEnemyKind.slime, target, 2));
    expect(world.stageClear, isFalse);
    for (var frame = 0; frame < 180 && !world.stageClear; frame++) {
      world.setCoopControls(
        actor.account,
        const Point(0, 0),
        target,
        attack: true,
      );
      world.step(1 / 120);
    }
    expect(world.stageClear, isTrue);
    expect(world.isSpectating(), isTrue);
    moveTeamToPortal();
    connect('uno').confirmPortal();
    expect(world.stage, 2);
    expect(world.isSpectating(), isTrue);
  });

  test('a guest can take the rest hub and enter Act II without the Master', () {
    world.stage = LiteRun.secondActEntranceFloor;
    clearFloor();
    world.coopFighter('due')!.hp = 0;
    moveTeamToPortal();
    final guest = connect('uno');
    expect(world.awaitsRestHub, isTrue);
    guest.confirmPortal();
    expect(world.restHub, isTrue);
    moveTeamToPortal();
    expect(world.canChooseActTwo, isTrue);
    refresh(guest);
    guest.confirmPortal();
    expect(world.realm, world.seededRealm);
    expect(world.actRoom, 1);
    expect(world.hostDown, isTrue);
    clearFloor();
    world.coopFighter('due')!.hp = 0;
    moveTeamToPortal();
    refresh(guest);
    guest.confirmPortal();
    expect(world.actRoom, 2);
    expect(world.isSpectating(), isTrue);
  });

  test('a guest rejoining during victory can still open Act III', () {
    world
      ..stage = LiteRun.finalStage
      ..victorious = true
      ..achievements.add('campagna-completata');
    master.setTransportReady(false);
    master.setTransportReady(true);
    expect(world.coopFighter('uno')!.connected, isFalse);
    final guest = connect('uno');
    guest.enterThirdAct();
    expect(world.canEnterThirdAct, isTrue);
    master.receive(
      {'kind': 'playJoin', 'runId': master.runId},
      account: 'uno',
      sessionId: 'seat-uno',
      verifiedMaster: false,
    );
    guest.enterThirdAct();
    expect(world.inThirdAct, isTrue);
    expect(world.isSpectating(), isTrue);
  });

  test('surviving guest can open Act III and the earned secret campaign', () {
    world
      ..stage = LiteRun.finalStage
      ..hp = 0
      ..victorious = true
      ..achievements.add('campagna-completata');
    world.coopFighter('due')!.hp = 0;
    final guest = connect('uno');
    final down = connect('due');
    down.enterThirdAct();
    guest.enterSecretAct();
    expect(world.thirdRoom, 0);
    guest.enterThirdAct();
    expect(world.inThirdAct, isTrue);
    expect(world.thirdRoom, 1);
    world
      ..thirdRoom = LiteThirdAct.rooms.length
      ..victorious = true
      ..achievements.add('atto-iii-completato');
    refresh(guest);
    guest.enterSecretAct();
    expect(world.inSecretAct, isTrue);
    expect(world.secretDepth, 1);
    expect(world.hostDown, isTrue);
  });
}
