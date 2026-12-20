import 'oculum_first_kill_reward.dart';

typedef FirstKillScope = ({String campaignId, String fightInstanceId});
typedef _Use = ({String actor, String trait});
typedef _Event = ({int order, String id, Object value});

bool _validId(String value) => value.isNotEmpty && value.trim() == value;

(String?, String) _key(_Event e) => (
  switch (e.value) {
    FirstKillContribution c => c.helper,
    FirstKillClaim c => c.actor,
    _Use u => u.actor,
    _ => null,
  },
  e.id,
);

/// A private, replayable stream of Master-validated events for ONE Fight.
/// Number only these events consecutively from 1. Do not use the round,
/// transport sequence, clock, settlement ID or an actor's legacy fallback.
/// An action can produce several distinct receipts. Its effective assists
/// precede its confirmed death. fightEnd seals the subtrait counts.
final class FirstKillLedger {
  FirstKillLedger._(this.scope, this._events, this._blocked);

  final FirstKillScope scope;
  final Map<int, _Event> _events;
  final FirstKillReview? _blocked;

  /// Only for an actual new Fight. A missing save must go through restore.
  factory FirstKillLedger.start(FirstKillScope scope) {
    if (!_validId(scope.campaignId) ||
        !_validId(scope.fightInstanceId) ||
        scope.fightInstanceId.startsWith('legacy:')) {
      return FirstKillLedger._(scope, const {}, FirstKillReview.missingHistory);
    }
    return FirstKillLedger._(scope, const {}, null);
  }

  factory FirstKillLedger.restore(FirstKillScope scope, Object? saved) {
    if (saved
        case {
          'version': 1,
          'campaignId': String campaign,
          'fightInstanceId': String fight,
          'eventCount': int count,
          'events': List events,
          'blocked': bool blocked,
        }
        when campaign == scope.campaignId &&
            fight == scope.fightInstanceId &&
            events.length == count) {
      final restored = FirstKillLedger.start(scope).append(scope, events);
      // A truncated tail could otherwise erase the most recent award receipt.
      return blocked || restored._events.length != count
          ? FirstKillLedger._(
              scope,
              restored._events,
              FirstKillReview.missingHistory,
            )
          : restored;
    }
    // Older sheets have XP totals but no proof of individual uses or deaths.
    return FirstKillLedger._(scope, const {}, FirstKillReview.missingHistory);
  }

  Map<String, Object> toJson() => {
    'version': 1,
    'campaignId': scope.campaignId,
    'fightInstanceId': scope.fightInstanceId,
    'eventCount': _events.length,
    'blocked': _blocked != null,
    'events': [for (final event in _events.values) _encode(event)],
  };

  /// A repeated prefix cannot erase newer history. A receipt changing its
  /// sequence or contents, or two events claiming one position, needs review.
  FirstKillLedger append(FirstKillScope source, Iterable<Object?> batch) {
    if (source != scope || _blocked != null) return this;
    final events = Map.of(_events);
    final ids = {for (final event in events.values) _key(event)};
    for (final raw in batch) {
      final event = _decode(raw, scope);
      if (event == null) {
        return FirstKillLedger._(
          scope,
          _events,
          FirstKillReview.incompleteEvent,
        );
      }
      if (events[event.order] == event) continue;
      if (events.containsKey(event.order) || !ids.add(_key(event))) {
        return FirstKillLedger._(
          scope,
          _events,
          FirstKillReview.conflictingEvent,
        );
      }
      events[event.order] = event;
    }
    if (events.length == _events.length) return this;
    final sequence = events.keys.toList()..sort();
    return FirstKillLedger._(scope, {
      for (final order in sequence) order: events[order]!,
    }, null);
  }

