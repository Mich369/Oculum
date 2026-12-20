import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_save_profile.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

const _a = 'started-A', _b = 'empty-B';
final _key = oculumProfiledStorageKey(
  'oculum_save_v9_manual_rgb_opacity_clean',
);

Map<String, dynamic> _blank() => {
  'nome': '???',
  'tipoScheda': 'Personaggio',
  'sheetTag': 'EmptyOcu:3690TEST',
  'ispirazioni': '0',
  'superIspirazioni': '0',
  'ispirazioniOculum': '0',
  'exp': '0',
  'grado': '0',
  'livello': '0',
  'logEventi': [],
  'diarioPagine': [],
  'skills': [],
  'titoli': [],
};
Map<String, dynamic> _second() => {
  'id': _b,
  'name': 'B',
  'schedePersonaggio': [_blank()],
};
Map<String, dynamic> _start({bool keep = true}) {
  final pg = {'nome': 'QA Prima', 'sheetTag': 'FirstOcu:3690TEST', 'exp': '92'};
  return {
    'saveRevision': 12,
    'activeCampaignId': _a,
    'multiScheda': true,
    'schedePersonaggio': [pg],
    'campaigns': [
      {
        'id': _a,
        'name': 'Prima',
        'schedePersonaggio': [pg],
      },
      if (keep) _second(),
    ],
  };
}

Future<T> _driveStorage<T>(
  WidgetTester tester,
  OculumPerformanceProbe probe,
  Future<T> Function() operation,
) async {
  var complete = false;
  late T value;
  Object? failure;
  StackTrace? failureStack;
  await tester.runAsync(() async {
    operation().then<void>(
      (result) {
        value = result;
        complete = true;
      },
      onError: (Object error, StackTrace stack) {
        failure = error;
        failureStack = stack;
        complete = true;
      },
    );
  });
  final watch = Stopwatch()..start();
  while (!complete) {
    probe.cancelPendingSave();
    await tester.pump(const Duration(milliseconds: 20));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    if (watch.elapsed > const Duration(seconds: 30)) {
      fail('Isolated storage operation did not complete in 30 seconds.');
    }
  }
  if (failure != null) {
    Error.throwWithStackTrace(failure!, failureStack!);
  }
  return value;
}

Future<void> _fixture(
  WidgetTester t,
  Map<String, dynamic> payload,
  Future<void> Function(dynamic s, OculumPerformanceProbe p) check,
) async {
  final (s, p) = await mountFight(t);
  await _driveStorage(t, p, p.initialSheetLoad);
  await t.runAsync(() async {
    SharedPreferences.setMockInitialValues({});
    s.sharedPreferencesFuture = SharedPreferences.getInstance();
    final dir = Directory(
      'build/empty-qa-${DateTime.now().microsecondsSinceEpoch}',
    )..createSync(recursive: true);
    s.saveBlobDirectoryFuture = Future<Directory>.value(dir);
    for (final key in [_key, '${_key}_verified', '${_key}_backup_1']) {
      await p.writeBlob(key, jsonEncode(payload));
    }
  });
  await _driveStorage(t, p, p.reloadSave);
  s.linguaInglese = false;
  try {
    expect(s.activeCampaignId, _a);
    expect(s.schedePersonaggio.single['nome'], 'QA Prima');
    await check(s, p);
  } finally {
    s.datiCaricati = false;
    await closeFixture(t, p);
  }
}

Future<void> _holdSave(
  WidgetTester t,
  dynamic s,
  OculumPerformanceProbe p,
  Completer<void> gate,
) async {
  s.progressJournalWriteChain = gate.future;
  p.save().ignore();
  final watch = Stopwatch()..start();
  while (s.salvataggioRevisione == 12) {
    await t.pump(const Duration(milliseconds: 20));
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    if (watch.elapsed.inSeconds > 15) fail('No checkpoint');
  }
  expect(s.salvataggioInCorso, isTrue);
}

Future<void> _clearLog(WidgetTester t, dynamic s) async {
  s.updateOculumHomeUi(() {
    s.paginaCorrente = 11;
    s.settingsCategory = 'data';
    s.settingsQuery = '';
  });
  await t.pumpAndSettle();
  final target = find.text('Pulisci Log');
  if (target.evaluate().isEmpty) {
    final scroll = find
        .ancestor(
          of: find.byKey(const ValueKey('settings-search')),
          matching: find.byType(Scrollable),
        )
        .last;
    final position = t.state<ScrollableState>(scroll).position;
    for (var i = 0; i < 16 && target.evaluate().isEmpty; i++) {
      position.jumpTo(
        (position.pixels + 400).clamp(0, position.maxScrollExtent).toDouble(),
      );
      await t.pumpAndSettle();
    }
  }
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pump();
  expect(s.logEventi, isEmpty);
}

