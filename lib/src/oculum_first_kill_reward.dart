/// Pure calculation for one Fight. It neither writes a receipt nor changes
/// a character sheet. All IDs have to be canonical before entering this API.
library;

enum FirstKillCategory { damage, heal, protection, attack, debuff }

/// Only confirmed hostile deaths belong here. A knockdown is not a death.
/// The order is the Master's event sequence, never the round or arrival time.
typedef FirstKillDeath = ({
  String receipt,
  int order,
  String enemy,
  String killer,
  int grade,
});

/// One verified, effective contribution to defeating the enemy. For support
/// actions the caller must establish the link to the beneficiary first.
/// A receipt identifies one contribution, not a whole multi-effect cast.
typedef FirstKillContribution = ({
  String receipt,
  int order,
  String enemy,
  String helper,
  FirstKillCategory category,
  int amount,
});

/// A change of settlement ID, revival or reconnect does not create a new
/// entitlement. Keeping the original death also detects incomplete replays.
typedef FirstKillClaim = ({
  String campaign,
  String fight,
  String death,
  String actor,
});

typedef FirstKillAward = ({
  FirstKillClaim claim,
  int experience,
  Map<String, int> subtraits,
});

/// These cases need additional data or a ruling, not an arbitrary tag sort.
enum FirstKillReview {
  missingHistory,
  orderGap,
  incompleteEvent,
  conflictingEvent,
  incompleteDeath,
  conflictingDeath,
  conflictingContribution,
  conflictingRecipients,
  helperTie,
  missingSubtraits,
  subtraitTie,
}

typedef FirstKillResult = ({
  FirstKillReview? review,
  List<FirstKillAward> awards,
});

/// Only a confirmed plan may cross from the Master to a character sheet.
/// Nothing in this value depends on the use counts of another player.
typedef FirstKillPlan = ({
  FirstKillDeath? death,
  List<String> actors,
  FirstKillReview? review,
  List<String> tiedHelpers,
  int places,
});

FirstKillPlan _pending(FirstKillReview? issue) => (
  death: null,
  actors: const [],
  review: issue,
  tiedHelpers: const [],
  places: 0,
);

