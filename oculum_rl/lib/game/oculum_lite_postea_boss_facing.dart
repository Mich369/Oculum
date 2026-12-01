part of 'oculum_lite_run.dart';

enum LiteBossFacing {
  east(Point(1, 0)),
  southEast(Point(_diagonal, _diagonal)),
  south(Point(0, 1)),
  southWest(Point(-_diagonal, _diagonal)),
  west(Point(-1, 0)),
  northWest(Point(-_diagonal, -_diagonal)),
  north(Point(0, -1)),
  northEast(Point(_diagonal, -_diagonal));

  const LiteBossFacing(this.direction);

  static const _diagonal = .7071067811865476;
  final Point<double> direction;

  static LiteBossFacing? _fromDirection(Point<double> direction) {
    if (!direction.x.isFinite ||
        !direction.y.isFinite ||
        direction.magnitude < 1e-8) {
      return null;
    }
    // The arena projects positive Y down the screen.
    final eighthTurns = atan2(direction.y, direction.x) / (pi / 4);
    return values[eighthTurns.round() % values.length];
  }
}

typedef LitePosteaBossFacing = LiteBossFacing;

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
    _bossFacing = LiteBossFacing._fromDirection(direction) ?? _bossFacing;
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
