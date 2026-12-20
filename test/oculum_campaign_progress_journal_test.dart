import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_save_profile.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'oculum_theme_effects_portrait_test.dart' show mountSheet;
import 'oculum_october27_resources_test.dart' show closeFixture;

const _tag = 'JournalOcu:3690TEST';
const _key = 'oculum_save_v9_manual_rgb_opacity_clean';
Map<String, dynamic> _sheet(String name, {String tag = _tag}) => {
  'nome': name,
  'tipoScheda': 'Personaggio',
  'sheetTag': tag,
  'exp': '10',
  'currentOculum': '10',
  'normalCurrentOculum': 10,
  'oculum': '10',
};
Map<String, dynamic> _campaign(String id, {String tag = _tag}) => {
  'id': id,
  'name': 'QA $id',
  'schedePersonaggio': [_sheet(id, tag: tag)],
};
Map<String, dynamic> _store({String a = _tag, String b = _tag}) => {
  'saveRevision': 42,
  'activeCampaignId': 'A',
  'multiScheda': true,
  'schedePersonaggio': [_sheet('A', tag: a)],
  'campaigns': [_campaign('A', tag: a), _campaign('B', tag: b)],
};
Map<String, dynamic> _v1({String tag = _tag, Map<String, dynamic>? patch}) => {
  'version': 1,
  'sheets': {
    tag:
        patch ??
        {
          'experience': {'exp': '13'},
        },
  },
};

Map _b(dynamic s) =>
    ((s.campagneOculum as List).last['schedePersonaggio'] as List).single
        as Map;
Future<void> _fixture(
  WidgetTester t,
  Map<String, dynamic> data,
  Map<String, dynamic> journal,
  Future<void> Function(dynamic s, OculumPerformanceProbe p, File file) check,
) async {
  final s = await mountSheet(t, const Size(1440, 900));
  final p = OculumPerformanceProbe(s);
  await _flush(t, p.initialSheetLoad());
  final dir = Directory(
    'build/local-journal-${DateTime.now().microsecondsSinceEpoch}',
  )..createSync(recursive: true);
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (_) async => dir.absolute.path,
  );
  final file = File(
    '${dir.path}/oculum_progress_journal_v1$oculumProfileFileSuffix.json',
  );
  try {
    await t.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      s.sharedPreferencesFuture = SharedPreferences.getInstance();
      s.saveBlobDirectoryFuture = Future<Directory>.value(dir);
      await p.writeBlob(oculumProfiledStorageKey(_key), jsonEncode(data));
      file.writeAsStringSync(jsonEncode(journal));
      await p.reloadSave();
    });
    expect(s.salvataggioBloccatoPerErrore, isFalse);
    await check(s, p, file);
  } finally {
    s.progressJournalSaveTimer?.cancel();
    await closeFixture(t, p);
  }
}

Future<void> _flush(WidgetTester t, Future<void> task) async {
  var done = false;
  task.whenComplete(() => done = true);
  final elapsed = Stopwatch()..start();
  while (!done) {
    await t.pump(const Duration(milliseconds: 20));
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    if (elapsed.elapsed > const Duration(seconds: 15)) {
      fail('Local fixture did not settle');
    }
  }
}

