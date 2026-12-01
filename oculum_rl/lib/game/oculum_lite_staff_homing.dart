part of 'oculum_lite_run.dart';

class _LiteStaffSeekProfile {
  const _LiteStaffSeekProfile(
    this.turnRate,
    this.turnBudget,
    this.duration,
    this.acquireAngle,
    this.leadTime,
  );

  final double turnRate, turnBudget, duration, acquireAngle, leadTime;

  // Angles in radians, time in simulation seconds.
  static const byGrade = [
    _LiteStaffSeekProfile(.85, .20, .32, .30, 0),
    _LiteStaffSeekProfile(1.20, .30, .40, .37, 0),
    _LiteStaffSeekProfile(1.55, .42, .48, .46, 0),
    _LiteStaffSeekProfile(1.90, .55, .55, .53, .10),
    _LiteStaffSeekProfile(2.30, .68, .62, .60, .15),
    _LiteStaffSeekProfile(2.80, .80, .70, .66, .20),
  ];
}

class _LiteStaffSeek {
  _LiteStaffSeek(this.grade);

  final int grade;
  double turned = 0;
  int? target;

  _LiteStaffSeekProfile get profile => _LiteStaffSeekProfile.byGrade[grade - 7];

  static _LiteStaffSeek? start(LiteWeapon item, int grade) =>
      grade >= 7 && grade <= 12 && item.moveset == LiteWeapon.scettro
      ? _LiteStaffSeek(grade)
      : null;

  Map<String, Object> get frame => {
    'grade': grade,
    if (turned > 0) 'turned': turned,
    'target': ?target,
  };

  static _LiteStaffSeek? read(Object? data) {
    if (data is! Map ||
        data['grade'] is! int ||
        (data['grade'] as int) < 7 ||
        (data['grade'] as int) > 12) {
      return null;
    }
    final seek = _LiteStaffSeek(data['grade'] as int);
    return seek
      ..turned = _num(data['turned']).clamp(0, seek.profile.turnBudget)
      ..target = data['target'] is int ? data['target'] as int : null;
  }
}

typedef _StaffTarget = ({int id, Point<double> at, Point<double> velocity});

extension on LiteRun {
  void _steerStaffShots(double elapsed) {
    for (final shot in projectiles) {
      final seek = shot._staffSeek;
      if (seek == null || shot.remaining <= 0 || shot.speed <= 0) continue;
      final profile = seek.profile;
      final turnRemaining = profile.turnBudget - seek.turned;
      final steerTime = min(
        _pocketWatchShotTime(shot, elapsed),
        profile.duration - shot.age,
      );
      if (turnRemaining <= 0 || steerTime <= 0) continue;

      final target = _staffTarget(shot, seek);
      if (target == null) {
        // Losing a locked target gives the shot no second attempt after a dash,
        // after moving behind cover, or after the target becomes intangible.
        if (seek.target != null) seek.turned = profile.turnBudget;
        continue;
      }
      seek.target = target.id;

      final travelTime = target.at.distanceTo(shot.position) / shot.speed;
      final lead = target.velocity * min(travelTime, profile.leadTime);
      final predicted =
          target.at +
          (lead.magnitude <= 1.15 ? lead : LiteRun._unit(lead) * 1.15);
      final aim =
          lead.magnitude > .01 &&
              !_blocked(predicted, .12) &&
              _staffHasLine(shot.position, predicted)
          ? predicted
          : target.at;
      final allowedTurn = min(turnRemaining, profile.turnRate * steerTime);
      final turn = _staffAngle(
        shot.direction,
        aim - shot.position,
      ).clamp(-allowedTurn, allowedTurn);
      shot.direction = _rotate(shot.direction, turn);
      seek.turned += turn.abs();
    }
  }

  _StaffTarget? _staffTarget(LiteProjectile shot, _LiteStaffSeek seek) {
    _StaffTarget? closest;
    var best = double.infinity;
    final range = min(shot.remaining, 9.0);
    for (final target in _staffTargets(shot)) {
      if (seek.target != null && target.id != seek.target) continue;
      final delta = target.at - shot.position;
      final distance = delta.magnitude;
      if (distance <= .08 || distance > range) continue;
      final angle = _staffAngle(shot.direction, delta).abs();
      if (angle > (seek.target == null ? seek.profile.acquireAngle : pi / 2)) {
        continue;
      }
      if (!_staffHasLine(shot.position, target.at)) continue;
      final score = angle + .22 * distance / range;
      if (closest == null ||
          score < best ||
          score == best && target.id < closest.id) {
        best = score;
        closest = target;
      }
    }
    return closest;
  }

  Iterable<_StaffTarget> _staffTargets(LiteProjectile shot) sync* {
    if (shot.fromEnemy) {
      final segugio = shot._isMegaPolloSegugio;
      if (!hostDown && !invulnerable && _burstTime <= 0 &&
          (!segugio || _megaPolloCanTarget(shot, null))) {
        yield (id: -1, at: position, velocity: stride._velocity);
      }
      for (final ally in _damageableAllies) {
        if (ally.hp <= 0 ||
            ally.burrowing ||
            ally.forgedProtected ||
            ally is LiteCoopFighter &&
                (!ally.connected ||
                    ally.protected ||
                    ally.burstRemaining > 0) ||
            segugio && !_megaPolloCanTarget(shot, ally)) {
          continue;
        }
        yield (
          id: -ally.id - 2,
          at: ally.position,
          velocity: ally.stride._velocity,
        );
      }
      return;
    }

    for (final enemy in enemies) {
      if (enemy.hp <= 0 || enemy.tacticallyDashing || _enemyIntangible(enemy)) {
        continue;
      }
      yield (
        id: enemy.id,
        at: enemy.position,
        velocity: pocketWatchActive
            ? const Point<double>(0, 0)
            : enemy.stride._velocity,
      );
    }
  }

  bool _staffHasLine(Point<double> from, Point<double> to) =>
      inExplorationAtrium(from) == inExplorationAtrium(to) &&
      !_lineBlocked(from, to);
}

double _staffAngle(Point<double> from, Point<double> toward) => atan2(
  from.x * toward.y - from.y * toward.x,
  from.x * toward.x + from.y * toward.y,
);
