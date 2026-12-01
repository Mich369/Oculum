part of 'oculum_lite_run.dart';

typedef _LiteMemoryPattern = (String, LiteObservedTactic);

/// One local archive for a profile, slot, character and difficulty.
class LiteEnemyMemoryArchive {
  LiteEnemyMemoryArchive(this.scope);

  static const rules = 1;
  static const _recordLimit = 768;
  static const _weightLimit = 6;
  static const _idleAttemptsBeforeDecay = 3;

  final String scope;
  int _generation = 0;
  String? _runId;
  final _patterns = <_LiteMemoryPattern, ({int weight, int seen})>{};
  final _credited = <String>{};

  static bool supports(LiteDifficulty difficulty) =>
      difficulty == LiteDifficulty.difficile ||
      difficulty == LiteDifficulty.oculum;

  LiteEnemyMemoryCheckpoint start(String runId, LiteDifficulty difficulty) =>
      LiteEnemyMemoryCheckpoint._(scope, runId, difficulty, _generation + 1, [
        for (final entry in _patterns.entries)
          if (entry.value.weight > _decayAt(entry.value.seen))
            [
              entry.key.$1,
              _LiteAssassinStealth.host,
              entry.key.$2.name,
              entry.value.weight - _decayAt(entry.value.seen),
              entry.value.weight - _decayAt(entry.value.seen),
              '',
            ],
      ]);

  int _decayAt(int seen) =>
      _generation + 1 - seen >= _idleAttemptsBeforeDecay ? 1 : 0;

  bool reconcile(LiteEnemyMemoryCheckpoint checkpoint) {
    if (checkpoint.scope != scope ||
        !supports(checkpoint.difficulty) ||
        checkpoint.generation < _generation ||
        checkpoint.generation > _generation + 1 ||
        (checkpoint.generation == _generation && checkpoint.runId != _runId)) {
      return false;
    }
    final fresh = checkpoint.generation > _generation;
    if (fresh) {
      final keys = _patterns.keys.toList();
      for (final key in keys) {
        final state = _patterns[key]!;
        final weight = state.weight - _decayAt(state.seen);
        if (weight <= 0) {
          _patterns.remove(key);
        } else {
          _patterns[key] = (weight: weight, seen: state.seen);
        }
      }
      _generation = checkpoint.generation;
      _runId = checkpoint.runId;
      _credited.clear();
    }
    var changed = fresh;
    for (final entry in checkpoint._observed.entries) {
      if (_credited.length >= _recordLimit || !_credited.add(entry.key)) {
        continue;
      }
      final previous = _patterns[entry.value];
      if (previous == null && _patterns.length >= _recordLimit) {
        _patterns.remove(_patterns.keys.first);
      }
      _patterns[entry.value] = (
        weight: min(_weightLimit, (previous?.weight ?? 0) + 1),
        seen: _generation,
      );
      changed = true;
    }
    return changed;
  }

  Map<String, Object?> toJson() => {
    'rules': rules,
    'scope': scope,
    'generation': _generation,
    'runId': _runId,
    'patterns': [
      for (final entry in _patterns.entries)
        [entry.key.$1, entry.key.$2.name, entry.value.weight, entry.value.seen],
    ],
    'credited': _credited.toList(),
  };

  static LiteEnemyMemoryArchive read(String scope, Object? source) {
    if (source == null) return LiteEnemyMemoryArchive(scope);
    if (source
        case {
          'rules': rules,
          'scope': final String stored,
          'generation': final int generation,
          'runId': final String runId,
          'patterns': final List patterns,
          'credited': final List credited,
        }
        when stored == scope && generation > 0 && runId.isNotEmpty) {
      final archive = LiteEnemyMemoryArchive(scope)
        .._generation = generation
        .._runId = runId;
      for (final record in patterns.take(_recordLimit)) {
        if (record
            case [
              final String species,
              final String tactic,
              final int weight,
              final int seen,
            ]
            when species.isNotEmpty &&
                species.length <= 100 &&
                weight > 0 &&
                weight <= _weightLimit &&
                seen > 0 &&
                seen <= generation) {
          final style = _readObservedTactic(tactic);
          if (style != null) {
            archive._patterns[(species, style)] = (weight: weight, seen: seen);
          }
        }
      }
      archive._credited.addAll(credited.whereType<String>().take(_recordLimit));
      return archive;
    }
    throw const FormatException('Archivio IA non riconosciuto');
  }
}

LiteObservedTactic? _readObservedTactic(String name) =>
    LiteObservedTactic.values.where((style) => style.name == name).firstOrNull;

/// Cumulative observations from an attempt, plus its initial memory snapshot.
class LiteEnemyMemoryCheckpoint {
  LiteEnemyMemoryCheckpoint._(
    this.scope,
    this.runId,
    this.difficulty,
    this.generation,
    this._initial,
  );

  final String scope, runId;
  final LiteDifficulty difficulty;
  final int generation;
  final List<List<Object>> _initial;
  final _observed = <String, _LiteMemoryPattern>{};

  void _learn(String event, String species, LiteObservedTactic tactic) {
    if (_observed.length < LiteEnemyMemoryArchive._recordLimit) {
      _observed.putIfAbsent(event, () => (species, tactic));
    }
  }

  Map<String, Object?> toJson() => {
    'rules': LiteEnemyMemoryArchive.rules,
    'scope': scope,
    'runId': runId,
    'difficulty': difficulty.name,
    'generation': generation,
    'initial': [for (final row in _initial) row.toList()],
    'observed': [
      for (final entry in _observed.entries)
        [entry.key, entry.value.$1, entry.value.$2.name],
    ],
  };

  static LiteEnemyMemoryCheckpoint? read(Object? frame) {
    if (frame
        case {
          'rules': LiteEnemyMemoryArchive.rules,
          'scope': final String scope,
          'runId': final String runId,
          'difficulty': final String difficulty,
          'generation': final int generation,
          'initial': final List initial,
          'observed': final List observed,
        }
        when scope.isNotEmpty &&
            scope.length <= 240 &&
            runId.isNotEmpty &&
            runId.length <= 128 &&
            generation > 0) {
      final mode = LiteDifficulty.values
          .where((entry) => entry.name == difficulty)
          .firstOrNull;
      if (mode == null || !LiteEnemyMemoryArchive.supports(mode)) return null;
      final initialMemory = _LiteEnemyMemory()..restore(initial);
      final checkpoint = LiteEnemyMemoryCheckpoint._(
        scope,
        runId,
        mode,
        generation,
        initialMemory.frame,
      );
      for (final record in observed.take(LiteEnemyMemoryArchive._recordLimit)) {
        if (record
            case [final String event, final String species, final String kind]
            when event.isNotEmpty &&
                event.length <= 240 &&
                species.isNotEmpty &&
                species.length <= 100) {
          final style = _readObservedTactic(kind);
          if (style != null) checkpoint._learn(event, species, style);
        }
      }
      return checkpoint;
    }
    return null;
  }
}
