import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_protection_wear_test.dart' show prepareProtectionFixture;

class _Room extends OculumRealtimeService {
  _Room()
    : super(
        roomId: 'reflections',
        playerName: 'Player',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = 'player';
  }
  Map<String, dynamic>? reply;
  @override
  bool get isConnected => true;
  @override
  Future<bool> sendCombatEvent(
    String event,
    Map<String, dynamic> payload,
  ) async {
    if (event == 'combat_defense') reply = Map.of(payload);
    return true;
  }

  @override
  Future<void> refreshPresence() async {}
}

Future<(dynamic, OculumPerformanceProbe, _Room)> _start(
  WidgetTester t, {
  bool training = false,
  String enemy = '',
  int level = 5,
}) async {
  final (s, p) = await mountFight(t);
  prepareProtectionFixture(s, p);
  // Random power draws can heal the actor. These cases isolate the blow.
  s.statoForzaPronto = false;
  s.statoForzaAttivo = '';
  s.schedePersonaggio[0]['partialAwakeningHalfHpTriggered'] = true;
  s.activeStructuredEffects.clear();
  s.activeConditions.clear();
  s.inventario.clear();
  s.titoli.clear();
  s.arti.clear();
  s.skills.clear();
  s.livelloController.text = '$level';
  s.currentHpController.text = '10';
  s.resilienzaController.text = '10';
  s.currentResilienzaController.text = '10';
  s.obserController.text = '200';
  p.invalidateDerivedCaches();
  final room = _Room();
  s.modalitaMaster = false;
  s.isMasterHost = false;
  s.realtimeService = room;
  s.realtimeVisibleInitiativeSnapshot = <String, dynamic>{
    'campaignId': s.activeCampaignId,
    'encounterId': 'encounter_1',
    'fightStarted': true,
    'trainingMode': training,
    'tokens': <Map<String, dynamic>>[
      {
        'id': p.ownerTag(),
        'sheetTag': p.ownerTag(),
        'side': 'party',
        'level': level,
      },
      {
        'id': 'ENEMY',
        'sheetTag': 'ENEMY',
        'side': 'enemy',
        if (enemy.isNotEmpty) 'monsterBookId': enemy,
      },
    ],
  };
  s.realtimeSelectedEncounterId = 'encounter_1';
  s.realtimeUsers = <Map<String, dynamic>>[
    {'sessionId': 'enemy-session', 'role': 'player', 'activeSheetTag': 'ENEMY'},
  ];
  return (s, p, room);
}

Map<String, dynamic> _hit(OculumPerformanceProbe p, {bool defending = false}) =>
    <String, dynamic>{
      'id': 'hit',
      'attackGroupId': 'group',
      'sourceTag': defending ? 'ENEMY' : p.ownerTag(),
      'targetTag': defending ? p.ownerTag() : 'ENEMY',
      'status': 'pending',
      'scope': p.permissionScope,
      'campaignId': p.permissionCampaignId,
      'encounterId': 'encounter_1',
      'attack': 18,
      'damage': 9000,
      'natural': 10,
      'choice': 'vc',
      'element': 'fisico',
      'difficulty': 'normale',
    };

Future<void> _receive(
  WidgetTester t,
  dynamic s,
  OculumPerformanceProbe p,
  String field, {
  bool? safe,
  bool attackerSafe = false,
  String attacker = '',
  int damage = 9000,
}) async {
  final request = _hit(p)
    ..addAll({
      'nonLethalAttack': attackerSafe,
      if (attacker.isNotEmpty) 'sourceMonsterBookId': attacker,
      'granAttackLevel': 18,
    });
  s.onlineCombatRequests['hit'] = request;
  final reply = <String, dynamic>{
    ...request,
    'senderTag': 'ENEMY',
    'senderRole': 'player',
    'sessionId': 'enemy-session',
    'status': 'resolved',
    'defense': 30,
    'targetLevel': 5,
    'defenseNatural': 12,
    'defenseChoice': 'cm',
    'retaliationNonLethal': ?safe,
    field: damage,
  };
  p.receiveCombat('combat_defense', {...reply, 'sessionId': 'unrelated'});
  expect(p.currentHp(), 10);
  p.receiveCombat('combat_defense', reply);
  await t.pump();
  expect(request['status'], 'resolved');
  p.receiveCombat('combat_defense', reply);
  await t.pump();
  expect(request['nonLethalAttack'], attackerSafe);
  expect(request['granAccidentD100'], isNull);
}