void main() {
  testWidgets('v1 with an active root mirror updates only its campaign', (
    t,
  ) async {
    await _fixture(t, _store(), _v1(), (s, p, file) async {
      expect(s.schedePersonaggio.single['exp'], '13');
      expect(_b(s)['exp'], '10');
    });
  });
  testWidgets(
    'v1 restores spent resources and the remaining temporary charges',
    (t) async {
      await _fixture(
        t,
        _store(a: 'OtherOcu:3690TEST'),
        _v1(
          patch: {
            'currentOculum': {
              'currentOculum': '7',
              'normalCurrentOculum': 6,
              'temporaryOculum': 1,
              'temporaryOculumRollsRemaining': 2,
            },
            'experience': {
              'skillActivationSpentResources': {
                'art:0:skill:1': {'oculum': 3},
              },
            },
          },
        ),
        (s, p, file) async {
          final b = _b(s);
          expect(b['currentOculum'], '7');
          expect(b['normalCurrentOculum'], 6);
          expect(b['temporaryOculum'], 1);
          expect(b['temporaryOculumRollsRemaining'], 2);
          expect(
            b['skillActivationSpentResources']['art:0:skill:1']['oculum'],
            3,
          );
        },
      );
    },
  );
  testWidgets('same IDs after a complete import must not replay old journal', (
    t,
  ) async {
    await _fixture(
      t,
      _store()..['progressJournalGeneration'] = 'restored',
      _v1(),
      (s, p, file) async {
        expect(s.schedePersonaggio.single['exp'], '10');
        expect(_b(s)['exp'], '10');
      },
    );
  });
  testWidgets(
    'shield changes on A and B survive two reloads with the same tag',
    (t) async {
      await _fixture(t, _store(), {'version': 1, 'sheets': {}}, (
        s,
        p,
        file,
      ) async {
        p.changeCriticalShields(1);
        p.cancelPendingSave();
        p.loadCampaign(_campaign('B'));
        p.changeCriticalShields(2);
        p.cancelPendingSave();
        expect(s.progressJournalSheets.length, 2);
        await t.pump(const Duration(milliseconds: 350));
        await _flush(t, s.progressJournalWriteChain as Future<void>);
        final written = jsonDecode(file.readAsStringSync());
        expect(written['version'], 2);
        expect(written['sheets'], hasLength(2));
        await t.runAsync(p.reloadSave);
        expect(p.criticalShieldTotal(), 1);
        expect(_b(s)['scudoCritico'], '2');
        await t.runAsync(p.reloadSave);
        expect(p.criticalShieldTotal(), 1);
        expect(_b(s)['scudoCritico'], '2');
      });
    },
  );
  testWidgets('a v1 entry with no campaign container still recovers', (
    t,
  ) async {
    final data = _store()
      ..remove('campaigns')
      ..remove('activeCampaignId');
    await _fixture(t, data, _v1(), (s, p, file) async {
      expect(s.schedePersonaggio.single['exp'], '13');
      p.changeCriticalShields(1);
      p.cancelPendingSave();
      expect(s.progressJournalSheets.length, 1);
    });
  });
  testWidgets(
    'ambiguous legacy record stays recoverable and is never applied to both',
    (t) async {
      final data = _store()
        ..remove('activeCampaignId')
        ..remove('schedePersonaggio');
      await _fixture(t, data, _v1(), (s, p, file) async {
        expect(s.schedePersonaggio.single['exp'], '10');
        expect(_b(s)['exp'], '10');
        expect(
          jsonDecode(File('${file.path}.unresolved.1').readAsStringSync()),
          _v1(),
        );
        await t.runAsync(p.reloadSave);
        expect(File('${file.path}.unresolved.2').existsSync(), isFalse);
      });
    },
  );
  testWidgets('a full archive never overwrites an unresolvable journal', (
    t,
  ) async {
    final data = _store()
      ..remove('activeCampaignId')
      ..remove('schedePersonaggio');
    await _fixture(t, data, _v1(), (s, p, file) async {
      final original = file.readAsStringSync();
      for (var i = 1; i <= 3; i++) {
        File('${file.path}.unresolved.$i').writeAsStringSync('reserved $i');
      }
      await t.runAsync(p.reloadSave);
      p.changeCriticalShields(1);
      p.cancelPendingSave();
      await t.pump(const Duration(milliseconds: 500));
      expect(file.readAsStringSync(), original);
      for (var i = 1; i <= 3; i++) {
        expect(
          File('${file.path}.unresolved.$i').readAsStringSync(),
          'reserved $i',
        );
      }
    });
  });
  for (final (generation, revision, expected) in [
    ('restored', 42, '13'),
    ('previous', 42, '10'),
    ('restored', 41, '10'),
  ]) {
    testWidgets(
      'v2 requires the right generation and revision $generation/$revision',
      (t) async {
        final store = _store()..['progressJournalGeneration'] = 'restored';
        final journal = {
          'version': 2,
          'generation': generation,
          'saveRevision': revision,
          'sheets': {
            jsonEncode(['B', _tag]): {
              'experience': {'exp': '13'},
            },
          },
        };
        await _fixture(t, store, journal, (s, p, file) async {
          expect(s.schedePersonaggio.single['exp'], '10');
          expect(_b(s)['exp'], expected);
          expect(
            File('${file.path}.unresolved.1').existsSync(),
            expected == '10',
          );
        });
      },
    );
  }
  test('the local restore marker stays out of account copies', () {
    final store = _store()..['progressJournalGeneration'] = 'only-local';
    expect(
      oculumCloudSaveForAccount(store, 'qa'),
      isNot(contains('progressJournalGeneration')),
    );
    expect(store['progressJournalGeneration'], 'only-local');
  });
}
