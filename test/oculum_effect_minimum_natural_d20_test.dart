import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_oblivion_percentage_parser_test.dart' show cleanFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

OculumStructuredEffect _burn() => OculumStructuredEffect(
  id: 'test_d20_burn',
  type: 'stato',
  recipient: 'nemico',
  appliedState: 'bruciatura',
  valueExpression: '1',
  duration: '1d4',
  requiresHpDamage: true,
  minimumNaturalD20: 18,
);

void main() {
  test('the optional natural d20 threshold survives JSON and form copies', () {
    final legacy = OculumStructuredEffect.fromJson({
      'type': 'stato',
      'appliedState': 'gelo',
    });
    expect(legacy.minimumNaturalD20, isNull);
    expect(legacy.toJson(), isNot(contains('minimumNaturalD20')));
    final state = OculumStructuredEffect.fromJson(
      jsonDecode(jsonEncode(_burn().toJson())),
    );
    expect(state.copyForNextForm().minimumNaturalD20, 18);
    expect(state.copyWithNewId().minimumNaturalD20, 18);
    expect(state.requiresHpDamage, isTrue);
    expect(state.criticalOnly, isFalse);
    expect(
      oculumStructuredEffectDescription(state),
      contains('d20 naturale ≥ 18'),
    );
  });

  testWidgets('a direct assignment or support is not an attack roll', (
    tester,
  ) async {
    final (s, p) = await cleanFight(tester);
    final state = _burn()
      ..recipient = 'se_stesso'
      ..requiresHpDamage = false;
    p.applyEffects([state]);
    expect(p.conditions, isEmpty);
    final support = <String, dynamic>{
      'id': 'support',
      'kind': 'help',
      'status': 'resolved',
      'damageReceipt': {'hpLost': 10},
      'natural': 20,
    };
    s.onlineCombatRequests['support'] = support;
    p.applyRewardEffects([state], support);
    expect(p.conditions, isEmpty);
    state.minimumNaturalD20 = null;
    p.applyEffects([state]);
    expect(p.conditions.single.conditionType, 'bruciatura');
    await closeFixture(tester, p);
  });

  testWidgets(
    'use only the attacking d20 after HP loss and freeze 1d4 before delivery',
    (tester) async {
      final (s, p) = await cleanFight(tester);
      p.applyEffects([_burn()]);
      final pending = (s.activeStructuredEffects as List)
          .whereType<Map>()
          .singleWhere((entry) => entry['type'] == 'pending_target');
      final frozen = OculumStructuredEffect.fromJson(
        jsonDecode(jsonEncode(pending['effect'])),
      );
      final turns = int.parse(frozen.duration);
      expect(turns, inInclusiveRange(1, 4));
      expect(frozen.diceExpression, isEmpty);
      expect(frozen.minimumNaturalD20, 18);
      expect(frozen.requiresHpDamage, isTrue);
      expect(p.conditions, isEmpty);
      s.activeStructuredEffects.clear();

      for (final scenario in [
        'forced-critical',
        'shielded',
        'avoided',
        'missing-roll',
        'different-die',
        'exact-threshold',
        'above-threshold',
      ]) {
        s.activeConditions.clear();
        s.currentHpController.text = '500';
        s.scudoController.text = scenario == 'shielded' ? '9999' : '0';
        s.scudoOculumController.text = '0';
        s.hpTempController.text = '0';
        final request = <String, dynamic>{
          'id': 'test-d20-$scenario',
          'sourceTag': 'ENEMY',
          'targetTag': p.ownerTag(),
          'sourceName': 'Avversario',
          'targetName': 'Eroe',
          'scope': p.permissionScope,
          'encounterId': 'encounter_1',
          'status': 'pending',
          'choice': 'volonta',
          'attack': scenario == 'forced-critical' ? 45 : 25,
          'forcedCritical': scenario == 'forced-critical',
          if (scenario != 'missing-roll')
            'natural': switch (scenario) {
              'forced-critical' => 17,
              'above-threshold' => 19,
              _ => 18,
            },
          'dieFaces': scenario == 'different-die' ? 30 : 20,
          'damage': 20,
          'element': 'fuoco',
          'difficulty': 'normale',
          'level': 0,
          'grade': 0,
          'effects': [frozen.toJson()],
        };
        s.onlineCombatRequests[request['id']] = request;
        await p.resolveCombatDefense(
          request,
          'difesa',
          scenario == 'avoided' ? 35 : 18,
          natural: scenario == 'forced-critical' ? 20 : 2,
        );
        final hpLost = (request['damageReceipt'] as Map)['hpLost'] as int;
        expect(
          hpLost > 0,
          !{'shielded', 'avoided'}.contains(scenario),
          reason: scenario,
        );
        final applies = {
          'exact-threshold',
          'above-threshold',
        }.contains(scenario);
        final burns = p.conditions.where(
          (c) => c.conditionType == 'bruciatura',
        );
        expect(burns, hasLength(applies ? 1 : 0), reason: scenario);
        if (applies) {
          expect(burns.single.duration, turns);
          expect(burns.single.stage, 1);
        }
        final after = s.currentHpController.text;
        await p.resolveCombatDefense(request, 'difesa', 18, natural: 20);
        expect(s.currentHpController.text, after);
        expect(
          p.conditions
              .where((c) => c.conditionType == 'bruciatura')
              .map((c) => (c.stage, c.duration)),
          applies ? [(1, turns)] : [],
          reason: scenario,
        );
      }
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'the phone condition editor changes and preserves the threshold',
    (tester) async {
      final (_, p) = await cleanFight(tester);
      tester.view.physicalSize = const Size(390, 844);
      await tester.pump();
      final editing = p.editEffect(_burn());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final field = find.byKey(const ValueKey('effect_minimum_natural_d20'));
      await tester.ensureVisible(field);
      await tester.pump();
      expect(
        tester.widget<DropdownButtonFormField<int>>(field).initialValue,
        18,
      );
      await tester.tap(field);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('19+').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final save = find.text('Salva effetto').last;
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final saved = (await editing)!;
      expect(saved.minimumNaturalD20, 19);
      expect(saved.requiresHpDamage, isTrue);
      expect(saved.recipient, 'bersaglio');
      expect(saved.duration, '1d4');
      expect(saved.appliedState, 'bruciatura');
      expect(tester.takeException(), isNull);
      await closeFixture(tester, p);
    },
  );
}
