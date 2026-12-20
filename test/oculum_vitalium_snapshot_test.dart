import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  testWidgets(
    'A live duplicate Vitalium lot cannot reappear as new stock on save without spending',
    (t) async {
      final (s, p) = await mountFight(t);
      try {
        final stock = s.inventario as List<InventoryItem>;
        final pack = InventoryItem(
          nome: 'Vitalium Grezzo',
          peso: .005,
          quantita: 2,
          note: 'Lotto preesistente',
        );
        final other = InventoryItem.fromJson(pack.toJson());
        final iron = InventoryItem(
          nome: 'Ferro',
          peso: .1,
          quantita: 1,
          note: 'Riferimento non modificato',
        );
        final loose = InventoryItem(
          nome: 'Vitalium Grezzo',
          peso: .003,
          quantita: 1,
          note: 'Sfuso',
          craftData: const {'material': 'vitalium_grezzo', 'grams': 3},
        );
        final protected = InventoryItem.fromJson(pack.toJson())
          ..craftData = {'hidden': true}
          ..note = 'Nascosto';
        stock
          ..clear()
          ..addAll([
            pack,
            other,
            pack,
            iron,
            iron,
            loose,
            loose,
            protected,
            protected,
          ]);
        final before = jsonEncode(stock);
        expect(p.availableArtResource('material:Vitalium Grezzo'), 23);
        final snapshot =
            jsonDecode(jsonEncode(p.snapshot())) as Map<String, dynamic>;
        expect(jsonEncode(stock), before);
        p.load(snapshot);
        expect(p.availableArtResource('material:Vitalium Grezzo'), 23);
        expect(stock.where((i) => i.nome == 'Ferro'), hasLength(2));
        expect(
          stock.where((i) => i.note == 'Lotto preesistente'),
          hasLength(2),
        );
        expect(stock.where((i) => i.note == 'Sfuso'), hasLength(1));
        expect(stock.where((i) => i.note == 'Nascosto'), hasLength(2));
        p.load(p.snapshot());
        expect(p.availableArtResource('material:Vitalium Grezzo'), 23);
      } finally {
        await closeFixture(t, p);
      }
    },
  );
}
