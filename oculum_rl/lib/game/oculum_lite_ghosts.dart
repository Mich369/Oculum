part of 'oculum_lite_run.dart';

const _ghostFuryDuration = 3.0;
const _ghostInvulnerabilityDuration = 6.0;
const _ghostDefenseDuration = 9.0;
const _ghostReinforcedDamage = .75;

class LiteGhostStatus {
  const LiteGhostStatus._(
    this.damageTaken,
    this.damageLimit,
    this.punchRemaining,
    this.talentRemaining,
    this.punchPose,
    this.talentPose,
    this.age,
  );

  final double damageTaken;
  final double damageLimit;
  final double punchRemaining;
  final double talentRemaining;
  final double punchPose;
  final double talentPose;

  /// Time since becoming a ghost, capped at the end of its opening bonuses.
  final double age;

  double get bonusDamageRemaining => max(0, _ghostFuryDuration - age);
  double get invulnerabilityRemaining =>
      max(0, _ghostInvulnerabilityDuration - age);
  double get defenseRemaining => max(0, _ghostDefenseDuration - age);

  bool get weakened => damageTaken > 100;
}

class _LiteGhostState {
  double damageTaken = 0;
  double punchRemaining = 0;
  double talentRemaining = 0;
  double punchPose = 0;
  double talentPose = 0;
  double impactProtection = 0;
  double age = 0;
  bool defeated = false;

  bool get weakened => damageTaken > 100;

  double get outgoingMultiplier => age < _ghostFuryDuration ? 2 : 1;

  List<Object?> frame(int id) => [
    id,
    damageTaken,
    punchRemaining,
    talentRemaining,
    punchPose,
    talentPose,
    impactProtection,
    defeated,
    age,
  ];
}

extension LiteGhosts on LiteRun {
  bool isGhost([LiteCoopFighter? fighter]) =>
      playerCount > 1 &&
      !finished &&
      (fighter?.hp ?? hp) <= 0 &&
      _ghosts[fighter?.id ?? 0]?.defeated == false;

  bool isSpectating([LiteCoopFighter? fighter]) =>
      (fighter?.hp ?? hp) <= 0 && _ghosts[fighter?.id ?? 0]?.defeated == true;

  double get _ghostDamageLimit {
    var largestLife = maxHp;
    for (final fighter in coopFighters) {
      largestLife = max(largestLife, fighter.maxHp);
    }
    return 100 + largestLife;
  }

  void _clearCoopDownState(int id) {
    _downedCoopDeadlines.remove(id);
    _ghosts.remove(id);
    _releaseGhostBody(id);
  }

  LiteGhostStatus? ghostStatus([LiteCoopFighter? fighter]) {
    if (!isGhost(fighter)) return null;
    final state = _ghosts[fighter?.id ?? 0]!;
    return LiteGhostStatus._(
      state.damageTaken,
      _ghostDamageLimit,
      state.punchRemaining,
      state.talentRemaining,
      (state.punchPose / .22).clamp(0.0, 1.0),
      (state.talentPose / .50).clamp(0.0, 1.0),
      state.age,
    );
  }

  void _enterGhost([LiteCoopFighter? fighter]) {
    if (playerCount <= 1 || finished || (fighter?.hp ?? hp) > 0) return;
    final id = fighter?.id ?? 0;
    if (_ghosts.containsKey(id)) return;
    _ghosts[id] = _LiteGhostState();
    if (fighter == null) {
      _attackHeld = false;
    } else {
      fighter
        .._attackHeld = false
        ..movement = const Point(0, 0);
    }
    message = fighter == null
        ? 'Sei un fantasma. Pugno e talento spettrale sono disponibili.'
        : '${fighter.name} può ancora aiutare come fantasma.';
  }

  Point<double> _moveGhost(
    Point<double> from,
    Point<double> motion,
    double elapsed,
  ) => motion.magnitude <= .001
      ? from
      : _move(from, motion * (_alliedMovementTime(elapsed) * 5.7), .22);

