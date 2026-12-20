import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:oculum/services/oculum_realtime_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_escape_provoker_test.dart' as fixture;
import 'oculum_october27_resources_test.dart' show closeFixture;

typedef Json = Map<String, dynamic>;
const fight = 'round-1';
const unit = 'MOSTOCU:3690MO01';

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
  final attacks = <Json>[];
  @override
  bool get isConnected => connected;
  @override
  String get authenticatedUserId => 'master-fixture';
  @override
  Future<bool> sendCombatEvent(String event, Json payload) async {
    if (event == 'combat_attack') {
      attacks.add(jsonDecode(jsonEncode(payload)) as Json);
    }
    return false;
  }

  @override
  Future<void> sendInitiativeSnapshot({
    required Json snapshot,
    required String campaignId,
    required String campaignName,
    required bool closed,
  }) async {}
  @override
  Future<void> sendPartyLog(String message) async {}
}

String placeMonster(
  dynamic s,
  OculumPerformanceProbe p, {
  required int hp,
  String team = 'enemy',
}) {
  const tag = 'OTHEROCU:3690MO02';
  final ally = <String, dynamic>{
    ...s.schedePersonaggio.last as Json,
    'id': tag,
    'sheetTag': tag,
    'nome': 'Compagno',
    'currentHp': '$hp',
    'derivedMaxHp': 90,
    'skills': [],
  };
  s.schedePersonaggio.add(ally);
  p.ensureSheetTags();
  final id = s.schedePersonaggio.last['sheetTag'] as String;
  s.masterInitiativeTokens.add(<String, dynamic>{
    ...s.masterInitiativeTokens[1] as Json,
    'id': id,
    'sheetTag': id,
    'name': 'Compagno',
    'fightTeamId': team,
    'maxHp': 90,
    'currentHp': hp,
    'shield': 0,
    'status': 'ready',
  });
  p.recordCurrentEncounter();
  return id;
}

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

CharacterSkill move(
  String type,
  int value, {
  String target = '',
  String resource = 'vita',
  String recipient = 'se_stesso',
  String mode = 'immediato',
  String duration = '',
  int cost = 1,
  int cooldown = 0,
  bool equipped = true,
}) => CharacterSkill(
  id: 'synthetic-$type',
  nome: 'Tecnica $type',
  tipo: 'Attiva',
  costo: '$cost Volontà',
  cooldown: '3 turni',
  descrizione: 'Tecnica sintetica',
  equipaggiata: equipped,
  forme: [
    CharacterSkillForm(
      nome: 'I',
      livello: '0',
      tipo: 'Attiva',
      costo: '$cost Volontà',
      costoStrutturato: OculumSkillCost(
        resource: 'volonta',
        amountExpression: '$cost',
      ),
      cooldownStrutturato: OculumAbilityCooldown(
        amount: 3,
        remaining: cooldown,
      ),
      effettiStrutturati: [
        OculumStructuredEffect(
          id: 'test-$type',
          type: type,
          resource: resource,
          target: target,
          valueExpression: '$value',
          recipient: recipient,
          mode: mode,
          duration: duration,
        ),
      ],
    ),
  ],
);

