import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _persistentBuffs = {
  LiteRareFloorBuff.movimento,
  LiteRareFloorBuff.cadenza,
  LiteRareFloorBuff.danno,
  LiteRareFloorBuff.difesa,
  LiteRareFloorBuff.scudoOculum,
};

LiteRun _stage(int seed) => LiteRun(
  seed: seed,
  explorationRoutes: true,
  suspendedRoutes: true,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.guanti,
  playerCount: 2,
);

LiteRareFloorBuff? _roll(
  int seed,
  int chest, {
  required bool mimic,
  int floor = 0,
  LiteBiome biome = LiteBiome.campo,
}) => LiteRareFloorBuff.roll(
  seed: seed,
  floor: floor,
  biome: biome,
  chest: chest,
  mimic: mimic,
);

(LiteRun, LiteCoopFighter, int, LiteRareFloorBuff) _withDrop({
  required bool mimic,
}) {
  for (var i = 1; i <= 340; i++) {
    final seed = 101 + i * 991;
    LiteRun? run;
    for (var index = 0; index < 2; index++) {
      final drop = _roll(seed, index, mimic: mimic);
      if (drop == null || !_persistentBuffs.contains(drop)) continue;
      if (run == null) {
        run = _stage(seed);
        run.addCoopFighter(
          'guest',
          'Ospite',
          LiteHero.evasore,
          LiteWeapon.guanti,
        );
      }
      final guest = run.coopFighters.single;
      final site = run.suspendedChestSites[index];
      guest.position = site;
      run.setCoopControls('guest', const Point(0, 0), site, attack: false);
      if (run.canOpenFloorChest(guest) != mimic) {
        return (run, guest, index, drop);
      }
    }
  }
  throw StateError('No deterministic rare loot fixture');
}

void main() {
  test('both independent tables remain rare and use all seven outcomes', () {
    var chests = 0;
    var mimics = 0;
    var chestRevives = 0;
    var mimicRevives = 0;
    final seenChests = <LiteRareFloorBuff>{};
    final seenMimics = <LiteRareFloorBuff>{};
    for (var i = 0; i < 20000; i++) {
      final seed = 101 + i * 991;
      final chest = i % 2;
      final floor = i % 25;
      final biome = LiteBiome.values[i % LiteBiome.values.length];
      final opened = _roll(
        seed,
        chest,
        mimic: false,
        floor: floor,
        biome: biome,
      );
      final defeated = _roll(
        seed,
        chest,
        mimic: true,
        floor: floor,
        biome: biome,
      );
      if (opened != null) {
        chests++;
        seenChests.add(opened);
        if (opened == LiteRareFloorBuff.revive) chestRevives++;
      }
      if (defeated != null) {
        mimics++;
        seenMimics.add(defeated);
        if (defeated == LiteRareFloorBuff.revive) mimicRevives++;
      }
      expect(
        _roll(seed, chest, mimic: false, floor: floor, biome: biome),
        opened,
      );
      expect(
        _roll(seed, chest, mimic: true, floor: floor, biome: biome),
        defeated,
      );
    }
    expect(chests, inInclusiveRange(1230, 1570));
    expect(mimics, inInclusiveRange(2570, 3030));
    expect(chestRevives, inInclusiveRange(25, 80));
    expect(mimicRevives, inInclusiveRange(65, 145));
    expect(seenChests, unorderedEquals(LiteRareFloorBuff.values));
    expect(seenMimics, unorderedEquals(LiteRareFloorBuff.values));
  });

  test('the actual R receiver keeps the rare buff once after restore', () {
    final (run, guest, index, buff) = _withDrop(mimic: false);
    expect(run.rareFloorBuffRank(buff, guest), 0);
    expect(run.useRest(guest), isTrue);
    expect(run.rareFloorBuffRank(buff, guest), 1);
    expect(run.rareFloorBuffRank(buff), 0);
    expect(run.message, contains(buff.label));
    expect(run.message, contains(guest.name));
    final checkpoint = LiteRun.fromJson(run.toJson(includeEffects: true));
    final restored = checkpoint.coopFighters.single;
    expect(checkpoint.floorChests[index].state, LiteFloorChestState.open);
    expect(checkpoint.rareFloorBuffRank(buff, restored), 1);
    expect(checkpoint.openFloorChest(restored), isFalse);
    expect(checkpoint.rareFloorBuffRank(buff, restored), 1);
  });

  test('the guest killing the Mimic owns its single rare reward', () {
    final (run, guest, index, buff) = _withDrop(mimic: true);
    final site = run.suspendedChestSites[index];
    guest.position = site + const Point<double>(0, 1);
    run.step(.02);
    final mimic = run.enemies.singleWhere(run.isFloorMimic)
      ..hp = 1
      ..stunned = 3;
    expect(run.rareFloorBuffRank(buff, guest), 0);
    run.setCoopControls(
      'guest',
      const Point(0, 0),
      mimic.position,
      attack: true,
    );
    for (var step = 0; step < 36 && mimic.hp > 0; step++) {
      run.step(.02);
    }
    expect(mimic.hp, 0);
    expect(run.rareFloorBuffRank(buff, guest), 1);
    expect(run.rareFloorBuffRank(buff), 0);
    expect(run.message, contains(guest.name));
    final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(restored.rareFloorBuffRank(buff, restored.coopFighters.single), 1);
    expect(restored.floorChests[index].state, LiteFloorChestState.defeated);
    restored.step(.1);
    expect(restored.enemies.where(restored.isFloorMimic), isEmpty);
    expect(restored.obser, run.obser);
  });

  test('a companion projectile credits its guest owner', () {
    final (run, guest, index, buff) = _withDrop(mimic: true);
    final site = run.suspendedChestSites[index];
    guest.position = site + const Point<double>(0, 1.1);
    run.step(.02);
    final mimic = run.enemies.singleWhere(run.isFloorMimic)
      ..hp = 1
      ..stunned = 3;
    final companion = LiteClone(
      guest.position,
      30,
      LiteWeapon.guanti,
      id: 95000,
      ownerId: guest.id,
      summoned: true,
    );
    run.clones.add(companion);
    run.projectiles.add(
      LiteProjectile(
        position: site + const Point<double>(0, .8),
        direction: const Point(0, -1),
        speed: 15,
        remaining: 2,
        damage: 10,
        ownerCanHeal: false,
        sourceCloneId: companion.id,
      ),
    );
    for (var step = 0; step < 10 && mimic.hp > 0; step++) {
      run.step(.02);
    }
    expect(mimic.hp, 0);
    expect(run.rareFloorBuffRank(buff, guest), 1);
    expect(run.rareFloorBuffRank(buff), 0);
  });
}
