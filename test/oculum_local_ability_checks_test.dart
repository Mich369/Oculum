import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';

import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_theme_effects_portrait_test.dart' show mountSheet;

class _Guest extends OculumRealtimeService {
  _Guest()
    : super(
        roomId: 'offline-fixture',
        playerName: 'Invitato',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = 'player';
  }
  @override
  bool get isConnected => true;

  String? user = 'synthetic-guest';

  @override
  String? get authenticatedUserId => user;
}

CharacterSkill _legacy(String name) => CharacterSkill.fromJson({
  'nome': name,
  'tipo': 'Tecnica',
  'costo': '1d6 + 2',
  'cooldown': '3 turni',
  'descrizione': '@danni = ( 2d8  +  3 )',
});

CharacterArt _art(
  String name, {
  bool unlocked = true,
  bool stored = false,
  String type = 'Oculum Art',
  List<ArtSkill>? skills,
}) => CharacterArt(
  nome: name,
  tipo: type,
  descrizione: '@buff  +  2',
  sbloccata: unlocked,
  incorporata: stored,
  skills: skills ?? [],
);

Future<(dynamic, OculumPerformanceProbe)> _page(
  WidgetTester tester, {
  List<CharacterSkill> skills = const [],
  List<CharacterArt>? arts,
}) async {
  final state = await mountSheet(tester, const Size(320, 680));
  final probe = OculumPerformanceProbe(state);
  // The shared fixture edited Volontà on the initial sheet. Its pending
  // autosave must not replace the synthetic sheet bound to this review.
  probe.cancelPendingSave();
  final sheet = probe.snapshot()
    ..['sheetTag'] = 'LOCAL'
    ..['id'] = 'LOCAL';
  state.updateOculumHomeUi(() {
    state.schedePersonaggio
      ..clear()
      ..add(sheet);
    state.schedaCorrente = 0;
    state.modalitaMaster = false;
    state.modalitaDesktop = false;
    state.temiOldSchool = false;
    state.nuovoDesignOculum = 'cattedrale';
    state.arti
      ..clear()
      ..addAll(arts ?? <CharacterArt>[]);
    state.skills
      ..clear()
      ..addAll(skills);
    state.paginaCorrente = arts == null ? 4 : 3;
  });
  await tester.pumpAndSettle();
  expect(state.schedePersonaggio.single, same(sheet));
  return (state, probe);
}

Future<void> _tap(WidgetTester tester, String text) async {
  final target = find.text(text);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

List<String> _clipboard(WidgetTester tester) {
  final writes = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        writes.add(call.arguments['text'] as String);
      }
      return null;
    },
  );
  return writes;
}

