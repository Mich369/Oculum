part of 'oculum_lite_run.dart';

const _possessionTaps = 6;
const _possessionEliteLife = .25;
const _possessionLifePerSecond = 1.0;
const _possessionRecoveryFraction = .25;
const _possessionTapGap = .55;
const _possessionTimingPeriod = .72;
const _possessionWindowStart = .33;
const _possessionWindowEnd = .67;

class LiteGhostPossessionStatus {
  const LiteGhostPossessionStatus._(
    this.targetId,
    this.targetName,
    this.taps,
    this.timed,
    this.cursor,
    this.bodyLife,
    this.bodyMaxLife,
    this.bodyStabilized,
  );

  final int targetId;
  final String targetName;
  final int taps;
  final bool timed;
  final double cursor;
  final double bodyLife;
  final double bodyMaxLife;
  final bool bodyStabilized;

  int get requiredTaps => _possessionTaps;
  bool get controlling => taps == _possessionTaps;
  double get windowStart => _possessionWindowStart;
  double get windowEnd => _possessionWindowEnd;
}

class _LiteGhostPossession {
  _LiteGhostPossession(this.arena, this.targetId, this.timed);

  String arena;
  final int targetId;
  LiteEnemy? body;
  String? name;
  String? secretId;
  double dashTime = 0;
  double dashCooldown = 0;
  Point<double> dashAxis = const Point(0, 0);
  final bool timed;
  int taps = 1;
  int? rapidAttempt;
  double elapsed = 0;
  double recovery = 0;
  double talentRecovery = 0;
  double lifeLostToHits = 0;
  bool stabilized = false;

  bool get controlling => taps == _possessionTaps;
  double get deadline => timed ? _possessionTimingPeriod : _possessionTapGap;
  double get cursor => (elapsed / deadline).clamp(0, 1);

  List<Object> frame(int actor) => [
    actor,
    arena,
    targetId,
    timed,
    taps,
    elapsed,
    recovery,
    talentRecovery,
    lifeLostToHits,
    stabilized,
    if (body case final owned?) owned._json(includeEffects: true),
    if (body != null) name ?? '',
    if (body != null) secretId ?? '',
  ];
}

extension LiteGhostPossession on LiteRun {
  static const rapidTapGap = _possessionTapGap;
  static const requiredTapCount = _possessionTaps;

  bool _ghostCanPossess(LiteCoopFighter? fighter) =>
      !shopOpen &&
      _tctMatch == null &&
      (fighter == null ||
          !fighter.hired &&
              fighter.connected &&
              identical(_coopFighterById(fighter.id), fighter)) &&
      isGhost(fighter);

  LiteEnemy? _possessionBody(_LiteGhostPossession state) {
    if (state.body case final body?) return body.hp > 0 ? body : null;
    if (state.arena != inputArena) return null;
    return enemies
        .where((enemy) => enemy.id == state.targetId && enemy.hp > 0)
        .firstOrNull;
  }

  bool hasControlledGhostBody([LiteCoopFighter? fighter]) =>
      _controlledGhostBody(fighter?.id ?? 0) != null;

  bool canActAsFighter([LiteCoopFighter? fighter]) =>
      (fighter?.hp ?? hp) > 0 || hasControlledGhostBody(fighter);

  bool canUseGhostBodyRest([LiteCoopFighter? fighter]) =>
      hasControlledGhostBody(fighter) &&
      (canOpenFloorChest(fighter) ||
          canUseRest(fighter) ||
          canUseFieldEvent(fighter));

  bool dashGhostBody(Point<double> target, [LiteCoopFighter? fighter]) {
    final state = _validPossession(fighter?.id ?? 0);
    final body = state?.body;
    if (state == null || body == null || shopOpen ||
        body.conditions.frozen || body.stunned > 0 || state.dashCooldown > 0) {
      return false;
    }
    final axis = LiteRun._unit(target - body.position);
    if (axis.magnitude == 0) return false;
    state
      ..dashTime = .22
      ..dashCooldown = 1.05
      ..dashAxis = axis;
    return true;
  }

