import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/services/oculum_lite_save_files.dart';
import 'package:oculum_rl/services/oculum_lite_save_files_native.dart';
import 'package:oculum_rl/services/oculum_lite_saves.dart';
import 'package:oculum_rl/widgets/oculum_lite_appearance.dart';

class _InterruptedCommit implements OculumLiteSaveFiles {
  const _InterruptedCommit(this.disk, this.primary);
  final OculumLiteNativeSaveFiles disk;
  final String primary;

  @override
  Future<Object?> read(String key) => disk.read(key);

  @override
  Future<void> replace(String key, String value) {
    if (key == primary) {
      throw const FileSystemException('QA interrupted commit');
    }
    return disk.replace(key, value);
  }
}

void main() {
  test('an interrupted fusion commit reopens the same slot with one coherent state', () async {
    final directory = await Directory.systemTemp.createTemp(
      'oculum-p0-fusion-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final disk = OculumLiteNativeSaveFiles(directory);
    final store = OculumLiteSaveStore(null, disk);
    final key = oculumLiteSaveSlotKey(0);
    final run =
        LiteRun(
            seed: 251,
            hero: LiteHero.evasore,
            weapon: LiteWeapon.chakram,
            difficulty: LiteDifficulty.difficile,
          )
          ..restHub = true
          ..stageClear = true
          ..enemies.clear()
          ..obser = 500
          ..ascensionDust = 1
          ..ownedWeapons.add(LiteWeapon.spadaScudo);
    final slot = OculumLiteSaveSlot(
      run: run,
      name: 'Slot Test Tempra',
      appearance: const OculumLiteAppearance(),
      attempt: 1,
      startingWeapon: run.weapon,
      startingBiome: run.biome,
    );
    expect(run.buyRestItem(LiteRestItem.tempra), isTrue);
    final preFusion = slot.encode();
    final balance = run.obser;
    await store.write(0, preFusion);
    await store.write(1, preFusion);
    expect(run.fuseWeapons(LiteWeapon.chakram, LiteWeapon.spadaScudo), isTrue);
    final postFusion = slot.encode();
    final interrupted = OculumLiteSaveStore(
      null,
      _InterruptedCommit(disk, key),
    );
    await expectLater(
      interrupted.write(0, postFusion),
      throwsA(isA<FileSystemException>()),
    );

    final reopened = OculumLiteSaveStore(
      null,
      OculumLiteNativeSaveFiles(directory),
    );
    final restored = (await reopened.read(0)).save!.run;
    expect(restored.fusedWeapon(), isNull);
    expect(restored.obser, balance);
    expect(restored.ascensionDust, run.ascensionDust);
    expect(restored.supply.forgeRank(LiteWeapon.chakram), 1);
    expect((await reopened.read(1)).encoded, preFusion);

    await reopened.write(0, postFusion);
    final durable = (await reopened.read(0)).save!.run;
    expect(durable.fusedWeapon(), LiteWeapon.spadaScudo);
    expect(durable.obser, balance - LiteForgeFusion.fusionPrice);
    expect(durable.supply.forgeRank(LiteWeapon.chakram), 1);
    expect(durable.stage, restored.stage);
    expect(await disk.read('$key.backup'), preFusion);
  });

  test(
    'an interrupted floor change keeps the complete previous encounter',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'oculum-p0-floor-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final disk = OculumLiteNativeSaveFiles(directory);
      final store = OculumLiteSaveStore(null, disk);
      final key = oculumLiteSaveSlotKey(0);
      final run =
          LiteRun(
              seed: 251,
              hero: LiteHero.scostubandito,
              weapon: LiteWeapon.fucileScostubandito,
            )
            ..stageClear = true
            ..obser = 37
            ..ascensionDust = 2
            ..ownedWeapons.add(LiteWeapon.spadaScudo);
      run.position = run.portalPosition;
      final save = OculumLiteSaveSlot(
        run: run,
        name: 'Slot Test portale',
        appearance: oculumLiteDefaultAppearance(run.hero),
        attempt: 1,
        startingWeapon: run.weapon,
        startingBiome: run.biome,
      );
      final before = save.encode();
      await store.write(0, before);
      final next = run.routeBiomes.first;
      expect(run.advance(next), isTrue);
      expect(run.stage, 1);
      final after = save.encode();

      final interrupted = OculumLiteSaveStore(
        null,
        _InterruptedCommit(disk, key),
      );
      await expectLater(
        interrupted.write(0, after),
        throwsA(isA<FileSystemException>()),
      );
      final reopened = OculumLiteSaveStore(
        null,
        OculumLiteNativeSaveFiles(directory),
      );
      final prior = (await reopened.read(0)).save!.run;
      expect((await reopened.read(0)).encoded, before);
      expect(prior.stage, 0);
      expect(prior.stageClear, isTrue);
      expect(prior.position, prior.portalPosition);
      expect(prior.advance(next), isTrue);
      expect(prior.toJson(), run.toJson());
      await reopened.write(0, after);
      final committed = (await reopened.read(0)).save!.run;
      expect(committed.stage, 1);
      expect(committed.biome, next);
      expect(committed.stageClear, isFalse);
      expect(committed.obser, isNot(lessThan(37)));
      expect(committed.obser, run.obser);
      expect(committed.ascensionDust, 2);
      expect(committed.ownedWeapons, contains(LiteWeapon.spadaScudo));
      expect(await disk.read('$key.backup'), before);
    },
  );
}
