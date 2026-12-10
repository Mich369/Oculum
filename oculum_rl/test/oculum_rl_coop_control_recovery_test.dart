import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void main() {
  late LiteRun world;
  late OculumLiteCoop master;

  setUp(() {
    world = LiteRun(
      seed: 251,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      playerCount: 2,
    );
    expect(
      world.addCoopFighter(
        'ospite',
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.arco,
      ),
      isTrue,
    );
    master = OculumLiteCoop(
      runId: 'run',
      localAccount: 'master',
      authority: world,
      send: (_) async => true,
    );
  });
  tearDown(() => master.dispose());

  void receive(String seat, Map<String, dynamic> payload) {
    master.receive(
      {
        'runId': master.runId,
        'stage': world.stage,
        'arena': world.inputArena,
        ...payload,
      },
      account: 'ospite',
      sessionId: seat,
      verifiedMaster: false,
    );
  }

  void input(String seat, int id, List<int> move) {
    receive(seat, {
      'kind': 'playInput',
      'input': id,
      'move': move,
      'aim': [20, 11],
    });
  }

  test('a guest timeout discards held guard and an attack not yet started', () {
    final fighter = world.coopFighters.single
      ..position = const Point(8, 11)
      ..cooldown = 7;
    world
      ..enemies.clear()
      ..obstacles.clear()
      ..fauna.clear()
      ..stageClear = true;
    const target = Point<double>(22, 11);
    expect(
      world.setCoopControls(
        'ospite',
        const Point(0, 0),
        target,
        attack: true,
        holdAttack: true,
        block: true,
      ),
      isTrue,
    );
    expect(fighter.blocking, isTrue);
    expect(fighter.firing, isTrue);
    for (var i = 0; i < 6; i++) {
      world.step(.2);
    }
    expect(fighter.connected, isFalse);
    expect(fighter.blocking, isFalse);
    expect(fighter.firing, isFalse);

    fighter.cooldown = 0;
    final arrows = fighter.arrows;
    expect(
      world.setCoopControls('ospite', const Point(0, 0), target, attack: false),
      isTrue,
    );
    world.step(.1);
    expect(
      fighter.arrows,
      arrows,
      reason: 'neutral input does not replay the old tap',
    );
    expect(
      world.setCoopControls('ospite', const Point(0, 0), target, attack: true),
      isTrue,
    );
    world.step(.1);
    expect(fighter.arrows, arrows - 1);
  });

  test('a tap and its release travel while earlier RPCs still wait', () async {
    final fighter = world.coopFighters.single;
    fighter.supply.scrolls[LiteScroll.velo] = 2;
    fighter.oculum = 50;
    final packets = <Map<String, dynamic>>[];
    final replies = <Completer<bool>>[];
    final idleSent = Completer<void>();
    final guest = OculumLiteCoop(
      runId: master.runId,
      localAccount: 'ospite',
      localSessionId: 'seat',
      send: (packet) {
        if (packet['kind'] != 'playInput') return Future.value(true);
        packets.add(packet);
        final reply = Completer<bool>();
        replies.add(reply);
        if (!idleSent.isCompleted) idleSent.complete();
        return reply.future;
      },
    );
    addTearDown(() {
      guest.dispose();
      for (final reply in replies) {
        reply.complete(true);
      }
    });
    guest.receive(
      {
        'kind': 'playState',
        'runId': master.runId,
        'frame': 1,
        'world': world.toJson(includeEffects: true),
        'acks': <String, Object>{},
      },
      account: 'master',
      sessionId: 'host',
      verifiedMaster: true,
    );
    guest.start();
    await idleSent.future.timeout(const Duration(seconds: 2));
    expect(packets.single['move'], [0, 0]);

    guest.useRestScroll(LiteScroll.velo);
    guest.setMovement(const Point(1, 0), walk: true);
    final press = packets[1];
    expect(press['move'], [1, 0]);
    expect(press['slow'], isTrue);
    receive('seat', press);
    expect(fighter.movement, const Point<double>(1, 0));
    expect(fighter.supply.scrolls[LiteScroll.velo], 1);

    guest.move = const Point(0, 0);
    expect(packets, hasLength(3));
    final release = packets.last;
    expect(replies.every((reply) => !reply.isCompleted), isTrue);
    expect(release['move'], [0, 0]);
    expect(release['input'], press['input']);
    expect(release['control'], greaterThan(press['control']));
    receive('seat', release);
    receive('seat', press);
    receive('seat', packets.first);
    expect(fighter.movement, const Point<double>(0, 0));
    expect(fighter.supply.scrolls[LiteScroll.velo], 1);
    expect(fighter.oculum, 50 - LiteScroll.velo.cost);
  });

  test(
    'saturated input sends release first and reopen on the host frame',
    () async {
      final fighter = world.coopFighters.single;
      fighter.supply.scrolls[LiteScroll.velo] = 2;
      fighter.oculum = 50;
      final packets = <Map<String, dynamic>>[];
      final replies = <Completer<bool>>[];
      final firstInput = Completer<void>();
      final releaseSeenByHost = Completer<void>();
      late OculumLiteCoop guest;
      final host = OculumLiteCoop(
        runId: 'stalled-replies',
        localAccount: 'master',
        authority: world,
        send: (packet) async {
          guest.receive(
            packet,
            account: 'master',
            sessionId: 'host',
            verifiedMaster: true,
          );
          final control = (packet['controlAcks'] as Map?)?['ospite'];
          if (!releaseSeenByHost.isCompleted &&
              packets.length >= 4 &&
              control == packets[3]['control']) {
            releaseSeenByHost.complete();
          }
          return true;
        },
      );
      guest = OculumLiteCoop(
        runId: host.runId,
        localAccount: 'ospite',
        localSessionId: 'seat',
        send: (packet) {
          if (packet['kind'] != 'playInput') {
            host.receive(
              packet,
              account: 'ospite',
              sessionId: 'seat',
              verifiedMaster: false,
            );
            return Future.value(true);
          }
          final pending = Completer<bool>();
          replies.add(pending);
          packets.add(packet);
          host.receive(
            packet,
            account: 'ospite',
            sessionId: 'seat',
            verifiedMaster: false,
          );
          if (!firstInput.isCompleted) firstInput.complete();
          return pending.future;
        },
      );
      addTearDown(() {
        guest.dispose();
        host.dispose();
        for (final pending in replies) {
          pending.complete(true);
        }
      });

      host.start();
      guest.start();
      await firstInput.future.timeout(const Duration(seconds: 2));
      guest.useRestScroll(LiteScroll.velo);
      guest.setMovement(const Point(1, 0), walk: true);
      guest.setMovement(const Point(1, 0), walk: false);
      expect(packets, hasLength(3));
      expect(fighter.movement, const Point<double>(1, 0));

      guest.move = const Point(0, 0);
      expect(packets, hasLength(4));
      expect(packets.last['move'], [0, 0]);
      expect(packets.last['input'], packets[1]['input']);
      expect(fighter.movement, const Point<double>(0, 0));
      host.receive(
        packets[2],
        account: 'ospite',
        sessionId: 'seat',
        verifiedMaster: false,
      );
      expect(fighter.movement, const Point<double>(0, 0));
      expect(fighter.supply.scrolls[LiteScroll.velo], 1);

      await releaseSeenByHost.future.timeout(const Duration(seconds: 2));
      expect(replies.every((pending) => !pending.isCompleted), isTrue);
      guest.setMovement(const Point(-1, 0), walk: false);
      expect(packets, hasLength(5));
      expect(packets.last['move'], [-1, 0]);
      expect(packets.last['input'], greaterThan(packets[3]['input']));
      expect(fighter.movement, const Point<double>(-1, 0));
      expect(fighter.supply.scrolls[LiteScroll.velo], 1);
    },
  );

  test('a quick guest turn is delivered before a release or old reply', () {
    final fighter = world.coopFighters.single;
    fighter.supply.scrolls[LiteScroll.velo] = 2;
    fighter.oculum = 50;
    final packets = <Map<String, dynamic>>[];
    final replies = <Completer<bool>>[];
    final guest = OculumLiteCoop(
      runId: master.runId,
      localAccount: 'ospite',
      localSessionId: 'seat',
      send: (packet) {
        if (packet['kind'] != 'playInput') return Future.value(true);
        packets.add(packet);
        final reply = Completer<bool>();
        replies.add(reply);
        return reply.future;
      },
    );
    addTearDown(() {
      guest.dispose();
      for (final reply in replies) {
        reply.complete(true);
      }
    });
    guest.receive(
      {
        'kind': 'playState',
        'runId': master.runId,
        'frame': 1,
        'world': world.toJson(includeEffects: true),
        'acks': <String, Object>{},
      },
      account: 'master',
      sessionId: 'host',
      verifiedMaster: true,
    );
    guest.start();
    guest.useRestScroll(LiteScroll.velo);
    guest.move = const Point(1, 0);
    guest.move = const Point(-1, 0);
    guest.move = const Point(0, -1);
    guest.move = const Point(0, 0);

    expect(packets.map((packet) => packet['move']), [
      [1, 0],
      [-1, 0],
      [0, -1],
      [0, 0],
    ]);
    expect(replies.every((reply) => !reply.isCompleted), isTrue);
    expect(packets.map((packet) => packet['input']).toSet(), hasLength(1));

    receive('seat', packets[1]);
    expect(fighter.movement, const Point<double>(-1, 0));
    receive('seat', packets.first);
    expect(fighter.movement, const Point<double>(-1, 0));
    receive('seat', packets[2]);
    expect(fighter.movement, const Point<double>(0, -1));
    receive('seat', packets[3]);
    expect(fighter.movement, const Point<double>(0, 0));
    expect(fighter.supply.scrolls[LiteScroll.velo], 1);
    expect(fighter.oculum, 50 - LiteScroll.velo.cost);
  });

  test('the living player keeps the fight and can rescue the authority', () {
    world
      ..enemies.clear()
      ..obstacles.clear()
      ..position = const Point<double>(10, 11)
      ..hp = 1;
    final guest = world.coopFighters.single
      ..position = const Point<double>(10, 12)
      ..obser = 13;
    final foe = LiteEnemy(
      1001,
      LiteEnemyKind.slime,
      const Point<double>(15, 12),
      100,
    );
    world.enemies.add(foe);
    void fatalAt(Point<double> position) => world.projectiles.add(
      LiteProjectile(
        position: position,
        direction: const Point<double>(1, 0),
        speed: 1,
        remaining: 1,
        damage: 1000,
        fromEnemy: true,
      ),
    );
    final arena = world.inputArena;
    final beforeFoe = foe.position;
    fatalAt(world.position);
    world.step(.02);
    expect(world.hostDown, isTrue);
    expect(master.host, isTrue);
    expect(world.finished, isFalse);

    final beforeGuest = guest.position;
    input('seat', 1, [1, 0]);
    world.step(.12);
    expect(guest.position.x, greaterThan(beforeGuest.x));
    expect(foe.position, isNot(beforeFoe));
    expect(world.inputArena, arena);
    expect(guest.obser, 13);

    foe.stunned = 8;
    expect(world.canRescueNearby(guest), isTrue);
    for (var sequence = 2; sequence <= 9; sequence++) {
      receive('seat', {
        'kind': 'playInput',
        'input': sequence,
        'move': [0, 0],
        'aim': [10, 11],
        'rescue': true,
      });
      world.step(.18);
    }
    expect(world.hostDown, isFalse);
    expect(world.inputArena, arena);
    expect(world.finished, isFalse);
    expect(guest.obser, 13);

    guest.hp = 1;
    fatalAt(guest.position);
    world.step(.02);
    expect(world.finished, isFalse);
    expect(guest.hp, 0);
    for (var i = 0; i < 5; i++) {
      world.step(.25);
    }
    fatalAt(world.position);
    world.step(.02);
    expect(world.dead, isTrue);
    expect(world.inputArena, arena);
  });

  test('a guest releasing rescue before the last tick cancels it', () async {
    world
      ..enemies.clear()
      ..obstacles.clear()
      ..position = const Point<double>(10, 11)
      ..hp = 1;
    final fighter = world.coopFighters.single
      ..position = const Point<double>(10, 12)
      ..obser = 13;
    world.supply.token = true;
    world.enemies.add(
      LiteEnemy(1001, LiteEnemyKind.slime, const Point<double>(24, 12), 100)
        ..stunned = 15,
    );
    world.projectiles.add(
      LiteProjectile(
        position: world.position,
        direction: const Point<double>(1, 0),
        speed: 1,
        remaining: 1,
        damage: 1000,
        fromEnemy: true,
      ),
    );
    world.step(.02);
    expect(world.hostDown, isTrue);

    final pressed = Completer<Map<String, dynamic>>();
    final releasePackets = <Map<String, dynamic>>[];
    final pendingRpc = Completer<bool>();
    final guest = OculumLiteCoop(
      runId: master.runId,
      localAccount: 'ospite',
      localSessionId: 'seat',
      send: (packet) {
        if (packet['kind'] != 'playInput') return Future.value(true);
        if (packet['rescue'] == true) {
          if (!pressed.isCompleted) pressed.complete(packet);
        } else if (pressed.isCompleted) {
          releasePackets.add(packet);
        }
        return pendingRpc.future;
      },
    );
    addTearDown(() {
      guest.dispose();
      pendingRpc.complete(true);
    });
    guest.receive(
      {
        'kind': 'playState',
        'runId': master.runId,
        'frame': 1,
        'world': world.toJson(includeEffects: true),
        'acks': <String, Object>{},
      },
      account: 'master',
      sessionId: 'host',
      verifiedMaster: true,
    );
    guest.start();
    expect(guest.canRescue, isTrue);
    guest.setRescuing(true);
    final press = await pressed.future.timeout(const Duration(seconds: 2));
    receive('seat', press);
    for (var i = 0; i < (LiteRun.rescueDuration / .1).ceil() - 1; i++) {
      // Refresh the held control while advancing game time without real delays.
      world.setCoopControls(
        fighter.account,
        const Point(0, 0),
        world.position,
        attack: false,
        rescue: true,
      );
      world.step(.1);
    }
    expect(fighter.rescueStatus?.progress, greaterThan(.8));
    expect(world.hostDown, isTrue);

    guest.setRescuing(false);
    for (final release in releasePackets) {
      receive('seat', release);
    }
    receive('seat', press);
    world.step(.2);
    expect(world.hostDown, isTrue);
    expect(fighter.rescueStatus, isNull);
    expect(releasePackets, hasLength(1));

    final checkpoint =
        jsonDecode(jsonEncode(world.toJson())) as Map<String, dynamic>;
    final resumed = LiteRun.fromJson(checkpoint)..suspendCoopControls();
    final resumedFighter = resumed.coopFighters.single;
    expect(resumed.hostDown, isTrue);
    expect(resumed.inputArena, world.inputArena);
    expect(
      resumed.revivalTokenRemaining(),
      closeTo(world.revivalTokenRemaining(), 1e-8),
    );
    expect(resumedFighter.rescueStatus, isNull);
    expect(resumedFighter.obser, 13);
    expect(resumedFighter.connected, isFalse);

    for (var i = 0; i <= (LiteRun.rescueDuration / .1).ceil(); i++) {
      resumed.setCoopControls(
        resumedFighter.account,
        const Point(0, 0),
        resumed.position,
        attack: false,
        rescue: true,
      );
      resumed.step(.1);
    }
    expect(
      resumed.hp,
      (resumed.maxHp * LiteRun.rescueHealthFraction).ceilToDouble(),
    );
    expect(resumed.supply.token, isTrue);
    expect(resumed.revivalTokenRemaining(), 0);
    final healed = LiteRun.fromJson(
      jsonDecode(jsonEncode(resumed.toJson())) as Map<String, dynamic>,
    );
    expect(healed.hp, resumed.hp);
    expect(healed.supply.token, isTrue);
    expect(healed.coopFighters.single.obser, 13);
  });

  test(
    'the Master releases held movement when a guest confirms the portal',
    () {
      world
        ..enemies.clear()
        ..stageClear = true
        ..position = world.portalPosition;
      world.coopFighters.single.position = world.portalPosition;
      input('seat', 1, [0, 0]);
      expect(master.nearPortal('ospite'), isTrue);
      master.move = const Point(1, 0);
      master.slowed = true;
      master.confirmPortal(LiteBiome.foresta);
      expect(world.stage, 0);
      receive('seat', {
        'kind': 'playVote',
        'destination': LiteBiome.foresta.name,
      });
      expect(world.stage, 1);
      expect(master.move, const Point<double>(0, 0));
      expect(master.slowed, isFalse);
    },
  );

  test(
    'a new guest session can resume when only the new session sends joins',
    () async {
      master.start();
      world.shopOpen = true;
      input('old', 37, [1, 0]);
      expect(world.coopFighters.single.movement, const Point<double>(1, 0));
      receive('new', {'kind': 'playJoin'});
      input('new', 1, [-1, 0]);
      expect(world.coopFighters.single.movement, const Point<double>(1, 0));

      await Future<void>.delayed(const Duration(milliseconds: 1350));
      expect(world.coopFighters.single.connected, isTrue);
      receive('new', {'kind': 'playJoin'});
      input('new', 2, [-1, 0]);
      expect(world.coopFighters.single.movement, const Point<double>(-1, 0));
      input('old', 38, [1, 0]);
      expect(world.coopFighters.single.movement, const Point<double>(-1, 0));
    },
  );

  test(
    'an old input cannot return from the Desert Eye with six players',
    () async {
      final world = LiteRun(
        seed: 130,
        biome: LiteBiome.deserto,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        playerCount: LiteRun.maxCoopPlayers,
        explorationRoutes: true,
      );
      final accounts = List.generate(world.playerCount - 1, (i) => 'guest-$i');
      final ready = Completer<void>();
      final inside = Completer<void>();
      final returned = Completer<void>();
      final delayedInput = Completer<Map<String, dynamic>>();
      late final List<OculumLiteCoop> guests;
      final host = OculumLiteCoop(
        runId: 'desert-eye-return',
        localAccount: 'master',
        authority: world,
        send: (packet) async {
          for (final guest in guests) {
            if (world.inDesertEye && guest == guests.first) continue;
            guest.receive(
              packet,
              account: 'master',
              sessionId: 'master',
              verifiedMaster: true,
            );
          }
          if (world.inDesertEye && !inside.isCompleted) inside.complete();
          if (!world.inDesertEye &&
              inside.isCompleted &&
              !returned.isCompleted) {
            returned.complete();
          }
          return true;
        },
      );
      guests = [
        for (final account in accounts)
          OculumLiteCoop(
            runId: host.runId,
            localAccount: account,
            localSessionId: account,
            send: (packet) async {
              if (account == accounts.first && packet['restAction'] != null) {
                if (!delayedInput.isCompleted) delayedInput.complete(packet);
                return false;
              }
              host.receive(
                packet,
                account: account,
                sessionId: account,
                verifiedMaster: false,
              );
              if (!ready.isCompleted &&
                  world.coopFighters.length == accounts.length &&
                  world.coopFighters.every((fighter) => fighter.connected)) {
                ready.complete();
              }
              return true;
            },
          ),
      ];
      for (final account in accounts) {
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
      addTearDown(() {
        for (final guest in guests) {
          guest.dispose();
        }
        host.dispose();
      });
      final first = guests.first;
      final fighter = world.coopFighter(accounts.first)!..oculum = 50;
      fighter.supply.scrolls[LiteScroll.velo] = 2;
      final arena = world.inputArena;
      const deadline = Duration(seconds: 5);
      host.start();
      for (final guest in guests) {
        guest.start();
      }
      await ready.future.timeout(deadline);
      first.useRestScroll(LiteScroll.velo);
      first.setMovement(const Point(1, 0), walk: true);
      final stale = await delayedInput.future.timeout(deadline);

      world.position = world.desertEyePosition!;
      await inside.future.timeout(deadline);
      expect(first.run!.inputArena, arena);
      expect(guests.last.run!.inDesertEye, isTrue);
      world
        ..enemies.clear()
        ..stageClear = true
        ..position = world.portalPosition;
      expect(world.advanceCoop(LiteBiome.deserto), isTrue);
      await returned.future.timeout(deadline);
      expect(guests.every((guest) => guest.run!.inputArena == arena), isTrue);

      host.receive(
        stale,
        account: accounts.first,
        sessionId: accounts.first,
        verifiedMaster: false,
      );
      expect(fighter.supply.scrolls[LiteScroll.velo], 2);
      expect(fighter.movement, const Point<double>(0, 0));
      expect(first.move, const Point<double>(0, 0));
      expect(first.slowed, isFalse);

      for (final guest in guests) {
        guest.setMovement(const Point(-1, 0), walk: true);
      }
      expect(
        world.coopFighters.every(
          (member) => member.movement == const Point<double>(-1, 0),
        ),
        isTrue,
      );
      expect(fighter.supply.scrolls[LiteScroll.velo], 2);
    },
  );
}