  void setGhostBodyBlock(bool held, [LiteCoopFighter? fighter]) {
    final body = _controlledGhostBody(fighter?.id ?? 0);
    if (body != null) {
      body._activeGuard.held =
          held && body.stunned <= 0 && !body.conditions.frozen && !shopOpen;
    }
  }

  Iterable<LiteEnemy> get visibleFightBodies sync* {
    yield* enemies;
    for (final state in _ghostPossessions.values) {
      if (state.body case final body? when body.hp > 0) yield body;
    }
  }

  String? controlledGhostBodySecretId(LiteEnemy body) {
    final controller = ghostControllerOf(body);
    return controller == null ? null : _ghostPossessions[controller]?.secretId;
  }

  _LiteGhostPossession? _validPossession(int actor) {
    final state = _ghostPossessions[actor];
    return state != null && _possessionBody(state) != null ? state : null;
  }

  int? ghostControllerOf(LiteEnemy enemy) {
    if (enemy.hp <= 0) return null;
    for (final entry in _ghostPossessions.entries) {
      final state = entry.value;
      if (state.controlling && identical(state.body, enemy)) {
        return entry.key;
      }
    }
    return null;
  }

  bool isGhostPossessedBody(LiteEnemy enemy) =>
      ghostControllerOf(enemy) != null;

  LiteEnemy? _controlledGhostBody(int actor) {
    final state = _ghostPossessions[actor];
    return state == null || !state.controlling ? null : _possessionBody(state);
  }

  LiteGhostPossessionStatus? ghostPossessionStatus([LiteCoopFighter? fighter]) {
    if (!isGhost(fighter)) return null;
    final state = _validPossession(fighter?.id ?? 0);
    if (state == null) return null;
    final enemy = _possessionBody(state)!;
    return LiteGhostPossessionStatus._(
      enemy.id,
      state.name ?? enemy.name,
      state.taps,
      state.timed,
      state.cursor,
      enemy.hp,
      enemy.maxHp,
      state.stabilized,
    );
  }

  bool canTapGhostPossession([LiteCoopFighter? fighter]) =>
      _ghostCanPossess(fighter) &&
      (_validPossession(fighter?.id ?? 0) != null ||
          _possessionCandidate(fighter) != null);

  int? quickGhostPossessionTarget(LiteCoopFighter fighter) {
    if (!_ghostCanPossess(fighter)) return null;
    final state = _validPossession(fighter.id);
    if (state?.controlling == true || state?.timed == true) return null;
    final body = state == null
        ? _possessionCandidate(fighter)
        : _possessionBody(state);
    if (body == null ||
        threatRankFor(body) != LiteThreatRank.normal ||
        _enemyIntangible(body) ||
        _ghostPossessionRestriction(body, fighter, showName: false) != null) {
      return null;
    }
    final origin = fighter.position;
    final near = body.closestHitboxPoint(origin);
    if (inExplorationAtrium(origin) ||
        near.distanceTo(origin) - body.hitboxRadius > 1.35 ||
        !_floorTrapSightClear(origin, near)) {
      return null;
    }
    return body.id;
  }

  void applyQuickGhostPossession(
    LiteCoopFighter fighter,
    int target,
    int attempt,
    int totalTaps,
  ) {
    if (attempt <= 0 ||
        totalTaps < 1 ||
        totalTaps > _possessionTaps ||
        quickGhostPossessionTarget(fighter) != target) {
      return;
    }
    final state = _validPossession(fighter.id);
    final previous = state?.rapidAttempt;
    if (previous != null && attempt < previous) return;
    final progress = state != null && previous == attempt
        ? state
        : _ghostPossessions[fighter.id] =
            _LiteGhostPossession(inputArena, target, false)..rapidAttempt = attempt;
    for (var tap = progress.taps; tap < totalTaps; tap++) {
      if (!tapGhostPossession(fighter)) break;
    }
  }