void main() {
  for (final (source, level, face, expected) in const [
    ('scostubanditi', 5, 0, 'safe'),
    ('granscostumato', 5, 60, 'dead'),
    ('granscostumato', 6, 51, 'safe'),
    ('granscostumato_empatico', 10, 10, 'dead'),
    ('granscostumato', 11, 0, 'safe'),
    ('scostubandito_veterano_errato', 4, 0, 'safe'),
    ('ordinary', 5, 0, 'declared'),
  ]) {
    testWidgets(
      'Defending client reports one authentic fall • $source +$level',
      (t) async {
        final (s, p, room) = await _start(t, enemy: source, level: level);
        final req = _hit(p, defending: true)
          ..addAll({
            'sourceMonsterBookId': source,
            'granAttackLevel': 5,
            'nonLethalAttack': expected == 'declared',
            'attack': 380,
            'level': 5,
          });
        if (face != 0) p.recordedGranFace('group', face);
        s.onlineCombatRequests['hit'] = req;
        await p.resolveCombatDefense(req, 'cm', 1, natural: 3);
        final reply = room.reply;
        expect(reply, isNotNull);
        expect(reply?['granAccidentD100'], face == 0 ? isNull : face);
        expect(
          reply?['granAccidentChance'],
          face == 0 ? isNull : 60 - 10 * (level - 5),
        );
        expect(reply?['banditCaptured'] == true, expected == 'safe');
        expect(reply?['friendlyFireDowned'] == true, expected == 'declared');
        expect(p.currentHp(), expected == 'safe' ? 1 : 0);
        expect(s.feriteMorte, expected == 'dead' ? 3 : 0);
        await closeFixture(t, p);
      },
    );
  }
  for (final (face, captured, level, chance, accepted) in const [
    (60, false, 5, 60, true),
    (61, true, 5, 60, true),
    (50, false, 6, 50, true),
    (51, true, 6, 50, true),
    (101, false, 5, 60, false),
    (40, true, 5, 60, false),
    (10, false, 8, 60, false),
    (10, false, 11, 10, false),
    (60, false, 4, 0, false),
  ]) {
    testWidgets(
      'Defence receipt d100 $face / $chance (target $level, captured $captured)',
      (t) async {
        final (s, p, _) = await _start(t);
        final req = _hit(p)
          ..addAll({
            'sourceMonsterBookId': 'granscostumato',
            'granAttackLevel': 5,
            'attack': 380,
          });
        s.realtimeVisibleInitiativeSnapshot['tokens'][1]['level'] = level;
        s.onlineCombatRequests['hit'] = req;
        final reply = <String, dynamic>{
          ...req,
          'senderTag': 'ENEMY',
          'senderRole': 'player',
          'sessionId': 'enemy-session',
          'status': 'resolved',
          'defense': 1,
          'targetLevel': level,
          'defenseNatural': 2,
          'defenseChoice': 'cm',
          'granAccidentD100': face,
          'granAccidentChance': chance,
          'banditCaptured': captured,
          'damageReceipt': <String, dynamic>{
            'hpLost': captured ? 9 : 10,
            'targetDownedByHit': !captured,
          },
        };
        p.receiveCombat('combat_defense', {...reply, 'sessionId': 'unrelated'});
        expect(req['granAccidentD100'], isNull);
        p.receiveCombat('combat_defense', reply);
        await t.pump();
        expect(req['status'], 'resolved');
        expect(req['granAccidentD100'], accepted ? face : isNull);
        p.receiveCombat('combat_defense', {...reply, 'granAccidentD100': 1});
        await t.pump();
        expect(req['granAccidentD100'], accepted ? face : isNull);
        expect(p.currentHp(), 10);
        await closeFixture(t, p);
      },
    );
  }
  for (final field in [
    'runicReflectedDamage',
    'brambleRetaliation',
    'provokerReflectedDamage',
  ]) {
    testWidgets('$field uses the defender choice, not the attacking bandit', (
      t,
    ) async {
      final (s, p, _) = await _start(t);
      await _receive(t, s, p, field, safe: true, attacker: 'scostubanditi');
      expect(p.currentHp(), 0);
      expect(p.snapshot()['friendlyFireDowned'], true);
      expect(s.obserController.text, '200');
      await closeFixture(t, p);
    });
  }
  testWidgets('A legacy reply does not reuse the original hit preference', (
    t,
  ) async {
    final (s, p, _) = await _start(t);
    p.setDamageIntent(true);
    await _receive(t, s, p, 'runicReflectedDamage', attackerSafe: true);
    expect(p.currentHp(), 0);
    expect(p.snapshot()['friendlyFireDowned'], isNot(true));
    await closeFixture(t, p);
  });
  for (final enemy in ['scostubanditi', 'granscostumato']) {
    testWidgets('$enemy as the defender uses its own family and level', (
      t,
    ) async {
      final (s, p, _) = await _start(t, enemy: enemy, level: 11);
      await _receive(t, s, p, 'runicReflectedDamage', safe: false);
      expect(p.currentHp(), 1);
      expect(s.feriteMorte, 0);
      expect(p.planarStateSnapshot()['granAccidentRolls'], isNull);
      await closeFixture(t, p);
    });
  }
  testWidgets('A Gran return uses its own die, independently from the attack', (
    t,
  ) async {
    final (s, p, _) = await _start(t, enemy: 'granscostumato');
    p.recordedGranFace('return:hit', 60);
    await _receive(t, s, p, 'runicReflectedDamage', safe: false);
    expect(p.currentHp(), 0);
    expect(s.feriteMorte, 3);
    expect(p.planarStateSnapshot()['granAccidentRolls'], hasLength(1));
    await closeFixture(t, p);
  });
  testWidgets('A replayed seed reply only subtracts Life once', (t) async {
    final (s, p, _) = await _start(t, enemy: 'bringi');
    await _receive(t, s, p, 'bringiRetaliation', safe: false, damage: 3);
    expect(p.currentHp(), 7);
    await closeFixture(t, p);
  });
  for (final training in [true, false]) {
    testWidgets('Bringi returns protected seed damage, training=$training', (
      t,
    ) async {
      final (s, p, _) = await _start(t, enemy: 'bringi', training: training);
      s.scudoController.text = '100';
      await _receive(t, s, p, 'bringiRetaliation', safe: !training, damage: 12);
      expect(p.currentHp(), 0);
      expect(s.scudoController.text, '100');
      expect(p.snapshot()['friendlyFireDowned'], true);
      expect(p.snapshot()['trainingDowned'] == true, training);
      await closeFixture(t, p);
    });
  }
  testWidgets(
    'The first Bringi reply sends its own choice without altering the attack',
    (t) async {
      final (s, p, room) = await _start(t);
      s.schedePersonaggio[0]['monsterBookSourceId'] = 'bringi';
      p.setDamageIntent(true);
      final req = _hit(p, defending: true)..['nonLethalAttack'] = false;
      s.onlineCombatRequests['hit'] = req;
      await p.resolveCombatDefense(req, 'cm', 30, natural: 12);
      expect(room.reply?['bringiRetaliation'], inInclusiveRange(1, 20));
      expect(room.reply?['nonLethalAttack'], false);
      expect(room.reply?['retaliationNonLethal'], true);
      expect(req['retaliationNonLethal'], true);
      await closeFixture(t, p);
    },
  );
}
