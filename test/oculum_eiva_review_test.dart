import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/stage.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

class _FixedDie implements Random {
  _FixedDie(this.natural);
  final int natural;
  int draws = 0;

  @override
  int nextInt(int max) {
    draws++;
    return (natural - 1) % max;
  }

  @override
  bool nextBool() => nextInt(2) == 1;
  @override
  double nextDouble() => nextInt(100) / 100;
}

class _Transport extends OculumRealtimeService {
  _Transport()
    : super(
        roomId: 'review-test',
        playerName: 'Defender',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = 'player';
  }
  @override
  bool get isConnected => true;

  final sent = <(String, Map<String, dynamic>)>[];
  @override
  Future<bool> sendCombatEvent(String event, Map<String, dynamic> data) async {
    sent.add((event, Map<String, dynamic>.from(data)));
    return true;
  }
}

Future<void> _pump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await _pump(tester);
  await tester.tap(f.first);
  await _pump(tester);
  expect(tester.takeException(), isNull);
}

const _review = ValueKey('eiva_roll_review');
const _offer = ValueKey('eiva_inspiration_offer');
const _retry = 'Spendi Reazione · seconda difesa';

Future<(dynamic, OculumPerformanceProbe, _Transport, Map<String, dynamic>)>
_open(
  WidgetTester tester, {
  bool guest = true,
  int roll = 11,
  int attack = 999,
  bool inspire = true,
  bool reactions = true,
  bool chaos = false,
}) async {
  final (state, p) = await mountFight(tester);
  state.activeCampaignId = 'synthetic-fight';
  final room = _Transport();
  final id = state.selectedMasterInitiativeGroupId as String;
  final group = state.masterInitiativeGroups.first as Map<String, dynamic>;
  final tokens = state.masterInitiativeTokens as List<Map<String, dynamic>>;
  for (final t in tokens) {
    t['fightInstanceId'] = 'one';
  }
  tokens.first.addAll({
    'reactionPoolRound': 1,
    'reactionPoolInitialized': true,
    'reactionUsedRound': 1,
    'reactionUsed': reactions ? 0 : 1,
    'initialFastReactionExpired': true,
    'extraFastReactionCurrent': reactions ? 1 : 0,
    'reactionFastUsed': 0,
    'actionUsed': false,
  });
  group['fightInstanceId'] = 'one';
  group['round'] = 1;
  group['tokens'] = tokens;
  state.masterInitiativeRound = 1;
  if (guest) {
    state.modalitaMaster = false;
    state.isMasterHost = false;
    state.sonoCoMaster = false;
    state.realtimeService = room;
    state.realtimeVisibleInitiativeSnapshot = <String, dynamic>{
      ...group,
      'encounterId': id,
      'campaignId': state.activeCampaignId,
      'activeIndex': 1,
    };
    state.realtimeSelectedEncounterId = id;
    state.realtimeUsers = <Map<String, dynamic>>[
      {'sessionId': 'session', 'activeSheetTag': 'ENEMY', 'role': 'player'},
    ];
  }
  state.updateOculumHomeUi(() {
    state.paginaCorrente = 0;
    state.activeGameMod = '';
    state.temiOldSchool = false;
    state.nuovoDesignOculum = 'cattedrale';
    state.referenceSheetSection = 'general';
    state.datiCaricati = true;
    state.ispirazioniController.text = inspire ? '2' : '0';
    state.superIspirazioniController.text = inspire ? '1' : '0';
    state.ispirazioniOculumController.text = inspire ? '1' : '0';
    state.fortuna = 0;
    state.fatePactUsed = !chaos;
    if (chaos) p.chooseChaos(true);
    state.proponiFortunaDopoTiro = false;
    state.slotMachineRollsEnabled = false;
  });
  p.setSheetRollRandom(natural: _FixedDie(roll), rescue: _FixedDie(20));
  await _pump(tester);
  await _tap(tester, find.byKey(ValueKey('eiva_open_$id')));
  expect(find.byType(EivaStage), findsOneWidget);
  state.datiCaricati = false;
  if (guest) {
    tester.view.physicalSize = const Size(390, 844);
    await _pump(tester);
  }
  final proposal = <String, dynamic>{
    'id': 'check',
    'attackGroupId': 'group',
    'scope': p.permissionScope,
    'campaignId': p.permissionCampaignId,
    'encounterId': id,
    'sessionId': 'session',
    'senderRole': 'player',
    'senderTag': 'ENEMY',
    'sourceTag': 'ENEMY',
    'sourceName': 'Enemy',
    'targetTag': p.ownerTag(),
    'targetName': 'Defender',
    'sourceFightInstance': 'one',
    'targetFightInstance': 'one',
    'attack': attack,
    'choice': 'vc',
    'element': 'fisico',
    'difficulty': 'normale',
    'comparison': 'roll',
    'opposedRollReviewStage': 'proposal',
  };
  if (guest) {
    p.receiveCombat('combat_scout', proposal);
  } else {
    state.onlineCombatRequests['check'] = <String, dynamic>{
      ...proposal,
      'damage': 24,
      'status': 'pending',
    }..remove('opposedRollReviewStage');
  }
  state.notifyActiveSheetSummaryChanged();
  await _pump(tester);
  expect(state.onlineCombatRequests['check']?['status'], 'pending');
  expect(find.byType(EivaStage), findsOneWidget);
  expect(find.text('Rispondi'), findsOneWidget);
  await _tap(tester, find.text('Rispondi'));
  return (state, p, room, proposal);
}