void main() {
  testWidgets('la correzione non suggerisce nomi già usati o formule', (
    tester,
  ) async {
    final skill = _legacy('Luce  breve');
    final (state, p) = await _page(
      tester,
      skills: [skill, _legacy('luce breve'), _legacy('A  -  B')],
    );
    try {
      await _tap(tester, 'Revisione');
      expect(find.textContaining('compare anche'), findsOneWidget);
      expect(find.text('Copia proposta'), findsNothing);
      state.skills.removeAt(1);
      skill.nome = 'Luce breve';
      state.activeSheetSummaryRevision.value++;
      await tester.pump();
      expect(find.textContaining('Nessuna anomalia'), findsOneWidget);
    } finally {
      await closeFixture(tester, p);
    }
  });

  testWidgets(
    'un invitato controlla solo la propria scheda locale e la proposta ancora corrente',
    (tester) async {
      final writes = _clipboard(tester);
      final skill = _legacy('Luce  breve');
      final (state, p) = await _page(tester, skills: [skill]);
      try {
        final guest = _Guest();
        state.realtimeService = guest;
        state.onlinePermissionRevision.value++;
        await tester.pump();
        await _tap(tester, 'Revisione');
        final copy = tester
            .widget<TextButton>(
              find.ancestor(
                of: find.text('Copia proposta'),
                matching: find.byWidgetPredicate((w) => w is TextButton),
              ),
            )
            .onPressed!;
        skill.nome = 'Nome già cambiato';
        copy();
        await tester.pumpAndSettle();
        expect(writes, isEmpty);
        expect(find.text('Controlli locali'), findsNothing);
        final sheet = state.schedePersonaggio.first;
        sheet['realtimeSharedSheet'] = true;
        state.onlinePermissionRevision.value++;
        await tester.pump();
        expect(find.text('Revisione'), findsNothing);
        sheet.remove('realtimeSharedSheet');
        sheet['sheetAssignmentOwnerUserId'] = 'another-player';
        state.onlinePermissionRevision.value++;
        await tester.pump();
        expect(find.text('Revisione'), findsNothing);
        sheet['sheetAssignmentOwnerUserId'] = 'synthetic-guest';
        state.onlinePermissionRevision.value++;
        await tester.pump();
        expect(find.text('Revisione'), findsOneWidget);
        sheet.remove('sheetAssignmentOwnerUserId');
        for (final key in [
          'realtimeSourceSheetTag',
          'sheetAssignmentReceipt',
          'activeGameMod',
        ]) {
          sheet[key] = key == 'activeGameMod'
              ? 'oculus'
              : 'assignment-v1:fixture:copy:SHEET:master';
          state.onlinePermissionRevision.value++;
          await tester.pump();
          expect(find.text('Revisione'), findsNothing);
          sheet.remove(key);
        }
        guest.user = null;
        state.onlinePermissionRevision.value++;
        await tester.pump();
        expect(find.text('Revisione'), findsNothing);
        guest.user = 'synthetic-guest';
        guest.authenticatedRole = null;
        state.onlinePermissionRevision.value++;
        await tester.pump();
        expect(find.text('Revisione'), findsNothing);
        expect(writes, isEmpty);
      } finally {
        state.realtimeService = null;
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets(
    'a 320 px la revisione di una Skill storica copia solo il nome richiesto',
    (tester) async {
      final writes = _clipboard(tester);
      final old = _legacy('  Lume  d’oro ');
      final command = _legacy('Tiro  @danni + 2d6');
      final (state, p) = await _page(tester, skills: [old, command]);
      try {
        final original = jsonEncode([old, command]);
        final revision = state.salvataggioMutazioneRevisione;
        expect(find.text('Controlli locali'), findsNothing);
        await _tap(tester, 'Revisione');
        expect(find.text('Controlli locali'), findsOneWidget);
        expect(find.text('Originale'), findsOneWidget);
        expect(find.text('«  Lume  d’oro »'), findsOneWidget);
        expect(find.text('Proposta'), findsOneWidget);
        expect(find.text('«Lume d’oro»'), findsOneWidget);
        expect(writes, isEmpty);
        await _tap(tester, 'Copia proposta');
        expect(writes, ['Lume d’oro']);
        await _tap(tester, 'Chiudi revisione');
        expect(jsonEncode([old, command]), original);
        expect(state.salvataggioMutazioneRevisione, revision);
        expect(tester.takeException(), isNull);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets('Skill e forme omonime, intervalli e ricarica sono solo avvisi', (
    tester,
  ) async {
    final skill = _legacy('Balzo');
    final first = skill.forme.first
      ..nome = 'Scatto'
      ..oculumMinimoUtilizzabile = 8
      ..oculumMassimoUtilizzabile = 5
      ..cooldownStrutturato = OculumAbilityCooldown(amount: 4);
    final second = CharacterSkillForm(
      nome: 'scatto',
      costoStrutturato: OculumSkillCost(additionalCosts: [OculumSkillCost()]),
    );
    skill.forme.addAll([
      second,
      CharacterSkillForm(
        nome: 'Nascosta  qui',
        unlockRequirements: {'level': 99},
      ),
    ]);
    final (_, p) = await _page(tester, skills: [skill, _legacy('balzo')]);
    try {
      await _tap(tester, 'Revisione');
      expect(find.textContaining('compare anche'), findsNWidgets(2));
      expect(find.textContaining('minimo (8)'), findsOneWidget);
      expect(find.textContaining('indica 3 turni'), findsOneWidget);
      expect(find.textContaining('risorse del costo'), findsOneWidget);
      expect(find.text('Copia proposta'), findsNothing);
      expect(first.oculumMinimoUtilizzabile, 8);
      expect(first.cooldownStrutturato!.amount, 4);
      expect(second.costoStrutturato!.additionalCosts, hasLength(1));
      expect(skill.forme.last.nome, 'Nascosta  qui');
      expect(tester.takeException(), isNull);
    } finally {
      await closeFixture(tester, p);
    }
  });

  testWidgets(
    'Art nuove e mostri mantengono Open, dati riservati e livelli non visibili',
    (tester) async {
      final skill = ArtSkill(
        nome: 'Dardo  blu',
        oculumMinimiPerLivello: [7, 8, 2, 11, 13],
        oculumMassimiPerLivello: [5, 5, 0, 1, 1],
        unlockRequirementsPerLevel: [
          {},
          {'level': 99},
        ],
        additionalCostsPerLevel: [
          [OculumSkillCost()],
          [],
          [OculumSkillCost()],
        ],
        cooldownPerLivello: [
          OculumAbilityCooldown(
            amount: 2,
            startsReady: false,
            initialRemaining: 5,
          ),
        ],
      );
      // Loading clamps the initial delay. A subsequent duration edit can
      // temporarily leave it out of range without changing the running timer.
      expect(skill.cooldownPerLivello.first.initialRemaining, 2);
      skill.cooldownPerLivello.first.amount = 1;
      final arts = [
        _art('Arco', skills: [skill]),
        _art('Bloccata  prima', unlocked: false),
        _art('Riposta  seconda', stored: true),
        _art('Mostro  terzo', type: 'Open innata'),
      ];
      final (_, p) = await _page(tester, arts: arts);
      try {
        final before = jsonEncode(arts);
        await _tap(tester, 'Revisione');
        expect(find.text('«Dardo blu»'), findsOneWidget);
        expect(find.textContaining('minimo (7)'), findsOneWidget);
        expect(find.textContaining('supera il massimo'), findsOneWidget);
        expect(find.textContaining('attesa iniziale'), findsOneWidget);
        expect(find.textContaining('risorse del costo'), findsOneWidget);
        expect(skill.cooldownPerLivello.first.initialRemaining, 2);
        expect(skill.cooldownPerLivello.first.remaining, 5);
        expect(find.text('Copia proposta'), findsOneWidget);
        expect(jsonEncode(arts), before);
        expect(tester.takeException(), isNull);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets(
    'un cambio di scheda o campagna o un permesso revocato invalida la copia',
    (tester) async {
      final writes = _clipboard(tester);
      final skill = _legacy('Luce  breve');
      final (state, p) = await _page(tester, skills: [skill]);
      try {
        await _tap(tester, 'Revisione');
        final copy = tester
            .widget<TextButton>(
              find.ancestor(
                of: find.text('Copia proposta'),
                matching: find.byWidgetPredicate((w) => w is TextButton),
              ),
            )
            .onPressed!;
        state.activeCampaignId = 'nuova';
        copy();
        await tester.pumpAndSettle();
        expect(writes, isEmpty);
        expect(find.text('Controlli locali'), findsNothing);
        await _tap(tester, 'Revisione');
        state.schedePersonaggio.add(<String, dynamic>{'sheetTag': 'ALTRO'});
        state.schedaCorrente = 1;
        state.activeSheetSummaryRevision.value++;
        await tester.pump();
        expect(find.text('Controlli locali'), findsNothing);
        state.schedaCorrente = 0;
        final sheet = state.schedePersonaggio.first;
        for (final key in [
          'realtimeRestrictedByMaster',
          'realtimeReadOnlyByMaster',
          'realtimeSharedSheet',
        ]) {
          sheet[key] = true;
          state.onlinePermissionRevision.value++;
          await tester.pump();
          expect(find.text('Revisione'), findsNothing);
          expect(find.text('Copia proposta'), findsNothing);
          sheet.remove(key);
        }
        state.activeGameMod = 'oculus';
        state.activeSheetSummaryRevision.value++;
        await tester.pump();
        expect(find.text('Revisione'), findsNothing);
        expect(writes, isEmpty);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
}
