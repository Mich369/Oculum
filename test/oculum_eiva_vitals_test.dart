import 'package:oculum/main.dart' show OculumOwnPowerVisibilityProbe;

import 'package:oculum/services/oculum_realtime_service.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:oculum/fight/stage.dart';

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

// The fixture is already below the half- and quarter-life thresholds.
// Resolve neither a new awakening nor a random Force state on the test hit.
void _twoHpAfterThresholdRolls(dynamic state) {
  final sheet = state.schedePersonaggio[state.schedaCorrente] as Map;
  sheet['partialAwakeningHalfHpTriggered'] = true;
  state.statoForzaPronto = false;
  state.currentHpController.text = '2';
}

class _Room extends OculumRealtimeService {
  _Room([String role = 'master'])
    : super(
        roomId: 'stanza-test',
        playerName: 'Custode',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = role;
  }
  @override
  bool get isConnected => true;
  @override
  String get roomSessionId => 'session-$authenticatedRole';
  @override
  String get authenticatedUserId => 'account-$authenticatedRole';
  @override
  Future<void> sendPartyLog(String message) async {}
  @override
  Future<bool> sendCombatEvent(
    String event,
    Map<String, dynamic> payload,
  ) async => true;
  final turn = <Map<String, dynamic>>[];
  final private = <Map<String, dynamic>>[];
  VoidCallback? duringSend;
  @override
  Future<void> sendHpChanged({required String healthLabel}) async {}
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
    private.add({
      'sheet': jsonDecode(jsonEncode(sheet)),
      'sheetId': sheetId,
      'deliveryId': deliveryId,
      'ownerTag': ownerTag,
      'senderRole': senderRole,
      'targetAudience': targetAudience,
      'fromMaster': fromMaster,
      'masterParty': masterParty,
      'campaignId': campaignId,
      'campaignName': campaignName,
      'authenticatedUserId': 'account-player',
      'sessionId': 'session-player',
      'sentAt': DateTime.now().toUtc().toIso8601String(),
    });
    final callback = duringSend;
    duringSend = null;
    callback?.call();
    return true;
  }

  @override
  Future<void> sendInitiativeSnapshot({
    required Map<String, dynamic> snapshot,
    required String campaignId,
    required String campaignName,
    required bool closed,
  }) async {
    turn.add(jsonDecode(jsonEncode(snapshot)) as Map<String, dynamic>);
  }
}