Future<Map<String, dynamic>> _saved(
  WidgetTester t,
  OculumPerformanceProbe p,
) async =>
    jsonDecode((await _driveStorage(t, p, p.savedRaw))!)
        as Map<String, dynamic>;

void main() {
  for (final mode in ['last', 'keep', 'queued-clear', 'lost-progress']) {
    testWidgets('confirmed deletion with $mode survives reopen', (t) async {
      final keep = mode != 'last';
      final queued = mode == 'queued-clear' || mode == 'lost-progress';
      final payload = _start(keep: keep);
      if (mode == 'lost-progress') {
        payload['campaigns'][1]['schedePersonaggio'][0]['nome'] =
            'Seconda da proteggere';
      }
      await _fixture(t, payload, (s, p) async {
        final gate = Completer<void>();
        if (queued) await _holdSave(t, s, p, gate);
        final deleting = p.deleteCampaignPermanently();
        await t.pumpAndSettle();
        await t.tap(find.text('Elimina per sempre'));
        await t.pump();
        expect(s.activeCampaignId, isNot(_a));
        if (queued) {
          try {
            if (mode == 'lost-progress') {
              // Simulate an accidental loss in the remaining campaign.
              p.loadCampaign(_second());
            } else {
              await _clearLog(t, s);
            }
          } finally {
            gate.complete();
          }
        }
        await _driveStorage(t, p, () => deleting);
        final data = await _saved(t, p);
        if (mode == 'lost-progress') {
          expect(s.salvataggioBloccatoPerErrore, isTrue);
          expect(
            data['campaigns'][1]['schedePersonaggio'][0]['nome'],
            'Seconda da proteggere',
          );
          return;
        }
        expect(s.salvataggioBloccatoPerErrore, isFalse);
        expect(data['campaigns'], hasLength(1));
        final row = (data['campaigns'] as List).single;
        expect(row['id'], keep ? _b : isNot(_a));
        await _driveStorage(t, p, p.reloadSave);
        expect(s.activeCampaignId, keep ? _b : isNot(_a));
        expect(s.campagneOculum, hasLength(1));
        expect(s.schedePersonaggio.single['nome'], isNot('QA Prima'));
        if (!queued) return;
        expect(row['schedePersonaggio'].single['logEventi'], isEmpty);
        expect(
          oculumCloudSaveForAccount(data, 'qa-user'),
          isNot(contains('emptyAfterCampaignDeletion')),
        );
        s.campaignNameController.text = 'Ancora vuota';
        await _driveStorage(t, p, p.save);
        expect(s.salvataggioBloccatoPerErrore, isFalse);
        await _driveStorage(t, p, () => p.writeBlob(_key, '{'));
        await _driveStorage(t, p, p.reloadSave);
        expect(s.activeCampaignId, _b);
        expect(s.campaignNameController.text, 'Ancora vuota');
        expect(s.campagneOculum, hasLength(1));
        s.nomeController.text = 'Seconda giocata';
        await _driveStorage(t, p, p.save);
        expect(
          await _saved(t, p),
          isNot(contains('emptyAfterCampaignDeletion')),
        );
        p.loadCampaign(_second());
        await _driveStorage(t, p, p.save);
        expect(s.salvataggioBloccatoPerErrore, isTrue);
        await _driveStorage(t, p, p.reloadSave);
        expect(s.schedePersonaggio.single['nome'], 'Seconda giocata');
      });
    });
  }

  testWidgets('an unrelated blank write cannot replace two campaigns', (
    t,
  ) async {
    await _fixture(t, _start(), (s, p) async {
      s.campagneOculum.clear();
      p.loadCampaign(_second());
      s.extraTopLevelSaveFields['emptyAfterCampaignDeletion'] = _b;
      await _driveStorage(t, p, p.save);
      expect(s.salvataggioBloccatoPerErrore, isTrue);
      final saved = await _saved(t, p);
      expect(saved['campaigns'], hasLength(2));
      expect(saved['activeCampaignId'], _a);
    });
  });
}
