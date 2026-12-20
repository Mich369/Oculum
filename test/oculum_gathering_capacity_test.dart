import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

class _Sequence implements Random {
  int draws = 0;
  @override
  int nextInt(int max) {
    expect(max, 3);
    return draws++ % max;
  }

  @override
  bool nextBool() => throw UnsupportedError('Expected d3');
  @override
  double nextDouble() => throw UnsupportedError('Expected d3');
}

Map<String, dynamic> _copy(Map<String, dynamic> data) =>
    jsonDecode(jsonEncode(data)) as Map<String, dynamic>;

Future<(dynamic, OculumPerformanceProbe)> _fixture(WidgetTester tester) async {
  final (state, probe) = await mountFight(tester);
  state.masterInitiativeGroups.first['fightStarted'] = false;
  return (state, probe);
}

Map<String, dynamic> _legacy(OculumPerformanceProbe p, {bool chaos = false}) =>
    _copy(p.snapshot())
      ..remove('presaMaterialiLivelli')
      ..remove('presaMaterialiSpesiGrammi')
      ..remove('presaMaterialiGrammi')
      ..remove('presaMaterialiBonusTemporaneoGrammi')
      ..addAll(<String, dynamic>{
        'livello': '0',
        'grado': '0',
        'currentVolonta': '8',
        'volonta': '8',
        'planarRuntime': <String, dynamic>{
          'identityFateChaos': chaos ? 'Chaos' : 'Fato',
          'untouched': 123,
        },
      });

void _load(dynamic state, OculumPerformanceProbe p, Map<String, dynamic> data) {
  state.schedePersonaggio[0] = data;
  p.load(data);
}