  bool canStabilizeGhostBody([LiteCoopFighter? fighter]) {
    if (!_ghostCanPossess(fighter) || !(fighter?.supply ?? supply).hasSoulEye) {
      return false;
    }
    final state = _validPossession(fighter?.id ?? 0);
    return state != null && state.controlling && !state.stabilized;
  }

  bool stabilizeGhostBody([LiteCoopFighter? fighter]) {
    if (!canStabilizeGhostBody(fighter)) return false;
    (fighter?.supply ?? supply)._spendSoulEye();
    _ghostPossessions[fighter?.id ?? 0]!.stabilized = true;
    if (fighter == null) message = 'Occhio dell’Anima consumato · Corpo stabilizzato.';
    return true;
  }

  int get soulEyeRevision => coopFighters.fold<int>(
    supply._soulEye.index,
    (revision, fighter) => revision + fighter.supply._soulEye.index,
  );

  Set<String> get ghostVictories => Set.unmodifiable(_ghostVictories);

  Set<String> ghostVictoriesFor([LiteCoopFighter? fighter]) => Set.unmodifiable(
    {..._ghostVictories, ...?_ghostProfileVictories[fighter?.id ?? 0]},
  );

  void restoreProfileGhostVictories(
    Iterable<String> keys, [
    LiteCoopFighter? fighter,
  ]) {
    final id = fighter?.id ?? 0;
    final history = keys.where(_validGhostVictoryKey).take(2048).toSet();
    if (history.isNotEmpty) _ghostProfileVictories[id] = history;
  }

  bool _validGhostVictoryKey(String key) {
    if (key.length > 150) return false;
    final separator = key.lastIndexOf(':');
    return separator > 0 &&
        LiteThreatRank.values.any(
          (rank) => key.substring(separator + 1) == rank.name,
        );
  }

  String _ghostVictoryKey(LiteEnemy enemy) {
    final variant = [
      if (isFloorMimic(enemy)) 'floorMimic' else _memorySpecies(enemy),
      if (enemy.banditWarden) 'warden',
      if (enemy.fiveFlames) 'fiveFlames',
      if (enemy.exalted) 'exalted',
      if (enemy.livery case final livery?) livery.name,
    ].join('.');
    return '$variant:${threatRankFor(enemy).name}';
  }

  bool _eligibleGhostSpecies(LiteEnemy enemy) =>
      !enemy.mirrorSummon && !enemy.kind.echo && !isCoopImpostor(enemy);

  bool _aerovyrNeedsRebirthBeforePossession(LiteEnemy enemy) =>
      enemy.kind == LiteEnemyKind.aerovyr &&
      (bossRushActive || inThirdAct && thirdRoom == LiteThirdAct.rooms.length) &&
      aerovyrPhase(enemy) < 3;

  void _recordGhostVictory(LiteEnemy enemy) {
    if (_eligibleGhostSpecies(enemy)) {
      _ghostVictories.add(_ghostVictoryKey(enemy));
    }
  }

  String? _ghostPossessionRestriction(
    LiteEnemy enemy,
    LiteCoopFighter? fighter, {
    required bool showName,
  }) {
    final key = _ghostVictoryKey(enemy);
    if (!_ghostVictories.contains(key) &&
        _ghostProfileVictories[fighter?.id ?? 0]?.contains(key) != true) {
      return showName
          ? 'Devi aver già sconfitto ${enemy.name}.'
          : 'Serve una vittoria precedente.';
    }
    if (_aerovyrNeedsRebirthBeforePossession(enemy)) {
      return 'Aerovyr si lascia possedere dalla terza fase.';
    }
    if (threatRankFor(enemy) != LiteThreatRank.normal &&
        enemy.hp >= enemy.maxHp * _possessionEliteLife) {
      return 'Riduci ${enemy.name} sotto il 25% di Vita.';
    }
    return null;
  }

