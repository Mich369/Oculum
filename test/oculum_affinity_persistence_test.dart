import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/pages/oculum_dungeon/monster_book.dart';

import 'oculum_oblivion_percentage_parser_test.dart' show cleanFight;
import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_theme_effects_portrait_test.dart' show mountSheet;

void main() {
  testWidgets(
    'Lo zero esatto prevale sugli alias anche dopo il salvataggio e in Fight',
    (tester) async {
      final (state, p) = await cleanFight(tester);
      final original = p.snapshot()
        ..['monsterBookSourceId'] = 'pawn_guardiano'
        ..['incomingDamageElement'] = 'gelo'
        ..['dannoOltreDifesa'] = true
        ..['dannoOltreScudi'] = true;
      final presets = <String, dynamic>{
        'gelo': 'Normale',
        'ice': 'Fragilità',
        'electRIC': 'immunita',
        'elettrico': 'Fragilità',
        'Tipo locale': 'Nome antico',
      };
      final percentages = <String, dynamic>{
        'gelo': 0,
        'ghiaccio': '+50%',
        'Fire': '-12,5%',
        'fuoco': '0%',
      };
      void load(Map<String, dynamic> sheet) {
        state.schedePersonaggio[0] = sheet;
        p.load(sheet);
        p.recordCurrentEncounter();
      }

      load({
        ...original,
        'incomingDamagePresets': presets,
        'dannoSubitoPercentualePerTipo': percentages,
      });
      expect(state.incomingDamagePresets['gelo'], 'Normale');
      expect(state.incomingDamagePresets['fulmine'], 'Immunità');
      expect(state.dannoSubitoPercentPerTipo['gelo'], '0');
      expect(state.dannoSubitoPercentPerTipo['fuoco'], '0%');
      final saved =
          jsonDecode(jsonEncode(p.snapshot())) as Map<String, dynamic>;
      expect(saved['incomingDamagePresets'], presets);
      expect(saved['dannoSubitoPercentualePerTipo'], percentages);
      load(saved);
      final hp = p.currentHp();
      await p.applyDamageInput('40');
      expect(hp - p.currentHp(), 40);
      final attack = <String, dynamic>{
        'id': 'alias-fight',
        'sourceTag': 'ENEMY',
        'sourceName': 'Avversario',
        'targetTag': p.ownerTag(),
        'targetName': 'Test',
        'scope': p.permissionScope,
        'encounterId': p.activeCombatEncounterId,
        'status': 'pending',
        'kind': 'attack',
        'choice': 'vc',
        'attack': 30,
        'natural': 10,
        'damage': 40,
        'element': 'gelo',
        'defenseElement': 'fisico',
        'level': 0,
        'grade': 0,
        'difficulty': 'normale',
      };
      state.onlineCombatRequests['alias-fight'] = attack;
      await tester.runAsync(() => p.resolveCombatDefense(attack, 'cm', 20));
      expect(attack['status'], 'resolved');
      expect((attack['damageReceipt'] as Map)['hpLost'], 40);

      state.incomingDamagePresets['gelo'] = 'Resistenza';
      state.dannoSubitoPercentPerTipo.remove('gelo');
      final changed = p.snapshot();
      expect(changed['incomingDamagePresets'], {
        ...(Map.of(presets)..remove('ice')),
        'gelo': 'Resistenza',
      });
      expect(changed['dannoSubitoPercentualePerTipo'], {
        'Fire': '-12,5%',
        'fuoco': '0%',
      });
      load(changed);
      expect(p.incomingDamagePreset('ghiaccio'), 'Resistenza');
      expect(state.dannoSubitoPercentPerTipo.containsKey('gelo'), false);
      load({
        ...original,
        'dannoSubitoPercentuale': 0,
        'incomingDamagePresets': <String, dynamic>{},
      });
      expect(p.snapshot()['incomingDamagePresets'], isEmpty);
      expect(p.snapshot()['dannoSubitoPercentuale'], 0);
      expect(p.snapshot().containsKey('dannoSubitoPercentualePerTipo'), false);
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Editor del Bestiario conserva decimali e separatori misti senza materializzare i valori anatomici',
    (tester) async {
      final state = await mountSheet(tester, const Size(1440, 1000));
      final p = OculumPerformanceProbe(state);
      addTearDown(resetMonsterBookEntries);
      final source = monsterBookEntryById('armadillo_cristallo')!;
      unawaited(p.editMonsterBookEntry(source));
      await tester.pumpAndSettle();
      final field = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.labelText == 'Resistenze personalizzate',
      );
      await tester.ensureVisible(field);
      await tester.enterText(
        field,
        'Fire=-12,5%, gelo=Normale;ghiaccio=Fragilità\nfulmine=0%, taglio=immunita',
      );
      await tester.tap(find.text('Salva'));
      await tester.pumpAndSettle();
      final edited = p.lookup(source.id)!;
      final expected = {
        'Fire': '-12,5%',
        'gelo': 'Normale',
        'ghiaccio': 'Fragilità',
        'fulmine': '0%',
        'taglio': 'immunita',
      };
      expect(edited.damageResistancePresets, expected);
      expect(oculumMonsterResolvedDamagePresets(edited)['gelo'], 'Normale');
      p.loadCampaign(p.campaignSnapshot());
      expect(p.lookup(source.id)!.damageResistancePresets, expected);
      await closeFixture(tester, p);
    },
  );

  test('Il robot usa le scelte del Master prima delle difese dedotte', () {
    final robot = monsterBookEntryById('pupazzo_robotico_postea')!.copyWith(
      elementId: 'gelo',
      damageResistancePresets: {'ice': 'Normale', 'ghiaccio': 'Fragilità'},
    );
    final raw = jsonEncode(robot.toJson());
    final source = oculumMechaRobotSource(robot, 3, 0);
    expect(
      source['incomingDamagePresets'],
      oculumMonsterResolvedDamagePresets(robot),
    );
    expect((source['incomingDamagePresets'] as Map)['gelo'], 'Normale');
    expect(jsonEncode(robot.toJson()), raw);
  });

  testWidgets(
    'Le percentuali del pilota e del Mecha restano separate anche uscendo e rientrando',
    (tester) async {
      final state = await mountSheet(tester, const Size(1440, 1000));
      final p = OculumPerformanceProbe(state);
      state.datiCaricati = false;
      state.resilienzaController.text = '20';
      state.currentResilienzaController.text = '20';
      state.currentHpController.text = '137';
      final pilot = p.snapshot()
        ..['id'] = 'PilotOcu:3690TEST'
        ..['sheetTag'] = 'PilotOcu:3690TEST';
      state.schedePersonaggio
        ..clear()
        ..add(pilot);
      state.schedaCorrente = 0;
      p.ensureSheetTags();
      state.dannoSubitoPercentController.text = '-11%';
      state.dannoSubitoPercentPerTipo['gelo'] = '-19%';
      final robot = monsterBookEntryById('pupazzo_robotico_postea')!;
      final item = oculumDollRobotScraps(robot, 3, 0, 'robot:affinita');
      (item.craftData['robotSource'] as Map).addAll(<String, dynamic>{
        'resilienza': '10',
        'currentHp': '100',
        'mechaMaxHp': 100,
        'dannoSubitoPercentuale': '+14%',
        'dannoSubitoPercentualePerTipo': {'ice': '0%'},
      });
      state.inventario.add(item);
      expect(p.buildMecha(item, 19, 80), 'built');
      await p.enterMecha(item);
      expect(p.planarStateSnapshot()['mountedMecha'], isA<Map>());
      expect(state.dannoSubitoPercentController.text, '+14%');
      expect(state.dannoSubitoPercentPerTipo, {'gelo': '0%'});
      state.dannoSubitoPercentPerTipo['gelo'] = '+25%';
      await p.exitMecha();
      expect(state.dannoSubitoPercentController.text, '-11%');
      expect(state.dannoSubitoPercentPerTipo, {'gelo': '-19%'});
      final restored = (state.inventario as List)
          .cast<InventoryItem>()
          .singleWhere((item) => item.craftData['mechaItem'] == true);
      expect(state.schedePersonaggio[1]['dannoSubitoPercentualePerTipo'], {
        'gelo': '+25%',
      });
      await p.enterMecha(restored);
      expect(p.planarStateSnapshot()['mountedMecha'], isA<Map>());
      expect(state.dannoSubitoPercentPerTipo, {'gelo': '+25%'});
      await p.exitMecha();
      expect(state.dannoSubitoPercentPerTipo, {'gelo': '-19%'});
      await closeFixture(tester, p);
    },
  );
}
