import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

const _unit = 'item:Vitalium Grezzo';
const _grams = 'material:vitalium_grezzo';

Future<void> _pump(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('A mixed Vitalium price never advertises the same lot twice', (
    t,
  ) async {
    final (state, p) = await mountFight(t);
    try {
      final stock = state.inventario as List<InventoryItem>;
      final pack = InventoryItem(
        nome: 'Vitalium Grezzo',
        peso: .005,
        quantita: 1,
        note: 'Prima provetta',
      );
      stock
        ..clear()
        ..addAll([pack, pack]);
      final skill = ArtSkill(
        nome: 'Impacco',
        evo1: 'Recupera Vita.',
        tipiPerLivello: ['[pannello:supporto] Supporto', 'Passiva', 'Passiva'],
        risorseCostoPerLivello: [_unit],
        oculumMinimiPerLivello: [1],
        oculumMassimiPerLivello: [1],
        additionalCostsPerLevel: [
          [OculumSkillCost(resource: _grams, amountExpression: '1')],
        ],
      );
      state.arti
        ..clear()
        ..add(
          CharacterArt(
            nome: 'Pronto soccorso',
            tipo: 'Oculum Art',
            descrizione: '',
            skills: [skill],
            integritaCorrente: 30,
          ),
        );
      p.invalidateDerivedCaches();
      Future<bool> listed() async {
        final opening = p.openCombatActionPanel(
          OculumCombatAbilityRole.support,
        );
        await _pump(t);
        final shown = find
            .text('Impacco · Pronto soccorso')
            .evaluate()
            .isNotEmpty;
        await t.tap(find.text('Chiudi').last);
        await _pump(t);
        await opening;
        return shown;
      }

      Future<bool> canConfirm({bool use = false}) async {
        final cast = p.useArtSkill(0, 0, 1);
        await _pump(t);
        final confirm = find.widgetWithText(FilledButton, 'Conferma');
        final enabled = t.widget<FilledButton>(confirm).onPressed != null;
        if (use) expect(enabled, isTrue);
        await t.tap(use ? confirm : find.text('Annulla').last);
        await _pump(t);
        await cast;
        return enabled;
      }

      final before = jsonEncode(stock);
      expect(p.availableArtResource('$_grams+$_unit'), 0);
      expect([await listed(), await canConfirm()], [false, false]);
      expect(jsonEncode(stock), before);
      final other = InventoryItem.fromJson(pack.toJson());
      stock.add(other);
      expect(p.availableArtResource('$_unit+$_grams'), 1);
      expect(await listed(), isTrue);
      await canConfirm(use: true);
      expect(p.availableArtResource(_grams), 4);
      final reopened = stock
          .map((i) => InventoryItem.fromJson(i.toJson()))
          .toList();
      expect(reopened, hasLength(1));
      expect(oculumAvailableRawVitaliumGrams(reopened.single), 4);
    } finally {
      await closeFixture(t, p);
    }
  });
}
