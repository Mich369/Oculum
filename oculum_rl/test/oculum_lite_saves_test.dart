import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/services/oculum_lite_save_files_native.dart';
import 'package:oculum_rl/services/oculum_lite_saves.dart';
import 'package:oculum_rl/services/oculum_save_profile.dart';
import 'package:oculum_rl/widgets/oculum_lite_appearance.dart';
import 'package:shared_preferences/shared_preferences.dart';

OculumLiteSaveSlot _slot() {
  final run = LiteRun(
    seed: 29,
    hero: LiteHero.duplicatore,
    weapon: LiteWeapon.piccaOssidiana,
    biome: LiteBiome.postea,
  );
  run.clones.addAll([
    LiteClone(const Point(6, 11), 4, LiteWeapon.arco, id: 70),
    LiteClone(
      const Point(7, 11),
      0,
      LiteWeapon.balestraRunica,
      companion: LiteCompanion.drone,
      id: 71,
      maxHp: 38,
    )..downRemaining = 6.5,
  ]);
  return OculumLiteSaveSlot(
    run: run,
    name: 'Clonatrice',
    appearance: const OculumLiteAppearance(
      body: OculumLiteBody.feminine,
      lineage: OculumLiteLineage.goblin,
    ),
    attempt: 2,
    startingWeapon: LiteWeapon.arco,
    startingBiome: LiteBiome.postea,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a legacy slot can restore a missing look and its original arena', () {
    final source = jsonDecode(_slot().encode()) as Map<String, dynamic>;
    source.remove('look');
    source.remove('startingBiome');
    source.remove('startingWeapon');
    final arena = source['run'] as Map<String, dynamic>;
    arena['biome'] = LiteBiome.dungeon.name;
    final save = OculumLiteSaveSlot.decode(jsonEncode(source));
    expect(save.appearance.toJson(), const OculumLiteAppearance().toJson());
    expect(save.run.biome, LiteBiome.dungeon);
    expect(save.startingBiome, LiteBiome.postea);
    expect(save.startingWeapon, LiteWeapon.piccaOssidiana);
  });

  test('an old evasore slot without a look uses the canonical Ink sprite', () {
    final source = jsonDecode(_slot().encode()) as Map<String, dynamic>;
    (source['run'] as Map<String, dynamic>)['hero'] = LiteHero.evasore.name;
    source['look'] = <String, dynamic>{};
    final restored = OculumLiteSaveSlot.decode(jsonEncode(source));
    expect(restored.appearance.sameAs(OculumLiteAppearance.evasore), isTrue);

    final customized = _slot().appearance;
    source['look'] = customized.toJson();
    final withLook = OculumLiteSaveSlot.decode(jsonEncode(source));
    expect(withLook.appearance.sameAs(customized), isTrue);
  });

  test('Gran Scostumato is granted for a won Scostubandito run only', () {
    final bandit = LiteRun(
      seed: 29,
      hero: LiteHero.scostubandito,
      weapon: LiteWeapon.arco,
    )..stage = LiteRun.finalStage;
    final other =
        LiteRun(seed: 29, hero: LiteHero.ashley, weapon: LiteWeapon.arco)
          ..stage = LiteRun.finalStage
          ..victorious = true;
    const empty = OculumLiteProgress();
    expect(empty.recordRun(bandit).canPlay(LiteHero.granScostumato), isFalse);
    expect(empty.recordRun(other).canPlay(LiteHero.granScostumato), isFalse);
    bandit.victorious = true;
    final progress = OculumLiteProgress.decode(
      empty.recordRun(bandit).encode(),
    );
    expect(progress.canPlay(LiteHero.granScostumato), isTrue);
    expect(progress.recordRun(other).canPlay(LiteHero.granScostumato), isTrue);
  });

  test(
    'native slots import legacy data and recover their own backup',
    () async {
      final slot = _slot();
      final key = oculumLiteSaveSlotKey(0);
      final legacy = slot.encode();
      SharedPreferences.setMockInitialValues({key: legacy});
      final prefs = await SharedPreferences.getInstance();
      final directory = await Directory.systemTemp.createTemp(
        'oculum-rl-save-',
      );
      final main = File.fromUri(directory.uri.resolve('$key.json'));
      final backup = File.fromUri(directory.uri.resolve('$key.backup.json'));
      addTearDown(() async {
        for (final file in [main, backup]) {
          if (await file.exists()) await file.delete();
        }
        await directory.delete();
      });
      final native = OculumLiteNativeSaveFiles(directory);
      final store = OculumLiteSaveStore(prefs, native);
      expect((await store.read(0)).encoded, legacy);
      expect(await main.exists(), isFalse);
      slot.run.obser = 36;
      final progress = slot.encode();
      await store.write(0, progress);
      expect(await main.readAsString(), progress);
      expect(await backup.readAsString(), legacy);
      expect(prefs.getString(key), legacy);

      slot.run.obser = 43;
      await store.write(0, slot.encode());
      expect(await backup.readAsString(), progress);
      await main.writeAsString('{"schema":1,"run":');
      final resumed = await OculumLiteSaveStore(null, native).read(0);
      expect(resumed.recovered, isTrue);
      expect(resumed.save!.run.obser, 36);
      expect(resumed.save!.run.weapon, LiteWeapon.piccaOssidiana);
      expect(resumed.save!.run.clones.first.hp, 4);
      expect(resumed.save!.run.clones.last.companion, LiteCompanion.drone);
      expect(resumed.save!.run.clones.last.downRemaining, 6.5);
      expect(resumed.save!.appearance.body, OculumLiteBody.feminine);
      await store.write(0, resumed.encoded!);
      expect((await store.read(0)).recovered, isFalse);
      expect(await backup.readAsString(), progress);
      expect((await store.read(1)).save, isNull);
    },
  );

  test(
    'browser preferences do not overwrite an entirely unreadable slot',
    () async {
      final key = oculumLiteSaveSlotKey(1);
      SharedPreferences.setMockInitialValues({
        key: 'interrotto',
        '$key.backup': 'danneggiato',
      });
      final prefs = await SharedPreferences.getInstance();
      final store = OculumLiteSaveStore(prefs);
      expect((await store.read(1)).unreadable, isTrue);
      await expectLater(store.write(1, _slot().encode()), throwsStateError);
      expect(prefs.getString(key), 'interrotto');
      expect(prefs.getString('$key.backup'), 'danneggiato');
      expect((await store.read(0)).unreadable, isFalse);
    },
  );

  test(
    'profile spends only earned sigils and freezes upgrades in each run',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = OculumLiteSaveStore(prefs);
      final cleared = _slot().run
        ..stage = 3
        ..stageClear = true
        ..achievements.add(LiteRun.unlockScostubandito);
      final progress = const OculumLiteProgress().recordRun(cleared);
      expect(progress.unspent, 2);
      expect(progress.recordRun(cleared), same(progress));
      final purchased = progress
          .buy(LitePermanentUpgrade.vita)!
          .buy(LitePermanentUpgrade.danni)!;
      expect(purchased.buy(LitePermanentUpgrade.oculum), isNull);
      await store.writeProgress(purchased);
      final reopened = await OculumLiteSaveStore(prefs).readProgress();
      expect(reopened.scostubanditoUnlocked, isTrue);
      expect(reopened.unspent, 0);
      final next = LiteRun(
        seed: 31,
        hero: LiteHero.scostubandito,
        weapon: LiteWeapon.arco,
        upgrades: reopened.upgrades,
      );
      expect(next.hp, 105);
      expect(next.weapon, LiteWeapon.fucileScostubandito);
      expect(next.weaponDamage, 14);
      expect(cleared.maxHp, 100);
      expect(LiteRun.fromJson(next.toJson()).maxHp, 105);
    },
  );

  test('deleting a slot succeeds with a damaged legacy receipt log', () async {
    final oldLog = oculumProfiledStorageKey('oculum_rl_runs_v1');
    final first = oculumLiteSaveSlotKey(0);
    final second = oculumLiteSaveSlotKey(1);
    final firstSave = _slot().encode();
    final secondSave = _slot().encode();
    SharedPreferences.setMockInitialValues({
      oldLog: '{ricevute danneggiate',
      first: firstSave,
      second: secondSave,
    });
    final prefs = await SharedPreferences.getInstance();
    final store = OculumLiteSaveStore(prefs);
    await store.deleteSlot(0);
    expect((await store.read(0)).save, isNull);
    expect((await store.read(1)).encoded, secondSave);
    expect(prefs.getString(oldLog), '{ricevute danneggiate');
  });

  test('legacy evidence migrates only into the slot that earned it', () async {
    final bandit = _slot();
    bandit.run.achievements.add(LiteRun.unlockScostubandito);
    final global = const OculumLiteProgress(unlockedHeroes: {LiteHero.pollo});
    SharedPreferences.setMockInitialValues({
      oculumLiteSaveSlotKey(0): bandit.encode(),
      oculumLiteSaveSlotKey(1): _slot().encode(),
      oculumProfiledStorageKey('oculum_lite_progress'): global.encode(),
    });
    final store = OculumLiteSaveStore(await SharedPreferences.getInstance());
    final first = await store.readSlotProgress(0);
    final second = await store.readSlotProgress(1);
    expect(first.canPlay(LiteHero.scostubandito), isTrue);
    expect(first.canPlay(LiteHero.pollo), isFalse);
    expect(second.canPlay(LiteHero.scostubandito), isFalse);
    expect(second.canPlay(LiteHero.pollo), isFalse);

    await store.recordSlotRunReceipt(0, bandit.run.slimeCreditId, first);
    await store.write(0, _slot().encode());
    final replay = await store.readSlotProgress(0);
    expect(replay.canPlay(LiteHero.scostubandito), isTrue);
    expect(
      (await store.reviewSlotUnlocks(0)).after.canPlay(LiteHero.scostubandito),
      isTrue,
    );
  });

  test(
    'review, deletion and the oracle stay inside the selected slot',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = OculumLiteSaveStore(await SharedPreferences.getInstance());
      const earned = OculumLiteProgress(unlockedHeroes: {LiteHero.pollo});
      const unconfirmed = OculumLiteProgress(
        unlockedHeroes: {LiteHero.pollo, LiteHero.vampiro},
      );
      const other = OculumLiteProgress(unlockedHeroes: {LiteHero.assassino});
      await store.recordSlotRunReceipt(0, 'attempt A', earned);
      await store.recordSlotRunReceipt(0, 'attempt A', earned);
      await store.writeSlotProgress(0, unconfirmed);
      await store.writeSlotProgress(1, other);
      final evidence = await store.reviewSlotUnlocks(0);
      expect(evidence.runs, 1);
      expect(evidence.before.canPlay(LiteHero.vampiro), isTrue);
      expect(evidence.after.canPlay(LiteHero.vampiro), isFalse);
      expect(evidence.after.canPlay(LiteHero.pollo), isTrue);
      expect(evidence.after.canPlay(LiteHero.assassino), isFalse);

      const memory = LiteRestMemory('slot-one', LiteRestItem.chakram, 1);
      await store.saveRestMemory(memory, slot: 1);
      expect(await store.readRestMemory(slot: 0), isNull);
      expect((await store.readRestMemory(slot: 1))?.id, memory.id);
      await store.deleteSlot(0);
      expect(
        (await store.readSlotProgress(0)).canPlay(LiteHero.pollo),
        isFalse,
      );
      await expectLater(store.reviewSlotUnlocks(0), throwsStateError);
      expect(
        (await store.readSlotProgress(1)).canPlay(LiteHero.assassino),
        isTrue,
      );
      expect((await store.readRestMemory(slot: 1))?.id, memory.id);
    },
  );

  test(
    'co-op claims survive rejoining and revocation survives backup recovery',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var store = OculumLiteSaveStore(prefs);
      expect(await store.bindCoopRunSlot('run/host', 0), 0);
      expect(await store.bindCoopRunSlot('run/guest', 1), 1);
      store = OculumLiteSaveStore(prefs);
      expect(await store.bindCoopRunSlot('run/host', 2), 0);
      expect(await store.bindCoopRunSlot('run/guest', 4), 1);

      await store.deleteSlot(0);
      final key = oculumProfiledStorageKey('oculum_rl_coop_slots');
      await prefs.setString(key, '{"torn":');
      expect(await store.bindCoopRunSlot('run/host', 2), isNull);
      expect(await store.bindCoopRunSlot('run/guest', 4), 1);
      expect(await store.bindCoopRunSlot('new-run/host', 2), 2);

      await store.deleteAllSlots();
      expect(await store.bindCoopRunSlot('run/guest', 4), isNull);
      expect(await store.bindCoopRunSlot('new-run/host', 2), isNull);
      expect(await store.bindCoopRunSlot('next-run/host', 3), 3);
    },
  );
}
