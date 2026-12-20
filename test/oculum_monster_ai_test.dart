import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'package:oculum/fight/stage.dart';
import 'oculum_monster_reactions_test.dart'
    show mountedMonster, placeMonster, move, fight;
import 'oculum_october27_resources_test.dart' show closeFixture;

typedef _Row = Map<String, dynamic>;
const _mind = ValueKey('eiva_monster_mind');

Future<void> launchMonsterFightFixture(
  WidgetTester tester,
  dynamic s, {
  bool training = false,
}) async {
  s.activeCampaignId = 'arena';
  s.masterInitiativeGroups.firstWhere(
    (g) => g['id'] == s.selectedMasterInitiativeGroupId,
  )['trainingMode'] = training;
  s.updateOculumHomeUi(() {
    s.paginaCorrente = 0;
    s.activeGameMod = '';
    s.temiOldSchool = false;
    s.nuovoDesignOculum = 'cattedrale';
    s.referenceSheetSection = 'general';
    s.datiCaricati = true;
  });
  await tester.pump();
  final launch = find.byKey(
    ValueKey('eiva_open_${s.selectedMasterInitiativeGroupId}'),
  );
  await tester.ensureVisible(launch.first);
  await tester.tap(launch.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  s.datiCaricati = false;
  expect(find.byType(EivaStage), findsOneWidget);
  expect(find.byKey(_mind), findsOneWidget);
}

Future<void> useMonsterPilot(WidgetTester tester, {bool once = false}) async {
  await tester.tap(find.byKey(_mind));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  final target = find.byKey(
    ValueKey(once ? 'monster_mind_once' : 'monster_mind_toggle'),
  );
  expect(target, findsOneWidget);
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  if (!once) {
    await tester.pump(const Duration(milliseconds: 1200));
  }
  await tester.pump();
}

Map<String, dynamic> pendingMonsterHit(
  dynamic s,
  OculumPerformanceProbe p, {
  String status = 'pending',
}) => {
  'id': 'duel',
  'scope': p.permissionScope,
  'encounterId': s.selectedMasterInitiativeGroupId,
  'sourceTag': p.ownerTag(),
  'targetTag': s.masterInitiativeTokens[1]['sheetTag'],
  'sourceFightInstance': fight,
  'targetFightInstance': fight,
  'sourceName': 'Eroe',
  'targetName': 'Testa di pietra',
  'attack': 90,
  'damage': 42,
  'damageTotal': 42,
  'choice': 'vc',
  'element': 'fisico',
  'effects': <_Row>[],
  'natural': 16,
  'difficulty': 'normale',
  'dieFaces': 20,
  'baseAttack': true,
  'status': status,
};

class _Host extends OculumRealtimeService {
  _Host()
    : super(
        roomId: 'room',
        playerName: 'Arbitro',
        onEvent: (_, _) {},
        onStatusChanged: (_) {},
        onPresenceChanged: (_) {},
      ) {
    authenticatedRole = 'master';
  }
  bool connected = true;
  final attacks = <_Row>[];
  @override
  bool get isConnected => connected;
  @override
  String get authenticatedUserId => 'master-fixture';
  @override
  Future<bool> sendCombatEvent(String event, _Row payload) async {
    if (event == 'combat_attack') {
      attacks.add(jsonDecode(jsonEncode(payload)) as _Row);
    }
    return false;
  }

  @override
  Future<void> sendInitiativeSnapshot({
    required _Row snapshot,
    required String campaignId,
    required String campaignName,
    required bool closed,
  }) async {}
  @override
  Future<void> sendPartyLog(String message) async {}
}

void main() {
  testWidgets(
    'Due cure osservate con Fulmine inducono a evitare Elettrico, senza spendere la forma',
    (tester) async {
      final skill = move('danno', 13, mode: 'prossima_azione');
      skill.forme.single.effettiStrutturati.single.elementType = 'Elettrico';
      final (s, p) = await mountedMonster(tester, skills: [skill]);
      try {
        final actor = s.masterInitiativeTokens.last;
        actor['totalPower'] = 350;
        for (int i = 0; i < 2; i++) {
          final id = 'wrong-$i';
          s.onlineCombatRequests[id] = <String, dynamic>{
            ...pendingMonsterHit(s, p, status: 'resolved'),
            'id': id,
            'sourceTag': actor['sheetTag'],
            'targetTag': p.ownerTag(),
            'element': 'Fulmine',
            'outcome': 'full',
            'damageReceipt': {
              'hpLost': 0,
              'shieldLost': 0,
              'oculumShieldLost': 0,
              'temporaryHpLost': 0,
            },
            'damageDisplayImpact': {'hpGained': 8},
          };
        }
        p.turn();
        final req = s.onlineCombatRequests.values.last;
        expect(req['baseAttack'], true);
        expect(req['element'], isNot('Elettrico'));
        expect(s.schedePersonaggio.last['currentVolonta'], '8');
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  for (final online in [false, true]) {
    testWidgets(
      'Non controlla preparativi privati o allenamento collegato $online',
      (tester) async {
        final (s, p) = await mountedMonster(tester, enabled: false);
        try {
          s.masterInitiativeGroups.first['masterOnlyDraft'] = true;
          if (online) s.realtimeService = _Host();
          p.turn();
          await launchMonsterFightFixture(tester, s, training: online);
          await tester.tap(find.byKey(_mind));
          await tester.pump(const Duration(seconds: 3));
          expect(find.byKey(const ValueKey('monster_mind_once')), findsNothing);
          expect(s.onlineCombatRequests, isEmpty);
          expect(s.masterInitiativeTokens.last['actionUsed'], isFalse);
        } finally {
          s.realtimeService = null;
          await closeFixture(tester, p);
        }
      },
    );
  }

  testWidgets(
    'Creator in locale, solo l’allenamento già iniziato attiva il comando esplicito',
    (tester) async {
      final (s, p) = await mountedMonster(tester, enabled: false);
      try {
        final owner = p.ownerTag(),
            monster = s.schedePersonaggio.last['sheetTag'] as String;
        s.activeCampaignId = 'arena';
        expect(
          p.prepareFightCreator(
            assignments: {owner: 'ally', monster: 'enemy'},
            trainingMode: true,
          ),
          isTrue,
        );
        final group = s.masterInitiativeGroups.last as _Row;
        final id = group['id'] as String;
        expect(group['masterOnlyDraft'], true);
        expect(group['published'], false);
        p.startFight(id);
        if (s.masterInitiativeTokens[s
                .masterInitiativeActiveIndex]['sheetTag'] !=
            monster) {
          p.turn();
        }
        expect(
          s.masterInitiativeTokens[s.masterInitiativeActiveIndex]['sheetTag'],
          monster,
        );
        await launchMonsterFightFixture(tester, s, training: true);
        await useMonsterPilot(tester, once: true);
        expect(p.ownerTag(), owner);
        expect(s.onlineCombatRequests, hasLength(1));
        final req = s.onlineCombatRequests.values.single;
        expect(req['sourceTag'], monster);
        expect(req['targetTag'], owner);
        expect(req['encounterId'], id);
        expect(req['localTrainingOnly'], true);
        expect(group['published'], false);
        final room = _Host();
        s.realtimeService = room;
        group.remove('masterOnlyDraft');
        group['published'] = true;
        s.masterInitiativePublished = true;
        await p.retryCombat();
        expect(room.attacks, isEmpty);
      } finally {
        s.realtimeService = null;
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets(
    'Un solo costo e un solo tiro nel reinvio al cambio di connessione',
    (tester) async {
      final (s, p) = await mountedMonster(
        tester,
        enabled: false,
        skills: [move('danno', 13, mode: 'prossima_azione')],
      );
      try {
        final room = _Host();
        s.realtimeService = room;
        s.masterInitiativePublished = true;
        s.masterInitiativeGroups.first['published'] = true;
        s.masterInitiativeTokens.last['totalPower'] = 350;
        p.recordCurrentEncounter();
        p.turn();
        await launchMonsterFightFixture(tester, s);
        await useMonsterPilot(tester);
        expect(room.attacks, isNotEmpty);
        final packet = room.attacks.first;
        expect(room.attacks, everyElement(equals(packet)));
        expect(packet['activityResource'], 'azione');
        expect(packet['senderRole'], 'master');
        expect(packet['baseAttack'], false);
        expect(packet.containsKey('reason'), false);
        expect(packet.containsKey('skills'), false);
        expect(packet.containsKey('totalPower'), false);
        expect(packet['turnResourceSpends'], isEmpty);
        expect(s.schedePersonaggio.last['currentVolonta'], '7');
        expect(s.masterInitiativeActiveIndex, 0);
        final other = _Host();
        s.realtimeService = other;
        await p.retryCombat();
        expect(other.attacks, [packet]);
        s.onlineCombatRequests.values.single['attackAcknowledged'] = true;
        await p.retryCombat();
        await tester.pump(const Duration(seconds: 3));
        expect(other.attacks, [packet]);
        expect(s.schedePersonaggio.last['currentVolonta'], '7');
        expect(s.masterInitiativeActiveIndex, 0);
      } finally {
        s.realtimeService = null;
        await closeFixture(tester, p);
      }
    },
  );
  for (final block in [
    'background',
    'lent',
    'offline',
    'player',
    'hidden',
    'off',
  ]) {
    testWidgets(
      'Stop prima della decisione quando cambia la condizione $block',
      (tester) async {
        final (s, p) = await mountedMonster(tester, enabled: false);
        try {
          final room = _Host();
          s.realtimeService = room;
          s.masterInitiativePublished = true;
          s.masterInitiativeGroups.first['published'] = true;
          p.recordCurrentEncounter();
          p.turn();
          await launchMonsterFightFixture(tester, s);
          await tester.tap(find.byKey(_mind));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 330));
          await tester.tap(find.byKey(const ValueKey('monster_mind_toggle')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 340));
          switch (block) {
            case 'background':
              s.appOculumInBackground = true;
            case 'lent':
              s.realtimeUsers.add(<String, dynamic>{
                'role': 'player',
                'activeSheetTag': s.masterInitiativeTokens.last['sheetTag'],
              });
            case 'offline':
              room.connected = false;
            case 'player':
              room.authenticatedRole = 'player';
            case 'hidden':
              s.masterInitiativeTokens.last['hidden'] = true;
            case 'off':
              await useMonsterPilot(tester);
          }
          await tester.pump(const Duration(seconds: 3));
          expect(room.attacks, isEmpty);
          expect(s.onlineCombatRequests, isEmpty);
          expect(s.masterInitiativeTokens.last['actionUsed'], isFalse);
          expect(s.masterInitiativeActiveIndex, 1);
        } finally {
          s.realtimeService = null;
          s.appOculumInBackground = false;
          await closeFixture(tester, p);
        }
      },
    );
  }

  testWidgets('Un solo comando esplicito, costo e passaggio del turno reali', (
    tester,
  ) async {
    final (s, p) = await mountedMonster(tester, enabled: false);
    try {
      p.turn();
      final owner = p.ownerTag();
      await launchMonsterFightFixture(tester, s);
      await tester.pump(const Duration(seconds: 3));
      expect(s.onlineCombatRequests, isEmpty);
      expect(s.masterInitiativeActiveIndex, 1);
      await useMonsterPilot(tester, once: true);
      expect(s.onlineCombatRequests, hasLength(1));
      final req = s.onlineCombatRequests.values.single;
      expect(req['activityResource'], 'azione');
      expect(req['targetTag'], owner);
      expect(req['status'], 'pending');
      expect(req['natural'], inInclusiveRange(1, 20));
      expect(s.masterInitiativeActiveIndex, 0);
      expect(p.ownerTag(), owner);
      expect(s.masterInitiativeTokens[1]['actionUsed'], isTrue);
      await tester.pump(const Duration(seconds: 3));
      expect(s.onlineCombatRequests, hasLength(1));
      expect(p.ownerTag(), owner);
    } finally {
      await closeFixture(tester, p);
    }
  });

  testWidgets(
    'Allenamento dalla scheda PG, il mostro si difende senza fargli spendere nulla',
    (tester) async {
      final (s, p) = await mountedMonster(tester, enabled: false);
      try {
        final owner = p.ownerTag(), before = p.currentHp();
        await launchMonsterFightFixture(tester, s, training: true);
        s.onlineCombatRequests['duel'] = pendingMonsterHit(s, p);
        tester.view.physicalSize = const Size(390, 844);
        await tester.pump();
        await useMonsterPilot(tester);
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 440));
        }
        final req = s.onlineCombatRequests['duel'];
        expect(req['status'], 'resolved');
        expect(req['defenseChoice'], isNotEmpty);
        expect(req['defenseNatural'], inInclusiveRange(1, 20));
        expect(s.masterInitiativeActiveIndex, 0);
        expect(s.masterInitiativeTokens[1]['reactionUsed'], 0);
        expect(p.ownerTag(), owner);
        expect(p.currentHp(), before);
        final lost = req['damageReceipt']['hpLost'] as int;
        expect(lost, isPositive);
        expect(s.schedePersonaggio.last['currentHp'], '${90 - lost}');
        expect(find.byType(EivaStage), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  for (final pt in [15, 350]) {
    testWidgets(
      'Due schivate osservate cambiano il bersaglio a PT $pt senza bonus',
      (tester) async {
        final (s, p) = await mountedMonster(tester);
        try {
          final next = placeMonster(s, p, hp: 90, team: 'ally');
          final actor = s.masterInitiativeTokens[1] as _Row;
          actor['totalPower'] = pt;
          for (var i = 0; i < 2; i++) {
            final id = 'blocked-$i';
            s.onlineCombatRequests[id] = <String, dynamic>{
              ...pendingMonsterHit(s, p, status: 'resolved'),
              'id': id,
              'sourceTag': actor['sheetTag'],
              'targetTag': next,
              'defenseChoice': 'riflessi',
              'outcome': 'avoided',
            };
          }
          p.turn();
          final result = s.onlineCombatRequests.values.last;
          expect(result['targetTag'], pt > 200 ? p.ownerTag() : next);
          expect(result['natural'], inInclusiveRange(1, 20));
          expect(result['activityResource'], 'reazione');
          expect(result['damage'], isPositive);
          expect(result.containsKey('ptBonus'), isFalse);
        } finally {
          await closeFixture(tester, p);
        }
      },
    );
  }

  testWidgets(
    'Una scelta in attesa non sopravvive al ripristino della stessa campagna',
    (tester) async {
      final (s, p) = await mountedMonster(tester, enabled: false);
      try {
        p.turn();
        await launchMonsterFightFixture(tester, s, training: true);
        final previous = jsonDecode(jsonEncode(p.campaignSnapshot())) as _Row;
        await tester.tap(find.byKey(_mind));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.byKey(const ValueKey('monster_mind_toggle')));
        await tester.pump();
        p.loadCampaign(previous, replaceStore: true);
        await tester.pump(const Duration(seconds: 3));
        expect(s.onlineCombatRequests, isEmpty);
        expect(s.masterInitiativeTokens[1]['actionUsed'], isFalse);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets(
    'La cura usa una forma disponibile e paga solo la scheda del mostro',
    (tester) async {
      final (s, p) = await mountedMonster(
        tester,
        hp: 3,
        will: 3,
        enabled: false,
        skills: [move('cura', 6, cost: 2)],
      );
      try {
        p.turn();
        final owner = p.ownerTag();
        await launchMonsterFightFixture(tester, s, training: true);
        await useMonsterPilot(tester);
        expect(p.ownerTag(), owner);
        expect(s.masterInitiativeActiveIndex, 0);
        expect(s.schedePersonaggio.last['currentHp'], '9');
        expect(s.schedePersonaggio.last['currentVolonta'], '1');
        expect(s.onlineCombatRequests, isEmpty);
        await tester.pump(const Duration(seconds: 3));
        expect(s.schedePersonaggio.last['currentVolonta'], '1');
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
}
