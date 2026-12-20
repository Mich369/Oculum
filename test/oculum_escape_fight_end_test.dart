import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_escape_provoker_test.dart' as fixture;

Map<String, dynamic> _token(
  String id,
  String side, {
  String? team,
  String? type,
}) => {
  'id': id,
  'name': id,
  'sheetTag': id,
  'side': side,
  'status': 'ready',
  'fightTeamId': ?team,
  'type': ?type,
  'fightInstanceId': 'flight-test',
  'statsTotal': 60,
};

Future<void> _fight(
  WidgetTester tester,
  Future<void> Function(
    dynamic,
    OculumPerformanceProbe,
    Map<String, dynamic>,
    List<Map<String, dynamic>>,
  )
  check,
) async {
  final (state, probe) = await fixture.mountFight(tester);
  final group = state.masterInitiativeGroups.first as Map<String, dynamic>;
  group['rewardFightInstanceId'] = 'flight-test';
  final tokens = state.masterInitiativeTokens as List<Map<String, dynamic>>;
  tokens
    ..clear()
    ..addAll([
      _token(probe.ownerTag(), 'ally', type: 'Personaggio'),
      _token('RED', 'enemy'),
    ]);
  try {
    await check(state, probe, group, tokens);
  } finally {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }
}

Future<void> _escape(
  WidgetTester tester,
  dynamic state,
  OculumPerformanceProbe p,
  String source,
) async {
  p.recordCurrentEncounter();
  final id = 'attempt-$source';
  state.onlineCombatRequests[id] = <String, dynamic>{
    'kind': 'escape',
    'id': id,
    'status': 'pending',
    'encounterId': 'encounter_1',
    'fightInstanceId': 'flight-test',
    'scope': p.permissionScope,
    'sourceTag': source,
    'sourceName': source,
  };
  final result = <String, dynamic>{
    'stage': 'result',
    'id': 'escape-result:$id',
    'escapeId': id,
    'scope': p.permissionScope,
    'encounterId': 'encounter_1',
    'sourceTag': source,
    'success': true,
  };
  p.escapeEvent(result);
  p.escapeEvent(result);
  await tester.pump();
}

