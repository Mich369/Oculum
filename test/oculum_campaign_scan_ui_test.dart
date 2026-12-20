import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_auth_service.dart';
import 'package:oculum/services/oculum_campaign_scan.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_theme_effects_portrait_test.dart' show mountSheet;

// Windows may briefly retain a directory handle after the scan or a
// background preferences write. Retry only transient sharing/locking errors.
// Do this in the real tear-down zone, after the widget has been disposed.
Future<void> _deleteScanFixture(Directory folder) async {
  final elapsed = Stopwatch()..start();
  var waitMs = 25;
  for (;;) {
    try {
      await folder.delete(recursive: true);
      return;
    } on FileSystemException catch (error) {
      final code = error.osError?.errorCode;
      if (!Platform.isWindows ||
          !const {32, 33, 145}.contains(code) ||
          elapsed.elapsed >= const Duration(seconds: 9)) {
        rethrow;
      }
      if (!await folder.exists()) return;
      await Future<void>.delayed(Duration(milliseconds: waitMs));
      if (waitMs < 400) waitMs *= 2;
    }
  }
}

void _stubArtwork(WidgetTester tester) {
  // This fixture only checks interaction. The artwork lives in the asset bundle.
  final png = img.encodePng(img.Image(width: 2, height: 2));
  tester.binding.defaultBinaryMessenger.setMockMessageHandler(
    'flutter/assets',
    (message) async {
      final key = utf8.decode(
        message!.buffer.asUint8List(
          message.offsetInBytes,
          message.lengthInBytes,
        ),
      );
      if (key == "AssetManifest.bin") {
        return const StandardMessageCodec().encodeMessage(<String, dynamic>{});
      }
      if (key.endsWith('.png')) return ByteData.sublistView(png);
      return null;
    },
  );
}

Future<void> _waitFor(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 260 && !ready(); i++) {
    await tester.runAsync(
      () async => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 25));
  }
}

// A reboot shares the storage path with the next boot. Removing the
// widget cancels timers, but it does not join any I/O already in flight.
Future<void> _closeScanBoot(WidgetTester tester, dynamic state) async {
  await closeFixture(tester, OculumPerformanceProbe(state));
  final maintenance = state.postLoadMaintenance as Future<void>?;
  final queue = state.saveRequestQueue as OculumSaveRequestQueue;
  var finished = maintenance == null;
  maintenance?.then((_) {
    finished = true;
  });
  await tester.pump();
  await _waitFor(tester, () => finished && !queue.isRunning);
  expect(finished, isTrue, reason: 'post-load storage work must finish');
  expect(queue.isRunning, isFalse, reason: 'complete all fixture writes');
}

