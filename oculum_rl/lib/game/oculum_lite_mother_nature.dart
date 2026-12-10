part of 'oculum_lite_run.dart';

const _natureFirstFloor = 24;
const _natureWarningSeconds = .9;
const _natureDodgeCap = 5;
const _natureDodgeReduction = .075;
const _natureDamageFraction = .25;
const _natureImpactSeconds = .34;
const _natureHost = '';
const _natureRadius = 1.55;

Iterable<int> _natureRooms(Object? data, int latest) =>
    _list(data)
        .whereType<int>()
        .where((floor) => floor >= 0 && floor <= latest);

class LiteNatureCue {
  const LiteNatureCue._(
    this.center,
    this.seconds,
    this.striking, {
    required double duration,
  }) : _duration = duration;

  final Point<double> center;
  final double seconds;
  final bool striking;
  final double _duration;
  double get radius => _natureRadius;
  double get progress => 1 - seconds / _duration;

  Map<String, Object> _json() => {
    'center': _savePoint(center),
    'seconds': seconds,
    if (striking) 'striking': true,
  };
}

class _LiteMotherNature {
  final guestProvocations = <String, Set<int>>{};
  final cooldowns = <String, double>{};
  final successfulDodges = <String, int>{};
  final cues = <String, LiteNatureCue>{};
  final faunaTargets = <int, String>{};

  bool get hasState =>
      guestProvocations.isNotEmpty ||
      cooldowns.isNotEmpty ||
      successfulDodges.isNotEmpty ||
      cues.isNotEmpty ||
      faunaTargets.isNotEmpty;

  double warningSeconds(String owner) =>
      _natureWarningSeconds -
      (successfulDodges[owner] ?? 0) * _natureDodgeReduction;

  void recordDodge(String owner) {
    successfulDodges[owner] = min(
      _natureDodgeCap,
      (successfulDodges[owner] ?? 0) + 1,
    );
  }

  void leaveRoom() {
    cues.clear();
    faunaTargets.clear();
  }

  Map<String, Object> toJson(String arena) => {
    if (cues.isNotEmpty || faunaTargets.isNotEmpty) 'arena': arena,
    if (guestProvocations.isNotEmpty)
      'guests': guestProvocations.map(
        (owner, rooms) => MapEntry(owner, rooms.toList()),
      ),
    if (cooldowns.isNotEmpty) 'cooldowns': cooldowns,
    if (successfulDodges.isNotEmpty) 'dodges': successfulDodges,
    if (cues.isNotEmpty)
      'cues': cues.map((owner, cue) => MapEntry(owner, cue._json())),
    if (faunaTargets.isNotEmpty)
      'faunaTargets': faunaTargets.map(
        (enemy, owner) => MapEntry(enemy.toString(), owner),
      ),
  };

  void restore(Object? value, LiteRun run) {
    if (value is! Map) return;
    final currentFloor = run.visibleCampaignFloor;
    if (value['guests'] case final Map guests) {
      for (final guest in run.coopFighters) {
        final rooms = _natureRooms(guests[guest.account], currentFloor).toSet();
        if (rooms.isNotEmpty) guestProvocations[guest.account] = rooms;
      }
    }
    final owners = <String>{
      if (run.faunaAggressiveFor()) _natureHost,
      for (final guest in run.coopFighters)
        if (run.faunaAggressiveFor(guest)) guest.account,
    };
    final sameArena = value['arena'] == run.inputArena;
    if (value['faunaTargets'] case final Map targets when sameArena) {
      for (final animal in run.fauna) {
        final owner = targets[animal.id.toString()];
        if (owner is String && owners.contains(owner) && animal.windup > 0) {
          faunaTargets[animal.id] = owner;
        }
      }
    }
    if (currentFloor < _natureFirstFloor) return;
    for (final owner in owners) {
      if (value['dodges'] case final Map dodges) {
        final saved = dodges[owner];
        if (saved is int && saved > 0) {
          successfulDodges[owner] = min(saved, _natureDodgeCap);
        }
      }
      if (value['cooldowns'] case final Map timers when timers[owner] is num) {
        final saved = _num(timers[owner]);
        if (saved.isFinite) cooldowns[owner] = saved.clamp(0.0, 30.0);
      }
      if (value['cues'] case final Map warnings when sameArena) {
        final entry = warnings[owner];
        if (entry is! Map || entry['center'] is! List) continue;
        final center = _point(entry['center']);
        if (!center.x.isFinite || !center.y.isFinite) continue;
        final striking = entry['striking'] == true;
        final duration = striking ? _natureImpactSeconds : warningSeconds(owner);
        final seconds = _num(entry['seconds']);
        if (seconds.isFinite && seconds > 0) {
          cues[owner] = LiteNatureCue._(
            center,
            min(seconds, duration),
            striking,
            duration: duration,
          );
        }
      }
    }
  }
}

extension LiteMotherNature on LiteRun {
  Iterable<LiteNatureCue> get motherNatureCues => _nature.cues.values;

  Set<int> _faunaHistory([LiteCoopFighter? fighter]) => fighter == null
      ? _provokedRooms
      : _nature.guestProvocations[fighter.account] ?? const {};

  List<LiteCoopFighter?> get _hatedNaturePlayers => [
    if (!hostDown && !isGhost() && faunaAggressiveFor()) null,
    for (final fighter in coopFighters)
      if (fighter.connected && fighter.hp > 0 && faunaAggressiveFor(fighter))
        fighter,
  ];

