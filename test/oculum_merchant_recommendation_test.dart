import 'package:flutter_test/flutter_test.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  testWidgets('merchant shows a localized base stat and equipped bonus', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    state.linguaInglese = false;
    state.materiaController.text = '0';
    state.volontaController.text = '4';
    state.oculumController.text = '0';
    const offer = {
      'statBonuses': {'volonta': 2, 'materia': 1},
    };
    expect(
      probe.shopRecommendation(offer),
      "Consigliato. Materia parte da 0 e guadagna +1 con l'oggetto equipaggiato.\n",
    );
    state.materiaController.text = '7';
    expect(
      probe.shopRecommendation(offer),
      "Consigliato. Volontà parte da 4 e guadagna +2 con l'oggetto equipaggiato.\n",
    );
    state.linguaInglese = true;
    expect(
      probe.shopRecommendation(offer),
      'Recommended. Will starts at 4 and gains +2 while the item is equipped.\n',
    );
    // Imported stock may carry custom bonuses. Keep them in the offer, but
    // never relabel an unrecognized key as the character's Oculum stat.
    final imported = {
      'statBonuses': {'volonta': 2, 'fortuna': 3},
    };
    expect(
      probe.shopRecommendation(imported),
      'Recommended. Will starts at 4 and gains +2 while the item is equipped.\n',
    );
    expect(imported['statBonuses'], {'volonta': 2, 'fortuna': 3});
    expect(
      probe.shopRecommendation({
        'statBonuses': {'oculum': 1},
      }),
      isEmpty,
    );
    expect(state.materiaController.text, '7');
    expect(state.volontaController.text, '4');
    await closeFixture(tester, probe);
  });
}
