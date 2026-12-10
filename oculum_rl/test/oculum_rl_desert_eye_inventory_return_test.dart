import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _restore(Map<String, dynamic> state) =>
    LiteRun.fromJson(jsonDecode(jsonEncode(state)) as Map<String, dynamic>);

void main() {
  test('the Desert Eye frees only the abandoned drops on co-op return', () {
    const bow = LiteWeapon.arco;
    const blades = LiteWeapon.doppieLame;
    const sword = LiteWeapon.spadaScudo;
    const scroll = LiteScroll.velo;
    var run =
        LiteRun(
            seed: 41119,
            hero: LiteHero.evasore,
            weapon: bow,
            biome: LiteBiome.deserto,
            explorationRoutes: true,
            playerCount: 2,
          )
          ..shield = 20
          ..restHub = true
          ..obser = 500
          ..ownedWeapons.addAll([blades, sword]);
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, bow),
      isTrue,
    );
    expect(run.fuseWeapons(blades, sword), isTrue);
    expect(run.equipFromForge(bow), isTrue);
    run.restHub = false;
    run.scrolls[scroll.index] = 4;
    expect(run.dropInventoryItem('scroll:${scroll.name}'), isTrue);
    final outside = run.inventoryDrops.single;

    run.position = run.desertEyePosition! + const Point(1.2, 0);
    for (var tick = 0; tick < 30 && !run.inDesertEye; tick++) {
      run.step(.025, move: const Point(-1, 0), walk: true);
    }
    expect(run.inDesertEye, isTrue);
    expect(run.inventoryDrops, isEmpty);
    expect(run.dropInventoryItem('weapon:${sword.name}'), isTrue);
    final fusedId = run.inventoryDrops.single.id;
    final spare = LiteWeapon.values
        .where(
          (weapon) =>
              weapon != bow &&
              weapon != blades &&
              weapon != sword &&
              weapon != LiteWeapon.armamentoNaturale,
        )
        .take(15)
        .toList();
    for (final weapon in spare.take(14)) {
      run.ownedWeapons.add(weapon);
      expect(run.dropInventoryItem('weapon:${weapon.name}'), isTrue);
    }

    final inside = run.toJson();
    final insideRows = (inside['inventoryDrops'] as List)
        .where((item) => item['id'] != outside.id)
        .toList();
    expect(insideRows, hasLength(15));
    run = _restore(inside);
    expect(run.inventoryDrops, hasLength(15));
    final visitor = _restore(run.toJson(includeEffects: true));
    visitor.position = visitor.inventoryDrops
        .singleWhere((drop) => drop.id == fusedId)
        .position;
    expect(visitor.pickUpInventoryDrop(fusedId), isTrue);
    expect(visitor.weaponFusion()?.frame, [blades.name, sword.name]);
    expect(visitor.pickUpInventoryDrop(fusedId), isFalse);

    run.position = run.portalPosition;
    expect(run.advanceCoop(LiteBiome.deserto), isTrue);
    expect(run.inDesertEye, isFalse);
    expect(run.desertEyePosition, isNull);
    final outsideFrame = run.toJson(includeEffects: true);
    final outsideRows = outsideFrame['inventoryDrops'] as List;
    expect(outsideRows.map((item) => item['id']), [outside.id]);
    final legacy = _restore(
      outsideFrame..['inventoryDrops'] = [...outsideRows, ...insideRows],
    );

    for (final world in [run, legacy]) {
      expect(world.inventoryDrops.single.id, outside.id);
      world.ownedWeapons.add(spare.last);
      expect(world.dropInventoryItem('weapon:${spare.last.name}'), isTrue);
      world.position = outside.position;
      expect(world.pickUpInventoryDrop(outside.id), isTrue);
      expect(world.scrolls[scroll.index], 4);
      expect(world.pickUpInventoryDrop(outside.id), isFalse);
      expect(world.toJson()['inventoryDrops'], hasLength(1));
    }
  });
}
