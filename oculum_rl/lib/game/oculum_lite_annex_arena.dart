part of 'oculum_lite_run.dart';

enum LiteAnnexArenaPhase { hidden, guarded, ready, fighting, cleared }

class _LiteAnnexArenaState {
  _LiteAnnexArenaState(this.room);

  final String room;
  var phase = LiteAnnexArenaPhase.hidden;
  final guardians = <int>{};
  final fighters = <int>{};
  final focus = <int, String>{};
  int wave = 0;
  double? nextAt;

  Map<String, Object> get frame => {
    'room': room,
    'phase': phase.name,
    'guardians': guardians.toList(),
    'fighters': fighters.toList(),
    'wave': wave,
    'nextAt': ?nextAt,
    if (focus.isNotEmpty)
      'focus': {for (final entry in focus.entries) '${entry.key}': entry.value},
  };

  static _LiteAnnexArenaState? read(Object? data, String room) {
    if (data is! Map || data['room'] != room) return null;
    final phase = LiteAnnexArenaPhase.values
        .where((phase) => phase.name == data['phase'])
        .firstOrNull;
    if (phase == null) return null;
    final state = _LiteAnnexArenaState(room)
      ..phase = phase
      ..guardians.addAll(_list(data['guardians']).whereType<int>())
      ..fighters.addAll(_list(data['fighters']).whereType<int>());
    state.wave = _int(
      data['wave'],
      phase == LiteAnnexArenaPhase.fighting ? 1 : 0,
    ).clamp(0, _annexRounds.length);
    if (phase == LiteAnnexArenaPhase.fighting && state.wave == 0) {
      state.wave = 1;
    }
    if (data['nextAt'] case final num value when value.isFinite && value >= 0) {
      state.nextAt = value.toDouble();
    }
    if (data['focus'] case final Map targets) {
      for (final entry in targets.entries) {
        final id = entry.key is String
            ? int.tryParse(entry.key as String)
            : null;
        if (id != null &&
            state.fighters.contains(id) &&
            entry.value is String) {
          state.focus[id] = entry.value as String;
        }
      }
    }
    return state;
  }
}

extension LiteAnnexArena on LiteRun {
  static const label = 'Arena del Deposito del fango';
  static const _gateReach = 1.65;

  LiteExpansionArena? get annexArena {
    if (!_canUseExpansionArena ||
        !hasFloorWings ||
        biome != LiteBiome.campo ||
        stage != 0) {
      return null;
    }
    final annex = _floorWingRooms.last;
    final center = _floorWingCenter(annex);
    final above = center.y < height / 2;
    final threshold = above ? annex.bottom : annex.top;
    final sign = above ? -1.0 : 1.0;
    return LiteExpansionArena(
      id: '$inputArena:arena-deposito-fango',
      topLeft: Point(
        annex.left + 1.3,
        above ? annex.top + 1.1 : threshold + 4.1,
      ),
      bottomRight: Point(
        annex.right - 1.3,
        above ? threshold - 4.1 : annex.bottom - 1.1,
      ),
      entry: Point(center.x, threshold + sign * 5.2),
      exit: Point(center.x, threshold + sign * 1.69),
    );
  }

  LiteAnnexArenaPhase get annexArenaPhase => _annexArena?.room == inputArena
      ? _annexArena!.phase
      : LiteAnnexArenaPhase.hidden;

  int get annexArenaWave =>
      _annexArena?.room == inputArena ? _annexArena!.wave : 0;

  bool _isAnnexArenaEnemy(LiteEnemy enemy) {
    final state = _annexArena;
    return state != null &&
        state.room == inputArena &&
        (state.guardians.contains(enemy.id) ||
            state.fighters.contains(enemy.id));
  }

  LiteFloorLandmark? get _annexArenaLandmark {
    final arena = annexArena;
    if (arena == null || annexArenaPhase == LiteAnnexArenaPhase.hidden) {
      return null;
    }
    return (site: LiteFloorSite.arena, label: label, position: arena.exit);
  }