void main() {
  testWidgets('Presa e bonus restano leggibili a 320 pixel', (tester) async {
    final (state, p) = await _fixture(tester);
    try {
      _load(state, p, _legacy(p)..['presaMaterialiLivelli'] = '3');
      tester.view.physicalSize = const Size(320, 680);
      state.updateOculumHomeUi(() {
        state.paginaCorrente = 14;
        state.activeGameMod = '';
        state.temiOldSchool = false;
        state.modalitaDesktop = false;
        state.datiCaricati = true;
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.textContaining('Fato +3 kg'), findsWidgets);
      expect(tester.takeException(), isNull);
      state.updateOculumHomeUi(() => p.chooseChaos(true));
      await tester.pump();
      expect(find.textContaining('Chaos 150%'), findsWidgets);
      await tester.ensureVisible(find.text('Prendi').first);
      await tester.pump();
      await tester.tap(find.text('Prendi').hitTestable().first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Raccogli materiali'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Annulla').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(p.snapshot()['presaMaterialiSpesiGrammi'], 0);
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = const Size(1440, 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.textContaining('Chaos 150%'), findsWidgets);
      expect(tester.takeException(), isNull);
    } finally {
      await closeFixture(tester, p);
    }
  });

  test(
    'Fate rolls once per level including zero, Chaos levels stay separate',
    () {
      final random = _Sequence();
      String history = '';
      void advance(int level, {bool chaos = false}) {
        history = oculumGatherLevelRolls(
          history: history,
          level: level,
          chaosIdentity: chaos,
          random: random,
        );
      }

      advance(0);
      expect(history, '1');
      advance(3);
      expect(history, '1231');
      advance(0);
      advance(3);
      expect(random.draws, 4);
      advance(5, chaos: true);
      advance(2);
      advance(6);
      expect(history, '1231002');
      expect(random.draws, 5);
      int limit(int level) => oculumGatherCapacityGrams(
        will: 5,
        level: level,
        history: history,
        chaosIdentity: false,
      );
      expect(limit(0), 3500);
      expect(limit(2), 8500);
      expect(limit(5), 9500);
      expect(limit(6), 11500);
    },
  );

  test(
    'Background counts once in Will, temporary grants stay outside 150%',
    () {
      final natural = oculumStarterBackgrounds.firstWhere((b) => !b.conMaster);
      final custom = oculumStarterBackgrounds.firstWhere((b) => b.conMaster);
      for (final origin in [natural, custom]) {
        for (final difficulty in oculumStarterBackgroundBonuses.entries) {
          final bonus = oculumStarterBackgroundBonus(origin, difficulty.key);
          expect(bonus, origin.conMaster ? 0 : difficulty.value);
          final will = 3 + bonus;
          int limit(bool chaos) => oculumGatherCapacityGrams(
            will: will,
            level: 1,
            history: '12',
            chaosIdentity: chaos,
            temporaryGrams: 317,
          );
          expect(limit(false), will * 500 + 3000 + 317);
          expect(limit(true), will * 750 + 317);
        }
      }
      expect(
        oculumGatherOutputGrams(
          baseGrams: 1001,
          resourceGrade: 3,
          chaosIdentity: true,
          collectorGrade: 12,
        ),
        1802,
      );
    },
  );

  testWidgets(
    'A pre-migration sheet keeps spent half-kilos and its actual d3',
    (tester) async {
      final (state, p) = await _fixture(tester);
      try {
        final old = _legacy(p)
          ..['livello'] = '2'
          ..['presaMaterialiMezziKg'] = 5
          ..['presaMaterialiBonusTemporaneoMezziKg'] = 1;
        _load(state, p, old);
        final saved = _copy(p.snapshot());
        final dice = saved['presaMaterialiLivelli'] as String;
        expect(dice, matches(r'^[1-3]{3}$'));
        final bonus =
            dice.split('').map(int.parse).reduce((a, b) => a + b) * 1000;
        expect(p.gatheringCapacity, 4500 + bonus);
        expect(saved['presaMaterialiSpesiGrammi'], 2000);
        expect(saved['presaMaterialiGrammi'], 2500 + bonus);
        expect((saved['planarRuntime'] as Map)['untouched'], 123);
        _load(state, p, saved);
        p.checkAutomaticGrade();
        expect(p.snapshot()['presaMaterialiLivelli'], dice);
        expect(state.presaMaterialiGrammi, 2500 + bonus);
        state.livelloController.text = '0';
        p.checkAutomaticGrade();
        expect(state.presaMaterialiGrammi, 2500 + int.parse(dice[0]) * 1000);
        state.livelloController.text = '2';
        p.checkAutomaticGrade();
        expect(p.snapshot()['presaMaterialiLivelli'], dice);
        expect(state.presaMaterialiGrammi, 2500 + bonus);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets('Chaos cannot refill capacity by switching to Fate and back', (
    tester,
  ) async {
    final (state, p) = await _fixture(tester);
    try {
      _load(
        state,
        p,
        _legacy(p, chaos: true)
          ..['presaMaterialiGrammi'] = 1234
          ..['livello'] = '2'
          ..['presaMaterialiBonusTemporaneoGrammi'] = 407,
      );
      expect(p.gatheringCapacity, 6407);
      expect(state.presaMaterialiGrammi, 3234);
      expect(p.snapshot()['presaMaterialiLivelli'], '000');
      state.presaMaterialiGrammi = 17;
      p.chooseChaos(false);
      expect(p.gatheringCapacity, 4407);
      expect(state.presaMaterialiGrammi, 0);
      final saved = _copy(p.snapshot());
      _load(state, p, saved);
      p.chooseChaos(true);
      expect(state.presaMaterialiGrammi, 17);
      expect(p.snapshot()['presaMaterialiSpesiGrammi'], 6390);
      expect(p.snapshot()['presaMaterialiLivelli'], '000');
    } finally {
      await closeFixture(tester, p);
    }
  });

  testWidgets(
    'A level gain persists in the progress journal and survives undo',
    (tester) async {
      final (state, p) = await _fixture(tester);
      try {
        _load(state, p, _legacy(p));
        final before = _copy(p.snapshot());
        state.scalaExpAutomatica = true;
        state.campaignDifficulty = 'normale';
        state.expController.text = '0';
        p.addGatheringExperience(4000);
        expect(state.livelloController.text, '4');
        final draws = p.snapshot()['presaMaterialiLivelli'] as String;
        expect(draws, matches(r'^[1-3]{5}$'));
        expect(state.schedePersonaggio[0]['presaMaterialiLivelli'], draws);
        final journal = state.progressJournalSheets.values as Iterable;
        final patch = journal.whereType<Map>().singleWhere(
          (entry) => entry['experience']?['presaMaterialiLivelli'] == draws,
        );
        final recovered = _copy(before);
        p.replayGatheringProgress(recovered, Map<String, dynamic>.from(patch));
        expect(recovered['livello'], '4');
        expect(recovered['presaMaterialiLivelli'], draws);
        expect(recovered['presaMaterialiSpesiGrammi'], 0);
        state.progressJournalSaveTimer?.cancel();
        p.saveSheet();
        state.undoHistory.add(<String, dynamic>{'index': 0, 'sheet': before});
        p.undo();
        expect(state.livelloController.text, '0');
        expect(p.snapshot()['presaMaterialiLivelli'], draws);
        state.livelloController.text = '4';
        p.checkAutomaticGrade();
        expect(p.snapshot()['presaMaterialiLivelli'], draws);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets(
    'A short rest recovers a quarter and a long rest keeps Fate dice',
    (tester) async {
      final (state, p) = await _fixture(tester);
      try {
        _load(
          state,
          p,
          _legacy(p)
            ..['presaMaterialiLivelli'] = '2'
            ..['presaMaterialiSpesiGrammi'] = 4000
            ..['presaMaterialiBonusTemporaneoGrammi'] = 400,
        );
        expect(p.gatheringCapacity, 6400);
        p.shortRest();
        expect(p.snapshot()['presaMaterialiSpesiGrammi'], 2400);
        expect(state.presaMaterialiGrammi, 4000);
        p.longRest(advanceWorldClock: false);
        expect(p.snapshot()['presaMaterialiLivelli'], '2');
        expect(state.presaMaterialiBonusTemporaneoGrammi, 0);
        expect(state.presaMaterialiGrammi, p.gatheringCapacity);
        expect(p.snapshot()['presaMaterialiSpesiGrammi'], 0);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets(
    'Taking materials spends the requested grams, not the Chaos yield',
    (tester) async {
      final (state, p) = await _fixture(tester);
      try {
        _load(state, p, _legacy(p, chaos: true));
        final gather = p.gatherMaterials();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.enterText(
          find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(TextField),
              )
              .first,
          '1001g',
        );
        for (var i = 0; i < 2; i++) {
          await tester.tap(find.widgetWithText(FilledButton, 'Conferma').last);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
        }
        await gather;
        expect(p.gatheringCapacity, 6000);
        expect(state.presaMaterialiGrammi, 4999);
        expect(state.risultato, contains('×1,8'));
        expect(p.snapshot()['presaMaterialiSpesiGrammi'], 1001);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets('A pending gathering dialog cannot charge the next sheet', (
    tester,
  ) async {
    final (state, p) = await _fixture(tester);
    try {
      final original = _legacy(p, chaos: true);
      _load(state, p, original);
      final gathering = p.gatherMaterials();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.widgetWithText(FilledButton, 'Conferma').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final other = _legacy(p, chaos: true)
        ..['id'] = 'OTHER'
        ..['sheetTag'] = 'OTHER';
      _load(state, p, other);
      await tester.tap(find.widgetWithText(FilledButton, 'Conferma').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await gathering;
      expect(p.snapshot()['presaMaterialiSpesiGrammi'], 0);
      expect(original['presaMaterialiSpesiGrammi'], 0);
    } finally {
      await closeFixture(tester, p);
    }
  });

  testWidgets('A remote read-only copy receives no new local dice', (
    tester,
  ) async {
    final (state, p) = await _fixture(tester);
    try {
      for (final flag in [
        'realtimeSharedSheet',
        'realtimeReadOnlyByMaster',
        'realtimeRestrictedByMaster',
      ]) {
        final remote = _legacy(p)..[flag] = true;
        _load(state, p, remote);
        p.checkAutomaticGrade();
        expect(p.snapshot().containsKey('presaMaterialiLivelli'), isFalse);
        expect(remote.containsKey('presaMaterialiLivelli'), isFalse);
      }
    } finally {
      await closeFixture(tester, p);
    }
  });
}
