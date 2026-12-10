import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/services/oculum_lite_save_files.dart';
import 'package:oculum_rl/services/oculum_lite_save_files_native.dart';
import 'package:oculum_rl/services/oculum_lite_saves.dart';
import 'package:oculum_rl/widgets/oculum_lite_appearance.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemorySaveFiles implements OculumLiteSaveFiles {
  final copies = <String, String>{};
  (String, String)? blockedWrite;

  @override
  Future<Object?> read(String key) async => copies[key];

  @override
  Future<void> replace(String key, String value) async {
    if ((key, value) == blockedWrite) throw StateError('Simulated write error');
    copies[key] = value;
  }
}

String _save(int seed, int obser) {
  final run = LiteRun(
    seed: seed,
    hero: LiteHero.duplicatore,
    weapon: LiteWeapon.piccaOssidiana,
    biome: LiteBiome.postea,
  )..obser = obser;
  return OculumLiteSaveSlot(
    run: run,
    name: 'Clonatrice',
    appearance: const OculumLiteAppearance(
      body: OculumLiteBody.feminine,
      lineage: OculumLiteLineage.goblin,
    ),
    attempt: 1,
    startingWeapon: LiteWeapon.piccaOssidiana,
    startingBiome: LiteBiome.postea,
  ).encode();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = oculumLiteSaveSlotKey(0);

  test(
    'a reused native slot recovers the first new snapshot from disk',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'oculum-rl-reused-',
      );
      final primary = File.fromUri(directory.uri.resolve('$key.json'));
      addTearDown(() async {
        await for (final entity in directory.list(followLinks: false)) {
          if (entity is File) await entity.delete();
        }
        await directory.delete();
      });
      final native = OculumLiteNativeSaveFiles(directory);
      final store = OculumLiteSaveStore(null, native);
      await store.write(0, _save(29, 21));
      await store.deleteSlot(0);
      expect((await store.read(0)).save, isNull);
      await store.write(0, _save(31, 47));
      await primary.writeAsString('{"schema":1,"run":', flush: true);
      final reopened = await OculumLiteSaveStore(null, native).read(0);
      expect(reopened.recovered, isTrue);
      expect(reopened.save!.run.seed, 31);
      expect(reopened.save!.run.obser, 47);
      expect(reopened.save!.appearance.lineage, OculumLiteLineage.goblin);
    },
  );

  test('rejoining repairs a corrupt co-op slot binding copy', () async {
    final files = _MemorySaveFiles();
    final store = OculumLiteSaveStore(null, files);
    await store.bindCoopRunSlot('run/removed', 0);
    await store.bindCoopRunSlot('run/guest', 1);
    await store.deleteSlot(0);
    final bindingKey = files.copies.keys.singleWhere(
      (key) => key.endsWith('oculum_rl_coop_slots'),
    );
    final backupKey = '$bindingKey.backup';
    const corrupt = '{"run/guest":';

    files.copies[bindingKey] = corrupt;
    expect(await store.bindCoopRunSlot('run/guest', 2), 1);
    files.copies[backupKey] = corrupt;
    final reopened = OculumLiteSaveStore(null, files);
    expect(await reopened.bindCoopRunSlot('run/removed', 2), isNull);
    expect(await reopened.bindCoopRunSlot('run/guest', 2), 1);

    files.copies[bindingKey] = corrupt;
    expect(await reopened.bindCoopRunSlot('run/guest', 2), 1);
  });

  test('saving unchanged slot progress repairs a corrupt reserve', () async {
    final files = _MemorySaveFiles();
    final store = OculumLiteSaveStore(null, files);
    const early = OculumLiteProgress(bestClearedFloor: 5);
    const earned = OculumLiteProgress(
      bestClearedFloor: 17,
      unlockedHeroes: {LiteHero.brigantePet},
      upgrades: {LitePermanentUpgrade.vita: 1},
    );
    await store.writeSlotProgress(0, early);
    await store.writeSlotProgress(0, earned);
    final progressKey = files.copies.keys.singleWhere(
      (key) => key.endsWith('progress') && files.copies[key] == earned.encode(),
    );

    await store.writeSlotProgress(0, earned);
    expect(files.copies['$progressKey.backup'], early.encode());

    files.copies['$progressKey.backup'] = '{interrupted';
    await store.writeSlotProgress(0, earned);
    expect(files.copies['$progressKey.backup'], earned.encode());
    files.copies[progressKey] = '{interrupted';
    final restored = await store.readSlotProgress(0);
    expect(restored.canPlay(LiteHero.brigantePet), isTrue);
    expect(restored.upgrades[LitePermanentUpgrade.vita], 1);
  });

  test('replaying a run receipt repairs either unreadable copy once', () async {
    final files = _MemorySaveFiles();
    final store = OculumLiteSaveStore(null, files);
    const observed = OculumLiteProgress(
      unlockedHeroes: {LiteHero.brigantePet},
      slimeCounters: {'run-31': 6},
    );
    Future<void> save() => store.recordSlotRunReceipt(0, 'run-31', observed);
    await save();
    final receiptKey = files.copies.keys.singleWhere(
      (key) => !key.endsWith('.backup'),
    );
    final expected = files.copies[receiptKey];

    files.copies['$receiptKey.backup'] = '{interrupted';
    await save();
    expect(files.copies['$receiptKey.backup'], expected);

    files.copies[receiptKey] = '{interrupted';
    expect((await store.readSlotProgress(0)).slimeKills, 6);
    await save();
    expect(files.copies[receiptKey], expected);
    expect((await store.readSlotProgress(0)).slimeKills, 6);
    expect((await store.readSlotProgress(1)).slimeKills, 0);
  });

  test('the first committed snapshot can recover a damaged primary', () async {
    final files = _MemorySaveFiles();
    final store = OculumLiteSaveStore(null, files);
    final value = _save(29, 21);
    await store.write(0, value);
    files.copies[key] = '{"schema":1,"run":';

    final reopened = await store.read(0);
    expect(reopened.recovered, isTrue);
    expect(reopened.encoded, value);
    expect(reopened.save!.run.obser, 21);
  });

  test('a reused slot recovers only the newly committed run', () async {
    final files = _MemorySaveFiles();
    final store = OculumLiteSaveStore(null, files);
    await store.write(0, _save(29, 21));
    await store.deleteSlot(0);
    expect((await store.read(0)).save, isNull);
    final replacement = _save(31, 47);
    await store.write(0, replacement);
    files.copies[key] = '{"schema":1,"run":';

    final reopened = await store.read(0);
    expect(reopened.recovered, isTrue);
    expect(reopened.encoded, replacement);
    expect(reopened.save!.run.seed, 31);
    expect(reopened.save!.run.obser, 47);
    expect(reopened.save!.appearance.body, OculumLiteBody.feminine);
    expect(reopened.save!.appearance.lineage, OculumLiteLineage.goblin);
  });

  test(
    'retry restores the first backup and preserves a valid older backup',
    () async {
      final files = _MemorySaveFiles();
      final store = OculumLiteSaveStore(null, files);
      final value = _save(31, 47);
      final previous = _save(31, 43);
      files.copies[key] = value;
      for (final backup in <String?>[null, '{"deleted":true}', '{broken']) {
        if (backup == null) {
          files.copies.remove('$key.backup');
        } else {
          files.copies['$key.backup'] = backup;
        }
        await store.write(0, value);
        expect(files.copies['$key.backup'], value);
      }

      files.copies['$key.backup'] = previous;
      await store.write(0, value);
      expect(files.copies['$key.backup'], previous);
    },
  );

  test(
    'an interrupted commit keeps a deleted slot empty until retry',
    () async {
      final files = _MemorySaveFiles();
      final store = OculumLiteSaveStore(null, files);
      await store.write(0, _save(29, 21));
      await store.deleteSlot(0);
      final replacement = _save(31, 47);
      files.blockedWrite = (key, replacement);
      await expectLater(store.write(0, replacement), throwsStateError);
      expect((await store.read(0)).save, isNull);

      files.blockedWrite = null;
      await store.write(0, replacement);
      files.copies[key] = '{"schema":1,"run":';
      expect((await store.read(0)).encoded, replacement);
    },
  );

  test(
    'native migration keeps the readable legacy slot as its backup',
    () async {
      final files = _MemorySaveFiles();
      final source = jsonDecode(_save(29, 21)) as Map<String, dynamic>;
      source.remove('look');
      final previous = jsonEncode(source);
      SharedPreferences.setMockInitialValues({key: previous});
      final preferences = await SharedPreferences.getInstance();
      final store = OculumLiteSaveStore(preferences, files);
      expect((await store.read(0)).encoded, previous);

      await store.write(0, _save(29, 47));
      files.copies[key] = '{"schema":1,"run":';
      final reopened = await store.read(0);
      expect(reopened.recovered, isTrue);
      expect(reopened.encoded, previous);
      expect(reopened.save!.run.obser, 21);
      expect(preferences.getString(key), previous);
    },
  );
}
