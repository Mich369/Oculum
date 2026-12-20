import 'dart:convert';

import 'package:flutter/material.dart';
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

Future<(dynamic, OculumPerformanceProbe)> _ready(
  WidgetTester t, {
  int matter = 12,
}) async {
  _art(t);
  final (s, p) = await mountFight(t);
  s.gradoController.text = '0';
  s.livelloController.text = '1';
  s.resilienzaController.text = '10';
  s.currentResilienzaController.text = '10';
  s.currentHpController.text = '5';
  s.oculumController.text = '12';
  s.currentOculumController.text = '0';
  s.currentVolontaController.text = '12';
  s.volontaController.text = '12';
  s.currentMateriaController.text = '$matter';
  s.materiaController.text = '$matter';
  s.inventario
    ..clear()
    ..add(p.merchantItem({'kind': 'raw_vitalium'}));
  s.masterInitiativeActiveIndex = 0;
  s.masterInitiativeRound = 2;
  s.masterInitiativeTokens.first.addAll(<String, dynamic>{
    'actionUsed': false,
    'actionTurnRound': 2,
    'fightInstanceId': 'plasma',
  });
  p.recordCurrentEncounter();
  s.masterInitiativeGroups.first['fightStarted'] = true;
  return (s, p);
}

Future<void> _pump(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 350));
  await t.pump();
}

Future<bool> _use(
  WidgetTester t,
  OculumPerformanceProbe p,
  int points, {
  VoidCallback? beforeConfirmation,
}) async {
  final action = p.useVitalium(refined: false);
  await _pump(t);
  await t.enterText(find.byKey(const ValueKey('vitalium-points')), '$points');
  await t.pump();
  beforeConfirmation?.call();
  await t.tap(find.byKey(const ValueKey('vitalium-confirm')));
  await _pump(t);
  return action;
}

Future<void> _menu(
  WidgetTester t,
  dynamic s,
  OculumPerformanceProbe p,
  InventoryItem item,
) async {
  s.referenceSelectedItem = item;
  final nav = Navigator.of(s.context as BuildContext);
  final dialog = showDialog<void>(
    context: s.context as BuildContext,
    builder: (_) =>
        Dialog(child: SizedBox(width: 900, height: 900, child: p.inventory())),
  );
  await _pump(t);
  final chip = find.text('Non equip');
  await t.ensureVisible(chip);
  await _pump(t);
  await t.longPress(chip);
  await _pump(t);
  expect(find.text('Duplica'), findsOneWidget);
  final old = item.craftData['active'] == true;
  final vital = item.craftData['material'] == 'vitalium_grezzo';
  expect(
    find.text('Attiva materiale'),
    vital || old ? findsNothing : findsOneWidget,
  );
  if (old) {
    await t.tap(find.text('Disattiva materiale'));
  } else {
    nav.pop();
  }
  await _pump(t);
  nav.pop();
  await _pump(t);
  await dialog;
}

void main() {
  for (final entry in [(1, 1, 1), (12, 2, 10)]) {
    final (matter, points, left) = entry;
    testWidgets(
      'A zero Oculum il Grezzo usa prima il Plasma, poi Materia ($points Vita)',
      (t) async {
        final (s, p) = await _ready(t, matter: matter);
        try {
          expect(p.rechargeMatter(1, 4).temporary, 2);
          expect(
            p.vitaliumAvailability().maxPoints,
            greaterThanOrEqualTo(points),
          );
          expect(await _use(t, p, points), isTrue);
          expect(s.currentMateriaController.text, '$left');
          expect(p.planarStateSnapshot()['plasmaTemporaryMatter'], 0);
          expect(s.currentVolontaController.text, '${12 - 2 * points}');
          expect(p.currentHp(), 5 + points);
          expect(p.vitaliumAvailability().totalGrams, 100 - 5 * points);
          expect(s.pendingOnlineCombatTurnResourceSpends, hasLength(1));
        } finally {
          await closeFixture(t, p);
        }
      },
    );
  }
  testWidgets('Plasma cambiato durante la conferma, nessun addebito parziale', (
    t,
  ) async {
    final (s, p) = await _ready(t);
    try {
      expect(p.rechargeMatter(1, 4).temporary, 2);
      final max = p.vitaliumAvailability().maxPoints;
      expect(
        await _use(
          t,
          p,
          1,
          beforeConfirmation: () {
            expect(p.spendMatter(2), 2);
            expect(p.vitaliumAvailability().maxPoints, max);
          },
        ),
        isFalse,
      );
      expect(p.planarStateSnapshot()['plasmaTemporaryMatter'], 0);
      expect(s.currentMateriaController.text, '12');
      expect(s.currentVolontaController.text, '12');
      expect(p.currentHp(), 5);
      expect(p.vitaliumAvailability().totalGrams, 100);
      expect(s.pendingOnlineCombatTurnResourceSpends, isEmpty);
      expect(s.masterInitiativeTokens.first['actionUsed'], isFalse);
    } finally {
      await closeFixture(t, p);
    }
  });
  testWidgets(
    'Lo sfuso già attivo si disattiva a mano e non occupa altri slot',
    (t) async {
      final (s, p) = await _ready(t);
      try {
        const data = {
          'material': 'vitalium_grezzo',
          'grams': 17,
          'active': true,
          'lot': 'storico',
        };
        s.inventario
          ..clear()
          ..add(
            InventoryItem(
              nome: 'Vitalium Grezzo',
              peso: .017,
              quantita: 1,
              note: '',
              craftData: data,
            ),
          );
        p.load(p.snapshot());
        final item = s.inventario.single as InventoryItem;
        expect(item.craftData, data);
        expect(p.vitaliumAvailability().totalGrams, 0);
        await _menu(t, s, p, item);
        expect(item.craftData, {...data, 'active': false});
        expect(p.vitaliumAvailability().totalGrams, 17);
        await _menu(t, s, p, item);
        final rock = InventoryItem(
          nome: 'Roccia',
          peso: 2,
          quantita: 1,
          note: '',
          craftData: const {'material': 'roccia'},
        );
        s.inventario.add(rock);
        await _menu(t, s, p, rock);
      } finally {
        await closeFixture(t, p);
      }
    },
  );
}
