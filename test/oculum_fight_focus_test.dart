import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

void main() {
  for (final side in ['ally', 'enemy']) {
    test('Focus is symmetric, scoped to target, Fight and round ($side)', () {
      final roster = {
        for (final tag in ['A', 'B', 'C', 'X', 'Y'])
          tag: <String, dynamic>{
            'fightInstanceId': 'one',
            'side': ['A', 'B', 'C'].contains(tag)
                ? side
                : side == 'ally'
                ? 'enemy'
                : 'ally',
          },
      };
      final first = <String, dynamic>{
        'id': 'first',
        'scope': 'room',
        'encounterId': 'fight',
        'targetFightInstance': 'one',
        'focusRound': 0,
        'sourceTag': 'A',
        'targetTag': 'X',
        'attackGroupId': 'one-volley',
        'attack': 18,
        'status': 'pending',
      };
      String? support(String attacker, String victim, {int round = 0}) =>
          oculumFocusSupport(
            scope: 'room',
            encounter: 'fight',
            round: round,
            source: attacker,
            target: victim,
            roster: roster,
            history: [first, first],
          );
      expect(support('A', 'X'), isNull);
      expect(support('B', 'X'), 'first');
      expect(support('C', 'X'), 'first');
      expect(support('Y', 'X'), isNull);
      expect(support('B', 'Y'), isNull);
      expect(support('B', 'X', round: 1), isNull);
      first['status'] = 'cancelled';
      expect(support('B', 'X'), isNull);
      first['status'] = 'resolved';
      expect(support('B', 'X'), 'first');
      first['opposedRollDraft'] = true;
      expect(support('B', 'X'), isNull);
      first.remove('opposedRollDraft');
      roster['A']!['fightTeamId'] = 'other';
      expect(support('B', 'X'), isNull);
      roster['A']!.remove('fightTeamId');
      first['targetFightInstance'] = 'old';
      expect(support('B', 'X'), isNull);
    });
  }
  test('Focus adds only the missing part of the standard advantage', () {
    for (final sign in [1, -1]) {
      int adjustment(int value) =>
          oculumFocusRollAdjustment(sign * value, defense: sign < 0);
      expect(adjustment(0), sign * 3);
      expect(adjustment(1), sign * 2);
      expect(adjustment(3), 0);
      expect(adjustment(12), 0);
    }
  });
}
