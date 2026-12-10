import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

Future<void> _until(bool Function() condition) async {
  final clock = Stopwatch()..start();
  while (!condition()) {
    if (clock.elapsed > const Duration(seconds: 5)) {
      fail('The co-op frame did not arrive');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

LiteRun _clearedCaramellaVisit(List<String> accounts) {
  final world =
      LiteRun(
          seed: 13,
          biome: LiteBiome.campo,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          playerCount: accounts.length + 1,
        )
        ..stage = LiteRun.secondActEntranceFloor
        ..stageClear = true
        ..restHub = true;
  for (final account in accounts) {
    expect(
      world.addCoopFighter(account, account, LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
  }
  world.position = world.portalPosition;
  expect(world.enterSecondAct(LiteRealm.caramella), isTrue);
  for (final enemy in world.enemies) enemy.hp = 0;
  world.step(.04);
  expect(world.nextActTwoRoom, isTrue);
  return world;
}

void main() {
  test('after the boss and a reconnect the party crosses the rest hub before floor 24', () async {
    final initial = LiteRun(
      seed: 251,
      biome: LiteBiome.dungeon,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      playerCount: 2,
    );
    expect(
      initial.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.scostubandito,
        LiteWeapon.fucileScostubandito,
      ),
      isTrue,
    );
    final world =
        LiteRun.fromJson({
            ...initial.toJson(),
            'stage': 23,
            'stageClear': true,
            'enemies': [],
          })
          ..obser = 27
          // The web fixture has no remaining fauna or loot. Unrelated rewards
          // would change the balance by design as the party leaves the floor.
          ..fauna.clear()
          ..loot.clear();
    final fighter = world.coopFighter('guest')!
      ..obser = 31
      ..ownedWeapons.add(LiteWeapon.spadaScudo);
    final original = fighter.id;
    const account = 'guest';
    var seat = 'initial';
    late final OculumLiteCoop guest;
    final host = OculumLiteCoop(
      runId: 'veyrth-rest-hub',
      localAccount: 'master',
      authority: world,
      send: (packet) async {
        guest.receive(
          packet,
          account: 'master',
          sessionId: 'host',
          verifiedMaster: true,
        );
        return true;
      },
    );
    guest = OculumLiteCoop(
      runId: host.runId,
      localAccount: account,
      send: (packet) async {
        host.receive(
          packet,
          account: account,
          sessionId: seat,
          verifiedMaster: false,
        );
        return true;
      },
    );
    addTearDown(host.dispose);
    addTearDown(guest.dispose);
    host.start();
    guest.start();
    await _until(() => guest.canAct && fighter.connected);

    void approachPortal() =>
        world.position = fighter.position = world.portalPosition;
    approachPortal();
    await _until(() => guest.nearPortal(account));
    guest.setTransportReady(false);
    world.suspendCoopControls();
    seat = 'reconnected';
    guest.setTransportReady(true);
    await _until(
      () => guest.canAct && fighter.connected && guest.nearPortal(account),
    );
    host.enterRestHub();
    await _until(() => guest.destination == world.biome);
    guest.confirmPortal();
    await _until(() => guest.run?.inputArena == '23:rest');
    expect(world.inputArena, '23:rest');
    expect(host.readyCount, 0);
    expect(guest.localFighter!.id, original);

    approachPortal();
    await _until(() => guest.nearPortal(account) && host.nearPortal('master'));
    final route = world.routeBiomes.first;
    host.confirmPortal(route);
    await _until(() => guest.destination == route);
    guest.confirmPortal();
    await _until(() => guest.run?.stage == 24);
    expect(world.stage, 24);
    expect(world.biome, route);
    expect(guest.run!.biome, route);
    expect(guest.run!.obser, 27);
    expect(guest.localFighter!.obser, 31);
    expect(guest.localFighter!.id, original);
    expect(guest.localFighter!.ownedWeapons, fighter.ownedWeapons);
  });

  test(
    'a delayed route dialog cannot vote after the arena was left and revisited',
    () {
      final world = _clearedCaramellaVisit(['guest']);
      final master = OculumLiteCoop(
        runId: 'stale-route-dialog',
        localAccount: 'master',
        authority: world,
        send: (_) async => true,
      );
      addTearDown(master.dispose);
      world.position = world.portalPosition;
      final scope = master.portalScope!;
      world.actRoom++;
      expect(master.portalScope, isNot(scope));
      world.actRoom--;
      world.position = world.portalPosition;
      final guest = world.coopFighter('guest')!;
      expect(
        world.setCoopControls(
          'guest',
          const Point(0, 0),
          guest.position,
          attack: false,
        ),
        isTrue,
      );
      expect(master.portalScope?.$1, scope.$1);
      expect(master.portalScope?.$2, greaterThan(scope.$2));

      master.confirmPortal(world.biome, scope);
      expect(master.destination, isNull);
      expect(master.readyCount, 0);
      master.confirmPortal(world.biome, master.portalScope);
      expect(master.destination, world.biome);
      expect(master.readyCount, 1);
    },
  );

  for (final (newSeat, transportDrops, description) in const [
    (false, true, 'when the Master transport drops'),
    (false, false, 'when the guest reconnects to the same seat'),
    (true, false, 'when the guest takes a new seat'),
  ]) {
    test('a portal confirmation expires $description', () {
      final world = _clearedCaramellaVisit(['first', 'second']);
      final exit = world.portalPosition;
      world.position = exit;
      final master = OculumLiteCoop(
        runId: 'portal-rejoin',
        localAccount: 'master',
        authority: world,
        send: (_) async => true,
      );
      addTearDown(master.dispose);

      void receive(String account, String seat, Map<String, Object?> body) {
        master.receive(
          {
            'runId': master.runId,
            'stage': world.stage,
            'arena': world.inputArena,
            ...body,
          },
          account: account,
          sessionId: seat,
          verifiedMaster: false,
        );
      }

      void input(String account, String seat, int sequence) {
        receive(account, seat, {
          'kind': 'playInput',
          'input': sequence,
          'move': [0, 0],
          'aim': [exit.x, exit.y],
        });
      }

      void vote(String account, String seat) => receive(account, seat, {
        'kind': 'playVote',
        'destination': world.biome.name,
      });

      for (final account in ['first', 'second']) {
        world.coopFighter(account)!.position = exit;
        input(account, account, 1);
      }
      expect(master.advanceActTwo(), isTrue);
      vote('first', 'first');
      expect(master.readyCount, 2);
      final firstSeat = newSeat ? 'first-rejoined' : 'first';
      if (transportDrops) {
        master.setTransportReady(false);
        master.setTransportReady(true);
      } else {
        world.suspendCoopControls();
      }
      // Both guests can return before the next simulation tick prunes votes.
      input('first', firstSeat, newSeat ? 1 : 2);
      input('second', 'second', 2);
      vote('second', 'second');
      expect(world.actRoom, 1, reason: 'the first guest has not reconfirmed');
      if (transportDrops) {
        expect(master.readyCount, 1);
        expect(master.advanceActTwo(), isTrue);
      }
      expect(master.readyCount, 2);
      vote('first', firstSeat);
      expect(world.actRoom, 2);
      expect(master.readyCount, 0);
    });
  }

  test(
    'the Master waits for the guest before advancing a Caramella visit',
    () async {
      final world = _clearedCaramellaVisit(['guest']);
      final exit = world.portalPosition;
      final fighter = world.coopFighter('guest')!;
      final original = fighter.position;
      expect(original.distanceTo(exit), greaterThan(2.2));

      late final OculumLiteCoop guest;
      final master = OculumLiteCoop(
        runId: 'caramella-portal-quorum',
        localAccount: 'master',
        authority: world,
        send: (packet) async {
          guest.receive(
            packet,
            account: 'master',
            sessionId: 'master',
            verifiedMaster: true,
          );
          return true;
        },
      );
      guest = OculumLiteCoop(
        runId: master.runId,
        localAccount: 'guest',
        localSessionId: 'guest',
        send: (packet) async {
          master.receive(
            packet,
            account: 'guest',
            sessionId: 'guest',
            verifiedMaster: false,
          );
          return true;
        },
      );
      addTearDown(master.dispose);
      addTearDown(guest.dispose);
      master.start();
      guest.start();
      await _until(() => guest.canAct && fighter.connected);

      world.position = exit - const Point<double>(2.1, 0);
      expect(master.nearPortal('master'), isFalse);
      expect(master.advanceActTwo(), isFalse);
      world.position = exit;
      expect(master.advanceActTwo(), isTrue);
      expect(
        world.actRoom,
        1,
        reason: 'Master vote alone must not move the party',
      );
      expect(master.readyCount, 1);
      expect(fighter.position, original);
      expect(master.advanceActTwo(), isTrue);
      expect(master.readyCount, 1);
      await _until(() => guest.destination != null);
      expect(guest.nearPortal('guest'), isFalse);
      guest.confirmPortal();
      expect(world.actRoom, 1);

      fighter.position = exit;
      await _until(() => guest.nearPortal('guest'));
      guest.confirmPortal();
      await _until(() => guest.run?.actRoom == 2);
      expect(world.actRoom, 2);
      expect(master.readyCount, 0);
      expect(master.advanceActTwo(), isFalse);
    },
  );

  test(
    'two living guests advance a Caramella visit with the Master down',
    () async {
      const accounts = ['first', 'second'];
      final world = _clearedCaramellaVisit(accounts)..hp = 0;
      final exit = world.portalPosition;
      final first = world.coopFighter(accounts.first)!;
      final second = world.coopFighter(accounts.last)!;
      expect(world.hostDown, isTrue);
      expect(world.canHostUsePortal, isFalse);
      late final Map<String, OculumLiteCoop> guests;
      final master = OculumLiteCoop(
        runId: 'caramella-portal-master-down',
        localAccount: 'master',
        authority: world,
        send: (packet) async {
          for (final guest in guests.values) {
            guest.receive(
              packet,
              account: 'master',
              sessionId: 'master',
              verifiedMaster: true,
            );
          }
          return true;
        },
      );
      guests = {
        for (final account in accounts)
          account: OculumLiteCoop(
            runId: master.runId,
            localAccount: account,
            localSessionId: account,
            send: (packet) async {
              master.receive(
                packet,
                account: account,
                sessionId: account,
                verifiedMaster: false,
              );
              return true;
            },
          ),
      };
      addTearDown(master.dispose);
      for (final guest in guests.values) {
        addTearDown(guest.dispose);
      }
      master.start();
      for (final guest in guests.values) {
        guest.start();
      }
      await _until(
        () =>
            guests.values.every((guest) => guest.canAct) &&
            first.connected &&
            second.connected,
      );

      final voter = guests[accounts.first]!;
      final other = guests[accounts.last]!;
      first.position = exit - const Point<double>(2.1, 0);
      await _until(() => voter.nearPortal(accounts.first));
      expect(world.canHostUsePortal, isTrue);
      expect(master.advanceActTwo(), isFalse);
      expect(master.destination, isNull);
      expect(master.readyCount, 0);

      voter.confirmPortal();
      await _until(() => voter.destination != null);
      expect(master.destination, world.biome);
      expect(master.readyCount, 1);
      expect(world.actRoom, 1);
      voter.confirmPortal();
      other.confirmPortal();
      expect(master.readyCount, 1);
      expect(world.actRoom, 1);

      second.position = exit;
      await _until(() => other.nearPortal(accounts.last));
      other.confirmPortal();
      await _until(
        () => guests.values.every((guest) => guest.run?.actRoom == 2),
      );
      expect(world.actRoom, 2);
      expect(world.hostDown, isTrue);
      expect(master.readyCount, 0);
      expect(master.destination, isNull);
    },
  );

  for (final (masterDown, shouldAdvance) in const [
    (false, true),
    (true, true),
    (false, false),
  ]) {
    final description = !shouldAdvance
        ? 'the portal stays closed after the last valid vote is lost'
        : masterDown
        ? 'a surviving guest vote survives another guest disconnecting'
        : 'a living Master vote survives its guest disconnecting';

    test(description, () async {
      final world =
          LiteRun(
              seed: 13,
              biome: LiteBiome.campo,
              hero: LiteHero.evasore,
              weapon: LiteWeapon.arco,
              playerCount: masterDown ? 3 : 2,
            )
            ..enemies.clear()
            ..fauna.clear()
            ..stageClear = true;
      final exit = world.portalPosition;
      final destination = world.routeBiomes.first;
      world.position = exit;
      final accounts = ['leaver', if (masterDown) 'survivor'];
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
        world.coopFighter(account)!.position = exit;
      }
      if (masterDown) world.hp = 0;

      final sentControls = <String>{};
      var guestVotes = 0;
      late final Map<String, OculumLiteCoop> guests;
      final master = OculumLiteCoop(
        runId: 'portal-quorum',
        localAccount: 'master',
        authority: world,
        send: (packet) async {
          for (final guest in guests.values) {
            guest.receive(
              packet,
              account: 'master',
              sessionId: 'master',
              verifiedMaster: true,
            );
          }
          return true;
        },
      );
      guests = {
        for (final account in accounts)
          account: OculumLiteCoop(
            runId: master.runId,
            localAccount: account,
            localSessionId: account,
            send: (packet) async {
              final kind = packet['kind'];
              if (kind == 'playInput') sentControls.add(account);
              if (kind == 'playVote') guestVotes++;
              master.receive(
                packet,
                account: account,
                sessionId: account,
                verifiedMaster: false,
              );
              return true;
            },
          ),
      };
      addTearDown(() {
        for (final guest in guests.values) {
          guest.dispose();
        }
        master.dispose();
      });

      master.start();
      for (final guest in guests.values) {
        guest.start();
      }
      await _until(
        () =>
            sentControls.length == accounts.length &&
            guests.values.every((guest) => guest.canAct) &&
            world.coopFighters.every((fighter) => fighter.connected),
      );

      if (masterDown) {
        guests['survivor']!.confirmPortal();
      } else {
        master.confirmPortal(destination);
      }
      expect(world.stage, 0);
      expect(master.readyCount, 1);
      expect(master.destination, destination);
      expect(world.position, exit);

      // Nobody moves or sends a second vote. Only this guest's connection ages.
      guests['leaver']!.stop();
      if (!shouldAdvance) world.hp = 0;
      await _until(() => !world.coopFighter('leaver')!.connected);
      if (shouldAdvance) {
        await _until(() => world.stage == 1);
        expect(world.biome, destination);
        if (masterDown) {
          await _until(() => guests['survivor']!.run?.stage == 1);
        }
      } else {
        await _until(() => master.readyCount == 0);
        expect(world.stage, 0);
      }
      expect(master.readyCount, 0);
      expect(guestVotes, masterDown ? 1 : 0);
    });
  }

  for (final masterLeaves in [true, false]) {
    test(
      masterLeaves
          ? 'a living Master beyond the portal radius must reconfirm'
          : 'a living guest must reconfirm after leaving and returning',
      () async {
        final world =
            LiteRun(
                seed: 13,
                biome: LiteBiome.campo,
                difficulty: LiteDifficulty.medio,
                hero: LiteHero.evasore,
                weapon: LiteWeapon.arco,
                playerCount: 3,
              )
              ..enemies.clear()
              ..stageClear = true;
        const accounts = ['first', 'second'];
        final exit = world.portalPosition;
        world.position = exit;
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
          world.coopFighter(account)!.position = exit;
        }

        var frames = 0;
        final guestsWithInput = <String>{};
        late final List<OculumLiteCoop> guests;
        final master = OculumLiteCoop(
          runId: 'portal-confirmations',
          localAccount: 'master',
          authority: world,
          send: (packet) async {
            for (final guest in guests) {
              guest.receive(
                packet,
                account: 'master',
                sessionId: 'master',
                verifiedMaster: true,
              );
            }
            if (packet['kind'] == 'playState') frames++;
            return true;
          },
        );
        guests = [
          for (final account in accounts)
            OculumLiteCoop(
              runId: master.runId,
              localAccount: account,
              localSessionId: account,
              send: (packet) async {
                master.receive(
                  packet,
                  account: account,
                  sessionId: account,
                  verifiedMaster: false,
                );
                if (packet['kind'] == 'playInput') guestsWithInput.add(account);
                return true;
              },
            ),
        ];
        addTearDown(() {
          for (final guest in guests) {
            guest.dispose();
          }
          master.dispose();
        });

        Future<void> nextFrame() {
          final before = frames;
          return _until(() => frames > before);
        }

        master.start();
        for (final guest in guests) {
          guest.start();
        }
        await _until(
          () =>
              guests.every((guest) => guest.canAct) &&
              guestsWithInput.length == accounts.length &&
              world.coopFighters.every((fighter) => fighter.connected),
        );
        final destination = world.routeBiomes.first;
        master.confirmPortal(destination);
        await _until(
          () => guests.every((guest) => guest.destination == destination),
        );
        guests.first.confirmPortal();
        expect(world.stage, 0);
        expect(master.readyCount, 2);

        final outside = exit - const Point<double>(5, 0);
        if (masterLeaves) {
          world.position = outside;
          expect(master.nearPortal('master'), isFalse);
          guests.last.confirmPortal();
          expect(world.stage, 0);
          await nextFrame();
          world.position = exit;
        } else {
          final fighter = world.coopFighter(accounts.first)!;
          fighter.position = outside;
          expect(master.nearPortal(accounts.first), isFalse);
          await nextFrame();
          expect(master.readyCount, 1);
          expect(guests.every((guest) => guest.readyCount == 1), isTrue);
          fighter.position = exit;
          await nextFrame();
          guests.last.confirmPortal();
          expect(world.stage, 0);
        }
        expect(master.readyCount, 2);
        expect(master.destination, destination);
        if (masterLeaves) {
          master.confirmPortal();
        } else {
          guests.first.confirmPortal();
        }
        expect(world.stage, 1);
        await _until(() => guests.every((guest) => guest.run?.stage == 1));
        expect(world.biome, destination);
      },
    );
  }
}
