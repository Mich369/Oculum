import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

class _PawnRestartTransport extends OculumRealtimeService {
  _PawnRestartTransport()
    : super(
        roomId: 'pawn_fight_restart_test',
        playerName: 'Hero',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      );

  @override
  bool get isConnected => true;

  @override
  String get channelName => 'oculum_secure_pawn-fight-restart-test';

  final combatEvents = <(String, Map<String, dynamic>)>[];
  final pawnEvents = <(String, Map<String, dynamic>)>[];

  @override
  Future<bool> sendCombatEvent(
    String event,
    Map<String, dynamic> payload,
  ) async {
    combatEvents.add((event, Map<String, dynamic>.from(payload)));
    return true;
  }

  @override
  Future<void> sendPawnEvent(String event, Map<String, dynamic> payload) async {
    pawnEvents.add((event, Map<String, dynamic>.from(payload)));
  }
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  required String reason,
}) async {
  // Local persistence needs real IO; timers stay on the tester's fake clock.
  // Keep the bound below Pawn's twelve-second response timeout.
  for (var attempt = 0; attempt < 120 && !condition(); attempt++) {
    await tester.pump(const Duration(milliseconds: 20));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
  }
  expect(condition(), isTrue, reason: reason);
}

Map<String, dynamic> _fightSnapshot(dynamic state, String instance) => {
  'campaignId': state.activeCampaignId,
  'encounterId': 'encounter_1',
  'fightStarted': true,
  'combatEnded': false,
  'round': 1,
  'activeIndex': 0,
  'tokens': [
    for (final token in state.masterInitiativeTokens as List)
      {...Map<String, dynamic>.from(token as Map), 'fightInstanceId': instance},
  ],
};