  String? ghostPossessionBlockedReason([LiteCoopFighter? fighter]) {
    if (!_ghostCanPossess(fighter) ||
        _validPossession(fighter?.id ?? 0) != null) {
      return null;
    }
    if (_possessionCandidate(fighter) != null) return null;
    final nearby = _possessionCandidate(fighter, allowLocked: true);
    return nearby == null
        ? null
        : _ghostPossessionRestriction(nearby, fighter, showName: true);
  }

  LiteEnemy? _possessionCandidate(
    LiteCoopFighter? fighter, {
    bool allowLocked = false,
  }) {
    final origin = fighter?.position ?? position;
    if (inExplorationAtrium(origin)) return null;
    LiteEnemy? selected;
    var closest = double.infinity;
    for (final enemy in enemies) {
      if (enemy.hp <= 0 ||
          !_eligibleGhostSpecies(enemy) ||
          _enemyIntangible(enemy) ||
          _ghostPossessions.values.any(
            (state) => state.body == null &&
                state.arena == inputArena && state.targetId == enemy.id,
          )) {
        continue;
      }
      final near = enemy.closestHitboxPoint(origin);
      final distance = max(0.0, near.distanceTo(origin) - enemy.hitboxRadius);
      if (distance > 1.35 ||
          distance >= closest ||
          !_floorTrapSightClear(origin, near) ||
          !allowLocked &&
              _ghostPossessionRestriction(enemy, fighter, showName: false) !=
                  null) {
        continue;
      }
      selected = enemy;
      closest = distance;
    }
    return selected;
  }

  bool tapGhostPossession([LiteCoopFighter? fighter]) {
    if (!_ghostCanPossess(fighter)) return false;
    final actor = fighter?.id ?? 0;
    final state = _validPossession(actor);
    if (state == null) {
      final body = _possessionCandidate(fighter);
      if (body == null) return false;
      final timed = threatRankFor(body) != LiteThreatRank.normal;
      _ghostPossessions[actor] = _LiteGhostPossession(
        inputArena,
        body.id,
        timed,
      );
      if (timed) _placeGhostInBody(body, fighter);
      return true;
    }
    if (state.controlling) {
      _releaseGhostBody(actor);
      return true;
    }
    if (state.timed &&
        (state.cursor < _possessionWindowStart ||
            state.cursor > _possessionWindowEnd)) {
      _releaseGhostBody(actor);
      return true;
    }
    final body = _possessionBody(state)!;
    if (_ghostPossessionRestriction(body, fighter, showName: false) != null) {
      _releaseGhostBody(actor);
      return true;
    }
    state
      ..taps += 1
      ..elapsed = 0;
    if (state.controlling) {
      _claimGhostBody(state, body);
      _placeGhostInBody(body, fighter);
    }
    return true;
  }

  void _claimGhostBody(_LiteGhostPossession state, LiteEnemy body) {
    final rank = threatRankFor(body);
    state
      ..body = body
      ..name = body.name
      ..secretId = secretEnemyId(body);
    _cancelGhostBodyAttack(body);
    if (body.kind == LiteEnemyKind.veyrth) _stopVeyrthBeam(body);
    if (body.kind == LiteEnemyKind.baghest) _redGrips.clear();
    // This foe leaves the encounter as soon as the ghost owns its body.
    // A later body defeat must not grant the enemy loot or encounter credit again.
    enemies.remove(body);
    if (_resolveThirdSideGuard(body)) return;
    _recordFloorWingDefeat(body);
    _recordPosteaGuardDefeat(body);
    if (body.banditWarden) _banditEscapeDefeat(body);
    if (rank == LiteThreatRank.elite || rank == LiteThreatRank.miniBoss) {
      eliteDefeated = true;
      _progressQuest(2);
    }
    if (isFinalFloor &&
        (body.kind == LiteEnemyKind.veyrth ||
         body.kind == LiteEnemyKind.arconte)) {
      _finalBossDefeated = true;
    }
  }

