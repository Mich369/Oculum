import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/widgets/oculum_attack_planner.dart';
import 'package:oculum/fight/stage.dart';
import 'oculum_eiva_integration_test.dart' show openEivaForTest;
import 'oculum_october27_resources_test.dart' show closeFixture;

typedef _View = ({
  dynamic state,
  OculumPerformanceProbe p,
  String tag,
  String encounter,
  bool guest,
  Map<String, dynamic> group,
  Map<String, dynamic> hero,
});

Finder _key(String value) => find.byKey(ValueKey(value));
Finder get _raw => _key('fight-vitalium-raw');
Finder get _refined => _key('fight-vitalium-refined');
Finder get _confirm => _key('vitalium-confirm');
Finder get _points => _key('vitalium-points');

Future<void> _pump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 410));
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  expect(f, findsOneWidget);
  await tester.ensureVisible(f);
  await tester.pump();
  expect(f.hitTestable(), findsOneWidget);
  await tester.tap(f);
  await _pump(tester);
}

Future<_View> _open(
  WidgetTester tester, {
  required bool guest,
  bool acting = true,
}) async {
  final (s, rawProbe, tag, encounter, local, roster, shared) =
      await openEivaForTest(tester, guest, campaignId: 'qa-eiva-role');
  final p = rawProbe as OculumPerformanceProbe;
  final group = guest ? shared : local;
  final hero =
      (guest ? (shared['tokens'] as List).first : roster.first)
          as Map<String, dynamic>;
  if (guest) tester.view.physicalSize = const Size(360, 740);
  s.updateOculumHomeUi(() {
    s.gradoController.text = '0';
    s.resilienzaController.text = '10';
    s.currentResilienzaController.text = '10';
    s.currentHpController.text = '5';
    s.oculumController.text = '12';
    s.currentOculumController.text = '10';
    s.volontaController.text = '12';
    s.currentVolontaController.text = '12';
    s.materiaController.text = '12';
    s.currentMateriaController.text = '12';
    s.inventario
      ..clear()
      ..addAll([
        p.merchantItem({'kind': 'raw_vitalium'})..quantita = 3,
        p.merchantItem({'kind': 'refined_vitalium'})..quantita = 2,
      ]);
    s.titoli
      ..clear()
      ..addAll([
        for (final name in ['Patto di bronzo', 'Secondo sigillo'])
          OculumTitle(
            nome: name,
            tipo: 'Standard',
            ottenimento: '',
            buff: '',
            puntoCieco: '',
            richiede: '',
            equipaggiato: true,
            skill: 'Difesa +3',
            skillCombatRole: 'difesa',
            skillEffects: [
              OculumStructuredEffect(type: 'difesa', valueExpression: '3'),
            ],
            skillCost: OculumSkillCost(amountExpression: '2'),
            skillCooldown: OculumAbilityCooldown(
              amount: 4,
              remaining: name == 'Secondo sigillo' ? 2 : 0,
            ),
          ),
      ]);
    final active = acting ? 0 : 1;
    group['round'] = 2;
    group['activeIndex'] = active;
    if (!guest) {
      s.masterInitiativeActiveIndex = active;
      s.masterInitiativeRound = 2;
    }
    hero.addAll(<String, dynamic>{
      'actionUsed': false,
      'actionTurnRound': 2,
      'reactionPoolRound': 2,
      'reactionPoolInitialized': true,
      'reactionNormalFirstRoundLocked': false,
      'reactionUsed': 0,
      'reactionUsedRound': 2,
      'reactionMax': 1,
      'reactionFastUsed': 0,
      'reactionFastMax': 1,
    });
    p.invalidateDerivedCaches();
  });
  s.notifyActiveSheetSummaryChanged();
  await _pump(tester);
  expect(find.byType(EivaStage), findsOneWidget);
  final availability = p.vitaliumAvailability(encounterId: encounter);
  expect(availability.canRaw, isTrue, reason: availability.toString());
  expect(availability.canRefined, isTrue, reason: availability.toString());
  expect(availability.turnCost, acting ? '1 Azione' : '1 Reazione normale');
  return (
    state: s,
    p: p,
    tag: tag,
    encounter: encounter,
    guest: guest,
    group: group,
    hero: hero,
  );
}

Future<void> _close(WidgetTester tester, _View v) async {
  if (v.guest) v.state.realtimeService = null;
  await closeFixture(tester, v.p);
}