  bool canUseAnnexArenaGate([LiteCoopFighter? fighter]) {
    final arena = annexArena;
    return arena != null &&
        (annexArenaPhase == LiteAnnexArenaPhase.ready ||
            annexArenaPhase == LiteAnnexArenaPhase.fighting) &&
        !(fighter == null ? hostDown : fighter.hp <= 0 || !fighter.connected) &&
        !expansionArenaDefeated(arena.id, fighter: fighter) &&
        !expansionArenaHasEntrant(arena.id, fighter: fighter) &&
        (fighter?.position ?? position).distanceTo(arena.exit) < _gateReach;
  }

  bool _useAnnexArenaGate(LiteCoopFighter? fighter) {
    if (!canUseAnnexArenaGate(fighter)) return false;
    final arena = annexArena!;
    if (!enterExpansionArena(arena, fighter: fighter)) return false;
    final state = _annexArena!;
    if (state.phase == LiteAnnexArenaPhase.ready) {
      state.phase = LiteAnnexArenaPhase.fighting;
      _startAnnexWave(arena, state, 1);
    }
    return true;
  }

  void _tickAnnexArena() {
    final arena = annexArena;
    if (arena == null) return;
    final state = _annexArena?.room == inputArena
        ? _annexArena!
        : _annexArena = _LiteAnnexArenaState(inputArena);
    _expansionArenas.putIfAbsent(
      arena.id,
      () => _LiteExpansionArenaState(arena, inputArena),
    );
    bool living(Set<int> group) =>
        enemies.any((enemy) => enemy.hp > 0 && group.contains(enemy.id));
    switch (state.phase) {
      case LiteAnnexArenaPhase.hidden:
        if (!_annexActors(
          arena,
          guard: true,
        ).any((actor) => actor.at.distanceTo(arena.exit) < _gateReach + .65)) {
          return;
        }
        state.phase = LiteAnnexArenaPhase.guarded;
        for (final (index, dx) in [-4.25, 4.25].indexed) {
          final guardian = _spawnEnemy(
            LiteEnemyKind.scostubandito,
            arena.exit + Point(dx, 0),
            alternateLivery: false,
          );
          guardian
            .._maxHp *= 2
            ..hp = guardian.maxHp
            ..guard = null
            ..cooldown = .45 + index * .35
            ..combatCycle = index;
          state.guardians.add(guardian.id);
        }
        message = '$label · Abbatti le due guardie del varco.';
      case LiteAnnexArenaPhase.guarded:
        if (living(state.guardians)) return;
        state.phase = LiteAnnexArenaPhase.ready;
        message = '$label · Varco aperto. Premi R per entrare.';
      case LiteAnnexArenaPhase.fighting:
        if (living(state.fighters) ||
            _annexActors(arena, guard: false).isEmpty) {
          return;
        }
        if (state.wave < _annexRounds.length) {
          final start = state.nextAt ??= time + .9;
          if (time >= start) _startAnnexWave(arena, state, state.wave + 1);
          return;
        }
        for (final (fighter: fighter, at: _) in _annexActors(arena, guard: false)) {
          achievements.add(
            fighter == null
                ? LiteRun.heroUnlockKey(LiteHero.hires)
                : _hiresUnlockFor(fighter.account),
          );
        }
        state.phase = LiteAnnexArenaPhase.cleared;
        _awardCombatZoneDust('annex/${arena.id}');
        leaveExpansionArena(arena.id);
        for (final fighter in coopFighters) {
          leaveExpansionArena(arena.id, fighter: fighter);
        }
        message = '$label · Incontro completato.';
      case LiteAnnexArenaPhase.ready || LiteAnnexArenaPhase.cleared:
        break;
    }
  }

  Iterable<({LiteCoopFighter? fighter, Point<double> at})> _annexActors(
    LiteExpansionArena arena, {
    required bool guard,
  }) sync* {
    bool participant(Point<double> at, LiteCoopFighter? fighter) => guard
        ? !arena.contains(at) && at.distanceTo(arena.exit) < 9.0
        : arena.contains(at) &&
              expansionArenaHasEntrant(arena.id, fighter: fighter);
    if (!hostDown && hp > 0 && participant(position, null)) {
      yield (fighter: null, at: position);
    }
    for (final fighter in coopFighters) {
      if (fighter.connected &&
          fighter.hp > 0 &&
          participant(fighter.position, fighter)) {
        yield (fighter: fighter, at: fighter.position);
      }
    }
  }