  void _tickGhostTimers(double seconds) {
    _tickGhostPossessions(seconds);
    if (_ghosts.isEmpty) return;
    _ghosts.removeWhere((id, _) {
      if (id == 0) return hp > 0;
      final fighter = _coopFighterById(id);
      return fighter == null || fighter.hp > 0;
    });
    for (final ghost in _ghosts.values) {
      if (ghost.defeated) continue;
      ghost
        ..age = min(_ghostDefenseDuration, ghost.age + seconds)
        ..punchRemaining = max(0, ghost.punchRemaining - seconds)
        ..talentRemaining = max(0, ghost.talentRemaining - seconds)
        ..punchPose = max(0, ghost.punchPose - seconds)
        ..talentPose = max(0, ghost.talentPose - seconds)
        ..impactProtection = max(0, ghost.impactProtection - seconds);
    }
  }

  void _damageGhost(
    double damage, {
    LiteCoopFighter? fighter,
    List<LiteCondition> hitConditions = const [],
  }) {
    if (!isGhost(fighter) || !damage.isFinite || damage <= 0) return;
    if (_routeDamageToGhostBody(damage, fighter, hitConditions: hitConditions)) {
      return;
    }
    final id = fighter?.id ?? 0;
    final ghost = _ghosts[id]!;
    if (ghost.age < _ghostInvulnerabilityDuration || ghost.impactProtection > 0)
      return;
    final effective =
        damage *
        (ghost.age < _ghostDefenseDuration ? _ghostReinforcedDamage : 1);
    final wasWeakened = ghost.weakened;
    ghost
      ..damageTaken += effective
      ..impactProtection = .52;
    if (ghost.damageTaken >= _ghostDamageLimit) {
      ghost.defeated = true;
      _releaseGhostBody(id);
      _downedCoopDeadlines.remove(id);
      if (fighter == null) {
        _attackHeld = false;
      } else {
        fighter
          ..movement = const Point(0, 0)
          .._attackHeld = false
          ..firing = false;
      }
      message = fighter == null
          ? 'Fantasma sconfitto · In attesa di rianimazione.'
          : 'Fantasma di ${fighter.name} sconfitto.';
    } else if (!wasWeakened && ghost.weakened) {
      ghost
        ..punchRemaining *= 2
        ..talentRemaining *= 2;
      message = fighter == null
          ? 'Fantasma indebolito · Recuperi raddoppiati.'
          : 'Fantasma di ${fighter.name} indebolito · Recuperi raddoppiati.';
    }
    _recordImpact(
      fighter == null ? LiteImpactTarget.player : LiteImpactTarget.ally,
      id,
      fighter?.position ?? position,
      life: effective,
    );
  }

  Iterable<List<Object?>> get _ghostFrames => [
    for (final entry in _ghosts.entries) entry.value.frame(entry.key),
  ];

  void _restoreGhosts(Object? data) {
    if (playerCount <= 1) return;
    for (final raw in _list(data).take(LiteRun.maxCoopPlayers)) {
      if (raw is! List || raw.length < 4) continue;
      final id = _int(raw[0], -1);
      final fighter = _coopFighterById(id);
      if ((id != 0 && fighter == null) || (fighter?.hp ?? hp) > 0) continue;
      final damage = max(0.0, _num(raw[1]));
      final defeated = raw.length > 7
          ? raw[7] == true
          : damage >= _ghostDamageLimit;
      _ghosts[id] = _LiteGhostState()
        ..damageTaken = damage
        // Older checkpoints already contain a ghost of unknown age.
        ..age = raw.length > 8
            ? _num(
                raw[8],
                _ghostDefenseDuration,
              ).clamp(0.0, _ghostDefenseDuration)
            : _ghostDefenseDuration
        ..defeated = defeated
        ..punchRemaining = _num(raw[2]).clamp(0, 2)
        ..talentRemaining = _num(raw[3]).clamp(0, 90)
        ..punchPose = raw.length > 4 ? _num(raw[4]).clamp(0, .22) : 0
        ..talentPose = raw.length > 5 ? _num(raw[5]).clamp(0, .50) : 0
        ..impactProtection = raw.length > 6 ? _num(raw[6]).clamp(0, .52) : 0;
      if (defeated) _downedCoopDeadlines.remove(id);
    }
  }
}