void main() {
  for (final size in [const Size(320, 680), const Size(1440, 1000)]) {
    testWidgets('Aggiornamento silenzioso o invito mirato a ${size.width}', (
      tester,
    ) async {
      _stubArtwork(tester);
      final state = await mountSheet(tester, size);
      await _waitFor(tester, () => state.campagneOculum.isNotEmpty as bool);
      final p = OculumPerformanceProbe(state);
      var reads = 0;
      final rows = <Map<String, dynamic>>[
        for (final row in state.campagneOculum)
          {
            'id': row['id'],
            'name': 'Senza nome',
            'schedePersonaggio': [
              {'nome': 'Eco'},
            ],
          },
      ];
      final sources = <OculumBackupSource>[
        (
          name: 'confermata',
          read: () async {
            reads++;
            return jsonEncode({'campaigns': rows});
          },
        ),
      ];
      final total = state.campagneOculum.length;
      final active = state.activeCampaignId;
      final notice = find.byKey(const ValueKey('campaign-update-notice'));
      Future<void> check(String version) async {
        await tester.runAsync(() => p.checkCampaignUpdate(version, sources));
        await tester.pump();
      }

      await check('sintetica-01');
      expect(notice, findsNothing);
      expect(reads, 1);
      rows.add({
        'id': 'manca',
        'name': 'Non divulgare',
        'schedePersonaggio': [
          {'nome': 'Nome privato'},
        ],
      });
      await check('sintetica-01');
      expect(notice, findsNothing);
      expect(reads, 1);
      await check('sintetica-10');
      expect(reads, 2);
      expect(notice, findsOneWidget);
      expect(find.textContaining('Non divulgare'), findsNothing);
      expect(find.textContaining('Nome privato'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.tap(
        find.descendant(of: notice, matching: find.byIcon(Icons.close)),
      );
      await tester.pump();
      expect(notice, findsNothing);
      expect(state.campagneOculum, hasLength(total));
      expect(state.activeCampaignId, active);
      expect(tester.takeException(), isNull);
      await closeFixture(tester, p);
    });
  }
  for (final scenario in ['account', 'account-return', 'double', 'local']) {
    testWidgets('Conferma da dispositivo · $scenario', (tester) async {
      _stubArtwork(tester);
      final state = await mountSheet(tester, const Size(1440, 1000));
      await _waitFor(tester, () => state.campagneOculum.isNotEmpty as bool);
      expect(state.campagneOculum, isNotEmpty);
      final auth = OculumAuthService.instance.stateNotifier;
      final original = auth.value;
      addTearDown(() => auth.value = original);
      final prefs = OculumScanPreferences(
        await SharedPreferences.getInstance(),
      );
      final folder = Directory.systemTemp.createTempSync(
        'oculum-scan-confirm-',
      );
      addTearDown(() => _deleteScanFixture(folder));
      final active = state.activeCampaignId;
      final count = state.campagneOculum.length;
      final row = {
        'name': 'Cripta sintetica',
        'id': 'qa:room',
        'schedePersonaggio': [
          {'nome': 'Ari', 'sheetTag': 'PG-A', 'currentHp': 4},
        ],
        'localMapTokens': [
          {'sheetTag': 'PG-A', 'id': 'tok-A'},
        ],
      };
      final raw = jsonEncode({
        'campaigns': [row],
      });
      final file = File('${folder.path}/oculum_backup_scan.json')
        ..writeAsStringSync(raw);
      await prefs.setFolder(folder.resolveSymbolicLinksSync());
      state.updateOculumHomeUi(() {
        state.paginaCorrente = 11;
        state.settingsCategory = 'data';
      });
      Future<void> settle() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
      }

      await settle();
      final search = find.byKey(const ValueKey('campaign-search'));
      await tester.ensureVisible(search);
      await tester.pump();
      await tester.tap(search);
      await settle();
      final entry = find.byKey(const ValueKey('campaign-found-qa:room'));
      await _waitFor(tester, () => entry.evaluate().isNotEmpty);
      expect(entry, findsOneWidget);
      await tester.ensureVisible(entry);
      await tester.pump();
      await tester.tap(entry);
      await settle();
      final confirm = find.byKey(const ValueKey('confirm-campaign-copy'));
      expect(confirm, findsOneWidget);
      if (scenario.startsWith('account')) {
        auth.value = const OculumAuthState(
          isAuthenticated: false,
          isGuest: true,
          isLoading: false,
          userId: 'secondo-account-sintetico',
          provider: 'guest',
        );
        // A quick return to the same account cannot revive a previous choice.
        if (scenario == 'account-return') auth.value = original;
        await settle();
      }
      if (scenario == 'local') {
        state.updateOculumHomeUi(() {
          state.campagneOculum.add({
            ...row,
            'name': 'Più recente',
            'masterSessionNotes': 'Da conservare',
          });
        });
      }
      await tester.runAsync(() async {
        if (scenario == 'double') {
          // Simulate two activations of the same callback before the next frame.
          final add = tester.widget<FilledButton>(confirm).onPressed!;
          add();
          add();
        } else if (confirm.evaluate().isNotEmpty) {
          await tester.tap(confirm);
        }
        await Future<void>.delayed(const Duration(milliseconds: 900));
      });
      await settle();
      await _waitFor(
        tester,
        () =>
            entry.evaluate().isEmpty &&
            state.salvataggioInCorso == false &&
            (scenario != 'double' ||
                find.textContaining('Campagna salvata.').evaluate().isNotEmpty),
      );
      final imported = (state.campagneOculum as List).whereType<Map>().where(
        (e) => e['id'] == 'qa:room',
      );
      expect(state.activeCampaignId, active);
      expect(file.readAsStringSync(), raw);
      if (scenario.startsWith('account')) {
        expect(imported, isEmpty);
        expect(state.campagneOculum, hasLength(count));
        expect(entry, findsNothing);
        expect(confirm, findsNothing);
      } else {
        expect(imported, hasLength(1));
        expect(state.campagneOculum, hasLength(count + 1));
        if (scenario == 'local') {
          expect(imported.single['masterSessionNotes'], 'Da conservare');
        } else {
          expect(imported.single['localMapTokens'], row['localMapTokens']);
          expect(find.text('Campagne sul dispositivo'), findsOneWidget);
          expect(
            find.text('Campagna salvata. Puoi aprirla da Campagne.'),
            findsOneWidget,
          );
        }
      }
      expect(tester.takeException(), isNull);
      await closeFixture(tester, OculumPerformanceProbe(state));
    });
  }

  testWidgets(
    'Primo avvio sul telefono, rifiuto, riapertura e aggiornamento solo se autorizzato',
    (tester) async {
      _stubArtwork(tester);
      SharedPreferences.setMockInitialValues({});
      final prefs = OculumScanPreferences(
        await SharedPreferences.getInstance(),
      );
      final temp = Directory.systemTemp.createTempSync('oculum-first-launch-');
      addTearDown(() => _deleteScanFixture(temp));
      for (final channel in [
        'plugins.flutter.io/path_provider',
        'dev.fluttercommunity.plus/connectivity',
        'dev.fluttercommunity.plus/connectivity_status',
      ]) {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          MethodChannel(channel),
          (_) async => channel.contains('path_provider')
              ? temp.absolute.path
              : channel.endsWith('connectivity')
              ? ['none']
              : null,
        );
      }
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Future<dynamic> boot() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: oculumBaseTheme,
            builder: (_, child) => OculumThemeScope(child: child!),
            home: const OculumHomePage(),
          ),
        );
        final dynamic state = tester.state(find.byType(OculumHomePage));
        await _waitFor(tester, () => state.datiCaricati as bool);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        return state;
      }

      final offer = find.byKey(const ValueKey('campaign-search-offer'));
      final first = await boot();
      await _waitFor(tester, () => offer.evaluate().isNotEmpty);
      expect(offer, findsOneWidget);
      expect(prefs.autoRefresh, isFalse);
      await tester.tap(find.byTooltip('Non ora'));
      await tester.pump();
      expect(offer, findsNothing);
      await _closeScanBoot(tester, first);

      final folder = Directory('${temp.path}/consenso')..createSync();
      File('${folder.path}/oculum_backup_A.json').writeAsStringSync(
        jsonEncode({
          'campaigns': [
            {
              'id': 'prova-1',
              'name': 'Avventura',
              'schedePersonaggio': [
                {'nome': 'Giada'},
              ],
            },
          ],
        }),
      );
      await prefs.setFolder(folder.resolveSymbolicLinksSync());
      await prefs.setRefresh(true);
      tester.view.physicalSize = const Size(1440, 1000);
      final second = await boot();
      expect(offer, findsNothing);
      if (find.text('Skippa').evaluate().isNotEmpty) {
        await tester.tap(find.text('Skippa'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      }
      second.updateOculumHomeUi(() {
        second.paginaCorrente = 11;
        second.settingsCategory = 'data';
      });
      final label = find.text('Cerca campagne · 1');
      await _waitFor(tester, () => label.evaluate().isNotEmpty);
      expect(label, findsOneWidget);
      expect(second.campagneOculum.where((c) => c['id'] == 'prova-1'), isEmpty);
      await tester.ensureVisible(label);
      await tester.pump();
      await tester.tap(label);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final toggle = find.byKey(const ValueKey('campaign-scan-refresh'));
      await tester.tap(toggle);
      await tester.pump();
      expect(prefs.autoRefresh, isFalse);
      await _closeScanBoot(tester, second);

      final third = await boot();
      expect(offer, findsNothing);
      if (find.text('Skippa').evaluate().isNotEmpty) {
        await tester.tap(find.text('Skippa'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      }
      third.updateOculumHomeUi(() {
        third.paginaCorrente = 11;
        third.settingsCategory = 'data';
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(label, findsNothing);
      final search = find.byKey(const ValueKey('campaign-search'));
      await tester.ensureVisible(search);
      await tester.pump();
      await tester.tap(search);
      await tester.pump();
      final entry = find.byKey(const ValueKey('campaign-found-prova-1'));
      await _waitFor(tester, () => entry.evaluate().isNotEmpty);
      expect(entry, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const ValueKey('campaign-refresh-now')));
      await tester.pump();
      await _waitFor(
        tester,
        () => tester.widget<SwitchListTile>(toggle).onChanged != null,
      );
      expect(entry, findsOneWidget);
      expect(prefs.autoRefresh, isFalse);
      expect(third.campagneOculum.where((c) => c['id'] == 'prova-1'), isEmpty);
      await _closeScanBoot(tester, third);
    },
  );

  testWidgets(
    'Dalle impostazioni, esamina e aggiunge senza cambiare la campagna corrente',
    (tester) async {
      _stubArtwork(tester);
      final state = await mountSheet(tester, const Size(1440, 1000));
      await _waitFor(tester, () => state.campagneOculum.isNotEmpty as bool);
      expect(state.campagneOculum, isNotEmpty);
      final p = OculumPerformanceProbe(state);
      final prefs = OculumScanPreferences(
        await SharedPreferences.getInstance(),
      );
      final temp = Directory.systemTemp.createTempSync('oculum-ui-');
      addTearDown(() => _deleteScanFixture(temp));
      final id = state.activeCampaignId;
      final count = state.campagneOculum.length;
      final save = jsonEncode({
        'activeCampaignId': 'room-x',
        'occhiCaduti': [
          {'id': 'eye-x', 'currentHp': 4, 'activeOnly': true},
          {'id': 'eye-y', 'currentHp': 9},
        ],
        'partyChestCampaigns': {
          'room-x': {
            'revision': 4,
            'items': [
              {'id': 'goccia'},
            ],
          },
          'altra': {'revision': 9},
        },
        'campaigns': [
          {
            'name': 'Sala delle prove',
            'id': 'room-x',
            'occhiCaduti': [
              {
                'id': 'eye-x',
                'currentHp': 16,
                'rarity': 'raro',
                'campaignOnly': true,
              },
            ],
            'campaignDirectoryOwnerId': 'estraneo',
            'masterInitiativePublished': true,
            'masterInitiativeGroups': [
              {'published': true},
            ],
            'schedePersonaggio': [
              {
                'nome': 'Ari',
                'currentHp': 4,
                'diarioPagine': ['Nota'],
              },
            ],
          },
        ],
      });
      final file = File('${temp.path}/oculum_backup_A.json')
        ..writeAsStringSync(save);
      await prefs.setFolder(temp.resolveSymbolicLinksSync());
      state.updateOculumHomeUi(() {
        state.paginaCorrente = 11;
        state.settingsCategory = 'data';
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final search = find.byKey(const ValueKey('campaign-search'));
      expect(search, findsOneWidget);
      await tester.ensureVisible(search);
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(search);
        await Future<void>.delayed(const Duration(milliseconds: 350));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await _waitFor(
        tester,
        () => find
            .byKey(const ValueKey('campaign-found-room-x'))
            .evaluate()
            .isNotEmpty,
      );
      final toggle = find.byKey(const ValueKey('campaign-scan-refresh'));
      expect(toggle, findsOneWidget);
      await tester.tap(toggle);
      await tester.pump();
      expect(prefs.autoRefresh, isTrue);
      final entry = find.byKey(const ValueKey('campaign-found-room-x'));
      expect(entry, findsOneWidget);
      expect(state.campagneOculum.length, count);
      await tester.ensureVisible(entry);
      await tester.pump();
      await tester.tap(entry);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(state.campagneOculum.length, count);
      final confirm = find.byKey(const ValueKey('confirm-campaign-copy'));
      expect(confirm, findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(confirm);
        await Future<void>.delayed(const Duration(milliseconds: 800));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await _waitFor(
        tester,
        () =>
            entry.evaluate().isEmpty &&
            find.textContaining('Campagna salvata.').evaluate().isNotEmpty &&
            (state.ultimoRawSalvataggioConfermato as String?)?.contains(
                  'room-x',
                ) ==
                true,
      );
      final saved = jsonDecode(state.ultimoRawSalvataggioConfermato as String);
      expect(saved['activeCampaignId'], id);
      expect(saved['campaigns'].last['id'], 'room-x');
      expect(
        saved['campaigns'].last['schedePersonaggio'].first['diarioPagine'],
        ['Nota'],
      );
      expect(state.activeCampaignId, id);
      expect(state.campagneOculum.length, count + 1);
      final imported = state.campagneOculum.last;
      expect(imported['id'], 'room-x');
      expect(saved['campaigns'].last['occhiCaduti'], [
        {
          'id': 'eye-x',
          'currentHp': 4,
          'activeOnly': true,
          'rarity': 'raro',
          'campaignOnly': true,
        },
        {'id': 'eye-y', 'currentHp': 9},
      ]);
      expect(saved['campaigns'].last['partyChestCampaigns'], {
        'room-x': {
          'revision': 4,
          'items': [
            {'id': 'goccia'},
          ],
        },
      });
      expect(imported['campaignDirectoryOwnerId'], isNull);
      expect(imported['masterInitiativePublished'], isFalse);
      expect(imported['masterInitiativeGroups'].first['published'], isFalse);
      expect(imported['schedePersonaggio'].first['currentHp'], 4);
      expect(imported['schedePersonaggio'].first['diarioPagine'], ['Nota']);
      expect(file.readAsStringSync(), save);
      expect(entry, findsNothing);
      await closeFixture(tester, p);
    },
  );
}
