import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/stage.dart';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_first_kill_owner_test.dart' show settlement;
import 'oculum_october27_resources_test.dart' show closeFixture;

typedef _Row = Map<String, dynamic>;
const _campaign = 'role-helper';
const _master = <String, dynamic>{
  'sessionId': 'role-master-session',
  'campaignId': _campaign,
  'authenticatedUserId': 'role-master',
  'authenticatedRole': 'master',
  'senderRole': 'master',
};

class _Room extends OculumRealtimeService {
  _Room()
    : super(
        roomId: 'role-return',
        playerName: 'Player',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = 'player';
  }
  @override
  bool get isConnected => true;
  final sheets = <_Row>[];
  @override
  Future<bool> sendSharedSheetConfirmed({
    required _Row sheet,
    required String campaignId,
    required String campaignName,
    required String sheetId,
    required String sheetName,
    required String ownerTag,
    required String senderRole,
    required String targetAudience,
    required bool fromMaster,
    required bool masterParty,
    List<String> targetTags = const [],
    List<String> allowClearFields = const [],
    String deliveryId = '',
  }) async {
    sheets.add({
      'sheetId': sheetId,
      'ownerTag': ownerTag,
      'deliveryId': deliveryId,
      'targetAudience': targetAudience,
      'sheet': jsonDecode(jsonEncode(sheet)),
    });
    return true;
  }
}

Future<void> _pump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pump();
}

