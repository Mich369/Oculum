part of 'oculum_lite_run.dart';

class _LiteClownHammerSwing {
  _LiteClownHammerSwing(this.startedAt, this.direction, this.targetId);

  final double startedAt;
  final Point<double> direction;
  final int? targetId;
  bool resolved = false;
}

typedef LiteClownHammerPose = ({
  Point<double> position,
  double angle,
  double swing,
});

extension LiteClownHammer on LiteRun {
  static const _impactTime = .135;
  static const _swingTime = .33;
  static const _reach = 2.65;

  bool _hasActiveClownHammer(LiteCoopFighter? fighter) =>
      (fighter?.hp ?? hp) > 0 &&
      fighter?.connected != false &&
      !finished &&
      hasSecretRelic(LiteSecretRelic.clownHammer, fighter);

  LiteClownHammerPose? clownHammerPose([
    LiteCoopFighter? fighter,
    double animationLead = 0,
  ]) {
    if (!_hasActiveClownHammer(fighter)) return null;
    final id = fighter?.id ?? 0;
    final owner = fighter?.position ?? position;
    return _clownHammerPoseFor(
      id,
      owner,
      _clownHammerSwings[id]?.lastOrNull,
      sampleTime: time + animationLead.clamp(0.0, .08),
    );
  }

  LiteClownHammerPose _clownHammerPoseFor(
    int id,
    Point<double> owner,
    _LiteClownHammerSwing? swing, {
    required double sampleTime,
  }) {
    final age = swing == null ? 0.0 : (sampleTime - swing.startedAt);
    final phase = ((sampleTime + id * .19) * 3.2) % (2 * pi);
    if (swing == null || age < 0 || age >= _swingTime) {
      final orbit = Point(cos(phase) * .92, sin(phase) * .58);
      return (
        position: _clearClownHammerRoute(owner, orbit),
        angle: sin(phase) * .26,
        swing: 0,
      );
    }

    final progress = age / _swingTime;
    final travel = age <= _impactTime
        ? sin(age / _impactTime * pi / 2)
        : cos((age - _impactTime) / (_swingTime - _impactTime) * pi / 2);
    final direction = swing.direction;
    final target = _clownHammerTarget(swing.targetId);
    final point = target == null ? owner + direction * _reach : target.position;
    final offset = point - owner;
    final reach = min(_reach, offset.magnitude);
    final lateral = Point(-direction.y, direction.x);
    final route =
        LiteRun._unit(offset) * (.65 + max(0.0, reach - .65) * travel) +
        lateral * (.55 * cos(pi * progress) * (1 - travel));
    return (
      position: _clearClownHammerRoute(owner, route),
      angle: atan2(direction.y, direction.x) + pi / 3 + progress * 2 * pi,
      swing: progress,
    );
  }

  Point<double> _clearClownHammerRoute(
    Point<double> owner,
    Point<double> offset,
  ) {
    final end = owner + offset;
    if (!_lineBlocked(owner, end)) return end;
    var clear = 0.0;
    var blocked = 1.0;
    for (var step = 0; step < 5; step++) {
      final slice = (clear + blocked) / 2;
      if (_lineBlocked(owner, owner + offset * slice)) {
        blocked = slice;
      } else {
        clear = slice;
      }
    }
    return owner + offset * clear;
  }

  LiteEnemy? _clownHammerTarget(int? id) => id == null
      ? null
      : enemies.where((enemy) => enemy.id == id && enemy.hp > 0).firstOrNull;

  bool _clownHammerCanHit(Point<double> owner, LiteEnemy enemy) =>
      enemy.hp > 0 &&
      !_enemyIntangible(enemy) &&
      enemy.position.distanceTo(owner) <= _reach + enemy.radius &&
      !_lineBlocked(owner, enemy.position);

