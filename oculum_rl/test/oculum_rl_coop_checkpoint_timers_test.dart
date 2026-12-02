import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _guest = 'ospite';
const _runId = 'same-run-id';

LiteRun _runWithFallenMaster() {
  final run = LiteRun(
    seed: 251,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    playerCount: 2,
  );
  expect(
    run.addCoopFighter(_guest, 'Ospite', LiteHero.evasore, LiteWeapon.arco),
    isTrue,
  );
  run
    ..enemies.clear()
    ..obstacles.clear()
    ..position = const Point<double>(10, 11)
    ..hp = 1;
  run.enemies.add(
    LiteEnemy(1001, LiteEnemyKind.slime, const Point<double>(24, 12), 100)
      ..stunned = 15,
  );
  run.coopFighters.single
    ..position = const Point<double>(10, 12)
    ..obser = 13;
  run.projectiles.add(
    LiteProjectile(
      position: run.position,
      direction: const Point<double>(1, 0),
      speed: 1,
      remaining: 1,
      damage: 1000,
      fromEnemy: true,
    ),
  );
  run.step(.02);
  expect(run.hostDown, isTrue);
  expect(run.finished, isFalse);
  return run;
}

OculumLiteCoop _master(LiteRun world, int epoch) {
  final master = OculumLiteCoop(
    runId: _runId,
    localAccount: 'master',
    localSessionId: 'master-$epoch',
    epoch: epoch,
    authority: world,
    send: (_) async => true,
  );
  addTearDown(master.dispose);
  return master;
}

void _input(OculumLiteCoop master, int id, String action, {int? epoch}) {
  final world = master.authority!;
  master.receive(
    {
      'kind': 'playInput',
      'runId': master.runId,
      'epoch': epoch ?? master.epoch,
      'stage': world.stage,
      'arena': world.inputArena,
      'input': id,
      'move': [0, 0],
      'aim': [23, 12],
      action: true,
    },
    account: _guest,
    sessionId: 'guest-device',
    verifiedMaster: false,
  );
}

void _tick(LiteRun world, int tenths) {
  for (var i = 0; i < tenths; i++) {
    world.step(.1);
  }
}

OculumLiteCoop _reopen(OculumLiteCoop old) {
  final run = old.authority!;
  final saved = jsonDecode(jsonEncode(run.toJson())) as Map<String, dynamic>;
  final reopened = LiteRun.fromJson(saved)..suspendCoopControls();
  expect(reopened.hostDown, isTrue);
  expect(reopened.finished, isFalse);
  expect(reopened.inputArena, run.inputArena);
  expect(reopened.coopFighters.single.obser, 13);
  expect(reopened.coopFighters.single.connected, isFalse);
  return _master(reopened, old.epoch + 1);
}

void main() {
  test('an unreadable Master checkpoint never counts as an empty room', () {
    final world = _runWithFallenMaster();
    final frame = world.toJson();
    var restores = 0;
    bool restore(Map<dynamic, dynamic> saved) {
      final loaded = LiteRun.fromJson(
        Map<String, dynamic>.from(saved['world'] as Map),
      );
      restores++;
      return loaded.seed == world.seed;
    }

    expect(restoreLiteMasterCheckpoint(null, restore), isTrue);
    expect(restoreLiteMasterCheckpoint({'lobby': {}}, restore), isFalse);
    final unsupported = {
      'lobby': <String, Object>{},
      'world': {...frame, 'version': 999},
    };
    expect(restoreLiteMasterCheckpoint(unsupported, restore), isFalse);
    expect(restoreLiteMasterCheckpoint(unsupported, restore), isFalse);
    final invalidField = {
      'lobby': <String, Object>{},
      'world': {...frame, 'progressId': 251},
    };
    expect(restoreLiteMasterCheckpoint(invalidField, restore), isFalse);
    expect(restores, 0);
    expect(
      restoreLiteMasterCheckpoint({'lobby': {}, 'world': frame}, restore),
      isTrue,
    );
    expect(restores, 1);
    expect(
      restoreLiteMasterCheckpoint({'lobby': {}, 'world': frame}, (_) => false),
      isFalse,
    );
  });

  for (final (name, action, cooldownTenths) in [
    ('dash', 'dash', 11),
    ('Evasore talent', 'dodge', 32),
  ]) {
    test('new Master session keeps the surviving guest’s $name cooldown', () {
      final run = _runWithFallenMaster();
      final old = _master(run, 6);
      _input(old, 1, action);
      expect(run.coopFighters.single.burstRemaining, greaterThan(0));
      _tick(run, 4);
      expect(run.coopFighters.single.burstRemaining, 0);

      final reopened = _reopen(old);
      final world = reopened.authority!;
      final guest = world.coopFighters.single;
      _input(reopened, 2, action, epoch: old.epoch);
      expect(guest.connected, isFalse);
      _input(reopened, 1, action);
      expect(guest.connected, isTrue);
      expect(guest.burstRemaining, 0);

      _tick(world, cooldownTenths - 3);
      _input(reopened, 2, action);
      expect(guest.burstRemaining, greaterThan(0));
    });
  }

  test('the guest’s in-flight bow reload survives a new Master session', () {
    final world = _runWithFallenMaster();
    final guest = world.coopFighters.single..arrows = 1;
    final old = _master(world, 6);
    _input(old, 1, 'reload');
    _tick(world, 4);
    expect(guest.arrows, 1);

    final reopened = _reopen(old);
    final resumed = reopened.authority!;
    final resumedGuest = resumed.coopFighters.single;
    _tick(resumed, 6);
    expect(resumedGuest.arrows, 1);
    _tick(resumed, 3);
    expect(resumedGuest.arrows, LiteRun.bowCapacity);
  });

  test('an older checkpoint without guest timer fields is still readable', () {
    final world = _runWithFallenMaster();
    final old = _master(world, 6);
    final guest = world.coopFighters.single..arrows = 2;
    guest.supply.scrolls[LiteScroll.velo] = 3;
    final reopened = _reopen(old);
    final resumed = reopened.authority!;
    final savedGuest = resumed.coopFighters.single;
    expect(savedGuest.arrows, 2);
    expect(savedGuest.supply.scrolls[LiteScroll.velo], 3);
    _input(reopened, 1, 'dash');
    expect(savedGuest.burstRemaining, greaterThan(0));
    _input(reopened, 2, 'reload');
    _tick(resumed, 13);
    expect(savedGuest.arrows, LiteRun.bowCapacity);
  });
}