  bool _tickAnnexArenaEnemy(LiteEnemy enemy, double elapsed) {
    final state = _annexArena;
    if (state == null) return false;
    final guard = state.guardians.contains(enemy.id);
    if (!guard && !state.fighters.contains(enemy.id)) return false;
    final arena = annexArena;
    if (arena == null || state.room != inputArena) return false;

    final actors = _annexTargets(arena, state, enemy, guard: guard).toList();
    final tactic = _annexTactic(enemy, state, guard: guard);
    final target = enemy.attackTarget;
    if (enemy.windup > 0 && target != null) {
      enemy.windup = max(0, enemy.windup - elapsed);
      if (enemy.windup > 0) return true;
      final cue = _annexAttackCue(enemy, target, tactic);
      final damage =
          enemy.attackDamage *
          difficulty.enemyStrength *
          _seedEnemyScale *
          (guard ? 1 : 1 + .045 * (state.wave - 1));
      for (final actor in actors) {
        if ((actor.at == enemy.position || cue.covers(actor.at)) &&
            !_lineBlocked(enemy.position, actor.at)) {
          if (actor.rival case final rival?) {
            _hitAnnexRival(rival, damage);
          } else if (actor.guest case final other?) {
            _hitAlly(other, damage);
          } else {
            _damagePlayer(damage);
          }
        }
      }
      enemy
        .._strikePose = .24
        ..cooldown = tactic.recovery
        ..combatCycle = enemy.combatCycle + 1;
      return true;
    }

    enemy.cooldown = max(0, enemy.cooldown - elapsed);
    final visible = !guard && state.wave == _annexRounds.length
        ? _annexFinalTarget(arena, state, enemy, actors, tactic)?.at
        : _nearestVisibleAnnexActor(enemy, actors);
    enemy.attackTarget = visible;
    if (visible == null) return true;
    final distance = visible.distanceTo(enemy.position);
    final retreat = distance < tactic.minimum;
    if (distance <= tactic.radius * .9 && !retreat) {
      if (enemy.cooldown <= 0) enemy.windup = tactic.windup;
      return true;
    }
    final direction = LiteRun._unit(visible - enemy.position);
    final next = _move(
      enemy.position,
      direction * (elapsed * enemy.kind.speed * (retreat ? -.80 : 1)),
      enemy.radius,
    );
    if (next != enemy.position && arena.contains(next) == !guard) {
      enemy.position = next;
    } else if (retreat && enemy.cooldown <= 0) {
      enemy.windup = tactic.windup;
    }
    return true;
  }

  LiteSecretCue? annexArenaWarning(LiteEnemy enemy) {
    final state = _annexArena;
    final target = enemy.attackTarget;
    if (state == null ||
        state.room != inputArena ||
        target == null ||
        enemy.hp <= 0 ||
        enemy.windup <= 0 ||
        enemy.stunned > 0) {
      return null;
    }
    final guard = state.guardians.contains(enemy.id);
    return guard || state.fighters.contains(enemy.id)
        ? _annexAttackCue(
            enemy,
            target,
            _annexTactic(enemy, state, guard: guard),
          )
        : null;
  }

  _AnnexTactic _annexTactic(
    LiteEnemy enemy,
    _LiteAnnexArenaState state, {
    required bool guard,
  }) => !guard
      ? _annexRole(state, enemy).$2
      : enemy.combatCycle.isOdd
      ? _AnnexTactic.guardSlam
      : _AnnexTactic.guardSweep;

  LiteSecretCue _annexAttackCue(
    LiteEnemy enemy,
    Point<double> target,
    _AnnexTactic tactic,
  ) => LiteSecretCue._(
    'annex-${tactic.name}',
    tactic.label,
    tactic.shape,
    enemy.position,
    tactic.shape == 'circle' || tactic.shape == 'ring'
        ? enemy.position
        : target,
    tactic.radius,
    tactic.width,
    tactic.span,
    enemy.windup,
    tactic.windup,
  );

  Point<double>? _nearestVisibleAnnexActor(
    LiteEnemy enemy,
    List<_AnnexTarget> actors,
  ) {
    Point<double>? visible;
    var closest = double.infinity;
    for (final actor in actors) {
      if (!_annexVisible(enemy, actor)) continue;
      final distance = enemy.position.distanceTo(actor.at);
      if (distance < closest) {
        closest = distance;
        visible = actor.at;
      }
    }
    return visible;
  }
}
