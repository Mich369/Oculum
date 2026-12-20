import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_escape_provoker_test.dart' as fixture;
import 'oculum_october27_resources_test.dart' show closeFixture;

OculumStructuredEffect _clone({String turns = '2'}) => OculumStructuredEffect(
  type: 'evocazione',
  target: 'clone_personale',
  duration: turns,
);
const _stats = ['resilienza', 'volonta', 'materia', 'oculum'];
List<int> _values(Map sheet) => [
  for (final key in _stats) readIntValue(sheet[key]),
];
void _owner(dynamic state, OculumPerformanceProbe p, {bool small = false}) {
  final stats = small ? [1, 1, 1, 1] : [9, 11, 7, 5];
  final owner = p.snapshot()
    ..addAll({
      'nome': 'Luce',
      'grado': '0',
      'livello': small ? '0' : '5',
      'manualHpMaximumAdjustment': small ? 0 : 7,
      'currentHp': '5',
      'hpTemp': '8',
      'scudo': '9',
      'scudoOculum': '7',
      'temporaryOculum': 0,
      'temporaryOculumRollsRemaining': 0,
      'maxOculum': stats.last,
      'normalCurrentOculum': stats.last,
      for (final (i, key) in _stats.indexed) ...{
        key: '${stats[i]}',
        'current${key[0].toUpperCase()}${key.substring(1)}': '${stats[i]}',
      },
    });
  state.schedePersonaggio[0] = owner;
  p.load(owner);
  p.invalidateDerivedCaches();
}

