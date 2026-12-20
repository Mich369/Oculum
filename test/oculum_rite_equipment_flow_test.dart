import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/widgets/oculum_attack_planner.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_protection_wear_test.dart' show prepareProtectionFixture;
import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_rite_path_test.dart' show prepare, choice;

Future<void> _pump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _select(WidgetTester t, String key, String value) async {
  final field = find.byKey(ValueKey('rite-$key'));
  expect(field, findsOneWidget);
  t.widget<DropdownButtonFormField<String>>(field).onChanged!(value);
  await _pump(t);
  expect(t.takeException(), isNull);
}

void main() {
  _testRitePlay();
  testWidgets(
    'A new character selects a Postea weapon on a small screen, then receives it exactly once',
    (tester) async {
      final (state, p) = await mountFight(tester);
      await p.startRiteSheet();
      prepare(state, p);
      p.riteOrigin('umano_postea', 'Cartografo di rovine');
      p.chooseRite(choice(OculumRiteFamily.oculum));
      p.creationDraft['step'] = 1;
      tester.view.physicalSize = const Size(320, 680);
      p.showTutorial();
      await _pump(tester);
      expect(find.byKey(const ValueKey('rite-outfit')), findsOneWidget);
      expect(find.textContaining('Boomerang tracciante'), findsOneWidget);
      expect(find.text('+6 Obser'), findsOneWidget);
      await _select(tester, 'kit-', 'rite_postea_spada');
      await _select(tester, 'piece-weapon', 'shield');
      expect(find.textContaining('Scudo a diaframma ·'), findsOneWidget);
      await _select(tester, 'piece-shield', 'weapon');
      expect(find.textContaining('Spada da breccia ·'), findsOneWidget);
      Navigator.of(
        tester.element(find.byKey(const ValueKey('creation_completion'))),
      ).pop();
      await _pump(tester);
      expect(p.applyCreation(), isTrue, reason: '${state.risultato}');
      final items = state.inventario as List<InventoryItem>;
      expect(items, hasLength(1));
      expect(items.single.elementoDanno, 'Plasma');
      expect(items.single.livelloOggetto, 1);
      expect(items.single.ability!.nome, 'Filo di fusione');
      expect(state.obserController.text, '6');
      items.single
        ..nome = 'Spada personale'
        ..bonusDanno = 47;
      items.single.ability!.forme.first.cooldownStrutturato!.remaining = 2;
      final saved =
          jsonDecode(jsonEncode(p.snapshot())) as Map<String, dynamic>;
      state.schedePersonaggio[state.schedaCorrente] = saved;
      p.load(saved);
      expect(items.single.nome, 'Spada personale');
      expect(items.single.bonusDanno, 47);
      expect(
        items.single.ability!.forme.first.cooldownStrutturato!.remaining,
        2,
      );
      items.clear();
      state.obserController.text = '0';
      prepare(state, p);
      p.riteOrigin('benestante', 'Banchiere');
      expect(p.applyCreation(), isTrue);
      expect(items, isEmpty);
      expect(state.obserController.text, '0');
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Existing characters never receive level gear even by re-opening the Rite',
    (tester) async {
      final (state, p) = await mountFight(tester);
      prepare(state, p);
      p.chooseRite(choice(OculumRiteFamily.martial));
      state.inventario.clear();
      state.obserController.text = '39';
      expect(p.applyCreation(), isTrue, reason: '${state.risultato}');
      expect(state.obserController.text, '39');
      expect(state.inventario, isEmpty);
      expect(p.planarStateSnapshot(), isNot(contains('creationRiteEquipment')));
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'The automatic generator gives a full set and the correct allowance to a level 10 Postea PC',
    (tester) async {
      final (state, p) = await mountFight(tester);
      state.quickSheetNameController.text = 'Lysa';
      state.quickSheetDescriptionController.text =
          'Cartografa delle rovine di Postea';
      state.quickSheetCountController.text = '1';
      state.quickSheetLevelController.text = '10';
      state.quickSheetType = 'Personaggio';
      state.quickSheetAddToInitiative = false;
      await p.generateQuickRiteSheet();
      final items = state.inventario as List<InventoryItem>;
      expect(items, hasLength(3));
      expect(
        items.every((e) => e.equipaggiata && e.livelloOggetto == 10),
        true,
      );
      expect(items.firstWhere((e) => e.arma).elementoDanno, 'Plasma');
      expect(state.obserController.text, '18');
      expect(p.planarStateSnapshot()['creationRiteEquipment']['level'], 10);
      final next = items.firstWhere((e) => e.arma);
      expect(next.ability!.nome, 'Eco di ritorno');
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Compact quick creation updates the live allowance, world and two weapons before applying',
    (tester) async {
      final (state, p) = await mountFight(tester);
      state.quickSheetNameController.text = 'Sarda';
      state.quickSheetDescriptionController.clear();
      state.quickSheetType = 'Personaggio';
      state.quickSheetCountController.text = '1';
      state.quickSheetLevelController.text = '1';
      state.quickSheetAddToInitiative = false;
      tester.view.physicalSize = const Size(390, 844);
      final overlay = showDialog<void>(
        context: tester.element(find.byType(OculumHomePage)),
        builder: (_) =>
            Dialog(child: SingleChildScrollView(child: p.quickRiteEquipment())),
      );
      await _pump(tester);
      expect(find.text('+6 Obser'), findsOneWidget);
      await _select(tester, 'quick-origin-', 'benestante');
      expect(find.text('+6 + 1d50 + 20 Obser'), findsOneWidget);
      await _select(tester, 'quick-origin-benestante', 'artigiano_di_postea');
      expect(find.textContaining('Postea · Livello 1'), findsOneWidget);
      await _select(
        tester,
        'quick-path-Tecnico di innesti',
        'Recuperatore di automi',
      );
      state.quickSheetLevelController.text = '2';
      await _pump(tester);
      await _select(tester, 'second-weapon-', 'Arco');
      expect(find.textContaining('Pugnale cerca-giunti ·'), findsOneWidget);
      expect(find.textContaining('Arco a induzione ·'), findsOneWidget);
      final piece = find.byKey(
        const ValueKey('rite-piece-rite_postea_arco_weapon'),
      );
      await tester.ensureVisible(piece);
      await _pump(tester);
      await tester.tap(piece);
      await _pump(tester);
      expect(find.textContaining('III · 3 Volontà'), findsOneWidget);
      tester.view.physicalSize = const Size(1440, 900);
      await _pump(tester);
      expect(tester.takeException(), isNull);
      Navigator.of(tester.element(piece)).pop();
      await _pump(tester);
      await overlay;
      await p.generateQuickRiteSheet();
      final items = state.inventario as List<InventoryItem>;
      expect(items.map((e) => e.craftData['creationStarterWeapon']), [
        'Pugnale',
        'Arco',
      ]);
      expect(items.every((e) => e.elementoDanno == 'Plasma'), isTrue);
      expect(state.obserController.text, '7');
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'A paid shield skill grants a real shield. Cancelling and re-clicking cannot train twice',
    (tester) async {
      final (state, p) = await mountFight(tester);
      prepareProtectionFixture(state, p);
      final inventory = state.inventario as List<InventoryItem>;
      inventory.clear();
      state.arti.clear();
      state.titoli.clear();
      state.skills.clear();
      state.activeStructuredEffects.clear();
      state.activeConditions.clear();
      state.buffMalusRapidiController.clear();
      state.livelloController.text = '1';
      state.materiaController.text = '20';
      state.currentHpController.text = '16';
      p.setResourceCurrent('materia', 20);
      final runtime =
          state.schedePersonaggio[0]['planarRuntime'] as Map<String, dynamic>;
      final grant = oculumGrantRiteEquipment(
        planarState: runtime,
        inventory: inventory,
        newCharacter: true,
        outfit: oculumRiteOutfit(
          1,
          kitId: 'rite_regni_chakram',
          firstPiece: 'shield',
        ),
        random: Random(1),
      );
      final item = grant.items.single;
      final form = item.ability!.forme.first;
      p.invalidateDerivedCaches();
      state.masterInitiativeActiveIndex = 0;
      state.masterInitiativeTokens.first['actionUsed'] = false;
      p.recordCurrentEncounter();
      expect(p.fightActive(), true);
      expect(oculumRiteEquipmentBlock(runtime, item, form), isNull);
      final shield = int.parse(state.scudoController.text);
      final before = p.visibleResourceCurrent('materia');
      Future<void> use(bool cancel) async {
        final action = p.useEquipment(item, form);
        await _pump(tester);
        expect(
          find.text('Conferma'),
          findsWidgets,
          reason: '${state.risultato}',
        );
        await tester.tap(find.text(cancel ? 'Annulla' : 'Conferma').last);
        await _pump(tester);
        await action;
      }

      await use(true);
      expect(oculumRiteTrainingUses(runtime, item), 0);
      expect(p.visibleResourceCurrent('materia'), before);
      await use(false);
      expect(oculumRiteTrainingUses(runtime, item), 1);
      expect(p.visibleResourceCurrent('materia'), before - 1);
      expect(int.parse(state.scudoController.text), greaterThan(shield));
      expect(form.cooldownStrutturato!.remaining, greaterThan(0));
      await p.useEquipment(item, form);
      expect(find.text('Conferma'), findsNothing);
      expect(oculumRiteTrainingUses(runtime, item), 1);
      expect(p.visibleResourceCurrent('materia'), before - 1);
      await closeFixture(tester, p);
    },
  );
}

void _testRitePlay() {
  testWidgets(
    'A weapon opens the real target planner. Two weapons cannot prime the same strike twice',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final (runtime, items) = _arm(
        state,
        p,
        oculumRiteOutfit(2, weapons: ['Spada', 'Pugnale']),
      );
      final before = p.visibleResourceCurrent('volonta');
      final primary = items.first;
      final secondary = items.last;
      expect(p.canEquip(primary), true);
      expect(p.canEquip(secondary), true);
      final first = primary.ability!.forme.first;
      final action = p.useEquipment(primary, first);
      await _pump(tester);
      expect(find.text('Conferma'), findsWidgets, reason: '${state.risultato}');
      await tester.tap(find.text('Conferma').last);
      await _pump(tester);
      expect(
        find.byType(OculumAttackPlanner),
        findsOneWidget,
        reason: '${state.risultato}',
      );
      Navigator.of(tester.element(find.byType(OculumAttackPlanner))).pop();
      await _pump(tester);
      await action;
      expect(oculumRiteTrainingUses(runtime, primary), 1);
      expect(p.visibleResourceCurrent('volonta'), before - 1);
      expect(
        (state.activeStructuredEffects as List).where(
          (e) => e['type'] == 'danno' && e['mode'] == 'prossima_azione',
        ),
        hasLength(1),
      );
      final otherAction = p.useEquipment(
        secondary,
        secondary.ability!.forme.first,
      );
      await _pump(tester);
      expect(find.text('Conferma'), findsNothing);
      await otherAction;
      expect(p.visibleResourceCurrent('volonta'), before - 1);
      expect(oculumRiteTrainingUses(runtime, secondary), 0);
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'An unequipped item or a copy on cooldown cannot pay. A stale round cannot claim progress',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final (runtime, items) = _arm(
        state,
        p,
        oculumRiteOutfit(1, kitId: 'rite_regni_chakram', firstPiece: 'shield'),
      );
      final item = items.single;
      final form = item.ability!.forme.first;
      final before = p.visibleResourceCurrent('materia');
      item.equipaggiata = false;
      await p.useEquipment(item, form);
      expect(find.text('Conferma'), findsNothing);
      item.equipaggiata = true;
      final copy = InventoryItem.fromJson(
        jsonDecode(jsonEncode(item.toJson())),
      );
      copy.ability!.forme.first.cooldownStrutturato!.activate();
      state.inventario.add(copy);
      await p.useEquipment(item, form);
      expect(find.text('Conferma'), findsNothing);
      state.inventario.remove(copy);
      final action = p.useEquipment(item, form);
      await _pump(tester);
      state.masterInitiativeRound = 9;
      await tester.tap(find.text('Conferma').last);
      await _pump(tester);
      await action;
      expect(oculumRiteTrainingUses(runtime, item), 0);
      expect(p.visibleResourceCurrent('materia'), before);
      expect(form.cooldownStrutturato!.ready, true);
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'A paid coat heals. Replaying a round cannot advance training, distinct rounds reach II',
    (tester) async {
      final (state, p) = await mountFight(tester);
      _arm(
        state,
        p,
        oculumRiteOutfit(1, kitId: 'rite_regni_bastone', firstPiece: 'coat'),
      );
      // Local support changes sheets and restores the caster from the snapshot.
      InventoryItem coat() => (state.inventario as List<InventoryItem>).single;
      final before = p.visibleResourceCurrent('volonta');
      Future<void> chooseSelf() async {
        await _pump(tester);
        expect(find.text('Se stessi'), findsOneWidget);
        await tester.tap(find.byTooltip('Aggiungi destinatario').first);
        await _pump(tester);
        await tester.tap(find.text('Applica supporto'));
        await _pump(tester);
      }

      final rounds = [1, 2, 1, 3, 4, 5];
      for (final (index, round) in rounds.indexed) {
        state.currentHpController.text = '2';
        state.masterInitiativeRound = round;
        state.masterInitiativeActiveIndex = 0;
        state.masterInitiativeTokens.first['actionUsed'] = false;
        final active = coat();
        final action = p.useEquipment(active, active.ability!.forme.first);
        await _pump(tester);
        expect(
          find.text('Conferma'),
          findsWidgets,
          reason: '$index · ${state.risultato}',
        );
        await tester.tap(find.text('Conferma').last);
        await _pump(tester);
        await chooseSelf();
        await action;
        expect(p.currentHp(), greaterThan(2));
        expect(
          oculumRiteTrainingUses(p.planarStateSnapshot(), coat()),
          rounds.take(index + 1).toSet().length,
        );
        for (int i = 0; i < 4; i++) {
          p.tickEquipmentCooldowns();
        }
      }
      expect(p.visibleResourceCurrent('volonta'), before - rounds.length);
      final item = coat();
      final next = item.ability!.forme[1];
      expect(oculumRiteTrainingUses(p.planarStateSnapshot(), item), 5);
      await p.useEquipment(item, next);
      expect(find.text('Conferma'), findsNothing);
      state.livelloController.text = '4';
      state.currentHpController.text = '2';
      state.masterInitiativeRound = 6;
      state.masterInitiativeActiveIndex = 0;
      state.masterInitiativeTokens.first['actionUsed'] = false;
      final nextAction = p.useEquipment(item, next);
      await _pump(tester);
      expect(find.text('Conferma'), findsWidgets, reason: '${state.risultato}');
      await tester.tap(find.text('Conferma').last);
      await _pump(tester);
      await chooseSelf();
      await nextAction;
      expect(p.currentHp(), greaterThan(2));
      expect(oculumRiteTrainingUses(p.planarStateSnapshot(), coat()), 6);
      expect(p.visibleResourceCurrent('volonta'), before - rounds.length - 2);
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'A fresh campaign may roll a new Rite. Old campaign, purse and gear are not changed',
    (tester) async {
      final (state, p) = await mountFight(tester);
      state.campagneOculum.clear();
      state.activeCampaignId = 'a';
      state.campaignNameController.text = 'Prima';
      state.obserController.text = '90';
      state.newCampaignNameController.text = 'Seconda';
      state.inventario.clear();
      await tester.runAsync(() => p.createCampaign());
      final campaign = state.activeCampaignId as String;
      expect(campaign, isNot('a'));
      expect(p.planarStateSnapshot()['creationRitePending'], isTrue);
      prepare(state, p);
      p.generateCreation();
      state.tutorialRaceId = 'mhunan';
      state.tutorialExtraOcuController.text = '0';
      state.tutorialFateId = 'avventura';
      state.tutorialLevelController.text = '2';
      expect(p.applyCreation(), isTrue, reason: '${state.risultato}');
      final origin = p.planarStateSnapshot()['creationStartingObser'] as Map;
      expect(state.obserController.text, '${7 + (origin['amount'] as int)}');
      expect(state.inventario, hasLength(2));
      final first = (state.inventario.first as InventoryItem).nome;
      await tester.runAsync(() => p.switchCampaign('a'));
      expect(state.obserController.text, '90');
      expect(state.inventario, isEmpty);
      expect(p.planarStateSnapshot(), isNot(contains('creationRitePending')));
      await tester.runAsync(() => p.switchCampaign(campaign));
      expect((state.inventario.first as InventoryItem).nome, first);
      expect(p.planarStateSnapshot(), isNot(contains('creationRitePending')));
      expect(p.planarStateSnapshot(), contains('creationRiteEquipment'));
      await closeFixture(tester, p);
    },
  );
  testWidgets('Quick equipment is excluded from NPCs and mod Oculus', (
    tester,
  ) async {
    final (state, p) = await mountFight(tester);
    state.quickSheetType = 'PNG';
    expect(p.quickRiteEquipment(), isA<SizedBox>());
    state.quickSheetType = 'Personaggio';
    state.activeGameMod = 'oculus';
    expect(p.quickRiteEquipment(), isA<SizedBox>());
    await closeFixture(tester, p);
  });
}

(Map<String, dynamic>, List<InventoryItem>) _arm(
  dynamic state,
  OculumPerformanceProbe p,
  OculumRiteOutfit outfit,
) {
  prepareProtectionFixture(state, p);
  final inventory = state.inventario as List<InventoryItem>;
  inventory.clear();
  state.arti.clear();
  state.titoli.clear();
  state.skills.clear();
  state.activeStructuredEffects.clear();
  state.activeConditions.clear();
  state.buffMalusRapidiController.clear();
  state.livelloController.text = '${outfit.kit.level}';
  state.materiaController.text = '20';
  state.volontaController.text = '22';
  state.resilienzaController.text = '25';
  state.currentHpController.text = '16';
  p.setResourceCurrent('materia', 20);
  p.setResourceCurrent('volonta', 22);
  p.setResourceCurrent('resilienza', 25);
  final runtime =
      state.schedePersonaggio[0]['planarRuntime'] as Map<String, dynamic>;
  final grant = oculumGrantRiteEquipment(
    planarState: runtime,
    inventory: inventory,
    newCharacter: true,
    outfit: outfit,
    random: Random(1),
  );
  p.invalidateDerivedCaches();
  state.masterInitiativeActiveIndex = 0;
  state.masterInitiativeTokens.first['actionUsed'] = false;
  p.recordCurrentEncounter();
  expect(p.fightActive(), true);
  return (runtime, grant.items);
}