FirstKillPlan oculumFirstKillPlan({
  required Iterable<FirstKillDeath> confirmedDeaths,
  required Iterable<FirstKillContribution> contributions,
  String? selectedDeath,
  Map<String, int> initiativeByActor = const {},
  Iterable<String> selectedHelpers = const [],
}) {
  final deaths = confirmedDeaths.toSet().toList()
    ..sort((a, b) => a.order.compareTo(b.order));
  if (deaths.isEmpty) return _pending(null);
  final first = deaths.takeWhile((d) => d.order == deaths.first.order).toList();
  final enemies = <String>{};
  for (final d in first) {
    if (d.receipt.trim().isEmpty ||
        d.enemy.trim().isEmpty ||
        d.grade < 0 ||
        d.order < 0) {
      return _pending(FirstKillReview.incompleteDeath);
    }
    if (!enemies.add(d.enemy) ||
        deaths.any((other) => other.receipt == d.receipt && other != d)) {
      return _pending(FirstKillReview.conflictingDeath);
    }
  }
  final best = first.map((d) => d.grade).reduce((a, b) => a > b ? a : b);
  var candidates = first.where((d) => d.grade == best);
  if (candidates.length > 1 &&
      candidates.every((d) => initiativeByActor.containsKey(d.killer))) {
    final highest = candidates
        .map((d) => initiativeByActor[d.killer]!)
        .reduce((a, b) => a > b ? a : b);
    candidates = candidates.where(
      (d) => initiativeByActor[d.killer] == highest,
    );
  }
  final death = candidates.length == 1
      ? candidates.single
      : candidates.where((d) => d.receipt == selectedDeath).firstOrNull;
  if (death == null) return _pending(FirstKillReview.conflictingDeath);
  if (death.killer.trim().isEmpty) {
    return _pending(FirstKillReview.incompleteDeath);
  }
  // Two clients can use the same local receipt ID. Never shorten their tags
  // or concatenate them with a separator that can also occur in an ID.
  final seen = <(String, String), FirstKillContribution>{};
  final totals = <FirstKillCategory, BigInt>{};
  final byHelper = <String, Map<FirstKillCategory, BigInt>>{};
  for (final row in contributions) {
    if (row.order > death.order ||
        row.enemy != death.enemy ||
        row.amount <= 0) {
      continue;
    }
    if (row.receipt.isEmpty || row.helper.isEmpty || row.order < 0) {
      return _pending(FirstKillReview.conflictingContribution);
    }
    final key = (row.helper, row.receipt);
    final previous = seen[key];
    if (previous != null) {
      if (previous != row) {
        return _pending(FirstKillReview.conflictingContribution);
      }
      continue;
    }
    seen[key] = row;
    final category = row.category;
    final value = BigInt.from(row.amount);
    totals[category] = (totals[category] ?? BigInt.zero) + value;
    if (row.helper == death.killer) continue;
    final helper = byHelper.putIfAbsent(row.helper, () => {});
    helper[category] = (helper[category] ?? BigInt.zero) + value;
  }

  // Use one exact denominator for the five shares. Floating point could
  // assign the second slot on a rounding error in a mathematically tied score.
  final denominator = totals.values.fold(BigInt.one, (a, b) => a * b);
  final weights = {
    for (final total in totals.entries) total.key: denominator ~/ total.value,
  };
  final scores = {
    for (final helper in byHelper.entries)
      helper.key: helper.value.entries.fold(
        BigInt.zero,
        (sum, e) => sum + e.value * weights[e.key]!,
      ),
  };

  int compare(String a, String b) {
    final score = scores[b]!.compareTo(scores[a]!);
    return score != 0
        ? score
        : byHelper[b]!.length.compareTo(byHelper[a]!.length);
  }

  final helpers = scores.keys.toList()..sort(compare);
  if (helpers.length > 2 && compare(helpers[1], helpers[2]) == 0) {
    final tied = helpers.where((h) => compare(h, helpers[1]) == 0).toList();
    final sure = helpers.takeWhile((h) => !tied.contains(h)).toList();
    final places = 2 - sure.length;
    final chosen = selectedHelpers.toSet();
    if (chosen.length != places || !chosen.every(tied.contains)) {
      return (
        death: death,
        actors: [death.killer, ...sure],
        review: FirstKillReview.helperTie,
        tiedHelpers: tied,
        places: places,
      );
    }
    helpers
      ..clear()
      ..addAll(sure)
      ..addAll(chosen);
  }
  return (
    death: death,
    actors: [death.killer, ...helpers.take(2)],
    review: null,
    tiedHelpers: const [],
    places: 0,
  );
}

int oculumFirstKillExperience(int grade) => 25 + 50 * grade;
int oculumFirstKillPool(int grade) => 10 + 20 * grade;

typedef FirstKillDistribution = ({
  FirstKillReview? review,
  Map<String, int> subtraits,
  List<String> tiedTraits,
  int places,
  int amount,
});

