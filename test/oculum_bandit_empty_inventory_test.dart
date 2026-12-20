import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_escape_provoker_test.dart' as fixtures;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  testWidgets('Veterano, zaino vuoto dopo la riapertura di una campagna', (
    tester,
  ) async {
    final (state, p) = await fixtures.mountFight(tester);
    state.inventario
      ..clear()
      ..add(InventoryItem(nome: 'Anello', peso: 1, quantita: 1, note: ''));
    p.saveSheet();
    final reward = <String, dynamic>{
      'id': 'veterano-fight',
      'endedEncounterId': 'encounter_1',
      'scostuSettlements': [
        {'victimTag': p.ownerTag(), 'percent': 100, 'lethal': false},
      ],
    };
    p.encounterRewards([reward]);
    expect(state.inventario, isEmpty);
    p.saveSheet();
    p.loadCampaign(jsonDecode(jsonEncode(p.campaignSnapshot())));
    expect(
      state.inventario,
      isEmpty,
      reason: 'Un pezzo già sottratto non può tornare in una riapertura.',
    );
    await closeFixture(tester, p);
  });

  testWidgets(
    'Un inventario già vuoto non autorizza lo svuotamento di dati salvati',
    (tester) async {
      final (state, p) = await fixtures.mountFight(tester);
      state.inventario
        ..clear()
        ..add(InventoryItem(nome: 'Anello', peso: 1, quantita: 1, note: ''));
      p.saveSheet();
      state.inventario.clear();
      p.encounterRewards([
        {
          'id': 'vuoto',
          'endedEncounterId': 'encounter_1',
          'scostuSettlements': [
            {'victimTag': p.ownerTag(), 'percent': 100, 'lethal': false},
          ],
        },
      ]);
      p.saveSheet();
      p.loadCampaign(jsonDecode(jsonEncode(p.campaignSnapshot())));
      expect(state.inventario.single.nome, 'Anello');
      await closeFixture(tester, p);
    },
  );
}