  void _forgiveNature(LiteCoopFighter? fighter) {
    final key = fighter?.account ?? _natureHost;
    if (fighter == null) {
      _provokedRooms.clear();
    } else {
      _nature.guestProvocations.remove(key);
    }
    _nature.cooldowns.remove(key);
    _nature.successfulDodges.remove(key);
    _nature.cues.remove(key);
    for (final animal in fauna) {
      if (_nature.faunaTargets[animal.id] == key) _cancelFaunaStrike(animal);
    }
  }

  bool _tickVengefulFauna(
    LiteEnemy animal,
    double elapsed,
    List<LiteCoopFighter?> hated,
  ) {
    Point<double>? target;
    LiteCoopFighter? fighter;
    var distance = 10.0;
    final lockedOwner = _nature.faunaTargets[animal.id];
    if (!_assassinVeiled) {
      for (final candidate in hated) {
        if (lockedOwner != null &&
            lockedOwner != (candidate?.account ?? _natureHost)) {
          continue;
        }
        final at = candidate?.position ?? position;
        final id = candidate?.id ?? 0;
        final close = animal.position.distanceTo(at);
        if (close >= distance ||
            inExplorationAtrium(at) ||
            stillnessRingInvisible(id) ||
            _boxHiddenFrom(id, animal.id) ||
            _lineBlocked(animal.position, at) ||
            bushBlocksSight(animal.position, at)) {
          continue;
        }
        target = at;
        fighter = candidate;
        distance = close;
      }
    }
    if (target == null) {
      if (lockedOwner != null) _cancelFaunaStrike(animal);
      return false;
    }

    final reach = animal.radius + .76;
    animal.cooldown = max(0, animal.cooldown - elapsed);
    if (lockedOwner != null) {
      animal.windup = max(0, animal.windup - elapsed);
      if (animal.windup > 0) return true;
      _cancelFaunaStrike(animal);
      animal
        .._strikePose = .18
        ..cooldown = 1.1;
      if (distance <= reach + .25) {
        _natureHit(fighter, animal.kind == LiteEnemyKind.gambio ? 6 : 8);
      }
      return true;
    }
    if (distance <= reach) {
      if (animal.cooldown <= 0) {
        _nature.faunaTargets[animal.id] = fighter?.account ?? _natureHost;
        animal
          ..attackTarget = target
          ..windup = .34;
      }
      return true;
    }
    animal.position = _move(
      animal.position,
      LiteRun._unit(target - animal.position) * (animal.kind.speed * elapsed),
      animal.radius,
    );
    return true;
  }

  void _cancelFaunaStrike(LiteEnemy animal) {
    _nature.faunaTargets.remove(animal.id);
    animal
      ..windup = 0
      ..attackTarget = null;
  }

  void _tickMotherNature(double elapsed) {
    final floor = visibleCampaignFloor;
    if (floor < _natureFirstFloor ||
        finished ||
        restHub ||
        goblinCamp ||
        inBanditEscape) {
      return;
    }
    final hated = _hatedNaturePlayers;
    final owners = hated
        .map((fighter) => fighter?.account ?? _natureHost)
        .toSet();
    _nature.cues.removeWhere((owner, _) => !owners.contains(owner));
    final depth = floor - _natureFirstFloor;
    final interval = max(7.5, 24.0 - depth * .68);
    for (final fighter in hated) {
      final owner = fighter?.account ?? _natureHost;
      final at = fighter?.position ?? position;
      if (_nature.cues[owner] case final cue?) {
        final remaining = cue.seconds - elapsed;
        if (remaining > 1e-8) {
          _nature.cues[owner] = LiteNatureCue._(
            cue.center,
            remaining,
            cue.striking,
            duration: cue._duration,
          );
          continue;
        }
        if (cue.striking) {
          _nature.cues.remove(owner);
        } else {
          _nature.cues[owner] = LiteNatureCue._(
            cue.center,
            _natureImpactSeconds,
            true,
            duration: _natureImpactSeconds,
          );
          if (!inExplorationAtrium(at)) {
            if (at.distanceTo(cue.center) > cue.radius) {
              _nature.recordDodge(owner);
            } else {
              // This attack already scales with the target's maximum Life.
              // Keep the existing guard, shields, and invulnerability checks.
              final damage =
                  (fighter?.maxHp ?? maxHp) * _natureDamageFraction;
              _natureHit(fighter, damage / _floorDamageScale);
            }
          }
          _nature.cooldowns[owner] = interval;
        }
        continue;
      }
      if (inExplorationAtrium(at)) continue;
      final remaining =
          min(_nature.cooldowns[owner] ?? interval, interval) - elapsed;
      _nature.cooldowns[owner] = max(0, remaining);
      if (remaining <= 0) {
        final duration = _nature.warningSeconds(owner);
        _nature.cues[owner] = LiteNatureCue._(
          at,
          duration,
          false,
          duration: duration,
        );
        message =
            'Mano di Madre Natura · la terra trema sotto ${fighter?.name ?? 'di te'}.';
      }
    }
  }

  void _natureHit(LiteCoopFighter? fighter, double damage) {
    if (fighter == null) {
      _damagePlayer(damage);
    } else {
      _hitAlly(fighter, damage);
    }
  }
}
