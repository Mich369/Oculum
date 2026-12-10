import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _run(int seed, LiteBiome biome, {bool suspended = true}) => LiteRun(
  seed: seed,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.arco,
  biome: biome,
  difficulty: LiteDifficulty.difficile,
  explorationRoutes: suspended,
  suspendedRoutes: suspended,
  compassChambers: suspended,
);

List<double> _outline(LiteRun run) {
  final room = run.secretRoomChamber!;
  return [room.left, room.top, room.right, room.bottom];
}

void _checkRoom(LiteRun run) {
  final reason = 'seed ${run.seed}, ${run.inputArena}';
  expect(run.hasSecretRoom, isTrue, reason: reason);
  expect(run.secretRoomChamber, isNotNull, reason: reason);
  final room = run.secretRoomChamber!;
  expect(room.contains(run.secretCachePosition), isTrue, reason: reason);
  if (!run.usesSuspendedFloor) {
    expect(
      run.obstacles.where((wall) => wall.secretGate),
      hasLength(1),
      reason: reason,
    );
    return;
  }
  expect(run.floorSectorAt(run.secretCachePosition), isNotNull, reason: reason);
  if (run.hiddenTreasureRoute != null) {
    expect(
      run.visibleSuspendedPlatforms,
      isNot(contains(room)),
      reason: reason,
    );
    expect(run.suspendedPlatforms, contains(room), reason: reason);
  }
  if ((run.toJson()['hiddenTreasure'] as List?)?.length != 5) return;
  expect(
    run.visibleSuspendedPlatforms.any(
      (pad) => pad.contains(run.secretCachePosition),
    ),
    isFalse,
    reason: reason,
  );
  final entry = _attachedRoomEntry(run);
  final destination = run.secretCachePosition - entry;
  const radius = .42;
  const diagonal = radius * .7071067811865476;
  for (var i = 0; i <= 30; i++) {
    final at = entry + destination * (i / 30);
    final location = '$reason, ponte da $entry alla stanza, campione $at';
    expect(
      run.obstacles.any(
        (wall) => !wall.breakable && wall.visibleAt(at, radius),
      ),
      isFalse,
      reason: location,
    );
    for (final offset in const [
      Point<double>(0, 0),
      Point<double>(-radius, 0),
      Point<double>(radius, 0),
      Point<double>(0, -radius),
      Point<double>(0, radius),
      Point<double>(-diagonal, -diagonal),
      Point<double>(diagonal, -diagonal),
      Point<double>(-diagonal, diagonal),
      Point<double>(diagonal, diagonal),
    ]) {
      expect(run.floorSectorAt(at + offset), isNotNull, reason: location);
    }
  }
}

Point<double> _attachedRoomEntry(LiteRun run) {
  final bridge = run.suspendedPlatforms.singleWhere(
    (pad) => pad.bridge && !run.visibleSuspendedPlatforms.contains(pad),
  );
  final aim = Point<double>(
    (bridge.left + bridge.right) / 2,
    (bridge.top + bridge.bottom) / 2,
  );
  return bridge.right - bridge.left > bridge.bottom - bridge.top
      ? Point(
          aim.x < run.secretCachePosition.x ? bridge.left : bridge.right,
          aim.y,
        )
      : Point(
          aim.x,
          aim.y < run.secretCachePosition.y ? bridge.top : bridge.bottom,
        );
}

void _clearAndAdvance(LiteRun run, [LiteBiome? biome]) {
  run
    ..stageClear = true
    ..position = run.portalPosition;
  expect(run.advance(biome), isTrue, reason: run.inputArena);
}

void _enterSecondAct(LiteRun run, LiteRealm realm) {
  run
    ..stageClear = true
    ..position = run.portalPosition;
  expect(run.enterRestHub(), isTrue, reason: run.inputArena);
  run.position = run.portalPosition;
  expect(run.enterSecondAct(realm), isTrue, reason: run.inputArena);
}

LiteRun _enterSecret(int seed) {
  final run = _run(seed, LiteBiome.dungeon)
    ..stage = LiteRun.finalStage
    ..thirdRoom = LiteThirdAct.rooms.length
    ..stageClear = true
    ..victorious = true
    ..achievements.addAll(['campagna-completata', 'atto-iii-completato']);
  expect(run.enterSecretAct(), isTrue);
  return run;
}

void _walk(LiteRun run, Point<double> destination, [LiteCoopFighter? guest]) {
  for (var i = 0; i < 250; i++) {
    final current = guest?.position ?? run.position;
    if (current.distanceTo(destination) < .09) return;
    if (guest != null) {
      expect(
        run.setCoopControls(
          guest.account,
          destination - current,
          destination,
          attack: false,
          slow: true,
        ),
        isTrue,
      );
      run.step(.037);
    } else {
      run.step(.037, move: destination - current, walk: true);
    }
  }
  fail(
    'Walk did not reach $destination from ${guest?.position ?? run.position}',
  );
}

