part of 'oculum_lite_run.dart';

/// Transient exploration sight derived from a single living player.
class LiteHiresSight {
  const LiteHiresSight._(this._run, this.origin);

  static const radius = 6.0;
  final LiteRun _run;
  final Point<double> origin;

  bool illuminates(Point<double> target, {LiteObstacle? surface}) =>
      target.x.isFinite &&
      target.y.isFinite &&
      LiteRun._distanceSquared(origin, target) <= radius * radius &&
      !_run._lineBlocked(origin, target, overGaps: true, ignoredWall: surface);

  Iterable<LiteFloorTrap> get traps sync* {
    for (final (index, site) in _run.suspendedTrapSites.indexed) {
      if (illuminates(site)) yield _run._floorTrap(index, site);
    }
  }

  Iterable<LiteObstacle> get hiddenDetails => _run.obstacles.where(
    (wall) =>
        (wall.secretGate || wall.secretRosterCoverOwner != null) &&
        illuminates(wall.center, surface: wall),
  );

  Iterable<LiteFloorPlatform> get hiddenSupports sync* {
    final route = _run.hiddenTreasureRoute;
    if (route == null || _run.secretRoomRevealed) return;
    for (final platform in _run._treasureBridge(route)) {
      final near = Point<double>(
        origin.x.clamp(platform.left, platform.right),
        origin.y.clamp(platform.top, platform.bottom),
      );
      if (illuminates(near)) yield platform;
    }
  }
}

extension LiteHiresExploration on LiteRun {
  LiteHiresSight? hiresSightFor(int actorId) {
    if (finished || restHub || shopOpen) return null;
    final fighter = _coopFighterById(actorId);
    if (actorId != 0 && (fighter == null || !fighter.connected)) return null;
    if ((fighter?.hero ?? hero) != LiteHero.hires ||
        (fighter?.hp ?? hp) <= 0 ||
        isGhost(fighter)) {
      return null;
    }
    return LiteHiresSight._(this, fighter?.position ?? position);
  }
}

String _hiresUnlockFor(String account) =>
    '${LiteRun.heroUnlockKey(LiteHero.hires)}:$account';

extension _LiteHiresCombat on LiteRun {
  Point<double>? _hiresBlastSite(Point<double> source, Point<double> target) {
    final delta = target - source;
    final distance = delta.magnitude;
    if (!distance.isFinite || distance < .50) return null;
    final endpoint = source + delta * (min(distance, 7.5) / distance);
    if (_blocked(endpoint, .12) ||
        _lineBlocked(source, endpoint, overGaps: true)) {
      return null;
    }
    return endpoint;
  }

  void _hiresBlast(Point<double> endpoint, LiteCoopFighter? fighter) {
    _encounterNoise(endpoint, 11);
    _recordImpact(LiteImpactTarget.explosion, _nextId++, endpoint);
    _openBurst(
      endpoint,
      1.65,
      16 + 2.0 * (fighter?.level ?? level),
      fighter?.id ?? 0,
      push: .95,
      hitElement: _LiteHitElement.magic,
    );
  }
}
