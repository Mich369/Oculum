import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:oculum/main.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

const _raw = 'Vitalium Grezzo';
InventoryItem _lot(
  int grams, {
  bool material = false,
  int quantity = 1,
  int level = 0,
}) => InventoryItem(
  nome: _raw,
  peso: grams / 1000,
  quantita: quantity,
  note: 'lotto $level',
  livelloOggetto: level,
  craftData: {
    if (material) ...{
      'material': 'vitalium_grezzo',
      'materialLevel': level,
      'grams': grams,
      'active': false,
    },
    'qaLot': 'livello-$level',
  },
);
InventoryItem _target({int quantity = 1}) => InventoryItem(
  nome: 'Arma sintetica',
  peso: 1,
  quantita: quantity,
  note: 'arma',
  arma: true,
);
OculumRecipe _recipe(List<String> grams, {bool personal = true}) =>
    OculumRecipe(
      id: 'qa_vitalium',
      name: 'Forgiatura di prova',
      recipeKind: personal ? 'forge' : 'equipment',
      ingredients: [
        for (final n in grams) OculumRecipeIngredient(name: _raw, grams: n),
      ],
      resultName: 'Arma verde',
      resultDescription: 'solo QA',
      masterNotes: '',
      visibleToPlayers: true,
      createdAt: '',
      updatedAt: '',
      oculumCost: 2,
      forgeTarget: 'weapon',
      personal: personal,
    );
String _state(Iterable<InventoryItem> inventory) =>
    jsonEncode([for (final i in inventory) i.toJson()]);
int _grams(Iterable<InventoryItem> inventory) =>
    oculumRecipeInventoryGrams(inventory)['vitalium grezzo'] ?? 0;
Map _inlay(InventoryItem item) => (item.craftData['materialInlays'] as List)
    .whereType<Map>()
    .where((entry) => entry['material'] == 'vitalium_grezzo')
    .single;
List<InventoryItem> _protected() => [
  _lot(260, material: true)..craftData['hidden'] = true,
  _lot(261)..monsterLoot = {'visible': false},
  _lot(262, material: true)..craftData['active'] = true,
  _lot(263)..equipaggiata = true,
  _lot(264)..arma = true,
  _lot(265)
    ..craftData['materialInlays'] = [
      {'material': 'vitalium_grezzo', 'grams': 500},
    ],
  _lot(266)..nome = 'Vitalium Ridefinito',
];

class _Roll implements Random {
  _Roll(this.natural);
  final int natural;
  @override
  int nextInt(int max) => max == 20 ? natural - 1 : 0;
  @override
  bool nextBool() => false;
  @override
  double nextDouble() => 0;
}

void _images(WidgetTester tester) {
  final blank = img.encodePng(img.Image(width: 2, height: 2, numChannels: 4));
  tester.binding.defaultBinaryMessenger.setMockMessageHandler(
    'flutter/assets',
    (message) async {
      final key = utf8.decode(
        message!.buffer.asUint8List(
          message.offsetInBytes,
          message.lengthInBytes,
        ),
      );
      if (key == 'AssetManifest.bin') {
        return const StandardMessageCodec().encodeMessage(<String, dynamic>{});
      }
      if (key.endsWith('.png')) return ByteData.sublistView(blank);
      return null;
    },
  );
}