Future<void> _close(
  WidgetTester tester,
  dynamic state,
  OculumPerformanceProbe p,
) async {
  state.realtimeService = null;
  await closeFixture(tester, p);
}

Finder _choice(String text) =>
    find.descendant(of: find.byKey(_review), matching: find.text(text));

void main() {
  for (final size in const [Size(390, 844), Size(1280, 800)]) {
    testWidgets('Fuga con Velo e revoca del Master, $size', (tester) async {
      final (s, p, room, proposal) = await _open(tester, inspire: false);
      try {
        tester.view.physicalSize = size;
        p.receiveCombat('combat_scout', {
          ...proposal,
          'opposedRollReviewStage': 'cancel',
        });
        final snap = s.realtimeVisibleInitiativeSnapshot as Map;
        s.updateOculumHomeUi(() {
          s.realtimeUsers.add(<String, dynamic>{
            'sessionId': 'host',
            'role': 'master',
            'activeSheetTag': 'OTHER',
          });
          s.datiCaricati = true;
          s.modalitaDesktop = size.width > 800;
          s.statThresholdReward = 'volonta:fixture';
        });
        s.notifyActiveSheetSummaryChanged();
        await _pump(tester);
        void notice(int revision, bool noticed) {
          p.receiveCombat('combat_scout', <String, dynamic>{
            'id': 'stealth',
            'escapeEvent': true,
            'stage': 'notice',
            'sourceTag': 'ENEMY',
            'targetTag': 'ENEMY',
            'sourceName': 'NOME_PRIVATO',
            'sourceSide': 'enemy',
            'fightInstanceId': 'one',
            'natural': 16,
            'stealth': true,
            'total': 29,
            'noticed': <String, bool>{p.ownerTag(): noticed},
            'noticeRevision': revision,
            'answers': <String, dynamic>{},
            'scope': p.permissionScope,
            'campaignId': p.permissionCampaignId,
            'encounterId': snap['encounterId'],
            'senderRole': 'master',
            'sessionId': 'host',
            'senderTag': 'OTHER',
          });
        }

        notice(1, false);
        await _pump(tester);
        expect(s.onlineCombatRequests['stealth']?['status'], 'pending');
        expect(find.text('Valuta fuga'), findsNothing);
        expect(find.text('FUGA'), findsNothing);
        expect(find.textContaining('NOME_PRIVATO'), findsNothing);
        expect(find.text('Blocca · Azione/Reazione'), findsNothing);
        notice(2, true);
        await _pump(tester);
        expect(find.text('Valuta fuga'), findsOneWidget);
        expect(find.text('FUGA'), findsOneWidget);
        expect(find.text('Movimento + Velo'), findsOneWidget);
        expect(find.textContaining('NOME_PRIVATO'), findsNothing);
        expect(find.text('Blocca · Azione/Reazione'), findsOneWidget);
        notice(3, false);
        notice(2, true);
        await _pump(tester);
        expect(find.text('Valuta fuga'), findsNothing);
        expect(find.text('FUGA'), findsNothing);
        expect(find.text('Blocca · Azione/Reazione'), findsNothing);
        Navigator.of(tester.element(find.byType(BottomSheet))).pop();
        await _pump(tester);
        Navigator.of(tester.element(find.byType(EivaStage))).pop();
        await _pump(tester);
        await _tap(tester, find.byKey(const ValueKey('mobile-support')));
        expect(find.textContaining('NOME_PRIVATO'), findsNothing);
        expect(find.text('Blocca · Azione/Reazione'), findsNothing);
        notice(4, true);
        await _pump(tester);
        final block = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Blocca · Azione/Reazione'),
        );
        expect(block, findsOneWidget);
        Navigator.of(tester.element(find.byType(AlertDialog))).pop();
        await _pump(tester);
        await _tap(tester, find.byKey(const ValueKey('mobile-support')));
        expect(block, findsOneWidget);
        expect(find.textContaining('NOME_PRIVATO'), findsNothing);
        VoidCallback capture() => tester
            .widget<TextButton>(
              find.ancestor(of: block, matching: find.byType(TextButton)).first,
            )
            .onPressed!;
        final callback = capture();
        final resources = p.combatTurnResources();
        notice(5, false);
        await _pump(tester);
        callback();
        await _pump(tester);
        expect(p.combatTurnResources(), resources);
        expect(room.sent.where((r) => r.$2['escapeEvent'] == true), isEmpty);
        expect(block, findsNothing);
        notice(6, true);
        await _pump(tester);
        final oldFight = capture();
        final source = (snap['tokens'] as List)[1] as Map;
        source['fightInstanceId'] = 'new';
        s.notifyActiveSheetSummaryChanged();
        await _pump(tester);
        expect(block, findsNothing);
        oldFight();
        await _pump(tester);
        expect(p.combatTurnResources(), resources);
        source['fightInstanceId'] = 'one';
        s.notifyActiveSheetSummaryChanged();
        await _pump(tester);
        final oldSession = capture();
        final replacement = _Transport();
        s.realtimeService = replacement;
        s.notifyActiveSheetSummaryChanged();
        await _pump(tester);
        expect(block, findsNothing);
        oldSession();
        await _pump(tester);
        expect(p.combatTurnResources(), resources);
        expect(
          replacement.sent.where((r) => r.$2['escapeEvent'] == true),
          isEmpty,
        );
        expect(room.sent.where((r) => r.$2['escapeEvent'] == true), isEmpty);
      } finally {
        s.datiCaricati = false;
        await _close(tester, s, p);
      }
    });
  }

  for (final (size, fromOnline, success) in const [
    (Size(390, 844), false, true),
    (Size(1280, 800), false, true),
    (Size(390, 844), true, true),
    (Size(1280, 800), true, true),
    (Size(390, 844), true, false),
  ]) {
    testWidgets(
      'Fuga da Eiva $size · ingresso Online $fromOnline · riuscita $success',
      (tester) async {
        final (s, p, room, proposal) = await _open(
          tester,
          roll: 16,
          attack: 14,
          inspire: false,
        );
        try {
          tester.view.physicalSize = size;
          final snap = s.realtimeVisibleInitiativeSnapshot as Map;
          final hero = (snap['tokens'] as List).first as Map;
          p.receiveCombat('combat_scout', {
            ...proposal,
            'opposedRollReviewStage': 'cancel',
          });
          s.updateOculumHomeUi(() {
            s.realtimeUsers.add(<String, dynamic>{
              'sessionId': 'host',
              'role': 'master',
              'activeSheetTag': 'OTHER',
            });
            s.datiCaricati = true;
            s.modalitaDesktop = size.width > 800;
            s.statThresholdReward = 'volonta:fixture';
            s.currentHpController.text = '7';
            s.currentVolontaController.text = '6';
            s.currentOculumController.text = '2';
            s.scudoController.text = '3';
            hero['side'] = 'enemy';
            hero['fightTeamId'] = 'team:solo';
            hero['status'] = 'active';
            snap['activeIndex'] = 0;
            snap['passVersion'] = 1;
            snap['quickMode'] = <String, dynamic>{
              'revision': 1,
              'remaining': 65,
              'paused': false,
            };
          });
          s.notifyActiveSheetSummaryChanged();
          await _pump(tester);
          if (fromOnline) {
            Navigator.of(tester.element(find.byType(BottomSheet))).pop();
            await _pump(tester);
            Navigator.of(tester.element(find.byType(EivaStage))).pop();
            await _pump(tester);
            s.updateOculumHomeUi(() {
              s.paginaCorrente = 12;
              s.referenceSheetSection = 'statistics';
            });
            await _pump(tester);
            await _pump(tester);
            final launch = find.byKey(
              ValueKey('eiva_open_${snap['encounterId']}'),
            );
            expect(launch, findsOneWidget);
            await _tap(tester, launch);
            await _tap(tester, find.byKey(const ValueKey('eiva_actions')));
          }
          final turn = find.byKey(const ValueKey('eiva_quick_time'));
          expect(turn, findsOneWidget);
          expect(p.combatTurnResources()['actions'], 1);
          final flee = find.widgetWithText(
            OutlinedButton,
            'Fuga · Movimento + Riflessi/Velo',
          );
          await _tap(tester, flee);
          await tester.pump(const Duration(seconds: 3));
          await _pump(tester);
          final offer = room.sent
              .where(
                (r) => r.$2['escapeEvent'] == true && r.$2['stage'] == 'offer',
              )
              .single
              .$2;
          final record = s.onlineCombatRequests[offer['id']] as Map;
          expect(record['status'], 'pending');
          expect(p.combatTurnResources()['actions'], 0);
          expect(find.textContaining('tiro nemico null'), findsNothing);
          expect(find.textContaining('Consegna in attesa'), findsNothing);
          expect(find.text('Difese e reazioni in attesa'), findsNothing);

          expect(find.byKey(const ValueKey('eiva_panel_die')), findsOneWidget);
          expect(find.byType(EivaStage), findsOneWidget);
          final result = <String, dynamic>{
            'id': 'escape-result:${offer['id']}',
            'escapeId': offer['id'],
            'sourceTag': offer['sourceTag'],
            'targetTag': offer['sourceTag'],
            'stage': 'result',
            'escapeEvent': true,
            'success': success,
            'scope': p.permissionScope,
            'campaignId': p.permissionCampaignId,
            'encounterId': snap['encounterId'],
            'senderRole': 'master',
            'sessionId': 'host',
            'senderTag': 'OTHER',
          };
          p.receiveCombat('combat_scout', result);
          p.receiveCombat('combat_scout', result);
          await _pump(tester);
          await _pump(tester);
          if (!success) {
            expect(record['status'], 'failed');
            expect(hero['outsideFight'], isNot(true));
            expect(turn, findsOneWidget);
            expect(find.byType(EivaStage), findsOneWidget);
            expect(hero['actionUsed'], isTrue);
            // A manual exit still lets the player dismiss the roll.
            Navigator.of(tester.element(find.byType(BottomSheet))).pop();
            await _pump(tester);
            Navigator.of(tester.element(find.byType(EivaStage))).pop();
            await _pump(tester);
            expect(s.paginaCorrente, 12);
            expect(s.mostraOverlayDado, isTrue);
            await _tap(
              tester,
              find.byKey(const ValueKey('current_route_dice_overlay')),
            );
            expect(s.mostraOverlayDado, isFalse);
            return;
          }
          expect(record['status'], 'escaped');
          expect(hero['outsideFight'], true);
          expect(find.byType(EivaStage, skipOffstage: false), findsNothing);
          expect(find.byType(BottomSheet, skipOffstage: false), findsNothing);
          expect(turn, findsNothing);
          expect(find.byKey(const ValueKey('eiva_panel_die')), findsNothing);
          expect(s.paginaCorrente, 0);
          expect(
            find.byKey(const ValueKey('reference_combat_turn_status')),
            findsOneWidget,
          );
          expect(find.byKey(const ValueKey('mobile-support')), findsOneWidget);
          expect(s.referenceSheetSection, 'general');
          expect(s.temiOldSchool, false);
          expect(s.nuovoDesignOculum, 'cattedrale');
          expect(s.currentHpController.text, '7');
          expect(s.currentVolontaController.text, '6');
          expect(s.currentOculumController.text, '2');
          expect(s.scudoController.text, '3');
          expect(hero['actionUsed'], true);
          expect(s.mostraOverlayDado, isFalse);
          expect(
            find.byKey(const ValueKey('current_route_dice_overlay')),
            findsNothing,
          );
          expect(
            find.byKey(ValueKey('eiva_open_${snap['encounterId']}')),
            findsNothing,
          );
          await _tap(tester, find.byKey(const ValueKey('mobile-support')));
          expect(find.text('Rientra con Velo · Azione'), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          s.datiCaricati = false;
          await _close(tester, s, p);
        }
      },
    );
  }

  double contrast(WidgetTester tester, Finder label) {
    final fg = DefaultTextStyle.of(tester.element(label)).style.color!;
    final bg = tester
        .widget<Material>(
          find.ancestor(of: label, matching: find.byType(Material)).first,
        )
        .color!;
    final a = fg.computeLuminance();
    final b = Color.alphaBlend(bg, const Color(0xff171619)).computeLuminance();
    return (max(a, b) + .05) / (min(a, b) + .05);
  }

  for (final size in const [Size(390, 844), Size(1280, 800)]) {
    testWidgets('Passa ben visibile prima della conferma, $size', (
      tester,
    ) async {
      final (s, p, room, proposal) = await _open(tester);
      try {
        tester.view.physicalSize = size;
        p.receiveCombat('combat_scout', {
          ...proposal,
          'opposedRollReviewStage': 'cancel',
        });
        s.realtimeVisibleInitiativeSnapshot['activeIndex'] = 0;
        s.realtimeVisibleInitiativeSnapshot['passVersion'] = 1;
        s.notifyActiveSheetSummaryChanged();
        await _pump(tester);
        if (find.byType(BottomSheet).evaluate().isNotEmpty) {
          Navigator.of(tester.element(find.byType(BottomSheet))).pop();
          await _pump(tester);
        }
        await _tap(tester, find.byKey(const ValueKey('eiva_pass')));
        final confirm = find.byKey(const ValueKey('eiva_pass_confirm'));
        final label = find.descendant(
          of: confirm,
          matching: find.text('Passa'),
        );
        expect(confirm.hitTestable(), findsOneWidget);
        expect(contrast(tester, label), greaterThanOrEqualTo(4.5));
        await _tap(tester, find.text('Annulla'));
        expect(room.sent.where((r) => r.$2['intent'] == 'pass'), isEmpty);
      } finally {
        await _close(tester, s, p);
      }
    });
    testWidgets('Contrattacco visibile dopo la parata, $size', (tester) async {
      final (s, p, room, proposal) = await _open(
        tester,
        roll: 16,
        attack: 14,
        inspire: false,
      );
      try {
        tester.view.physicalSize = size;
        await _pump(tester);
        final snap = s.realtimeVisibleInitiativeSnapshot as Map;
        final hero = (snap['tokens'] as List).first as Map;
        hero['eivaPassGuard'] = 'one:0:0';
        s.coreMasteryPoints['cm'] =
            (s.coreMasteryPoints['cm'] ?? 0) + 20 - p.defenseCm();
        expect(find.text('Difese e reazioni in attesa'), findsOneWidget);
        await _tap(tester, find.widgetWithText(OutlinedButton, 'CM'));
        final draft = s.onlineCombatRequests['check'] as Map;
        expect(draft['opposedRollDefenseBase'], 41);
        final shot = <String, dynamic>{
          ...proposal,
          'damage': 24,
          'natural': 14,
          'opposedRollFinal': true,
          'level': 0,
          'grade': 0,
        }..remove('opposedRollReviewStage');
        p.receiveCombat('combat_attack', shot);
        p.receiveCombat('combat_attack', shot);
        await _pump(tester);
        snap['activeIndex'] = 2;
        hero.remove('eivaPassGuard');
        s.notifyActiveSheetSummaryChanged();
        await tester.pump(const Duration(seconds: 4));
        await _pump(tester);
        final ticket = s.onlineCombatRequests['check'] as Map;
        expect(ticket['status'], 'resolved');
        expect(ticket['defense'], 41);
        expect(ticket['attack'], 14);
        expect(ticket['criticalReaction'], isTrue);
        expect(ticket['freeReaction'], isTrue);
        expect(room.sent.where((r) => r.$2['intent'] == 'guard'), hasLength(1));
        final counter = find.text('Reazione gratuita · contrattacco critico');
        final button = find
            .ancestor(
              of: counter,
              matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
            )
            .first;
        final die = find.byKey(const ValueKey('eiva_panel_die'));
        expect(button.hitTestable(), findsOneWidget);
        expect(die.hitTestable(), findsOneWidget);
        expect(tester.getRect(button).overlaps(tester.getRect(die)), isFalse);
        final ratio = contrast(tester, counter);
        final before = p.combatTurnResources();
        await _tap(tester, counter);
        expect(find.text('Dichiara e tira'), findsOneWidget);
        Navigator.of(tester.element(find.text('Dichiara e tira'))).pop();
        await _pump(tester);
        expect(ticket['reactionUsed'], isNot(true));
        expect(p.combatTurnResources(), before);
        expect(counter.hitTestable(), findsOneWidget);
        expect(ratio, greaterThanOrEqualTo(4.5));
        expect(find.text('Difese e reazioni in attesa'), findsNothing);
        expect(find.text('Reazioni disponibili'), findsOneWidget);
        expect(find.textContaining('Difesa 41'), findsOneWidget);
        expect(find.textContaining('DT da superare'), findsNothing);
        ticket['targetFightInstance'] = 'previous';
        s.notifyActiveSheetSummaryChanged();
        await _pump(tester);
        expect(counter, findsNothing);
        expect(tester.takeException(), isNull);
      } finally {
        await _close(tester, s, p);
      }
    });
  }

  for (final size in const [Size(390, 844), Size(1280, 800), Size(690, 354)]) {
    testWidgets('Dado della difesa senza sovrapposizioni, $size', (
      tester,
    ) async {
      final (s, p, room, _) = await _open(
        tester,
        roll: 16,
        attack: 19,
        inspire: false,
      );
      try {
        tester.view.physicalSize = size;
        await _pump(tester);
        final before = p.defenseCm();
        s.coreMasteryPoints['cm'] =
            (s.coreMasteryPoints['cm'] ?? 0) + 20 - before;
        final hero =
            (s.realtimeVisibleInitiativeSnapshot['tokens'] as List).first
                as Map;
        hero['eivaPassGuard'] = 'one:0:0';
        await _tap(tester, find.widgetWithText(OutlinedButton, 'CM'));
        final draft = s.onlineCombatRequests['check'] as Map;
        expect(draft['opposedRollDefenseBase'], 41);
        expect(draft['opposedRollDefenseNatural'], 16);
        expect(s.mostraOverlayDado, isTrue);
        expect(find.textContaining('Difesa registrata.'), findsOneWidget);
        final escape = find.widgetWithText(
          OutlinedButton,
          'Fuga · Movimento + Riflessi/Velo',
        );
        final advantage = find.byType(DropdownButtonFormField<String>);
        final die = find.byKey(const ValueKey('eiva_panel_die'));
        expect(die, findsOneWidget);
        expect(find.byKey(const ValueKey('eiva_roll_slot')), findsNothing);
        for (final control in [escape, advantage]) {
          expect(control, findsOneWidget);
          await tester.ensureVisible(control);
          await _pump(tester);
          final box = tester.getRect(die);
          final field = tester.getRect(control);
          expect(box.overlaps(field), false, reason: '$box / $field');
          expect(box.center.dx, greaterThan(size.width / 2));
          expect(box.right, lessThanOrEqualTo(size.width));
          expect(box.bottom, lessThan(size.height));
          expect(control.hitTestable(), findsOneWidget);
        }
        expect(die.hitTestable(), findsOneWidget);
        await tester.tap(die);
        await _pump(tester);
        expect(s.mostraOverlayDado, isFalse);
        expect(find.textContaining('Difesa registrata.'), findsOneWidget);
        expect(hero['eivaPassGuard'], 'one:0:0');
        expect(room.sent.where((r) => r.$2['intent'] == 'guard'), isEmpty);
        expect(
          (s.onlineCombatRequests['check'] as Map)['opposedRollDefenseBase'],
          41,
        );
        expect(tester.takeException(), isNull);
      } finally {
        await _close(tester, s, p);
      }
    });
  }
  testWidgets(
    'Chiudere e riaprire i comandi sposta il dado e conserva la seconda difesa',
    (tester) async {
      final (s, p, _, _) = await _open(
        tester,
        guest: false,
        roll: 9,
        attack: 28,
        inspire: false,
      );
      try {
        s.coreMasteryPoints['cm'] =
            (s.coreMasteryPoints['cm'] ?? 0) + 15 - p.defenseCm();
        final before = p.combatTurnResources();
        final cm = find.widgetWithText(OutlinedButton, 'CM');
        final die = find.byKey(const ValueKey('eiva_panel_die'));
        final slot = find.byKey(const ValueKey('eiva_roll_slot'));
        await _tap(tester, cm);
        expect(find.text(_retry), findsOneWidget);
        expect(die.hitTestable(), findsOneWidget);
        expect(slot, findsNothing);
        Navigator.of(tester.element(die)).pop();
        await _pump(tester);
        expect(die, findsNothing);
        expect(slot, findsOneWidget);
        expect(
          find.byKey(const ValueKey('eiva_overlay_die')).hitTestable(),
          findsOneWidget,
        );
        expect(p.combatTurnResources(), before);
        await _tap(tester, find.text('Rispondi'));
        expect(slot, findsNothing);
        expect(die.hitTestable(), findsOneWidget);
        await _tap(tester, find.text(_retry));
        p.setSheetRollRandom(natural: _FixedDie(16));
        await _tap(tester, cm);
        final req = s.onlineCombatRequests['check'] as Map;
        expect(req['firstDefenseNatural'], 9);
        expect(req['defenseNatural'], 16);
        expect(req['defense'], 31);
        expect(p.defenseCm(), 15);
        expect(die.hitTestable(), findsOneWidget);
        await _tap(tester, die);
        expect(s.mostraOverlayDado, isFalse);
        expect(find.byType(BottomSheet), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        await _close(tester, s, p);
      }
    },
  );

  for (final choice in ['CM', 'Riflessi']) {
    testWidgets('Parata dopo Passa, $choice in locale e nessun accumulo', (
      tester,
    ) async {
      final (s, p, _, _) = await _open(
        tester,
        guest: false,
        roll: 9,
        attack: 28,
        inspire: false,
      );
      final hero = s.masterInitiativeTokens.first as Map<String, dynamic>;
      hero['eivaPassGuard'] = 'one:0:0';
      final hp = p.currentHp();
      final cm = p.defenseCm();
      s.coreMasteryPoints['cm'] = (s.coreMasteryPoints['cm'] ?? 0) + 15 - cm;
      expect(p.defenseCm(), 15);
      final before = p.combatTurnResources();
      await _tap(tester, find.widgetWithText(OutlinedButton, choice));
      final req = s.onlineCombatRequests['check'] as Map<String, dynamic>;
      expect(req['firstDefenseNatural'], 9);
      expect(p.combatTurnResources(), before);
      if (choice == 'CM') {
        expect(req['firstDefense'], 27);
        expect(hero['eivaPassGuard'], isNull);
        expect(p.defenseCm(), 15);
        await _tap(tester, find.text(_retry));
        p.setSheetRollRandom(natural: _FixedDie(16));
        await _tap(tester, find.widgetWithText(OutlinedButton, choice));
        expect(req['defenseNatural'], 16);
        expect(req['defense'], 31);
        expect(p.currentHp(), hp);
        expect(hero['eivaPassGuard'], isNull);
        expect(p.defenseCm(), 15);
      } else {
        expect(hero['eivaPassGuard'], 'one:0:0');
      }
      await _close(tester, s, p);
    });
  }

  for (final cancel in [true, false]) {
    testWidgets(
      'Parata dopo Passa, su ospite la proposta aspetta il colpo confermato, annullato $cancel',
      (tester) async {
        final (s, p, room, proposal) = await _open(
          tester,
          roll: 2,
          inspire: false,
        );
        final hero =
            (s.realtimeVisibleInitiativeSnapshot['tokens'] as List).first
                as Map;
        hero['eivaPassGuard'] = 'one:0:0';
        final cm = p.defenseCm();
        s.coreMasteryPoints['cm'] = (s.coreMasteryPoints['cm'] ?? 0) + 20 - cm;
        expect(p.defenseCm(), 20);
        await _tap(tester, find.widgetWithText(OutlinedButton, 'CM'));
        final draft = s.onlineCombatRequests['check'] as Map<String, dynamic>;
        final sent = room.sent.where((e) => e.$2['intent'] == 'guard');
        expect(draft['opposedRollDefenseNatural'], 2);
        expect(draft['opposedRollDefenseBase'], 27);
        expect(sent, isEmpty);
        expect(
          room.sent.any((e) => e.$2.containsKey('_eivaDraftParry')),
          isFalse,
        );
        if (cancel) {
          p.receiveCombat('combat_scout', {
            ...proposal,
            'opposedRollReviewStage': 'cancel',
          });
          await _pump(tester);
          expect(sent, isEmpty);
          expect(draft['status'], 'cancelled');
          expect(hero['eivaPassGuard'], 'one:0:0');
          expect(find.byKey(const ValueKey('eiva_pass_guard')), findsOneWidget);
        } else {
          final packet = <String, dynamic>{
            ...proposal,
            'damage': 24,
            'natural': 10,
            'opposedRollFinal': true,
            'level': 0,
            'grade': 0,
            '_eivaDraftParry': 'one:0:forged',
          }..remove('opposedRollReviewStage');
          p.receiveCombat('combat_attack', packet);
          p.receiveCombat('combat_attack', packet);
          await _pump(tester);
          expect(sent, hasLength(1));
          expect(sent.first.$2['guard'], 'one:0:0');
          expect(sent.first.$2['targetTag'], p.ownerTag());
          // The host has not sent the new turn snapshot yet.
          await p.retryCombat();
          expect(sent, hasLength(2));
          expect(sent.last.$2['guard'], 'one:0:0');
          hero.remove('eivaPassGuard');
          await p.retryCombat();
          expect(sent, hasLength(2));
          expect(find.byKey(const ValueKey('eiva_pass_guard')), findsNothing);
          expect(p.defenseCm(), 20);
        }
        await _close(tester, s, p);
      },
    );
  }
  testWidgets(
    'Eiva Chaos keeps manual rerolls and second defense without Pact',
    (tester) async {
      final (state, p, _, _) = await _open(
        tester,
        guest: false,
        roll: 12,
        chaos: true,
      );
      try {
        await _tap(tester, find.widgetWithText(OutlinedButton, 'CM'));
        await _tap(tester, find.byKey(const ValueKey('eiva_manual_rerolls')));
        expect(_choice('Ispirazione'), findsOneWidget);
        expect(_choice('Super Ispirazione'), findsOneWidget);
        expect(_choice('Patto del Fato'), findsNothing);
        await _tap(tester, _choice('Conferma tiro'));
        expect(find.text(_retry), findsOneWidget);
        expect(state.fatePactUsed, isFalse);
      } finally {
        await _close(tester, state, p);
      }
    },
  );

  for (final roll in [1, 11, 12]) {
    testWidgets('Eiva guest d20 $roll, natural threshold and manual rerolls', (
      tester,
    ) async {
      final (state, p, room, proposal) = await _open(tester, roll: roll);
      await _tap(tester, find.widgetWithText(OutlinedButton, 'CM'));
      expect(find.byKey(_review), findsOneWidget);
      expect(find.byKey(_offer), roll <= 11 ? findsOneWidget : findsNothing);
      if (roll == 12) {
        expect(_choice('Ispirazione'), findsNothing);
        await _tap(tester, find.byKey(const ValueKey('eiva_manual_rerolls')));
      }
      expect(_choice('Ispirazione'), roll == 1 ? findsNothing : findsOneWidget);
      expect(_choice('Super Ispirazione'), findsOneWidget);
      expect(
        _choice('Ispirazione Oculum'),
        roll == 1 ? findsOneWidget : findsNothing,
      );
      p.receiveCombat('combat_scout', proposal);
      await _pump(tester);
      expect(find.byKey(_review), findsOneWidget);
      if (roll == 11) {
        final use = tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Ispirazione').first,
            )
            .onPressed!;
        use();
        use();
      } else if (roll == 1) {
        await tester.binding.handlePopRoute();
      } else {
        await _tap(tester, _choice('Conferma tiro'));
      }
      await _pump(tester);
      expect(find.byKey(_review), findsNothing);
      expect(state.sheetRollReview, isNull);
      expect(state.ispirazioniController.text, roll == 11 ? '1' : '2');
      expect(state.superIspirazioniController.text, '1');
      expect(state.ispirazioniOculumController.text, '1');
      expect(
        state.onlineCombatRequests['check']['opposedRollDefenseNatural'],
        roll == 11 ? 20 : roll,
      );
      expect(
        room.sent.where((e) => e.$2['opposedRollReviewStage'] == 'defense'),
        hasLength(1),
      );
      await _close(tester, state, p);
    });
  }

  testWidgets('A successful low natural has no prompt and spends no reaction', (
    tester,
  ) async {
    final (state, p, room, _) = await _open(tester, attack: -10);
    final before = p.combatTurnResources();
    await _tap(tester, find.widgetWithText(OutlinedButton, 'CM'));
    expect(find.byKey(_review), findsNothing);
    expect(state.sheetRollReview, isNull);
    expect(state.ispirazioniController.text, '2');
    expect(
      room.sent.where((e) => e.$2['opposedRollReviewStage'] == 'defense'),
      hasLength(1),
    );
    expect(p.combatTurnResources(), before);
    await _close(tester, state, p);
  });

  for (final restart in [false, true]) {
    testWidgets(
      'Eiva pending guest rescue is revoked on ${restart ? "Fight restart" : "cancel"}',
      (tester) async {
        final (state, p, room, proposal) = await _open(tester);
        await _tap(tester, find.widgetWithText(OutlinedButton, 'CM'));
        expect(find.byKey(_offer), findsOneWidget);
        final stale = tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Ispirazione').first,
            )
            .onPressed!;
        if (restart) {
          state.updateOculumHomeUi(() {
            state.realtimeVisibleInitiativeSnapshot['fightInstanceId'] = 'two';
            for (final token
                in state.realtimeVisibleInitiativeSnapshot['tokens']) {
              token['fightInstanceId'] = 'two';
            }
          });
          state.notifyActiveSheetSummaryChanged();
        } else {
          p.receiveCombat('combat_scout', {
            ...proposal,
            'opposedRollReviewStage': 'cancel',
          });
          p.receiveCombat('combat_scout', proposal);
        }
        await _pump(tester);
        stale();
        await _pump(tester);
        expect(find.byKey(_review), findsNothing);
        expect(state.sheetRollReview, isNull);
        expect(state.ispirazioniController.text, '2');
        expect(
          room.sent.where((e) => e.$2['opposedRollReviewStage'] == 'defense'),
          isEmpty,
        );
        expect(find.byType(EivaStage), restart ? findsNothing : findsOneWidget);
        await _close(tester, state, p);
      },
    );
  }

  for (final reactions in [false, true]) {
    testWidgets(
      'Master no-cost CM then a single paid retry, available=$reactions',
      (tester) async {
        final (state, p, _, _) = await _open(
          tester,
          guest: false,
          reactions: reactions,
        );
        final before = p.combatTurnResources();
        await _tap(tester, find.widgetWithText(OutlinedButton, 'CM'));
        await _tap(tester, _choice('Conferma tiro'));
        expect(state.onlineCombatRequests['check']['firstDefenseNatural'], 11);
        expect(find.text(_retry), reactions ? findsOneWidget : findsNothing);
        expect(p.combatTurnResources(), before);
        final ticket =
            state.onlineCombatRequests['check'] as Map<String, dynamic>;
        if (reactions) {
          final button = find.ancestor(
            of: find.text(_retry),
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
          );
          final spend = tester
              .widget<ButtonStyleButton>(button.first)
              .onPressed!;
          spend();
          spend();
          await _pump(tester);
          expect(ticket['defenseRetryApproved'], isTrue);
          expect(p.combatTurnResources(), {
            ...before,
            'reactions': before['reactions']! - 1,
          });
          expect(find.text(_retry), findsNothing);
        } else {
          await p.requestDefenseRetry(ticket);
          expect(ticket['defenseRetryApproved'], isNot(true));
          expect(p.combatTurnResources(), before);
        }
        await _close(tester, state, p);
      },
    );
  }

  testWidgets('Old encounter cannot pay a retry or grant a free reaction', (
    tester,
  ) async {
    final (state, p, _, _) = await _open(tester, guest: false, inspire: false);
    await _tap(tester, find.widgetWithText(OutlinedButton, 'CM'));
    final ticket = state.onlineCombatRequests['check'] as Map<String, dynamic>;
    final before = p.combatTurnResources();
    ticket['encounterId'] = 'other';
    await p.requestDefenseRetry(ticket);
    expect(ticket['defenseRetryApproved'], isNot(true));
    expect(p.combatTurnResources(), before);
    ticket['status'] = 'resolved';
    ticket['freeReaction'] = true;
    expect(await p.spendCombatRoll(), isTrue);
    expect(ticket['reactionUsed'], isNot(true));
    expect(state.masterInitiativeActiveIndex, 1);
    await _close(tester, state, p);
  });

  testWidgets(
    'Riflessi offers a rescue and spends only the remaining fast reaction on a retry',
    (tester) async {
      final (state, p, _, _) = await _open(tester, guest: false, roll: 7);
      state.masterInitiativeTokens.first['reactionUsed'] = 1;
      state.notifyActiveSheetSummaryChanged();
      await _pump(tester);
      final before = p.combatTurnResources();
      expect(before['reactions'], 0);
      expect(before['fast'], 1);
      await _tap(tester, find.widgetWithText(OutlinedButton, 'Riflessi'));
      expect(find.byKey(_offer), findsOneWidget);
      await _tap(tester, _choice('Conferma tiro'));
      expect(
        state.onlineCombatRequests['check']['firstDefenseChoice'],
        'riflessi',
      );
      expect(p.combatTurnResources(), before);
      await _tap(tester, find.text(_retry));
      expect(p.combatTurnResources(), {...before, 'fast': 0});
      expect(find.text(_retry), findsNothing);
      expect(state.masterInitiativeActiveIndex, 0);
      expect(state.ispirazioniController.text, '2');
      await _close(tester, state, p);
    },
  );

  testWidgets('An unused double-defense reward belongs only to its own Fight', (
    tester,
  ) async {
    final (state, p, _, proposal) = await _open(
      tester,
      guest: false,
      reactions: false,
      inspire: false,
    );
    final old = <String, dynamic>{
      ...proposal,
      'id': 'old',
      'sourceFightInstance': 'previous',
      'status': 'resolved',
      'freeReaction': true,
    };
    state.onlineCombatRequests['old'] = old;
    await _tap(tester, find.widgetWithText(OutlinedButton, 'CM'));
    expect(find.text(_retry), findsNothing);
    final current = <String, dynamic>{
      ...old,
      'id': 'current',
      'sourceFightInstance': 'one',
    };
    state.onlineCombatRequests['current'] = current;
    state.notifyActiveSheetSummaryChanged();
    await _pump(tester);
    final before = p.combatTurnResources();
    await _tap(tester, find.text(_retry));
    expect(p.combatTurnResources(), before);
    expect(old['reactionUsed'], isNot(true));
    expect(current['reactionUsed'], isTrue);
    expect(state.onlineCombatRequests['check']['defenseRetryApproved'], isTrue);
    await _close(tester, state, p);
  });

  testWidgets(
    'Opposed final packet permits a single retry, duplicate delivery does not spend or roll again',
    (tester) async {
      final (state, p, room, proposal) = await _open(
        tester,
        roll: 2,
        attack: 15,
        inspire: false,
      );
      final before = p.combatTurnResources();
      final hp = p.currentHp();
      await _tap(tester, find.widgetWithText(OutlinedButton, 'CM'));
      expect(find.byKey(_review), findsNothing);
      expect(p.combatTurnResources(), before);
      expect(find.text(_retry), findsNothing);
      final packet = <String, dynamic>{
        ...proposal,
        'damage': 24,
        'natural': 10,
        'opposedRollFinal': true,
        'level': 0,
        'grade': 0,
        'firstDefense': 999,
        'defenseRetryUsed': true,
      }..remove('opposedRollReviewStage');
      p.receiveCombat('combat_attack', packet);
      p.receiveCombat('combat_attack', packet);
      await _pump(tester);
      final current =
          state.onlineCombatRequests['check'] as Map<String, dynamic>;
      expect(current['firstDefenseNatural'], 2);
      expect(current['firstDefense'], isNot(999));
      expect(p.currentHp(), hp);
      expect(find.text(_retry), findsOneWidget);
      await _tap(tester, find.text(_retry));
      expect(p.combatTurnResources(), {
        ...before,
        'reactions': before['reactions']! - 1,
      });
      final paid = p.combatTurnResources();
      final roll = _FixedDie(20);
      p.setSheetRollRandom(natural: roll);
      await _tap(tester, find.widgetWithText(OutlinedButton, 'CM'));
      p.receiveCombat('combat_attack', packet);
      await _pump(tester);
      expect(current['status'], 'resolved');
      expect(current['defenseNatural'], 20);
      expect(current['defense'], greaterThanOrEqualTo(15));
      expect(p.currentHp(), hp);
      expect(roll.draws, 1);
      expect(p.combatTurnResources(), paid);
      expect(room.sent.where((e) => e.$1 == 'combat_defense'), hasLength(1));
      expect(find.text(_retry), findsNothing);
      expect(tester.widget<EivaStage>(find.byType(EivaStage)).active, 'ENEMY');
      await _close(tester, state, p);
    },
  );
}
