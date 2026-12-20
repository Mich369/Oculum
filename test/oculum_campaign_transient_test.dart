import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

class _Room extends OculumRealtimeService {
  _Room([String role = 'player'])
    : super(
        roomId: 'stanza-prima',
        playerName: 'Luna',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = role;
  }
  final outbound = <String>[];
  final costs = <Map<String, dynamic>>[];
  final closed = Completer<void>();
  @override
  Future<void> dispose() async {
    if (!closed.isCompleted) closed.complete();
  }

  @override
  bool get isConnected => !closed.isCompleted;
  @override
  String get authenticatedUserId => 'account-finto';
  @override
  Future<void> sendPartyLog(String message) async {}
  @override
  Future<void> sendHpChanged({required String healthLabel}) async {}
  @override
  Future<bool> sendCombatEvent(
    String event,
    Map<String, dynamic> payload,
  ) async {
    if (payload['helpMode'] == 'turn_resource') costs.add(payload);
    return true;
  }

  @override
  Future<bool> sendSharedSheetConfirmed({
    required Map<String, dynamic> sheet,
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
    outbound.add('$campaignId|$sheetId|${sheet['nome']}');
    return true;
  }
}

Map<String, dynamic> _snapshot(OculumPerformanceProbe p, String id) {
  final m =
      jsonDecode(jsonEncode(p.campaignSnapshot())) as Map<String, dynamic>;
  m['id'] = id;
  m['name'] = id;
  m['schedePersonaggio'][0]['nome'] = 'Personaggio-$id';
  return m;
}

void main() {
  testWidgets(
    'La scheda di B non raggiunge la stanza di A durante il debounce Vita',
    (tester) async {
      final (s, p) = await mountFight(tester);
      s.activeCampaignId = 'A';
      final b = _snapshot(p, 'B')..['modalitaMaster'] = false;
      final room = _Room();
      s.modalitaMaster = false;
      s.isMasterHost = false;
      s.sonoCoMaster = false;
      s.realtimeService = room;
      s.realtimeAutoReconnectEnabled = true;
      s.realtimeVisibleInitiativeSnapshot = <String, dynamic>{
        'campaignId': 'campagna-staff-A',
        'fightStarted': true,
        'encounterId': 'encounter_1',
        'tokens': [...s.masterInitiativeTokens as List],
      };
      s.realtimeSelectedEncounterId = 'encounter_1';
      s.realtimeSharedSheets.add(<String, dynamic>{
        'sheet': {'nome': 'Segreto-A'},
      });
      s.currentHpController.text = '11';
      await p.damageResolved(1, bypassDefense: true, resolvedResistance: true);
      expect(s.realtimeSheetShareDebounceTimer?.isActive, isTrue);
      p.loadCampaign(b);
      await tester.pump(const Duration(milliseconds: 800));
      expect(room.outbound, isEmpty);
      expect(s.realtimeService, isNull);
      expect(room.closed.isCompleted, isTrue);
      expect(s.realtimeAutoReconnectEnabled, isFalse);
      expect(s.realtimeSharedSheets, isEmpty);
      expect(s.realtimeSelectedEncounterId, isEmpty);
      expect(s.realtimeVisibleInitiativeSnapshot, isEmpty);
      expect(p.permissionCampaignId, 'B');
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'Annulla e ripristina rimangono nella propria campagna anche con lo stesso tag',
    (tester) async {
      final (s, p) = await mountFight(tester);
      s.activeCampaignId = 'A';
      s.nomeController.text = 'Prima-A';
      p.saveSheet();
      s.nomeController.text = 'Dopo-A';
      p.saveSheet();
      final a = _snapshot(p, 'A');
      a['schedePersonaggio'][0]['nome'] = 'Dopo-A';
      final b = _snapshot(p, 'B');
      expect(s.undoHistory, isNotEmpty);
      final old = (s.undoHistory as List).length;
      p.loadCampaign(b);
      for (var i = 0; i < old + 2; i++) {
        p.undo();
        expect(s.nomeController.text, 'Personaggio-B');
      }
      p.loadCampaign(a);
      for (var i = 0; i < 4 && s.nomeController.text != 'Prima-A'; i++) {
        p.undo();
      }
      expect(s.nomeController.text, 'Prima-A');
      p.loadCampaign(b);
      p.redo();
      expect(s.nomeController.text, 'Personaggio-B');
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'Una spesa locale non viaggia in una nuova campagna con la stessa scheda e Fight',
    (tester) async {
      final (s, p) = await mountFight(tester);
      s.activeCampaignId = 'A';
      final b = _snapshot(p, 'B');
      final a = _snapshot(p, 'A');
      expect(await p.spendCombatRoll(), isTrue);
      final spend = s.pendingOnlineCombatTurnResourceSpends.single['id'];
      s.onlineCombatRequests['fuga-A'] = <String, dynamic>{
        'id': 'fuga-A',
        'scope': p.permissionScope,
        'kind': 'escape',
        'encounterId': 'encounter_1',
        'status': 'pending',
      };
      p.loadCampaign(b);
      final service = _Room();
      s.realtimeService = service;
      await p.flushTurnResourceSpends();
      expect(service.costs, isEmpty);
      expect(s.pendingOnlineCombatTurnResourceSpends, isEmpty);
      expect(s.onlineCombatRequests, isEmpty);
      s.realtimeService = null;
      p.loadCampaign(a);
      expect(s.pendingOnlineCombatTurnResourceSpends.single['id'], spend);
      expect(s.onlineCombatRequests.containsKey('fuga-A'), isTrue);
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Due campagne omonime non riutilizzano autorità, richieste o timer',
    (tester) async {
      final (s, p) = await mountFight(tester);
      s.activeCampaignId = 'A';
      final a = _snapshot(p, 'A')..['name'] = 'Omonima';
      final b = _snapshot(p, 'B')..['name'] = 'Omonima';
      final room = _Room('master');
      s.realtimeService = room;
      s.realtimeConnected = true;
      s.realtimeMasterClaimId = 'master-A';
      s.realtimeCoMasterTags.add('PG-A');
      s.trustedCoMasterTags.add('A:PG-A');
      s.realtimeUsers.add(<String, dynamic>{'name': 'Staff-A'});
      s.realtimeEvents.add('Evento-A');
      s.onlinePermissionRequests['r'] = <String, dynamic>{'id': 'r'};
      final response = Completer<bool>();
      s.onlineUtilitySpendWaiters['r'] = response;
      final targets = Completer<List<String>>();
      s.corruptionTargetChoices['r'] = targets;
      var fired = false;
      Timer late() => Timer(const Duration(milliseconds: 220), () {
        fired = true;
      });
      s.realtimeReconnectTimer = late();
      s.realtimeEncounterJoinRetryTimer = late();
      s.realtimeOculumDebounceTimer = late();
      s.realtimePendingMasterAckTimers['r'] = late();
      s.onlinePermissionRetryTimer = late();
      s.dadoOverlayTimer = late();
      s.mostraOverlayDado = true;
      p.loadCampaign(a);
      expect(s.realtimeService, same(room));
      expect(response.isCompleted, isFalse);
      p.loadCampaign(b);
      expect(s.realtimeService, isNull);
      expect(s.realtimeConnected, isFalse);
      expect(s.realtimeMasterClaimId, isEmpty);
      expect(s.realtimeUsers, isEmpty);
      expect(s.realtimeCoMasterTags, isEmpty);
      expect(s.trustedCoMasterTags, isEmpty);
      expect(s.onlinePermissionRequests, isEmpty);
      expect(s.mostraOverlayDado, isFalse);
      expect(s.realtimeEvents, isEmpty);
      expect(response.isCompleted, isTrue);
      expect(await response.future, isFalse);
      expect(await targets.future, isEmpty);
      p.loadCampaign(a);
      await tester.pump(const Duration(milliseconds: 400));
      expect(fired, isFalse);
      expect(s.realtimeService, isNull);
      expect(s.realtimeUsers, isEmpty);
      expect(s.realtimeCoMasterTags, isEmpty);
      expect(s.trustedCoMasterTags.contains('A:PG-A'), isTrue);
      expect(s.onlinePermissionRequests.containsKey('r'), isTrue);
      expect(s.realtimeEvents, contains('Evento-A'));
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'Una sostituzione integrale isola anche gli ID coincidenti e quelli parcheggiati',
    (tester) async {
      final (s, p) = await mountFight(tester);
      s.activeCampaignId = 'A';
      final a = _snapshot(p, 'A');
      final b = _snapshot(p, 'B');
      s.nomeController.text = 'Vecchia-A';
      p.saveSheet();
      s.onlineCombatRequests['r'] = <String, dynamic>{'id': 'r'};
      p.loadCampaign(b);
      s.nomeController.text = 'Vecchia-B';
      p.saveSheet();
      s.realtimeEvents.add('Vecchio evento');
      final room = _Room();
      s.realtimeService = room;
      p.loadCampaign(b, replaceStore: true);
      expect(s.realtimeService, isNull);
      expect(s.realtimeEvents, isEmpty);
      expect(s.undoHistory, isEmpty);
      p.undo();
      expect(s.nomeController.text, 'Personaggio-B');
      p.loadCampaign(a);
      expect(s.onlineCombatRequests, isEmpty);
      p.undo();
      expect(s.nomeController.text, 'Personaggio-A');
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Cambio campagna interrompe timer LAN e relay senza resettare le preferenze',
    (tester) async {
      final (s, p) = await mountFight(tester);
      s.activeCampaignId = 'A';
      final a = _snapshot(p, 'A');
      final b = _snapshot(p, 'B');
      b['schedePersonaggio'][0]['relayAutoReconnect'] = true;
      s.isMasterHost = false;
      s.isConnectedToMaster = false;
      expect(p.hasCampaignPeerSession, isFalse);
      s.isMasterHost = true;
      expect(p.hasCampaignPeerSession, isTrue);
      s.isMasterHost = false;
      s.isConnectedToMaster = true;
      expect(p.hasCampaignPeerSession, isTrue);
      s.isConnectedToMaster = false;
      var fired = false;
      Timer late() => Timer(const Duration(milliseconds: 220), () {
        fired = true;
      });
      s.relayReconnectTimer = late();
      expect(p.hasCampaignPeerSession, isTrue);
      s.relayHeartbeatTimer = late();
      s.relayLobbyRefreshTimer = late();
      s.usingInternetRelay = true;
      s.relayConnected = true;
      s.relayLastRoom = 'Stanza-A';
      s.relayLastRole = 'master';
      s.connectedMasterIp = 'Relay A';
      s.sonoCoMaster = true;
      s.availablePlayers.add(<String, dynamic>{'name': 'PG-A'});
      s.internetAvailablePlayers.add(<String, dynamic>{'name': 'PG-A'});
      p.loadCampaign(a);
      expect(p.hasCampaignPeerSession, isTrue);
      expect(s.relayReconnectTimer?.isActive, isTrue);
      p.loadCampaign(b);
      expect(p.hasCampaignPeerSession, isFalse);
      expect(s.relayLastRoom, isEmpty);
      expect(s.relayLastRole, isEmpty);
      expect(s.sonoCoMaster, isFalse);
      expect(s.connectedMasterIp, isEmpty);
      expect(s.relayAutoReconnect, isTrue);
      expect(s.internetAvailablePlayers, isEmpty);
      expect(s.availablePlayers, isEmpty);
      p.loadCampaign(a);
      await tester.pump(const Duration(milliseconds: 400));
      expect(p.hasCampaignPeerSession, isFalse);
      expect(fired, isFalse);
      await closeFixture(tester, p);
    },
  );
}
