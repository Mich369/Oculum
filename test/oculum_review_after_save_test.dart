import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_theme_effects_portrait_test.dart' show mountSheet;

Future<(dynamic, OculumPerformanceProbe)> _openSkills(
  WidgetTester tester,
) async {
  final state = await mountSheet(tester, const Size(320, 680));
  final probe = OculumPerformanceProbe(state);
  // Isolate startup work. The test below runs the actual damage autosave.
  probe.cancelPendingSave();
  final sheet = state.schedePersonaggio.single;
  state.updateOculumHomeUi(() {
    state.modalitaMaster = false;
    state.modalitaDesktop = false;
    state.temiOldSchool = false;
    state.nuovoDesignOculum = 'cattedrale';
    state.dannoOltreDifesa = true;
    state.dannoOltreScudi = true;
    state.skills.add(
      CharacterSkill.fromJson({
        'nome': 'Stella  del guado',
        'tipo': 'Tecnica',
        'costo': '1d6',
        'cooldown': '3 turni',
        'descrizione': 'Una luce sulla riva.',
      }),
    );
    state.paginaCorrente = 4;
  });
  await tester.pumpAndSettle();
  expect(state.schedePersonaggio.single, same(sheet));
  expect(find.text('Revisione'), findsOneWidget);
  return (state, probe);
}

Future<void> _openOnce(WidgetTester tester) async {
  final button = find.text('Revisione');
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
  expect(find.text('Controlli locali'), findsOneWidget);
  expect(find.text('«Stella del guado»'), findsOneWidget);
}

Future<void> _damageAndWaitForSave(
  WidgetTester tester,
  dynamic state,
  OculumPerformanceProbe probe,
) async {
  final previous = state.schedePersonaggio.single;
  final revision = state.salvataggioRevisione as int;
  final permission = probe.permissionScope;
  final tag = state.currentSheetScrollId();
  final hp = probe.currentHp();
  await probe.applyDamageInput('1');
  expect(probe.currentHp(), hp - 1);
  // Advance framework timers, then yield to the filesystem until the
  // revision really was persisted. Do not refresh the review from the test.
  final watch = Stopwatch()..start();
  while (state.salvataggioRevisione <= revision ||
      state.salvataggioInCorso == true) {
    if (watch.elapsed > const Duration(seconds: 30)) {
      fail('Il salvataggio differito non è terminato.');
    }
    await tester.pump(const Duration(milliseconds: 100));
    if (state.salvataggioInCorso == true) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    }
  }
  await tester.pumpAndSettle();
  expect(probe.permissionScope, permission);
  expect(state.currentSheetScrollId(), tag);
  expect(state.schedePersonaggio.single, isNot(same(previous)));
}

void main() {
  testWidgets('dopo un danno salvato basta un tap su Revisione', (
    tester,
  ) async {
    final (state, probe) = await _openSkills(tester);
    try {
      await _damageAndWaitForSave(tester, state, probe);
      await _openOnce(tester);
    } finally {
      await closeFixture(tester, probe);
    }
  });

  testWidgets(
    'il salvataggio revoca la copia precedente e rispetta i nuovi permessi',
    (tester) async {
      final writes = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') writes.add(call.arguments);
          return null;
        },
      );
      final (state, probe) = await _openSkills(tester);
      try {
        await _openOnce(tester);
        final copy = tester
            .widget<TextButton>(
              find.ancestor(
                of: find.text('Copia proposta'),
                matching: find.byWidgetPredicate((w) => w is TextButton),
              ),
            )
            .onPressed!;
        final previous = state.schedePersonaggio.single;
        probe.saveSheet();
        await tester.pumpAndSettle();
        expect(state.schedePersonaggio.single, isNot(same(previous)));
        expect(find.text('Controlli locali'), findsNothing);
        expect(find.text('Copia proposta'), findsNothing);
        copy();
        await tester.pumpAndSettle();
        expect(writes, isEmpty);
        await _openOnce(tester);
        state.schedePersonaggio.single['realtimeRestrictedByMaster'] = true;
        state.onlinePermissionRevision.value++;
        await tester.pumpAndSettle();
        expect(find.text('Revisione'), findsNothing);
        expect(find.text('Controlli locali'), findsNothing);
        expect(find.text('Copia proposta'), findsNothing);
        copy();
        await tester.pumpAndSettle();
        expect(writes, isEmpty);
        expect(tester.takeException(), isNull);
      } finally {
        await closeFixture(tester, probe);
      }
    },
  );
}
