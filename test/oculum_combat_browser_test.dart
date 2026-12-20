import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'oculum_theme_effects_portrait_test.dart' show mountSheet;
import 'oculum_october27_resources_test.dart' show closeFixture;

OculumTitle _title(String name, {int cost = 1, int cooldown = 0}) =>
    OculumTitle(
      nome: name,
      tipo: 'Standard',
      ottenimento: '',
      buff: '',
      puntoCieco: '',
      richiede: '',
      skill: 'Difesa +3',
      skillCombatRole: 'difesa',
      skillCost: OculumSkillCost(amountExpression: '$cost'),
      skillCooldown: OculumAbilityCooldown(amount: 4, remaining: cooldown),
      skillEffects: [
        OculumStructuredEffect(type: 'difesa', valueExpression: '3'),
      ],
      equipaggiato: true,
    );

Future<(dynamic, OculumPerformanceProbe)> _setup(
  WidgetTester tester,
  Size size,
) async {
  final dynamic s = await mountSheet(tester, size);
  s.datiCaricati = false;
  final p = OculumPerformanceProbe(s);
  s.schedePersonaggio
    ..clear()
    ..add(p.snapshot())
    ..add(p.snapshot());
  s.schedaCorrente = 0;
  s.activeCampaignId = 'Campagna privata';
  p.ensureSheetTags();
  s.oculumController.text = '20';
  s.currentOculumController.text = '10';
  s.titoli
    ..clear()
    ..add(_title('Volontà di ferro'))
    ..add(_title('Parata d’ombra'));
  s.trattiRazziali.clear();
  s.skills.clear();
  s.arti.clear();
  s.inventario.clear();
  p.invalidateDerivedCaches();
  return (s, p);
}

Future<void> _pump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 480));
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await _pump(tester);
}

Finder get _search => find.byKey(const ValueKey('combat-command-search'));
Future<void> _open(WidgetTester tester, OculumPerformanceProbe p) async {
  // The dialog stays open for user input in the test.
  p.openCombatActionPanel(OculumCombatAbilityRole.defense);
  await _pump(tester);
  expect(_search, findsOneWidget);
  expect(tester.takeException(), isNull);
}

Future<void> _close(WidgetTester tester) =>
    _tap(tester, find.text('Chiudi').last);
