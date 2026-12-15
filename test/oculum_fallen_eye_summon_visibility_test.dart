import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:oculum/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Map follows a unique Fight team without editing the saved token', () {
    final token = <String, dynamic>{'sheetTag': 'PG', 'side': 'ally'};
    Color color(List<Map> participants) =>
        oculumMapTeamColor(token, participants, fallback: Colors.black);
    final enemy = {'sheetTag': 'PG', 'side': 'enemy'};
    final neutral = {'sheetTag': 'PG', 'fightTeamId': 'neutral'};
    expect(color([enemy]), Colors.redAccent);
    expect(color([neutral]), Colors.blueGrey.shade200);
    expect(color([enemy, neutral]), Colors.greenAccent);
    expect(
      color([
        {'sheetTag': 'PG', 'fightTeamColorArgb': 0xff228855},
      ]),
      const Color(0xff228855),
    );
    expect(color([]), Colors.greenAccent);
  });
  test('Fallen Eye avoids occupied positions, closed walls and map edges', () {
    final scene = OculumVttScene.empty();
    final owner = <String, dynamic>{'x': .5, 'y': .5};
    final other = <String, dynamic>{'x': .39, 'y': .5};
    scene.walls.add({
      'a': {'x': .55, 'y': 0},
      'b': {'x': .55, 'y': 1},
    });
    final next = oculumFallenEyeMapPosition(scene, owner, {}, [owner, other])!;
    expect(next.dx, closeTo(.5, .001));
    expect(next.dy, greaterThan(.5));
    owner['x'] = .95;
    expect(
      oculumFallenEyeMapPosition(scene, owner, {}, [owner])!.dx,
      lessThan(.95),
    );
  });
  testWidgets(
    'summoned Eyes stay in the sheet list, repair missing records and remove owner bonuses',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final regular = await rootBundle.load('assets/fonts/Poppins-Regular.ttf');
      for (final family in [
        'Poppins',
        'Roboto',
        'serif',
        'Segoe UI',
        'Garamond',
        'Georgia',
      ]) {
        await (FontLoader(family)..addFont(Future.value(regular))).load();
      }
      final icons = File(
        'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
      );
      if (icons.existsSync()) {
        await (FontLoader('MaterialIcons')..addFont(
              Future.value(ByteData.sublistView(icons.readAsBytesSync())),
            ))
            .load();
      }
      final directory = Directory.systemTemp.createTempSync('oculum-afona-');
      addTearDown(() async {
        await oculumRetrySaveFileLock(() async {
          if (await directory.exists()) await directory.delete(recursive: true);
        });
      });
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => directory.absolute.path,
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (_) async => ['none'],
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
        (_) async => null,
      );
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final homeKey = GlobalKey();
      await tester.pumpWidget(MaterialApp(home: OculumHomePage(key: homeKey)));
      await tester.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      await tester.pump(const Duration(seconds: 1));
      final dynamic state = homeKey.currentState!;
      final probe = OculumPerformanceProbe(homeKey.currentState!);
      Future<void> runWithFrames(Future<void> Function() operation) async {
        var complete = false;
        Object? failure;
        StackTrace? failureStack;
        await tester.runAsync(() async {
          unawaited(
            operation()
                .then((_) {
                  complete = true;
                })
                .catchError((Object error, StackTrace stack) {
                  failure = error;
                  failureStack = stack;
                  complete = true;
                }),
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
        final watch = Stopwatch()..start();
        while (!complete && watch.elapsed < const Duration(seconds: 120)) {
          await tester.pump(const Duration(milliseconds: 100));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
        }
        if (failure != null) Error.throwWithStackTrace(failure!, failureStack!);
        expect(
          complete,
          isTrue,
          reason: 'Reload did not finish while frames and IO were pumped',
        );
      }

      state.saveBlobDirectoryFuture = Future<Directory>.value(directory);
      await runWithFrames(() async {
        while (state.datiCaricati != true) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      state.salvataggioBloccatoPerErrore = false;
      probe.load({
        'nome': 'Owner',
        'sheetTag': 'owner-restore-test',
        'resilienza': '3',
        'volonta': '4',
        'materia': '2',
        'oculum': '0',
        'currentResilienza': '3',
        'currentVolonta': '4',
        'currentMateria': '2',
        'currentOculum': '0',
        'currentHp': '30',
        'livello': '0',
        'grado': '0',
      });
      probe.saveSheet();
      final ownerTag = probe.ownerTag();
      const blankTag = '001-EYE1';
      state.schedePersonaggio.add(<String, dynamic>{
        'id': blankTag,
        'sheetTag': blankTag,
        'nome': '???',
        'tipoScheda': 'Personaggio',
      });
      state.sheetSidebarFolders.addAll([
        {'id': 'owner-folder', 'name': 'Proprietario', 'parent': ''},
        {'id': 'blank-folder', 'name': 'Schede libere', 'parent': ''},
      ]);
      state.sheetSidebarPlacements[ownerTag] = {
        'folder': 'owner-folder',
        'order': 2,
      };
      state.sheetSidebarPlacements[blankTag] = {
        'folder': 'blank-folder',
        'order': 4,
      };
      final before = probe.snapshot();
      final eye = <String, dynamic>{
        'id': 'eye-persistence',
        'ownerSheetId': ownerTag,
        'name': 'Riccio ereditato',
        'rarity': 'raro',
        'originalRarity': 'raro',
        'sourceMonsterId': 'riccio_aculeo',
        'active': false,
        'bond': 0,
        'sheetData': <String, dynamic>{
          'nome': 'Riccio ereditato',
          'livello': '3',
          'grado': '1',
          'resilienza': '24',
          'volonta': '3',
          'materia': '3',
          'oculum': '3',
          'currentHp': '45',
          'currentResilienza': '24',
          'currentVolonta': '3',
          'currentMateria': '3',
          'currentOculum': '3',
        },
      };
      state.occhiCaduti.add(eye);
      state.localMapTokens.add(<String, dynamic>{
        'id': 'map-owner',
        'sheetTag': ownerTag,
        'side': 'ally',
        'x': .3,
        'y': .5,
        'fightTeamColorArgb': 0xff2255aa,
      });
      await runWithFrames(() => probe.activateFallenEye(eye));
      await tester.pump();
      expect(eye['active'], isTrue);
      expect(eye['summonedSheetTag'], blankTag);
      final List mapTokens = state.localMapTokens;
      final summoned = mapTokens.singleWhere((t) => t['sheetTag'] == blankTag);
      expect(summoned['shape'], 'hex');
      expect(summoned['side'], 'ally');
      expect(summoned['fightTeamColorArgb'], 0xff2255aa);
      expect(summoned['x'], inExclusiveRange(.3, .5));
      expect(summoned['y'], .5);
      expect(probe.sheetTagsInFolder('owner-folder'), [ownerTag, blankTag]);
      final List sheets = state.schedePersonaggio;
      expect(
        sheets.where((s) => s['occhioCadutoId'] == eye['id']),
        hasLength(1),
      );
      final bonuses = Map<String, dynamic>.from(
        eye['summonStatBonuses'] as Map,
      );
      final after = probe.snapshot();
      for (final stat in ['resilienza', 'volonta', 'materia', 'oculum']) {
        expect(
          readIntValue(after[stat]),
          readIntValue(before[stat]) + readIntValue(bonuses[stat]),
        );
      }
      expect(
        probe.grantThreshold(),
        isFalse,
        reason: 'Temporary summon stats cannot unlock a base-stat reward',
      );
      final sheet = Map<String, dynamic>.from(
        sheets.singleWhere((s) => s['occhioCadutoId'] == eye['id']) as Map,
      );
      expect(sheet['arti'], isNotEmpty);
      expect(
        sheet['resilienza'],
        '12',
      ); // The owner's summon bonus is separate.
      expect((eye['uncappedBaseStats'] as Map)['resilienza'], 24);
      probe.increaseBaseStat('resilienza', 8);
      probe.saveSheet();
      expect(
        sheets.singleWhere(
          (s) => s['occhioCadutoId'] == eye['id'],
        )['resilienza'],
        '20',
      );
      final originalBond = eye['bond'];
      sheets.removeWhere((s) => s['occhioCadutoId'] == eye['id']);
      await runWithFrames(() => probe.activateFallenEye(eye));
      expect(
        sheets.where((s) => s['occhioCadutoId'] == eye['id']),
        hasLength(1),
      );
      expect(eye['bond'], originalBond);
      expect(probe.sheetTagsInFolder('owner-folder'), [ownerTag, blankTag]);
      expect(
        probe.snapshot()['volonta'],
        after['volonta'],
        reason: 'Recovery cannot grant the bonus twice',
      );
      expect(
        probe.repairFallenEyeSheets(),
        0,
        reason: 'Repair must be idempotent',
      );
      await runWithFrames(probe.save);
      await runWithFrames(probe.reloadSave);
      // Wait for the deferred archive/backup reads before changing the sheet
      // or tearing down its directory. Pumping fake time alone cannot drain IO.
      await tester.pump();
      await runWithFrames(() async {
        await state.postLoadMaintenance;
      });
      await tester.pump();
      final restoredEye =
          (state.occhiCaduti as List).singleWhere((e) => e['id'] == eye['id'])
              as Map<String, dynamic>;
      expect(
        (state.schedePersonaggio as List).where(
          (s) => s['occhioCadutoId'] == eye['id'],
        ),
        hasLength(1),
      );
      expect(probe.sheetTagsInFolder('owner-folder'), [ownerTag, blankTag]);
      expect((restoredEye['uncappedBaseStats'] as Map)['resilienza'], 24);
      expect((restoredEye['sheetData'] as Map)['resilienza'], '20');
      probe.increaseBaseStat('resilienza', -8);
      probe.saveSheet();
      expect((restoredEye['sheetData'] as Map)['resilienza'], '12');
      await runWithFrames(() => probe.deactivateFallenEye(restoredEye));
      await tester.pump();
      expect(
        (state.localMapTokens as List).any((t) => t['sheetTag'] == blankTag),
        isFalse,
      );
      expect(probe.sheetTagsInFolder('owner-folder'), [ownerTag]);
      expect(probe.sheetTagsInFolder('blank-folder'), [blankTag]);
      final restoredOwner = probe.snapshot();
      for (final stat in ['resilienza', 'volonta', 'materia', 'oculum']) {
        expect(
          readIntValue(restoredOwner[stat]),
          readIntValue(before[stat]),
          reason: '$stat bonus remained after dismiss',
        );
      }
      await runWithFrames(() => probe.activateFallenEye(restoredEye));
      final activeSheets =
          state.schedePersonaggio as List<Map<String, dynamic>>;
      final eyeIndex = activeSheets.indexWhere(
        (s) => s['occhioCadutoId'] == eye['id'],
      );
      expect(eyeIndex, isNonNegative);
      expect(probe.snapshot()['volonta'], after['volonta']);
      final List participants = state.masterInitiativeTokens;
      state.selectedMasterInitiativeGroupId = 'eye-fight';
      state.masterInitiativeGroups.add(<String, dynamic>{
        'id': 'eye-fight',
        'fightTeams': [
          {'id': 'team:owner', 'name': 'Occhi', 'colorArgb': 0xff2255aa},
        ],
      });
      participants.add(<String, dynamic>{
        'sheetTag': ownerTag,
        'id': ownerTag,
        'fightTeamId': 'team:owner',
        'fightTeamColorArgb': 0xff2255aa,
        'side': 'ally',
        'status': 'ready',
      });
      probe.addInitiativeSheetForTest(eyeIndex);
      final eyeToken = participants.singleWhere(
        (token) => token['sheetTag'] == restoredEye['summonedSheetTag'],
      );
      expect(eyeToken['fightTeamId'], 'team:owner');
      expect(eyeToken['fightTeamColorArgb'], 0xff2255aa);
      activeSheets[eyeIndex]
        ..['currentHp'] = '0'
        ..['feriteMorte'] = 3;
      probe.recordFallenEyeDeathAt(eyeIndex);
      expect(oculumFallenEyeIsDead(restoredEye), isTrue);
      expect(restoredEye['summonStatBonuses'], isNull);
      expect(probe.snapshot()['volonta'], before['volonta']);
      expect(probe.snapshot()['resilienza'], before['resilienza']);
      probe.recordFallenEyeDeathAt(eyeIndex);
      expect(probe.snapshot()['volonta'], before['volonta']);
      probe.cancelPendingSave();
      await runWithFrames(probe.save);
      probe.cancelPendingSave();
      expect(state.saveRequestQueue.isRunning, isFalse);
      // The final save is complete. Do not start a second, unawaited write
      // from dispose while the fixture removes its temporary directory.
      state.datiCaricati = false;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 2));
    },
  );
}