void main() {
  testWidgets(
    'Un solo clone del proprietario, arrotondamento e scadenza dello scontro',
    (tester) async {
      final (state, p) = await fixture.mountFight(tester);
      _owner(state, p);
      final owner = p.ownerTag();
      expect(
        [for (final key in _stats) p.coreBonusAudit(key)['total']],
        [9, 11, 7, 5],
      );
      expect(p.maximumHp(), 97);
      p.applyRewardEffects([_clone()], {'sourceTag': 'OTHER'});
      expect(state.schedePersonaggio, hasLength(1));
      state.masterInitiativeTokens.first['fightTeamId'] = 'team:3';
      state.combatSupportTargeting = true;
      final result = p.applyEffects([_clone()], source: 'Specchio');
      state.combatSupportTargeting = false;
      await tester.pump();
      expect(result.single, contains('9 Vita'));
      expect(state.schedePersonaggio, hasLength(2));
      final clone = state.schedePersonaggio[1] as Map<String, dynamic>;
      expect(_values(clone), [4, 5, 3, 2]);
      for (final key in _stats) {
        expect(
          clone['current${key[0].toUpperCase()}${key.substring(1)}'],
          clone[key],
        );
      }
      expect(oculumSheetHpMaximum(clone), 9);
      expect(clone['currentHp'], '9');
      expect(clone['shadowCloneOwnerTag'], owner);
      expect(clone['sheetTag'], isNot(owner));
      expect(clone['shadowCloneSource'], 'Specchio');
      expect(clone['countsForPartyStats'], false);
      expect(clone['hpTemp'], '0');
      expect(clone['scudo'], '0');
      expect(clone['scudoOculum'], '0');
      final tokens = (state.masterInitiativeTokens as List).cast<Map>();
      final token = tokens.singleWhere(
        (t) => t['sheetTag'] == clone['sheetTag'],
      );
      expect(token['shadowCloneOwnerTag'], owner);
      expect(token['fightTeamId'], 'team:3');
      expect(token['shadowCloneTurnsRemaining'], 2);
      final pos = tokens.indexWhere((t) => t['sheetTag'] == owner);
      p.completeParticipantTurn(pos);
      expect(clone['shadowCloneTurnsRemaining'], 1);
      expect(token['shadowCloneTurnsRemaining'], 1);
      p.completeParticipantTurn(pos);
      expect(token['status'], 'expired');
      expect(token['currentHp'], 0);
      expect(clone['shadowCloneExpired'], true);
      expect(clone['currentHp'], '0');
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'Con valori minimi la Vita è 1, gli attributi possono scendere a 0',
    (tester) async {
      final (state, p) = await fixture.mountFight(tester);
      _owner(state, p, small: true);
      expect(p.maximumHp(), 6);
      p.applyEffects([_clone()]);
      await tester.pump();
      final clone = state.schedePersonaggio.last as Map<String, dynamic>;
      expect(_values(clone), [0, 0, 0, 0]);
      expect(oculumSheetHpMaximum(clone), 1);
      final reloaded =
          jsonDecode(jsonEncode(p.campaignSnapshot())) as Map<String, dynamic>;
      p.loadCampaign({...reloaded, 'schedaCorrente': 1});
      expect(_values(p.snapshot()), [0, 0, 0, 0]);
      expect(p.maximumHp(), 1);
      expect(p.currentHp(), 1);
      await closeFixture(tester, p);
    },
  );

  testWidgets('Un costo effettivo, nessuna spesa con durata mancante', (
    tester,
  ) async {
    final (state, p) = await fixture.mountFight(tester);
    _owner(state, p);
    final owner = p.ownerTag();
    CharacterSkillForm skill(OculumStructuredEffect effect) =>
        CharacterSkillForm(
          nome: 'Doppio',
          costoStrutturato: OculumSkillCost(
            resource: 'materia',
            amountExpression: '2',
          ),
          effettiStrutturati: [effect],
        );
    for (final invalid in [
      _clone(turns: '0'),
      _clone(turns: '-1'),
      _clone(turns: ''),
      _clone()..recipient = 'alleato',
      _clone()..durationUnit = 'tiri',
    ]) {
      expect(await p.useConfiguredForTest(skill(invalid)), isFalse);
    }
    expect(p.resourceCurrent('materia'), 7);
    expect(state.schedePersonaggio, hasLength(1));
    final pending = p.useConfiguredForTest(skill(_clone()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final yes = find.text('Conferma');
    if (yes.evaluate().isNotEmpty) {
      await tester.tap(yes.last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(await pending, true);
    await tester.pump();
    expect(p.ownerTag(), owner);
    expect(p.resourceCurrent('materia'), 5);
    expect(state.schedePersonaggio, hasLength(2));
    expect(_values(state.schedePersonaggio.last), [4, 5, 2, 2]);
    await closeFixture(tester, p);
  });
  testWidgets('Eccezioni originali di Senka, Ombra viva e Clone d’ombra', (
    tester,
  ) async {
    final (state, p) = await fixture.mountFight(tester);
    _owner(state, p);
    final owner = p.ownerTag();
    p.applyEffects([
      OculumStructuredEffect(
        type: 'evocazione',
        target: 'clone_ombra',
        valueExpression: '10',
        duration: 'oculum',
      ),
    ], source: 'Doppio');
    final shadow = state.schedePersonaggio.last as Map<String, dynamic>;
    expect(shadow['shadowCloneOwnerTag'], owner);
    expect(oculumSheetHpMaximum(shadow), 10);
    expect(_values(shadow), [1, 11, 7, 5]);
    expect(shadow['shadowCloneTurnsRemaining'], 5);
    final scroll = oculumShadowLivingScrollItem(3).craftData['scroll'] as Map;
    p.applyEffects(
      oculumScrollCombatEffects(Map<String, dynamic>.from(scroll)),
    );
    final living = state.schedePersonaggio.last as Map<String, dynamic>;
    expect(oculumSheetHpMaximum(living), 25);
    expect(_values(living), [1, 11, 7, 5]);
    expect(living['shadowCloneTurnsRemaining'], 9);
    final i = p.senkaClone(17);
    expect(i, greaterThan(0));
    final senka = state.schedePersonaggio[i] as Map<String, dynamic>;
    expect(oculumSheetHpMaximum(senka), 17);
    expect(_values(senka), [9, 11, 7, 5]);
    expect(senka['summonerTag'], owner);
    expect(senka['summonKind'], 'senka_shadow');
    await tester.pump();
    state.schedaCorrente = i;
    p.load(senka);
    final count = state.schedePersonaggio.length;
    expect(p.applyEffects([_clone()]).single, contains('non può'));
    expect(state.schedePersonaggio, hasLength(count));
    await closeFixture(tester, p);
  });
  testWidgets('Un clone aperto non recupera Vita dopo la scadenza', (
    tester,
  ) async {
    final (state, p) = await fixture.mountFight(tester);
    _owner(state, p);
    final owner = p.ownerTag();
    p.applyEffects([_clone(turns: '1')]);
    await tester.pump();
    state.schedaCorrente = 1;
    p.load(state.schedePersonaggio.last);
    final pos = (state.masterInitiativeTokens as List).indexWhere(
      (t) => t['sheetTag'] == owner,
    );
    p.completeParticipantTurn(pos);
    expect(p.currentHp(), 0);
    expect(
      (p.campaignSnapshot()['schedePersonaggio'] as List).last['currentHp'],
      '0',
    );
    await closeFixture(tester, p);
  });
  testWidgets(
    'Editor · durata positiva, nessuna Vita modificabile e salvataggio',
    (tester) async {
      final (state, p) = await fixture.mountFight(tester);
      _owner(state, p);
      final edit = p.editEffect(
        _clone(turns: '0')
          ..criticalOnly = true
          ..requiresHpDamage = true
          ..minimumTargets = 2
          ..diceExpression = '2d6',
      );
      await tester.pumpAndSettle();
      expect(find.text('Vita del clone'), findsNothing);
      final save = find.text('Salva effetto');
      await tester.tap(save);
      await tester.pump();
      expect(
        find.text('Inserisci un numero positivo di turni.'),
        findsOneWidget,
      );
      final duration = find.widgetWithText(
        TextField,
        'Durata del clone in turni',
      );
      await tester.ensureVisible(duration);
      await tester.enterText(duration, '3');
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      final selected = await edit;
      expect(selected, isNotNull);
      final json = OculumStructuredEffect.fromJson(selected!.toJson());
      expect(json.target, 'clone_personale');
      expect(json.recipient, 'se_stesso');
      expect(json.criticalOnly || json.requiresHpDamage, false);
      expect(json.diceExpression, isEmpty);
      expect(json.minimumTargets, 0);
      expect(json.duration, '3');
      expect(json.durationUnit, 'turni');
      expect(oculumStructuredEffectDescription(json), contains('10%'));
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'La scheda ospite segue solo il suo Fight, senza riaprire un clone scaduto',
    (tester) async {
      final (state, p) = await fixture.mountFight(tester);
      _owner(state, p);
      final owner = p.ownerTag();
      state.masterInitiativeTokens.first['fightInstanceId'] = 'fight-Luce';
      p.recordCurrentEncounter();
      p.applyEffects([_clone()]);
      await tester.pump();
      final clone = state.schedePersonaggio.last as Map<String, dynamic>;
      final cloneTag = clone['sheetTag'];
      final pos = (state.masterInitiativeTokens as List).indexWhere(
        (t) => t['sheetTag'] == owner,
      );
      Map<String, dynamic> snapshot() {
        p.recordCurrentEncounter();
        return jsonDecode(
              jsonEncode(p.publicEncounter(state.masterInitiativeGroups.first)),
            )
            as Map<String, dynamic>;
      }

      final original = snapshot();
      final originalClone = Map<String, dynamic>.from(clone);
      p.completeParticipantTurn(pos);
      final midway = snapshot();
      p.completeParticipantTurn(pos);
      final expired = snapshot();
      Map token(Map fight) => (fight['tokens'] as List).cast<Map>().singleWhere(
        (t) => t['id'] == cloneTag,
      );
      expect(token(expired)['status'], 'expired');
      expect(token(expired)['fightInstanceId'], 'fight-Luce');
      expect(token(expired)['shadowCloneTurnsRemaining'], 0);
      state.modalitaMaster = false;
      state.schedePersonaggio[1] = originalClone;
      state.schedaCorrente = 1;
      p.load(originalClone);
      final campaign = p.permissionCampaignId;
      state.realtimeUsers = <Map<String, dynamic>>[
        {'sessionId': 'host', 'role': 'master', 'campaignId': campaign},
      ];
      void sync(int revision, Map fight, {String sender = 'host'}) =>
          p.receiveInitiative({
            'sessionId': sender,
            'senderRole': 'master',
            'revision': revision,
            'campaignId': campaign,
            'snapshot': {
              'encounters': [fight],
            },
          });
      final old = jsonDecode(jsonEncode(expired)) as Map;
      token(old)['fightInstanceId'] = 'other';
      sync(1, expired, sender: 'other');
      sync(2, old);
      expect(p.currentHp(), 9);
      sync(3, midway);
      expect(state.schedePersonaggio.last['shadowCloneTurnsRemaining'], 1);
      sync(4, original);
      expect(state.schedePersonaggio.last['shadowCloneTurnsRemaining'], 1);
      sync(5, expired);
      sync(5, expired);
      sync(6, original);
      expect(p.currentHp(), 0);
      expect(state.schedePersonaggio.last['shadowCloneExpired'], true);
      expect(state.schedePersonaggio.last['shadowCloneTurnsRemaining'], 0);
      expect(
        (p.campaignSnapshot()['schedePersonaggio'] as List).last['currentHp'],
        '0',
      );
      await closeFixture(tester, p);
    },
  );
}