void main() {
  _intentTests();
  for (final scenario in [
    (afterTimeout: false, reflected: false),
    (afterTimeout: true, reflected: false),
    (afterTimeout: false, reflected: true),
  ]) {
    final afterTimeout = scenario.afterTimeout;
    final reflected = scenario.reflected;
    testWidgets(
      'Fight restart rejects a Pawn result ${afterTimeout
          ? 'after timeout recovery'
          : reflected
          ? 'for reflected damage'
          : 'while defense is awaiting it'}',
      (tester) async {
        final (state, probe) = await mountFight(tester);
        final transport = _PawnRestartTransport();
        final owner = probe.ownerTag();
        state.modalitaMaster = false;
        state.sonoCoMaster = false;
        state.isMasterHost = false;
        state.realtimeService = transport;
        state.realtimeUsers = <Map<String, dynamic>>[
          {
            'campaignId': state.activeCampaignId,
            'activeSheetTag': 'MASTER',
            'role': 'master',
          },
          {
            'sessionId': 'enemy-session',
            'activeSheetTag': 'ENEMY',
            'role': 'player',
          },
        ];
        state.realtimeEncounterSnapshots = <Map<String, dynamic>>[];
        state.realtimeVisibleInitiativeSnapshot = _fightSnapshot(
          state,
          'previous-fight',
        );
        state.fortuna = 0;
        state.currentHpController.text = '100';
        state.scudoController.text = '0';
        state.scudoOculumController.text = '0';
        state.hpTempController.text = '0';
        state.pawnGuardians
          ..clear()
          ..add(
            OculumPawnGuardian(
              id: 'restart-pawn',
              ownerTag: 'OTHER',
              targets: [owner],
              hp: 30,
            ),
          );
        final attack = <String, dynamic>{
          'id': 'pawn-restart-${afterTimeout ? 'timeout' : 'waiting'}',
          'scope': probe.permissionScope,
          'campaignId': state.activeCampaignId,
          'encounterId': 'encounter_1',
          'sourceTag': 'ENEMY',
          'sourceName': 'Enemy',
          'sourceFightInstance': 'previous-fight',
          'targetTag': owner,
          'targetName': 'Hero',
          'targetFightInstance': 'previous-fight',
          'attack': 20,
          'natural': 10,
          'damage': 30,
          'element': 'fisico',
          'choice': 'vc',
          'effects': [
            {'type': 'danno', 'valueExpression': '0', 'bypassDefense': true},
          ],
          'status': 'pending',
        };
        if (reflected) {
          attack['sourceTag'] = owner;
          attack['targetTag'] = 'ENEMY';
        }
        state.onlineCombatRequests[attack['id']] = attack;
        var completed = false;
        Future<void>? resolving;
        if (reflected) {
          probe.receiveCombat('combat_defense', {
            ...attack,
            'senderTag': 'ENEMY',
            'senderRole': 'player',
            'sessionId': 'enemy-session',
            'defense': 25,
            'defenseChoice': 'cm',
            'runicReflectedDamage': 30,
          });
        } else {
          resolving = probe.resolveCombatDefense(attack, 'cm', 0).then((_) {
            completed = true;
          });
        }
        await _pumpUntil(
          tester,
          () =>
              (state.pawnPendingDamage as Map).isNotEmpty &&
              transport.pawnEvents.any(
                (event) => event.$1 == 'pawn_intercept_request',
              ),
          reason: 'The hit must reach the remote Pawn interception wait.',
        );
        final pending = Map<String, dynamic>.from(
          state.pawnPendingDamage as Map,
        );
        expect(pending['amount'], greaterThan(0));
        expect(state.currentHpController.text, '100');
        expect(completed, isFalse);

        if (afterTimeout) {
          await tester.pump(const Duration(seconds: 13));
          await _pumpUntil(
            tester,
            () => completed,
            reason: 'The defense must finish its timeout before recovery.',
          );
          expect(
            (state.pawnDamageWaiters as Map).containsKey(pending['requestId']),
            isFalse,
          );
          expect((state.pawnPendingDamage as Map).isNotEmpty, isTrue);
        }

        state.realtimeVisibleInitiativeSnapshot = _fightSnapshot(
          state,
          'new-fight',
        );
        final hp = state.currentHpController.text;
        final logs = List<Object?>.from(state.logEventi as List);
        final encounters = jsonEncode(state.masterInitiativeGroups);
        final defensesBeforeRestartReply = transport.combatEvents
            .where((event) => event.$1 == 'combat_defense')
            .length;
        final result = <String, dynamic>{
          'campaignId': state.activeCampaignId,
          'senderRole': 'master',
          'senderTag': 'MASTER',
          'requestId': pending['requestId'],
          'sheetTag': pending['sheetTag'],
          'remaining': pending['amount'],
        };
        probe.receiveRealtime('pawn_intercept_result', result);
        await _pumpUntil(
          tester,
          () =>
              reflected ? (state.pawnPendingDamage as Map).isEmpty : completed,
          reason: 'The obsolete Pawn result must finish the waiting defense.',
        );
        if (resolving != null) await resolving;
        await tester.pump();
        probe.receiveRealtime('pawn_intercept_result', result);
        await tester.pump();

        expect(state.currentHpController.text, hp);
        expect(state.logEventi, logs);
        expect(jsonEncode(state.masterInitiativeGroups), encounters);
        expect(state.pawnPendingDamage, isEmpty);
        expect(state.pawnDamageWaiters, isEmpty);
        expect(state.pawnDamageRetryTimers, isEmpty);
        expect(
          transport.combatEvents.where((event) => event.$1 == 'combat_defense'),
          hasLength(defensesBeforeRestartReply),
        );
        state.realtimeService = null;
        await closeFixture(tester, probe);
      },
    );
  }
}

class _Interception {
  _Interception(this.tester, this.s, this.p);

  final WidgetTester tester;
  final dynamic s;
  final OculumPerformanceProbe p;
  final transport = _PawnRestartTransport();
  late final String owner = p.ownerTag();
  late final Map<String, dynamic> attack = {
    'id': 'echo',
    'attackGroupId': 'volley',
    'scope': p.permissionScope,
    'campaignId': s.activeCampaignId,
    'encounterId': 'encounter_1',
    'sourceTag': 'ENEMY',
    'sourceFightInstance': 'current',
    'targetTag': owner,
    'targetFightInstance': 'current',
    'level': 5,
  };
  late final Map<String, dynamic> result;
  Future<void>? hit;
  Map get pending => s.pawnPendingDamage as Map;
  void join() {
    s.modalitaMaster = false;
    s.sonoCoMaster = false;
    s.isMasterHost = false;
    s.realtimeService = transport;
    s.realtimeUsers = <Map<String, dynamic>>[
      {
        'campaignId': s.activeCampaignId,
        'activeSheetTag': 'MASTER',
        'role': 'master',
      },
    ];
    s.realtimeEncounterSnapshots = <Map<String, dynamic>>[];
    s.realtimeVisibleInitiativeSnapshot = _fightSnapshot(s, 'current');
  }

