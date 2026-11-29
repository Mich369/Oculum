import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../game/oculum_lite_run.dart';
import '../widgets/oculum_lite_appearance.dart';
import 'oculum_lite_grimoire.dart';
import 'oculum_lite_save_files.dart';
import 'oculum_save_profile.dart';

const oculumLiteSaveSlotCount = 6;
const _deletedSlot = '{"deleted":true}';

String oculumLiteSaveSlotKey(int index) =>
    oculumProfiledStorageKey('oculum_lite_v1_${index + 1}');

class OculumLiteProgress {
  const OculumLiteProgress({
    this.bestClearedFloor = -1,
    this.scostubanditoUnlocked = false,
    this.unlockedHeroes = const {},
    this.discoveredPets = const {},
    this.slimeCounters = const {},
    this.upgrades = const {},
    this.milestoneFloors = const {},
    this.grimoire = const LiteProfileGrimoire.empty(),
  });

  final int bestClearedFloor;
  final bool scostubanditoUnlocked;
  final Set<LiteHero> unlockedHeroes;
  final Map<LiteDifficulty, int> milestoneFloors;
  final LiteProfileGrimoire grimoire;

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

  OculumLiteProgress recordRun(LiteRun run) {
    final cleared = run.stageClear || run.victorious
        ? run.stage
        : run.stage - 1;
    return record(
      cleared,
      run.unlockedHeroesFor(run.hero),
      pets: run.discoveredPets,
      slimeCounters: {run.slimeCreditId: run.slimeKills},
      milestones: {run.difficulty: run.milestoneFloors},
    ).recordGrimoire(run.supply.knownArts);
  }

