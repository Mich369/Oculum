import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/src/oculum_first_kill_reward.dart';

FirstKillDeath death({
  String id = 'death-1',
  int order = 20,
  String killer = 'K',
  int grade = 2,
}) => (receipt: id, order: order, enemy: 'M', killer: killer, grade: grade);

FirstKillContribution help(
  int order,
  String helper,
  FirstKillCategory category,
  int amount, {
  String enemy = 'M',
}) => (
  receipt: 'event-$order',
  order: order,
  helper: helper,
  enemy: enemy,
  category: category,
  amount: amount,
);

const uses = {
  'K': {'riflessi': 5, 'velo': 4, 'medicina': 2, 'adattamento': 1},
  'B': {'adattamento': 2, 'medicina': 1},
  'C': {'concentrazione': 1},
};

// Equal weight per category. A scores .90, B 1.50, C 2.15, D .45.
final contributions = [
  help(1, 'A', FirstKillCategory.damage, 90),
  help(2, 'B', FirstKillCategory.damage, 10),
  help(3, 'B', FirstKillCategory.heal, 60),
  help(4, 'C', FirstKillCategory.heal, 40),
  help(5, 'C', FirstKillCategory.protection, 100),
  help(6, 'C', FirstKillCategory.debuff, 75),
  help(7, 'D', FirstKillCategory.debuff, 25),
  help(8, 'D', FirstKillCategory.attack, 2),
  help(9, 'B', FirstKillCategory.attack, 8),
];

FirstKillResult calculate({
  String campaign = 'campaign',
  String fight = 'F1',
  Iterable<FirstKillDeath>? deaths,
  Iterable<FirstKillContribution>? helpers,
  Map<String, Map<String, int>> counters = uses,
  Iterable<FirstKillClaim> paid = const [],
}) => oculumFirstKillRewards(
  campaign: campaign,
  fight: fight,
  confirmedDeaths: deaths ?? [death()],
  contributions: helpers ?? contributions,
  usesByActor: counters,
  claimed: paid,
);

void main() {
  test(
    'five equal shares, first death only, separate usage for each actor',
    () {
      final result = calculate(
        deaths: [
          death(id: 'revived', order: 45, killer: 'A'),
          death(),
          death(),
        ],
        helpers: [
          ...contributions.reversed,
          ...contributions,
          help(10, 'D', FirstKillCategory.damage, 5000, enemy: 'other'),
          help(11, 'D', FirstKillCategory.heal, 0),
          help(12, 'K', FirstKillCategory.heal, 600),
          help(21, 'D', FirstKillCategory.protection, 10000),
        ],
      );
      expect(result.review, isNull);
      final awards = result.awards;
      expect(awards.map((a) => a.claim.actor), ['K', 'C', 'B']);
      expect(awards.map((a) => a.experience), everyElement(125));
      expect(awards.first.subtraits, {
        'riflessi': 17,
        'velo': 17,
        'medicina': 16,
      });
      expect(awards[1].subtraits, {'concentrazione': 50});
      expect(awards.last.subtraits, {'adattamento': 25, 'medicina': 25});
    },
  );

  test(
    'one receipt per Fight, campaign and recipient, including partial claim',
    () {
      final paid = calculate().awards.map((a) => a.claim).toList();
      expect(calculate(paid: paid).awards, isEmpty);
      expect(calculate(paid: paid.take(2)).awards.single.claim.actor, 'B');
      expect(calculate(paid: paid, fight: 'F2').awards, hasLength(3));
      expect(calculate(paid: paid, campaign: 'other').awards, hasLength(3));
      final second = calculate(
        paid: paid,
        deaths: [death(id: 'revived', order: 34)],
      );
      expect(second.review, FirstKillReview.conflictingDeath);
      expect(second.awards, isEmpty);
      final changed = calculate(
        paid: paid,
        helpers: [help(10, 'D', FirstKillCategory.attack, 1)],
      );
      expect(changed.review, FirstKillReview.conflictingRecipients);
      expect(changed.awards, isEmpty);
      expect(calculate(deaths: []).awards, isEmpty);
    },
  );

  test('only actual helpers qualify, including the final attack', () {
    final one = calculate(
      helpers: [help(20, 'B', FirstKillCategory.attack, 1)],
    );
    expect(one.awards.map((a) => a.claim.actor), ['K', 'B']);
    for (var grade = 0; grade <= 12; grade++) {
      final solo = calculate(
        helpers: [],
        deaths: [death(grade: grade)],
      );
      final award = solo.awards.single;
      expect(award.experience, 25 + 50 * grade);
      expect(award.subtraits.values.reduce((a, b) => a + b), 10 + 20 * grade);
      final values = award.subtraits.values.toList();
      expect(values.first - values.last, lessThanOrEqualTo(1));
      expect(values.first, greaterThanOrEqualTo(values.last));
    }
  });

  test(
    'the same action is counted once, conflicting receipts require review',
    () {
      final first = help(1, 'C', FirstKillCategory.protection, 10);
      final second = help(2, 'B', FirstKillCategory.protection, 11);
      final third = help(3, 'D', FirstKillCategory.protection, 9);
      final result = calculate(helpers: [first, second, third, third]);
      expect(result.awards.map((a) => a.claim.actor), ['K', 'B', 'C']);
      expect(
        calculate(
          helpers: [first, help(1, 'C', FirstKillCategory.protection, 11)],
        ).review,
        FirstKillReview.conflictingContribution,
      );
      expect(
        calculate(
          deaths: [
            death(),
            death(id: 'other'),
          ],
        ).review,
        FirstKillReview.conflictingDeath,
      );
      expect(
        calculate(deaths: [death(killer: '')]).review,
        FirstKillReview.incompleteDeath,
      );
    },
  );

  test(
    'unresolved ties at the cutoff and missing data do not invent awards',
    () {
      final ties = calculate(
        helpers: [
          help(1, 'B', FirstKillCategory.heal, 20),
          help(2, 'C', FirstKillCategory.heal, 10),
          help(3, 'D', FirstKillCategory.heal, 10),
        ],
      );
      expect(ties.review, FirstKillReview.helperTie);
      expect(ties.awards, isEmpty);
      expect(calculate(counters: {}).review, FirstKillReview.missingSubtraits);
      for (final counts in [
        {'a': 4, 'b': 3, 'c': 1, 'd': 1},
        {'a': 5, 'b': 3, 'c': 3},
      ]) {
        final ambiguous = calculate(helpers: [], counters: {'K': counts});
        expect(ambiguous.review, FirstKillReview.subtraitTie);
        expect(ambiguous.awards, isEmpty);
      }
      final unaffected = calculate(
        helpers: [],
        counters: {
          'K': {'a': 1, 'b': 1},
        },
      );
      expect(unaffected.awards.single.subtraits, {'a': 25, 'b': 25});
    },
  );
}
