import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_theme_effects_portrait_test.dart' show mountSheet;

const _saveKey = 'oculum_save_v9_manual_rgb_opacity_clean';

File _blob(Directory directory, String key, {bool backup = false}) {
  final stem = base64Url.encode(utf8.encode(key)).replaceAll('=', '');
  return File('${directory.path}/$stem.json${backup ? '.bak' : ''}');
}

String _save(String name) => jsonEncode({
  'saveRevision': 48,
  'multiScheda': true,
  'schedaCorrente': 0,
  'schedePersonaggio': [
    {'sheetTag': 'INTERRUPTED', 'nome': name, 'tipoScheda': 'Personaggio'},
  ],
});

void main() {
  test('Windows retries only bounded temporary save locks', () async {
    var attempts = 0;
    Future<int> attempt(int code, int failures) async {
      if (++attempts <= failures) {
        throw FileSystemException('locked', 'fixture', OSError('lock', code));
      }
      return attempts;
    }

    for (final code in [5, 32, 33]) {
      attempts = 0;
      expect(
        await oculumRetrySaveFileLock(() => attempt(code, 1), windows: true),
        2,
      );
    }
    for (final (code, windows, count) in [
      (32, true, 5),
      (2, true, 1),
      (5, false, 1),
    ]) {
      attempts = 0;
      await expectLater(
        oculumRetrySaveFileLock(() => attempt(code, 10), windows: windows),
        throwsA(isA<FileSystemException>()),
      );
      expect(attempts, count);
    }
  });

  for (final legacyBackup in [false, true]) {
    testWidgets(
      legacyBackup
          ? 'startup restores the displaced primary from an older interrupted write'
          : 'startup skips a truncated pending save and restores the verified copy',
      (tester) async {
        final state = await mountSheet(tester, const Size(1440, 900));
        final probe = OculumPerformanceProbe(state);
        const name = 'Custode della copia locale';
        final good = _save(name);
        const malformed = '{"schedePersonaggio":[';
        try {
          await tester.runAsync(() async {
            SharedPreferences.setMockInitialValues({});
            final prefs = await SharedPreferences.getInstance();
            state.sharedPreferencesFuture = Future<SharedPreferences>.value(
              prefs,
            );
            final directory = Directory(
              'build/interrupted-save-test-${DateTime.now().microsecondsSinceEpoch}',
            )..createSync(recursive: true);
            state.saveBlobDirectoryFuture = Future<Directory>.value(directory);
            _blob(
              directory,
              '${_saveKey}_pending',
            ).writeAsStringSync(malformed);
            _blob(
              directory,
              '${_saveKey}_verified',
            ).writeAsStringSync(legacyBackup ? malformed : good);
            if (legacyBackup) {
              _blob(directory, _saveKey, backup: true).writeAsStringSync(good);
            }
            await probe.reloadSave();
            expect(_blob(directory, _saveKey).readAsStringSync(), good);
            expect(
              _blob(directory, '${_saveKey}_verified').readAsStringSync(),
              good,
            );
            if (legacyBackup) {
              expect(
                _blob(directory, _saveKey, backup: true).readAsStringSync(),
                good,
              );
            }
          });
          expect(state.salvataggioBloccatoPerErrore, isFalse);
          expect(state.schedePersonaggio.single['nome'], name);
        } finally {
          await closeFixture(tester, probe);
        }
      },
    );
  }

  final single = jsonEncode({
    'nome': 'Selce QA',
    'tipoScheda': 'Personaggio',
    'exp': '91',
    'diarioPagine': ['Giorno QA'],
  });
  final older = _save('Copia precedente');
  String campaign(Map<String, dynamic> progress) => jsonEncode({
    'activeCampaignId': 'qa',
    'campaigns': [
      {'id': 'qa', 'schedePersonaggio': [], ...progress},
    ],
  });
  final empty = campaign({
    'masterSessionNotes': ' ',
    'masterInitiativeRound': 1,
    'masterInitiativeGroups': [
      for (var i = 1; i <= 5; i++)
        {'id': 'encounter_$i', 'round': 1, 'tokens': [], 'fightStarted': false},
    ],
    'sheetSidebarFolders': [
      {'name': ''},
    ],
    'storySessionNotes': [
      {'text': '  '},
    ],
    'worldClock': {'calendarOriginDay': 1, 'seconds': 0, 'receipts': []},
  });
  final masters = <String, String>{
    'notes': campaign({'masterSessionNotes': 'Indizio QA'}),
    'story': campaign({
      'storySessionNotes': [
        {'message': 'Cronaca QA'},
      ],
    }),
    'folders': campaign({
      'sheetSidebarFolders': [
        {'id': 'qa', 'name': 'Incontri'},
      ],
    }),
    'initiative': campaign({
      'masterInitiativeGroups': [
        {'id': 'encounter_1', 'round': 1, 'tokens': []},
        {'id': 'encounter_2', 'round': 3, 'tokens': []},
      ],
    }),
    'clock': campaign({
      'worldClock': {'seconds': 900},
    }),
    'rests': campaign({
      'worldClock': {
        'restGrants': [
          {'id': 'qa-rest', 'status': 'confirmed'},
        ],
      },
    }),
    'legacy notes': jsonEncode({
      'activeCampaignId': 'qa',
      'multiScheda': true,
      'schedePersonaggio': [],
      'masterSessionNotes': 'Indizio QA',
    }),
  };
  for (final (label, primary, verified, expected) in [
    ('single sheet file', single, older, single),
    ('single sheet preferences', null, older, single),
    ('single sheet recovery', '{', single, single),
    ('default campaign', empty, older, older),
    ('unrecognized root', '{"nome":"Nome generico"}', older, older),
    (
      'empty legacy sheet',
      '{"nome":"???","tipoScheda":"Personaggio"}',
      older,
      older,
    ),
    (
      'obsolete fields',
      jsonEncode({...jsonDecode(single) as Map, ...jsonDecode(empty) as Map}),
      older,
      older,
    ),
    for (final entry in masters.entries)
      ('Master ${entry.key}', entry.value, older, entry.value),
  ]) {
    testWidgets('startup protects real progress only - $label', (tester) async {
      final state = await mountSheet(tester, const Size(1440, 900));
      final probe = OculumPerformanceProbe(state);
      try {
        final loaded = await tester.runAsync(() async {
          SharedPreferences.setMockInitialValues({
            if (primary == null) _saveKey: single,
          });
          state.sharedPreferencesFuture = SharedPreferences.getInstance();
          final directory = Directory(
            'build/startup-save-test-${DateTime.now().microsecondsSinceEpoch}',
          )..createSync(recursive: true);
          state.saveBlobDirectoryFuture = Future<Directory>.value(directory);
          if (primary != null) {
            _blob(directory, _saveKey).writeAsStringSync(primary);
          }
          _blob(directory, '${_saveKey}_verified').writeAsStringSync(verified);
          await probe.reloadSave();
          return _blob(directory, _saveKey).readAsStringSync();
        });
        expect(loaded, expected);
        expect(state.salvataggioBloccatoPerErrore, isFalse);
        if (expected == single) {
          expect(state.schedePersonaggio.single['nome'], 'Selce QA');
          expect(state.schedePersonaggio.single['diarioPagine'], ['Giorno QA']);
        } else if (expected == older) {
          expect(state.schedePersonaggio.single['nome'], 'Copia precedente');
        } else {
          expect(state.activeCampaignId, 'qa');
        }
      } finally {
        await closeFixture(tester, probe);
      }
    });
  }
}