void main() {
  for (final size in [const Size(1440, 900), const Size(360, 760)]) {
    testWidgets('Ricerca e preferite di Titolo locali alla scheda a $size', (
      tester,
    ) async {
      final (s, p) = await _setup(tester, size);
      const label = 'Volontà di ferro · Titolo';
      await _open(tester, p);
      await tester.enterText(_search, 'FERRO volonta');
      await _pump(tester);
      expect(find.text(label), findsOneWidget);
      expect(find.textContaining('Parata d’ombra'), findsNothing);
      await _tap(tester, find.byTooltip('Aggiungi $label alle preferite'));
      expect(find.text('Preferite'), findsOneWidget);
      expect(find.text(label), findsOneWidget);
      expect(s.currentOculumController.text, '10');
      expect((s.titoli.first as OculumTitle).skillCooldown!.remaining, 0);
      await _tap(tester, find.byTooltip('Cancella ricerca'));
      expect(find.textContaining('Parata d’ombra'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text(label)).dy,
        lessThan(
          tester
              .getTopLeft(
                find.descendant(
                  of: find.byType(AlertDialog).last,
                  matching: find.text('Tiri e azioni'),
                ),
              )
              .dy,
        ),
      );
      await _close(tester);
      final prefs = await SharedPreferences.getInstance();
      final key = prefs.getKeys().singleWhere(
        (k) => k.startsWith('oculum_combat_stars_v1_'),
      );
      expect(key, isNot(contains(s.schedePersonaggio.first['sheetTag'])));
      expect(key, isNot(contains('Campagna')));
      expect(
        prefs.getStringList(key)!.single,
        matches(RegExp(r'^[\w-]{43}=$')),
      );
      s.schedaCorrente = 1;
      await _open(tester, p);
      expect(find.text('Preferite'), findsNothing);
      await _close(tester);
      s.schedaCorrente = 0;
      await _open(tester, p);
      expect(find.text('Preferite'), findsOneWidget);
      await _tap(tester, find.byTooltip('Rimuovi $label dalle preferite'));
      expect(find.text('Preferite'), findsNothing);
      await _close(tester);
      expect(prefs.containsKey(key), isFalse);
      await closeFixture(tester, p);
    });
  }
  testWidgets(
    'Perché non posso mostra solo costi e CD di abilità sbloccate senza comandi',
    (tester) async {
      final (s, p) = await _setup(tester, const Size(390, 844));
      s.titoli.addAll([
        _title('Recupero del bronzo', cooldown: 3),
        _title('Prezzo del bronzo', cost: 900),
        _title('Mistero del bronzo', cost: 900)
          ..skill = 'Richiede livello 999.',
        _title('Segreto del bronzo', cooldown: 2)
          ..skill = '[Richiede: prova del Master]',
      ]);
      s.inventario.add(
        InventoryItem(
          nome: 'Arma celata',
          equipaggiata: true,
          peso: 1,
          quantita: 1,
          note: '',
          craftData: {'hidden': true},
          ability: oculumEquipmentAbility('Armatura reliquia', 0),
        ),
      );
      await _open(tester, p);
      expect(find.textContaining('Arma celata'), findsNothing);
      await tester.enterText(_search, 'bronzo');
      await _pump(tester);
      expect(find.textContaining('del bronzo'), findsNothing);
      await _tap(tester, find.byKey(const ValueKey('combat-unavailable')));
      final list = find.byKey(const ValueKey('combat-unavailable-list'));
      expect(list, findsOneWidget);
      expect(find.textContaining('Recupero del bronzo'), findsOneWidget);
      expect(find.textContaining('Prezzo del bronzo'), findsOneWidget);
      expect(find.textContaining('Mistero del bronzo'), findsNothing);
      expect(find.textContaining('Segreto del bronzo'), findsNothing);
      expect(find.textContaining('Arma celata'), findsNothing);
      expect(find.textContaining('3 turni'), findsOneWidget);
      expect(find.textContaining('900 Oculum'), findsOneWidget);
      expect(
        find.descendant(of: list, matching: find.byType(OutlinedButton)),
        findsNothing,
      );
      await _tap(tester, find.text('Indietro'));
      expect(s.currentOculumController.text, '10');
      await _close(tester);
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'La scheda condivisa non offre preferite o informazioni sulle Skill',
    (tester) async {
      final (s, p) = await _setup(tester, const Size(390, 844));
      s.schedePersonaggio[s.schedaCorrente]['realtimeSharedSheet'] = true;
      p.openCombatActionPanel(OculumCombatAbilityRole.defense);
      await _pump(tester);
      expect(_search, findsNothing);
      expect(find.textContaining('Volontà di ferro'), findsNothing);
      expect(find.byKey(const ValueKey('combat-unavailable')), findsNothing);
      if (find.text('Chiudi').evaluate().isNotEmpty) await _close(tester);
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'La stella sopravvive al recupero ma non aggira costi, CD o cambio di scheda',
    (tester) async {
      final (s, p) = await _setup(tester, const Size(360, 760));
      const label = 'Volontà di ferro · Titolo';
      final ability = s.titoli.first as OculumTitle;
      ability.skillCost!.amountExpression = '8';
      await _open(tester, p);
      await _tap(tester, find.byTooltip('Dettagli di $label'));
      expect(find.textContaining('Anteprima informativa'), findsOneWidget);
      await _close(tester);
      expect(ability.skillCooldown!.remaining, 0);
      expect(s.currentOculumController.text, '10');
      await _tap(tester, find.byTooltip('Aggiungi $label alle preferite'));
      await _close(tester);
      ability.skillCooldown!.remaining = 3;
      await _open(tester, p);
      expect(find.text('Preferite'), findsNothing);
      expect(find.text(label), findsNothing);
      expect(find.byKey(const ValueKey('combat-unavailable')), findsOneWidget);
      await _close(tester);
      ability.skillCooldown!.remaining = 0;
      s.currentOculumController.text = '0';
      p.invalidateDerivedCaches();
      expect(p.coreStats()['oculum'], lessThan(8));
      await _open(tester, p);
      expect(find.text(label), findsNothing);
      await _close(tester);
      s.currentOculumController.text = '10';
      p.invalidateDerivedCaches();
      await _open(tester, p);
      expect(find.text('Preferite'), findsOneWidget);
      s.schedaCorrente = 1;
      await _tap(tester, find.text(label));
      expect(find.widgetWithText(FilledButton, 'Conferma'), findsNothing);
      expect(s.currentOculumController.text, '10');
      await _close(tester);
      await closeFixture(tester, p);
    },
  );
}
