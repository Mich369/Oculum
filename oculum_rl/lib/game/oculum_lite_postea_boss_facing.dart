part of 'oculum_lite_run.dart';

enum LiteActorFacing {
  east(Point(1, 0)),
  southEast(Point(_diagonal, _diagonal)),
  south(Point(0, 1)),
  southWest(Point(-_diagonal, _diagonal)),
  west(Point(-1, 0)),
  northWest(Point(-_diagonal, -_diagonal)),
  north(Point(0, -1)),
  northEast(Point(_diagonal, -_diagonal));

  const LiteActorFacing(this.direction);

  static const _diagonal = .7071067811865476;
  final Point<double> direction;

  static LiteActorFacing? fromDirection(Point<double> direction) {
    if (!direction.x.isFinite ||
        !direction.y.isFinite ||
        direction.magnitude < 1e-8) {
      return null;
    }
    // The arena projects positive Y down the screen.
    final eighthTurns = atan2(direction.y, direction.x) / (pi / 4);
    return values[eighthTurns.round() % values.length];
  }

  /// One heading contract for playable rigs, including customized bodies.
  /// Keep the continuous aim for combat; quantize only the selected pose.
  static LiteActorFacing playable({
    required LiteStride stride,
    required Point<double> aim,
    Point<double>? dash,
    Point<double>? committedAttack,
  }) =>
      (committedAttack == null ? null : fromDirection(committedAttack)) ??
      (dash == null ? null : fromDirection(dash)) ??
      (stride.speed > .08 ? stride.movingFacing : null) ??
      fromDirection(aim) ??
      east;
}

typedef LiteBossFacing = LiteActorFacing;
typedef LitePosteaBossFacing = LiteActorFacing;

/// Presentation only: the game still uses continuous vectors for hits.
extension LiteEnemyPoseFacing on LiteEnemy {
  static const _wireKey = 'af';

  LiteActorFacing get poseFacing =>
      bossFacing ?? _poseFacing ?? _facingFromLegacyState;

  bool get _hasPoseCue =>
      attacking || chamberWarning != null || _openQueued != null;

  LiteActorFacing? get _markedPoseFacing {
    if (chamberWarning case final cue?) {
      return LiteActorFacing.fromDirection(cue.target - cue.origin);
    }
    if (attackTarget case final mark?) {
      return LiteActorFacing.fromDirection(mark - position);
    }
    return null;
  }

  LiteActorFacing? get _travelPoseFacing =>
      stride.movingFacing ??
      (clashRemaining > 0
          ? LiteActorFacing.fromDirection(clashDirection)
          : null) ??
      (_tacticalDash == null
          ? null
          : LiteActorFacing.fromDirection(_tacticalDash!.heading)) ??
      (_patrolFlight == null
          ? null
          : LiteActorFacing.fromDirection(_patrolFlight!.end - position));

  LiteActorFacing? get _guardPoseFacing =>
      guard == null ? null : LiteActorFacing.fromDirection(guard!.facing);

  LiteActorFacing get _facingFromLegacyState =>
      (_hasPoseCue || strikePose > 0 ? _markedPoseFacing : null) ??
      _travelPoseFacing ??
      _markedPoseFacing ??
      _guardPoseFacing ??
      (_bodyFacingRight == false ? LiteActorFacing.west : LiteActorFacing.east);

  void _restorePoseFacing(Object? raw) {
    if (raw is int && raw >= 0 && raw < LiteActorFacing.values.length) {
      _poseFacing = LiteActorFacing.values[raw];
    }
  }

  void _trackPoseFacing({required bool hadCue, required bool wasStriking}) {
    if (_hasBossFacing) return; // Special bosses have their own committed aim.
    if (_hasPoseCue || strikePose > 0) {
      if (_poseFacing == null || !hadCue && (!wasStriking || _hasPoseCue)) {
        _poseFacing = _markedPoseFacing ?? _poseFacing;
      }
    } else if (!hadCue) {
      if (_travelPoseFacing case final moving?) {
        _poseFacing = moving;
      } else if (stunned <= 0 && !conditions.frozen) {
        _poseFacing = _markedPoseFacing ?? _guardPoseFacing ?? _poseFacing;
      }
    }
  }
}

extension LiteDirectionalBossState on LiteEnemy {
  bool get _hasPosteaBossFacing =>
      kind == LiteEnemyKind.megaPolloBionico ||
      kind == LiteEnemyKind.scienziatoPazzo;

  bool get _hasBossFacing =>
      _hasPosteaBossFacing || kind == LiteEnemyKind.baghest;

  LiteBossFacing? get bossFacing =>
      _hasBossFacing ? _bossFacing ?? LiteBossFacing.east : null;

  LiteBossFacing? get posteaBossFacing =>
      _hasPosteaBossFacing ? bossFacing : null;

  void _faceBossAlong(Point<double> direction) {
    _bossFacing = LiteActorFacing.fromDirection(direction) ?? _bossFacing;
  }

  void _readBossFacing(Object? raw) {
    if (!_hasBossFacing) return;
    _bossFacing = LiteBossFacing.values
        .where((facing) => facing.name == raw)
        .firstOrNull;
    if (_bossFacing != null) return;
    if (_scientistCue case final cue?) {
      // When a legacy checkpoint is mid-leap its current position is no
      // longer the attack origin.
      _faceBossAlong(cue.mark - cue.origin);
    } else if (attackTarget case final target?) {
      _faceBossAlong(target - position);
    }
  }
}
