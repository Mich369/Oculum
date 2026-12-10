import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

import '../tool/verifica-ali-sospese.dart' as verification;

Map<String, dynamic> _wireFrame(LiteRun run) =>
    jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
        as Map<String, dynamic>;

Map<String, dynamic> _wings(Map<String, dynamic> frame) =>
    frame['floorWings'] as Map<String, dynamic>;

Map<String, dynamic> _enemyFrame(Map<String, dynamic> frame, int id) =>
    (frame['enemies'] as List).cast<Map<String, dynamic>>().singleWhere(
      (enemy) => enemy['id'] == id,
    );

LiteEnemy _enemy(LiteRun run, int id) =>
    run.enemies.singleWhere((enemy) => enemy.id == id);

List<int> _visit(LiteRun run, LiteMapSector room) {
  final before = run.enemies.map((enemy) => enemy.id).toSet();
  run.position = verification.endOf(run, room);
  run.step(.015);
  return run.enemies
      .where(
        (enemy) => run.isFloorWingEnemy(enemy) && !before.contains(enemy.id),
      )
      .map((enemy) => enemy.id)
      .toList();
}

void _defeat(LiteRun run, int id) {
  final target = _enemy(run, id);
  run.projectiles.add(
    LiteProjectile(
      position: target.position,
      direction: const Point(1, 0),
      speed: 6,
      remaining: .2,
      damage: 10000,
      ownerCanHeal: true,
    ),
  );
  run.step(.04);
  expect(run.enemies.any((enemy) => enemy.id == id), isFalse);
}

void main() {
  test('old active wings recover room from species and saved guard post', () {
    var run = verification.openRun(196, LiteBiome.dungeon);
    final north = _visit(run, LiteMapSector.alaAlta);
    final court = _visit(run, LiteMapSector.corteEst);
    expect(north, hasLength(3));
    expect(court, isNotEmpty);

    // Both rooms have defenders, including one who moved to the other wing.
    final moved = court.first;
    final destination = verification.endOf(run, LiteMapSector.alaAlta);
    _enemy(run, moved).position = destination;
    final frame = _wireFrame(run);
    final rooms = _wings(frame).remove('rooms');
    for (final id in north) {
      _enemyFrame(frame, id).remove('guard');
    }
    run = LiteRun.fromJson(frame);
    expect(_enemy(run, moved).position, destination);
    expect(_wings(_wireFrame(run))['rooms'], rooms);
    expect(run.ascensionDustOf(), 0);

    _defeat(run, north.first);
    expect(run.ascensionDustOf(), 0);
    run = LiteRun.fromJson(_wireFrame(run));
    _defeat(run, north[1]);
    expect(run.ascensionDustOf(), 0);
    _defeat(run, north.last);
    expect(run.ascensionDustOf(), 1);
    for (final id in court) {
      _defeat(run, id);
    }
    expect(run.ascensionDustOf(), 2);
    final restored = LiteRun.fromJson(_wireFrame(run));
    restored.step(.1);
    expect(restored.ascensionDustOf(), 2);
    expect(
      restored.toJson()['dustZones'],
      unorderedEquals(['${run.inputArena}/wing/0', '${run.inputArena}/wing/2']),
    );
  });

  test(
    'one visited combat room suffices through co-op checkpoint recovery',
    () {
      var run = verification.openRun(196, LiteBiome.dungeon, 2);
      expect(
        run.addCoopFighter('guest', 'Guest', LiteHero.evasore, LiteWeapon.arco),
        isTrue,
      );
      final north = _visit(run, LiteMapSector.alaAlta);
      expect(_visit(run, LiteMapSector.annessoEst), isEmpty);
      final frame = _wireFrame(run);
      final rooms = _wings(frame).remove('rooms');
      _wings(frame).remove('species');
      for (final id in north) {
        _enemyFrame(frame, id).remove('guard');
      }
      run = LiteRun.fromJson(frame);
      expect(_wings(_wireFrame(run))['rooms'], rooms);
      for (final id in north) {
        expect(
          run.setCoopControls(
            'guest',
            const Point(0, 0),
            run.position,
            attack: false,
          ),
          isTrue,
        );
        _defeat(run, id);
      }
      expect(run.ascensionDustOf(), 1);
      expect(run.ascensionDustOf(run.coopFighter('guest')!), 1);
    },
  );

  test('ambiguous legacy defender stays unassigned across a newer save', () {
    var run = verification.openRun(196, LiteBiome.dungeon);
    final north = _visit(run, LiteMapSector.alaAlta);
    final court = _visit(run, LiteMapSector.corteEst);
    final frame = _wireFrame(run);
    _wings(frame).remove('rooms');
    _wings(frame).remove('species');
    for (final id in [...north, ...court]) {
      _enemyFrame(frame, id).remove('guard');
    }
    run = LiteRun.fromJson(frame);
    final resaved = _wireFrame(run);
    // The fallback AI guard post now reproduces current coordinates, which
    // still provide no evidence of where this defender originally spawned.
    expect(_enemyFrame(resaved, north.first)['guard'], isNotNull);
    run = LiteRun.fromJson(resaved);
    expect(_wings(_wireFrame(run))['rooms'], isNull);

    final south = _visit(run, LiteMapSector.alaBassa);
    expect(south, isNotEmpty);
    for (final id in [...north, ...court, ...south]) {
      _defeat(run, id);
    }
    expect(run.ascensionDustOf(), 1);
    expect(run.toJson()['dustZones'], ['${run.inputArena}/wing/1']);
  });

  test('a defender with unknown origin can block an early room reward', () {
    var run = verification.openRun(196, LiteBiome.dungeon);
    final north = _visit(run, LiteMapSector.alaAlta);
    final court = _visit(run, LiteMapSector.corteEst);
    final frame = _wireFrame(run);
    _wings(frame).remove('rooms');
    for (final id in court) {
      _enemyFrame(frame, id).remove('guard');
    }
    run = LiteRun.fromJson(frame);
    expect(_wings(_wireFrame(run))['rooms'], {
      for (final id in north) '$id': 0,
    });
    for (final id in north) {
      _defeat(run, id);
    }
    expect(run.ascensionDustOf(), 0);
    expect(
      run.enemies.where(run.isFloorWingEnemy).map((enemy) => enemy.id),
      court,
    );
  });

  test(
    'recovered legacy room respects a room reward already in the ledger',
    () {
      var run = verification.openRun(196, LiteBiome.dungeon);
      final north = _visit(run, LiteMapSector.alaAlta);
      final frame = _wireFrame(run..ascensionDust = 7);
      _wings(frame).remove('rooms');
      frame['dustZones'] = ['${run.inputArena}/wing/0'];
      run = LiteRun.fromJson(frame);
      for (final id in north) {
        _defeat(run, id);
      }
      expect(run.ascensionDustOf(), 7);
      expect(run.toJson()['dustZones'], ['${run.inputArena}/wing/0']);
    },
  );
}