  void prepare() {
    s.activeCampaignId = "pawn-campaign";
    join();
    s.activeStructuredEffects.clear();
    s.activeConditions.clear();
    s.inventario.clear();
    s.titoli.clear();
    s.arti.clear();
    s.skills.clear();
    // These intentionally low HP totals would otherwise draw a random
    // Force state. Esplosione Oculum can legitimately heal another 25 HP.
    s.statoForzaPronto = false;
    s.statoForzaAttivo = '';
    s.fortuna = 0;
    s.livelloController.text = '5';
    s.currentHpController.text = '16';
    s.resilienzaController.text = '10';
    s.currentResilienzaController.text = '10';
    s.scudoOculumController.text = '0';
    s.hpTempController.text = '0';
    s.scudoController.text = '0';
    s.obserController.text = '200';
    s.schedePersonaggio[0]['partialAwakeningHalfHpTriggered'] = true;
    p.invalidateDerivedCaches();
    s.pawnGuardians
      ..clear()
      ..add(
        OculumPawnGuardian(
          id: 'test-pawn',
          ownerTag: 'OTHER',
          targets: [owner],
          hp: 30,
        ),
      );
    s.onlineCombatRequests[attack['id']] = attack;
  }

  Future<void> start({
    int remaining = 20,
    bool direct = false,
    bool shields = false,
  }) async {
    if (direct) {
      p.addCondition('elettrizzato');
      final condition = p.conditions.last;
      condition.metadata['damageIntent'] = {'nonLethalAttack': true};
      p.tickConditions(condition.tickTrigger);
    } else {
      hit = p.hitWithMode(100, attack, bypass: !shields);
    }
    await _pumpUntil(
      tester,
      () => transport.pawnEvents.any((e) => e.$1 == 'pawn_intercept_request'),
      reason: 'Pawn request sent',
    );
    result = {
      'campaignId': s.activeCampaignId,
      'senderRole': 'master',
      'senderTag': 'MASTER',
      'requestId': pending['requestId'],
      'sheetTag': owner,
      'remaining': remaining,
    };
    expect(pending['amount'], greaterThanOrEqualTo(remaining));
  }

  void answer() => p.receiveRealtime('pawn_intercept_result', result);
  Future<void> finish() async {
    answer();
    answer();
    await tester.pump();
    await hit;
    answer();
    await tester.pump();
    expect(pending, isEmpty);
    expect(s.pawnDamageWaiters, isEmpty);
    expect(s.pawnDamageRetryTimers, isEmpty);
  }

  Future<void> timeout() async {
    await tester.pump(const Duration(seconds: 13));
    await hit;
    expect(s.pawnDamageWaiters, isEmpty);
    expect(pending, isNotEmpty);
  }

  void restore() {
    p.saveSheet();
    final data =
        jsonDecode(jsonEncode(p.campaignSnapshot())) as Map<String, dynamic>;
    s.realtimeService = null;
    p.loadCampaign(data);
    join();
    expect(pending['requestId'], result['requestId']);
  }

  void switchSheet() {
    p.saveSheet();
    final other = jsonDecode(jsonEncode(p.snapshot())) as Map<String, dynamic>
      ..['sheetTag'] = 'HERO-B'
      ..['id'] = 'HERO-B'
      ..['currentHp'] = '27'
      ..['obser'] = '901';
    s.schedePersonaggio.add(other);
    s.schedaCorrente = 1;
    p.load(other);
    p.ensureSheetTags();
    expect(p.ownerTag(), isNot(owner));
  }
}