LiteRun _reload(LiteRun run, {bool legacy = false}) {
  final json = jsonDecode(jsonEncode(run.toJson())) as Map<String, dynamic>;
  if (legacy) json.remove('hiddenTreasure');
  return LiteRun.fromJson(json);
}

void main() {
  test('generates a physical secret on every campaign floor and realm', () {
    for (final seed in [2, 67, 131, 251, 3690, 41119, 72241]) {
      for (final biome in LiteBiome.values) {
        final run = _run(seed, biome);
        for (var floor = 0; floor <= LiteRun.finalStage; floor++) {
          expect(run.stage, floor);
          _checkRoom(run);
          if (floor == LiteRun.finalStage) break;
          run.stageClear = true;
          if (floor == LiteRun.secondActEntranceFloor) {
            for (final realm in LiteRealm.values) {
              final detour = _reload(run);
              _enterSecondAct(detour, realm);
              for (var room = 1; room <= LiteSecondAct.actTwoRooms; room++) {
                _checkRoom(detour);
                if (room != LiteSecondAct.actTwoRooms) _clearAndAdvance(detour);
              }
            }
            _enterSecondAct(run, LiteRealm.inferno);
            while (run.actRoom < LiteSecondAct.actTwoRooms) {
              _clearAndAdvance(run);
            }
          }
          _clearAndAdvance(run, biome);
        }
        run
          ..achievements.add('campagna-completata')
          ..stageClear = true
          ..victorious = true;
        expect(run.enterThirdAct(), isTrue);
        for (var room = 1; room <= LiteThirdAct.rooms.length; room++) {
          _checkRoom(run);
          if (room != LiteThirdAct.rooms.length) _clearAndAdvance(run);
        }
      }
      final secret = _enterSecret(seed);
      for (var room = 1; room <= LiteSecretAct.stageCount; room++) {
        expect(secret.secretDepth, room);
        _checkRoom(secret);
        if (room != LiteSecretAct.stageCount) _clearAndAdvance(secret);
      }
    }
  });

  test('walks both ways across the seed 2 bridge in Act III', () {
    final run = _run(2, LiteBiome.campo)
      ..stage = LiteRun.finalStage
      ..stageClear = true
      ..victorious = true
      ..achievements.add('campagna-completata');
    expect(run.enterThirdAct(), isTrue);
    while (run.thirdRoom < 3) {
      _clearAndAdvance(run);
    }

    final entry = _attachedRoomEntry(run);
    final center = run.secretCachePosition;
    run
      ..enemies.clear()
      ..fauna.clear()
      ..position = entry;
    expect(run.secretRoomRevealed, isFalse);
    _walk(run, center);
    expect(run.secretRoomRevealed, isTrue);
    _walk(run, entry);
  });

  test('classic arenas each keep one gate and their cache', () {
    final run = _run(131, LiteBiome.campo, suspended: false);
    _checkRoom(run);
    for (var floor = 1; floor <= LiteRun.finalStage; floor++) {
      if (run.stage == LiteRun.secondActEntranceFloor) {
        _enterSecondAct(run, LiteRealm.inferno);
        for (var room = 1; room <= LiteSecondAct.actTwoRooms; room++) {
          _checkRoom(run);
          if (room != LiteSecondAct.actTwoRooms) _clearAndAdvance(run);
        }
      }
      _clearAndAdvance(run, LiteBiome.campo);
      _checkRoom(run);
    }
  });

  test(
    'attached room preserves discovery, contents and bridge in co-op saves',
    () {
      final run = _enterSecret(251);
      run
        ..enemies.clear()
        ..fauna.clear();
      final baseline = _outline(run);
      expect(_outline(_reload(run)), baseline);
      final old = _reload(run, legacy: true);
      expect(_outline(old), baseline);
      final bridge = run.suspendedPlatforms.singleWhere(
        (pad) => pad.bridge && !run.visibleSuspendedPlatforms.contains(pad),
      );
      final entry = Point(
        (bridge.left + bridge.right) / 2,
        (bridge.top + bridge.bottom) / 2,
      );
      final delta = run.secretCachePosition - entry;
      run.position = entry - delta * .45;
      _walk(run, entry);
      _walk(run, run.secretCachePosition);
      expect(run.secretRoomRevealed, isTrue);
      final restored = _reload(run);
      expect(_outline(restored), baseline);
      expect(restored.secretRoomRevealed, isTrue);
      expect(
        restored.obstacles.where((wall) => wall.amphoraObser != null).length,
        run.obstacles.where((wall) => wall.amphoraObser != null).length,
      );
      if (!restored.hiddenTreasureGuarded) {
        expect(restored.openFloorChest(), isTrue);
        expect(_reload(restored).openFloorChest(), isFalse);
      }
      _walk(restored, entry);
    },
  );
}
