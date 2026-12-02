import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _forge({bool coop = false}) =>
    LiteRun(
        seed: 251,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.chakram,
        playerCount: coop ? 2 : 1,
        explorationRoutes: false,
        difficulty: LiteDifficulty.difficile,
      )
      ..enemies.clear()
      ..obstacles.clear()
      ..restHub = true
      ..stageClear = true
      ..obser = 500;

void main() {
  test(
    'guest includes the revision from the latest authoritative frame',
    () async {
      final world = _forge(coop: true);
      expect(
        world.addCoopFighter(
          'guest',
          'Ospite',
          LiteHero.evasore,
          LiteWeapon.chakram,
        ),
        isTrue,
      );
      final guest = world.coopFighters.single..obser = 500;
      guest.ownedWeapons.add(LiteWeapon.spadaScudo);
      final master = OculumLiteCoop(
        runId: 'forge-run',
        localAccount: 'master',
        authority: world,
        send: (_) async => true,
      );
      addTearDown(master.dispose);
      final fused = Completer<int>();
      final split = Completer<int>();
      final client = OculumLiteCoop(
        runId: master.runId,
        localAccount: 'guest',
        send: (packet) async {
          master.receive(
            packet,
            account: 'guest',
            sessionId: 'seat',
            verifiedMaster: false,
          );
          if (packet['restAction'] case final Map action) {
            if (action['kind'] == 'fuse')
              fused.complete(action['fusionRevision'] as int);
            if (action['kind'] == 'split')
              split.complete(action['fusionRevision'] as int);
          }
          return true;
        },
      );
      addTearDown(client.dispose);
      void deliverAuthoritativeFrame(int frame) {
        client.receive(
          {
            'kind': 'playState',
            'runId': master.runId,
            'frame': frame,
            'world': world.toJson(),
          },
          account: 'master',
          sessionId: 'authority',
          verifiedMaster: true,
        );
      }

      client.start();
      deliverAuthoritativeFrame(1);
      client.fuseWeapons(LiteWeapon.chakram, LiteWeapon.spadaScudo);
      client.fuseWeapons(LiteWeapon.chakram, LiteWeapon.spadaScudo);
      const limit = Duration(seconds: 3);
      expect(await fused.future.timeout(limit), 0);
      expect(world.fusedWeapon(guest), LiteWeapon.spadaScudo);

      deliverAuthoritativeFrame(2);
      client.splitWeapons();
      expect(await split.future.timeout(limit), 1);
      expect(world.fusedWeapon(guest), isNull);
      expect(guest.obser, 500 - LiteForgeFusion.fusionPrice);
    },
  );

  test('rejected fusion preserves the complete loadout and the balance', () {
    final run = _forge();
    run.ownedWeapons.addAll([LiteWeapon.spadaScudo, LiteWeapon.segugio5]);
    run.ascensionDust = 1;
    expect(run.buyRestItem(LiteRestItem.tempra), isTrue);
    expect(run.fuseWeapons(LiteWeapon.chakram, LiteWeapon.spadaScudo), isTrue);
    final before = run.toJson();
    expect(run.fuseWeapons(LiteWeapon.chakram, LiteWeapon.spadaScudo), isFalse);
    expect(run.fuseWeapons(LiteWeapon.segugio5, LiteWeapon.arco), isFalse);
    expect(run.fuseWeapons(LiteWeapon.chakram, LiteWeapon.chakram), isFalse);
    expect(run.toJson(), before);

    final copy = LiteRun.fromJson(before);
    expect(copy.splitWeapons(), isTrue);
    expect(copy.splitWeapons(), isFalse);
    expect(copy.maxBlockResistance, 100);
    expect(copy.supply.forgeRank(LiteWeapon.chakram), 1);
    expect(copy.ownedWeapons, run.ownedWeapons);
    expect(copy.obser, run.obser);
  });

  test('guest gains fusion guard only while both weapons are owned', () {
    final run = _forge(coop: true);
    expect(
      run.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.chakram,
      ),
      isTrue,
    );
    final guest = run.coopFighters.single;
    final base = guest.maxBlockResistance;
    guest.supply.restore({
      'fusion': ['chakram', 'spadaScudo'],
    });
    final copy = LiteRun.fromJson(run.toJson(includeEffects: true));
    final restored = copy.coopFighters.single;
    expect(copy.fusedWeapon(restored), isNull);
    expect(restored.maxBlockResistance, base);

    restored.ownedWeapons.add(LiteWeapon.spadaScudo);
    expect(copy.fusedWeapon(restored), LiteWeapon.spadaScudo);
    expect(restored.maxBlockResistance, greaterThan(base));
    expect(copy.equipFromForge(LiteWeapon.spadaScudo, restored), isTrue);
    expect(copy.fusedWeapon(restored), isNull);
    expect(restored.maxBlockResistance, 160);
  });

  test('both chakram weapons keep distinct flight paths in a live frame', () {
    final run = _forge();
    run.ownedWeapons.add(LiteWeapon.segugio5);
    expect(run.fuseWeapons(LiteWeapon.chakram, LiteWeapon.segugio5), isTrue);
    run
      ..restHub = false
      ..stageClear = false
      ..position = const Point(14, 11);
    expect(run.attack(const Point(20, 11)), isTrue);
    final copy = LiteRun.fromJson(run.toJson(includeEffects: true));
    for (final branch in [run, copy]) {
      for (var i = 0; i < 54; i++) {
        branch.step(1 / 120);
      }
      final rings = branch.projectiles
          .where((shot) => shot.kind == LiteProjectileKind.chakram)
          .toList();
      expect(rings, hasLength(4));
      expect(rings.map((shot) => shot.chakramSide), [1, -1, 1, -1]);
      expect(rings[0].position.distanceTo(rings[2].position), greaterThan(.35));
      expect(rings[1].position.distanceTo(rings[3].position), greaterThan(.35));
    }
  });

  test(
    'late-floor guest fuse and split cannot replay after checkpoint reload',
    () {
      final world = LiteRun.fromJson(
        _forge(coop: true).toJson()
          ..['stage'] = LiteRun.finalStage
          ..['thirdRoom'] = LiteThirdAct.rooms.length
          ..['thirdRoute'] = 2
          ..['restHub'] = false
          ..['victorious'] = true
          ..['achievements'] = ['campagna-completata', 'atto-iii-completato']
          ..['secret'] = {'depth': 32, 'version': LiteSecretAct.planVersion},
      );
      expect(world.secretDepth, 32);
      expect(world.secretMarketOpen, isTrue);
      expect(
        world.addCoopFighter(
          'guest',
          'Ospite',
          LiteHero.evasore,
          LiteWeapon.chakram,
        ),
        isTrue,
      );
      final guest = world.coopFighters.single
        ..position = world.restStationPoint(LiteRestStation.forge)
        ..obser = 500
        ..ascensionDust = 1;
      guest.ownedWeapons.addAll([LiteWeapon.spadaScudo, LiteWeapon.segugio5]);
      expect(world.buyRestItem(LiteRestItem.tempra, fighter: guest), isTrue);
      final startBalance = guest.obser;

      OculumLiteCoop session(LiteRun run) {
        final host = OculumLiteCoop(
          runId: 'forge-run',
          localAccount: 'master',
          authority: run,
          send: (_) async => true,
        );
        addTearDown(host.dispose);
        return host;
      }

      const fuse = {
        'id': 1,
        'kind': 'fuse',
        'item': 'chakram:spadaScudo',
        'fusionRevision': 0,
      };
      const split = {'id': 2, 'kind': 'split', 'item': '', 'fusionRevision': 1};
      void receive(OculumLiteCoop host, String seat, int input, Map action) {
        final run = host.authority!;
        host.receive(
          {
            'runId': host.runId,
            'kind': 'playInput',
            'stage': run.stage,
            'arena': run.inputArena,
            'input': input,
            'move': [0, 0],
            'aim': [62.6, 21.1],
            'restAction': action,
          },
          account: 'guest',
          sessionId: seat,
          verifiedMaster: false,
        );
      }

      final first = session(world);
      receive(first, 'old-seat', 1, fuse);
      receive(first, 'old-seat', 2, fuse);
      expect(world.fusedWeapon(guest), LiteWeapon.spadaScudo);
      expect(guest.obser, startBalance - LiteForgeFusion.fusionPrice);
      receive(first, 'old-seat', 3, split);
      expect(world.fusedWeapon(guest), isNull);

      final copy = LiteRun.fromJson(world.toJson());
      final resumed = session(copy);
      final restored = copy.coopFighters.single;
      receive(resumed, 'new-seat', 1, fuse);
      expect(copy.fusedWeapon(restored), isNull);
      expect(restored.obser, startBalance - LiteForgeFusion.fusionPrice);

      receive(resumed, 'new-seat', 2, {
        'id': 3,
        'kind': 'fuse',
        'item': 'chakram:segugio5',
        'fusionRevision': 2,
      });
      expect(copy.fusedWeapon(restored), LiteWeapon.segugio5);
      final secondReload = LiteRun.fromJson(copy.toJson(includeEffects: true));
      final later = session(secondReload);
      final fighter = secondReload.coopFighters.single;
      receive(later, 'later-seat', 1, split);
      expect(secondReload.fusedWeapon(fighter), LiteWeapon.segugio5);
      expect(fighter.supply.forgeRank(LiteWeapon.chakram), 1);
      expect(fighter.ownedWeapons, guest.ownedWeapons);
      expect(fighter.obser, startBalance - 2 * LiteForgeFusion.fusionPrice);
      expect(secondReload.obser, world.obser);
    },
  );
}
