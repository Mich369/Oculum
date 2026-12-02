part of 'oculum_lite_run.dart';

extension LiteMudBoarCore on LiteEnemy {
  static const defaultGraveHitLifeFraction = .25;
  static const _bellyRadius = .24;

  Point<double> get boarBelly => position - const Point(0, .43);
  double get boarGraveHitFraction => _boarGraveHitFraction;

  bool _projectileTouchesBoarBelly(Point<double> contact) =>
      kind == LiteEnemyKind.mudBoar &&
      (contact.y - boarBelly.y).abs() <= _bellyRadius;
  double? get boarCoreLife => _boarCore?.life;
  double? get boarCoreMaximumLife => _boarCore?.maximumLife;

  bool _strikeLineTouchesBelly(
    Point<double> origin,
    Point<double> direction,
    double reach,
  ) {
    if (kind != LiteEnemyKind.mudBoar) return false;
    final unit = LiteRun._unit(direction);
    if (unit.magnitude == 0) return false;
    final offset = boarBelly - origin;
    final along = (offset.x * unit.x + offset.y * unit.y).clamp(0.0, reach);
    return (offset - unit * along).magnitude <= _bellyRadius;
  }

  double _damageBoarBelly(double damage) {
    if (kind != LiteEnemyKind.mudBoar || damage <= 0 || !damage.isFinite) {
      return damage;
    }
    if (_boarCore case final core?) {
      final lost = min(core.life, damage);
      final remaining = core.life - lost;
      _boarCore = (life: remaining, maximumLife: core.maximumLife);
      return remaining <= 1e-8 ? hp : lost * 3;
    }
    final remaining = hp - damage;
    if (remaining > 0 && damage >= maxHp * boarGraveHitFraction) {
      _boarCore = (life: remaining / 3, maximumLife: remaining / 3);
    }
    return damage;
  }

  void _restoreBoarCore(Object? raw) {
    if (kind != LiteEnemyKind.mudBoar || raw is! List || raw.length != 2) {
      return;
    }
    final life = _num(raw[0], -1);
    final maximum = _num(raw[1], -1);
    if (life.isFinite &&
        life >= 0 &&
        maximum.isFinite &&
        maximum > 0 &&
        maximum <= maxHp / 3 &&
        life <= maximum &&
        (life > 0 || hp <= 0)) {
      _boarCore = (life: life, maximumLife: maximum);
    }
  }
}
