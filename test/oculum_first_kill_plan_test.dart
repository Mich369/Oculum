import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/src/oculum_first_kill_reward.dart';

import 'oculum_first_kill_reward_test.dart' show death, help;

void main() {
  test('solo il Grado più alto fra le prime morti simultanee', () {
    const second = (
      receipt: 'd2',
      order: 20,
      enemy: 'M2',
      killer: 'C',
      grade: 4,
    );
    final plan = oculumFirstKillPlan(
      confirmedDeaths: [
        death(),
        second,
        death(order: 21, id: 'later', grade: 8),
      ],
      contributions: [
        help(19, 'U', FirstKillCategory.damage, 100),
        help(20, 'X', FirstKillCategory.damage, 8, enemy: 'M2'),
      ],
    );
    expect(plan.review, isNull);
    expect(plan.death, second);
    expect(plan.actors, ['C', 'X']);
    final tie = [death(grade: 4), second];
    expect(
      oculumFirstKillPlan(confirmedDeaths: tie, contributions: []).review,
      FirstKillReview.conflictingDeath,
    );
    expect(
      oculumFirstKillPlan(
        confirmedDeaths: tie,
        contributions: [],
        selectedDeath: 'd2',
      ).actors,
      ['C'],
    );
  });

  test('stessa quota, prevale il numero di categorie, poi il Master', () {
    final contributions = [
      help(1, 'A', FirstKillCategory.attack, 1),
      help(2, 'B', FirstKillCategory.damage, 1),
      help(3, 'C', FirstKillCategory.damage, 1),
      help(4, 'B', FirstKillCategory.heal, 1),
      help(5, 'C', FirstKillCategory.heal, 1),
    ];
    FirstKillPlan plan([List<String> selection = const []]) =>
        oculumFirstKillPlan(
          confirmedDeaths: [death()],
          contributions: contributions,
          selectedHelpers: selection,
        );
    expect(plan().actors, ['K', 'B', 'C']);
    contributions.add(help(6, 'D', FirstKillCategory.protection, 1));
    expect(plan().actors, ['K', 'B', 'C']);
    contributions.add(help(7, 'A', FirstKillCategory.debuff, 1));
    expect(plan().actors, ['K', 'A']);
    expect(plan().places, 1);
    expect(plan().tiedHelpers, unorderedEquals(['B', 'C']));
    expect(plan(['D']).review, FirstKillReview.helperTie);
    expect(plan(['C', 'B']).review, FirstKillReview.helperTie);
    expect(plan(['C']).actors, ['K', 'A', 'C']);
  });

  test('il giocatore sceglie separatamente resto e terzo posto in parità', () {
    FirstKillDistribution split([List<String> pref = const []]) =>
        oculumFirstKillDistribution(
          grade: 2,
          uses: const {'a': 2, 'b': 2, 'c': 2, 'd': 2, 'e': 1},
          preferences: pref,
        );
    expect(split().places, 2);
    expect(split().amount, 17);
    expect(split().tiedTraits, unorderedEquals(['a', 'b', 'c', 'd']));
    expect(split(['b', 'b', 'e']).review, FirstKillReview.subtraitTie);
    expect(split(['b', 'd']).places, 1);
    expect(split(['b', 'd']).amount, 16);
    expect(split(['b', 'd']).tiedTraits, unorderedEquals(['a', 'c']));
    expect(split(['b', 'd', 'c']).subtraits, {'b': 17, 'd': 17, 'c': 16});
    expect(
      oculumFirstKillDistribution(
        grade: 1,
        uses: const {'a': 1, 'b': 1, 'c': 1},
      ).review,
      isNull,
    );
  });

  test('quote su tutta la squadra, uccisore incluso, zero usi espliciti', () {
    final result = oculumFirstKillRewards(
      campaign: 'c',
      fight: 'F',
      confirmedDeaths: [death()],
      contributions: [
        help(1, 'A', FirstKillCategory.damage, 90),
        help(2, 'K', FirstKillCategory.damage, 910),
        help(3, 'B', FirstKillCategory.heal, 8),
        help(4, 'C', FirstKillCategory.heal, 2),
      ],
      usesByActor: {'K': {}, 'B': {}, 'C': {}},
    );
    expect(result.awards.map((a) => a.claim.actor), ['K', 'B', 'C']);
    expect(result.awards.map((a) => a.experience), everyElement(125));
    expect(result.awards.map((a) => a.subtraits), everyElement(isEmpty));
  });

  test('a parità di Grado decide l’iniziativa più alta', () {
    const second = (
      receipt: 'd2',
      order: 20,
      enemy: 'M2',
      killer: 'C',
      grade: 4,
    );
    final plan = oculumFirstKillPlan(
      confirmedDeaths: [death(grade: 4), second],
      contributions: [],
      selectedDeath: 'death-1',
      initiativeByActor: const {'C': 31, 'K': 30},
    );
    expect(plan.actors, ['C']);
  });
}
