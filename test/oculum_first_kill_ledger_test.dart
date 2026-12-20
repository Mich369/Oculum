import 'dart:convert';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/src/oculum_first_kill_ledger.dart';
import 'package:oculum/src/oculum_first_kill_reward.dart';

const scope = (campaignId: 'C', fightInstanceId: 'F1');
const other = (campaignId: 'C', fightInstanceId: 'F2');

Map<String, Object> use(int order, String actor, String id, String trait) => {
  'order': order,
  'kind': 'subtraitUse',
  'id': id,
  'actorTag': actor,
  'subtraitId': trait,
};
Map<String, Object> help(int order, String helper, int amount) => {
  'order': order,
  'kind': 'damage',
  'id': 'hit',
  'helperTag': helper,
  'enemyTag': 'M',
  'amount': amount,
};
Map<String, Object> paid(int order, String actor) => {
  'order': order,
  'kind': 'awardReceipt',
  'id': 'grant',
  'actorTag': actor,
  'deathId': 'death',
};
const death = {
  'order': 6,
  'kind': 'confirmedDeath',
  'id': 'death',
  'enemyTag': 'M',
  'grade': 2,
  'killerTag': 'K',
};
const end = {'order': 12, 'kind': 'fightEnd', 'id': 'end'};

List<Map<String, Object>> fight() => [
  help(1, 'A', 9),
  help(2, 'A:2', 1),
  {...help(3, 'X', 500), 'enemyTag': 'other'},
  help(4, 'K', 50),
  {
    ...use(5, 'K', 'roll', 'velo'),
    'masteryGain': 0,
    'private': 'do not persist',
  },
  death,
  help(7, 'Y', 500),
  {...death, 'order': 8, 'id': 'revived', 'killerTag': 'Y'},
  use(9, 'A', '2:roll', 'medicina'),
  use(10, 'A:2', 'roll', 'riflessi'),
  use(11, 'K', 'next', 'velo'),
  end,
];

FirstKillLedger reload(FirstKillLedger ledger) =>
    FirstKillLedger.restore(scope, jsonDecode(jsonEncode(ledger.toJson())));