/// Ask the owner only about ties that alter the final amounts. One choice
/// can resolve both a remainder and the last of the three slots.
FirstKillDistribution oculumFirstKillDistribution({
  required int grade,
  required Map<String, int>? uses,
  List<String> preferences = const [],
}) {
  if (grade < 0) throw ArgumentError.value(grade);
  final traits =
      (uses ?? const <String, int>{}).entries
          .where((e) => e.key.trim().isNotEmpty && e.value > 0)
          .toList()
        ..sort((a, b) => b.value.compareTo(a.value));
  if (traits.isEmpty) {
    return (
      review: uses != null && uses.isEmpty
          ? null
          : FirstKillReview.missingSubtraits,
      subtraits: const {},
      tiedTraits: const [],
      places: 0,
      amount: 0,
    );
  }
  final pool = oculumFirstKillPool(grade);
  final count = traits.length > 3 ? 3 : traits.length;
  int share(int i) =>
      i >= count ? 0 : pool ~/ count + (i < pool % count ? 1 : 0);
  final result = <String, int>{};
  for (var i = 0; i < count;) {
    final group = traits
        .skip(i)
        .takeWhile((e) => e.value == traits[i].value)
        .map((e) => e.key)
        .toList();
    final remaining = {...group};
    while (remaining.isNotEmpty && i < count) {
      final amount = share(i);
      var places = 1;
      while (places < remaining.length && share(i + places) == amount) {
        places++;
      }
      final selected = remaining.length == places
          ? remaining.toList()
          : preferences.toSet().where(remaining.contains).take(places).toList();
      if (selected.length != places) {
        return (
          review: FirstKillReview.subtraitTie,
          subtraits: const {},
          tiedTraits: remaining.toList(),
          places: places,
          amount: amount,
        );
      }
      for (final id in selected) {
        remaining.remove(id);
        result[id] = amount;
        i++;
      }
    }
  }
  return (
    review: null,
    subtraits: Map.unmodifiable(result),
    tiedTraits: const [],
    places: 0,
    amount: 0,
  );
}

FirstKillResult _blocked(FirstKillReview issue) =>
    (review: issue, awards: const []);

/// Calculates just the extra first-death award, separately from power,
/// assistance and species discovery. Pass the complete history of ONE Fight
/// and committed use counts per actor at Fight end (including zero-XP uses).
/// The killer contributes to all applicable denominators, never to the two
/// helper slots. An explicit empty use map means the owner rolled no traits.
FirstKillResult oculumFirstKillRewards({
  required String campaign,
  required String fight,
  required Iterable<FirstKillDeath> confirmedDeaths,
  required Iterable<FirstKillContribution> contributions,
  required Map<String, Map<String, int>> usesByActor,
  String? selectedDeath,
  Map<String, int> initiativeByActor = const {},
  Iterable<String> selectedHelpers = const [],
  Map<String, List<String>> preferences = const {},
  Iterable<FirstKillClaim> claimed = const [],
}) {
  if (campaign.trim().isEmpty || fight.trim().isEmpty) {
    throw ArgumentError('Campaign and Fight instance are required');
  }

  final plan = oculumFirstKillPlan(
    confirmedDeaths: confirmedDeaths,
    contributions: contributions,
    selectedDeath: selectedDeath,
    initiativeByActor: initiativeByActor,
    selectedHelpers: selectedHelpers,
  );
  if (plan.review != null) return _blocked(plan.review!);
  final death = plan.death;
  if (death == null) return (review: null, awards: const []);
  final actors = plan.actors;
  final paid = <String>{};
  for (final claim in claimed) {
    if (claim.campaign != campaign || claim.fight != fight) continue;
    if (claim.death != death.receipt) {
      return _blocked(FirstKillReview.conflictingDeath);
    }
    paid.add(claim.actor);
  }

  // An incomplete history must not replace an already rewarded helper
  // and create a fourth award for the same death.
  if (paid.any((actor) => !actors.contains(actor))) {
    return _blocked(FirstKillReview.conflictingRecipients);
  }
  final awards = <FirstKillAward>[];

  for (final actor in actors) {
    if (paid.contains(actor)) continue;
    final distribution = oculumFirstKillDistribution(
      grade: death.grade,
      uses: usesByActor[actor],
      preferences: preferences[actor] ?? const [],
    );
    if (distribution.review != null) return _blocked(distribution.review!);
    awards.add((
      claim: (
        campaign: campaign,
        fight: fight,
        death: death.receipt,
        actor: actor,
      ),

      experience: oculumFirstKillExperience(death.grade),
      subtraits: distribution.subtraits,
    ));
  }
  return (review: null, awards: List.unmodifiable(awards));
}
