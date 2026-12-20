import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/pages/oculum_dungeon/monster_book.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

Map<String, dynamic> _lunar(int intact) => {
  'monsterBookSourceId': 'mostro_lunare',
  'planarRuntime': {
    'lunarCrystals': {
      for (final (index, id) in oculumLunarCrystalIds.indexed)
        id: index < intact ? 3 : 0,
    },
  },
};

void main() {
  test(
    'Il limite è di tre anche nel Bestiario, senza campi pubblici aggiunti',
    () {
      expect(oculumMaxCriticalShields, 3);
      for (final entry in defaultMonsterBookEntries) {
        expect(
          readIntValue(entry.encounterRules['criticalShields']),
          inInclusiveRange(0, 3),
          reason: entry.id,
        );
        expect(
          entry.stats['criticalShield'] ?? 0,
          inInclusiveRange(0, 3),
          reason: entry.id,
        );
      }
      final dragon = monsterBookEntryById('black_dragon_shield')!;
      expect(dragon.encounterRules['criticalShields'], 3);
      final public = _lunar(3);
      oculumClampSheetCriticalShields(public);
      expect(public.containsKey('scudoCritico'), isFalse);
    },
  );

  test(
    'Dati vecchi e anomali non aumentano la riserva o toccano gli altri scudi',
    () {
      for (final (raw, expected) in <(Object?, dynamic)>[
        (42, 3),
        (' 03 ', '3'),
        ('2', '2'),
        ('-3', '0'),
        (-10, 0),
        (999.5, 3),
        (null, '0'),
        ('', '0'),
        ('9' * 70, '3'),
        ('x', '0'),
        ('3.5', '0'),
      ]) {
        final sheet = <String, dynamic>{
          'scudoCritico': raw,
          'scudo': '150',
          'scudoOculum': '89',
          'scudoOculumMax': 89,
          'custom': {'prior': 87},
        };
        final expectedSheet = {...sheet, 'scudoCritico': expected};
        oculumClampSheetCriticalShields(sheet);
        oculumClampSheetCriticalShields(sheet);
        expect(sheet, expectedSheet, reason: '$raw');
      }
      for (var intact = 0; intact <= 4; intact++) {
        final sheet = {..._lunar(intact), 'scudoCritico': 100};
        oculumClampSheetCriticalShields(sheet);
        expect(sheet['scudoCritico'], (3 - intact).clamp(0, 3));
      }
    },
  );

  testWidgets(
    'Inserimento, consumo, Vitalium e Grado non accumulano il quarto Scudo',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final controller = state.scudoCriticoController;
      state.scudoController.text = '100';
      state.scudoOculumMaxController.text = '60';
      state.scudoOculumController.text = '60';
      controller.text = '999';
      expect(controller.text, '3');
      controller.text = '';
      expect(p.criticalShieldTotal(), 0);
      expect(p.snapshot()['scudoCritico'], '0');
      controller.text = '-2';
      expect(controller.text, '0');
      p.changeCriticalShields(40);
      expect(p.criticalShieldTotal(), 3);
      expect(state.risultato, contains('+3'));
      p.applySolarVitalium();
      expect(p.snapshot()['scudoCritico'], '3');
      p.breakCriticalShield();
      expect(p.criticalShieldTotal(), 2);
      p.applySolarVitalium();
      expect(p.criticalShieldTotal(), 3);
      expect(p.cannonBreak(), isTrue);
      expect(p.criticalShieldTotal(), 2);
      expect(state.scudoController.text, '100');
      expect(state.scudoOculumController.text, '60');
      await p.damageResolved(
        1,
        bypassDefense: true,
        critical: true,
        criticalShieldAlreadyBroken: true,
        bypassShields: true,
      );
      expect(p.criticalShieldTotal(), 2, reason: 'Cannone già risolto');
      await p.damageResolved(
        1,
        bypassDefense: true,
        critical: true,
        bypassShields: true,
      );
      expect(p.criticalShieldTotal(), 1);
      state.gradoController.text = '0';
      state.livelloController.text = '80';
      p.checkAutomaticGrade();
      expect(p.criticalShieldTotal(), 3);
      expect(state.risultato, contains('+2 '));
      final ordinary = p.shieldTotal();
      expect(ordinary, greaterThan(100));
      p.applyGradeBonus();
      expect(p.criticalShieldTotal(), 3);
      expect(state.risultato, contains('+0 '));
      expect(p.shieldTotal(), ordinary + 36);
      p.changeCriticalShields(-99);
      expect(p.criticalShieldTotal(), 0);
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Cristalli e riserva personale condividono tre posti, senza copie',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final original = p.snapshot();
      for (final intact in [4, 3, 2, 1, 0]) {
        final sheet = {...original, ..._lunar(intact), 'scudoCritico': '12'};
        state.schedePersonaggio[0] = sheet;
        p.load(sheet);
        final linked = intact.clamp(0, 3);
        expect(p.criticalShieldTotal(), 3);
        expect(p.snapshot()['scudoCritico'], '${3 - linked}');
        expect(p.shieldTotal(), intact * 100);
        p.applySolarVitalium();
        p.changeCriticalShields(7);
        expect(p.criticalShieldTotal(), 3);
        final hasPersonal = linked < 3;
        expect(p.cannonBreak(), hasPersonal);
        expect(p.criticalShieldTotal(), hasPersonal ? 2 : 3);
        p.changeCriticalShields(-8);
        p.breakCriticalShield();
        expect(p.criticalShieldTotal(), linked);
        expect(p.snapshot()['scudoCritico'], '0');
        expect(p.shieldTotal(), intact * 100);
        expect(p.lunarCrystals().values.where((v) => v > 0), hasLength(intact));
      }
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'La campagna, le schede inattive e il diario conservano dati e tipi',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final first = {...p.snapshot(), 'scudoCritico': '6', 'scudo': '105'};
      final second = {
        ...first,
        'id': 'SECOND',
        'sheetTag': 'SECOND',
        ..._lunar(2),
        'scudoCritico': 9,
        'customFuture': {'a': 4},
      };
      final archive = {
        ...p.campaignSnapshot(),
        'schedaCorrente': 0,
        'schedePersonaggio': [first, second],
      };
      final initial = jsonEncode(archive['schedePersonaggio']);
      p.loadCampaign(archive);
      expect(jsonEncode(archive['schedePersonaggio']), initial);
      expect(state.schedePersonaggio.first['scudoCritico'], '3');
      expect(state.schedePersonaggio.last['scudoCritico'], 1);
      final loaded = p.campaignSnapshot()['schedePersonaggio'] as List;
      expect(loaded.last['customFuture'], {'a': 4});
      expect(loaded.last['scudoCritico'], 1);
      p.applyVitalsPatch(loaded.last, {
        'scudoCritico': '400',
        'scudo': '500',
        'scudoOculum': '90',
      });
      expect(loaded.last['scudoCritico'], '1');
      expect(loaded.last['scudoOculum'], '90');
      expect(loaded.last['scudo'], '500');
      expect(second['scudoCritico'], 9);
      await closeFixture(tester, p);
    },
  );
}
