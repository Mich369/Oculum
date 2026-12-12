import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

Map<String, dynamic> _legacySheet(
  OculumPerformanceProbe probe,
  String tag, {
  Map<String, dynamic> fields = const {},
}) => {
  ...probe.snapshot(),
  'id': tag,
  'sheetTag': tag,
  'nome': 'Scheda legacy di prova',
  'tipoScheda': 'NPC',
  'derivedMaxHp': 64,
  'derivedResilienzaTotal': 4,
  'resilienza': '4',
  'currentResilienza': '4',
  'grado': '0',
  'livello': '0',
  'hpGradeMultiplier': oculumHpMultiplierForGrade(0, level: 0),
  'personaggioCaduto': false,
  'feriteMorte': 0,
  ...fields,
}..remove('currentHp');

Map _participant(dynamic state, String tag) =>
    (state.masterInitiativeTokens as List).cast<Map>().singleWhere(
      (token) => token['sheetTag'] == tag,
    );

void main() {
  testWidgets(
    'inactive local and shared legacy sheets keep living HP in initiative',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      try {
        state.currentHpController.text = '11';
        final local = _legacySheet(probe, 'LEGACYHP');
        final shared = _legacySheet(
          probe,
          'SHAREDLEGACYHP',
          fields: {'realtimeSharedSheet': true},
        );
        state.schedePersonaggio.addAll([local, shared]);
        probe.ensureSheetTags();
        for (var index = 1; index <= 2; index++) {
          probe.addInitiativeSheetForTest(index);
        }

        for (final sheet in [local, shared]) {
          final token = _participant(state, '${sheet['sheetTag']}');
          expect(token['currentHp'], oculumSheetHpMaximum(sheet));
          expect(token['downed'], false);
          expect(sheet.containsKey('currentHp'), false);
        }
        expect(state.schedaCorrente, 0);
        expect(probe.currentHp(), 11);
      } finally {
        await closeFixture(tester, probe);
      }
    },
  );

  testWidgets('explicit zero HP is never filled by the legacy fallback', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    try {
      final zero = _legacySheet(probe, 'ZEROLegacyHP')..['currentHp'] = '0';
      state.schedePersonaggio.add(zero);
      probe.ensureSheetTags();
      probe.addInitiativeSheetForTest(1);
      final token = _participant(state, '${zero['sheetTag']}');
      expect(token['currentHp'], 0);
      expect(token['downed'], true);
      expect(zero['currentHp'], '0');
    } finally {
      await closeFixture(tester, probe);
    }
  });

  testWidgets('missing HP does not revive a downed or dead legacy sheet', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    try {
      final downed = _legacySheet(
        probe,
        'DOWNEDLEGACYHP',
        fields: {'personaggioCaduto': true},
      );
      final dead = _legacySheet(
        probe,
        'DEADLEGACYHP',
        fields: {'feriteMorte': 3},
      );
      state.schedePersonaggio.addAll([downed, dead]);
      probe.ensureSheetTags();
      probe.addInitiativeSheetForTest(1);
      probe.addInitiativeSheetForTest(2);
      for (final sheet in [downed, dead]) {
        final token = _participant(state, '${sheet['sheetTag']}');
        expect(token['currentHp'], 0);
        expect(token['downed'], true);
        expect(sheet.containsKey('currentHp'), false);
      }
    } finally {
      await closeFixture(tester, probe);
    }
  });

  testWidgets('the open sheet keeps its current HP controller value', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    try {
      state.schedePersonaggio[0].remove('currentHp');
      state.currentHpController.text = '11';
      probe.addInitiativeSheetForTest(0);
      final token = _participant(state, probe.ownerTag());
      expect(token['currentHp'], 11);
      expect(token['downed'], false);
      expect(probe.currentHp(), 11);
      expect(state.schedaCorrente, 0);
    } finally {
      await closeFixture(tester, probe);
    }
  });
}