void main() {
  testWidgets(
    'A new Role roster opens on the first living character with its own outside reactions',
    (tester) async {
      final (s, p) = await mountFight(tester);
      try {
        final tokens = s.masterInitiativeTokens as List<_Row>;
        final group = s.masterInitiativeGroups.first as _Row;
        final hero = tokens.first;
        hero.addAll({
          'status': 'acted',
          'fightInstanceId': 'F1',
          'actionTurnRound': 6,
          'reactionPoolRound': 6,
          'reactionUsed': 1,
          'reactionUsedRound': 6,
          'reactionFastUsed': 1,
          'kiExtraActions': 1,
        });
        tokens.insert(0, {
          'id': 'FALLEN',
          'side': 'party',
          'status': 'dead',
          'fightInstanceId': 'F1',
        });
        s.masterInitiativeRound = 6;
        group['rewardFightInstanceId'] = 'F1';
        p.recordCurrentEncounter();
        await p.finishEncounter('encounter_1', automatic: true);
        expect(group['combatEnded'], true);
        expect(p.fightActive(), false);
        expect(p.trackerActive(), true);
        expect(s.masterInitiativeActiveIndex, 1);
        expect(p.combatTurnStatus(), 'Role | Turno di Eroe');
        final r = p.combatTurnResources();
        expect(r['actions'], 1);
        expect(r['reactions']! + r['fast']!, 2);
        expect(r['fast'], inInclusiveRange(0, 1));
        expect(tokens[1]['reactionPoolRound'], 0);
        expect(tokens[1]['actionTurnRound'], 0);
        expect(tokens[1]['status'], 'active');
        final projected =
            (p.publicEncounter(group)['tokens'] as List)[1] as Map;
        expect(projected['outsideNormal'], r['reactions']);
        expect(projected['outsideFast'], r['fast']);
        expect(tokens.first['status'], 'dead');
        final before = jsonEncode(tokens);
        await p.finishEncounter('encounter_1', automatic: true);
        expect(jsonEncode(tokens), before);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
  testWidgets(
    'A critical escape keeps its first Role turn even if the whole party escaped',
    (tester) async {
      final (s, p) = await mountFight(tester);
      try {
        final tokens = s.masterInitiativeTokens as List<_Row>;
        tokens.first.addAll({
          'outsideFight': true,
          'outsideFirstPending': true,
          'outsideCritical': true,
          'status': 'fled',
          'eyeMemoryEscapeFightId': 'F1',
          'fightInstanceId': 'F1',
          'actionTurnRound': 0,
        });
        final group = s.masterInitiativeGroups.first as _Row;
        group['rewardFightInstanceId'] = 'F1';
        group['escapeFinishing'] = true;
        group['roleName'] = 'Rifugio';
        p.recordCurrentEncounter();
        await p.finishEncounter('encounter_1', automatic: true);
        expect(group['combatEnded'], true);
        expect(p.combatTurnResources(), {
          'actions': 1,
          'reactions': 0,
          'fast': 3,
        });
        expect(p.combatTurnStatus(), contains('Rifugio'));
        expect(tokens.first['outsideFirstPending'], false);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
  for (final earlyExit in [false, true]) {
    testWidgets(
      'PG returns to Role, keeps the campaign time and receives rewards once with shared sheets (early exit $earlyExit)',
      (tester) async {
        final (s, p) = await mountFight(tester);
        final room = _Room();
        final tag = p.ownerTag();
        final seen = <String>{};
        try {
          s.modalitaMaster = false;
          s.activeCampaignId = _campaign;
          s.realtimeService = room;
          s.realtimeUsers = <_Row>[
            {..._master, 'userId': 'role-master', 'role': 'master'},
          ];
          s.updateOculumHomeUi(() {
            s.paginaCorrente = 0;
            s.activeGameMod = '';
            s.temiOldSchool = false;
            s.nuovoDesignOculum = 'cattedrale';
            s.referenceSheetSection = 'general';
            s.datiCaricati = true;
            s.expController.text = '0';
            s.resilienzaController.text = '11';
            s.currentResilienzaController.text = '11';
            s.currentHpController.text = '53';
            s.oculumController.text = '24';
            s.currentOculumController.text = '21';
            p.invalidateDerivedCaches();
          });
          Future<void> receive(
            int revision, {
            bool ended = false,
            bool fled = false,
          }) async {
            final board = <_Row>[
              {
                'id': tag,
                'name': 'Vela',
                'side': 'ally',
                'status': fled ? 'fled' : 'active',
                'fightInstanceId': 'F1',
                'outsideFight': ended || fled,
                'actionUsed': false,
                'reactionPoolInitialized': true,
                'reactionPoolRound': ended ? 0 : 6,
                'reactionUsed': 0,
                'reactionFastUsed': 0,
                if (ended) ...{'outsideNormal': 1, 'outsideFast': 1},
              },
              if (!ended)
                {
                  'id': 'OPP',
                  'name': 'Falena',
                  'side': 'enemy',
                  'fightInstanceId': 'F1',
                  'status': 'ready',
                },
            ];
            final encounter = <String, dynamic>{
              'campaignId': _campaign,
              'encounterId': 'encounter_1',
              'fightInstanceId': 'F1',
              'fightStarted': !ended,
              'combatEnded': ended,
              'fightOrdinal': 6,
              'round': ended ? 0 : 6,
              'activeIndex': 0,
              'tokens': board,
            };
            final reward = settlement(tag, campaign: _campaign);
            (reward['firstKill'] as Map)['grade'] = 0;
            final envelope = <String, dynamic>{
              ..._master,
              // The closing revision can be produced in the same millisecond.
              'sentAt': fled || earlyExit
                  ? '2026-12-20T08:30:1$revision.000Z'
                  : '2026-12-20T08:30:12.000Z',
              'closed': false,
              'revision': revision,
              'serverSequence': revision,
              'snapshot': {
                ...encounter,
                'encounters': [encounter],
                'worldClock': {'seconds': 160, 'revision': 16, 'day': 1},
                if (ended) 'completedEncounterRewards': [reward],
              },
            };
            p.receiveRealtime('initiative_shared', envelope);
            await _pump(tester);
            for (final sent in room.sheets.toList()) {
              if (!seen.add(sent['deliveryId'])) continue;
              p.receiveRealtime('sheet_received_ack', {
                ..._master,
                'deliveryId': sent['deliveryId'],
                'ownerTag': tag,
                'receiverRole': 'master',
              });
            }
          }

          await receive(1);
          expect(p.fightActive(), true);
          expect(p.combatTurnStatus(), 'Fight VI | Azione Vela');
          final launch = find
              .byKey(const ValueKey('eiva_open_encounter_1'))
              .first;
          await tester.ensureVisible(launch);
          await tester.tap(launch);
          await _pump(tester);
          expect(find.byType(EivaStage), findsOneWidget);
          p.receiveRealtime('sheet_shared', {
            ..._master,
            'fromMaster': true,
            'masterParty': true,
            'targetAudience': 'players_party_full',
            'sheetId': 'PARTNER',
            'ownerTag': 'PARTNER',
            'sheetName': 'Guida',
            'sheet': {
              'id': 'PARTNER',
              'sheetTag': 'PARTNER',
              'nome': 'Guida',
              'inMasterParty': true,
              'tipoScheda': 'Personaggio',
            },
          });
          await _pump(tester);
          expect(s.realtimeSharedSheets, isNotEmpty);
          expect(room.sheets, isNotEmpty);
          if (earlyExit) {
            await receive(2, fled: true);
            expect(find.byType(EivaStage), findsNothing);
            expect(p.combatTurnStatus(), 'Role | Turno di Vela');
            expect(p.combatTurnEncounter()['fightStarted'], isTrue);
            expect(s.expController.text, '0');
          }
          await receive(3, ended: true);
          await receive(4, ended: true);
          expect(find.byType(EivaStage), findsNothing);
          expect(p.fightActive(), false);
          expect(p.trackerActive(), true);
          expect(p.currentHp(), 53);
          expect(s.currentOculumController.text, '21');
          expect(s.expController.text, '35');
          expect(room.sheets.last['targetAudience'], 'master_coMaster');
          expect(room.sheets.last['sheet']['currentHp'].toString(), '53');
          expect(room.sheets.last['sheet']['exp'].toString(), '35');
          expect(p.combatTurnResources(), {
            'actions': 1,
            'reactions': 1,
            'fast': 1,
          });
          expect(find.text('0:02'), findsWidgets);
          expect(find.text('Role | Turno di Vela'), findsWidgets);
          expect(find.text('Round 0'), findsNothing);
          expect(find.text('Fight VI | Azione Vela'), findsNothing);
        } finally {
          s.realtimeService = null;
          await closeFixture(tester, p);
        }
      },
    );
  }
}