void main() {
  testWidgets(
    'Last red leaves two active teams. A second exit leaves only one and neutral spectators',
    (tester) async {
      await _fight(tester, (s, p, g, tokens) async {
        tokens.addAll([
          _token('NUBE', 'ally', team: 'team:sky', type: 'PG'),
          _token('NEUTRAL', 'neutral'),
        ]);
        await _escape(tester, s, p, 'RED');
        expect(tokens[1]['outsideFight'], isTrue);
        expect(g['enemyEscapeFinishing'], isNot(true));
        expect(g['fightStarted'], isTrue);
        expect(g['rewards'] ?? const [], isEmpty);
        await _escape(tester, s, p, 'NUBE');
        expect(g['combatEnded'], isTrue);
        final reward = (g['rewards'] as List).single as Map;
        expect(reward['outcome'], 'victory');
        expect(reward['defeated'], isEmpty);
        expect(reward.containsKey('escapeExperience'), isFalse);
      });
    },
  );
  testWidgets(
    'One exit, an entire extra team and the last living party member are distinct',
    (tester) async {
      await _fight(tester, (s, p, g, tokens) async {
        tokens.addAll([
          _token('NUBE', 'party', team: 'team:sky'),
          _token('SOLE', 'ally', team: 'team:sky', type: 'PG'),
        ]);
        await _escape(tester, s, p, 'NUBE');
        expect(g['fightStarted'], isTrue);
        await _escape(tester, s, p, 'SOLE');
        expect(g['fightStarted'], isTrue);
        expect(g['escapeExperience'], isNull);
        await _escape(tester, s, p, p.ownerTag());
        expect(g['combatEnded'], isTrue);
        expect(
          (g['escapeExperience'] as Map).keys,
          unorderedEquals([p.ownerTag(), 'NUBE', 'SOLE']),
        );
        expect(((g['rewards'] as List).single as Map)['outcome'], 'escape');
      });
    },
  );
  testWidgets('Two teams require the last enemy to leave', (tester) async {
    await _fight(tester, (s, p, g, tokens) async {
      tokens.add(_token('OTHER', 'enemy'));
      await _escape(tester, s, p, 'RED');
      expect(g['fightStarted'], isTrue);
      await _escape(tester, s, p, 'OTHER');
      expect(g['combatEnded'], isTrue);
      expect(((g['rewards'] as List).single as Map)['outcome'], 'victory');
    });
  });
  testWidgets(
    'Dead members or a Role transfer are not a successful party escape',
    (tester) async {
      await _fight(tester, (s, p, g, tokens) async {
        tokens.first['status'] = 'dead';
        tokens.addAll([
          _token('MOVED', 'party')
            ..addAll({'outsideFight': true, 'status': 'fled'}),
          _token('OTHER', 'enemy'),
        ]);
        await _escape(tester, s, p, 'RED');
        expect(g['fightStarted'], isTrue);
        expect(g['escapeFinishing'], isNot(true));
        expect(g['escapeExperience'], isNull);
      });
    },
  );

  testWidgets(
    'A neutral spectator does not turn a verified escape into defeat',
    (tester) async {
      await _fight(tester, (s, p, g, tokens) async {
        tokens.add(_token('OBSERVER', 'neutral'));
        await _escape(tester, s, p, p.ownerTag());
        final reward = (g['rewards'] as List).single as Map;
        expect(g['combatEnded'], isTrue);
        expect(reward['outcome'], 'escape');
        expect(reward['defeated'], isEmpty);
        expect((reward['escapeExperience'] as Map).keys, [p.ownerTag()]);
      });
    },
  );
  testWidgets(
    'Objects and extra enemy turns do not overturn an automatic victory',
    (tester) async {
      await _fight(tester, (s, p, g, tokens) async {
        tokens.addAll([
          _token('OBJECT', 'enemy')..['encounterObject'] = true,
          _token('EXTRA', 'enemy')..['temporaryTurn'] = true,
          _token('COPY', 'enemy')..['duplicateAction'] = true,
        ]);
        await _escape(tester, s, p, 'RED');
        expect(g['combatEnded'], isTrue);
        final reward = (g['rewards'] as List).single as Map;
        expect(reward['outcome'], 'victory');
        expect(reward['defeated'], isEmpty);
      });
    },
  );

  testWidgets('A first refresh of assigned team names cannot stop settlement', (
    tester,
  ) async {
    await _fight(tester, (s, p, g, tokens) async {
      tokens[0]['fightTeamId'] = 'ally';
      tokens[1]['fightTeamId'] = 'enemy';
      g['fightTeams'] = [
        {'id': 'ally', 'name': 'Verde', 'colorArgb': 0xff11aa11},
        {'id': 'enemy', 'name': 'Rosso', 'colorArgb': 0xffaa1111},
      ];
      await _escape(tester, s, p, 'RED');
      expect(g['combatEnded'], isTrue);
      expect(((g['rewards'] as List).single as Map)['outcome'], 'victory');
    });
  });

  for (final leavingRed in [true, false]) {
    testWidgets(
      'Only PG, escaping ${leavingRed ? "enemy" : "party"} leaves outcome and rewards to Master',
      (tester) async {
        await _fight(tester, (s, p, g, tokens) async {
          tokens[1]['type'] = 'PG';
          tokens.addAll([
            _token('NEUTRAL', 'neutral', type: 'Mostro'),
            _token('OBJECT', 'enemy')..['encounterObject'] = true,
            _token('COPY', 'enemy')..['duplicateAction'] = true,
          ]);
          await _escape(tester, s, p, leavingRed ? 'RED' : p.ownerTag());
          expect(g['fightStarted'], isTrue);
          expect(g['combatEnded'], isNot(true));
          expect(g['enemyEscapeFinishing'], isNot(true));
          expect(g['escapeFinishing'], isNot(true));
          expect(g['escapeExperience'], isNull);
          expect(g['rewards'] ?? const [], isEmpty);
        });
      },
    );
  }

  testWidgets(
    'PG on enemy side still fights another team after all allies flee',
    (tester) async {
      await _fight(tester, (s, p, g, tokens) async {
        tokens[1]['type'] = 'Player Character';
        tokens.add(_token('BLUE', 'enemy', team: 'team:sky', type: 'PG'));
        await _escape(tester, s, p, p.ownerTag());
        expect(g['fightStarted'], isTrue);
        expect(g['escapeFinishing'], isNot(true));
        await _escape(tester, s, p, 'RED');
        expect(g['fightStarted'], isTrue);
        expect(g['enemyEscapeFinishing'], isNot(true));
        expect(g['rewards'] ?? const [], isEmpty);
      });
    },
  );

  testWidgets(
    'Legacy sheet without token type is still PG even when set against the party',
    (tester) async {
      await _fight(tester, (s, p, g, tokens) async {
        tokens.first
          ..remove('type')
          ..['side'] = 'enemy';
        tokens[1]['side'] = 'party';
        await _escape(tester, s, p, p.ownerTag());
        expect(g['fightStarted'], isTrue);
        expect(g['rewards'] ?? const [], isEmpty);
      });
    },
  );

  testWidgets(
    'A manual NPC with no Book ID keeps the ordinary automatic escape victory',
    (tester) async {
      await _fight(tester, (s, p, g, tokens) async {
        tokens[1]
          ..['npc'] = true
          ..['type'] = 'Personaggio';
        await _escape(tester, s, p, 'RED');
        expect(g['combatEnded'], isTrue);
        expect(((g['rewards'] as List).single as Map)['outcome'], 'victory');
      });
    },
  );

  testWidgets('If all living PG leave, real escapes still settle once', (
    tester,
  ) async {
    await _fight(tester, (s, p, g, tokens) async {
      tokens[1]
        ..['side'] = 'ally'
        ..['fightTeamId'] = 'enemy'
        ..['type'] = 'PG';
      await _escape(tester, s, p, 'RED');
      expect(g['fightStarted'], isTrue);
      await _escape(tester, s, p, p.ownerTag());
      expect(g['combatEnded'], isTrue);
      expect(((g['rewards'] as List).single as Map)['outcome'], 'escape');
    });
  });

  testWidgets(
    'PvP KO requires Master choice, rejects automatic settlement and duplicate submissions',
    (tester) async {
      await _fight(tester, (s, p, g, tokens) async {
        tokens[1]
          ..['type'] = 'Personaggio'
          ..['status'] = 'downed'
          ..['downed'] = true;
        p.recordCurrentEncounter();
        await p.finishEncounter('encounter_1', automatic: true);
        expect(g['rewards'] ?? const [], isEmpty);
        expect(g['fightStarted'], isTrue);
        final submitted = p.finishEncounter('encounter_1');
        final duplicate = p.finishEncounter('encounter_1');
        Future<void> pump() async {
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
        }

        await pump();
        final button = find.widgetWithText(
          FilledButton,
          'Termina, tira i Drop e assegna EXP',
        );
        expect(tester.widget<FilledButton>(button).onPressed, isNull);
        final outcome = find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(DropdownButtonFormField<String>),
            )
            .last;
        await tester.ensureVisible(outcome);
        await tester.tap(outcome);
        await pump();
        await tester.tap(find.text('Sconfitta').last);
        await pump();
        expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
        expect(g['rewards'] ?? const [], isEmpty);
        await tester.tap(button);
        await pump();
        await submitted;
        await duplicate;
        expect(g['combatEnded'], isTrue);
        expect(((g['rewards'] as List).single as Map)['outcome'], 'defeat');
      });
    },
  );
}
