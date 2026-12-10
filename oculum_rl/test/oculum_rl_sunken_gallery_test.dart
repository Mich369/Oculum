import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

import '../tool/misura-superficie.dart' show areaFromEntrance;

LiteRun _open({int seed = 251, bool coop = false}) {
  final run = LiteRun(
    seed: seed,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    explorationRoutes: true,
    suspendedRoutes: true,
    compassChambers: true,
    playerCount: coop ? 2 : 1,
  );
  if (coop) {
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
  }
  run
    ..stage = LiteRun.finalStage
    ..victorious = true
    ..achievements.add('campagna-completata');
  expect(run.enterThirdAct(), isTrue);
  for (var room = 1; room < 5; room++) {
    run
      ..stageClear = true
      ..position = run.portalPosition;
    expect(run.advanceThirdAct(), isTrue);
  }
  expect(run.hasSunkenGallery, isTrue);
  return run;
}

void _walk(LiteRun run, Point<double> to) {
  for (var i = 0; i < 600; i++) {
    final delta = to - run.position;
    if (delta.magnitude < .08) return;
    run.step(1 / 120, move: delta * min(1, .6 / delta.magnitude));
  }
  fail('Cannot walk to $to from ${run.position}');
}

LiteEnemy _guard(LiteRun run) =>
    run.enemies.singleWhere(run.isSunkenGalleryGuard);

void _defeatGuard(LiteRun run) {
  final guard = _guard(run)..stunned = 5;
  run.projectiles.add(
    LiteProjectile(
      position: guard.position,
      direction: const Point(1, 0),
      speed: 8,
      remaining: 1,
      damage: 10000,
    ),
  );
  run.step(.01);
  expect(guard.hp, 0);
}

