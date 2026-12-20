import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

InventoryItem _pack(double grams, {int count = 1, bool loose = false}) =>
    InventoryItem(
      nome: 'Vitalium Grezzo',
      quantita: count,
      peso: grams / 1000,
      note: loose ? 'Raccolta' : 'Naturalista',
      craftData: {
        if (loose) ...{
          'material': 'vitalium_grezzo',
          'materialLevel': 7,
          'grams': 999999, // Historic stale estimate, never spendable mass.
        },
        'lot': loose ? 'B' : 'A',
      },
    );

int _available(List<InventoryItem> inventory) =>
    inventory.fold(0, (sum, lot) => sum + oculumAvailableRawVitaliumGrams(lot));

void main() {
  test(
    'Load old packs and measured material without reviving depleted lots',
    () {
      final old = {'nome': 'Vitalium Grezzo', 'quantita': 2};
      final loose = {
        ...old,
        'craftData': {'material': 'vitalium_grezzo', 'grams': 4},
      };
      expect(_available([InventoryItem.fromJson(old)]), 200);
      expect(_available([InventoryItem.fromJson(loose)]), 8);
      for (final fields in [old, loose]) {
        for (final value in [0, -1, 'bad', null]) {
          final item = InventoryItem.fromJson({...fields, 'peso': value});
          final saved = InventoryItem.fromJson(item.toJson());
          expect(_available([item, saved]), 0);
        }
      }
      expect(
        _available([
          InventoryItem.fromJson({...loose, 'peso': .001}),
        ]),
        2,
      );
    },
  );

  test('One pool conserves every gram and lot after saving and reopening', () {
    for (final looseFirst in [true, false]) {
      for (final unit in [3, 5, 9, 15, 33, 100, 301]) {
        final total = 3 * unit + 23;
        for (final amount in {1, 5, unit, total ~/ 2, total - 1, total}) {
          final a = _pack(unit.toDouble(), count: 3),
              b = _pack(23, loose: true);
          final inventory = [a, b];
          expect(_available(inventory), total);
          oculumSpendRawVitaliumGrams(
            inventory,
            looseFirst ? [b, a] : [a, b],
            amount,
          );
          final reopened = inventory
              .map(
                (item) => InventoryItem.fromJson(
                  jsonDecode(jsonEncode(item.toJson())) as Map<String, dynamic>,
                ),
              )
              .toList();
          expect(_available(reopened), total - amount);
          for (final item in reopened) {
            expect(item.quantita, greaterThan(0));
            expect(item.peso, greaterThan(0));
            if (item.note == 'Raccolta') {
              expect(item.craftData['lot'], 'B');
              expect(item.craftData['materialLevel'], 7);
            } else {
              expect(item.note, 'Naturalista');
              expect(item.craftData['lot'], 'A');
            }
          }
        }
      }
    }
  });

  test('An alias cannot survive a payment or duplicate a saved remainder', () {
    for (final cost in [5, 10]) {
      final a = _pack(10),
          b = _pack(10),
          other = InventoryItem(
            nome: 'Ferro',
            quantita: 1,
            peso: 0.1,
            note: '',
          );
      final inventory = [a, b, a, other, other];
      oculumSpendRawVitaliumGrams(inventory, [a], cost);
      expect(_available(inventory), 20 - cost);
      expect(inventory.where((i) => identical(i, other)), hasLength(2));
      expect(inventory.where((i) => identical(i, b)), hasLength(1));
      expect(
        _available([
          for (final i in inventory) InventoryItem.fromJson(i.toJson()),
        ]),
        20 - cost,
      );
    }
  });

  test(
    'Splitting a legacy pack with fractional grams cannot strand a gram',
    () {
      final lot = _pack(3.75, count: 4);
      final inventory = [lot];
      expect(_available(inventory), 15);
      for (final remaining in [10, 5, 0]) {
        oculumSpendRawVitaliumGrams(inventory, inventory, 5);
        final reloaded = inventory
            .map((x) => InventoryItem.fromJson(x.toJson()))
            .toList();
        expect(_available(reloaded), remaining);
        expect(
          reloaded.fold<double>(0, (n, v) => n + v.quantita * v.peso * 1000),
          closeTo(remaining, 1e-8),
        );
      }
    },
  );

  test('Payment is atomic for incorrect, duplicate or blocked lots', () {
    final a = _pack(12), b = _pack(7, loose: true);
    final hidden = _pack(80)..craftData['hidden'] = true;
    final forged = _pack(100)
      ..craftData['materialInlays'] = [
        {'material': 'vitalium_grezzo'},
      ];
    final inventory = [a, b, hidden, forged];
    String snapshot() => jsonEncode(inventory.map((x) => x.toJson()).toList());
    final original = snapshot();
    expect(_available(inventory), 19);
    for (final stock in [
      [a, a],
      [b, _pack(300)],
      [a, hidden],
      [a, forged],
      [a, b],
    ]) {
      expect(
        () => oculumSpendRawVitaliumGrams(inventory, stock, 20),
        throwsStateError,
      );
      expect(snapshot(), original);
    }
    expect(
      () => oculumSpendRawVitaliumGrams(inventory, [a], -1),
      throwsArgumentError,
    );
    oculumSpendRawVitaliumGrams(inventory, [a], 0);
    expect(snapshot(), original);
  });

  test(
    'An incomplete gram does not fund healing or disappear while spending',
    () {
      final partial = _pack(4.9);
      final inventory = [partial];
      expect(_available(inventory), 4);
      expect(
        () => oculumSpendRawVitaliumGrams(inventory, inventory, 5),
        throwsStateError,
      );
      oculumSpendRawVitaliumGrams(inventory, inventory, 4);
      expect(inventory.single.peso, closeTo(.0009, 1e-10));
      expect(_available(inventory), 0);
    },
  );

  test('A hidden, equipped, active or invalid item is never loose stock', () {
    final cases = [
      _pack(50)..equipaggiata = true,
      _pack(50)..arma = true,
      _pack(50)..craftData['active'] = true,
      _pack(50)..craftData['visible'] = false,
      _pack(50)..craftData['rpgConsumable'] = <String, dynamic>{},
      _pack(50)..nome = 'Vitalium Ridefinito',
      _pack(50, count: 0),
      _pack(-1),
      _pack(double.infinity),
      _pack(double.nan),
    ];
    expect(_available(cases), 0);
  });
}