void main() {
  test('a truncated grant history cannot reopen paid slots', () {
    final events = [...fight(), paid(13, 'A'), paid(14, 'K'), paid(15, 'A:2')];
    final start = FirstKillLedger.start(scope);
    final saved = start.append(scope, events).toJson();
    for (final incomplete in [
      events.take(14).toList(),
      [...events.take(14), paid(14, 'K')],
    ]) {
      final result = FirstKillLedger.restore(scope, {
        ...saved,
        'events': incomplete,
      }).inspect().result;
      expect(result.review, FirstKillReview.missingHistory);
      expect(result.awards, isEmpty);
    }
    // Reconnect mid-stream and redeliver the same records in different orders.
    for (var i = 0; i < 32; i++) {
      final packets = [...events, ...events]..shuffle(Random(i));
      final resumed = reload(
        start.append(scope, packets.take(11)),
      ).append(scope, packets.skip(11));
      expect(resumed.toJson(), saved);
      expect(resumed.inspect().result.awards, isEmpty);
    }
  });

  test('death locks the effective assists, but uses continue to Fight end', () {
    final events = fight();
    final cut = FirstKillLedger.start(scope).append(scope, events.take(6));
    final first = cut.inspect();
    expect(first.closed, isFalse);
    expect(first.result.awards, isEmpty);
    expect(first.death?.killer, 'K');
    expect(first.contributions.map((c) => c.helper), ['A', 'A:2']);
    expect(first.usesByActor['K'], {'velo': 1});
    expect(jsonEncode(cut.toJson()), isNot(contains('private')));
    final finalState = reload(cut).append(scope, events.skip(6)).inspect();
    expect(finalState.death, first.death);
    expect(finalState.contributions, first.contributions);
    expect(finalState.usesByActor['K'], {'velo': 2});
    expect(finalState.result.review, isNull);
    final awards = finalState.result.awards;
    expect(awards.map((a) => a.claim.actor), ['K', 'A', 'A:2']);
    expect(awards.map((a) => a.experience), everyElement(125));
    expect(awards[1].subtraits, {'medicina': 50});
    expect(awards[2].subtraits, {'riflessi': 50});
    expect(() => first.contributions.clear(), throwsUnsupportedError);
    expect(() => first.usesByActor['K']!.clear(), throwsUnsupportedError);
  });

  test(
    'out of order packets wait for the missing prefix and converge on reload',
    () {
      final events = fight();
      final start = FirstKillLedger.start(scope);
      final gap = start.append(scope, events.skip(4).toList().reversed);
      expect(gap.inspect().result.review, FirstKillReview.orderGap);
      expect(gap.inspect().death, isNull);
      final joined = reload(gap).append(scope, events.take(4));
      expect(joined.toJson(), start.append(scope, events).toJson());
      expect(joined.append(scope, events), same(joined));
      expect(joined.append(other, [death]), same(joined));
      expect(reload(joined).inspect().result.awards, hasLength(3));
      expect(
        start
            .append(scope, [
              {...end, 'order': 1},
            ])
            .inspect()
            .result
            .awards,
        isEmpty,
      );
    },
  );

  test(
    'partial and repeated claims survive reload without crossing participant IDs or Fights',
    () {
      final base = FirstKillLedger.start(scope).append(scope, fight());
      final one = reload(base.append(scope, [paid(13, 'A')]));
      final partial = one.inspect().result;
      expect(partial.awards.map((a) => a.claim.actor), ['K', 'A:2']);
      final all = reload(
        one.append(scope, [paid(13, 'A'), paid(14, 'A:2'), paid(15, 'K')]),
      );
      expect(all.inspect().result.review, isNull);
      expect(all.inspect().result.awards, isEmpty);
      final previous = base.inspect().result.awards.map((a) => a.claim);
      expect(reload(base).inspect(claimed: previous).result.awards, isEmpty);
      expect(
        FirstKillLedger.start(
          other,
        ).append(other, fight()).inspect(claimed: previous).result.awards,
        hasLength(3),
      );
      for (final invalid in [
        paid(13, 'X'),
        {...paid(13, 'K'), 'deathId': 'other'},
        help(13, 'another', 1),
      ]) {
        final result = base.append(scope, [invalid]).inspect().result;
        expect(result.review, isNotNull);
        expect(result.awards, isEmpty);
      }
    },
  );

  test(
    'an absent, old, unrelated or ambiguous save never starts a fresh Fight',
    () {
      final valid = FirstKillLedger.start(
        scope,
      ).append(scope, fight()).toJson();
      for (final saved in [
        null,
        {
          'earned': {'velo': 20},
        },
        {...valid, 'version': 0},
        {...valid, 'version': 999},
        {...valid, 'campaignId': 'other'},
        {...valid, 'fightInstanceId': 'F2'},
        {...valid, 'blocked': true},
        {...valid, 'events': 'invalid'},
      ]) {
        final ledger = FirstKillLedger.restore(
          scope,
          saved,
        ).append(scope, fight());
        expect(ledger.inspect().result.review, FirstKillReview.missingHistory);
        expect(ledger.inspect().result.awards, isEmpty);
      }
    },
  );

  test(
    'missing values, changed receipts or a simultaneous death require review',
    () {
      final base = FirstKillLedger.start(scope).append(scope, fight().take(6));
      for (final invalid in [
        {...death, 'id': 'other', 'killerTag': 'other'},
        {...death, 'order': 7},
        {...death, 'order': 7, 'id': 'd2', 'killerTag': ''},
        {...death, 'order': 7, 'id': 'd2', 'status': 'downed'},
        use(7, 'K ', 'unsure', 'velo'),
        {...help(7, 'B', 9), 'fightInstanceId': 'F2'},
        {...help(7, 'B', 0), 'kind': 'defense'},
        {...help(7, 'B', 9), 'kind': 'unknown'},
        help(1, 'A', 8),
        use(7, 'K', 'roll', 'riflessi'),
        paid(7, 'K'),
      ]) {
        final ledger = base.append(scope, [invalid]);
        expect(ledger.inspect().result.review, isNotNull);
        expect(reload(ledger).inspect().result.awards, isEmpty);
        expect(reload(ledger).inspect().death, base.inspect().death);
      }
    },
  );

  test(
    'a tied cutoff or a missing counter never silently picks a recipient',
    () {
      final events = fight();
      events[2] = help(3, 'X', 1);
      final start = FirstKillLedger.start(scope);
      expect(
        start.append(scope, events).inspect().result.review,
        FirstKillReview.helperTie,
      );
      final missing = fight()..[9] = use(10, 'B', 'new', 'velo');
      expect(
        start.append(scope, missing).inspect().result.review,
        FirstKillReview.missingSubtraits,
      );
    },
  );
}
