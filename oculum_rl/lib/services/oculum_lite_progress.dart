import 'dart:convert';

import '../game/oculum_lite_run.dart';
import 'oculum_lite_grimoire.dart';

class OculumLiteProgress {
  const OculumLiteProgress({
    this.bestClearedFloor = -1,
    this.scostubanditoUnlocked = false,
    this.megaPolloDefeated = false,
    this.raysertchScientistVictory = false,
    this.ghostVictories = const {},
    this.unlockedHeroes = const {},
    this.discoveredPets = const {},
    this.slimeCounters = const {},
    this.upgrades = const {},
    this.milestoneFloors = const {},
    this.grimoire = const LiteProfileGrimoire.empty(),
  });

  final int bestClearedFloor;
  final bool scostubanditoUnlocked;
  final bool megaPolloDefeated;
  final bool raysertchScientistVictory;
  final Set<String> ghostVictories;
  final Set<LiteHero> unlockedHeroes;
  final Map<LiteDifficulty, int> milestoneFloors;
  final LiteProfileGrimoire grimoire;

  static final _ghostVictoryKey = RegExp(
    r'^[A-Za-z0-9_-]+(?:\.[A-Za-z0-9_-]+)*:(?:normal|elite|miniBoss|boss)$',
  );

  static Set<String> readGhostVictories(Object? value) => value is List
      ? Set.unmodifiable(
          value.whereType<String>().where(
            (key) => key.length <= 150 && _ghostVictoryKey.hasMatch(key),
          ),
        )
      : const {};

  /// Record an accepted learning event after settling any applicable cost.
  OculumLiteProgress learnArt(LiteLearnedArt art) =>
      _withGrimoire(grimoire.learn(art));

  OculumLiteProgress equipGrimoire(
    String characterId,
    LiteHero hero,
    int slot,
    LiteGrimoireAction? action,
  ) => _withGrimoire(grimoire.equip(characterId, hero, slot, action));

  OculumLiteProgress _withGrimoire(LiteProfileGrimoire next) {
    if (identical(next, grimoire)) return this;
    return OculumLiteProgress(
      bestClearedFloor: bestClearedFloor,
      scostubanditoUnlocked: scostubanditoUnlocked,
      megaPolloDefeated: megaPolloDefeated,
      raysertchScientistVictory: raysertchScientistVictory,
      ghostVictories: ghostVictories,
      unlockedHeroes: unlockedHeroes,
      discoveredPets: discoveredPets,
      slimeCounters: slimeCounters,
      upgrades: upgrades,
      milestoneFloors: milestoneFloors,
      grimoire: next,
    );
  }

  int clearedFor(LiteDifficulty minimum) => milestoneFloors.entries
      .where((entry) => entry.key.index >= minimum.index)
      .fold(0, (best, entry) => entry.value > best ? entry.value : best);

  bool unlocked(LiteMilestoneReward reward) =>
      clearedFor(reward.difficulty) >= reward.floors;

  Iterable<LiteWeapon> get startingWeapons sync* {
    yield* LiteWeapon.starters;
    for (final reward in liteMilestoneRewards) {
      if (unlocked(reward) && reward.weapon != null) yield reward.weapon!;
    }
  }

  final Set<LiteCompanion> discoveredPets;
  final Map<String, int> slimeCounters;
  int get slimeKills => slimeCounters.values
      .fold(0, (total, count) => total + count)
      .clamp(0, 10);
  bool canPlay(LiteHero hero) =>
      hero.unlockHint == null ||
      unlockedHeroes.contains(hero) ||
      liteMilestoneRewards.any(
        (reward) => reward.hero == hero && unlocked(reward),
      ) ||
      hero == LiteHero.slimeBlu && slimeKills >= 10 ||
      hero == LiteHero.scostubandito && scostubanditoUnlocked;
  final Map<LitePermanentUpgrade, int> upgrades;

  int get earned =>
      LiteRun.sigilFloors.where((floor) => floor <= bestClearedFloor).length;
  int get unspent =>
      earned - upgrades.values.fold(0, (sum, rank) => sum + rank);

  OculumLiteProgress recordGrimoire(
    Iterable<LiteLearnedArt> arts, {
    String? characterId,
    LiteHero? hero,
    List<LiteGrimoireAction?>? slots,
  }) {
    var next = grimoire;
    for (final art in arts) {
      next = next.learn(art);
    }
    if (characterId != null && hero != null && slots != null) {
      for (var i = 0; i < slots.length; i++) {
        next = next.equip(characterId, hero, i, slots[i]);
      }
    }
    return _withGrimoire(next);
  }

  OculumLiteProgress recordRun(
    LiteRun run, {
    bool includeGhostVictories = true,
  }) {
    final cleared = run.stageClear || run.victorious
        ? run.stage
        : run.stage - 1;
    return record(
      cleared,
      run.unlockedHeroesFor(run.hero),
      pets: run.discoveredPets,
      slimeCounters: {run.slimeCreditId: run.slimeKills},
      milestones: {run.difficulty: run.milestoneFloors},
      megaPolloDefeated: run.achievements.contains(
        LiteMegaPolloCombat.defeatKey,
      ),
      raysertchScientistVictory: run.hasRaysertchDiscount(),
      ghostVictories: includeGhostVictories ? run.ghostVictories : const {},
    ).recordGrimoire(run.supply.knownArts);
  }

