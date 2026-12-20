import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:oculum/services/oculum_realtime_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_eiva_integration_test.dart' show openEivaForTest;
import 'oculum_escape_provoker_test.dart' show mountFight;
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

CharacterArt _artEntry({bool enabled = true}) => CharacterArt(
  nome: 'Emblem Art',
  tipo: 'Emblem Art',
  descrizione: '',
  skills: [],
  sbloccata: enabled,
);

Future<(dynamic, OculumPerformanceProbe)> _setup(
  WidgetTester t, {
  bool pair = false,
  bool enabled = true,
  int hp = 5,
  int mana = 1,
}) async {
  _art(t);
  final (s, p) = await mountFight(t);
  s.arti
    ..clear()
    ..add(_artEntry(enabled: enabled));
  s.livelloController.text = '2';
  s.currentHpController.text = '$hp';
  s.resilienzaController.text = '30';
  s.currentResilienzaController.text = '30';
  s.oculumController.text = '30';
  s.currentOculumController.text = '$mana';
  s.masterInitiativeActiveIndex = 0;
  s.masterInitiativeRound = 0;
  s.masterInitiativeManualOrder = false;
  p.invalidateDerivedCaches();
  p.saveSheet();
  final tokens = s.masterInitiativeTokens as List<Map<String, dynamic>>;
  tokens.removeRange(pair ? 2 : 1, tokens.length);
  for (final actor in tokens) {
    actor.addAll(<String, dynamic>{
      'fightInstanceId': 'rite-1',
      'initiativeRoll': 10,
      'initiativeUnwoundedTotal': 10,
      'initiativeTotal': 10,
    });
  }
  p.recordCurrentEncounter();
  s.masterInitiativeGroups.first.addAll(<String, dynamic>{
    'fightInstanceId': 'rite-1',
    'fightStarted': true,
    'combatEnded': false,
  });
  return (s, p);
}

void _turns(OculumPerformanceProbe p, int count) {
  for (var i = 0; i < count; i++) {
    p.turn();
  }
}

class _Guest extends OculumRealtimeService {
  _Guest()
    : super(
        roomId: 'test-emblem',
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
    return true;
  }

  @override
  bool get isConnected => true;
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
    return true;
  }
}