  void _placeGhostInBody(LiteEnemy enemy, LiteCoopFighter? fighter) {
    if (fighter == null) {
      position = enemy.position;
    } else {
      fighter.position = enemy.position;
    }
  }

  void _cancelGhostBodyAttack(LiteEnemy enemy) {
    enemy
      ..windup = 0
      ..attackTarget = null
      .._tacticalDash = null
      ..chamberWarning = null
      ..preparingBeam = false
      ..archonAttack = null
      .._openQueued = null
      .._megaPolloCue = null
      .._scientistCue = null
      .._scientistHealRemaining = 0
      .._stormPattern = null;
    enemy._activeGuard.held = false;
    enemy.mirror?.chargingVerdict = false;
    _activePosteaOrganization?.guards[enemy.id]?.stop();
    _secretMoves.remove(enemy.id);
    _secretMoveRound.remove(enemy.id);
  }

  void _releaseGhostBody(int actor) {
    final state = _ghostPossessions.remove(actor);
    if (state == null || !state.controlling) return;
    if (state.body case final body?) {
      _cancelGhostBodyAttack(body);
    }
  }

  void _finishPossessionFromBodyDefeat(int actor) {
    final state = _ghostPossessions[actor];
    if (state == null || !state.controlling) return;
    _releaseGhostBody(actor);
    final ghost = _ghosts[actor];
    if (ghost == null) return;
    ghost.damageTaken = max(
      0.0,
      ghost.damageTaken - state.lifeLostToHits * _possessionRecoveryFraction,
    );
    if (actor == 0) {
      message = 'Il corpo ha ceduto. Sei tornato fantasma.';
    }
  }

  bool _routeDamageToGhostBody(
    double damage,
    LiteCoopFighter? fighter, {
    required List<LiteCondition> hitConditions,
  }) {
    final actor = fighter?.id ?? 0;
    final state = _validPossession(actor);
    if (state == null || !state.controlling) return false;
    final body = _possessionBody(state)!;
    _spendGhostBodyLife(
      actor,
      state,
      body,
      damage,
      hostile: true,
      hitConditions: hitConditions,
    );
    return true;
  }

  void _spendGhostBodyLife(
    int actor,
    _LiteGhostPossession state,
    LiteEnemy body,
    double damage, {
    required bool hostile,
    bool guardable = true,
    List<LiteCondition> hitConditions = const [],
  }) {
    if (!(damage > 0) || body.hp <= 0) return;
    if (hostile && guardable && body.blocking) {
      damage = body._activeGuard.absorb(body._guardWeapon, damage);
      if (body._activeGuard.brokenFor > 0) {
        body.stunned = max(body.stunned, .25);
        _cancelGhostBodyAttack(body);
      }
    }
    if (hostile && guardable && body.erratoWard > 0) {
      final ward = min(body.erratoWard, damage * .5);
      body.erratoWard -= ward;
      damage -= ward;
    }
    final effective = min(body.hp, damage);
    body.hp = max(0, body.hp - effective);
    if (hitConditions.isNotEmpty) {
      _applyEnemyHitConditions(body, hitConditions, effective);
    }
    if (hostile) {
      state.lifeLostToHits = min(body.maxHp, state.lifeLostToHits + effective);
      body.hitFlash = .14;
      _recordImpact(LiteImpactTarget.enemy, body.id, body.position,
          life: effective, enemyKind: body.kind);
    }
    if (body.hp > 1e-8) return;
    body.hp = 0;
    _recordImpact(LiteImpactTarget.defeat, body.id, body.position,
        life: effective, enemyKind: body.kind);
    _finishPossessionFromBodyDefeat(actor);
  }