Future<(dynamic, OculumPerformanceProbe)> mountedMonster(
  WidgetTester tester, {
  bool fast = false,
  bool normal = true,
  int hp = 90,
  int will = 8,
  List<CharacterSkill> skills = const [],
  bool enabled = true,
}) async {
  _art(tester);
  final (s, p) = await fixture.mountFight(tester);
  final m = p.snapshot()
    ..addAll({
      'id': unit,
      'sheetTag': unit,
      'tipoScheda': 'Mostro',
      'nome': 'Testa di pietra',
      'monsterBookSourceId': 'lupo_delle_nevi',
      'volonta': '8',
      'currentVolonta': '$will',
      'materia': '10',
      'currentMateria': '10',
      'resilienza': '15',
      'currentResilienza': '15',
      'currentHp': '$hp',
      'hpTemp': '0',
      'danni': '12',
      'oculum': '4',
      'currentOculum': '4',
      'skills': skills.map((item) => item.toJson()).toList(),
      'planarRuntime': <String, dynamic>{},
    });
  s.schedePersonaggio.add(m);
  p.ensureSheetTags();
  final tag = s.schedePersonaggio.last['sheetTag'];
  final g = s.masterInitiativeGroups.first as Json;
  g.addAll({
    'fightStarted': true,
    'fightInstanceId': fight,
    'passRevision': 9,
    'combatEnded': false,
    if (!enabled) 'autoMonsterReactions': false,
  });
  s.masterInitiativeTokens.removeLast();
  final actor = s.masterInitiativeTokens.last as Json;
  actor.addAll({
    'id': tag,
    'sheetTag': tag,
    'name': 'Testa di pietra',
    'type': 'Mostro',
    'monsterBookId': 'lupo_delle_nevi',
    'fightInstanceId': fight,
    'fightTeamId': 'enemy',
    'reactionPoolInitialized': true,
    'reactionMax': 1,
    'reactionUsedRound': 1,
    'reactionPoolRound': 1,
    'reactionUsed': normal ? 0 : 1,
    'initialFastReactionExpired': true,
    'extraFastReactionCurrent': fast ? 1 : 0,
    'reactionFastUsed': 0,
    'fastReactionPersonalTurnRound': 1,
    'actionTurnRound': 1,
    'actionUsed': true,
  });
  s.masterInitiativeTokens.first.addAll({
    'fightInstanceId': fight,
    'fightTeamId': 'ally',
    'actionUsed': true,
    'actionTurnRound': 2,
  });
  s.masterInitiativeActiveIndex = 0;
  s.masterInitiativeRound = 2;
  p.recordCurrentEncounter();
  return (s, p);
}

