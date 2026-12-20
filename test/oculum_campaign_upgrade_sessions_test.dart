import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_auth_service.dart';
import 'package:oculum/services/oculum_campaign_scan.dart';
import 'package:oculum/services/oculum_campaign_upgrade.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'oculum_theme_effects_portrait_test.dart' show mountSheet;
import 'oculum_october27_resources_test.dart' show closeFixture;

Map<String, dynamic> _row(String id) => {
  'id': id,
  'name': 'Sala di prova',
  'schedePersonaggio': [
    {'nome': 'Foglio sintetico', 'sheetTag': 'QA'},
  ],
};

String _raw(String id) => jsonEncode({
  'campaigns': [_row(id)],
});

final _notice = find.byKey(const ValueKey('campaign-update-notice'));
final _review = find.byKey(const ValueKey('campaign-update-review'));
final _auth = OculumAuthService.instance.stateNotifier;

void _switchBack() {
  final before = _auth.value;
  _auth.value = const OculumAuthState(
    isAuthenticated: false,
    isGuest: true,
    isLoading: false,
    userId: 'altro-utente-sintetico',
    provider: 'guest',
  );
  _auth.value = before;
}

Future<void> _waitFor(WidgetTester tester, bool Function() ready) async {
  for (var n = 0; n < 220 && !ready(); n++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump(const Duration(milliseconds: 25));
  }
}

Future<dynamic> _mount(WidgetTester tester) async {
  final blank = img.encodePng(img.Image(width: 2, height: 2, numChannels: 4));
  tester.binding.defaultBinaryMessenger.setMockMessageHandler(
    'flutter/assets',
    (message) async {
      final key = utf8.decode(
        message!.buffer.asUint8List(
          message.offsetInBytes,
          message.lengthInBytes,
        ),
      );
      if (key == 'AssetManifest.bin') {
        return const StandardMessageCodec().encodeMessage(<String, dynamic>{});
      }
      if (key.endsWith('.png')) return ByteData.sublistView(blank);
      return null;
    },
  );
  final state = await mountSheet(tester, const Size(1440, 1000));
  final p = OculumPerformanceProbe(state);
  p.cancelPendingSave();
  await _waitFor(tester, () => state.campagneOculum.isNotEmpty as bool);
  expect(state.campagneOculum, isNotEmpty);
  p.cancelPendingSave();
  return state;
}

Future<void> _check(
  WidgetTester tester,
  OculumPerformanceProbe p,
  String version, {
  List<String> missing = const ['assente'],
}) async {
  await tester.runAsync(
    () => p.checkCampaignUpdate(version, [
      for (final id in missing) (name: 'fonte', read: () async => _raw(id)),
    ]),
  );
  await tester.pump();
}

// SharedPreferences updates its cache before the platform write resolves.
class _InterruptedPreferences extends Fake implements SharedPreferences {
  final cache = <String, String>{};
  bool fail = false;

  @override
  Object? get(String key) => cache[key];

