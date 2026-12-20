import 'dart:convert';

import 'package:image/image.dart' as img;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void _art(WidgetTester tester) {
  final bytes = ByteData.sublistView(
    img.encodePng(img.Image(width: 8, height: 8)),
  );
  tester.binding.defaultBinaryMessenger.setMockMessageHandler(
    'flutter/assets',
    (message) async {
      final name = utf8.decode(
        message!.buffer.asUint8List(
          message.offsetInBytes,
          message.lengthInBytes,
        ),
      );
      if (name == 'AssetManifest.bin') {
        return const StandardMessageCodec().encodeMessage(<String, dynamic>{});
      }
      if (const ['.png', '.webp', '.jpg'].any(name.endsWith)) return bytes;
      return null;
    },
  );
}

const _material = 'material:Vitalium Grezzo';
const _unit = 'item:Vitalium Grezzo';
InventoryItem _raw(
  int grams, {
  int count = 1,
  Map<String, dynamic> data = const {},
}) => InventoryItem(
  nome: 'Vitalium Grezzo',
  peso: grams / 1000,
  quantita: count,
  note: 'Lotto di prova',
  craftData: data,
);

List<InventoryItem> _protected() => [
  _raw(100, data: const {'hidden': true}),
  _raw(100, data: const {'visible': false}),
  _raw(100, data: const {'active': true}),
  _raw(1)..peso = .0009,
  _raw(100, data: const {'materialInlays': []}),
  _raw(100, data: const {'material': 'rame'}),
  _raw(100)..gradoOggetto = 9,
  _raw(100)..equipaggiata = true,
  _raw(100)..nome = 'Vitalium Ridefinito',
  _raw(100)..nome = 'Vitalium Solare',
];

Map<String, dynamic> _requirement(String kind, int grams) => {
  'material': 'vitalium_grezzo',
  'materialGrams': grams,
  'materialKind': kind,
  if (kind == 'consume') 'consumptionKey': 'skill-1',
};

void main() {
  testWidgets('Sblocco e costo vedono solo i grammi reali accessibili al PG', (
    tester,
  ) async {
    _art(tester);
    final (state, p) = await mountFight(tester);
    try {
      state.gradoController.text = '1';
      final stock = state.inventario as List<InventoryItem>;
      final loose = _raw(
        3,
        data: const {'material': 'vitalium_grezzo', 'grams': 500},
      );
      stock
        ..clear()
        ..addAll([_raw(1), loose, ..._protected()]);
      final before = jsonEncode(stock);
      expect(p.requirementsMet(_requirement('possess', 4)), isTrue);
      expect(p.requirementsMet(_requirement('possess', 5)), isFalse);
      expect(p.availableArtResource(_material), 4);
      expect(p.availableArtResource('material:vitalium_grezzo'), 4);
      expect(p.availableArtResource('material:Vitalium'), 0);
      expect(p.availableArtResource(_unit), 2);
      expect(p.progressionConsume(_requirement('consume', 5)), isFalse);
      expect(p.requirementsMet(_requirement('consume', 5)), isFalse);
      expect(p.spendArtResource(_material, 5), 0);
      expect(jsonEncode(stock), before);
      expect(p.spendArtResource(_material, 2), 2);
      expect(loose.craftData['grams'], 1);
      expect(p.availableArtResource(_material), 2);
      expect(p.requirementsMet(_requirement('possess', 3)), isFalse);
    } finally {
      await closeFixture(tester, p);
    }
  });

  testWidgets(
    'Raccolta e ricevute restano separate, consumo unico tra lotti e confezioni',
    (tester) async {
      _art(tester);
      final (state, p) = await mountFight(tester);
      try {
        final stock = state.inventario as List<InventoryItem>;
        stock
          ..clear()
          ..addAll([
            _raw(7, data: const {'material': 'vitalium_grezzo', 'grams': 2}),
            _raw(100, count: 3),
          ]);
        final pay = _requirement('consume', 12);
        final collect = _requirement('collect', 12);
        expect(p.requirementsMet(collect), isFalse);
        expect(p.requirementsMet(pay), isFalse);
        expect(p.progressionConsume(pay), isTrue);
        expect(stock.map((i) => i.quantita), [1, 2]);
        expect(stock.map(oculumAvailableRawVitaliumGrams), [95, 200]);
        expect(stock.first.note, 'Lotto di prova');
        expect(p.availableArtResource(_material), 295);
        expect(p.requirementsMet(collect), isFalse);
        p.progressionCollect('Vitalium Grezzo', 12, 'raccolta-1');
        p.load(p.snapshot());
        expect(p.requirementsMet(collect), isTrue);
        expect(p.requirementsMet(pay), isTrue);
        expect(p.progressionConsume(pay), isTrue);
        expect(p.availableArtResource(_material), 295);
        expect(p.spendArtResource(_material, 5), 5);
        expect(p.availableArtResource(_material), 290);
        expect(p.requirementsMet(_requirement('possess', 291)), isFalse);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets('A combined Vitalium cost has the same maximum in both orders', (
    tester,
  ) async {
    _art(tester);
    final (state, p) = await mountFight(tester);
    try {
      final stock = state.inventario as List<InventoryItem>;
      for (final key in ['$_unit+$_material', '$_material+$_unit']) {
        for (final units in [1, 2, 3]) {
          stock
            ..clear()
            ..add(_raw(100, count: units));
          final before = jsonEncode(stock);
          expect(p.availableArtResource(key), units - 1);
          expect(p.spendArtResource(key, units), 0);
          expect(jsonEncode(stock), before);
          expect(p.spendArtResource(key, units - 1), units - 1);
          expect(p.availableArtResource(_material), 100 - (units - 1));
        }
      }
    } finally {
      await closeFixture(tester, p);
    }
  });

  testWidgets('A unit cost does not recreate a shared lot on reopening', (
    tester,
  ) async {
    _art(tester);
    final (state, p) = await mountFight(tester);
    try {
      final stock = state.inventario as List<InventoryItem>;
      final pack = _raw(100, count: 2);
      stock
        ..clear()
        ..addAll([pack, pack]);
      expect(p.availableArtResource(_unit), 2);
      expect(p.spendArtResource(_unit, 1), 1);
      expect(p.availableArtResource(_material), 100);
      final persisted = stock
          .map((i) => InventoryItem.fromJson(i.toJson()))
          .toList();
      stock
        ..clear()
        ..addAll(persisted);
      expect(p.availableArtResource(_material), 100);
      expect(p.availableArtResource(_unit), 1);
    } finally {
      await closeFixture(tester, p);
    }
  });

  testWidgets(
    'Una singola scorta non paga sia le unità sia i grammi della stessa Skill',
    (tester) async {
      _art(tester);
      final (state, p) = await mountFight(tester);
      try {
        state.gradoController.text = '1';
        final stock = state.inventario as List<InventoryItem>;
        final locked = _protected();
        final saved = jsonEncode(locked);
        stock
          ..clear()
          ..addAll([_raw(100, count: 2), ...locked]);
        final before = jsonEncode(stock);
        for (final payment in [
          {_unit: 1, _material: 101},
          {'$_unit+$_material': 1, _material: 100},
          {_material: 101, _unit: 1},
        ]) {
          expect(p.payArtResources(payment), isFalse);
          expect(jsonEncode(stock), before);
        }
        expect(p.payArtResources({_material: 99, _unit: 1}), isTrue);
        expect(p.availableArtResource(_material), 1);
        expect(p.spendArtResource(_material, 1), 1);
        expect(jsonEncode(stock), saved);
        expect(p.spendArtResource(_unit, 1), 0);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
}