void main() {
  testWidgets(
    'Emblem Art, ogni 3 turni e 6 turni. Nessun doppio contando la stessa Azione o due Art',
    (t) async {
      final (s, p) = await _setup(t);
      try {
        s.arti.add(_artEntry());
        final actor = s.masterInitiativeTokens.first;
        final base = actor['initiativeTotal'] as int;
        _turns(p, 2);
        final unwounded = actor['initiativeUnwoundedTotal'];
        final wounded = actor['initiativeTotal'] as int;
        expect(p.currentHp(), 5);
        p.reportedTurn(6);
        expect(actor['initiativeTotal'], wounded);
        p.turn();
        expect(actor['initiativeTotal'], wounded + 1);
        expect(actor['initiativeUnwoundedTotal'], unwounded);
        expect(p.currentHp(), 5);
        p.setTurn(round: 2, activeIndex: 0);
        p.turn();
        _turns(p, 2);
        expect(p.currentHp(), 5);
        p.turn();
        expect(p.currentHp(), 39);
        expect(s.currentOculumController.text, '8');
        expect(
          actor['initiativeTotal'],
          oculumWoundedInitiative(unwounded, hp: 39, maxHp: p.maximumHp()) + 2,
        );
        expect(base, greaterThan(0));
      } finally {
        await closeFixture(t, p);
      }
    },
  );
  testWidgets('Niente Art bloccata e niente recupero in Role', (t) async {
    final (s, p) = await _setup(t, enabled: false);
    try {
      _turns(p, 6);
      expect(p.currentHp(), 5);
      s.arti
        ..clear()
        ..add(_artEntry());
      s.masterInitiativeGroups.first['fightStarted'] = false;
      _turns(p, 6);
      expect(p.currentHp(), 5);
      expect(s.currentOculumController.text, '1');
    } finally {
      await closeFixture(t, p);
    }
  });
  testWidgets('Scatta anche in Prova, prima di riordinare al giro successivo', (
    t,
  ) async {
    final (s, p) = await _setup(t, pair: true, hp: 100);
    try {
      s.masterInitiativeGroups.first['trainingMode'] = true;
      final actors = s.masterInitiativeTokens as List<Map<String, dynamic>>;
      final hero = actors.first;
      final enemy = actors.last;
      enemy['initiativeUnwoundedTotal'] = 5;
      _turns(p, 5);
      expect(actors[s.masterInitiativeActiveIndex], same(enemy));
      expect(
        hero['initiativeTotal'],
        oculumWoundedInitiative(10, hp: p.currentHp(), maxHp: p.maximumHp()) +
            1,
      );
      p.turn();
      expect(actors[s.masterInitiativeActiveIndex], same(hero));
    } finally {
      await closeFixture(t, p);
    }
  });
  testWidgets('La fine del Fight toglie l’incremento. Si riparte da zero', (
    t,
  ) async {
    final (s, p) = await _setup(t);
    try {
      _turns(p, 3);
      final before = s.masterInitiativeTokens.first['initiativeTotal'] as int;
      await p.finishEncounter('encounter_1', automatic: true);
      expect(s.masterInitiativeGroups.first['combatEnded'], isTrue);
      expect(s.masterInitiativeTokens.first['initiativeTotal'], before - 1);
      p.startFight('encounter_1');
      _turns(p, 3);
      expect(p.currentHp(), 5);
      expect(s.currentOculumController.text, '1');
    } finally {
      await closeFixture(t, p);
    }
  });

  testWidgets('Il bonus non cresce fuori Fight o dopo una fuga', (t) async {
    final (s, p) = await _setup(t, pair: true);
    try {
      s.masterInitiativeManualOrder = true;
      _turns(p, 6);
      final hero = s.masterInitiativeTokens.firstWhere(
        (token) => token['sheetTag'] == p.ownerTag(),
      );
      expect(hero['emblemTurnLedger']['initiative'], 1);
      final before = hero['initiativeTotal'] as int;
      p.recordCurrentEncounter();
      s.masterInitiativeGroups.first['rewardFightInstanceId'] = 'rite-1';
      final source = p.ownerTag();
      s.onlineCombatRequests['attempt'] = <String, dynamic>{
        'kind': 'escape',
        'id': 'attempt',
        'status': 'pending',
        'encounterId': 'encounter_1',
        'fightInstanceId': 'rite-1',
        'scope': p.permissionScope,
        'sourceTag': source,
        'sourceName': source,
      };
      p.escapeEvent(<String, dynamic>{
        'stage': 'result',
        'id': 'escape-result:attempt',
        'escapeId': 'attempt',
        'scope': p.permissionScope,
        'encounterId': 'encounter_1',
        'sourceTag': source,
        'success': true,
      });
      expect(hero['outsideFight'], isTrue);
      expect(hero['initiativeTotal'], before - 1);
      _turns(p, 6);
      expect(p.currentHp(), 5);
      expect(s.currentOculumController.text, '1');
    } finally {
      await closeFixture(t, p);
    }
  });

  testWidgets(
    'Sesta Azione, minimi margini e riserve temporanee già oltre il tetto',
    (t) async {
      final (s, p) = await _setup(t);
      try {
        s.currentHpController.text = '${p.maximumHp() - 2}';
        s.currentOculumController.text = '29';
        s.hpTempController.text = '7';
        _turns(p, 6);
        expect(p.currentHp(), p.maximumHp());
        expect(s.currentOculumController.text, '30');
        expect(s.temporaryOculum, 0);
        expect(s.hpTempController.text, '7');
        s.temporaryOculum = 6;
        s.temporaryOculumRollsRemaining = 8;
        s.currentOculumController.text = '36';
        _turns(p, 6);
        expect(s.currentOculumController.text, '36');
        expect(s.temporaryOculum, 6);
        expect(s.hpTempController.text, '7');
      } finally {
        await closeFixture(t, p);
      }
    },
  );

  testWidgets(
    'Un incremento percentuale non produce una riserva oltre il massimo',
    (t) async {
      final (s, p) = await _setup(t, mana: 19);
      try {
        s.titoli.add(
          OculumTitle.fromJson({
            'nome': 'Luna',
            'openAttiva': true,
            'openEffects': [
              {
                'type': 'planar',
                'target': 'senka_moon_open',
                'valueExpression': '25',
                'resource': '5',
              },
            ],
          }),
        );
        p.invalidateDerivedCaches();
        expect(p.coreStats()['oculum'], 24);
        _turns(p, 6);
        expect(p.coreStats()['oculum'], 29);
        expect(s.currentOculumController.text, '23');
        expect(s.temporaryOculum, 0);
      } finally {
        await closeFixture(t, p);
      }
    },
  );

  testWidgets(
    'Con Oculum addormentato il recupero viene dimezzato prima di applicare il tetto',
    (t) async {
      final (s, p) = await _setup(t, mana: 29);
      try {
        s.oculumAddormentato = true;
        _turns(p, 6);
        expect(s.currentOculumController.text, '30');
        expect(p.coreStats()['oculum'], 0);
        s.currentOculumController.text = '10';
        _turns(p, 6);
        expect(s.currentOculumController.text, '13');
        expect(s.temporaryOculum, 0);
      } finally {
        await closeFixture(t, p);
      }
    },
  );

  testWidgets(
    'Un altro personaggio in turno riceve la cura sulla propria scheda',
    (t) async {
      final (s, p) = await _setup(t);
      try {
        final other =
            Map<String, dynamic>.from(
                jsonDecode(jsonEncode(p.snapshot())) as Map,
              )
              ..['id'] = 'OTHER'
              ..['sheetTag'] = 'OTHER'
              ..['planarRuntime'] = <String, dynamic>{};
        s.schedePersonaggio.add(other);
        p.ensureSheetTags();
        final assigned = s.schedePersonaggio[1]['sheetTag'] as String;
        final actor = s.masterInitiativeTokens.first as Map<String, dynamic>;
        actor
          ..['id'] = assigned
          ..['sheetTag'] = assigned;
        _turns(p, 6);
        expect(s.schedaCorrente, 0);
        expect(p.currentHp(), 5);
        expect(s.currentOculumController.text, '1');
        expect(s.schedePersonaggio[1]['currentHp'], '39');
        expect(s.schedePersonaggio[1]['currentOculum'], '8');
        expect(s.masterInitiativeTokens.first['currentHp'], 39);
        expect(s.masterInitiativeTokens.first['currentOculum'], 8);
      } finally {
        await closeFixture(t, p);
      }
    },
  );

  testWidgets(
    'Consegna online dal Master al solo proprietario, idempotente anche dopo ricarica',
    (t) async {
      final (s, p) = await _setup(t);
      try {
        s.activeCampaignId = 'test';
        final owner = p.ownerTag();
        final other =
            Map<String, dynamic>.from(
                jsonDecode(jsonEncode(p.snapshot())) as Map,
              )
              ..['id'] = 'MIRROR'
              ..['sheetTag'] = 'MIRROR'
              ..['arti'] =
                  <dynamic>[] // vecchia copia senza l’Art
              ..['realtimeSharedSheet'] = true
              ..['realtimeSourceSheetTag'] = owner
              ..['planarRuntime'] = <String, dynamic>{};
        s.schedePersonaggio.add(other);
        p.ensureSheetTags();
        final assigned = s.schedePersonaggio[1]['sheetTag'] as String;
        final actor = s.masterInitiativeTokens.first as Map<String, dynamic>;
        actor
          ..['id'] = assigned
          ..['sheetTag'] = assigned;
        _turns(p, 6);
        expect(s.schedePersonaggio[1]['currentHp'], '5');
        expect(s.schedePersonaggio[1]['currentOculum'], '1');
        expect(p.currentHp(), 5);
        p.recordCurrentEncounter();
        final group = s.masterInitiativeGroups.first as Map<String, dynamic>;
        final public = jsonEncode(p.publicEncounter(group));
        expect(public, contains('personalTurnCycles'));
        expect(public, isNot(contains('emblemTurnLedger')));
        expect(public, isNot(contains('Emblem Art')));
        final secret = Map<String, dynamic>.from(
          jsonDecode(jsonEncode(group)) as Map,
        );
        secret['tokens'][0]['hidden'] = true;
        expect(
          jsonEncode(p.publicEncounter(secret)),
          isNot(contains('personalTurnCycles')),
        );
        secret['tokens'][0]['hidden'] = false;
        secret['masterOnlyDraft'] = true;
        expect(
          jsonEncode(p.publicEncounter(secret)),
          isNot(contains('personalTurnCycles')),
        );
        _turns(p, 6);
        p.recordCurrentEncounter();
        final catchUp = jsonEncode(
          p.publicEncounter(s.masterInitiativeGroups.first),
        );
        expect(jsonDecode(catchUp)['tokens'][0]['personalTurnCycles'], 2);
        s.modalitaMaster = false;
        s.realtimeService = _Guest();
        s.realtimeUsers = <Map<String, dynamic>>[
          {
            'sessionId': 'host',
            'role': 'master',
            'campaignId': 'test',
            'activeSheetTag': 'OTHER',
          },
        ];
        void sync(
          int revision, {
          String sender = 'host',
          String campaign = 'test',
          String? data,
        }) => p.receiveInitiative({
          'sessionId': sender,
          'senderRole': 'master',
          'revision': revision,
          'campaignId': campaign,
          'snapshot': {
            'encounters': [jsonDecode(data ?? public)],
          },
        });
        sync(1, sender: 'other');
        sync(2, campaign: 'old');
        expect(p.currentHp(), 5);
        sync(3, data: catchUp);
        expect(p.currentHp(), 73);
        expect(s.currentOculumController.text, '15');
        sync(4);
        expect(p.currentHp(), 73);
        p.load(p.snapshot());
        sync(5, data: catchUp);
        expect(p.currentHp(), 73);
        expect(s.currentOculumController.text, '15');
        final full = jsonDecode(catchUp);
        full['tokens'][0]['personalTurnCycles'] = 3;
        s.currentHpController.text = '${p.maximumHp()}';
        s.currentOculumController.text = '30';
        sync(6, data: jsonEncode(full));
        s.currentHpController.text = '4';
        s.currentOculumController.text = '1';
        p.saveSheet();
        sync(7, data: jsonEncode(full));
        expect(p.currentHp(), 4);
        expect(s.currentOculumController.text, '1');
      } finally {
        s.realtimeService = null;
        await closeFixture(t, p);
      }
    },
  );

  testWidgets(
    'Due campagne con le stesse pedine restano isolate alla riapertura',
    (t) async {
      final (s, p) = await _setup(t);
      try {
        s.activeCampaignId = 'a';
        Map<String, dynamic> save() {
          p.saveSheet();
          return Map<String, dynamic>.from(
            jsonDecode(jsonEncode(p.campaignSnapshot())) as Map,
          );
        }

        final b = save()..['id'] = 'b';
        _turns(p, 5);
        final a = save();
        p.loadCampaign(b);
        p.turn();
        expect(p.currentHp(), 5);
        expect(s.masterInitiativeTokens.first['emblemTurnLedger']['turns'], 1);
        p.loadCampaign(a);
        expect(s.masterInitiativeTokens.first['emblemTurnLedger']['turns'], 5);
        p.turn();
        expect(p.currentHp(), 39);
        expect(s.currentOculumController.text, '8');
        p.loadCampaign(save());
        p.setTurn(round: 5, activeIndex: 0);
        p.turn();
        expect(p.currentHp(), 39);
        expect(s.currentOculumController.text, '8');
        expect(s.masterInitiativeTokens.first['emblemTurnLedger']['turns'], 6);
      } finally {
        await closeFixture(t, p);
      }
    },
  );

  testWidgets(
    'Passa, scadenza rapida e Reazione hanno effetti distinti sul contatore',
    (t) async {
      _art(t);
      final (s, p, _, _, _, roster, _) = await openEivaForTest(t, false);
      try {
        s.datiCaricati = false;
        s.arti
          ..clear()
          ..add(_artEntry());
        Future<void> wait([int ms = 0]) async {
          if (ms > 0) await t.pump(Duration(milliseconds: ms));
          await t.pump();
          await t.pump();
        }

        Future<void> tap(String id) async {
          await t.tap(find.byKey(ValueKey('eiva_$id')));
          await wait();
        }

        await tap('pass');
        await wait(300);
        await tap('pass_confirm');
        await wait(400);
        expect(roster.first['emblemTurnLedger']['turns'], 1);
        p.setTurn(round: 1, activeIndex: 0);
        await wait(200);
        await tap('quick_toggle');
        await wait(90000);
        expect(roster.first['emblemTurnLedger']['turns'], 2);
        await tap('quick_toggle');
        expect(await p.utilitySpend('reazione'), isTrue);
        expect(roster.first['emblemTurnLedger']['turns'], 2);
      } finally {
        await closeFixture(t, p);
      }
    },
  );
}