  @override
  Future<bool> setString(String key, String value) async {
    cache[key] = value;
    return !fail;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Una verifica annullata durante la scrittura non timbra la build',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final ledger = OculumCampaignUpgrade(prefs, 'utente-sintetico');
      await ledger.recordConfirmed([_row('da-tenere')]);
      var active = true;
      final checking = ledger.check(
        build: 'interrotta',
        current: () => [_row('da-tenere')],
        sources: [],
        active: () => active,
      );
      active = false;
      final save = ledger.recordConfirmed(
        [_row('seconda')],
        intentionallyDeleted: ['da-tenere'],
      );
      expect((await checking).cancelled, isTrue);
      expect(await save, isTrue);
      expect(ledger.due('interrotta'), isTrue);
      expect(ledger.hadCampaigns, isTrue);
      final retry = await ledger.check(
        build: 'ripresa',
        current: () => [_row('seconda')],
        sources: [(name: 'precedente', read: () async => _raw('da-tenere'))],
        active: () => true,
      );
      expect(retry.missing, 0);
    },
  );
  test(
    'Un recupero salvato poi rimosso non riaccende lo stesso avviso',
    () async {
      SharedPreferences.setMockInitialValues({});
      final ledger = OculumCampaignUpgrade(
        await SharedPreferences.getInstance(),
        'utente-sintetico',
      );
      await ledger.recordConfirmed([_row('da-recuperare')]);
      final result = await ledger.check(
        build: 'ripristino',
        current: () => [],
        sources: [],
        active: () => true,
      );
      expect(result.missing, 1);
      expect(ledger.remaining([]), 1);
      final recovered = [_row('da-recuperare')];
      expect(ledger.remaining(recovered), 0);
      // A speculative import can be rolled back before a successful write.
      expect(ledger.remaining([]), 1);
      expect(await ledger.recordConfirmed(recovered), isTrue);
      expect(
        await ledger.recordConfirmed(
          [],
          intentionallyDeleted: ['da-recuperare'],
        ),
        isTrue,
      );
      expect(ledger.remaining([]), 0);
    },
  );
  test(
    'Un errore di scrittura consente di riprovare e conserva gli avvisi',
    () async {
      final prefs = _InterruptedPreferences()..fail = true;
      final ledger = OculumCampaignUpgrade(prefs, 'utente-sintetico');
      final failed = await ledger.check(
        build: 'da-riprovare',
        current: () => [],
        sources: [],
        active: () => true,
      );
      expect(failed.unreadable, 1);
      expect(ledger.due('da-riprovare'), isTrue);
      prefs.fail = false;
      final retry = await ledger.check(
        build: 'da-riprovare',
        current: () => [],
        sources: [(name: 'prova', read: () async => _raw('attesa'))],
        active: () => true,
      );
      expect(retry.missing, 1);
      expect(ledger.due('da-riprovare'), isFalse);
      prefs.fail = true;
      expect(await ledger.recordConfirmed([_row('attesa')]), isFalse);
      expect(ledger.remaining([]), 1);
    },
  );
  testWidgets('Un primo avvio senza scrittura non registra ID provvisori', (
    tester,
  ) async {
    final state = await _mount(tester);
    final p = OculumPerformanceProbe(state);
    final prefs = await SharedPreferences.getInstance();
    final ledger = OculumCampaignUpgrade(prefs, _auth.value.userId);
    expect(state.ultimoRawSalvataggioConfermato, isNull);
    await _check(tester, p, 'iniziale', missing: []);
    expect(ledger.due('iniziale'), isFalse);
    expect(ledger.hadCampaigns, isFalse);
    expect(_notice, findsNothing);
    var done = false;
    await tester.runAsync(() async {
      unawaited(p.save().whenComplete(() => done = true));
    });
    await _waitFor(tester, () => done);
    expect(done, isTrue);
    expect(state.ultimoRawSalvataggioConfermato, isNotNull);
    expect(ledger.hadCampaigns, isTrue);
    await closeFixture(tester, p);
  });

  testWidgets(
    'Un cambio account e ritorno durante la lettura revoca il risultato',
    (tester) async {
      final state = await _mount(tester);
      final p = OculumPerformanceProbe(state);
      final ledger = OculumCampaignUpgrade(
        await SharedPreferences.getInstance(),
        _auth.value.userId,
      );
      await tester.runAsync(() async {
        final reading = Completer<void>();
        final source = Completer<String?>();
        final check = p.checkCampaignUpdate('lenta', [
          (
            name: 'ritardata',
            read: () {
              reading.complete();
              return source.future;
            },
          ),
        ]);
        await reading.future;
        _switchBack();
        source.complete(_raw('assente'));
        await check;
      });
      await tester.pump();
      expect(ledger.due('lenta'), isTrue);
      expect(_notice, findsNothing);
      await _check(tester, p, 'lenta');
      expect(_notice, findsOneWidget);
      await closeFixture(tester, p);
    },
  );

  testWidgets('Un timer non ripropone al rientro un vecchio avviso', (
    tester,
  ) async {
    final state = await _mount(tester);
    final p = OculumPerformanceProbe(state);
    await _check(tester, p, 'prima');
    expect(_notice, findsOneWidget);
    Timer(const Duration(milliseconds: 20), _switchBack);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pump();
    expect(_notice, findsNothing);
    await _check(tester, p, 'prima');
    expect(_notice, findsNothing);
    await _check(tester, p, 'seconda');
    expect(_notice, findsOneWidget);
    await closeFixture(tester, p);
  });

  testWidgets(
    'Più tardi vale per questa build, una versione diversa ricontrolla',
    (tester) async {
      final state = await _mount(tester);
      final p = OculumPerformanceProbe(state);
      await _check(tester, p, 'uno');
      expect(_notice, findsOneWidget);
      await tester.tap(
        find.descendant(of: _notice, matching: find.byIcon(Icons.close)),
      );
      await tester.pump();
      await _check(tester, p, 'uno');
      expect(_notice, findsNothing);
      await _check(tester, p, 'due');
      expect(_notice, findsOneWidget);
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Se una campagna arriva dopo la verifica il conteggio si riduce fino a sparire',
    (tester) async {
      final state = await _mount(tester);
      final p = OculumPerformanceProbe(state);
      await _check(tester, p, 'prova', missing: ['prima', 'seconda']);
      expect(find.textContaining('2 campagne'), findsOneWidget);
      state.updateOculumHomeUi(() => state.campagneOculum.add(_row('prima')));
      await tester.pump();
      expect(find.textContaining('mancare una campagna'), findsOneWidget);
      state.updateOculumHomeUi(() => state.campagneOculum.add(_row('seconda')));
      await tester.pump();
      expect(_notice, findsNothing);
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Una sostituzione del salvataggio chiude ricerca e conferma precedenti',
    (tester) async {
      final state = await _mount(tester);
      final p = OculumPerformanceProbe(state);
      final prefs = OculumScanPreferences(
        await SharedPreferences.getInstance(),
      );
      final temp = Directory.systemTemp.createTempSync('oculum-qa-upgrade-');
      addTearDown(() => temp.deleteSync(recursive: true));
      final file = File('${temp.path}/oculum_backup_sintetico.json')
        ..writeAsStringSync(_raw('assente'));
      await prefs.setFolder(temp.resolveSymbolicLinksSync());
      await _check(tester, p, 'prima');
      await tester.tap(_review);
      await tester.pump();
      final entry = find.byKey(const ValueKey('campaign-found-assente'));
      await _waitFor(tester, () => entry.evaluate().isNotEmpty);
      expect(entry, findsOneWidget);
      await tester.ensureVisible(entry);
      await tester.pump(const Duration(milliseconds: 550));
      await tester.tap(entry);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final confirm = find.byKey(const ValueKey('confirm-campaign-copy'));
      expect(confirm, findsOneWidget);
      final current = p.campaignSnapshot();
      state.updateOculumHomeUi(
        () => p.loadCampaign(current, replaceStore: true),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(confirm, findsNothing);
      expect(find.text('Campagne sul dispositivo'), findsNothing);
      expect(_notice, findsNothing);
      expect(
        state.campagneOculum.where((row) => row['id'] == 'assente'),
        isEmpty,
      );
      expect(file.readAsStringSync(), _raw('assente'));
      expect(tester.takeException(), isNull);
      await closeFixture(tester, p);
    },
  );
}