void main() {
  test('an old mimic reward bit is not mistaken for the gallery chest', () {
    final run = _open();
    final restored = LiteRun.fromJson(
      run.toJson()..['openedFloorChests'] = {run.inputArena: 1 << 2},
    );
    expect(restored.hasSunkenGallery, isTrue);
    restored.position = LiteThirdAct.sunkenGalleryChest;
    restored.step(.01);
    _defeatGuard(restored);
    expect(restored.openFloorChest(), isTrue);
    final encoded = restored.toJson();
    expect(
      (encoded['openedFloorChests'] as Map)[run.inputArena],
      (1 << 2) | (1 << 5),
    );
    final resumed = LiteRun.fromJson(encoded);
    expect(resumed.openFloorChest(), isFalse);
  });

  test(
    'the lookout is quiet and a live depot guard never holds the main portal',
    () {
      var run = _open();
      run.position = LiteThirdAct.sunkenGalleryLookout;
      run.step(.01);
      expect(run.enemies.where(run.isSunkenGalleryGuard), isEmpty);
      run.position = LiteThirdAct.sunkenGalleryChest;
      run.step(.01);
      final id = _guard(run).id;
      expect(run.openFloorChest(), isFalse);
      run = LiteRun.fromJson(run.toJson(includeEffects: true));
      run.step(.01);
      expect(_guard(run).id, id);
      run.enemies.removeWhere((enemy) => !run.isSunkenGalleryGuard(enemy));
      run.step(.01);
      expect(run.stageClear, isTrue);
      run.position = run.portalPosition;
      expect(run.hasPortalNearby, isTrue);
      expect(run.advanceThirdAct(), isTrue);
      expect(run.toJson(), isNot(contains('sunkenGalleryGuard')));
    },
  );

  test(
    'a missing guard in a checkpoint does not permanently lock the chest',
    () {
      final run = _open()..position = LiteThirdAct.sunkenGalleryChest;
      run.step(.01);
      final missing = _guard(run);
      run.enemies.remove(missing);
      final restored = LiteRun.fromJson(run.toJson());
      expect(restored.openFloorChest(), isFalse);
      restored.step(.01);
      expect(_guard(restored).id, isNot(missing.id));
      _defeatGuard(restored);
      expect(restored.openFloorChest(), isTrue);
    },
  );

  test(
    'possessing the depot guard resolves the encounter and survives reload',
    () {
      final run = _open(coop: true)..position = LiteThirdAct.sunkenGalleryChest;
      run.step(.01);
      final guard = _guard(run);
      final restored = LiteRun.fromJson(
        run.toJson(includeEffects: true)
          ..['hp'] = 0
          ..['position'] = [guard.position.x - 1, guard.position.y]
          ..['ghosts'] = [
            [0, 11, 0, 0, 0, 0, 0, false, 7],
          ]
          ..['ghostVictories'] = ['sacrycrab:normal'],
      );
      for (var tap = 0; tap < LiteGhostPossession.requiredTapCount; tap++) {
        expect(restored.tapGhostPossession(), isTrue);
      }
      expect(restored.hasControlledGhostBody(), isTrue);
      expect(restored.enemies.where(restored.isSunkenGalleryGuard), isEmpty);
      final saved = LiteRun.fromJson(restored.toJson(includeEffects: true));
      expect(saved.hasControlledGhostBody(), isTrue);
      expect(saved.toJson()['sunkenGalleryGuard'], 0);
    },
  );

  for (final seed in [67, 251, 72241, 41119]) {
    test('seed $seed keeps the main floor and adds useful reachable area', () {
      final run = _open(seed: seed);
      final prior = LiteRun.fromJson(run.toJson()..remove('sunkenGallery'));
      expect(prior.hasSunkenGallery, isFalse);
      expect(prior.position, run.position);
      expect(prior.portalPosition, run.portalPosition);
      expect(prior.chamberCenter, run.chamberCenter);
      expect(
        run.floorChests.take(2).map((chest) => chest.state),
        prior.floorChests.map((chest) => chest.state),
      );
      expect(areaFromEntrance(run), greaterThan(areaFromEntrance(prior) + 100));
    });
  }

  test(
    'the gallery can be walked both ways and optional loot pays only once',
    () {
      var run = _open()
        ..position = const Point(95.5, 20)
        ..enemies.clear()
        ..stageClear = true;
      _walk(run, const Point(95.5, 13.5));
      _walk(run, LiteThirdAct.sunkenGalleryLookout);
      _walk(run, const Point(95.5, 13.5));
      _walk(run, const Point(85, 13.5));
      _walk(run, LiteThirdAct.sunkenGalleryChest);
      expect(run.hasMapped(LiteMapSector.annessoEst), isTrue);
      expect(run.openFloorChest(), isFalse);
      _defeatGuard(run);
      final before = run.obser;
      expect(run.openFloorChest(), isTrue);
      expect(run.obser, greaterThan(before));
      final after = run.obser;
      run = LiteRun.fromJson(run.toJson(includeEffects: true));
      expect(run.openFloorChest(), isFalse);
      expect(run.obser, after);
      _walk(run, const Point(85, 13.5));
      _walk(run, const Point(95.5, 13.5));
      _walk(run, const Point(95.5, 20));
      run.position = run.portalPosition;
      expect(run.advanceThirdAct(), isTrue);
      expect(run.hasSunkenGallery, isFalse);
    },
  );

  test(
    'co-op opens one shared gallery chest and rejects unknown portal actors',
    () {
      final run = _open(coop: true)..stageClear = true;
      final guest = run.coopFighter('guest')!
        ..position = LiteThirdAct.sunkenGalleryChest;
      final host = OculumLiteCoop(
        runId: 'gallery',
        localAccount: 'host',
        authority: run,
        send: (_) async => true,
      );
      addTearDown(host.dispose);
      run.position = run.portalPosition;
      expect(host.nearPortal('host'), isTrue);
      expect(host.nearPortal('spectator'), isFalse);
      expect(host.nearPortal('guest'), isFalse);
      guest.position = run.portalPosition;
      expect(host.nearPortal('guest'), isTrue);
      run.suspendCoopControls();
      expect(host.nearPortal('guest'), isFalse);
      guest.position = LiteThirdAct.sunkenGalleryChest;
      expect(
        run.setCoopControls(
          'guest',
          const Point(0, 0),
          guest.position,
          attack: false,
        ),
        isTrue,
      );
      run.step(.01);
      expect(run.openFloorChest(guest), isFalse);
      _defeatGuard(run);
      expect(run.openFloorChest(guest), isTrue);
      final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
      expect(restored.hasSunkenGallery, isTrue);
      final copy = restored.coopFighter('guest')!;
      expect(copy.obser, guest.obser);
      expect(restored.openFloorChest(copy), isFalse);
    },
  );
}
