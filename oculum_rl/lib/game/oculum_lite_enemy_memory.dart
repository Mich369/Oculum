part of 'oculum_lite_run.dart';

enum LiteObservedTactic { ambush, melee, ranged, stareyes }

class _LiteEnemyMemory {
  final _records =
      <
        (String, String, LiteObservedTactic),
        ({int count, int recent, String room})
      >{};

  int count(
    String species,
    String player,
    LiteObservedTactic tactic,
    String room,
  ) {
    final memory = _records[(species, player, tactic)];
    return memory == null
        ? 0
        : memory.count - (memory.room == room ? memory.recent : 0);
  }

  void learn(
    String species,
    String player,
    LiteObservedTactic tactic,
    String room,
  ) {
    final key = (species, player, tactic);
    final memory = _records[key];
    if ((memory?.count ?? 0) >= 6) return;
    if (_records.length >= 768 && memory == null) {
      _records.remove(_records.keys.first);
    }
    _records[key] = (
      count: (memory?.count ?? 0) + 1,
      recent: (memory?.room == room ? memory!.recent : 0) + 1,
      room: room,
    );
  }

  List<List<Object>> get frame => [
    for (final entry in _records.entries)
      [
        entry.key.$1,
        entry.key.$2,
        entry.key.$3.name,
        entry.value.count,
        entry.value.recent,
        entry.value.room,
      ],
  ];

  void restore(Object? data) {
    for (final item in _list(data).take(768)) {
      if (item
          case [
            final String species,
            final String owner,
            final String tactic,
            final int count,
            final int recent,
            final String room,
          ]
          when species.isNotEmpty &&
              species.length <= 100 &&
              owner.length <= 128 &&
              room.length <= 180) {
        final style = LiteObservedTactic.values
            .where((value) => value.name == tactic)
            .firstOrNull;
        if (style == null ||
            count <= 0 ||
            count > 6 ||
            recent <= 0 ||
            recent > count) {
          continue;
        }
        _records[(species, owner, style)] = (
          count: count,
          recent: recent,
          room: room,
        );
      }
    }
  }
}

extension LiteAdaptiveEnemies on LiteRun {
  /// Only the local solo entry point enrolls a new attempt.
  void startEnemyMemory(LiteEnemyMemoryCheckpoint? checkpoint) {
    if (checkpoint == null ||
        !_ownsEnemyMemory(checkpoint) ||
        time != 0 ||
        _enemyMemory._records.isNotEmpty ||
        _enemyMemoryCheckpoint != null) {
      return;
    }
    _enemyMemory.restore(checkpoint._initial);
    _enemyMemoryCheckpoint = checkpoint;
  }

  bool _ownsEnemyMemory(LiteEnemyMemoryCheckpoint checkpoint) =>
      playerCount == 1 &&
      progressId == checkpoint.runId &&
      difficulty == checkpoint.difficulty &&
      LiteEnemyMemoryArchive.supports(difficulty);

  Map<String, Object?>? get enemyMemoryCheckpoint =>
      _enemyMemoryCheckpoint?.toJson();

  String _memorySpecies(LiteEnemy enemy) =>
      secretEnemyId(enemy) ?? enemy.errato?.name ?? enemy.kind.name;

  String? _memoryAccount(int actor) =>
      actor == 0 ? _LiteAssassinStealth.host : _coopFighterById(actor)?.account;

  String _memoryRoom(LiteEnemy enemy) {
    final sector = floorSectorAt(enemy.guard?.post ?? enemy.position);
    return '${inputArena}|${sector?.name ?? "stanza"}';
  }

  int enemyLearnedTactics(
    LiteEnemy enemy,
    int actor,
    LiteObservedTactic tactic,
  ) {
    final account = _memoryAccount(actor);
    return account == null
        ? 0
        : _enemyMemory.count(
            _memorySpecies(enemy),
            account,
            tactic,
            _memoryRoom(enemy),
          );
  }