  OculumLiteProgress record(
    int cleared,
    Set<LiteHero> heroes, {
    Set<LiteCompanion> pets = const {},
    Map<String, int> slimeCounters = const {},
    Map<LiteDifficulty, int> milestones = const {},
    bool megaPolloDefeated = false,
    bool raysertchScientistVictory = false,
    Set<String> ghostVictories = const {},
  }) {
    final unlocksBandit = heroes.contains(LiteHero.scostubandito);
    final additions = {
      if (slimeKills < 10)
        for (final entry in slimeCounters.entries)
          if (entry.value > (this.slimeCounters[entry.key] ?? 0))
            entry.key: entry.value.clamp(0, 10),
    };
    final improvedMilestones = {
      for (final entry in milestones.entries)
        if (entry.value > (milestoneFloors[entry.key] ?? 0))
          entry.key: entry.value.clamp(0, 36),
    };
    if (cleared <= bestClearedFloor &&
        (!megaPolloDefeated || this.megaPolloDefeated) &&
        (!raysertchScientistVictory || this.raysertchScientistVictory) &&
        this.ghostVictories.containsAll(ghostVictories) &&
        improvedMilestones.isEmpty &&
        heroes.every(canPlay) &&
        pets.every(discoveredPets.contains) &&
        additions.isEmpty) {
      return this;
    }
    return OculumLiteProgress(
      bestClearedFloor: cleared > bestClearedFloor ? cleared : bestClearedFloor,
      scostubanditoUnlocked: scostubanditoUnlocked || unlocksBandit,
      megaPolloDefeated: this.megaPolloDefeated || megaPolloDefeated,
      raysertchScientistVictory:
          this.raysertchScientistVictory || raysertchScientistVictory,
      ghostVictories: Set.unmodifiable({
        ...this.ghostVictories,
        ...ghostVictories,
      }),
      unlockedHeroes: Set.unmodifiable({...unlockedHeroes, ...heroes}),
      discoveredPets: Set.unmodifiable({...discoveredPets, ...pets}),
      slimeCounters: Map.unmodifiable({...this.slimeCounters, ...additions}),
      milestoneFloors: Map.unmodifiable({
        ...milestoneFloors,
        ...improvedMilestones,
      }),
      upgrades: upgrades,
      grimoire: grimoire,
    );
  }

  OculumLiteProgress? buy(LitePermanentUpgrade upgrade) {
    final rank = upgrades[upgrade] ?? 0;
    if (unspent <= 0 || rank >= LitePermanentUpgrade.maxRank) return null;
    return OculumLiteProgress(
      bestClearedFloor: bestClearedFloor,
      scostubanditoUnlocked: scostubanditoUnlocked,
      megaPolloDefeated: megaPolloDefeated,
      raysertchScientistVictory: raysertchScientistVictory,
      ghostVictories: ghostVictories,
      unlockedHeroes: unlockedHeroes,
      discoveredPets: discoveredPets,
      slimeCounters: slimeCounters,
      milestoneFloors: milestoneFloors,
      upgrades: Map.unmodifiable({...upgrades, upgrade: rank + 1}),
      grimoire: grimoire,
    );
  }

  String encode() => jsonEncode({
    'schema': 1,
    'floor': bestClearedFloor,
    'scostubandito': scostubanditoUnlocked,
    if (megaPolloDefeated) 'megaPolloDefeated': true,
    if (raysertchScientistVictory) 'raysertchScientistVictory': true,
    if (ghostVictories.isNotEmpty) 'ghostVictories': ghostVictories.toList(),
    if (unlockedHeroes.isNotEmpty)
      'heroes': unlockedHeroes.map((hero) => hero.name).toList(growable: false),
    'upgrades': LitePermanentUpgrade.encode(upgrades),
    if (milestoneFloors.isNotEmpty)
      'milestones': {
        for (final entry in milestoneFloors.entries)
          entry.key.name: entry.value,
      },
    if (discoveredPets.isNotEmpty)
      'pets': discoveredPets.map((pet) => pet.name).toList(),
    if (slimeCounters.isNotEmpty) 'slimeCounters': slimeCounters,
    if (!grimoire.isEmpty) 'grimoire': grimoire.toJson(),
  });

  static OculumLiteProgress decode(String source) {
    final data = jsonDecode(source) as Map<String, dynamic>;
    if (data['schema'] != 1) throw const FormatException('Profilo sconosciuto');
    final counters = data['slimeCounters'];
    final milestones = data['milestones'];
    final profile = OculumLiteProgress(
      slimeCounters: Map.unmodifiable({
        if (counters is Map)
          for (final entry in counters.entries)
            if (entry.key is String &&
                entry.value is int &&
                (entry.value as int) > 0)
              entry.key as String: (entry.value as int).clamp(1, 10),
      }),
      milestoneFloors: Map.unmodifiable({
        if (milestones is Map)
          for (final difficulty in LiteDifficulty.values)
            if (milestones[difficulty.name] case final int count when count > 0)
              difficulty: count.clamp(1, 36),
      }),
      bestClearedFloor: (data['floor'] as int).clamp(-1, LiteRun.finalStage),
      scostubanditoUnlocked: data['scostubandito'] == true,
      megaPolloDefeated: data['megaPolloDefeated'] == true,
      raysertchScientistVictory: data['raysertchScientistVictory'] == true,
      ghostVictories: readGhostVictories(data['ghostVictories']),
      unlockedHeroes: Set.unmodifiable({
        for (final hero in LiteHero.values)
          if (hero.unlockHint != null &&
              data['heroes'] is List &&
              (data['heroes'] as List).contains(hero.name))
            hero,
      }),
      discoveredPets: Set.unmodifiable({
        for (final pet in LiteCompanion.values)
          if (pet.discovery != null &&
              data['pets'] is List &&
              (data['pets'] as List).contains(pet.name))
            pet,
      }),
      upgrades: Map.unmodifiable(LitePermanentUpgrade.read(data['upgrades'])),
      grimoire: LiteProfileGrimoire.fromJson(data['grimoire']),
    );
    if (profile.unspent < 0) throw const FormatException('Sigilli non validi');
    return profile;
  }
}