void main() {
  testWidgets('A forgotten reaction delivers a VC attack before renewal', (
    tester,
  ) async {
    final (s, p) = await mountedMonster(tester);
    try {
      final owner = p.ownerTag(), hp = p.currentHp();
      p.turn();
      final actor = s.masterInitiativeTokens[1] as Json;
      expect(s.masterInitiativeActiveIndex, 1);
      expect(actor['actionUsed'], isNot(true));
      expect(actor['monsterReactionTurn'], '$fight:2');
      expect(s.onlineCombatRequests.values, hasLength(1));
      expect(s.onlineCombatRequests.values.single['targetTag'], owner);
      expect(
        s.onlineCombatRequests.values.single['sourceTag'],
        actor['sheetTag'],
      );
      expect(s.onlineCombatRequests.values.single['status'], 'pending');
      expect(
        s.onlineCombatRequests.values.single['activityResource'],
        'reazione',
      );
      expect(p.ownerTag(), owner);
      expect(p.currentHp(), hp);
    } finally {
      await closeFixture(tester, p);
    }
  });
  testWidgets('Healing pays only the monster, then a different fast move', (
    tester,
  ) async {
    final (s, p) = await mountedMonster(
      tester,
      fast: true,
      hp: 3,
      skills: [move('cura', 6), move('scudo', 5)],
    );
    try {
      final owner = p.ownerTag(), hp = p.currentHp();
      p.turn();
      final actor = s.masterInitiativeTokens[1] as Json;
      final sheet = s.schedePersonaggio.last as Json;
      expect(sheet['currentHp'], '9');
      expect(sheet['currentVolonta'], '6');
      expect(sheet['scudo'], '5');
      expect(p.ownerTag(), owner);
      expect(p.currentHp(), hp);
      expect(s.masterInitiativeActiveIndex, 1);
      expect(actor['actionUsed'], isNot(true));
    } finally {
      await closeFixture(tester, p);
    }
  });
  testWidgets('A debuff carries exactly one frozen effect to the defender', (
    tester,
  ) async {
    final (s, p) = await mountedMonster(
      tester,
      skills: [
        move(
          'modifica_statistica',
          -3,
          target: 'volonta',
          duration: '2',
          recipient: 'nemico',
          mode: 'temporaneo',
        ),
      ],
    );
    try {
      p.turn();
      final attack = s.onlineCombatRequests.values.single as Json;
      expect(attack['damage'], 0);
      expect(attack['activityResource'], 'reazione');
      expect(attack['effects'], hasLength(1));
      expect(attack['effects'].single['valueExpression'], '-3');
      expect(s.schedePersonaggio.last['currentVolonta'], '7');
    } finally {
      await closeFixture(tester, p);
    }
  });
  testWidgets(
    'An automatic guard survives renewal and expires once, without stacking',
    (tester) async {
      final (s, p) = await mountedMonster(tester, hp: 3);
      try {
        p.turn();
        final actor = s.masterInitiativeTokens[1] as Json;
        expect(actor['eivaPassGuard'], '$fight:2:10');
        expect(actor['pendingReactionRollBonus'], 0);
        expect(actor['actionUsed'], isFalse);
        s.masterInitiativeGroups.first['autoMonsterReactions'] = false;
        p.turn();
        expect(s.masterInitiativeTokens[1]['eivaPassGuard'], '$fight:2:10');
        p.turn();
        expect(s.masterInitiativeTokens[1]['eivaPassGuard'], isNull);
        expect(s.masterInitiativeTokens[1]['pendingReactionRollBonus'], 3);
        expect(s.onlineCombatRequests, isEmpty);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
  testWidgets('No resource can be bought twice. Second move is reassessed', (
    tester,
  ) async {
    final (s, p) = await mountedMonster(
      tester,
      hp: 3,
      will: 1,
      fast: true,
      skills: [move('cura', 6), move('scudo', 5)],
    );
    try {
      p.turn();
      final actor = s.masterInitiativeTokens[1] as Json;
      expect(actor['eivaPassGuard'], isNotNull);
      expect(actor['lastTurnResource'], 'reazione_veloce');
      expect(actor['pendingReactionRollBonus'], 0);
      expect(s.schedePersonaggio.last['currentVolonta'], '0');
      expect(s.schedePersonaggio.last['currentHp'], '9');
      expect(s.schedePersonaggio.last['scudo'], '0');
    } finally {
      await closeFixture(tester, p);
    }
  });
  testWidgets('First fast reaction cannot borrow a locked normal reaction', (
    tester,
  ) async {
    final (s, p) = await mountedMonster(
      tester,
      skills: [move('scudo', 5, cooldown: 1)],
    );
    try {
      s.masterInitiativeRound = 1;
      s.masterInitiativeTokens[1].addAll({
        'reactionPoolRound': 0,
        'reactionUsedRound': 0,
        'initialFastReactionExpired': false,
        'reactionNormalFirstRoundLocked': true,
        'fastReactionPersonalTurnRound': 0,
        'actionTurnRound': 0,
        'reactionFastMax': 1,
      });
      p.turn();
      final actor = s.masterInitiativeTokens[1] as Json;
      expect(actor['actionUsed'], isFalse);
      expect(actor['pendingReactionRollBonus'], 0);
      expect(actor['pendingFastReactionRollBonus'], 0);
      expect(actor['pendingFastReactionConsequenceBonus'] ?? 0, 0);
      expect(actor['initialFastReactionExpired'], isTrue);
      expect(actor['lastTurnResource'], 'reazione_veloce');
      expect(
        s.onlineCombatRequests.values.single['activityResource'],
        'reazione_veloce',
      );
      expect(s.schedePersonaggio.last['scudo'], '0');
    } finally {
      await closeFixture(tester, p);
    }
  });
  testWidgets(
    'Oblivion consumes the reaction but does not pay, activate or attack',
    (tester) async {
      final (s, p) = await mountedMonster(
        tester,
        hp: 3,
        skills: [move('cura', 6)],
      );
      try {
        s.schedePersonaggio.last['planarRuntime']['oblivionForgetPending'] = 1;
        p.turn();
        expect(s.schedePersonaggio.last['currentVolonta'], '8');
        expect(s.schedePersonaggio.last['currentHp'], '3');
        expect(
          s.schedePersonaggio.last['planarRuntime']['oblivionForgetPending'],
          0,
        );
        expect(s.masterInitiativeTokens[1]['pendingReactionRollBonus'], 0);
        expect(s.onlineCombatRequests, isEmpty);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
  testWidgets('Support heals a wounded local monster, never its allied PG', (
    tester,
  ) async {
    final (s, p) = await mountedMonster(
      tester,
      skills: [move('cura', 6, recipient: 'alleato')],
    );
    try {
      final owner = p.ownerTag(), hp = p.currentHp();
      final ally = placeMonster(s, p, hp: 3);
      s.masterInitiativeTokens.first['fightTeamId'] = 'enemy';
      p.recordCurrentEncounter();
      p.turn();
      expect(s.schedePersonaggio.last['currentHp'], '9');
      expect(s.schedePersonaggio[1]['currentHp'], '90');
      expect(s.schedePersonaggio[1]['currentVolonta'], '7');
      expect(s.masterInitiativeTokens[2]['currentHp'], 9);
      expect(s.masterInitiativeTokens[2]['sheetTag'], ally);
      expect(p.ownerTag(), owner);
      expect(p.currentHp(), hp);
      expect(s.onlineCombatRequests, isEmpty);
    } finally {
      await closeFixture(tester, p);
    }
  });
  testWidgets(
    'A wounded rival is preferred to an earlier healthy one; no action lost',
    (tester) async {
      final (s, p) = await mountedMonster(tester, hp: 3);
      try {
        final ally = placeMonster(s, p, hp: 3, team: 'ally');
        p.turn();
        expect(s.onlineCombatRequests.values.single['targetTag'], ally);
        expect(s.masterInitiativeTokens[1]['actionUsed'], isFalse);
        expect(s.masterInitiativeTokens[1]['eivaPassGuard'], isNull);
        expect(s.masterInitiativeTokens[2]['monsterReactionTurn'], isNull);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
  testWidgets('Unused regular and fast guard once then make a single attack', (
    tester,
  ) async {
    final (s, p) = await mountedMonster(tester, fast: true);
    try {
      p.turn();
      final actor = s.masterInitiativeTokens[1] as Json;
      expect(actor['eivaPassGuard'], '$fight:2:10');
      expect(actor['lastTurnResource'], 'reazione_veloce');
      expect(
        s.onlineCombatRequests.values.single['activityResource'],
        'reazione_veloce',
      );
      expect(
        s.onlineCombatRequests.values.single['turnResourceSpends'],
        isEmpty,
      );
      expect(actor['pendingReactionRollBonus'], 0);
      expect(actor['pendingFastReactionRollBonus'], 0);
      expect(actor['actionUsed'], isFalse);
      p.turn();
      p.turn();
      expect(s.onlineCombatRequests, hasLength(1));
      expect(s.masterInitiativeTokens[1]['monsterReactionTurn'], '$fight:2');
    } finally {
      await closeFixture(tester, p);
    }
  });
  testWidgets(
    'Normal-only, action-only and unavailable skills never use a fast reaction',
    (tester) async {
      final (s, p) = await mountedMonster(
        tester,
        normal: false,
        fast: true,
        hp: 3,
        skills: [
          move('cura', 6)..forme.first.tipo = 'Reazione normale',
          move('cura', 6)..forme.first.tipo = 'Solo Azione',
          move('cura', 6, cost: 12),
          move('cura', 6, equipped: false),
          move('cura', 6, cooldown: 1),
          move('scudo', 5)..forme.first.azioneGratuita = true,
          move('modifica_statistica', 7, target: 'non_valido', duration: '2'),
        ],
      );
      try {
        p.turn();
        expect(s.schedePersonaggio.last['currentHp'], '3');
        expect(s.schedePersonaggio.last['currentVolonta'], '8');
        expect(s.schedePersonaggio.last['scudo'], '0');
        expect(s.masterInitiativeTokens[1]['eivaPassGuard'], isNotNull);
        expect(s.masterInitiativeTokens[1]['actionUsed'], isFalse);
        expect(s.onlineCombatRequests, isEmpty);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
  testWidgets(
    'Offensive form pays once and adds real damage. Retry never re-rolls',
    (tester) async {
      final (s, p) = await mountedMonster(
        tester,
        skills: [move('danno', 13, mode: 'prossima_azione')],
      );
      try {
        s.masterInitiativeTokens[1]['nameRevealed'] = true;
        final first = _Host();
        s.realtimeService = first;
        s.masterInitiativePublished = true;
        s.masterInitiativeGroups.first['published'] = true;
        p.recordCurrentEncounter();
        p.turn();
        await tester.pump();
        expect(first.attacks, hasLength(1));
        final packet = first.attacks.single;
        final actor = s.masterInitiativeTokens[1] as Json;
        expect(packet['abilityName'], contains('Tecnica danno'));
        expect(packet['baseAttack'], isFalse);
        expect(packet['damage'], greaterThanOrEqualTo(13));
        expect(packet['senderTag'], actor['sheetTag']);
        expect(packet['senderRole'], 'master');
        expect(packet['activityResource'], 'reazione');
        expect(packet['turnResourceSpends'], isEmpty);
        expect(packet.containsKey('received'), isFalse);
        expect(packet.containsKey('reason'), isFalse);
        expect(packet.containsKey('skills'), isFalse);
        expect(s.schedePersonaggio.last['currentVolonta'], '7');
        expect(
          s.schedePersonaggio.last['activeStructuredEffects'] ?? [],
          isEmpty,
        );
        final room = _Host();
        s.realtimeService = room;
        await p.retryCombat();
        expect(room.attacks.single, packet);
        final request = s.onlineCombatRequests.values.single as Json;
        request['attackAcknowledged'] = true;
        await p.retryCombat();
        request['attackAcknowledged'] = false;
        room.authenticatedRole = 'player';
        await p.retryCombat();
        room.authenticatedRole = 'master';
        s.masterInitiativeTokens[1]['fightInstanceId'] = 'reopened';
        await p.retryCombat();
        s.masterInitiativeTokens[1]['fightInstanceId'] = fight;
        s.masterInitiativeTokens.first['hidden'] = true;
        await p.retryCombat();
        expect(room.attacks, hasLength(1));
        expect(s.schedePersonaggio.last['currentVolonta'], '7');
        expect(actor['actionUsed'], isFalse);
      } finally {
        s.realtimeService = null;
        await closeFixture(tester, p);
      }
    },
  );
  for (final missing in [
    'disabled',
    'spent',
    'hero',
    'unknown',
    'hidden',
    'first',
    'guest',
    'disconnected',
    'neutral',
    'duplicate',
    'lent',
    'closed',
    'pending',
  ]) {
    testWidgets(
      'Automatic response declines $missing and does not block the turn',
      (tester) async {
        final (s, p) = await mountedMonster(tester);
        try {
          final actor = s.masterInitiativeTokens[1] as Json;
          final g = s.masterInitiativeGroups.first as Json;
          final room = _Host();
          switch (missing) {
            case 'disabled':
              g['autoMonsterReactions'] = false;
            case 'spent':
              actor['reactionUsed'] = 1;
            case 'hero':
              s.schedePersonaggio.last['tipoScheda'] = 'Personaggio';
            case 'unknown':
              s.schedePersonaggio.removeLast();
            case 'hidden':
              actor['hidden'] = true;
            case 'first':
              s.masterInitiativeRound = 0;
            case 'guest':
              s.modalitaMaster = false;
              s.realtimeService = room..authenticatedRole = 'player';
            case 'disconnected':
              s.realtimeService = room..connected = false;
            case 'neutral':
              s.masterInitiativeTokens.first['fightTeamId'] = 'neutral';
            case 'duplicate':
              actor['monsterReactionTurn'] = '$fight:2';
            case 'lent':
              s.realtimeUsers.add(<String, dynamic>{
                'role': 'player',
                'activeSheetTag': '${actor['sheetTag']}'.toLowerCase(),
              });
            case 'closed':
              g['combatEnded'] = true;
            case 'pending':
              s.onlineCombatRequests['previous'] = <String, dynamic>{
                'id': 'previous',
                'attack': 10,
                'scope': p.permissionScope,
                'encounterId': g['id'],
                'status': 'pending',
                'sourceTag': p.ownerTag(),
                'targetTag': actor['sheetTag'],
              };
          }
          p.recordCurrentEncounter();
          p.turn();
          expect(s.masterInitiativeActiveIndex, 1);
          expect(s.masterInitiativeTokens[1]['eivaPassGuard'], isNull);
          expect(s.masterInitiativeTokens[1]['lastTurnResource'], isNull);
          expect(s.onlineCombatRequests.length, missing == 'pending' ? 1 : 0);
          expect(room.attacks, isEmpty);
        } finally {
          s.realtimeService = null;
          await closeFixture(tester, p);
        }
      },
    );
  }

  testWidgets(
    'A guest receives only one anonymous defence after a repeated Master packet',
    (tester) async {
      final (s, p) = await mountedMonster(tester);
      try {
        final room = _Host();
        s.realtimeService = room;
        s.masterInitiativePublished = true;
        p.recordCurrentEncounter();
        p.turn();
        await tester.pump();
        final packet = room.attacks.single;
        expect(packet['sourceName'], '???');
        expect(packet.containsKey('sourceMonsterBookId'), isFalse);
        expect(jsonEncode(packet), isNot(contains('Testa di pietra')));
        final group = p.publicEncounter(s.masterInitiativeGroups.first);
        final source = packet['sourceTag'];
        s.realtimeVisibleInitiativeSnapshot = <String, dynamic>{
          ...group,
          'campaignId': packet['campaignId'],
          'encounterId': packet['encounterId'],
        };
        s.realtimeSelectedEncounterId = packet['encounterId'];
        s.schedePersonaggio.removeLast();
        s.modalitaMaster = false;
        s.realtimeService = _Host()..authenticatedRole = 'player';
        s.realtimeUsers.add(<String, dynamic>{
          'role': 'master',
          'localSheetTags': [source],
          'sessionId': 'owner',
          'campaignId': packet['campaignId'],
        });
        s.onlineCombatRequests.clear();
        final guestHp = p.currentHp();
        for (var i = 0; i < 2; i++) {
          p.receiveCombat(
            'combat_attack',
            oculumVerifiedPacketIdentity({
              ...packet,
              'sessionId': 'owner',
              'senderTag': '$source'.toUpperCase(),
            }),
          );
        }
        expect(s.onlineCombatRequests, hasLength(1));
        expect(s.onlineCombatRequests.values.single['status'], 'pending');
        expect(s.onlineCombatRequests.values.single['targetTag'], p.ownerTag());
        expect(s.onlineCombatRequests.values.single['received'], isTrue);
        expect(p.currentHp(), guestHp);
      } finally {
        s.realtimeService = null;
        await closeFixture(tester, p);
      }
    },
  );
  testWidgets(
    'Two monsters act in initiative order, only after the previous opposition has closed',
    (tester) async {
      final (s, p) = await mountedMonster(tester);
      try {
        final second = placeMonster(s, p, hp: 90);
        p.turn();
        final first = s.onlineCombatRequests.values.single as Json;
        expect(first['sourceTag'], s.masterInitiativeTokens[1]['sheetTag']);
        expect(s.masterInitiativeTokens[2]['monsterReactionTurn'], isNull);
        first['status'] = 'resolved';
        p.turn();
        expect(s.masterInitiativeActiveIndex, 2);
        expect(s.onlineCombatRequests, hasLength(2));
        expect(s.onlineCombatRequests.values.last['sourceTag'], second);
        expect(s.masterInitiativeTokens[2]['actionUsed'], isFalse);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
  testWidgets(
    'Mode and reasons remain private and visible to the Master on a phone',
    (tester) async {
      final (s, p) = await mountedMonster(tester, hp: 3);
      try {
        s.updateOculumHomeUi(() {
          s.paginaCorrente = 0;
          s.activeGameMod = '';
          s.temiOldSchool = false;
          s.nuovoDesignOculum = 'cattedrale';
          s.referenceSheetSection = 'general';
          s.datiCaricati = true;
        });
        await tester.pump();
        final launch = find.byKey(const ValueKey('eiva_open_encounter_1'));
        await tester.ensureVisible(launch.first);
        await tester.tap(launch.first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        s.datiCaricati = false;
        tester.view.physicalSize = const Size(390, 844);
        await tester.pump();
        final toggle = find.byKey(const ValueKey('eiva_monster_reactions'));
        expect(toggle, findsOneWidget);
        expect(find.text('Mostri · Auto'), findsOneWidget);
        await tester.tap(toggle);
        await tester.pump();
        expect(find.text('Mostri · Manuale'), findsOneWidget);
        await tester.tap(toggle);
        await tester.pump();
        p.turn();
        await tester.pump();
        final why = find.byKey(const ValueKey('eiva_monster_reason'));
        expect(why, findsOneWidget);
        expect(tester.widget<Text>(why).data, contains('+25% CM'));
        final visible = jsonEncode(
          p.publicEncounter(s.masterInitiativeGroups.first),
        );
        expect(visible, isNot(contains('+25% CM')));
        expect(visible, isNot(contains('monsterReactionTurn')));
        expect(visible, isNot(contains('autoMonsterReactions')));
        expect(tester.takeException(), isNull);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
}
