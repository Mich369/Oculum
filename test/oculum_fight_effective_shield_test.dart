import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  testWidgets(
    'a normal monster keeps its effective shield on and off the active sheet',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      final owner = probe.ownerTag();
      final sheets = state.schedePersonaggio as List;
      const tag = 'FoeOcu:3690FC37';
      final monster = <String, dynamic>{
        ...probe.snapshot(),
        'id': tag,
        'sheetTag': tag,
        'nome': 'Mostro',
        'tipoScheda': 'Mostro',
        'masterSideOverride': 'enemy',
        'livello': '0',
        'grado': '0',
        'scudo': '3',
        'scudoBonusConsumati': 0,
        'scudoOculum': '0',
        'scudoOculumMax': '0',
        'scudoCritico': '0',
        'buffMalusRapidi': '',
        'fortuna': 0,
        'karma': '0',
      }..removeWhere((key, _) => key.startsWith('derived'));
      sheets.add(monster);
      void select(int i) {
        state.schedaCorrente = i;
        probe.load(sheets[i] as Map<String, dynamic>);
        probe.invalidateDerivedCaches();
      }

      void save() {
        sheets[state.schedaCorrente] =
            jsonDecode(jsonEncode(probe.snapshot())) as Map<String, dynamic>;
      }

      state.masterInitiativeGroups.first['fightStarted'] = false;
      expect(
        probe.prepareFightCreator(assignments: {owner: 'ally', tag: 'enemy'}),
        isTrue,
      );
      Map<String, dynamic> enemy() => (state.masterInitiativeTokens as List)
          .cast<Map<String, dynamic>>()
          .singleWhere((t) => t['sheetTag'] == tag);
      expect(
        enemy()['shield'],
        6,
        reason: 'legacy inactive model, manual 3 + automatic 3',
      );
      select(1);
      expect(probe.shieldTotal(), 6);
      final hp = probe.currentHp();
      final pt = probe.totalPower(1);
      for (final HiddenEyeStat stat in state.hiddenEyeStats) {
        if (stat.id == 'resistenza') stat.valore = -100;
        if (stat.id == 'fortuna') stat.unlocked = false;
      }
      await probe.damageResolved(2, bypassDefense: true);
      expect(probe.shieldTotal(), 4);
      expect(probe.currentHp(), hp);
      expect(probe.totalPower(1), pt);
      probe.scostuSyncDeath();
      expect(enemy()['shield'], 4);
      save();
      expect(sheets[1]['scudo'], '3');
      expect(sheets[1]['scudoBonusConsumati'], 2);
      select(0);
      for (var i = 0; i < 2; i++) {
        probe.syncVentusTestLife(enemy());
        expect(
          sheets[1]['scudo'],
          '3',
          reason:
              'a master refresh must not copy the full shield into the manual reserve',
        );
        expect(sheets[1]['scudoBonusConsumati'], 2);
      }
      expect(probe.totalPower(1), pt);
      select(1);
      expect(probe.shieldTotal(), 4);
      await probe.damageResolved(4, bypassDefense: true);
      expect(probe.shieldTotal(), 0);
      expect(probe.currentHp(), hp);
      probe.scostuSyncDeath();
      expect(enemy()['shield'], 0);
      save();
      select(0);
      probe.syncVentusTestLife(enemy());
      select(1);
      expect(probe.shieldTotal(), 0);
      expect(probe.currentHp(), hp);
      await closeFixture(tester, probe);
    },
  );
}