  /// Replay only the contiguous prefix. An out-of-order packet cannot
  /// nominate the wrong victim, and later assists never enter the snapshot.
  /// A preview does not grant anything. Reconcile persisted award receipts
  /// from the owner when reconnecting with an older Master snapshot.
  ({
    FirstKillDeath? death,
    List<FirstKillContribution> contributions,
    Map<String, Map<String, int>> usesByActor,
    bool closed,
    FirstKillResult result,
  })
  inspect({Iterable<FirstKillClaim> claimed = const []}) {
    final support = <FirstKillContribution>[];
    final uses = <String, Map<String, int>>{};
    final paid = <FirstKillClaim>{...claimed};
    FirstKillDeath? death;
    var review = _blocked;
    var closed = false;
    var next = 1;
    for (final event in _events.values) {
      if (event.order != next++) {
        review ??= FirstKillReview.orderGap;
        break;
      }
      if (closed != (event.value is FirstKillClaim)) {
        review ??= FirstKillReview.conflictingEvent;
        break;
      }
      switch (event.value) {
        case FirstKillClaim claim:
          if (claim.death != death?.receipt) {
            review ??= FirstKillReview.conflictingDeath;
          }
          paid.add(claim);
        case FirstKillContribution c:
          if (death == null) support.add(c);
        case FirstKillDeath d:
          if (death == null) {
            death = d;
            support.removeWhere((c) => c.enemy != d.enemy);
          }
        case _Use use:
          final counts = uses.putIfAbsent(use.actor, () => {});
          counts[use.trait] = (counts[use.trait] ?? 0) + 1;
        case 'fightEnd':
          closed = true;
      }
    }
    final FirstKillResult result = !closed || review != null
        ? (review: review, awards: const [])
        : oculumFirstKillRewards(
            campaign: scope.campaignId,
            fight: scope.fightInstanceId,
            confirmedDeaths: [?death],
            contributions: support,
            usesByActor: uses,
            claimed: paid,
          );
    return (
      death: death,
      // The helper preview excludes the killer. The full calculation above
      // still includes the killer's shares in the denominators.
      contributions: List.unmodifiable(
        support.where((c) => c.helper != death?.killer),
      ),
      usesByActor: Map.unmodifiable({
        for (final entry in uses.entries)
          entry.key: Map<String, int>.unmodifiable(entry.value),
      }),
      closed: closed,
      result: result,
    );
  }
}

// Normalize only the fields needed for the award. Raw network packets,
// effects, formulas and character sheet data have no place in this journal.
_Event? _decode(Object? row, FirstKillScope scope) {
  if (row case {
    'id': String id,
    'order': int order,
    'kind': String kind,
  } when _validId(id) && order > 0) {
    if ((row.containsKey('campaignId') &&
            row['campaignId'] != scope.campaignId) ||
        (row.containsKey('fightInstanceId') &&
            row['fightInstanceId'] != scope.fightInstanceId)) {
      return null;
    }
    final category = kind == 'defense'
        ? FirstKillCategory.protection
        : FirstKillCategory.values.asNameMap()[kind];
    final value = switch (row) {
      {
        'kind': 'confirmedDeath',
        'enemyTag': String enemy,
        'killerTag': String killer,
        'grade': int grade,
      }
          when _validId(enemy) &&
              _validId(killer) &&
              grade >= 0 &&
              (!row.containsKey('status') || row['status'] == 'dead') =>
        (receipt: id, order: order, enemy: enemy, killer: killer, grade: grade),
      {
        'kind': 'subtraitUse',
        'actorTag': String actor,
        'subtraitId': String trait,
      }
          when _validId(actor) && _validId(trait) =>
        (actor: actor, trait: trait),
      {'kind': 'fightEnd'} => 'fightEnd',
      {
        'kind': 'awardReceipt',
        'actorTag': String actor,
        'deathId': String death,
      }
          when _validId(actor) && _validId(death) =>
        (
          campaign: scope.campaignId,
          fight: scope.fightInstanceId,
          actor: actor,
          death: death,
        ),
      {
        'helperTag': String helper,
        'enemyTag': String enemy,
        'amount': int amount,
      }
          when category != null &&
              _validId(helper) &&
              _validId(enemy) &&
              amount > 0 =>
        (
          receipt: id,
          order: order,
          enemy: enemy,
          helper: helper,
          category: category,
          amount: amount,
        ),
      _ => null,
    };
    if (value != null) return (id: id, order: order, value: value);
  }
  return null;
}

Map<String, Object> _encode(_Event event) => {
  'id': event.id,
  'order': event.order,
  ...switch (event.value) {
    FirstKillDeath d => {
      'kind': 'confirmedDeath',
      'enemyTag': d.enemy,
      'killerTag': d.killer,
      'grade': d.grade,
    },
    FirstKillContribution c => {
      'kind': c.category.name,
      'helperTag': c.helper,
      'enemyTag': c.enemy,
      'amount': c.amount,
    },
    _Use use => {
      'kind': 'subtraitUse',
      'actorTag': use.actor,
      'subtraitId': use.trait,
    },
    FirstKillClaim c => {
      'kind': 'awardReceipt',
      'actorTag': c.actor,
      'deathId': c.death,
    },
    'fightEnd' => {'kind': 'fightEnd'},
    _ => throw StateError('Unknown first kill event'),
  },
};