void _intentTests() {
  void run(String name, Future<void> Function(_Interception) body) {
    testWidgets('Pawn · $name', (tester) async {
      final (s, p) = await mountFight(tester);
      final f = _Interception(tester, s, p)..prepare();
      try {
        await body(f);
      } finally {
        s.realtimeService = null;
        await closeFixture(tester, p);
      }
    });
  }

  run('due conferme nello stesso frame applicano il residuo una volta', (
    f,
  ) async {
    await f.start(remaining: 6);
    await f.finish();
    expect(f.p.currentHp(), 10);
  });
  run('colpo dichiarato non letale, retry senza dati privati e ripresa', (
    f,
  ) async {
    f.attack['nonLethalAttack'] = true;
    await f.start();
    await f.timeout();
    expect(
      f.transport.pawnEvents
          .where((e) => e.$1 == 'pawn_intercept_request')
          .length,
      greaterThan(1),
    );
    for (final event in f.transport.pawnEvents.where(
      (e) => e.$1 == 'pawn_intercept_request',
    )) {
      expect(
        event.$2.keys,
        unorderedEquals([
          'requestId',
          'sheetTag',
          'amount',
          'campaignId',
          'senderRole',
          'senderTag',
          'combatFightContext',
        ]),
      );
      expect(
        event.$2['combatFightContext'].keys,
        unorderedEquals([
          'id',
          'encounterId',
          'sourceTag',
          'targetTag',
          'sourceFightInstance',
          'targetFightInstance',
        ]),
      );
    }
    f.restore();
    f.s.onlineCombatRequests.clear();
    await f.finish();
    expect(f.p.currentHp(), 0);
    expect(f.p.snapshot()['friendlyFireDowned'], true);
    expect(f.s.feriteMorte, 0);
  });
  run('Scostubanditi, conferma cambiando la scheda visibile', (f) async {
    f.attack['sourceMonsterBookId'] = 'scostubanditi';
    await f.start();
    f.switchSheet();
    await f.finish();
    expect(f.s.schedaCorrente, 1);
    expect(f.p.currentHp(), 27);
    expect(f.s.obserController.text, '901');
    final owner = f.s.schedePersonaggio[0] as Map;
    expect(readIntValue(owner['currentHp']), 1);
    expect(readIntValue(owner['obser']), 50);
  });
  for (final (face, dead) in [(60, true), (61, false)]) {
    run('Gran scostumato, d100 $face allo scadere dei 12 secondi', (f) async {
      f.attack['sourceMonsterBookId'] = 'granscostumato';
      f.p.recordedGranFace('volley', face);
      await f.start();
      await f.timeout();
      f.restore();
      f.s.onlineCombatRequests.clear();
      await f.finish();
      expect(f.p.currentHp(), dead ? 0 : 1);
      expect(f.s.feriteMorte, dead ? 3 : 0);
      expect(f.s.obserController.text, '200');
      expect(
        (f.p.snapshot()['planarRuntime']['granAccidentRolls'] as Map).length,
        1,
      );
    });
  }
  run('condizione in attesa, una cura sopraggiunta resta valida', (f) async {
    await f.start(remaining: 1, direct: true);
    f.s.currentHpController.text = '20';
    await f.finish();
    expect(f.p.currentHp(), 19);
  });
  run('condizione ripristinata, KO non letale senza perdita di scudi', (
    f,
  ) async {
    f.s.currentHpController.text = '1';
    f.s.scudoController.text = '9';
    await f.start(remaining: 1, direct: true);
    await f.timeout();
    f.restore();
    await f.finish();
    expect(f.p.currentHp(), 0);
    expect(f.p.snapshot()['friendlyFireDowned'], true);
    expect(f.s.scudoController.text, '9');
  });
  run(
    'la conferma non spende di nuovo lo scudo e un assorbimento completo non tira il d100',
    (f) async {
      f.attack['sourceMonsterBookId'] = 'granscostumato';
      f.s.scudoController.text = '9';
      await f.start(remaining: 0, shields: true);
      expect(f.s.scudoController.text, '0');
      await f.timeout();
      f.restore();
      f.s.scudoController.text = '11';
      await f.finish();
      expect(f.p.currentHp(), 16);
      expect(f.s.scudoController.text, '11');
      expect(f.s.feriteMorte, 0);
      expect(f.p.snapshot()['planarRuntime']['granAccidentRolls'], isNull);
    },
  );
  run(
    'due condizioni nello stesso turno non si sovrascrivono dopo un riavvio',
    (f) async {
      f.s.currentHpController.text = '2';
      f.p.addCondition('sanguinamento');
      await f.start(remaining: 1, direct: true);
      final first = f.result['requestId'];
      await f.timeout();
      f.restore();
      f.answer();
      f.answer();
      await _pumpUntil(
        f.tester,
        () => f.transport.pawnEvents.any(
          (e) => e.$1 == 'pawn_intercept_request' && e.$2['requestId'] != first,
        ),
        reason: 'La seconda condizione deve attendere la prima.',
      );
      expect(f.p.currentHp(), 1);
      expect(f.pending['requestId'], isNot(first));
      for (final event in f.transport.pawnEvents.where(
        (e) => e.$1 == 'pawn_intercept_request',
      )) {
        expect(
          event.$2.keys,
          unorderedEquals([
            'requestId',
            'sheetTag',
            'amount',
            'campaignId',
            'senderRole',
            'senderTag',
          ]),
        );
      }
      f.result['requestId'] = f.pending['requestId'];
      await f.finish();
      expect(f.p.currentHp(), 0);
      expect(f.p.snapshot()['friendlyFireDowned'], true);
    },
  );
  run('una vecchia richiesta senza metadati mantiene il colpo dichiarato', (
    f,
  ) async {
    f.attack['nonLethalAttack'] = true;
    await f.start();
    await f.timeout();
    f.pending.remove('damageIntent');
    f.pending.remove('_packet');
    await f.finish();
    expect(f.p.snapshot()['friendlyFireDowned'], true);
  });
  run(
    'la preferenza della vittima e i dati aggiunti alla risposta non cambiano la fonte',
    (f) async {
      f.p.setDamageIntent(true);
      f.p.setDamageIntent(true, manual: true);
      await f.start();
      await f.timeout();
      f.pending.remove('damageIntent');
      f.s.onlineCombatRequests.clear();
      f.result['damageIntent'] = {'nonLethalAttack': true};
      f.result['nonLethalAttack'] = true;
      await f.finish();
      expect(f.p.currentHp(), 0);
      expect(f.p.snapshot()['friendlyFireDowned'], isNot(true));
    },
  );
  run('allenamento conserva il KO senza incidente anche per il Gran', (
    f,
  ) async {
    f.s.realtimeVisibleInitiativeSnapshot['trainingMode'] = true;
    f.attack['sourceMonsterBookId'] = 'granscostumato';
    await f.start();
    await f.timeout();
    f.restore();
    await f.finish();
    expect(f.p.currentHp(), 0);
    expect(f.p.snapshot()['friendlyFireDowned'], true);
    expect(f.p.snapshot()['trainingDowned'], true);
    expect(f.p.snapshot()['planarRuntime']['granAccidentRolls'], isNull);
  });
  run('la prima risposta non colpisce la nuova campagna con la stessa scheda', (
    f,
  ) async {
    await f.start(remaining: 6);
    f.p.saveSheet();
    final data =
        jsonDecode(jsonEncode(f.p.campaignSnapshot())) as Map<String, dynamic>;
    f.s.realtimeService = null;
    f.p.loadCampaign({
      ...data,
      'id': 'next',
      'pawnPendingDamage': <String, dynamic>{},
    });
    f.join();
    f.answer();
    await f.tester.pump();
    await f.hit;
    expect(f.p.currentHp(), 16);
    expect(f.pending, isEmpty);
    f.s.realtimeService = null;
    f.p.loadCampaign(data);
    f.join();
    await f.finish();
    expect(f.p.currentHp(), 10);
  });
  run(
    'una condizione del Fight precedente non tocca la scheda nel nuovo Fight',
    (f) async {
      await f.start(remaining: 1, direct: true);
      f.s.realtimeVisibleInitiativeSnapshot = _fightSnapshot(f.s, 'new');
      await f.finish();
      expect(f.p.currentHp(), 16);
    },
  );
  run('livello della vittima congelato fino alla risposta del Gran', (f) async {
    f.attack['sourceMonsterBookId'] = 'granscostumato';
    f.s.livelloController.text = '8';
    f.p.recordedGranFace('volley', 31);
    await f.start();
    await f.timeout();
    f.restore();
    f.s.livelloController.text = '5';
    await f.finish();
    expect(f.p.currentHp(), 1);
    expect(f.s.feriteMorte, 0);
    expect(f.s.livelloController.text, '5');
  });
  run(
    'una risposta incompleta, incongruente o da un giocatore non libera la richiesta',
    (f) async {
      await f.start(remaining: 6);
      for (final invalid in [
        {...f.result, 'senderRole': 'player'},
        {...f.result, 'senderTag': 'OTHER'},
        {...f.result, 'requestId': 'old'},
        {...f.result, 'sheetTag': 'OTHER'},
        {...f.result, 'remaining': null},
        {...f.result, 'remaining': -1},
        {...f.result, 'amount': 2},
        {...f.result, 'remaining': 500},
      ]) {
        f.p.receiveRealtime('pawn_intercept_result', invalid);
        await f.tester.pump();
        expect(f.pending, isNotEmpty);
        expect(f.p.currentHp(), 16);
      }
      await f.finish();
      expect(f.p.currentHp(), 10);
    },
  );
  run(
    'Master custodisce la ricevuta dopo riavvio e non addebita il Pawn due volte',
    (f) async {
      void receive() {
        f.s.modalitaMaster = true;
        f.s.realtimeUsers = <Map<String, dynamic>>[
          {
            'campaignId': f.s.activeCampaignId,
            'role': 'player',
            'activeSheetTag': f.owner,
          },
        ];
        f.p.receiveRealtime('pawn_intercept_request', {
          'campaignId': f.s.activeCampaignId,
          'senderRole': 'player',
          'senderTag': f.owner,
          'sheetTag': f.owner,
          'requestId': 'master-pawn-1',
          'amount': 13,
        });
      }

      int responses() => f.transport.pawnEvents
          .where((e) => e.$1 == 'pawn_intercept_result')
          .length;
      final original = OculumPawnGuardian.fromJson(f.p.pawns.single.toJson());
      final remaining = original.intercept(13);
      receive();
      receive();
      await _pumpUntil(
        f.tester,
        () => responses() >= 1,
        reason: 'Master deve confermare il residuo.',
      );
      expect(f.p.pawns.single.hp, original.hp);
      expect(original.hp, lessThan(30));
      final data =
          jsonDecode(jsonEncode(f.p.campaignSnapshot()))
              as Map<String, dynamic>;
      f.s.realtimeService = null;
      f.p.loadCampaign(data);
      f.join();
      final count = responses();
      receive();
      await _pumpUntil(
        f.tester,
        () => responses() > count,
        reason: 'Master deve inoltrare di nuovo la ricevuta.',
      );
      expect(f.p.pawns.single.hp, original.hp);
      for (final event in f.transport.pawnEvents.where(
        (e) => e.$1 == 'pawn_intercept_result',
      )) {
        expect(event.$2['remaining'], remaining);
        expect(event.$2['requestId'], 'master-pawn-1');
      }
    },
  );
  run(
    'la disconnessione e il rientro prima del primo snapshot conservano la richiesta',
    (f) async {
      f.attack['encounterId'] = 'encounter_2';
      f.s.realtimeVisibleInitiativeSnapshot['encounterId'] = 'encounter_2';
      await f.start(remaining: 6);
      final id = f.pending['requestId'];
      f.s.realtimeService = null;
      f.s.realtimeVisibleInitiativeSnapshot = <String, dynamic>{};
      await f.tester.pump(const Duration(seconds: 3));
      expect(f.pending['requestId'], id);
      f.s.realtimeService = f.transport;
      f.answer();
      await f.tester.pump(const Duration(seconds: 3));
      expect(f.pending['requestId'], id);
      f.join();
      f.s.realtimeVisibleInitiativeSnapshot['encounterId'] = 'encounter_2';
      await f.tester.pump(const Duration(seconds: 3));
      final requests = f.transport.pawnEvents.where(
        (e) => e.$1 == 'pawn_intercept_request',
      );
      expect(requests, hasLength(2));
      expect(requests.last.$2['requestId'], id);
      await f.finish();
      expect(f.p.currentHp(), 10);
    },
  );
}