  void _swingClownHammer(
    Point<double> owner,
    Point<double> direction, [
    LiteCoopFighter? fighter,
  ]) {
    if (!_hasActiveClownHammer(fighter) || shopOpen || restHub) return;
    final id = fighter?.id ?? 0;
    // A fused or rapid attack can have multiple internal payloads at the same tick.
    if (_clownHammerSwings[id]?.lastOrNull?.startedAt == time) return;
    final forward = LiteRun._unit(direction);
    if (forward.magnitude <= 0) return;

    LiteEnemy? target;
    var bestDistance = double.infinity;
    for (final enemy in enemies) {
      final offset = enemy.position - owner;
      final distance = offset.magnitude;
      final dot = offset.x * forward.x + offset.y * forward.y;
      if (dot < distance * .2 ||
          distance >= bestDistance ||
          !_clownHammerCanHit(owner, enemy)) {
        continue;
      }
      target = enemy;
      bestDistance = distance;
    }
    (_clownHammerSwings[id] ??= []).add(
      _LiteClownHammerSwing(time, forward, target?.id),
    );
  }

  void _tickClownHammers() {
    for (final entry in _clownHammerSwings.entries.toList(growable: false)) {
      final id = entry.key;
      final pending = entry.value;
      final fighter = _coopFighterById(id);
      if ((id != 0 && fighter == null) || !_hasActiveClownHammer(fighter)) {
        _clownHammerSwings.remove(id);
        continue;
      }

      for (final swing in pending) {
        final age = time - swing.startedAt;
        if (!swing.resolved && age >= _impactTime) {
          swing.resolved = true;
          final owner = fighter?.position ?? position;
          final target = _clownHammerTarget(swing.targetId);
          if (target != null && _clownHammerCanHit(owner, target)) {
            final at = _clownHammerPoseFor(
              id,
              owner,
              swing,
              sampleTime: time,
            ).position;
            final damage =
                (7 +
                    (fighter?.level ?? level) * 1.25 +
                    _attributeDamage(fighter) * .45) *
                _eyeRelicEffectValue(LiteEyeRelicUpgrade.clownHammer, fighter);
            _hitEnemy(
              target,
              damage,
              ownerCanHeal: fighter == null,
              sourceCloneId: fighter?.id,
              impactFrom: at,
              vampireStrike: false,
            );
          }
        }
      }
      pending.removeWhere((swing) => time - swing.startedAt >= _swingTime);
      if (pending.isEmpty) _clownHammerSwings.remove(id);
    }
  }

  Map<String, Object> get _clownHammerFrame => {
    'arena': inputArena,
    'swings': [
      for (final entry in _clownHammerSwings.entries)
        for (final swing in entry.value)
          [
            entry.key,
            time - swing.startedAt,
            _savePoint(swing.direction),
            swing.targetId,
            swing.resolved,
          ],
    ],
  };

  void _restoreClownHammers(Object? raw) {
    if (raw is! Map || raw['arena'] != inputArena || raw['swings'] is! List) {
      return;
    }
    for (final entry in raw['swings'] as List) {
      if (entry is! List ||
          entry.length != 5 ||
          entry[0] is! int ||
          entry[1] is! num ||
          entry[2] is! List ||
          (entry[3] != null && entry[3] is! int) ||
          entry[4] is! bool) {
        continue;
      }
      final id = entry[0] as int;
      final fighter = _coopFighterById(id);
      if ((id != 0 && fighter == null) || !_hasActiveClownHammer(fighter)) {
        continue;
      }
      final age = (entry[1] as num).toDouble();
      final direction = _point(entry[2]);
      if (!age.isFinite ||
          age < 0 ||
          age >= _swingTime ||
          !direction.x.isFinite ||
          !direction.y.isFinite ||
          direction.magnitude < .9 ||
          direction.magnitude > 1.1) {
        continue;
      }
      final pending = _clownHammerSwings[id] ??= [];
      final startedAt = time - age;
      if (pending.length >= 8 ||
          pending.any((swing) => swing.startedAt == startedAt)) {
        continue;
      }
      pending.add(
        _LiteClownHammerSwing(startedAt, direction, entry[3] as int?)
          ..resolved = entry[4] as bool,
      );
    }
  }
}
