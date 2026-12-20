import 'dart:convert';
import 'package:oculum/fight/resolution.dart';
import 'package:oculum/fight/stage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/panels.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'oculum_escape_provoker_test.dart' as fixture;

const _encounter = 'encounter_1';
final _points = find.byKey(const ValueKey('vitalium-points'));
final _confirm = find.byKey(const ValueKey('vitalium-confirm'));
final _amount = find.byKey(const ValueKey('vitalium-cost'));

Future<(dynamic, OculumPerformanceProbe)> _mount(
  WidgetTester tester, {
  int active = 0,
  bool fight = true,
  int oculum = 10,
}) async {
  final (state, p) = await fixture.mountFight(tester);
  state.gradoController.text = '0';
  state.resilienzaController.text = '10';
  state.currentResilienzaController.text = '10';
  state.currentHpController.text = '5';
  state.oculumController.text = '12';
  state.currentOculumController.text = '$oculum';
  state.currentVolontaController.text = '12';
  state.currentMateriaController.text = '12';
  state.materiaController.text = '12';
  state.volontaController.text = '12';
  state.inventario
    ..clear()
    ..addAll([
      p.merchantItem({'kind': 'raw_vitalium'})
        ..quantita = 3
        ..note = 'Lotto A',
      p.merchantItem({'kind': 'refined_vitalium'})..quantita = 2,
    ]);
  state.masterInitiativeActiveIndex = active;
  state.masterInitiativeRound = 2;
  final hero = state.masterInitiativeTokens.first;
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
    'fightInstanceId': 'vig1',
  });
  p.recordCurrentEncounter();
  state.masterInitiativeGroups.first['fightStarted'] = fight;
  return (state, p);
}

Future<void> _pump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _quantity(WidgetTester tester, String amount) async {
  await _pump(tester);
  expect(_points, findsOneWidget);
  await tester.enterText(_points, amount);
  await tester.pump();
}

