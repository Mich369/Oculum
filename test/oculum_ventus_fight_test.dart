import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  testWidgets(
    'Ventus quick HP sync preserves acted and skipped until incapacitation',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      try {
        const tag = 'VentusOcu:3690X123';
        final sheets = state.schedePersonaggio as List;
        final index = sheets.length;
        sheets.add(<String, dynamic>{
          ...probe.snapshot(),
          'id': tag,
          'sheetTag': tag,
          'nome': 'Ventus',
          'tipoScheda': 'Mostro Boss',
          'monsterBookSourceId': 'ventus',
          'ventusIntangible': false,
          'currentHp': '1',
          'derivedMaxHp': 2000,
          'personaggioCaduto': false,
          'feriteMorte': 0,
          'scudo': '0',
          'scudoOculum': '0',
          'hpTemp': '0',
        });
        probe.ensureSheetTags();
        final boss = (state.masterInitiativeTokens as List)[1]
            as Map<String, dynamic>;
        boss.addAll({
          'sheetTag': sheets[index]['sheetTag'],
          'monsterBookId': 'ventus',
          'currentHp': 1,
          'status': 'acted',
        });

        probe.quickHealFromMaster(index);
        expect(boss['currentHp'], 2);
        expect(boss['status'], 'acted');
        boss['status'] = 'skipped';
        probe.hp(index);
        expect(boss['currentHp'], 1);
        expect(boss['status'], 'skipped');

        probe.hp(index);
        expect(boss['currentHp'], 0);
        expect(boss['status'], 'downed');
        probe.quickHealFromMaster(index);
        expect(boss['currentHp'], 1);
        expect(boss['status'], 'ready');
      } finally {
        await closeFixture(tester, probe);
      }
    },
  );

  testWidgets(
    'Ventus fights alone with separately targetable cores and a single Open',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      try {
        final hero = probe.ownerTag();
        const ventus = 'VentusOcu:3690X123';
        const friend = 'AmicoOcu:3690Y123';
        final base = probe.snapshot();
        state.currentHpController.text = '5';
        state.schedePersonaggio.addAll(<Map<String, dynamic>>[
          {
            ...base,
            'id': ventus,
            'sheetTag': ventus,
            'nome': 'Ventus',
            'tipoScheda': 'Mostro Boss',
            'monsterBookSourceId': 'ventus',
            'masterSideOverride': 'enemy',
            'currentHp': '2000',
            'derivedMaxHp': 2000,
            'scudo': '0',
            'hpTemp': '0',
            'scudoOculum': '0',
          },
          {
            ...base,
            'id': friend,
            'sheetTag': friend,
            'nome': 'Amico',
            'masterSideOverride': 'ally',
            'currentHp': '121',
            'derivedMaxHp': 360,
          },
        ]);
        final oldCount = (state.masterInitiativeGroups as List).length;
        expect(
          probe.prepareFightCreator(
            assignments: {hero: 'ally', ventus: 'enemy', friend: 'enemy'},
          ),
          isFalse,
        );
        expect(state.masterInitiativeGroups, hasLength(oldCount));
        expect(
          probe.prepareFightCreator(
            assignments: {hero: 'ally', ventus: 'enemy', friend: 'ally'},
          ),
          isTrue,
        );
        final id = state.selectedMasterInitiativeGroupId as String;
        final tokens = (state.masterInitiativeTokens as List)
            .cast<Map<String, dynamic>>();
        Map<String, dynamic> boss() =>
            tokens.singleWhere((t) => t['sheetTag'] == ventus);
        List<Map<String, dynamic>> cores() =>
            tokens.where(isVentusCoreToken).toList();
        expect(cores(), isEmpty);
        expect(probe.summonVentusFifthCore(boss()), isFalse);
        probe.startFight(id);
        expect(probe.isVentusBodyProtected(boss()), isTrue);
        expect(cores(), hasLength(4));
        expect(
          jsonEncode(probe.initiativeSnapshot()),
          isNot(contains('ventusCoreOf')),
        );
        final bossIndex = (state.schedePersonaggio as List).indexWhere(
          (s) => s['sheetTag'] == ventus,
        );
        expect(bossIndex, greaterThanOrEqualTo(0));
        int bodyLife() => readIntValue(state.schedePersonaggio[bossIndex]['currentHp']);
        final originalLife = bodyLife();
        expect(originalLife, greaterThan(0));
        probe.hp(bossIndex);
        expect(bodyLife(), originalLife);
        for (var turn = 0; turn < 4; turn++) {
          probe.turn();
          expect(
            isVentusCoreToken(tokens[state.masterInitiativeActiveIndex as int]),
            isFalse,
          );
        }
        expect(cores().map((t) => t['id']).toSet(), hasLength(4));
        final originals = cores();
        final mapped = (state.localMapTokens as List)
            .cast<Map<String, dynamic>>()
            .where(isVentusCoreToken);
        expect(
          mapped.map((t) => t['sheetTag']).toSet(),
          originals.map((t) => t['sheetTag']).toSet(),
        );
        expect(mapped.every((t) => t['elevationMeters'] > 0), isTrue);
        expect(mapped.map((t) => (t['x'], t['y'])).toSet(), hasLength(4));
        for (final core in originals) {
          expect(core['currentHp'], 161);
          expect(core['maxHp'], 161);
          expect(core['encounterObject'], isTrue);
          expect(probe.ventusTokenCanAct(core), isFalse);
          expect(probe.isVentusBodyProtected(core), isFalse);
          final sheet = (state.schedePersonaggio as List)
              .cast<Map<String, dynamic>>()
              .singleWhere((s) => s['sheetTag'] == core['sheetTag']);
          expect(oculumSheetHpMaximum(sheet), 161);
          expect(sheet['currentHp'], '161');
        }
        final coreIndex = (state.schedePersonaggio as List).indexWhere(
          (s) => s['sheetTag'] == originals.first['sheetTag'],
        );
        probe.hp(coreIndex);
        expect(originals.first['currentHp'], 160);
        originals.first['currentHp'] = 7;
        probe.syncVentusTestLife(originals.first);
        expect(originals.last['currentHp'], 161);
        for (final core in originals) {
          expect(probe.isVentusBodyProtected(boss()), isTrue);
          expect(probe.summonVentusFifthCore(boss()), isFalse);
          expect(cores(), hasLength(4));
          core['currentHp'] = 0;
          core['rewardLastDamageSourceTag'] = hero;
          core['rewardLastDamageRequestId'] = 'attack';
          probe.syncVentusTestLife(core);
          expect(core['status'], 'dead');
          expect(oculumEncounterEnemyKilled(core), isFalse);
          expect(oculumEncounterEnemyCountsForPowerExperience(core), isFalse);
          expect(oculumEncounterFinalKillerTag(core), isEmpty);
          expect(
            oculumSummonExperienceShares(
              enemy: core,
              participantLevels: {hero: 0},
            ),
            isEmpty,
          );
        }
        expect(probe.isVentusBodyProtected(boss()), isFalse);
        final tangibleLife = bodyLife();
        probe.hp(bossIndex);
        expect(bodyLife(), tangibleLife - 1);
        originals.first['currentHp'] = 161;
        probe.syncVentusTestLife(originals.first);
        expect(originals.first['currentHp'], 0);
        expect(probe.isVentusBodyProtected(boss()), isFalse);
        final party = (state.schedePersonaggio as List)
            .cast<Map<String, dynamic>>()
            .singleWhere((s) => s['sheetTag'] == friend);
        party['derivedMaxHp'] = 501;
        party['currentHp'] = '3';
        final lifeBefore = boss()['currentHp'];
        final expected = 50 + oculumSheetHpMaximum(party);
        state.modalitaMaster = false;
        expect(probe.summonVentusFifthCore(boss()), isFalse);
        state.modalitaMaster = true;
        expect(probe.summonVentusFifthCore(boss()), isTrue);
        expect(cores(), hasLength(5));
        expect(cores().last['currentHp'], expected);
        expect(boss()['currentHp'], lifeBefore);
        expect(probe.isVentusBodyProtected(boss()), isTrue);
        expect(probe.summonVentusFifthCore(boss()), isFalse);
        final fifth = cores().last;
        fifth['currentHp'] = 0;
        probe.syncVentusTestLife(fifth);
        expect(probe.isVentusBodyProtected(boss()), isFalse);
        final ids = cores().map((c) => c['id']).toSet();
        probe.recordCurrentEncounter();
        final group = (state.masterInitiativeGroups as List)
            .cast<Map<String, dynamic>>()
            .singleWhere((g) => g['id'] == id);
        final saved = jsonDecode(jsonEncode(group)) as Map<String, dynamic>;
        probe.selectEncounter('encounter_1');
        group
          ..clear()
          ..addAll(saved);
        probe.selectEncounter(id);
        expect(probe.summonVentusFifthCore(boss()), isFalse);
        probe.startFight(id);
        expect(cores().map((c) => c['id']).toSet(), ids);
        expect(cores().every((c) => c['currentHp'] == 0), isTrue);
        expect(probe.isVentusBodyProtected(boss()), isFalse);
      } finally {
        await closeFixture(tester, probe);
      }
    },
  );
}