Future<void> _role(WidgetTester tester, String role) async {
  await _tap(tester, _key('eiva_actions'));
  await _tap(tester, _key('eiva_role_$role'));
  await _pump(tester);
  expect(find.byType(BottomSheet), findsNothing);
  expect(_key('combat-command-search'), findsOneWidget);
  expect(tester.takeException(), isNull);
}

void _checkBoth() {
  expect(_raw, findsOneWidget);
  expect(_refined, findsOneWidget);
  expect(find.textContaining('Vitalium Grezzo'), findsOneWidget);
  expect(find.textContaining('Vitalium Ridefinito'), findsOneWidget);
}

enum _SkillScenario {
  normal('usa una sola Reazione e 2 Oculum'),
  changed('si chiude cambiando Fight'),
  confirmDuringChange('annulla la spesa se il Fight cambia al tocco'),
  options('chiude la scelta della modalità al cambio di Fight');

  const _SkillScenario(this.label);
  final String label;
}

void main() {
  testWidgets(
    'KO · un comando di difesa già aperto non genera un tiro dopo la caduta',
    (tester) async {
      final v = await _open(tester, guest: true, acting: false);
      _incoming(v);
      await _pump(tester);
      await _tap(tester, _key('eiva_actions'));
      final stale = tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'CM').first,
          )
          .onPressed!;
      _fall(v, 'downed');
      v.hero['pendingReactionRollBonus'] = 9;
      v.state.onlineCombatRequests['impact-1']['attack'] = 1;
      final before = v.state.dadoOverlaySpinSeed;
      stale();
      await _pump(tester);
      await _pump(tester);
      expect(v.hero['pendingReactionRollBonus'], 9);
      expect(v.state.dadoOverlaySpinSeed, before);
      expect(v.state.onlineCombatRequests['impact-1']['defenseHelp'], isNull);
      expect(v.state.onlineCombatRequests['impact-1']['firstDefense'], isNull);
      expect(v.state.onlineCombatRequests['impact-1']['defense'], isNull);
      expect(v.hero['reactionUsed'], 0);
      expect(v.state.appliedOnlineCombatTurnResourceSpendIds, isEmpty);
      expect(tester.takeException(), isNull);
      await _close(tester, v);
    },
  );

  for (final status in ['downed', 'dead', 'fled', 'hpOnly']) {
    testWidgets(
      'KO · il Master gestisce il partecipante senza agire per $status',
      (tester) async {
        final v = await _open(tester, guest: false);
        final ticket = _oldCounter(v);
        _fall(v, status);
        await _pump(tester);
        expect(find.byType(EivaStage), findsOneWidget);
        expect(_key('eiva_next'), findsOneWidget);
        if (status != 'fled') {
          await _tap(tester, _key('eiva_participants'));
          await _tap(tester, _key('eiva_participant_${v.tag}'));
          await _pump(tester);
          expect(find.text('Gestisci partecipante'), findsOneWidget);
        } else if (_key('eiva_actions').evaluate().isNotEmpty) {
          await _tap(tester, _key('eiva_actions'));
        }
        _noCombatCommands();
        expect(v.p.attackTargetTags(), isEmpty);
        expect(await v.p.utilitySpend('azione'), isFalse);
        expect(await v.p.utilitySpend('reazione'), isFalse);
        expect(ticket['reactionUsed'], isNot(true));
        expect(v.state.appliedOnlineCombatTurnResourceSpendIds, isEmpty);
        expect(tester.takeException(), isNull);
        await _close(tester, v);
      },
    );
  }
  testWidgets(
    'KO · una Reazione gratuita non aggira il blocco della scheda a terra',
    (tester) async {
      final v = await _open(tester, guest: true);
      final ticket = _oldCounter(v);
      _fall(v, 'downed');
      await _pump(tester);
      expect(await v.p.utilitySpend(ticket['id'] as String), isFalse);
      expect(await v.p.utilitySpend('azione'), isFalse);
      expect(await v.p.utilitySpend('reazione'), isFalse);
      expect(await v.p.utilitySpend('azione_gratuita'), isFalse);
      expect(ticket['reactionUsed'], isNot(true));
      expect(v.hero['actionUsed'], isFalse);
      expect(v.hero['reactionUsed'], 0);
      expect(v.state.appliedOnlineCombatTurnResourceSpendIds, isEmpty);
      expect(find.byType(EivaStage), findsOneWidget);
      expect(_key('eiva_actions'), findsNothing);
      expect(tester.takeException(), isNull);
      await _close(tester, v);
    },
  );
  testWidgets(
    'KO · un contrattacco già visibile non si apre dopo il colpo fatale',
    (tester) async {
      final v = await _open(tester, guest: true);
      final ticket = _oldCounter(v);
      await _pump(tester);
      await _tap(tester, _key('eiva_actions'));
      final counter = find.text('Reazione gratuita · contrattacco');
      expect(counter, findsOneWidget);
      final stale = tester
          .widget<FilledButton>(
            find
                .ancestor(of: counter, matching: find.byType(FilledButton))
                .first,
          )
          .onPressed!;
      _fall(v, 'downed');
      stale();
      await _pump(tester);
      await _pump(tester);
      expect(find.byType(OculumAttackPlanner), findsNothing);
      _noCombatCommands();
      expect(v.p.attackTargetTags(), isEmpty);
      expect(ticket['reactionUsed'], isNot(true));
      expect(v.state.appliedOnlineCombatTurnResourceSpendIds, isEmpty);
      expect(tester.takeException(), isNull);
      await _close(tester, v);
    },
  );
  testWidgets(
    'KO · la caduta prima del tap annulla il pagamento di una Skill',
    (tester) async {
      final v = await _open(tester, guest: true, acting: false);
      await _role(tester, 'defense');
      await _tap(tester, find.text('Patto di bronzo · Titolo'));
      await _pump(tester);
      final ok = find.widgetWithText(FilledButton, 'Conferma');
      expect(ok, findsOneWidget);
      await tester.ensureVisible(ok);
      await tester.pump();
      _fall(v, 'downed');
      await tester.tap(ok);
      await _pump(tester);
      expect(v.state.currentOculumController.text, '10');
      expect(v.hero['reactionUsed'], 0);
      expect(v.state.appliedOnlineCombatTurnResourceSpendIds, isEmpty);
      expect(tester.takeException(), isNull);
      await _close(tester, v);
    },
  );

  testWidgets(
    'KO · il Master rifiuta i comandi tardivi ricevuti e concede la gratuita una sola volta dopo il recupero',
    (tester) async {
      final v = await _open(tester, guest: false);
      final ticket = _oldCounter(v);
      v.state.realtimeUsers.add(<String, dynamic>{
        'sessionId': 'guest-ko',
        'role': 'player',
        'localSheetTags': [v.tag],
      });
      String ask(String resource, String id) {
        v.p.receivePermission('permission_request', {
          'id': id,
          'action': 'utility_spend',
          'scope': v.p.permissionScope,
          'campaignId': v.p.permissionCampaignId,
          'encounterId': v.encounter,
          'sheetTag': v.tag,
          'senderTag': v.tag,
          'senderRole': 'player',
          'sessionId': 'guest-ko',
          'resource': resource,
        });
        return v.state.onlinePermissionRequests[id]['status'] as String;
      }

      v.hero['downed'] = true;
      for (final resource in [
        'azione',
        'reazione',
        'reazione_veloce',
        'old-counter',
      ]) {
        expect(ask(resource, 'ko-$resource'), 'rejected');
      }
      expect(ticket['reactionUsed'], isNot(true));
      expect(v.hero['actionUsed'], isFalse);
      expect(v.hero['reactionUsed'], 0);
      expect(v.hero['reactionFastUsed'], 0);
      v.hero['downed'] = false;
      expect(ask('old-counter', 'after-recovery'), 'approved');
      expect(ask('old-counter', 'repeat'), 'rejected');
      expect(ticket['reactionUsed'], isTrue);
      expect(v.hero['reactionUsed'], 0);
      expect(v.hero['actionUsed'], isFalse);
      expect(tester.takeException(), isNull);
      await _close(tester, v);
    },
  );
  testWidgets('KO · il tiro contro la morte del PG resta al cambio di turno', (
    tester,
  ) async {
    final v = await _open(tester, guest: false);
    _fall(v, 'downed');
    v.hero.addAll({
      'type': 'Personaggio',
      'downed': true,
      'deathWounds': 0,
      'vitalWills': 0,
    });
    v.state.personaggioCaduto = true;
    v.p.turn();
    await _pump(tester);
    final hero = v.state.masterInitiativeTokens.firstWhere(
      (t) => t['sheetTag'] == v.tag,
    );
    expect(hero['realtimeDeathOutcomeIt'], contains('Tiro contro la morte'));
    expect(v.state.appliedOnlineCombatTurnResourceSpendIds, isEmpty);
    expect(tester.takeException(), isNull);
    await _close(tester, v);
  });
  testWidgets(
    'KO · chi è fuori Fight conserva le cure personali e il rientro, senza contrattacco',
    (tester) async {
      final v = await _open(tester, guest: false);
      final ticket = _oldCounter(v);
      v.hero.addAll({'outsideFight': true, 'status': 'fled'});
      v.p.escapeTurn(v.hero, 90);
      v.state.notifyActiveSheetSummaryChanged();
      await _pump(tester);
      expect(_key('eiva_actions'), findsNothing);
      expect(await v.p.utilitySpend('old-counter'), isFalse);
      expect(ticket['reactionUsed'], isNot(true));
      expect(v.p.vitaliumAvailability().canRaw, isTrue);
      await v.p.returnToFight('riflessi');
      await _pump(tester);
      expect(v.hero['outsideFight'], isFalse);
      expect(v.hero['actionUsed'], isTrue);
      expect(v.hero['extraFastReactionCurrent'], 1);
      expect(tester.takeException(), isNull);
      await _close(tester, v);
    },
  );
  testWidgets(
    'KO · il cambio del solo stato chiude i comandi di un ruolo aperto',
    (tester) async {
      final v = await _open(tester, guest: true);
      await _role(tester, 'defense');
      _checkBoth();
      v.hero['status'] = 'downed';
      v.state.notifyActiveSheetSummaryChanged();
      await _pump(tester);
      expect(find.text('Comandi non disponibili'), findsOneWidget);
      expect(find.textContaining('Patto di bronzo'), findsNothing);
      _noCombatCommands();
      expect(v.p.attackTargetTags(), isEmpty);
      await _tap(tester, find.text('Chiudi'));
      await v.p.attemptEscape();
      await v.p.planAttack();
      await _pump(tester);
      expect(find.byType(OculumAttackPlanner), findsNothing);
      expect(v.state.appliedOnlineCombatTurnResourceSpendIds, isEmpty);
      expect(v.hero['actionUsed'], isFalse);
      expect(tester.takeException(), isNull);
      await _close(tester, v);
    },
  );

  for (final guest in [false, true]) {
    final who = guest ? 'Ospite' : 'Master';
    testWidgets(
      '$who · apre i tre ruoli dalla Fight con Vitalium singolo e annulla senza pagare',
      (tester) async {
        final v = await _open(tester, guest: guest);
        for (final role in ['attack', 'defense', 'support']) {
          await _role(tester, role);
          _checkBoth();
          final refined = role == 'defense';
          await _tap(tester, refined ? _refined : _raw);
          await _pump(tester);
          expect(_confirm, findsOneWidget);
          expect(_points, refined ? findsNothing : findsOneWidget);
          await _tap(tester, find.text('Annulla').last);
          expect(find.byType(EivaStage), findsOneWidget);
          expect(v.state.currentOculumController.text, '10');
          expect(v.p.currentHp(), 5);
          expect(v.p.vitaliumAvailability().rawGrams, 300);
          expect(v.p.vitaliumAvailability().refinedUnits, 2);
          expect(v.state.pendingOnlineCombatTurnResourceSpends, isEmpty);
        }
        await _close(tester, v);
      },
    );
  }

  testWidgets(
    'Master · conferma Grezzo per 4 Vita una sola volta e spende l’Azione',
    (tester) async {
      final v = await _open(tester, guest: false);
      await _role(tester, 'attack');
      await _tap(tester, _raw);
      await _pump(tester);
      await tester.enterText(_points, '4');
      await tester.pump();
      expect(find.textContaining('20 g · 4 Oculum'), findsOneWidget);
      expect(v.p.currentHp(), 5);
      await _tap(tester, _confirm);
      expect(v.p.currentHp(), 9);
      expect(v.state.currentOculumController.text, '6');
      expect(v.p.vitaliumAvailability().rawGrams, 280);
      expect(v.hero['actionUsed'], isTrue);
      expect(v.hero['reactionUsed'], 0);
      expect(v.hero['reactionFastUsed'], 0);
      expect(v.state.pendingOnlineCombatTurnResourceSpends, hasLength(1));
      expect(
        v.state.pendingOnlineCombatTurnResourceSpends.single['resource'],
        'azione',
      );
      expect(v.state.appliedOnlineCombatTurnResourceSpendIds, hasLength(1));
      expect(tester.takeException(), isNull);
      await _close(tester, v);
    },
  );
  testWidgets(
    'Ospite · doppio attacco in arrivo, una sola cura Ridefinita e una sola Reazione senza risolvere la difesa',
    (tester) async {
      final v = await _open(tester, guest: true, acting: false);
      _incoming(v);
      await _pump(tester);
      await _tap(tester, _key('eiva_actions'));
      _checkBoth();
      expect(find.text('Skill e protezioni'), findsNWidgets(2));
      expect(find.textContaining('Restano 2 difese da tirare'), findsOneWidget);
      await _tap(tester, _refined);
      expect(_confirm, findsOneWidget);
      expect(find.textContaining('1 Reazione normale'), findsWidgets);
      await _tap(tester, _confirm);
      expect(v.p.currentHp(), greaterThan(5));
      expect(v.p.vitaliumAvailability().rawGrams, 300);
      expect(v.p.vitaliumAvailability().refinedUnits, 1);
      expect(v.hero['reactionUsed'], 1);
      expect(v.hero['reactionFastUsed'], 0);
      expect(v.hero['actionUsed'], isFalse);
      expect(v.group['activeIndex'], 1);
      expect(v.state.appliedOnlineCombatTurnResourceSpendIds, hasLength(1));
      for (final id in ['impact-1', 'impact-2']) {
        expect(v.state.onlineCombatRequests[id]['status'], 'pending');
        expect(v.state.onlineCombatRequests[id]['firstDefense'], isNull);
      }
      expect(tester.takeException(), isNull);
      await _close(tester, v);
    },
  );
  for (final flag in [
    'realtimeReadOnlyByMaster',
    'realtimeRestrictedByMaster',
    'realtimeSharedSheet',
  ]) {
    testWidgets('Ospite · i comandi e le azioni rapide sono assenti se $flag', (
      tester,
    ) async {
      final v = await _open(tester, guest: true);
      v.state.updateOculumHomeUi(() {
        v.state.schedePersonaggio[v.state.schedaCorrente][flag] = true;
      });
      v.state.notifyActiveSheetSummaryChanged();
      await _pump(tester);
      expect(find.byType(EivaStage), findsOneWidget);
      expect(_key('eiva_actions'), findsNothing);
      await _tap(tester, _key('eiva_participants'));
      await _tap(tester, _key('eiva_participant_ENEMY'));
      await _pump(tester);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Attacca'), findsNothing);
      expect(find.text('Attacca un bersaglio'), findsNothing);
      expect(find.textContaining('Vantaggio / Svantaggio tiri'), findsNothing);
      expect(find.textContaining('Fuga · Movimento'), findsNothing);
      for (final role in ['attack', 'defense', 'support']) {
        expect(_key('eiva_role_$role'), findsNothing);
      }
      expect(_raw, findsNothing);
      expect(_refined, findsNothing);
      expect(_key('combat-command-search'), findsNothing);
      expect(find.textContaining('Patto di bronzo'), findsNothing);
      expect(v.state.pendingOnlineCombatTurnResourceSpends, isEmpty);
      expect(v.state.appliedOnlineCombatTurnResourceSpendIds, isEmpty);
      expect(tester.takeException(), isNull);
      await _close(tester, v);
    });
  }
  testWidgets(
    'Ospite · il blocco del Master a conferma aperta impedisce la spesa',
    (tester) async {
      final v = await _open(tester, guest: true, acting: false);
      final title = v.state.titoli.first as OculumTitle;
      await _role(tester, 'defense');
      await _tap(tester, find.text('Patto di bronzo · Titolo'));
      await _pump(tester);
      final ok = find.widgetWithText(FilledButton, 'Conferma');
      expect(ok, findsOneWidget);
      await tester.ensureVisible(ok);
      await tester.pump();
      expect(ok.hitTestable(), findsOneWidget);
      v.state.updateOculumHomeUi(() {
        v.state.schedePersonaggio[v
                .state
                .schedaCorrente]['realtimeReadOnlyByMaster'] =
            true;
      });
      await tester.tap(ok);
      v.state.notifyActiveSheetSummaryChanged();
      await _pump(tester);
      await _pump(tester);
      expect(v.state.currentOculumController.text, '10');
      expect(title.skillCooldown!.remaining, 0);
      expect(v.state.appliedOnlineCombatTurnResourceSpendIds, isEmpty);
      expect(v.hero['reactionUsed'], 0);
      expect(tester.takeException(), isNull);
      await _close(tester, v);
    },
  );

  testWidgets(
    'Ospite · da Skill e protezioni una sola coppia di Vitalium nel pannello e annullo sicuro',
    (tester) async {
      final v = await _open(tester, guest: true, acting: false);
      _incoming(v);
      await _pump(tester);
      await _tap(tester, _key('eiva_actions'));
      _checkBoth();
      await _tap(tester, find.text('Skill e protezioni').first);
      await _pump(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      final panel = find.byType(AlertDialog);
      Finder within(Finder f) => find.descendant(of: panel, matching: f);
      expect(within(_raw), findsOneWidget);
      expect(within(_refined), findsOneWidget);
      expect(within(find.textContaining('Patto di bronzo')), findsOneWidget);
      await _tap(tester, within(_refined));
      await _pump(tester);
      expect(_confirm, findsOneWidget);
      await _tap(tester, find.text('Annulla').last);
      expect(_confirm, findsNothing);
      expect(find.text('Skill e protezioni'), findsNWidgets(2));
      _checkBoth();
      expect(v.p.currentHp(), 5);
      expect(v.p.vitaliumAvailability().refinedUnits, 2);
      expect(v.hero['reactionUsed'], 0);
      expect(v.state.appliedOnlineCombatTurnResourceSpendIds, isEmpty);
      expect(tester.takeException(), isNull);
      await _close(tester, v);
    },
  );
  testWidgets(
    'Master · ad Azione spesa Utilità non offre usi di Vitalium dall’inventario',
    (tester) async {
      final v = await _open(tester, guest: false);
      v.state.updateOculumHomeUi(() {
        v.hero['actionUsed'] = true;
      });
      v.state.notifyActiveSheetSummaryChanged();
      await _pump(tester);
      expect(
        v.p.vitaliumAvailability(encounterId: v.encounter).canRaw,
        isFalse,
      );
      await _role(tester, 'support');
      expect(_raw, findsNothing);
      expect(_refined, findsNothing);
      expect(find.textContaining('Vitalium'), findsNothing);
      expect(v.state.appliedOnlineCombatTurnResourceSpendIds, isEmpty);
      expect(tester.takeException(), isNull);
      await _close(tester, v);
    },
  );
  testWidgets(
    'Ospite · le scorte di Vitalium nascoste non sono disponibili dal Fight',
    (tester) async {
      final v = await _open(tester, guest: true);
      final raw = v.state.inventario.first as InventoryItem;
      final refined = v.state.inventario.last as InventoryItem;
      v.state.updateOculumHomeUi(() {
        raw.craftData = {...raw.craftData, 'hidden': true};
        refined.monsterLoot = {...refined.monsterLoot, 'visible': false};
      });
      v.state.notifyActiveSheetSummaryChanged();
      await _pump(tester);
      await _role(tester, 'support');
      expect(_raw, findsNothing);
      expect(_refined, findsNothing);
      expect(find.textContaining('Vitalium'), findsNothing);
      expect(v.p.vitaliumAvailability(encounterId: v.encounter).rawGrams, 0);
      expect(
        v.p.vitaliumAvailability(encounterId: v.encounter).refinedUnits,
        0,
      );
      expect(v.state.appliedOnlineCombatTurnResourceSpendIds, isEmpty);
      expect(tester.takeException(), isNull);
      await _close(tester, v);
    },
  );

  testWidgets('Vitalium · la difesa già registrata non va tirata di nuovo', (
    tester,
  ) async {
    final v = await _open(tester, guest: true, acting: false);
    _incoming(v);
    v.state.onlineCombatRequests.remove('impact-2');
    final hit =
        v.state.onlineCombatRequests['impact-1'] as Map<String, dynamic>;
    hit['opposedRollDraft'] = true;
    await _pump(tester);
    await _tap(tester, _key('eiva_actions'));
    expect(find.textContaining('La difesa resta da tirare'), findsOneWidget);
    v.state.updateOculumHomeUi(() {
      hit['opposedRollDefenseReply'] = <String, dynamic>{
        'defense': 17,
        'comparison': 'roll',
      };
    });
    v.state.notifyActiveSheetSummaryChanged();
    await _pump(tester);
    expect(find.textContaining('Difesa registrata.'), findsOneWidget);
    _checkBoth();
    expect(find.textContaining('da tirare'), findsNothing);
    await _tap(tester, _refined);
    expect(_confirm, findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Vita 5 / ${v.p.maximumHp()} · 1 Reazione normale'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('da tirare'), findsNothing);
    await _tap(tester, find.text('Annulla').last);
    v.state.updateOculumHomeUi(() {
      hit.remove('opposedRollDraft');
      hit['opposedRollFinal'] = true;
    });
    v.state.notifyActiveSheetSummaryChanged();
    await _pump(tester);
    expect(find.textContaining('Attacco confermato.'), findsOneWidget);
    expect(find.textContaining('da tirare'), findsNothing);
    expect(v.hero['reactionUsed'], 0);
    expect(tester.takeException(), isNull);
    await _close(tester, v);
  });
  testWidgets(
    'Vitalium · conta solo le prime difese ancora da tirare fra più attacchi',
    (tester) async {
      final v = await _open(tester, guest: true, acting: false);
      _incoming(v);
      final first =
          v.state.onlineCombatRequests['impact-1'] as Map<String, dynamic>;
      final second =
          v.state.onlineCombatRequests['impact-2'] as Map<String, dynamic>;
      await _pump(tester);
      await _tap(tester, _key('eiva_actions'));
      expect(find.textContaining('Restano 2 difese da tirare'), findsOneWidget);
      v.state.updateOculumHomeUi(() {
        first['firstDefense'] = 10;
        first['firstDefenseChoice'] = 'cm';
        first['firstDefenseNatural'] = 3;
      });
      v.state.notifyActiveSheetSummaryChanged();
      await _pump(tester);
      expect(find.textContaining('Prima difesa: 10'), findsOneWidget);
      expect(find.textContaining('La difesa resta da tirare'), findsOneWidget);
      v.state.updateOculumHomeUi(() {
        second['opposedRollDraft'] = true;
        second['opposedRollDefenseReply'] = <String, dynamic>{
          'defense': 20,
          'comparison': 'roll',
        };
      });
      v.state.notifyActiveSheetSummaryChanged();
      await _pump(tester);
      expect(find.textContaining('Difesa registrata.'), findsOneWidget);
      expect(find.textContaining('da tirare'), findsNothing);
      _checkBoth();
      await _tap(tester, _raw);
      expect(_confirm, findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(
            'Vita 5 / ${v.p.maximumHp()} · 1 Reazione normale',
          ),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('da tirare'), findsNothing);
      await _tap(tester, find.text('Annulla').last);
      expect(first['firstDefense'], 10);
      expect(second['opposedRollDefenseReply']['defense'], 20);
      expect(v.hero['reactionUsed'], 0);
      expect(tester.takeException(), isNull);
      await _close(tester, v);
    },
  );
  for (final scenario in _SkillScenario.values) {
    testWidgets('Ospite · la Skill del Titolo ${scenario.label}', (
      tester,
    ) async {
      final v = await _open(tester, guest: true, acting: false);
      final title = v.state.titoli.first as OculumTitle;
      final options = scenario == _SkillScenario.options;
      if (options) title.skillEffects.first.activationOption = 'Baluardo';
      await _role(tester, 'defense');
      await _tap(tester, find.text('Patto di bronzo · Titolo'));
      await _pump(tester);
      final ok = options
          ? find.text('Baluardo')
          : find.widgetWithText(FilledButton, 'Conferma');
      expect(ok, findsOneWidget);
      if (scenario != _SkillScenario.normal) {
        if (scenario == _SkillScenario.confirmDuringChange) {
          await tester.ensureVisible(ok);
          await tester.pump();
          expect(ok.hitTestable(), findsOneWidget);
        }
        v.state.updateOculumHomeUi(() {
          v.group['fightInstanceId'] = 'active-2';
        });
        if (scenario == _SkillScenario.confirmDuringChange) {
          await tester.tap(ok);
        }
        v.state.notifyActiveSheetSummaryChanged();
        await _pump(tester);
        await _pump(tester);
        expect(find.byType(EivaStage), findsNothing);
        expect(ok, findsNothing);
        expect(v.state.currentOculumController.text, '10');
        expect(title.skillCooldown!.remaining, 0);
        expect(v.state.appliedOnlineCombatTurnResourceSpendIds, isEmpty);
      } else {
        await _tap(tester, ok);
        await _pump(tester);
        expect(v.state.currentOculumController.text, '8');
        expect(title.skillCooldown!.remaining, 4);
        expect(v.hero['reactionUsed'], 1);
        expect(v.hero['reactionFastUsed'], 0);
        expect(v.hero['actionUsed'], isFalse);
        expect(v.state.appliedOnlineCombatTurnResourceSpendIds, hasLength(1));
        expect(v.group['activeIndex'], 1);
        expect(v.p.activeEffectBonus('difesa'), 3);
      }
      expect(tester.takeException(), isNull);
      await _close(tester, v);
    });
  }
  for (final why in [true, false]) {
    testWidgets(
      'Cambio Fight chiude ${why ? "i motivi di indisponibilità" : "Vitalium"} senza pagare',
      (tester) async {
        final v = await _open(tester, guest: why);
        await _role(tester, 'defense');
        if (why) {
          expect(find.textContaining('Patto di bronzo'), findsOneWidget);
          expect(find.textContaining('Secondo sigillo'), findsNothing);
          await _tap(tester, _key('combat-unavailable'));
          expect(find.textContaining('Secondo sigillo'), findsOneWidget);
          expect(find.textContaining('2 turni'), findsOneWidget);
        } else {
          await _tap(tester, _raw);
          await _pump(tester);
          expect(_confirm, findsOneWidget);
        }
        v.state.updateOculumHomeUi(() {
          v.group['fightInstanceId'] = 'new';
        });
        v.state.notifyActiveSheetSummaryChanged();
        await _pump(tester);
        await _pump(tester);
        expect(find.byType(EivaStage), findsNothing);
        expect(_confirm, findsNothing);
        expect(_key('combat-unavailable-list'), findsNothing);
        expect(_key('combat-command-search'), findsNothing);
        expect(v.state.currentOculumController.text, '10');
        expect(v.p.currentHp(), 5);
        expect(v.state.pendingOnlineCombatTurnResourceSpends, isEmpty);
        expect(tester.takeException(), isNull);
        await _close(tester, v);
      },
    );
  }
}

void _incoming(_View v) {
  v.state.updateOculumHomeUi(() {
    for (final index in [1, 2]) {
      final id = 'impact-$index';
      v.state.onlineCombatRequests[id] = <String, dynamic>{
        'id': id,
        'scope': v.p.permissionScope,
        'encounterId': v.encounter,
        'status': 'pending',
        'sourceTag': 'ENEMY',
        'sourceName': 'Arciere',
        'sourceFightInstance': 'active-1',
        'targetFightInstance': 'active-1',
        'targetTag': v.tag,
        'targetName': 'Eroe',
        'attack': 18 + index,
        'damage': 12,
        'natural': 11,
        'choice': 'vc',
        'level': 1,
        'grade': 0,
        'element': 'fisico',
        'difficulty': 'normale',
      };
    }
  });
  v.state.notifyActiveSheetSummaryChanged();
}

Map<String, dynamic> _oldCounter(_View v) {
  final ticket = <String, dynamic>{
    'id': 'old-counter',
    'scope': v.p.permissionScope,
    'encounterId': v.encounter,
    'sourceTag': 'ENEMY',
    'targetTag': v.tag,
    'sourceName': 'Arciere',
    'targetName': 'Eroe',
    'attack': 32,
    'defense': 40,
    'defenseNatural': 20,
    'sourceFightInstance': 'active-1',
    'targetFightInstance': 'active-1',
    'freeReaction': true,
    'status': 'resolved',
  };
  v.state.onlineCombatRequests['old-counter'] = ticket;
  v.state.notifyActiveSheetSummaryChanged();
  return ticket;
}

void _fall(_View v, String status) {
  v.state.updateOculumHomeUi(() {
    v.hero['status'] = status == 'hpOnly' ? 'active' : status;
    v.hero['currentHp'] = status == 'fled' ? 5 : 0;
    v.hero['maxHp'] = 48;
    v.hero['type'] = 'Mostro';
    if (status != 'hpOnly' && status != 'fled') {
      v.state.currentHpController.text = '0';
    }
  });
  v.state.notifyActiveSheetSummaryChanged();
}

void _noCombatCommands() {
  expect(find.textContaining('Reazione gratuita ·'), findsNothing);
  expect(find.text('Attacca un bersaglio'), findsNothing);
  expect(find.textContaining('Fuga · Movimento'), findsNothing);
  expect(find.textContaining('Vantaggio / Svantaggio tiri'), findsNothing);
  for (final role in ['attack', 'defense', 'support']) {
    expect(_key('eiva_role_$role'), findsNothing);
  }
  expect(_raw, findsNothing);
  expect(_refined, findsNothing);
}