void main() {
  test(
    'Scorta disponibile unica, esclusi effetti, oggetti attivi, nascosti e Ridefinito',
    () {
      final eligible = [
        _lot(7),
        _lot(8, material: true)..craftData['grams'] = 9000,
      ];
      final target = _target();
      final items = [...eligible, ..._protected()];
      expect(_grams(items), 15);
      expect(oculumBlacksmithAvailableGrams(items, target, _raw), 15);
    },
  );
  test(
    'Forgia personale su una copia paga grammi misti e conserva i lotti non usati',
    () {
      final target = _target(quantity: 2);
      final reserve = _lot(500, material: true, level: 31);
      final amount = _lot(100, quantity: 3, level: 2);
      final material = _lot(13, material: true, level: 5);
      final protected = [reserve, ..._protected()];
      final before = _state(protected);
      final items = [target, reserve, amount, material, ...protected.skip(1)];
      final recipe = _recipe(['18', '10']);
      expect(
        oculumApplyForgeToItem(items, target, recipe, currentOculum: 2),
        isNull,
      );
      expect(_state(protected), before);
      expect(target.quantita, 1);
      expect(target.craftData.containsKey('materialInlays'), isFalse);
      expect(items.contains(material), isFalse);
      expect(amount.quantita, 2);
      expect(amount.peso, .1);
      expect(_grams(items), 785);
      final forged = items.singleWhere(
        (i) => i.nome == target.nome && !identical(i, target),
      );
      expect(_inlay(forged)['grams'], 28);
      expect(_inlay(forged)['level'], 5);
      expect(
        _inlay(
          InventoryItem.fromJson(
            jsonDecode(jsonEncode(forged.toJson())) as Map<String, dynamic>,
          ),
        )['grams'],
        28,
      );
      final after = _state(items);
      expect(
        oculumApplyForgeToItem(items, forged, recipe, currentOculum: 2),
        isNotNull,
      );
      expect(_state(items), after);
    },
  );
  test(
    'Fabbro combina solo i grammi validi, aggiorna il peso del residuo e rifiuta il riuso',
    () {
      final target = _target(),
          stock = _lot(43, material: true, level: 5),
          dose = _lot(15);
      final protected = _protected(), before = _state(protected);
      final items = [target, stock, dose, ...protected];
      final result = oculumCombineEquipment(
        items,
        target,
        [dose],
        receipt: 'QA',
        ownerPower: 5,
      );
      expect(result, isNotNull);
      expect(_state(protected), before);
      expect(_grams(items), 8);
      expect(_inlay(result!)['grams'], 50);
      expect(stock.craftData['grams'], 8);
      expect(stock.livelloOggetto, 5);
      expect(
        oculumCombineEquipment(
          items,
          result,
          [stock],
          receipt: 'QA',
          ownerPower: 5,
        ),
        isNull,
      );
      expect(_grams(items), 8);
    },
  );
  test(
    'Nessuna spesa con scorte insufficienti, materiale falso, consumato o doppio',
    () {
      final target = _target(),
          dose = _lot(18),
          stock = _lot(31, material: true);
      final protected = _protected();
      final items = [target, dose, stock, ...protected];
      final before = _state(items);
      expect(
        oculumApplyForgeToItem(
          items,
          target,
          _recipe(['20', '30']),
          currentOculum: 2,
        ),
        isNotNull,
      );
      expect(
        oculumCombineEquipment(
          items,
          target,
          [dose],
          receipt: 'x',
          ownerPower: 1,
        ),
        isNull,
      );
      expect(_state(items), before);
      items.add(_lot(15));
      for (final denied in protected.take(6)) {
        expect(
          oculumCombineEquipment(
            items,
            target,
            [denied],
            receipt: 'y',
            ownerPower: 1,
          ),
          isNull,
        );
      }
      expect(
        oculumCombineEquipment(
          items,
          target,
          [dose, stock],
          receipt: 'z',
          ownerPower: 1,
        ),
        isNull,
      );
    },
  );
  test(
    'Il limite di 3 kg si applica al singolo oggetto, anche aggiungendo un grammo',
    () {
      final weapon = _target();
      final stock = _lot(1);
      weapon.craftData = {
        'materialInlays': [
          {'material': 'vitalium_grezzo', 'grams': 2999},
        ],
      };
      oculumEnsureVitaliumInlay(weapon, level: 3);
      final items = [weapon, stock];
      expect(oculumVitaliumInlayHealing(weapon, 12), 4);
      expect(
        oculumApplyForgeToItem(items, weapon, _recipe(['1']), currentOculum: 2),
        isNull,
      );
      expect(oculumVitaliumInlayGrams(weapon), 3000);
      expect(oculumVitaliumInlayHealing(weapon, 12), 6);
      expect(
        weapon.materialAbilities.where(
          (a) => a.forme.any(oculumIsVitaliumInlay),
        ),
        hasLength(1),
      );
      expect(items, [weapon]);
    },
  );
  test(
    'Lotto non utilizzabile per il PG, peso frazionario e falso residuo non pagano la forgia',
    () {
      final weapon = _target(), stock = _lot(49, material: true)..peso = .0499;
      final costly = _lot(3000, level: 31);
      final items = [weapon, stock, costly];
      bool eligible(InventoryItem item) => item.livelloOggetto < 31;
      final before = _state(items);
      expect(
        oculumBlacksmithAvailableGrams(
          items,
          weapon,
          _raw,
          canUseVitalium: eligible,
        ),
        49,
      );
      expect(
        oculumCombineEquipment(
          items,
          weapon,
          [stock],
          receipt: 'QA',
          ownerPower: 1,
          canUseVitalium: eligible,
        ),
        isNull,
      );
      expect(
        oculumApplyForgeToItem(
          items,
          weapon,
          _recipe(['50']),
          currentOculum: 2,
          canUseVitalium: eligible,
        ),
        isNotNull,
      );
      expect(_state(items), before);
    },
  );
  testWidgets(
    'Un lotto che cambia dopo il tiro non viene sostituito di nascosto con quello di livello superiore',
    (tester) async {
      _images(tester);
      final (state, p) = await mountFight(tester);
      state.masterInitiativeGroups.first['fightStarted'] = false;
      state.currentOculumController.text = '9';
      state.proponiFortunaDopoTiro = true;
      state.fortuna = 1;
      state.fatePactUsed = true;
      state.slotMachineRollsEnabled = false;
      state.gradoController.text = '0';
      final reserve = _lot(90, material: true, level: 30);
      final selected = _lot(10);
      final inventory = state.inventario as List<InventoryItem>;
      inventory
        ..clear()
        ..addAll([reserve, selected]);
      p.setSheetRollRandom(natural: _Roll(20));
      final craft = p.craftRecipe(_recipe(['10'], personal: false));
      await tester.pump();
      expect(find.text('Continua senza spendere'), findsOneWidget);
      selected.craftData['hidden'] = true;
      final before = _state(inventory);
      await tester.tap(find.text('Continua senza spendere'));
      await tester.pump(const Duration(milliseconds: 500));
      await craft;
      final after = _state(inventory);
      final oculum = state.currentOculumController.text;
      await closeFixture(tester, p);
      expect(after, before);
      expect(oculum, '9');
    },
  );

  for (final success in [true, false]) {
    testWidgets(
      'Ricetta doppia con lotti misti e ricalcolo dopo il tiro · $success',
      (tester) async {
        _images(tester);
        final (state, p) = await mountFight(tester);
        state.masterInitiativeGroups.first['fightStarted'] = false;
        state.currentOculumController.text = '9';
        state.proponiFortunaDopoTiro = true;
        state.fortuna = 1;
        state.fatePactUsed = true;
        state.slotMachineRollsEnabled = false;
        state.gradoController.text = '0';
        final reserve = _lot(700, material: true, level: 31);
        final protected = [
          reserve,
          ..._protected(),
          _lot(100)..gradoRichiesto = 5,
        ];
        final before = _state(protected);
        final inventory = state.inventario as List<InventoryItem>;
        inventory
          ..clear()
          ..addAll([
            reserve,
            _lot(8, level: 6),
            _lot(8, material: true, level: 1),
            ...protected.skip(1),
          ]);
        p.setSheetRollRandom(natural: _Roll(success ? 20 : 1));
        final craft = p.craftRecipe(
          _recipe(['1', '7'], personal: false),
          quantity: 2,
        );
        await tester.pump();
        if (find.text('Continua senza spendere').evaluate().isNotEmpty) {
          await tester.tap(find.text('Continua senza spendere'));
          await tester.pump(const Duration(milliseconds: 500));
        }
        await craft;
        final result = inventory.where((i) => i.nome == 'Arma verde').toList();
        final remaining = _grams(
          inventory.where((i) => !protected.contains(i)),
        );
        final oculum = state.currentOculumController.text;
        final after = _state(protected);
        await closeFixture(tester, p);
        expect(after, before);
        expect(oculum, '5');
        expect(
          remaining,
          success ? 0 : 12,
          reason: '16 g totali, fallimento al 25% arrotondato una volta',
        );
        expect(result, hasLength(success ? 2 : 0));
        if (success) {
          expect(result.map((i) => _inlay(i)['grams']), [8, 8]);
          expect(result.map((i) => _inlay(i)['level']), [1, 6]);
        }
      },
    );
  }
  test(
    'Il Fabbro addebita esattamente i grammi scelti anche a cavallo dei 3 kg',
    () {
      for (final chosen in [-50, 0, 49, 50, 1999, 2000, 2001, 2101]) {
        final weapon = _target()
          ..craftData = {
            'materialInlays': [
              {'material': 'vitalium_grezzo', 'grams': 1000},
            ],
          };
        final dose = _lot(100, quantity: 19),
            material = _lot(200, material: true);
        final items = [weapon, dose, material];
        final before = _state(items);
        final result = oculumCombineEquipment(
          items,
          weapon,
          [material],
          vitaliumGrams: chosen,
          receipt: 'test',
          ownerPower: 20,
        );
        if (chosen < 50 || chosen > 2100) {
          expect(result, isNull);
          expect(_state(items), before);
          continue;
        }
        expect(result, isNotNull);
        expect(oculumVitaliumInlayGrams(result!), 1000 + chosen);
        expect(oculumVitaliumInlayHealing(result, 12), chosen >= 2000 ? 6 : 4);
        expect(_grams(items), 2100 - chosen);
        expect(result.peso, closeTo(1 + chosen / 1000, .000001));
        expect(oculumBlacksmithDustCost(result), 2);
      }
    },
  );
  testWidgets(
    'Fabbro a 320 px, anteprima dei grammi e pagamento della sola differenza',
    (tester) async {
      _images(tester);
      final (state, p) = await mountFight(tester);
      state.masterInitiativeGroups.first['fightStarted'] = false;
      state.merchantProfiles = <Map<String, dynamic>>[
        {'id': 'qa', 'shopType': 'fabbro'},
      ];
      state.merchantActiveProfileId = 'qa';
      state.merchantIsOpen = true;
      state.ascensionDustController.text = '2';
      state.gradoController.text = '0';
      final weapon = _target()
        ..craftData = {
          'materialInlays': [
            {'material': 'vitalium_grezzo', 'grams': 1000},
          ],
        };
      final inventory = state.inventario as List<InventoryItem>;
      inventory
        ..clear()
        ..addAll([weapon, _lot(100, quantity: 19), _lot(200, material: true)]);
      tester.view.physicalSize = const Size(320, 680);
      await tester.pump();
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(finder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }

      final opened = p.showBlacksmithCombine();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final dialog = find.byType(AlertDialog);
      expect(dialog, findsOneWidget);
      await tap(find.byType(DropdownButtonFormField<InventoryItem>));
      await tap(find.text('Arma sintetica').last);
      final box = find.descendant(
        of: dialog,
        matching: find.byType(CheckboxListTile),
      );
      expect(box, findsOneWidget);
      await tap(box);
      final field = find.descendant(
        of: dialog,
        matching: find.byType(TextFormField),
      );
      final preview = find.byKey(const ValueKey('fabbro-vitalium-preview'));
      String summary() => tester.widget<Text>(preview).data!;
      final confirm = find.descendant(
        of: dialog,
        matching: find.byType(FilledButton),
      );
      expect(summary(), contains('Oculum massimo/3'));
      expect(summary(), contains('50 g'));
      await tap(field);
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetViewInsets);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      for (final invalid in ['49', '2101', '2.1', '-100', '']) {
        await tester.enterText(field, invalid);
        await tester.pump();
        expect(preview, findsNothing);
        expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      }
      await tester.enterText(field, '1999');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(field.hitTestable(), findsOneWidget);
      expect(tester.getRect(field).bottom, lessThanOrEqualTo(400));
      expect(summary(), contains('2,999 kg'));
      expect(summary(), contains('Oculum massimo/3'));
      expect(_grams(inventory), 2100);
      expect(tester.takeException(), isNull);
      tester.view.resetViewInsets();
      await tester.pump(const Duration(milliseconds: 350));
      await tap(find.byKey(const ValueKey('fabbro-vitalium-soglia')));
      expect(summary(), contains('1 kg + 2 kg → 3 kg'));
      expect(summary(), contains('Oculum massimo/2'));
      expect(summary(), contains('Scorta residua · 100 g'));
      expect(summary(), contains('Peso finale · 3 kg'));
      await tap(confirm);
      await opened;
      expect(state.ascensionDustController.text, '1');
      expect(_grams(inventory), 100);
      expect(
        oculumVitaliumInlayGrams(inventory.singleWhere((i) => i.arma)),
        3000,
      );
      expect(tester.takeException(), isNull);
      state.merchantIsOpen = false;
      await closeFixture(tester, p);
    },
  );

  for (final scenario in [
    'already',
    'duringRoll',
    'hiddenAfterRoll',
    'failedOnce',
    'new',
  ]) {
    testWidgets('Forgia personale da dialogo · $scenario', (tester) async {
      _images(tester);
      final (state, p) = await mountFight(tester);
      state.masterInitiativeGroups.first['fightStarted'] = false;
      state.currentOculumController.text = '9';
      state.proponiFortunaDopoTiro = true;
      state.fortuna = 1;
      state.fatePactUsed = true;
      state.slotMachineRollsEnabled = false;
      state.gradoController.text = '0';
      final weapon = _target();
      final stock = _lot(10);
      final recipe = _recipe(['1', '7']);
      if (scenario == 'already') {
        weapon.craftData = {
          'forgedRecipes': [recipe.id],
        };
      }
      final inventory = state.inventario as List<InventoryItem>;
      inventory
        ..clear()
        ..addAll([weapon, stock]);
      p.setSheetRollRandom(natural: _Roll(scenario == 'new' ? 20 : 1));
      final craft = p.applyPersonalForge(recipe);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Arma sintetica').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      if (scenario == 'already') {
        expect(find.text('Continua senza spendere'), findsNothing);
      }
      if (scenario == 'duringRoll') {
        weapon.craftData = {
          'forgedRecipes': [recipe.id],
        };
      }
      if (scenario == 'hiddenAfterRoll') stock.craftData['hidden'] = true;
      final again = find.text('Continua senza spendere');
      if (again.evaluate().isNotEmpty) {
        await tester.tap(again);
        await tester.pump(const Duration(milliseconds: 500));
      }
      await craft;
      final charged = state.currentOculumController.text;
      final left = (stock.peso * 1000).round();
      final effect = oculumVitaliumInlayGrams(weapon);
      await closeFixture(tester, p);
      expect(charged, ['failedOnce', 'new'].contains(scenario) ? '7' : '9');
      expect(
        left,
        scenario == 'new'
            ? 2
            : scenario == 'failedOnce'
            ? 8
            : 10,
      );
      expect(effect, scenario == 'new' ? 8 : 0);
    });
  }
}