  void _tickCarriedGhostBodies(double elapsed) {
    for (final entry in _ghostPossessions.entries.toList(growable: false)) {
      final state = entry.value;
      if (state.body case final body? when body.hp > 0) {
        body._activeGuard.tick(elapsed);
        final pulse = body.conditions._tick(elapsed, body.hp, body.maxHp);
        _spendGhostBodyLife(entry.key, state, body, pulse.burn + pulse.corrosion,
            hostile: true, guardable: false);
        if (body.hp <= 0) continue;
        body
          ..stunned = max(0, body.stunned - elapsed)
          ..hitFlash = max(0, body.hitFlash - elapsed)
          .._strikePose = max(0, body._strikePose - elapsed)
          ..shockRemaining = max(0, body.shockRemaining - elapsed);
        _tickGhostBodyAction(body, elapsed);
      }
    }
  }

  void _tickGhostPossessions(double seconds) {
    if (_ghostPossessions.isEmpty) return;
    for (final actor in _ghostPossessions.keys.toList(growable: false)) {
      final state = _ghostPossessions[actor];
      if (state == null) continue;
      final fighter = actor == 0 ? null : _coopFighterById(actor);
      final body = _possessionBody(state);
      if (body == null || actor != 0 && fighter == null || !isGhost(fighter)) {
        _releaseGhostBody(actor);
      } else if (state.controlling) {
        if (state.arena != inputArena) {
          state
            ..arena = inputArena
            ..dashTime = 0;
          body.position = fighter?.position ?? position;
          body.stride._reset();
          _cancelGhostBodyAttack(body);
        }
        state
          ..recovery = max(0, state.recovery - seconds)
          ..talentRecovery = max(0, state.talentRecovery - seconds)
          ..dashCooldown = max(0, state.dashCooldown - seconds);
        if (state.stabilized || restHub || shopOpen ||
            fighter?.connected == false ||
            restStationNearby(fighter) != null) {
          continue;
        }
        _spendGhostBodyLife(actor, state, body,
            seconds * _possessionLifePerSecond, hostile: false);
      } else {
        if (!_ghostCanPossess(fighter)) {
          _releaseGhostBody(actor);
          continue;
        }
        state.elapsed += seconds;
        if (state.elapsed > state.deadline + 1e-9) {
          _releaseGhostBody(actor);
        }
      }
    }
  }

  Point<double> _moveGhostOrBody(
    Point<double> from,
    Point<double> motion,
    double elapsed, [
    LiteCoopFighter? fighter,
  ]) {
    final state = _validPossession(fighter?.id ?? 0);
    if (state == null) return _moveGhost(from, motion, elapsed);
    final body = _possessionBody(state)!;
    if (!state.controlling) {
      if (state.timed) return body.position;
      if (from.distanceTo(body.closestHitboxPoint(from)) >
              body.hitboxRadius + 1.35 ||
          !_floorTrapSightClear(from, body.closestHitboxPoint(from))) {
        _releaseGhostBody(fighter?.id ?? 0);
      }
      return _moveGhost(from, motion, elapsed);
    }
    if (state.arena != inputArena) {
      state.arena = inputArena;
      body.position = from;
      body.stride._reset();
      _cancelGhostBodyAttack(body);
    }
    final origin = body.position;
    final dashing = state.dashTime > 0;
    final direction = dashing ? state.dashAxis : motion;
    state.dashTime = max(0, state.dashTime - elapsed);
    if (!body.conditions.frozen &&
        body.stunned <= 0 &&
        direction.magnitude > .001) {
      final delta =
          direction *
          (_alliedMovementTime(elapsed) *
              (dashing ? body.kind.speed + 6 : body.kind.speed) *
              body.conditions._pace);
      final next = _move(origin, delta, min(.49, body.radius));
      if (_keepOutsideExpansionArena(origin, next, fighter) == next) {
        body.position = next;
      }
    }
    if (motion.x.abs() > .001) body._bodyFacingRight = motion.x >= 0;
    body.stride._track(origin, body.position, elapsed);
    if (body._hasBossFacing && body.windup <= 0 && body.strikePose <= 0) {
      body._faceBossAlong(body.position - origin);
    } else if (!body._hasBossFacing && !body._hasPoseCue && body.strikePose <= 0) {
      body._poseFacing = body.stride.movingFacing ?? body._poseFacing;
    }
    return body.position;
  }

