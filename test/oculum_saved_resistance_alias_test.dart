import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/pages/oculum_dungeon/monster_book.dart';

import 'oculum_oblivion_percentage_parser_test.dart' show cleanFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  testWidgets('La Corruzione usa le stesse scelte su scheda attiva e remota', (
    tester,
  ) async {
    final (state, p) = await cleanFight(tester);
    final original = p.snapshot();
    void check(
      double expected, {
      Map<String, dynamic> presets = const {},
      Map<String, dynamic> percentages = const {},
      String legacy = '',
    }) {
      final sheet = {
        ...original,
        'incomingDamagePresets': presets,
        'dannoSubitoPercentualePerTipo': percentages,
        'dannoSubitoPercentuale': legacy,
      };
      state.schedePersonaggio[0] = sheet;
      p.load(sheet);
      final active = p.corruptionResistance();
      expect(
        active,
        closeTo(expected, 1e-6),
        reason: 'locale: $presets, $percentages',
      );
      final saved =
          jsonDecode(jsonEncode(p.snapshot())) as Map<String, dynamic>;
      final before = jsonEncode(saved);
      expect(
        p.corruptionResistanceForSheet(saved),
        closeTo(active, 1e-6),
        reason: 'salvataggio: $presets, $percentages',
      );
      expect(
        p.corruptionResistanceForSheet(sheet),
        closeTo(active, 1e-6),
        reason: 'diretta: $presets, $percentages',
      );
      expect(jsonEncode(saved), before);
    }

    check(50, presets: {'CorRuPtEd': 'Alta Resistenza'});
    check(12.5, percentages: {'corruption': '-12,5%'});
    check(25, percentages: {'corrotta': '-25%', 'corruzione': '-75%'});
    check(
      0,
      percentages: {'corrotta': '-30%', 'corrotto': 0, 'corruzione': '-75%'},
    );
    check(0, presets: {'corrotto': 'Normale', 'corruzione': 'Immunità'});
    check(18, legacy: '-18%');
    check(18, legacy: '-18%', percentages: {'corrotto': ' '});
    check(0, legacy: '-18%', percentages: {'ghiaccio': '-18%'});
    await closeFixture(tester, p);
  });
  testWidgets(
    'Alias e valori grezzi restano isolati tra nuova scheda, ripristino e azzeramento',
    (tester) async {
      final (state, p) = await cleanFight(tester);
      state.masterInitiativeGroups.first['fightStarted'] = false;
      final a = p.snapshot()
        ..['nome'] = 'Scheda A'
        ..['incomingDamagePresets'] = {
          'ice': 'Fragilità',
          'ghiaccio': 'Normale',
          'Fuoco': 'immunita',
        }
        ..['dannoSubitoPercentualePerTipo'] = {'Fire': 0, 'ombra': '-7,5%'}
        ..['dannoSubitoPercentuale'] = 0;
      state.schedePersonaggio[0] = a;
      p.load(a);
      void verify(Map<String, dynamic> expected) {
        final saved = p.snapshot();
        for (final k in [
          'incomingDamagePresets',
          'dannoSubitoPercentualePerTipo',
          'dannoSubitoPercentuale',
        ]) {
          expect(
            saved[k],
            expected[k],
            reason: 'scheda ${state.schedaCorrente} $k',
          );
        }
      }

      verify(a);
      await p.createPrivateSheetForTest();
      expect(state.schedaCorrente, 1);
      expect(p.snapshot()['incomingDamagePresets'], isEmpty);
      expect(p.snapshot()['dannoSubitoPercentualePerTipo'], isNull);
      expect(p.snapshot()['dannoSubitoPercentuale'], isNot(0));
      // B has the same effective values, but every key and type is canonical.
      final b = p.snapshot()
        ..['nome'] = 'Scheda B'
        ..['incomingDamagePresets'] = {'gelo': 'Fragilità', 'fuoco': 'Immunità'}
        ..['dannoSubitoPercentualePerTipo'] = {'fuoco': '0', 'oscuro': '-7,5%'}
        ..['dannoSubitoPercentuale'] = '0';
      state.schedePersonaggio[1] = b;
      p.load(b);
      verify(b);
      final folders = p.showSheetFolders();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final dialog = find.widgetWithText(AlertDialog, 'Schede e cartelle');
      for (final i in [0, 1, 0, 1]) {
        final row = find.descendant(
          of: dialog,
          matching: find.text(i == 0 ? 'Scheda A' : 'Scheda B'),
        );
        await tester.tap(row);
        await tester.pump();
        expect(state.schedaCorrente, i);
        verify(i == 0 ? a : b);
      }
      await tester.tap(
        find.descendant(of: dialog, matching: find.text('Chiudi')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await folders;
      final backup = jsonEncode(p.campaignSnapshot());
      for (final i in [0, 1, 0, 1, 0]) {
        p.loadCampaign({
          ...jsonDecode(backup) as Map<String, dynamic>,
          'schedaCorrente': i,
        });
        expect(state.schedaCorrente, i);
        verify(i == 0 ? a : b);
      }
      state.incomingDamagePresets.clear();
      state.dannoSubitoPercentPerTipo.clear();
      final reset = p.snapshot();
      expect(reset['incomingDamagePresets'], isEmpty);
      expect(reset['dannoSubitoPercentualePerTipo'], isNull);
      p.load(reset);
      state.incomingDamagePresets['gelo'] = 'Fragilità';
      state.dannoSubitoPercentPerTipo['fuoco'] = '0';
      expect(p.snapshot()['incomingDamagePresets'], {'gelo': 'Fragilità'});
      expect(p.snapshot()['dannoSubitoPercentualePerTipo'], {'fuoco': '0'});
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'Un mostro creato dal Bestiario non eredita le difese della scheda attiva',
    (tester) async {
      final (state, p) = await cleanFight(tester);
      final a = p.snapshot()
        ..['incomingDamagePresets'] = {'ice': 'Immunità'}
        ..['dannoSubitoPercentualePerTipo'] = {'fire': 0}
        ..['dannoSubitoPercentuale'] = -91;
      state.schedePersonaggio[0] = a;
      p.load(a);
      state.modalitaMaster = true;
      state.quickSheetCountController.text = '1';
      final source = monsterBookEntryById('lupo_base')!;
      await p.generateBookCreatureFromSource(
        source,
        level: 0,
        forFightCreator: true,
      );
      expect(state.schedePersonaggio, hasLength(2));
      final generated = state.schedePersonaggio.last as Map<String, dynamic>;
      expect(generated['monsterBookSourceId'], source.id);
      expect(generated['incomingDamagePresets'], isEmpty);
      expect(generated['dannoSubitoPercentualePerTipo'], isNull);
      expect(generated['dannoSubitoPercentuale'], isNot(-91));
      expect(
        state.schedePersonaggio[0]['incomingDamagePresets'],
        a['incomingDamagePresets'],
      );
      expect(
        state.schedePersonaggio[0]['dannoSubitoPercentualePerTipo'],
        a['dannoSubitoPercentualePerTipo'],
      );
      await closeFixture(tester, p);
    },
  );
}
