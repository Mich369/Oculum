import 'dart:async';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:oculum/fight/stage.dart';
import 'oculum_eiva_integration_test.dart' show openEivaForTest;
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

Future<void> _pump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 490));
}

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  expect(target, findsWidgets, reason: key);
  await tester.ensureVisible(target.first);
  await tester.pump();
  await tester.tap(target.first);
  await _pump(tester);
}

class _Room extends OculumRealtimeService {
  _Room()
    : super(
        roomId: 'stanza-test',
        playerName: 'Custode',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = 'master';
  }
  @override
  bool get isConnected => true;
  @override
  String get roomSessionId => 'session-master';
  @override
  String get authenticatedUserId => 'account-master';
  @override
  Future<void> sendPartyLog(String message) async {}
  @override
  Future<bool> sendCombatEvent(
    String event,
    Map<String, dynamic> payload,
  ) async => true;
  @override
  Future<void> sendInitiativeSnapshot({
    required Map<String, dynamic> snapshot,
    required String campaignId,
    required String campaignName,
    required bool closed,
  }) async {}
}

void main() {
  testWidgets(
    'Un Master autenticato passa da un mostro al successivo durante il salvataggio',
    (tester) async {
      _art(tester);
      final (state, p) = await mountFight(tester);
      final room = _Room();
      final encounter = state.selectedMasterInitiativeGroupId as String;
      final sheets = state.schedePersonaggio as List<Map<String, dynamic>>;
      for (final name in ['Moscerino', 'Falena']) {
        sheets.add({
          ...jsonDecode(jsonEncode(p.snapshot())) as Map<String, dynamic>,
          'id': '',
          'sheetTag': '',
          'tipoScheda': 'Mostro',
          'nome': name,
        });
      }
      p.ensureSheetTags();
      final tags = [for (final sheet in sheets) sheet['sheetTag'] as String];
      final tokens = state.masterInitiativeTokens as List<Map<String, dynamic>>;
      for (var i = 0; i < 3; i++) {
        tokens[i].addAll({
          'sheetTag': tags[i],
          'id': tags[i],
          'name': sheets[i]['nome'],
          'type': i == 0 ? 'Personaggio' : 'Mostro',
          'fightTeamId': const ['ally', 'enemy', 'team:spine'][i],
          'fightInstanceId': 'stanza-1',
          'actionUsed': i == 1,
          'status': ['ready', 'acted', 'active'][i],
        });
      }
      state.masterInitiativeActiveIndex = 2;
      p.recordCurrentEncounter();
      state.masterInitiativeGroups.first.addAll({
        'fightStarted': true,
        'fightInstanceId': 'stanza-1',
      });
      sheets[0]['realtimeSharedSheet'] = true;
      sheets[0]['realtimeSourceSheetTag'] = tags[0];
      state.schedaCorrente = 1;
      p.load(sheets[1]);
      state.activeCampaignId = 'campagna-test';
      state.modalitaMaster = true;
      state.isMasterHost = true;
      state.sonoCoMaster = false;
      state.realtimeService = room;
      state.realtimeUsers = <Map<String, dynamic>>[
        {
          'userId': 'account-master',
          'sessionId': 'session-master',
          'role': 'master',
          'activeSheetTag': tags[1],
          'localSheetTags': tags.sublist(1),
          'campaignId': 'campagna-test',
        },
        {
          'userId': 'account-player',
          'sessionId': 'session-player',
          'role': 'player',
          'activeSheetTag': tags[0],
          'localSheetTags': [tags[0]],
          'campaignId': 'campagna-test',
        },
      ];
      state.updateOculumHomeUi(() {
        state.paginaCorrente = 9;
        state.masterCategory = 'combat';
        state.activeGameMod = '';
        state.temiOldSchool = false;
        state.nuovoDesignOculum = 'cattedrale';
        state.referenceSheetSection = 'general';
        state.datiCaricati = true;
        state.tutorialCompletato = true;
      });
      final request = <String, dynamic>{
        'id': 'hit',
        'kind': 'attack',
        'scope': p.permissionScope,
        'encounterId': encounter,
        'sourceTag': tags[1],
        'targetTag': tags[0],
        'status': 'pending',
        'sourceFightInstance': 'stanza-1',
        'targetFightInstance': 'stanza-1',
        'attack': 20,
        'natural': 11,
        'damage': 25,
        'attackAcknowledged': true,
      };
      // A locally created attack can be appended before the next packet
      // trims completed history. Never truncate this newest request.
      for (var i = 0; i < 200; i++) {
        state.onlineCombatRequests['old-$i'] = <String, dynamic>{
          'id': 'old-$i',
          'encounterId': 'other',
          'status': 'resolved',
        };
      }
      state.onlineCombatRequests['hit'] = request;
      final gate = Completer<void>();
      final writes = <bool>[];
      final drain =
          state.saveRequestQueue.enqueue(
                soloLocal: true,
                write: (bool local) async {
                  writes.add(local);
                  await gate.future;
                },
              )
              as Future<void>;
      await _pump(tester);
      expect(p.realtimeLocalRole, 'master');
      await _tap(tester, 'eiva_open_$encounter');
      EivaStage scene() => tester.widget<EivaStage>(find.byType(EivaStage));
      expect(scene().active, tags[2]);
      expect(scene().viewerTeam, 'enemy');
      await _tap(tester, 'eiva_participants');
      await _tap(tester, 'eiva_participant_${tags[2]}');

      await _tap(tester, 'eiva_control_${tags[2]}');
      for (var i = 0; i < 4; i++) {
        await _pump(tester);
      }
      expect(p.ownerTag(), tags[2]);
      expect(find.byType(EivaStage), findsOneWidget);
      expect(scene().active, tags[2]);
      expect(scene().viewerTeam, 'team:spine');
      expect(state.selectedMasterInitiativeGroupId, encounter);
      expect(state.masterInitiativeTokens[1]['actionUsed'], isTrue);
      expect(state.onlineCombatRequests, hasLength(200));
      expect(state.onlineCombatRequests.containsKey('old-0'), isFalse);
      expect(state.onlineCombatRequests['hit'], equals(request));
      final answer = <String, dynamic>{
        ...request,
        'scope': p.permissionScope,
        'campaignId': p.permissionCampaignId,
        'status': 'resolved',
        'senderTag': tags[0],
        'senderRole': 'player',
        'sessionId': 'session-player',
        'defense': 26,
        'defenseNatural': 14,
        'defenseChoice': 'cm',
        'outcome': 'avoided',
        'damageReceipt': {'hpLost': 0, 'shieldLost': 0},
      };
      p.receiveCombat('combat_defense', answer);
      p.receiveCombat('combat_defense', {...answer, 'defense': 1});
      await _pump(tester);
      expect(state.onlineCombatRequests['hit']['defense'], 26);
      expect(state.onlineCombatRequests['hit']['status'], 'resolved');
      gate.complete();
      await drain;
      await _pump(tester);
      expect(writes, contains(false));
      expect(scene().viewerTeam, 'team:spine');
      expect(find.byType(EivaStage), findsOneWidget);
      expect(tester.takeException(), isNull);
      state.datiCaricati = false;
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'Only a Master can control their local monsters without advancing the turn',
    (tester) async {
      _art(tester);
      final (state, p, owner, encounter, group, roster, _) =
          await openEivaForTest(tester, false);
      state.datiCaricati = false;
      final sheets = state.schedePersonaggio as List<Map<String, dynamic>>;
      for (final kind in ['Mostro', 'Mini Boss', 'Personaggio']) {
        sheets.add({
          ...jsonDecode(jsonEncode(p.snapshot())) as Map<String, dynamic>,
          'id': '',
          'sheetTag': '',
          'tipoScheda': kind,
          'nome': 'Prova ${sheets.length}',
        });
      }
      p.ensureSheetTags();
      final tags = [for (final sheet in sheets) sheet['sheetTag'] as String];
      for (var i = 1; i < 4; i++) {
        roster[i].addAll({
          'sheetTag': tags[i],
          'id': tags[i],
          'type': sheets[i]['tipoScheda'],
          'fightTeamId': i == 2 ? 'neutral' : 'team:red',
        });
      }
      roster[1]['actionUsed'] = true;
      roster[1]['reactionsRemaining'] = 1;
      group['tokens'] = roster;
      p.recordCurrentEncounter();
      state.notifyActiveSheetSummaryChanged();
      await _pump(tester);

      EivaStage scene() => tester.widget<EivaStage>(find.byType(EivaStage));
      expect(scene().viewerTeam, 'team:blue');

      Future<void> choose(int i) async {
        await _tap(tester, 'eiva_participants');
        await _tap(tester, 'eiva_participant_${tags[i]}');
      }

      Future<void> control(int i) async {
        await choose(i);
        await _tap(tester, 'eiva_control_${tags[i]}');
        for (var n = 0; n < 4; n++) {
          await _pump(tester);
        }
        expect(p.ownerTag(), tags[i]);
        expect(find.byType(EivaStage), findsOneWidget);
        expect(scene().active, owner);
        expect(scene().viewerTeam, i == 2 ? 'neutral' : 'team:red');
        expect(state.selectedMasterInitiativeGroupId, encounter);
        expect(state.masterInitiativeTokens[1]['actionUsed'], isTrue);
        expect(state.masterInitiativeTokens[1]['reactionsRemaining'], 1);
        expect(p.attackTargetTags(), contains(owner));
      }

      await choose(3);
      expect(find.text('Controlla'), findsNothing);
      await tester.binding.handlePopRoute();
      await _pump(tester);
      await control(1);
      await control(2);
      final attack = <String, dynamic>{
        'id': 'hit',
        'kind': 'attack',
        'targetTag': tags[1],
        'targetName': 'Guardia',
        'sourceTag': owner,
        'scope': p.permissionScope,
        'encounterId': encounter,
        'status': 'pending',
        'targetFightInstance': 'active-1',
      };
      state.onlineCombatRequests['hit'] = attack;
      state.notifyActiveSheetSummaryChanged();
      await _pump(tester);
      await _tap(tester, 'eiva_actions');
      final button = find.byKey(ValueKey('eiva_defend_${tags[1]}'));
      final stale = tester.widget<OutlinedButton>(button).onPressed!;
      attack['targetFightInstance'] = 'another';
      stale();
      state.notifyActiveSheetSummaryChanged();
      await _pump(tester);
      expect(button, findsNothing);
      expect(p.ownerTag(), tags[2]);
      attack['targetFightInstance'] = 'active-1';
      state.notifyActiveSheetSummaryChanged();
      await _pump(tester);
      await _tap(tester, 'eiva_defend_${tags[1]}');
      for (var n = 0; n < 5; n++) {
        await _pump(tester);
      }
      expect(p.ownerTag(), tags[1]);
      expect(scene().active, owner);
      expect(scene().viewerTeam, 'team:red');
      expect(find.byType(EivaStage), findsOneWidget);
      expect(find.text('Skill e protezioni'), findsOneWidget);
      expect(find.text('CM'), findsWidgets);
      expect(state.onlineCombatRequests['hit']['status'], 'pending');
      expect(state.masterInitiativeTokens[1]['reactionsRemaining'], 1);
      expect(state.masterInitiativeActiveIndex, 0);
      stale();
      await tester.binding.handlePopRoute();
      await _pump(tester);
      await _tap(tester, 'eiva_participants');
      await _tap(tester, 'eiva_participant_${tags[2]}');
      sheets[2]['realtimeSharedSheet'] = true;
      state.notifyActiveSheetSummaryChanged();
      await tester.pump();
      expect(find.text('Controlla'), findsNothing);
      await closeFixture(tester, p);
    },
  );

  for (final guest in [false, true]) {
    testWidgets(
      '${guest ? "Ospite" : "Master"} · la squadra dipende dalla scheda visibile, mai dal turno o dal nome',
      (tester) async {
        _art(tester);
        final (state, p, owner, _, _, roster, shared) = await openEivaForTest(
          tester,
          guest,
        );
        state.datiCaricati = false;
        final tokens = guest ? shared['tokens'] as List : roster;
        state.scudoCriticoController.text = '10';
        tokens[1]['scudoCritico'] = 2;
        tokens[1]['criticalShields'] = 2;
        final player = tokens.first as Map;
        final sheet = state.schedePersonaggio[state.schedaCorrente] as Map;
        EivaStage scene() => tester.widget<EivaStage>(find.byType(EivaStage));
        Future<void> refresh(String? team) async {
          state.notifyActiveSheetSummaryChanged();
          await tester.pump();
          expect(scene().viewerTeam, team);
          final privateShields = scene().actors.where(
            (actor) => actor.criticalShields != null,
          );
          if (team == null) {
            expect(privateShields, isEmpty);
          } else {
            expect(privateShields.single.id, owner);
            expect(privateShields.single.criticalShields, 3);
            expect(
              find.byKey(ValueKey(('eiva_critical', owner))),
              findsOneWidget,
            );
          }
          expect(scene().active, 'ENEMY');
          expect(p.ownerTag(), owner);
          expect(tester.takeException(), isNull);
        }

        // Every public name can be masked. Team IDs remain authoritative
        // even for enemy-side players and the neutral fourth contingent.
        for (final token in tokens) {
          token['name'] = '???';
        }
        player
          ..['side'] = 'enemy'
          ..['fightTeamId'] = 'team:spine';
        tokens[1]['fightTeamId'] = 'team:rose';
        tokens[2]['fightTeamId'] = 'team:mare';
        tokens[3]['fightTeamId'] = 'neutral';
        if (guest) {
          shared['activeIndex'] = 1;
        } else {
          state.masterInitiativeActiveIndex = 1;
        }
        await refresh('team:spine');
        expect(scene().actors.map((a) => a.team).toSet(), hasLength(4));
        expect(scene().actors.firstWhere((a) => a.id == owner).name, '???');
        player['fightTeamId'] = 'neutral';
        tokens[3]['fightTeamId'] = 'team:spine';
        await refresh('neutral');
        expect(scene().actors.firstWhere((a) => a.id == owner).neutral, isTrue);
        player.remove('fightTeamId');
        await refresh('enemy');
        player['side'] = 'party';
        await refresh('ally');

        // A temporary duplicate is not an alternate point of view. Even
        // when listed first it must not replace the real sheet.
        final extra = Map<String, dynamic>.from(player)
          ..['temporaryTurn'] = true
          ..['fightTeamId'] = 'team:rose';
        tokens[0] = extra;
        tokens.add(player);
        await refresh('ally');
        expect(scene().actors.where((a) => a.id == owner), hasLength(1));
        tokens.removeLast();
        await refresh(null);
        tokens[0] = player;
        await refresh('ally');

        // A masked but identified owner differs from a hidden token,
        // a forgotten character, or a copy owned by another user.
        for (final flag in ['hidden', 'visible', 'forgottenByBalena']) {
          player[flag] = flag != 'visible';
          await refresh(null);
          if (guest && flag != 'forgottenByBalena') {
            expect(scene().actors.any((a) => a.id == owner), isFalse);
          }
          player.remove(flag);
          await refresh('ally');
        }
        sheet['realtimeSharedSheet'] = true;
        await refresh(null);
        sheet.remove('realtimeSharedSheet');
        await refresh('ally');
        state.realtimeService = null;
        await closeFixture(tester, p);
      },
    );
  }

  testWidgets(
    'Un turno extra pubblicato non ruota il campo né rivela una pedina nascosta',
    (tester) async {
      _art(tester);
      final (state, p, owner, encounter, group, roster, _) =
          await openEivaForTest(tester, true);
      state.datiCaricati = false;
      final player = roster.first;
      player['fightTeamId'] = 'neutral';
      final extra = <String, dynamic>{
        ...player,
        'id': 'duplicate-$owner',
        'sourceTokenId': player['id'],
        'temporaryTurn': true,
        'duplicateAction': true,
        'name': 'Azione extra',
        // A fresh initiative copy can arrive with an older affiliation.
        'fightTeamId': 'enemy',
      };
      Future<void> publish() async {
        state.realtimeVisibleInitiativeSnapshot = p.publicEncounter(
          <String, dynamic>{
            ...group,
            'id': encounter,
            'activeIndex': 0,
            'fightStarted': true,
            'tokens': [extra, roster[1], player],
          },
        );
        state.notifyActiveSheetSummaryChanged();
        await _pump(tester);
      }

      EivaStage scene() => tester.widget<EivaStage>(find.byType(EivaStage));
      await publish();
      expect(scene().viewerTeam, 'neutral');
      expect(scene().active, owner);
      expect(scene().actors.singleWhere((a) => a.id == owner).team, 'neutral');
      player['hidden'] = true;
      await publish();
      expect(scene().viewerTeam, isNull);
      expect(scene().actors.any((a) => a.id == owner), isFalse);
      expect(scene().active, isEmpty);
      player.remove('hidden');
      await publish();
      expect(scene().viewerTeam, 'neutral');
      expect(scene().active, owner);
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );

  testWidgets('A guest cannot control or defend a Master monster', (
    tester,
  ) async {
    _art(tester);
    final (state, p, owner, encounter, _, _, _) = await openEivaForTest(
      tester,
      true,
    );
    state.datiCaricati = false;
    state.onlineCombatRequests['hit'] = <String, dynamic>{
      'id': 'hit',
      'scope': p.permissionScope,
      'encounterId': encounter,
      'targetTag': 'ENEMY',
      'sourceTag': owner,
      'status': 'pending',
      'kind': 'attack',
    };
    state.notifyActiveSheetSummaryChanged();
    await _tap(tester, 'eiva_participants');
    await _tap(tester, 'eiva_participant_ENEMY');
    expect(find.byKey(const ValueKey('eiva_defend_ENEMY')), findsNothing);
    expect(find.byKey(const ValueKey('eiva_control_ENEMY')), findsNothing);
    expect(p.ownerTag(), owner);
    state.realtimeService = null;
    await closeFixture(tester, p);
  });
}