  OculumLiteProgress record(
    int cleared,
    Set<LiteHero> heroes, {
    Set<LiteCompanion> pets = const {},
    Map<String, int> slimeCounters = const {},
    Map<LiteDifficulty, int> milestones = const {},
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
        improvedMilestones.isEmpty &&
        heroes.every(canPlay) &&
        pets.every(discoveredPets.contains) &&
        additions.isEmpty) {
      return this;
    }
    return OculumLiteProgress(
      bestClearedFloor: cleared > bestClearedFloor ? cleared : bestClearedFloor,
      scostubanditoUnlocked: scostubanditoUnlocked || unlocksBandit,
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

typedef OculumLiteSlotRead = ({
  OculumLiteSaveSlot? save,
  String? encoded,
  bool recovered,
  bool unreadable,
});

OculumLiteSlotRead _readCopies(Object? primary, Object? backup) {
  if (primary == _deletedSlot) {
    return (save: null, encoded: null, recovered: false, unreadable: false);
  }
  for (final (value, recovered) in [(primary, false), (backup, true)]) {
    if (value == _deletedSlot) {
      return (save: null, encoded: null, recovered: false, unreadable: false);
    }
    if (value is! String) continue;
    try {
      return (
        save: OculumLiteSaveSlot.decode(value),
        encoded: value,
        recovered: recovered,
        unreadable: false,
      );
    } on Object {
      // The other copy can still recover this slot.
    }
  }
  return (
    save: null,
    encoded: null,
    recovered: false,
    unreadable: primary != null || backup != null,
  );
}

class OculumLiteSaveStore {
  const OculumLiteSaveStore(this.preferences, [this._files]);

  static Future<OculumLiteSaveStore> open() async {
    final files = await openOculumLiteSaveFiles();
    try {
      final preferences = await SharedPreferences.getInstance();
      return OculumLiteSaveStore(preferences, files);
    } on Object {
      if (files == null) rethrow;
      // A damaged legacy settings file must not block the independent slots.
      return OculumLiteSaveStore(null, files);
    }
  }

  final SharedPreferences? preferences;
  final OculumLiteSaveFiles? _files;
  static final _slotWrites = Expando<Future<void>>();
  static final _nativeWriteKey = Object();

  Future<T> _serializeSlotWrite<T>(Future<T> Function() write) {
    final key = preferences ?? _nativeWriteKey;
    final pending = _slotWrites[key] ?? Future<void>.value();
    final task = pending.then((_) => write());
    _slotWrites[key] = task.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return task;
  }

  String get _progressKey => oculumProfiledStorageKey('oculum_lite_progress');

  Future<Object?> _read(String key) async {
    final files = _files;
    return files == null ? preferences?.get(key) : await files.read(key);
  }

  OculumLiteSlotRead _legacy(String key) =>
      _readCopies(preferences?.get(key), preferences?.get('$key.backup'));

  Future<OculumLiteSlotRead> read(int index) async {
    final key = oculumLiteSaveSlotKey(index);
    final primary = await _read(key);
    final backup = await _read('$key.backup');
    final local = _readCopies(primary, backup);
    if (primary == _deletedSlot ||
        backup == _deletedSlot ||
        local.save != null ||
        _files == null)
      return local;
    final legacy = _legacy(key);
    return (
      save: legacy.save,
      encoded: legacy.encoded,
      recovered: legacy.recovered || (local.unreadable && legacy.save != null),
      unreadable:
          legacy.save == null && (local.unreadable || legacy.unreadable),
    );
  }

  Future<void> _replace(String key, String value) async {
    final files = _files;
    if (files != null) {
      await files.replace(key, value);
    } else if (await preferences?.setString(key, value) != true) {
      throw StateError('Scrittura rifiutata');
    }
    if (await _read(key) != value) throw StateError('Scrittura non verificata');
  }

  Future<({OculumLiteProgress progress, String? valid, bool unreadable})>
  _readProgress() async {
    final key = _progressKey;
    final main = await _read(key);
    final backup = await _read('$key.backup');
    for (final value in [main, backup]) {
      if (value is! String) continue;
      try {
        return (
          progress: OculumLiteProgress.decode(value),
          valid: value,
          unreadable: false,
        );
      } on Object {
        // Try the second copy before falling back to progress in the run slots.
      }
    }
    return (
      progress: const OculumLiteProgress(),
      valid: null,
      unreadable: main != null || backup != null,
    );
  }

  Future<OculumLiteProgress> readProgress() async =>
      (await _readProgress()).progress;

  String _slotKey(int slot, String type) {
    RangeError.checkValueInInterval(slot, 0, oculumLiteSaveSlotCount - 1);
    return oculumProfiledStorageKey('oculum_rl_slot_${slot + 1}_$type');
  }

  Future<({T? value, String? valid, bool unreadable})> _readScoped<T>(
    String key,
    T Function(String) decode,
  ) async {
    final primary = await _read(key);
    final backup = await _read('$key.backup');
    for (final copy in [primary, backup]) {
      if (copy is! String) continue;
      try {
        return (value: decode(copy), valid: copy, unreadable: false);
      } on Object {
        // An unreadable primary cannot replace a good copy.
      }
    }
    return (
      value: null,
      valid: null,
      unreadable: primary != null || backup != null,
    );
  }

  Future<void> _writeScoped(String key, String value, String? previous) async {
    final primary = await _read(key);
    final backup = await _read('$key.backup');
    if (backup != (previous ?? value)) {
      await _replace('$key.backup', previous ?? value);
    }
    if (primary != value) await _replace(key, value);
  }

  Future<OculumLiteProgress> readSlotProgress(int index) async {
    final saved = await _readScoped(
      _slotKey(index, 'progress'),
      OculumLiteProgress.decode,
    );
    final receipts = await _slotReceipts(index);
    var progress = saved.value ?? const OculumLiteProgress();
    for (final receipt in (receipts.value ?? const <String, String>{}).values) {
      progress = _addObserved(progress, OculumLiteProgress.decode(receipt));
    }
    final run = (await read(index)).save?.run;
    return run == null ? progress : progress.recordRun(run);
  }

  Future<void> writeSlotProgress(
    int index,
    OculumLiteProgress progress, {
    String? participantRunId,
  }) => _serializeSlotWrite(() async {
    if (!await _hasCoopBinding(participantRunId, index)) return;
    final key = _slotKey(index, 'progress');
    final current = await _readScoped(key, OculumLiteProgress.decode);
    if (current.unreadable)
      throw StateError('Progressi dello slot illeggibili');
    final encoded = progress.encode();
    if (current.valid != encoded || await _read(key) != encoded) {
      await _writeScoped(key, encoded, current.valid);
    }
  });

  static Map<String, String> _decodeReceipts(String source) {
    final decoded = Map<String, String>.from(jsonDecode(source) as Map);
    for (final receipt in decoded.values) {
      OculumLiteProgress.decode(receipt);
    }
    return decoded;
  }

  Future<({Map<String, String>? value, String? valid, bool unreadable})>
  _slotReceipts(int index) =>
      _readScoped(_slotKey(index, 'receipts'), _decodeReceipts);

  static OculumLiteProgress _addObserved(
    OculumLiteProgress previous,
    OculumLiteProgress observed,
  ) => previous.record(
    observed.bestClearedFloor,
    observed.unlockedHeroes,
    pets: observed.discoveredPets,
    slimeCounters: observed.slimeCounters,
    milestones: observed.milestoneFloors,
  );

  Future<void> recordSlotRunReceipt(
    int index,
    String runId,
    OculumLiteProgress observed, {
    String? participantRunId,
  }) => _serializeSlotWrite(() async {
    if (!await _hasCoopBinding(participantRunId, index)) return;
    final state = await _slotReceipts(index);
    if (state.unreadable) throw StateError('Registro dello slot illeggibile');
    final receipts = state.value ?? <String, String>{};
    final source = receipts[runId];
    final previous = source == null
        ? const OculumLiteProgress()
        : OculumLiteProgress.decode(source);
    final merged = _addObserved(previous, observed).encode();
    if (merged == source) return;
    receipts[runId] = merged;
    await _writeScoped(
      _slotKey(index, 'receipts'),
      jsonEncode(receipts),
      state.valid,
    );
  });

  Future<({OculumLiteProgress before, OculumLiteProgress after, int runs})>
  reviewSlotUnlocks(int index) async {
    final saved = await _readScoped(
      _slotKey(index, 'progress'),
      OculumLiteProgress.decode,
    );
    final state = await _slotReceipts(index);
    final slot = await read(index);
    if (saved.unreadable || state.unreadable || slot.unreadable) {
      throw StateError('Le prove dello slot sono illeggibili');
    }
    final receipts = state.value ?? const <String, String>{};
    final ids = receipts.keys.toSet();
    var confirmed = const OculumLiteProgress();
    for (final receipt in receipts.values) {
      confirmed = _addObserved(confirmed, OculumLiteProgress.decode(receipt));
    }
    if (slot.save?.run case final run?) {
      ids.add(run.slimeCreditId);
      confirmed = confirmed.recordRun(run);
    }
    if (ids.isEmpty) throw StateError('Nessuna run verificabile');
    final before = saved.value ?? confirmed;
    return (
      before: before,
      after: OculumLiteProgress(
        bestClearedFloor: before.bestClearedFloor > confirmed.bestClearedFloor
            ? before.bestClearedFloor
            : confirmed.bestClearedFloor,
        unlockedHeroes: confirmed.unlockedHeroes,
        scostubanditoUnlocked: confirmed.scostubanditoUnlocked,
        slimeCounters: confirmed.slimeCounters,
        milestoneFloors: confirmed.milestoneFloors,
        discoveredPets: confirmed.discoveredPets,
        upgrades: before.upgrades,
        grimoire: before.grimoire,
      ),
      runs: ids.length,
    );
  }

  String get _coopSlotKey => oculumProfiledStorageKey('oculum_rl_coop_slots');

  static Map<String, int?> _decodeBindings(String source) {
    final result = Map<String, int?>.from(jsonDecode(source) as Map);
    for (final index in result.values) {
      if (index != null) {
        RangeError.checkValueInInterval(index, 0, oculumLiteSaveSlotCount - 1);
      }
    }
    return result;
  }

  Future<int?> bindCoopRunSlot(String participantRunId, int preferredIndex) =>
      _serializeSlotWrite(() async {
        RangeError.checkValueInInterval(
          preferredIndex,
          0,
          oculumLiteSaveSlotCount - 1,
        );
        final state = await _readScoped(_coopSlotKey, _decodeBindings);
        if (state.unreadable)
          throw StateError('Associazioni dei salvataggi illeggibili');
        final bindings = state.value ?? <String, int?>{};
        if (bindings.containsKey(participantRunId))
          return bindings[participantRunId];
        bindings[participantRunId] = preferredIndex;
        // A binding is immutable. A recovery may use the other verified copy
        // without moving a known run to a new slot.
        await _writeScoped(_coopSlotKey, jsonEncode(bindings), null);
        return preferredIndex;
      });

  Future<bool> _hasCoopBinding(String? participantRunId, int? index) async {
    if (participantRunId == null) return true;
    if (index == null) return false;
    final state = await _readScoped(_coopSlotKey, _decodeBindings);
    if (state.unreadable)
      throw StateError('Associazioni dei salvataggi illeggibili');
    return state.value?[participantRunId] == index;
  }

  Future<void> _revokeSlotBindings([int? index]) async {
    final state = await _readScoped(_coopSlotKey, _decodeBindings);
    if (state.unreadable)
      throw StateError('Associazioni dei salvataggi illeggibili');
    final bindings = state.value;
    if (bindings == null || bindings.isEmpty) return;
    final revoked = {
      for (final binding in bindings.entries)
        binding.key: index == null || binding.value == index
            ? null
            : binding.value,
    };
    final encoded = jsonEncode(revoked);
    await _replace('$_coopSlotKey.backup', encoded);
    await _replace(_coopSlotKey, encoded);
  }

  Future<OculumLiteProgress> readProgressWithSlots() async {
    final progress = await readProgress();
    final slots = await Future.wait(
      List.generate(oculumLiteSaveSlotCount, read),
    );
    return slots.fold<OculumLiteProgress>(progress, (current, slot) {
      final run = slot.save?.run;
      return run == null ? current : current.recordRun(run);
    });
  }

  String get _runReceiptKey => oculumProfiledStorageKey('oculum_rl_runs_v1');

  Future<Map<String, String>> _runReceipts() async {
    final raw = await _read(_runReceiptKey);
    if (raw == null) return {};
    if (raw is! String) throw StateError('Registro delle run illeggibile');
    final decoded = jsonDecode(raw);
    if (decoded is! Map)
      throw const FormatException('Registro delle run non valido');
    return Map<String, String>.from(decoded);
  }

  Future<void> recordRunReceipt(
    String runId,
    OculumLiteProgress observed,
  ) async {
    final receipts = await _runReceipts();
    final source = receipts[runId];
    final previous = source == null
        ? const OculumLiteProgress()
        : OculumLiteProgress.decode(source);
    final merged = previous.record(
      observed.bestClearedFloor,
      observed.unlockedHeroes,
      pets: observed.discoveredPets,
      slimeCounters: observed.slimeCounters,
      milestones: observed.milestoneFloors,
    );
    if (source == merged.encode()) return;
    receipts[runId] = merged.encode();
    await _replace(_runReceiptKey, jsonEncode(receipts));
  }

  Future<({OculumLiteProgress before, OculumLiteProgress after, int runs})>
  reviewRunUnlocks() async {
    final saved = await _readProgress();
    if (saved.unreadable) throw StateError('Profilo illeggibile');
    final receipts = await _runReceipts();
    final slots = await Future.wait(
      List.generate(oculumLiteSaveSlotCount, read),
    );
    if (slots.any((slot) => slot.unreadable)) {
      throw StateError('Una run è illeggibile');
    }
    var confirmed = const OculumLiteProgress();
    final ids = receipts.keys.toSet();
    for (final value in receipts.values) {
      final receipt = OculumLiteProgress.decode(value);
      confirmed = confirmed.record(
        receipt.bestClearedFloor,
        receipt.unlockedHeroes,
        pets: receipt.discoveredPets,
        slimeCounters: receipt.slimeCounters,
        milestones: receipt.milestoneFloors,
      );
    }
    for (final slot in slots) {
      if (slot.save?.run case final run?) {
        ids.add(run.slimeCreditId);
        confirmed = confirmed.recordRun(run);
      }
    }
    if (ids.isEmpty) throw StateError('Nessuna run verificabile');
    final before = saved.progress;
    return (
      before: before,
      after: OculumLiteProgress(
        bestClearedFloor: before.bestClearedFloor > confirmed.bestClearedFloor
            ? before.bestClearedFloor
            : confirmed.bestClearedFloor,
        unlockedHeroes: confirmed.unlockedHeroes,
        scostubanditoUnlocked: confirmed.scostubanditoUnlocked,
        slimeCounters: confirmed.slimeCounters,
        milestoneFloors: confirmed.milestoneFloors,
        discoveredPets: before.discoveredPets,
        upgrades: before.upgrades,
        grimoire: before.grimoire,
      ),
      runs: ids.length,
    );
  }

  /// The deletion marker takes precedence over both legacy storage and backups.
  Future<void> deleteSlot(int index) => _serializeSlotWrite(() async {
    RangeError.checkValidIndex(
      index,
      List.filled(oculumLiteSaveSlotCount, null),
    );
    final key = oculumLiteSaveSlotKey(index);
    await _revokeSlotBindings(index);
    await _replaceSaveCopies({
      ..._resetSlotProgressCopies(index),
      ..._deletedSlotCopies(key),
    });
  });

  Map<String, String> _resetSlotProgressCopies(int index) {
    final progress = _slotKey(index, 'progress');
    final receipts = _slotKey(index, 'receipts');
    final reset = const OculumLiteProgress().encode();
    return {
      progress: reset,
      '$progress.backup': reset,
      receipts: '{}',
      '$receipts.backup': '{}',
      _oracleKey(index): '{}',
    };
  }

  static Map<String, String> _deletedSlotCopies(String key) => {
    key: _deletedSlot,
    '$key.backup': _deletedSlot,
  };

  Future<void> _replaceSaveCopies(Map<String, String> data) async {
    for (final entry in data.entries) {
      await _replace(entry.key, entry.value);
    }
    if (preferences case final legacy? when _files != null) {
      for (final key in data.keys) {
        if (legacy.containsKey(key)) await legacy.remove(key);
      }
    }
  }

  Future<void> deleteAllSlots() => _serializeSlotWrite(() async {
    final reset = const OculumLiteProgress().encode();
    await _revokeSlotBindings();
    await _replaceSaveCopies({
      for (var i = 0; i < oculumLiteSaveSlotCount; i++) ...{
        ..._resetSlotProgressCopies(i),
        ..._deletedSlotCopies(oculumLiteSaveSlotKey(i)),
      },
      _runReceiptKey: '{}',
      _memoryKey: '{}',
      '$_progressKey.backup': reset,
      _progressKey: reset,
    });
  });

  Future<void> writeProgress(OculumLiteProgress progress) async {
    final key = _progressKey;
    final value = progress.encode();
    final current = await _readProgress();
    if (current.unreadable) throw StateError('Profilo illeggibile');
    if (current.valid == value && await _read(key) == value) return;
    if (current.valid case final previous?) {
      if (await _read('$key.backup') != previous) {
        await _replace('$key.backup', previous);
      }
    }
    await _replace(key, value);
  }

  String get _memoryKey => oculumProfiledStorageKey('oculum_rl_oracle_v1');

  String _oracleKey(int? slot) =>
      slot == null ? _memoryKey : _slotKey(slot, 'oracle');

  Future<Map<String, Object?>> _readOracle(int? slot) async {
    final raw = await _read(_oracleKey(slot));
    if (raw is! String || raw.isEmpty) return {};
    try {
      final value = jsonDecode(raw);
      return value is Map ? Map<String, Object?>.from(value) : {};
    } on FormatException {
      return {};
    }
  }

  Future<LiteRestMemory?> readRestMemory({int? slot}) async {
    final state = await _readOracle(slot);
    final memory = LiteRestMemory.read(state['memory']);
    if (memory == null) return null;
    final slots = slot == null
        ? await Future.wait(List.generate(oculumLiteSaveSlotCount, read))
        : [await read(slot)];
    if (slots.any((entry) => entry.save?.run.supply.carriedId == memory.id)) {
      await spendRestMemory(memory.id, slot: slot);
      return null;
    }
    return memory;
  }

  Future<void> saveRestMemory(
    LiteRestMemory memory, {
    int? slot,
    String? participantRunId,
  }) => _serializeSlotWrite(() async {
    if (!await _hasCoopBinding(participantRunId, slot)) return;
    final state = await _readOracle(slot);
    final used = (state['used'] is List ? state['used'] as List : const [])
        .whereType<String>()
        .toList();
    if (used.contains(memory.id) ||
        LiteRestMemory.read(state['memory'])?.id == memory.id)
      return;
    final previous = LiteRestMemory.read(state['memory']);
    if (previous != null) used.add(previous.id);
    await _replace(
      _oracleKey(slot),
      jsonEncode({
        'memory': memory.frame,
        'used': used.reversed.take(48).toList().reversed.toList(),
      }),
    );
  });

  Future<void> spendRestMemory(
    String id, {
    int? slot,
    String? participantRunId,
  }) => _serializeSlotWrite(() async {
    if (!await _hasCoopBinding(participantRunId, slot)) return;
    final state = await _readOracle(slot);
    if (LiteRestMemory.read(state['memory'])?.id != id) return;
    final used = {
      ...(state['used'] is List ? state['used'] as List : const [])
          .whereType<String>(),
      id,
    };
    await _replace(
      _oracleKey(slot),
      jsonEncode({
        'used': used.toList().reversed.take(48).toList().reversed.toList(),
      }),
    );
  });

  /// Commit the new snapshot only after keeping the previous readable copy.
  /// Legacy preferences remain a read-only migration source on native builds.
  Future<void> write(int index, String value) async {
    final key = oculumLiteSaveSlotKey(index);
    final primary = await _read(key);
    if (primary == value) return;
    final backup = await _read('$key.backup');
    final local = _readCopies(primary, backup);
    final deleted = primary == _deletedSlot || backup == _deletedSlot;
    final previous =
        local.encoded ??
        (_files == null || deleted ? null : _legacy(key).encoded);
    if (previous == null &&
        (local.unreadable ||
            (!deleted && _files != null && _legacy(key).unreadable))) {
      throw StateError('Le copie dello slot sono illeggibili');
    }
    if (previous != null && previous != backup) {
      await _replace('$key.backup', previous);
    }
    await _replace(key, value);
  }
}

class OculumLiteSaveSlot {
  const OculumLiteSaveSlot({
    required this.run,
    required this.name,
    required this.appearance,
    required this.attempt,
    required this.startingWeapon,
    required this.startingBiome,
  });

  final LiteRun run;
  final String name;
  final OculumLiteAppearance appearance;
  final int attempt;
  final LiteWeapon startingWeapon;
  final LiteBiome startingBiome;

  OculumLiteSaveSlot withAppearance(OculumLiteAppearance look) =>
      OculumLiteSaveSlot(
        run: run,
        name: name,
        appearance: look,
        attempt: attempt,
        startingWeapon: startingWeapon,
        startingBiome: startingBiome,
      );

  static OculumLiteSaveSlot decode(String source) {
    final data = jsonDecode(source) as Map<String, dynamic>;
    if (data['schema'] != 1) throw const FormatException('Versione ignota');
    final savedRun = data['run'] as Map<String, dynamic>;
    final rawLook = data['look'];
    final savedHero =
        LiteHero.values
            .where((hero) => hero.name == savedRun['hero'])
            .firstOrNull ??
        LiteHero.evasore;
    final look = rawLook is Map && rawLook.isNotEmpty
        ? OculumLiteAppearance.fromJson(rawLook)
        : oculumLiteDefaultAppearance(savedHero);
    if (savedRun['hero'] == LiteHero.duplicatore.name &&
        !savedRun.containsKey('customAttributes')) {
      final name = data['name'] as String;
      savedRun['customAttributes'] =
          (name.trim().isNotEmpty && name.trim() != 'Duplicatore') ||
          !look.sameAs(const OculumLiteAppearance(), includeInkFinish: false);
    }
    if (savedRun['hero'] == LiteHero.assassino.name &&
        !savedRun.containsKey('assassinTactical') &&
        look.inkFinish == LiteInkFinish.tattica) {
      savedRun['assassinTactical'] = true;
    }
    final run = LiteRun.fromJson(savedRun);
    final slotLook = run.assassinTactical
        ? look.copyWith(inkFinish: LiteInkFinish.tattica)
        : look.inkFinish == LiteInkFinish.tattica
        ? look.copyWith(inkFinish: LiteInkFinish.canonica)
        : look;
    final startedWith = LiteWeapon.values
        .where((item) => item.name == data['startingWeapon'])
        .firstOrNull;
    final startingBiome = data['startingBiome'] ?? savedRun['startingBiome'];
    return OculumLiteSaveSlot(
      run: run,
      name: data['name'] as String,
      attempt: data['attempt'] as int,
      startingWeapon: run.hero == LiteHero.assassino
          ? run.hero.startingWeapon(
              startedWith ?? run.weapon,
              assassinTactical: run.assassinTactical,
            )
          : startedWith ?? run.weapon,
      startingBiome:
          LiteBiome.values
              .where((item) => item.name == startingBiome)
              .firstOrNull ??
          run.biome,
      appearance: slotLook,
    );
  }

  String encode() => jsonEncode({
    'schema': 1,
    'name': name,
    'attempt': attempt,
    'startingWeapon': startingWeapon.name,
    'startingBiome': startingBiome.name,
    'run': run.toJson(),
    'look': appearance.toJson(),
  });
}