  void _rememberEnemyDefeat(
    LiteEnemy enemy,
    int? actor,
    bool ambush,
    Point<double> origin,
  ) {
    if (actor == null ||
        enemy.kind.echo ||
        enemy.mirror != null ||
        enemy.kind == LiteEnemyKind.minionVeyrth) {
      return;
    }
    final tactic = ambush
        ? LiteObservedTactic.ambush
        : origin.distanceTo(enemy.position) > 4
        ? LiteObservedTactic.ranged
        : LiteObservedTactic.melee;
    _learnEnemyTactic(enemy, actor, tactic);
  }

  void _learnEnemyTactic(
    LiteEnemy enemy,
    int actor,
    LiteObservedTactic tactic,
  ) {
    final account = _memoryAccount(actor);
    if (account == null) return;
    final species = _memorySpecies(enemy);
    if (actor == 0 && _enemyMemoryCheckpoint != null) {
      // The weapon-specific observation complements the general defeat.
      final event = '${inputArena}|${enemy.id}';
      _enemyMemoryCheckpoint!._learn(
        tactic == LiteObservedTactic.stareyes ? '$event|stareyes' : event,
        species,
        tactic,
      );
    }
    _enemyMemory.learn(species, account, tactic, _memoryRoom(enemy));
  }

  int _learnedCombatStyle(LiteEnemy enemy, LiteObservedTactic tactic) {
    final target = enemy.guard?._attackSubject;
    return target == null ? 0 : enemyLearnedTactics(enemy, target, tactic);
  }

  void _lookForRememberedAmbush(LiteEnemy enemy, LiteGuard guard) {
    if (guard.mode != LiteGuardMode.ronda ||
        guard._seenHumans != 0 ||
        guard.target != null && guard.target != guard.post ||
        time < guard._memorySearchAt) {
      return;
    }
    var severity = 0;
    for (final actor in _humanEyes) {
      if (!actor.active) continue;
      severity = max(
        severity,
        enemyLearnedTactics(enemy, actor.id, LiteObservedTactic.ambush),
      );
    }
    if (severity <= 0) return;
    guard._memorySearchAt =
        time + max(3, 7.2 - severity * .6) + (enemy.id % 7) * .22;
    final side = guard._memorySearchSide++ % 2 == 0 ? 1.0 : -1.0;
    final from = enemy.position;
    final currentPatch = bushAt(from);
    LiteBush? suspicious;
    var reach = 8.5;
    for (final bush in concealmentBushes) {
      final distance = from.distanceTo(bush.center);
      if (distance < 1.6 ||
          distance >= reach ||
          currentPatch == bush.id ||
          guard._lastMemoryBush == bush.id ||
          inExplorationAtrium(bush.center) ||
          _blocked(bush.center, enemy.radius) ||
          !_doorlineOfPatrol(from, bush.center)) {
        continue;
      }
      reach = distance;
      suspicious = bush;
    }
    if (suspicious case final bush?) {
      guard._lastMemoryBush = bush.id;
      _rallyGuard(enemy, bush.center, LiteGuardMode.indaga);
    } else {
      final rotated = Point(-guard.facing.y * side, guard.facing.x * side);
      final look = LiteRun._unit(guard.facing * .35 + rotated);
      final sideStep = from + look * 2.6;
      guard.facing = look;
      if (!_blocked(sideStep, enemy.radius) &&
          !inExplorationAtrium(sideStep) &&
          _doorlineOfPatrol(from, sideStep)) {
        _rallyGuard(enemy, sideStep, LiteGuardMode.indaga);
      }
    }
  }

  bool _doorlineOfPatrol(Point<double> from, Point<double> to) {
    if (_lineBlocked(from, to)) return false;
    if (!usesSuspendedFloor) return true;
    final steps = max(1, (from.distanceTo(to) / .55).ceil());
    for (var i = 0; i <= steps; i++) {
      final point = from + (to - from) * (i / steps);
      if (!suspendedPlatforms.any((platform) => platform.contains(point))) {
        return false;
      }
    }
    return true;
  }
}