  Iterable<List<Object>> get _ghostPossessionFrames => [
    for (final entry in _ghostPossessions.entries)
      if (_possessionBody(entry.value) != null) entry.value.frame(entry.key),
  ];

  void _restoreGhostPossessions(Object? raw) {
    for (final row in _list(raw).take(LiteRun.maxCoopPlayers)) {
      if (row case [
        final int actor,
        final String arena,
        final int target,
        final bool timed,
        final int taps,
        final num elapsed,
        final num recovery,
        final num talentRecovery,
        ...final extra,
      ]) {
        final fighter = actor == 0 ? null : _coopFighterById(actor);
        if (arena != inputArena && taps != _possessionTaps ||
            actor != 0 && fighter == null ||
            !isGhost(fighter) ||
            _ghostPossessions.containsKey(actor) ||
            taps < 1 ||
            taps > _possessionTaps ||
            !elapsed.isFinite ||
            !recovery.isFinite ||
            !talentRecovery.isFinite ||
            _ghostPossessions.values.any((other) => other.targetId == target)) {
          continue;
        }
        final state = _LiteGhostPossession(arena, target, timed)
          ..taps = taps
          ..elapsed = elapsed.toDouble()
          ..recovery = recovery.toDouble().clamp(0, 8)
          ..talentRecovery = talentRecovery.toDouble().clamp(0, 16);
        final serialized = extra.length > 2 ? extra[2] : null;
        if (state.controlling && serialized is Map<String, dynamic>) {
          final owned = LiteEnemy._read(serialized);
          if (owned.id == target && _eligibleGhostSpecies(owned)) {
            state
              ..body = owned
              ..name = extra.length > 3 && extra[3] is String && extra[3] != ''
                  ? extra[3] as String
                  : owned.name
              ..secretId = extra.length > 4 && extra[4] is String && extra[4] != ''
                  ? extra[4] as String
                  : null;
          }
        }
        final body = _possessionBody(state);
        if (arena == inputArena &&
            body != null &&
            _aerovyrNeedsRebirthBeforePossession(body)) {
          // A checkpoint captured just after an early takeover has the boss
          // in the ghost's body slot instead of in the encounter.
          if (state.body != null && !enemies.any((enemy) => enemy.id == body.id)) {
            enemies.add(body);
          }
          continue;
        }
        final lost = extra.firstOrNull;
        final kit = fighter?.supply ?? supply;
        state.stabilized =
            state.controlling &&
            extra.length > 1 &&
            extra[1] == true &&
            kit.hasPurchasedSoulEye;
        if (lost is num && lost.isFinite && body != null) {
          state.lifeLostToHits = lost.toDouble().clamp(0, body.maxHp);
        }
        if (state.elapsed < 0 ||
            state.elapsed > state.deadline + 1e-9 ||
            body == null ||
            !_eligibleGhostSpecies(body) ||
            state.body == null &&
                !ghostVictoriesFor(fighter).contains(_ghostVictoryKey(body)) ||
            !state.controlling &&
                _ghostPossessionRestriction(body, fighter, showName: false) !=
                    null) {
          continue;
        }
        if (state.controlling && state.body == null) {
          _claimGhostBody(state, body);
        }
        if (state.stabilized) kit._spendSoulEye();
        _ghostPossessions[actor] = state;
      }
    }
  }
}