void main() {
  testWidgets(
    'Vita e scudi seguono il mostro cambiando scheda, gli ospiti ricevono solo le soglie',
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
          'resilienza': '10',
          'currentResilienza': '10',
          'currentHp': '40',
          'hpTemp': '4',
          'scudo': '3',
          'scudoCritico': '0',
          'scudoOculum': '3',
          'scudoOculumMax': '3',
          'livello': '0',
          'grado': '0',
          'buffMalusRapidi': '',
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
          'fightTeamId': i == 0 ? 'ally' : 'enemy',
          'fightInstanceId': 'stanza-1',
          'actionUsed': i == 1,
          'currentHp': 40,
          'maxHp': 40,
          'shield': 6,
          'status': ['ready', 'acted', 'active'][i],
        });
      }
      state.masterInitiativePublished = true;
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

      await _pump(tester);
      await _tap(tester, 'eiva_open_$encounter');
      state.datiCaricati = false;
      state.campaignDifficulty = 'normale';
      final before = p.currentHp();
      final shield = p.shieldTotal();
      final temp = p.currentTemporaryHp();
      expect([shield, temp], [6, 4]);
      Future<void> oneHit() async {
        await p.damageResolved(
          1,
          bypassDefense: true,
          resolvedResistance: true,
        );
        await _pump(tester);
      }

      await oneHit();
      expect(p.currentHp(), before);
      final controlled = state.masterInitiativeTokens[1] as Map;
      expect(controlled['oculumShield'], 2);
      expect(controlled['shield'], shield);
      expect(controlled['hpTemp'], temp);
      state.scudoOculumController.text = '0';
      await oneHit();
      expect(p.shieldTotal(), shield - 1);
      expect(controlled['shield'], shield - 1);
      expect(controlled['oculumShield'], 0);
      state.scudoController.text = '0';
      state.scudoBonusConsumati = 3;
      await oneHit();
      expect(p.currentTemporaryHp(), 3);
      expect(p.shieldTotal(), 0);
      expect(controlled['hpTemp'], 3);
      expect(controlled['shield'], 0);
      expect(controlled['currentHp'], before);
      state.hpTempController.text = '0';
      _twoHpAfterThresholdRolls(state);
      await oneHit();
      expect(p.currentHp(), 1);
      expect(controlled['currentHp'], 1);
      expect(controlled['hpTemp'], 0);
      expect(controlled['status'], 'acted');
      expect(state.masterInitiativeActiveIndex, 2);
      expect(room.turn, isNotEmpty);
      final visible =
          (room.turn.last['tokens'] as List).singleWhere(
                (t) => t['id'] == tags[1],
              )
              as Map;
      expect(visible['healthLabel'], 'Morente');
      for (final key in [
        'currentHp',
        'maxHp',
        'hpTemp',
        'hpTempBonus',
        'shield',
        'oculumShield',
      ]) {
        expect(visible.containsKey(key), isFalse, reason: key);
      }
      await _tap(tester, 'eiva_participants');
      await _tap(tester, 'eiva_participant_${tags[2]}');
      await _tap(tester, 'eiva_control_${tags[2]}');
      for (var i = 0; i < 4; i++) {
        await _pump(tester);
      }
      expect(p.ownerTag(), tags[2]);
      final stage = tester.widget<EivaStage>(find.byType(EivaStage));
      final old = stage.actors.singleWhere((a) => a.id == tags[1]);
      expect(
        [old.hp, old.shield, old.oculum, old.condition],
        [1, 0, 0, 'Morente'],
      );
      expect(state.masterInitiativeTokens[1]['actionUsed'], isTrue);
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );
  testWidgets('Consegna privata dal PG al Master con PV temporanei e due scudi', (
    tester,
  ) async {
    _art(tester);
    final (state, p) = await mountFight(tester);
    final tags = p.ownerTag();
    state.activeCampaignId = 'campagna-test';
    final guest = _Room('player');
    state.realtimeService = guest;
    state.modalitaMaster = false;
    state.isMasterHost = false;
    state.sonoCoMaster = false;
    state.schedePersonaggio[0]['planarRuntime'] = <String, dynamic>{
      'stat20WakingLife': <String, dynamic>{'remaining': 11},
      'posteaTransformArmorRuntime': <String, dynamic>{'turns': 3, 'shield': 7},
    };
    _twoHpAfterThresholdRolls(state);
    state.hpTempController.text = '5';
    state.scudoController.text = '3';
    state.scudoOculumController.text = '3';
    state.scudoOculumMaxController.text = '7';
    state.scudoCriticoController.text = '0';
    state.campaignDifficulty = 'normale';
    state.realtimeVisibleInitiativeSnapshot = <String, dynamic>{
      'fightStarted': true,
      'encounterId': state.selectedMasterInitiativeGroupId,
      'tokens': [...state.masterInitiativeTokens],
    };
    await p.damageResolved(1, bypassDefense: true, resolvedResistance: true);
    await tester.pump(const Duration(milliseconds: 550));
    final packet = guest.private.single;
    expect(packet['targetAudience'], 'master_coMaster');
    final former = state.schedePersonaggio[0] as Map<String, dynamic>;
    final local = <String, dynamic>{
      ...former,
      'sheetTag': '',
      'id': '',
      'nome': 'Master',
    };
    state.schedePersonaggio.add(local);
    p.ensureSheetTags();
    state.schedaCorrente = 1;
    p.load(local);
    final room = _Room();
    state.realtimeService = room;
    state.modalitaMaster = true;
    state.isMasterHost = true;
    state.masterInitiativePublished = true;
    former.addAll({
      'realtimeSharedSheet': true,
      'realtimeSourceSheetTag': tags,
      'realtimeSourceKey':
          'account-player|${packet['ownerTag']}|campagna-test|${packet['sheetId']}',
      'currentHp': '20',
      'scudo': '9',
      'hpTemp': '0',
      'scudoOculum': '7',
    });
    final token = state.masterInitiativeTokens.first as Map<String, dynamic>;
    token.addAll({'currentHp': 20, 'shield': 9, 'status': 'active'});
    expect(p.receiveStaffSheet(packet), isTrue);
    expect(state.schedePersonaggio.length, 2);
    expect(token['currentHp'], 2);
    expect(token['shield'], 10);
    expect(token['hpTemp'], 5);
    expect(token['hpTempBonus'], 11);
    expect(token['oculumShield'], 2);
    expect(token['status'], 'active');
    expect(room.turn, isNotEmpty);
    final published = (room.turn.last['tokens'] as List).first as Map;
    expect(published['healthLabel'], 'Morente');
    for (final key in [
      'currentHp',
      'maxHp',
      'hpTemp',
      'hpTempBonus',
      'shield',
      'oculumShield',
    ]) {
      expect(published.containsKey(key), isFalse, reason: key);
    }
    state.realtimeService = null;
    await closeFixture(tester, p);
  });
  testWidgets(
    'PV temporanei e scudi di trasformazione restano invariati al ritorno sulla scheda',
    (tester) async {
      _art(tester);
      final (state, p) = await mountFight(tester);
      final sheet = state.schedePersonaggio[0] as Map<String, dynamic>;
      sheet['planarRuntime'] = <String, dynamic>{
        'stat20WakingLife': <String, dynamic>{'remaining': 11},
        'posteaTransformArmorRuntime': <String, dynamic>{
          'turns': 3,
          'shield': 7,
        },
      };
      state.hpTempController.text = '4';
      state.scudoController.text = '3';
      final initial = [p.currentTemporaryHp(), p.shieldTotal()];
      expect(initial, [15, 10]);
      for (var i = 0; i < 2; i++) {
        final saved =
            jsonDecode(jsonEncode(p.snapshot())) as Map<String, dynamic>;
        state.schedePersonaggio[0] = saved;
        p.load(saved);
        expect([p.currentTemporaryHp(), p.shieldTotal()], initial);
      }
      await closeFixture(tester, p);
    },
  );
  for (final awakening in [false, true]) {
    testWidgets(
      awakening
          ? 'Il bonus di Risveglio Piccolo segue il primo PG nella consegna privata'
          : 'Un cambio immediato del PG non dirotta la consegna privata della prima scheda',
      (tester) async {
        _art(tester);
        final (state, p) = await mountFight(tester);
        final owner = p.ownerTag();
        final second =
            Map<String, dynamic>.from(
                jsonDecode(jsonEncode(p.snapshot())) as Map,
              )
              ..['id'] = 'SecondOcu:3690PWR2'
              ..['sheetTag'] = 'SecondOcu:3690PWR2'
              ..['nome'] = 'Secondo'
              ..['currentHp'] = '8'
              ..['planarRuntime'] = <String, dynamic>{};
        state.schedePersonaggio.add(second);
        state.activeCampaignId = 'campagna-test';
        final guest = _Room('player');
        state.realtimeService = guest;
        state.modalitaMaster = false;
        state.isMasterHost = false;
        state.sonoCoMaster = false;
        state.realtimeVisibleInitiativeSnapshot = <String, dynamic>{
          'fightStarted': true,
          'encounterId': state.selectedMasterInitiativeGroupId,
          'tokens': [...state.masterInitiativeTokens],
        };
        _twoHpAfterThresholdRolls(state);
        state.hpTempController.text = '0';
        await p.damageResolved(
          1,
          bypassDefense: true,
          bypassShields: true,
          resolvedResistance: true,
        );
        expect(p.currentHp(), 1);
        if (awakening) {
          // Apply the two real stat increases without relying on a random draw.
          p.increaseBaseStat('resilienza', 2);
          p.increaseBaseStat('oculum', 2);
          expect(p.currentHp(), 13);
        }
        expect(guest.private, isEmpty);
        await p.switchOwnedSheet(1);
        expect(p.ownerTag(), isNot(owner));
        final other = p.ownerTag();
        final delivered = guest.private
            .map((event) => event['sheetId'])
            .toSet();
        expect(delivered, {owner, other});
        expect(guest.private, hasLength(2));
        for (final event in guest.private) {
          expect(event['targetAudience'], 'master_coMaster');
          expect(event['sheet']['sheetTag'], event['sheetId']);
          expect(event['ownerTag'], event['sheetId']);
          final expectedHp = event['sheetId'] == other
              ? '8'
              : (awakening ? '13' : '1');
          expect(event['sheet']['currentHp'], expectedHp);
        }
        expect(p.currentHp(), 8);
        state.realtimeService = null;
        await closeFixture(tester, p);
      },
    );
  }

  testWidgets(
    'La cura e la sua ricevuta raggiungono anche il co-Master appena entrato',
    (tester) async {
      _art(tester);
      final (state, p) = await mountFight(tester);
      final guest = _Room('player');
      state.activeCampaignId = 'campagna-test';
      state.realtimeService = guest;
      state.modalitaMaster = false;
      state.isMasterHost = false;
      state.sonoCoMaster = false;
      state.realtimeUsers = <Map<String, dynamic>>[
        {'role': 'master', 'sessionId': 'master-1'},
      ];
      try {
        state.currentHpController.text = '5';
        await p.syncOwnedStaffSheets();
        expect(guest.private, hasLength(1));
        await p.syncOwnedStaffSheets();
        expect(guest.private, hasLength(1));

        final receipt = <String, dynamic>{
          'id': 'support-1',
          'helpMode': 'reward_receipt',
          'effectType': 'cura',
          'rewardSupportKind': 'heal',
          'encounterId': 'encounter_1',
          'scope': p.permissionScope,
          'receiptFor': 'heal-1',
          'sourceTag': 'CompagnoOcu:3690HELP',
          'targetTag': p.ownerTag(),
          'amount': 4,
          'hpBefore': 5,
          'hpMax': p.maximumHp(),
        };
        // The healed HP go out first. The proof arrives during this transfer
        // and must trigger a new one even though HP remain unchanged.
        state.currentHpController.text = '9';
        guest.duringSend = () {
          final runtime = state.schedePersonaggio[0]['planarRuntime'] as Map;
          runtime['rewardSupportOutbox'] = {'support-1': receipt};
        };
        await p.syncOwnedStaffSheets();
        expect(guest.private, hasLength(3));
        expect(guest.private[1]['sheet']['currentHp'], '9');
        expect(
          guest.private[1]['sheet']['planarRuntime']['rewardSupportOutbox'],
          isNull,
        );
        final updated = guest.private.last;

        // A new recipient can arrive while a different receipt is pending.
        state.realtimeUsers.add(<String, dynamic>{
          'role': 'coMaster',
          'sessionId': 'co-1',
        });
        await p.syncOwnedStaffSheets();
        expect(guest.private, hasLength(4));
        expect(guest.private.last['deliveryId'], isNot(updated['deliveryId']));
        for (final event in guest.private.skip(2)) {
          expect(event['sheet']['currentHp'], '9');
          expect(event['sheet']['planarRuntime']['rewardSupportOutbox'], {
            'support-1': receipt,
          });
          expect(event['targetAudience'], 'master_coMaster');
        }
        await p.syncOwnedStaffSheets();
        expect(guest.private, hasLength(4));
      } finally {
        state.realtimeService = null;
        await closeFixture(tester, p);
      }
    },
  );
}
