import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

class _SuccessfulCraftRoll implements Random {
  @override
  int nextInt(int maximum) => maximum == 20 ? 19 : 0;

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0;
}

const _recipe = OculumRecipe(
  id: 'qa_confirm_crafting',
  name: 'Ricetta di verifica',
  ingredients: [OculumRecipeIngredient(name: 'Materiale QA', grams: '100')],
  resultName: 'Oggetto QA creato',
  resultDescription: '',
  masterNotes: '',
  visibleToPlayers: true,
  createdAt: '',
  updatedAt: '',
  resultGrams: '100',
  oculumCost: 3,
);

void main() {
  for (final invalid in ['NaN', 'Infinity', '1e999', '1e307', '0.0000001']) {
    testWidgets('material amount rejects $invalid without throwing', (
      tester,
    ) async {
      final (state, probe) = await mountFight(tester);
      final capacity = state.presaMaterialiGrammi;
      final request = probe.requestMaterialWeight();
      await tester.pump();
      final dialog = find.byType(AlertDialog);
      await tester.enterText(
        find.descendant(of: dialog, matching: find.byType(TextField)),
        invalid,
      );
      await tester.tap(
        find.descendant(of: dialog, matching: find.text('Conferma')),
      );
      await tester.pump();
      final error = tester.takeException();
      final dialogStayedOpen = dialog.evaluate().isNotEmpty;
      if (dialogStayedOpen) {
        await tester.tap(
          find.descendant(of: dialog, matching: find.text('Annulla')),
        );
      }
      await tester.pump(const Duration(milliseconds: 350));
      final result = await request;
      final capacityAfter = state.presaMaterialiGrammi;
      await closeFixture(tester, probe);
      expect(error, isNull, reason: 'Invalid input must show validation only.');
      expect(dialogStayedOpen, isTrue);
      expect(result, isNull);
      expect(capacityAfter, capacity);
    });
  }

  for (final changed in ['materials', 'oculum', 'sheet', 'campaign']) {
    testWidgets(
      'crafting preserves inventory after $changed changes mid-roll',
      (tester) async {
        final (state, probe) = await mountFight(tester);
        state.masterInitiativeGroups.first['fightStarted'] = false;
        state.currentOculumController.text = '10';
        state.proponiFortunaDopoTiro = true;
        state.fortuna = 1;
        state.fatePactUsed = true;
        state.slotMachineRollsEnabled = false;
        final ingredient = InventoryItem(
          nome: 'Materiale QA',
          peso: .1,
          quantita: 1,
          note: 'Materiale isolato per la prova.',
        );
        state.inventario
          ..clear()
          ..add(ingredient);
        probe.setSheetRollRandom(natural: _SuccessfulCraftRoll());
        final originalCampaign = state.activeCampaignId;
        final craft = probe.craftRecipe(_recipe);
        await tester.pump();
        expect(find.text('Continua senza spendere'), findsOneWidget);

        switch (changed) {
          case 'materials':
            state.inventario.remove(ingredient);
          case 'oculum':
            state.currentOculumController.text = '0';
          case 'sheet':
            final other = probe.snapshot()
              ..['id'] = 'OTHER-CRAFT-SHEET'
              ..['sheetTag'] = 'OTHER-CRAFT-SHEET';
            state.schedePersonaggio.add(other);
            state.schedaCorrente = state.schedePersonaggio.length - 1;
            probe.load(other);
          case 'campaign':
            state.activeCampaignId = 'OTHER-CRAFT-CAMPAIGN';
        }
        final remaining = (state.inventario as List<InventoryItem>)
            .map((item) => item.toJson())
            .toList();
        final oculumBeforeConfirm = state.currentOculumController.text;
        await tester.tap(find.text('Continua senza spendere'));
        await tester.pump(const Duration(milliseconds: 350));
        await craft;
        final after = (state.inventario as List<InventoryItem>)
            .map((item) => item.toJson())
            .toList();
        final oculumAfter = state.currentOculumController.text;
        state.activeCampaignId = originalCampaign;
        await closeFixture(tester, probe);
        expect(
          after,
          remaining,
          reason: 'Cancelled crafting cannot create or consume items.',
        );
        expect(oculumAfter, oculumBeforeConfirm);
      },
    );
  }

  testWidgets('confirmed crafting pays once and creates one requested item', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    state.masterInitiativeGroups.first['fightStarted'] = false;
    state.currentOculumController.text = '10';
    state.proponiFortunaDopoTiro = true;
    state.fortuna = 1;
    state.slotMachineRollsEnabled = false;
    final ingredient = InventoryItem(
      nome: 'Materiale QA',
      peso: .25,
      quantita: 1,
      note: 'Materiale isolato per la prova.',
    );
    state.inventario
      ..clear()
      ..add(ingredient);
    probe.setSheetRollRandom(natural: _SuccessfulCraftRoll());
    final craft = probe.craftRecipe(_recipe);
    await tester.pump();
    await tester.tap(find.text('Continua senza spendere'));
    await tester.pump(const Duration(milliseconds: 350));
    await craft;
    final inventory = state.inventario as List<InventoryItem>;
    final output = inventory.where((item) => item.nome == _recipe.resultName);
    expect(output, hasLength(1));
    expect(output.single.quantita, 1);
    expect(ingredient.quantita, 1);
    expect(ingredient.peso, closeTo(.15, .000001));
    expect(state.currentOculumController.text, '7');
    await closeFixture(tester, probe);
  });
}