Future<void> _accept(WidgetTester tester) async {
  expect(_confirm.hitTestable(), findsOneWidget);
  await tester.tap(_confirm);
  await _pump(tester);
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

void _receipt(dynamic state, OculumPerformanceProbe p, String resource) {
  expect(state.pendingOnlineCombatTurnResourceSpends, hasLength(1));
  final spend = state.pendingOnlineCombatTurnResourceSpends.single;
  expect(spend['sheetTag'], p.ownerTag());
  expect(spend['encounterId'], _encounter);
  expect(spend['resource'], resource);
  expect(spend['grantFastRollBonus'], false);
  expect(
    state.appliedOnlineCombatTurnResourceSpendIds,
    unorderedEquals([spend['id']]),
  );
}

class _VitaliumRoom extends OculumRealtimeService {
  _VitaliumRoom()
    : super(
        roomId: 'room-v',
        playerName: 'Ospite',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = 'player';
  }
  @override
  Future<void> sendInitiativeSnapshot({
    required Map<String, dynamic> snapshot,
    required String campaignId,
    required String campaignName,
    required bool closed,
  }) async {}
  @override
  Future<void> sendPartyLog(String message) async {}
  final private = <Map<String, dynamic>>[];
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
    private.add(
      oculumPrivateSheetEnvelope({
        'sheet': jsonDecode(jsonEncode(sheet)),
        'sheetId': sheetId,
        'ownerTag': ownerTag,
        'senderRole': senderRole,
        'targetAudience': targetAudience,
        'fromMaster': fromMaster,
        'masterParty': masterParty,
        'campaignId': campaignId,
        'campaignName': campaignName,
        'authenticatedUserId': 'account-player',
        'authenticatedRole': authenticatedRole,
        'sessionId': 'session-player',
        'sentAt': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    return true;
  }

  final packets = <Map<String, dynamic>>[];
  bool connected = true;
  @override
  bool get isConnected => connected;
  @override
  Future<void> sendHpChanged({required String healthLabel}) async {}
  @override
  Future<void> sendOculumChanged({
    required int currentOculum,
    required int maxOculum,
  }) async {}
  @override
  Future<bool> sendCombatEvent(
    String event,
    Map<String, dynamic> payload,
  ) async {
    if (event == 'combat_help' && payload['helpMode'] == 'turn_resource') {
      packets.add(payload);
      return packets.length > 1;
    }
    return true;
  }
}

Future<void> _openStage(WidgetTester tester, dynamic state) async {
  state.updateOculumHomeUi(() {
    state.paginaCorrente = 0;
    state.activeGameMod = '';
    state.temiOldSchool = false;
    state.nuovoDesignOculum = 'cattedrale';
    state.referenceSheetSection = 'general';
    state.datiCaricati = true;
    state.tutorialCompletato = true;
  });
  await _pump(tester);
  final launch = find.byKey(const ValueKey('eiva_open_$_encounter')).first;
  await tester.ensureVisible(launch);
  await tester.tap(launch);
  await _pump(tester);
  await tester.pump(const Duration(milliseconds: 250));
  expect(find.byType(EivaStage), findsOneWidget);
  state.datiCaricati = false;
}

List<FightBeat> _heals(WidgetTester tester) => tester
    .widget<EivaStage>(find.byType(EivaStage))
    .events
    .where((v) => v.kind == Strike.heal)
    .toList();

void main() {
  testWidgets(
    'Sincronia Ki Mortale · il PG mantiene solo l’Azione extra rimasta',
    (tester) async {
      final (s, p) = await _mount(tester);
      final room = _VitaliumRoom();
      try {
        s.activeCampaignId = 'synthetic';
        expect(await p.utilitySpend('ki_grant_action'), isTrue);
        expect(await p.utilitySpend('azione'), isTrue);
        expect(s.masterInitiativeActiveIndex, 0);
        expect(p.combatTurnResources()['actions'], 1);
        p.recordCurrentEncounter();
        final group = s.masterInitiativeGroups.first as Map<String, dynamic>;
        group['fightStarted'] = true;
        group['fightInstanceId'] = 'vig1';
        final muted = jsonDecode(jsonEncode(group)) as Map<String, dynamic>;
        muted['tokens'][0]['hidden'] = true;
        expect(p.publicEncounter(muted)['tokens'][0]['kiExtraActions'], isNull);
        final public = jsonEncode(p.publicEncounter(group));
        s.appliedOnlineCombatTurnResourceSpendIds.clear();
        s.pendingOnlineCombatTurnResourceSpends.clear();
        s.modalitaMaster = false;
        s.realtimeService = room;
        s.realtimeUsers = <Map<String, dynamic>>[
          {
            'sessionId': 'host',
            'role': 'master',
            'activeSheetTag': 'ENEMY',
            'campaignId': s.activeCampaignId,
          },
        ];
        void snapshot(int revision) {
          p.receiveInitiative({
            'sessionId': 'host',
            'senderRole': 'master',
            'revision': revision,
            'campaignId': s.activeCampaignId,
            'snapshot': {
              'encounters': [jsonDecode(public)],
            },
          });
        }

        snapshot(1);
        expect(p.combatTurnResources()['actions'], 1);
        final use = p.useVitalium(refined: false, encounterId: _encounter);
        await _quantity(tester, '4');
        await _accept(tester);
        expect(await use, isTrue);
        expect(p.combatTurnResources()['actions'], 0);
        snapshot(2);
        expect(p.combatTurnResources()['actions'], 0);
        expect(p.vitaliumAvailability().canRaw, isFalse);
      } finally {
        s.realtimeService = null;
        await _close(tester);
      }
    },
  );

  for (final stale in [
    'round',
    'fight',
    'fresh',
    'actionUsed',
    'reactionUsed',
    'reactionFastUsed',
  ]) {
    testWidgets('Sincronia Vitalium · $stale', (tester) async {
      final reaction = stale.startsWith('reaction');
      final active = reaction ? 1 : 0;
      final (s, p) = await _mount(tester, active: active);
      final room = _VitaliumRoom();
      try {
        s.activeCampaignId = 'synthetic';
        for (final t in s.masterInitiativeTokens as List) {
          t['fightInstanceId'] = 'vig1';
        }
        if (stale == 'reactionUsed') {
          s.masterInitiativeTokens.first['initialFastReactionExpired'] = true;
        } else if (stale == 'reactionFastUsed') {
          s.masterInitiativeTokens.first['reactionUsed'] = 1;
        }
        p.recordCurrentEncounter();
        final group = s.masterInitiativeGroups.first as Map<String, dynamic>;
        group['fightInstanceId'] = 'vig1';
        group['fightStarted'] = true;
        final shared = jsonEncode({
          ...group,
          'encounterId': _encounter,
          'round': 2,
          'activeIndex': active,
          'tokens': s.masterInitiativeTokens,
        });
        s.modalitaMaster = false;
        s.realtimeService = room;
        s.realtimeUsers = <Map<String, dynamic>>[
          {
            'sessionId': 'host',
            'role': 'master',
            'activeSheetTag': 'ENEMY',
            'campaignId': s.activeCampaignId,
          },
        ];
        void snapshot(
          int revision, {
          bool paid = false,
          bool restored = false,
          bool newRound = false,
        }) {
          final board = jsonDecode(shared) as Map<String, dynamic>;
          if (paid) board['tokens'][0][stale] = reaction ? 1 : true;
          if (newRound) board['round'] = 3;
          final immutable = jsonEncode(board);
          p.receiveInitiative({
            'sessionId': 'host',
            'senderRole': 'master',
            'revision': revision,
            'campaignId': s.activeCampaignId,
            'restoredSnapshot': restored,
            'authenticatedRole': 'master',
            'authenticatedUserId': 'original',
            'snapshot': {
              'encounters': [board],
            },
          });
          expect(jsonEncode(board), immutable);
        }

        snapshot(1);
        final use = p.useVitalium(refined: false, encounterId: _encounter);
        await _quantity(tester, '4');
        await _accept(tester);
        expect(await use, isTrue);
        expect(p.vitaliumAvailability().canRaw, isFalse);
        expect(p.currentHp(), 9);
        expect(p.vitaliumAvailability().rawGrams, 280);
        expect(s.currentOculumController.text, '6');
        await p.flushTurnResourceSpends();
        expect(room.packets, hasLength(2));
        if (reaction || stale == 'actionUsed') {
          // A board already in flight, then the same state on reconnect.
          snapshot(2);
          await tester.pump();
          expect(p.vitaliumAvailability().canRaw, isFalse);
          snapshot(3, restored: true);
          await tester.pump();
          expect(p.vitaliumAvailability().canRaw, isFalse);
          expect(
            await p.useVitalium(refined: false, encounterId: _encounter),
            isFalse,
          );
          expect(p.currentHp(), 9);
          expect(p.vitaliumAvailability().rawGrams, 280);
          expect(s.currentOculumController.text, '6');
          if (stale == 'reactionFastUsed') {
            snapshot(4, newRound: true);
          } else {
            snapshot(4, paid: true);
            expect(p.vitaliumAvailability().canRaw, isFalse);
            // Once payment is reflected on the Master, an explicit grant wins.
            snapshot(5);
          }
          await tester.pump();
          expect(p.vitaliumAvailability().canRaw, isTrue);
          return;
        }
        room.authenticatedRole = 'master';
        s.modalitaMaster = true;
        s.masterInitiativePublished = true;
        s.realtimeUsers = <Map<String, dynamic>>[
          {
            'sessionId': 'guest',
            'role': 'player',
            'activeSheetTag': p.ownerTag(),
            'campaignId': s.activeCampaignId,
          },
        ];
        s.onlineCombatRequests.clear();
        s.appliedOnlineCombatTurnResourceSpendIds.clear();
        s.pendingOnlineCombatTurnResourceSpends.clear();
        final hero = s.masterInitiativeTokens.first;
        expect(hero['actionUsed'], isFalse);
        if (stale == 'fight') {
          group['fightInstanceId'] = 'vig2';
          for (final t in s.masterInitiativeTokens as List) {
            t['fightInstanceId'] = 'vig2';
          }
        }
        if (stale == 'round') {
          s.masterInitiativeRound = 3;
          hero['actionTurnRound'] = 3;
        }
        for (final packet in room.packets) {
          p.receiveCombat('combat_help', {
            ...Map<String, dynamic>.from(jsonDecode(jsonEncode(packet))),
            'sessionId': 'guest',
          });
          expect(s.masterInitiativeActiveIndex, stale == 'fresh' ? 1 : 0);
          expect(hero['actionUsed'], stale == 'fresh');
        }
      } finally {
        s.realtimeService = null;
        await _close(tester);
      }
    });
  }

  test(
    'La ricevuta privata del Vitalium non viene mai inoltrata agli ospiti',
    () {
      for (final role in ['master', 'fullShare', 'sheetEdit', 'player']) {
        final old = {
          'nome': 'Prova',
          oculumVitaliumCueField: {'amount': 4},
        };
        final public = oculumPrivateSheetEnvelope({
          'senderRole': role,
          'targetAudience': 'players_party_full',
          'sheet': old,
        });
        expect(public.containsKey(oculumVitaliumCueField), isFalse);
        expect(public['sheet'], {'nome': 'Prova'});
        expect(old.containsKey(oculumVitaliumCueField), isTrue);
      }
    },
  );
  testWidgets(
    'Eiva · Vitalium in Prova Fight mostra la cura effettiva una volta e solo dopo la conferma',
    (tester) async {
      final (state, p) = await _mount(tester, active: 1);
      state.masterInitiativeGroups.first['trainingMode'] = true;
      await _openStage(tester, state);
      state.onlineCombatRequests['colpo'] = <String, dynamic>{
        'id': 'colpo',
        'scope': p.permissionScope,
        'encounterId': _encounter,
        'sourceTag': 'ENEMY',
        'targetTag': p.ownerTag(),
        'attack': 23,
        'defense': 9,
        'status': 'resolved',
        'outcome': 'full',
        'damageReceipt': {'hpLost': 20},
      };
      state.notifyActiveSheetSummaryChanged();
      await _pump(tester);
      await tester.pump(const Duration(seconds: 2));
      expect(find.textContaining('−20 PV'), findsOneWidget);
      final use = p.useVitalium(refined: false, encounterId: _encounter);
      await _quantity(tester, '4');
      expect(_heals(tester), isEmpty);
      await _accept(tester);
      expect(await use, isTrue);
      await tester.pump(const Duration(milliseconds: 2000));
      final heal = _heals(tester).single;
      expect(heal.from, p.ownerTag());
      expect(heal.to, heal.from);
      expect(heal.healed, 4);
      expect(find.text(heal.result), findsOneWidget);
      expect(state.masterInitiativeActiveIndex, 1);
      expect(state.masterInitiativeTokens.first['reactionUsed'], 1);
      _receipt(state, p, 'reazione');
      expect(state.onlineCombatRequests.keys, ['colpo']);
      expect(find.textContaining('−20 PV'), findsNothing);
      state.notifyActiveSheetSummaryChanged();
      await _pump(tester);
      expect(_heals(tester).single.id, heal.id);
      expect(p.snapshot().containsKey(oculumVitaliumCueField), isFalse);
      Navigator.of(tester.element(find.byType(EivaStage))).pop();
      await _pump(tester);
      await _openStage(tester, state);
      expect(find.text(heal.result), findsNothing);
      final refined = p.useVitalium(refined: true, encounterId: _encounter);
      await _pump(tester);
      await _accept(tester);
      expect(await refined, isTrue);
      await _pump(tester);
      expect(_heals(tester).last.healed, p.maximumHp() - 9);
      expect(state.masterInitiativeActiveIndex, 1);
      await _close(tester);
    },
  );

  testWidgets(
    'Eiva · Vitalium fuori turno dal PG al Master, senza HP pubblici, dati salvati o duplicati',
    (tester) async {
      final (guest, p) = await _mount(tester, active: 1);
      final room = _VitaliumRoom();
      guest.modalitaMaster = false;
      guest.isMasterHost = false;
      guest.realtimeService = room;
      guest.activeCampaignId = 'campagna-test';
      guest.realtimeVisibleInitiativeSnapshot = <String, dynamic>{
        'encounterId': _encounter,
        'fightStarted': true,
        'fightInstanceId': 'vig1',
        'round': 2,
        'activeIndex': 1,
        'tokens': <Map<String, dynamic>>[
          for (final t in guest.masterInitiativeTokens as List)
            Map<String, dynamic>.from(t as Map),
        ],
      };
      guest.realtimeSelectedEncounterId = _encounter;
      await _openStage(tester, guest);
      final tag = p.ownerTag();
      final before = p.snapshot();
      final use = p.useVitalium(refined: false, encounterId: _encounter);
      await _quantity(tester, '4');
      await _accept(tester);
      expect(await use, isTrue);
      await tester.pump(const Duration(milliseconds: 660));
      final heal = _heals(tester).single;
      expect(heal.healed, 4);
      expect(p.currentHp(), 9);
      expect(guest.currentOculumController.text, '6');
      final packet = room.private.singleWhere(
        (s) => s.containsKey(oculumVitaliumCueField),
      );
      expect(packet['targetAudience'], 'master_coMaster');
      expect(packet['sheet'].containsKey(oculumVitaliumCueField), isFalse);
      expect(
        room.packets.single['turnResourceSpends'].single['resource'],
        'reazione',
      );
      expect(jsonEncode(room.packets), isNot(contains(oculumVitaliumCueField)));
      guest.realtimeService = null;
      await _close(tester);
      final (master, q) = await _mount(tester, active: 1);
      final host = _VitaliumRoom()..authenticatedRole = 'master';
      final local = master.schedePersonaggio[0] as Map<String, dynamic>;
      local['id'] = local['sheetTag'] = 'ArbitroOcu:3690TEST';
      master.realtimeService = host;
      master.activeCampaignId = 'campagna-master';
      master.isMasterHost = true;
      master.masterInitiativeTokens.first['id'] = tag;
      master.masterInitiativeTokens.first['sheetTag'] = tag;
      master.masterInitiativeGroups.first['fightInstanceId'] = 'vig1';
      master.schedePersonaggio.add(
        <String, dynamic>{
          ...before,
          'currentHp': '5',
          'realtimeSharedSheet': true,
          'realtimeSourceSheetTag': tag,
          'realtimeSourceKey':
              'account-player|${packet['ownerTag']}|campagna-test|${packet['sheetId']}',
        }..remove('localUpdatedAt'),
      );
      await _openStage(tester, master);
      expect(_heals(tester), isEmpty);
      expect(q.receiveStaffSheet(packet), isTrue);
      await _pump(tester);
      final applied = _heals(tester).single;
      expect(applied.id, heal.id);
      expect(applied.healed, 4);
      expect(applied.to, tag);
      expect(master.schedePersonaggio[1]['currentHp'], '9');
      expect(master.masterInitiativeActiveIndex, 1);
      expect(master.onlineCombatRequests, isEmpty);
      expect(q.receiveStaffSheet(packet), isFalse);
      await tester.pump(const Duration(milliseconds: 1900));
      expect(find.text(applied.result), findsOneWidget);
      expect(_heals(tester), hasLength(1));
      expect(
        jsonEncode(master.schedePersonaggio),
        isNot(contains(oculumVitaliumCueField)),
      );
      expect(
        jsonEncode(master.realtimeSharedSheets),
        isNot(contains(oculumVitaliumCueField)),
      );
      // A repeated transfer after another write, a wrong fight, a false amount
      // and a plain HP edit must never produce a second effect.
      final meta = Map<String, dynamic>.from(
        packet[oculumVitaliumCueField] as Map,
      );
      final later = DateTime.parse(packet['sentAt'] as String);
      for (final (i, details) in <Map<String, dynamic>?>[
        null,
        {...meta, 'instance': 'altro'},
        {
          ...meta,
          'latestFirst': [
            {'id': 'x' * 44, 'amount': 18},
          ],
        },
        {
          ...meta,
          'latestFirst': [
            {'id': 'x' * 44, 'amount': 4},
          ],
        },
        meta,
      ].indexed) {
        final token = master.masterInitiativeTokens.first as Map;
        token['hidden'] = i == 3;
        final again = <String, dynamic>{
          ...packet,
          'sentAt': later.add(Duration(seconds: i + 1)).toIso8601String(),
          'sheet': {...packet['sheet'] as Map, 'currentHp': '${13 + i * 4}'},
          oculumVitaliumCueField: details,
        };
        expect(q.receiveStaffSheet(again), isTrue);
        master.notifyActiveSheetSummaryChanged();
        await _pump(tester);
        if (i == 3) {
          expect(_heals(tester), isEmpty);
        } else {
          expect(_heals(tester).single.id, heal.id);
        }
      }
      master.realtimeService = null;
      await _close(tester);
    },
  );

  testWidgets(
    'Grezzo da inventario, 4 Vita per 20 g e 4 Oculum con resto al grammo',
    (tester) async {
      final (state, p) = await _mount(tester, fight: false);
      final raw = state.inventario.first as InventoryItem;
      final refined = state.inventario.last as InventoryItem;
      final material = InventoryItem(
        nome: 'Vitalium Grezzo',
        peso: .1,
        quantita: 3,
        note: 'Materia prima',
        craftData: const {'material': 'vitalium_grezzo'},
      );
      final solar = InventoryItem(
        nome: 'Vitalium Solare',
        peso: .1,
        quantita: 1,
        note: 'Lusier',
      );
      state.inventario.addAll([material, solar]);
      final saved = [material.toJson(), solar.toJson(), refined.toJson()];
      expect(p.usableMerchantItem(material), isTrue);
      expect(oculumMaterialVitaliumGrams(material), 300);
      expect(oculumRawVitaliumGrams(material), 0);
      expect(p.vitaliumAvailability().rawGrams, 300);
      expect(
        p.vitaliumAvailability().canRaw,
        isTrue,
        reason: p.vitaliumAvailability().toString(),
      );
      final use = p.useMerchantItem(raw);
      await _quantity(tester, '4');
      expect(tester.widget<Text>(_amount).data, contains('20 g · 4 Oculum'));
      expect(p.currentHp(), 5);
      expect(oculumRawVitaliumGrams(raw), 300);
      await _accept(tester);
      await use;
      expect(p.currentHp(), 9);
      expect(state.currentOculumController.text, '6');
      expect(p.vitaliumAvailability().rawGrams, 280);
      expect(raw.quantita, 2);
      expect(raw.peso, .1);
      final rest = state.inventario.first as InventoryItem;
      expect(rest.note, 'Lotto A');
      expect(rest.quantita, 1);
      expect(rest.peso, .08);
      expect(oculumRawVitaliumGrams(InventoryItem.fromJson(rest.toJson())), 80);
      expect([material.toJson(), solar.toJson(), refined.toJson()], saved);
      expect(state.pendingOnlineCombatTurnResourceSpends, isEmpty);
      await _close(tester);
    },
  );

  testWidgets(
    'Azione personale anche con Reazione gratuita, una ricevuta e nessun doppio invio',
    (tester) async {
      final (state, p) = await _mount(tester);
      state.onlineCombatRequests['gratis'] = <String, dynamic>{
        'targetTag': p.ownerTag(),
        'freeReaction': true,
        'status': 'resolved',
      };
      final options = p.vitaliumAvailability(encounterId: _encounter);
      expect(options.turnCost, '1 Azione', reason: options.toString());
      final use = p.useVitalium(refined: false, encounterId: _encounter);
      expect(
        await p.useVitalium(refined: true, encounterId: _encounter),
        isFalse,
      );
      await _quantity(tester, '4');
      final button = tester.widget<FilledButton>(_confirm);
      button.onPressed!();
      button.onPressed!();
      await _pump(tester);
      expect(await use, isTrue);
      _receipt(state, p, 'azione');
      expect(state.masterInitiativeTokens.first['actionUsed'], isTrue);
      expect(state.onlineCombatRequests['gratis']['reactionUsed'], isNot(true));
      expect(p.currentHp(), 9);
      expect(p.vitaliumAvailability().rawGrams, 280);
      await _close(tester);
    },
  );

  testWidgets('Fuori turno si paga una Reazione normale, difesa separata', (
    tester,
  ) async {
    final (state, p) = await _mount(tester, active: 1);
    final options = p.vitaliumAvailability(encounterId: _encounter);
    expect(options.turnCost, '1 Reazione normale', reason: options.toString());
    final use = p.useVitalium(refined: false, encounterId: _encounter);
    await _quantity(tester, '4');
    await _accept(tester);
    expect(await use, isTrue);
    _receipt(state, p, 'reazione');
    expect(state.masterInitiativeTokens.first['reactionUsed'], 1);
    expect(state.masterInitiativeTokens.first['reactionFastUsed'], 0);
    expect(state.masterInitiativeTokens.first['actionUsed'], isFalse);
    expect(state.masterInitiativeActiveIndex, 1);
    await _close(tester);
  });

  testWidgets(
    'A zero Oculum usa 5 g, 2 Materia e 2 Volontà a punto su più pile',
    (tester) async {
      final (state, p) = await _mount(tester, fight: false, oculum: 0);
      final raw = state.inventario.first as InventoryItem;
      raw
        ..quantita = 1
        ..peso = .007;
      final second = p.merchantItem({'kind': 'raw_vitalium'})
        ..peso = .016
        ..note = 'Lotto B';
      state.inventario.add(second);
      final options = p.vitaliumAvailability();
      expect(options.alternate, isTrue);
      expect(options.maxPoints, 4);
      final use = p.useVitalium(refined: false);
      await _quantity(tester, '4');
      expect(
        tester.widget<Text>(_amount).data,
        contains('20 g · 8 Materia + 8 Volontà'),
      );
      await _accept(tester);
      expect(await use, isTrue);
      expect(p.currentHp(), 9);
      expect(state.currentOculumController.text, '0');
      expect(state.currentVolontaController.text, '4');
      expect(state.currentMateriaController.text, '4');
      expect(state.inventario, isNot(contains(raw)));
      expect(second.peso, .003);
      expect(second.note, 'Lotto B');
      expect(p.vitaliumAvailability().rawGrams, 3);
      expect(p.vitaliumAvailability().canRaw, isFalse);
      expect(await p.useVitalium(refined: false), isFalse);
      expect(state.pendingOnlineCombatTurnResourceSpends, isEmpty);
      await _close(tester);
    },
  );

  testWidgets(
    'Conferma accessibile a 320 px anche con la tastiera. Importi non validi e annulla non costano',
    (tester) async {
      final (state, p) = await _mount(tester, oculum: 4);
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetViewInsets);
      final use = p.useVitalium(refined: false);
      await _pump(tester);
      expect(_points.hitTestable(), findsOneWidget);
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      await _pump(tester);
      for (final value in ['', '-1', '0', '1.5', '5', 'a']) {
        await tester.enterText(_points, value);
        await tester.pump();
        expect(tester.widget<FilledButton>(_confirm).onPressed, isNull);
        expect(_amount, findsNothing);
      }
      await tester.enterText(_points, '4');
      await tester.pump();
      await tester.ensureVisible(_amount);
      await _pump(tester);
      expect(_amount.hitTestable(), findsOneWidget);
      expect(_confirm.hitTestable(), findsOneWidget);
      await tester.tap(find.text('Annulla').last);
      await _pump(tester);
      expect(await use, isFalse);
      expect(p.currentHp(), 5);
      expect(state.currentOculumController.text, '4');
      expect(p.vitaliumAvailability().rawGrams, 300);
      expect(state.pendingOnlineCombatTurnResourceSpends, isEmpty);
      expect(state.masterInitiativeTokens.first['actionUsed'], isFalse);
      expect(tester.takeException(), isNull);
      await _close(tester);
    },
  );

  testWidgets(
    'Il Ridefinito richiede conferma e ripristina Vita, statistiche e integrità con una sola unità',
    (tester) async {
      final (state, p) = await _mount(tester);
      final art = CharacterArt(
        nome: 'Prova',
        tipo: 'Art',
        descrizione: '',
        skills: [],
        integritaCorrente: 0,
      );
      state.arti
        ..clear()
        ..add(art);
      state.currentResilienzaController.text = '4';
      state.currentVolontaController.text = '2';
      state.currentMateriaController.text = '3';
      final refined = state.inventario.last as InventoryItem;
      final cancel = p.useMerchantItem(refined);
      await _pump(tester);
      expect(find.text('Consumi 1 unità su 2.'), findsOneWidget);
      expect(_points, findsNothing);
      await tester.tap(find.text('Annulla').last);
      await _pump(tester);
      await cancel;
      expect(p.currentHp(), 5);
      expect(refined.quantita, 2);
      expect(state.pendingOnlineCombatTurnResourceSpends, isEmpty);
      final use = p.useVitalium(refined: true, encounterId: _encounter);
      await _pump(tester);
      await _accept(tester);
      expect(await use, isTrue);
      expect(refined.quantita, 1);
      expect(refined.peso, .2);
      expect(p.vitaliumAvailability().rawGrams, 300);
      expect(state.currentResilienzaController.text, '10');
      expect(state.currentOculumController.text, '12');
      expect(state.currentMateriaController.text, '12');
      expect(state.currentVolontaController.text, '12');
      expect(art.integritaCorrente, greaterThan(0));
      expect(p.currentHp(), p.maximumHp());
      expect(p.vitaliumAvailability().canRaw, isFalse);
      expect(p.vitaliumAvailability().canRefined, isFalse);
      _receipt(state, p, 'azione');
      await _close(tester);
    },
  );

  testWidgets(
    'La Reazione gratuita valida ha priorità e lascia intatte difesa e riserve',
    (tester) async {
      final (state, p) = await _mount(tester, active: 1);
      state.onlineCombatRequests['difesa'] = <String, dynamic>{
        'targetTag': p.ownerTag(),
        'status': 'pending',
        'freeReaction': true,
      };
      state.onlineCombatRequests['altra-fight'] = <String, dynamic>{
        'targetTag': p.ownerTag(),
        'status': 'resolved',
        'freeReaction': true,
        'encounterId': 'altro',
      };
      state.onlineCombatRequests['gratis'] = <String, dynamic>{
        'targetTag': p.ownerTag(),
        'status': 'resolved',
        'freeReaction': true,
        'scope': p.permissionScope,
        'encounterId': _encounter,
        'targetFightInstance': 'vig1',
      };
      final options = p.vitaliumAvailability();
      expect(
        options.turnCost,
        '1 Reazione gratuita',
        reason: options.toString(),
      );
      final use = p.useVitalium(refined: true, encounterId: _encounter);
      await _pump(tester);
      await _accept(tester);
      expect(await use, isTrue);
      _receipt(state, p, 'gratis');
      expect(state.onlineCombatRequests['difesa']['reactionUsed'], isNot(true));
      expect(
        state.onlineCombatRequests['altra-fight']['reactionUsed'],
        isNot(true),
      );
      expect(state.onlineCombatRequests['gratis']['reactionUsed'], isTrue);
      expect(state.masterInitiativeTokens.first['reactionUsed'], 0);
      expect(state.masterInitiativeTokens.first['reactionFastUsed'], 0);
      expect(state.masterInitiativeTokens.first['actionUsed'], isFalse);
      expect(state.masterInitiativeActiveIndex, 1);
      await _close(tester);
    },
  );

  testWidgets(
    'Una Reazione veloce senza normale non accredita bonus al tiro successivo',
    (tester) async {
      final (state, p) = await _mount(tester, active: 1);
      state.masterInitiativeTokens.first['reactionUsed'] = 1;
      expect(p.vitaliumAvailability().turnCost, '1 Reazione veloce');
      final use = p.useVitalium(refined: false);
      await _quantity(tester, '1');
      await _accept(tester);
      expect(await use, isTrue);
      _receipt(state, p, 'reazione');
      expect(
        state.pendingOnlineCombatTurnResourceSpends.single['activityResource'],
        'reazione_veloce',
      );
      expect(state.masterInitiativeTokens.first['reactionFastUsed'], 1);
      expect(
        state.masterInitiativeTokens.first['pendingFastReactionRollBonus'],
        isNull,
      );
      expect(p.vitaliumAvailability().canRaw, isFalse);
      expect(await p.useVitalium(refined: true), isFalse);
      expect(p.vitaliumAvailability().refinedUnits, 2);
      _receipt(state, p, 'reazione');
      await _close(tester);
    },
  );

  testWidgets(
    'Disponibilità ricontrollata prima della spesa dopo cambio di turno, oggetto, stanza, permessi o scheda',
    (tester) async {
      final (state, p) = await _mount(tester);
      final raw = state.inventario.first as InventoryItem;
      final sheet = state.schedePersonaggio.first as Map<String, dynamic>;
      final room = state.realtimeRoomController.text as String;
      for (final change in <VoidCallback>[
        () => state.masterInitiativeActiveIndex = 1,
        () => raw.peso = .05,
        () => state.realtimeRoomController.text = 'altra-stanza',
        () => sheet['realtimeReadOnlyByMaster'] = true,
        () => state.currentOculumController.text = '2',
        () => state.masterInitiativeTokens.first['fightInstanceId'] = 'nuovo',
        () => state.schedaCorrente = -1,
      ]) {
        final use = p.useVitalium(refined: false, encounterId: _encounter);
        await _quantity(tester, '4');
        change();
        await _accept(tester);
        expect(await use, isFalse);
        state.masterInitiativeActiveIndex = 0;
        raw.peso = .1;
        state.realtimeRoomController.text = room;
        sheet.remove('realtimeReadOnlyByMaster');
        state.currentOculumController.text = '10';
        state.masterInitiativeTokens.first['fightInstanceId'] = 'vig1';
        state.schedaCorrente = 0;
        expect(p.currentHp(), 5);
        expect(raw.quantita, 3);
        expect(state.masterInitiativeTokens.first['actionUsed'], isFalse);
        expect(state.pendingOnlineCombatTurnResourceSpends, isEmpty);
      }
      await _close(tester);
    },
  );

  testWidgets(
    'Non devia sulla Reazione durante il tuo turno. Risorse insufficienti e Fight errata non costano',
    (tester) async {
      final (state, p) = await _mount(tester, oculum: 0);
      state.currentMateriaController.text = '1';
      expect(p.vitaliumAvailability().canRaw, isFalse);
      expect(await p.useVitalium(refined: false), isFalse);
      expect(await p.useVitalium(refined: true, encounterId: 'altro'), isFalse);
      state.currentMateriaController.text = '10';
      state.masterInitiativeTokens.first['actionUsed'] = true;
      expect(p.vitaliumAvailability().canRaw, isFalse);
      expect(await p.useVitalium(refined: true), isFalse);
      expect(state.masterInitiativeTokens.first['reactionUsed'], 0);
      expect(state.masterInitiativeTokens.first['reactionFastUsed'], 0);
      expect(state.pendingOnlineCombatTurnResourceSpends, isEmpty);
      expect(p.vitaliumAvailability().rawGrams, 300);
      expect(p.vitaliumAvailability().refinedUnits, 2);
      expect(p.currentHp(), 5);
      await _close(tester);
    },
  );

  testWidgets(
    'Oblio consuma solo la risorsa prevista. Rimangono oggetto e Oculum',
    (tester) async {
      final (state, p) = await _mount(tester);
      state.schedePersonaggio.first['planarRuntime']['oblivionForgetPending'] =
          1;
      final use = p.useVitalium(refined: false);
      await _quantity(tester, '4');
      await _accept(tester);
      expect(await use, isFalse);
      expect(p.currentHp(), 5);
      expect(p.vitaliumAvailability().rawGrams, 300);
      expect(state.currentOculumController.text, '10');
      _receipt(state, p, 'azione');
      await _close(tester);
    },
  );

  testWidgets(
    'Con pochi punti mancanti il limite è la Vita. Il Grezzo esaurito sparisce, gli omonimi restano',
    (tester) async {
      final (state, p) = await _mount(tester, fight: false);
      final raw = state.inventario.first as InventoryItem;
      raw
        ..quantita = 1
        ..peso = .005;
      final scanner = InventoryItem(
        nome: 'Vitalium Grezzo',
        peso: .1,
        quantita: 2,
        note: 'Scanner',
        craftData: const {'powerScanner': true},
      );
      final weapon = InventoryItem(
        nome: 'Vitalium Grezzo',
        peso: .1,
        quantita: 2,
        note: 'Arma',
        arma: true,
      );
      state.inventario.addAll([scanner, weapon]);
      state.currentHpController.text = (p.maximumHp() - 1).toString();
      expect(p.vitaliumAvailability().rawGrams, 5);
      expect(p.vitaliumAvailability().maxPoints, 1);
      final use = p.useVitalium(refined: false);
      await _quantity(tester, '1');
      await _accept(tester);
      expect(await use, isTrue);
      expect(p.currentHp(), p.maximumHp());
      expect(state.inventario, isNot(contains(raw)));
      expect(state.inventario, containsAll([scanner, weapon]));
      expect(p.vitaliumAvailability().rawGrams, 0);
      expect(p.vitaliumAvailability().canRaw, isFalse);
      expect(p.vitaliumAvailability().canRefined, isTrue);
      await _close(tester);
    },
  );

  testWidgets(
    'Ospite, disconnessione prima della conferma e ritentativo di una ricevuta senza ripagare',
    (tester) async {
      final (state, p) = await _mount(tester);
      final room = _VitaliumRoom();
      final encounter = <String, dynamic>{
        'encounterId': _encounter,
        'fightStarted': true,
        'fightInstanceId': 'vig1',
        'round': 2,
        'activeIndex': 0,
        'tokens': <Map<String, dynamic>>[
          for (final token in state.masterInitiativeTokens as List)
            Map<String, dynamic>.from(token as Map),
        ],
      };
      state.modalitaMaster = false;
      state.realtimeService = room;
      state.realtimeVisibleInitiativeSnapshot = encounter;
      state.realtimeSelectedEncounterId = _encounter;
      state.realtimeAutoReconnectEnabled = true;
      final abandoned = p.useVitalium(refined: false, encounterId: _encounter);
      await _quantity(tester, '4');
      room.connected = false;
      await _accept(tester);
      expect(await abandoned, isFalse);
      expect(room.packets, isEmpty);
      expect(state.currentOculumController.text, '10');
      expect(p.currentHp(), 5);
      expect(p.vitaliumAvailability().rawGrams, 300);
      room.connected = true;
      final use = p.useVitalium(refined: false, encounterId: _encounter);
      await _quantity(tester, '4');
      await _accept(tester);
      expect(await use, isTrue);
      _receipt(state, p, 'azione');
      expect(room.packets, hasLength(1));
      expect(room.packets.single['encounterId'], _encounter);
      final spend = room.packets.single['turnResourceSpends'].single;
      expect(spend['sheetTag'], p.ownerTag());
      expect(spend['resource'], 'azione');
      expect(spend.containsKey('_turnSpendRetryScope'), isFalse);
      await p.flushTurnResourceSpends();
      await p.flushTurnResourceSpends();
      expect(room.packets, hasLength(2));
      expect(room.packets.last['turnResourceSpends'].single['id'], spend['id']);
      expect(
        state.appliedOnlineCombatTurnResourceSpendIds,
        unorderedEquals([spend['id']]),
      );
      expect(state.pendingOnlineCombatTurnResourceSpends, isEmpty);
      expect(state.currentOculumController.text, '6');
      expect(p.currentHp(), 9);
      expect(p.vitaliumAvailability().rawGrams, 280);
      expect(p.vitaliumAvailability().canRaw, isFalse);
      state.realtimeService = null;
      await _close(tester);
    },
  );

  testWidgets(
    'A 320 px la scorta è unica e la priorità risparmia il lotto scelto per secondo',
    (tester) async {
      final (state, p) = await _mount(tester, fight: false);
      tester.view.physicalSize = const Size(320, 640);
      final raw = state.inventario.first as InventoryItem;
      raw
        ..quantita = 1
        ..peso = .009;
      final loose = InventoryItem(
        nome: 'Vitalium Grezzo',
        peso: .012,
        quantita: 2,
        note: 'Estratto',
        livelloOggetto: 7,
        craftData: const {
          'material': 'vitalium_grezzo',
          'grams': 12,
          'materialLevel': 7,
          'effect': 'Passivo',
          'sourceRealm': 'R',
          'active': false,
        },
      );
      state.inventario.add(loose);
      final options = p.vitaliumAvailability();
      expect(options.rawGrams, 9);
      expect(options.materialGrams, 24);
      expect(options.maxRawPoints, 1);
      expect(options.maxMaterialPoints, 4);
      expect(options.maxPoints, 6);
      final use = p.useVitalium(refined: false);
      await _quantity(tester, '4');
      expect(tester.widget<FilledButton>(_confirm).onPressed, isNotNull);
      expect(find.text('Scorta unica · 33 g'), findsOneWidget);
      expect(find.text('9 g in confezioni · 11 g sfusi'), findsOneWidget);
      final materialChip = find.byKey(
        const ValueKey('vitalium-stock-material'),
      );
      await tester.ensureVisible(materialChip);
      await _pump(tester);
      await tester.tap(materialChip);
      await tester.pump();
      expect(tester.widget<ChoiceChip>(materialChip).selected, isTrue);
      expect(tester.widget<Text>(_amount).data, contains('20 g · 4 Oculum'));
      await _accept(tester);
      expect(await use, isTrue);
      expect(p.currentHp(), 9);
      expect(state.currentOculumController.text, '6');
      expect(oculumRawVitaliumGrams(raw), 9);
      expect(oculumMaterialVitaliumGrams(loose), 4);
      expect(loose.quantita, 1);
      expect(loose.peso, .004);
      expect(loose.livelloOggetto, 7);
      expect(loose.note, 'Estratto');
      expect(loose.craftData, {
        'material': 'vitalium_grezzo',
        'grams': 4,
        'materialLevel': 7,
        'effect': 'Passivo',
        'sourceRealm': 'R',
        'active': false,
      });
      expect(
        oculumMaterialVitaliumGrams(InventoryItem.fromJson(loose.toJson())),
        4,
      );
      expect(tester.takeException(), isNull);
      await _close(tester);
    },
  );

  testWidgets(
    'Anche 4 g e 3 g si sommano per pagare una volta. Creazioni, innesti e materiali attivi restano esclusi',
    (tester) async {
      final (state, p) = await _mount(tester);
      final raw = state.inventario.first as InventoryItem;
      raw
        ..quantita = 1
        ..peso = .004;
      final loose = InventoryItem(
        nome: 'Vitalium Grezzo',
        peso: .003,
        quantita: 1,
        note: 'Sfuso',
        craftData: const {'material': 'vitalium_grezzo', 'grams': 3},
      );
      final excluded = [
        for (final data in <Map<String, dynamic>>[
          {'active': true},
          {
            'forgedRecipes': ['forge'],
          },
          {
            'craftLuckReceipts': {'r': 1},
          },
          {'wearable': true},
          {'clothing': true},
          {
            'materialInlays': [1],
          },
          {'titleItem': true},
          {'material': 'altro'},
          {'creationId': 'c'},
        ])
          InventoryItem(
            nome: 'Vitalium Grezzo',
            peso: 2,
            quantita: 1,
            note: 'Creazione',
            craftData: {'material': 'vitalium_grezzo', 'grams': 2000, ...data},
          ),
        InventoryItem(
          nome: 'Lama',
          peso: .5,
          quantita: 1,
          note: 'Lama',
          arma: true,
          craftData: const {'material': 'vitalium_grezzo', 'grams': 500},
        ),
      ];
      state.inventario.addAll([loose, ...excluded]);
      final saved = [for (final entry in excluded) entry.toJson()];
      expect(p.vitaliumAvailability().rawGrams, 4);
      expect(p.vitaliumAvailability().materialGrams, 3);
      expect(p.vitaliumAvailability().maxPoints, 1);
      final use = p.useVitalium(refined: false);
      await _quantity(tester, '1');
      expect(find.text('Scorta unica · 7 g'), findsOneWidget);
      expect(find.text('4 g in confezioni · 1 g sfusi'), findsOneWidget);
      await _accept(tester);
      expect(await use, isTrue);
      expect(state.inventario, isNot(contains(raw)));
      expect(oculumMaterialVitaliumGrams(loose), 2);
      expect(loose.craftData['grams'], 2);
      expect(p.vitaliumAvailability().maxPoints, 0);
      expect(p.vitaliumAvailability().canRaw, isFalse);
      expect(state.currentOculumController.text, '9');
      expect(p.currentHp(), 6);
      expect([for (final entry in excluded) entry.toJson()], saved);
      await _close(tester);
    },
  );

  testWidgets(
    'Lo sfuso scelto da inventario resta selezionato. Nessuna spesa oltre la Vita mancante',
    (tester) async {
      final (state, p) = await _mount(tester, active: 1, oculum: 0);
      final loose = InventoryItem(
        nome: 'Vitalium Grezzo',
        peso: .05,
        quantita: 1,
        note: 'Sfuso',
        craftData: const {'material': 'vitalium_grezzo', 'grams': 50},
      );
      state.inventario.add(loose);
      state.currentHpController.text = (p.maximumHp() - 2).toString();
      expect(p.vitaliumAvailability().maxPoints, 2);
      final use = p.useMerchantItem(loose);
      await _quantity(tester, '3');
      expect(tester.widget<FilledButton>(_confirm).onPressed, isNull);
      expect(
        tester
            .widget<ChoiceChip>(
              find.byKey(const ValueKey('vitalium-stock-material')),
            )
            .selected,
        isTrue,
      );
      await tester.enterText(_points, '2');
      await tester.pump();
      expect(
        tester.widget<Text>(_amount).data,
        contains('10 g · 4 Materia + 4 Volontà'),
      );
      await _accept(tester);
      await use;
      expect(p.currentHp(), p.maximumHp());
      expect(state.currentMateriaController.text, '8');
      expect(state.currentVolontaController.text, '8');
      expect(state.currentOculumController.text, '0');
      expect(p.vitaliumAvailability().rawGrams, 300);
      expect(loose.craftData['grams'], 40);
      expect(loose.peso, .04);
      _receipt(state, p, 'reazione');
      await _close(tester);
    },
  );

  testWidgets(
    'Fine Fight remota chiude la conferma prima o dopo la sua apertura senza spese',
    (tester) async {
      final (state, p) = await _mount(tester);
      for (final immediate in [true, false]) {
        final panels = FightPanels();
        final use = p.useVitalium(
          refined: immediate,
          encounterId: _encounter,
          panels: panels,
        );
        if (!immediate) {
          await _pump(tester);
          expect(_confirm, findsOneWidget);
        }
        panels.close();
        await _pump(tester);
        await tester.pump();
        expect(_confirm, findsNothing);
        expect(await use, isFalse);
        expect(
          await p.useVitalium(
            refined: false,
            encounterId: _encounter,
            panels: panels,
          ),
          isFalse,
        );
      }
      expect(p.currentHp(), 5);
      expect(p.vitaliumAvailability().rawGrams, 300);
      expect(p.vitaliumAvailability().refinedUnits, 2);
      expect(state.currentOculumController.text, '10');
      expect(state.pendingOnlineCombatTurnResourceSpends, isEmpty);
      await _close(tester);
    },
  );
}
