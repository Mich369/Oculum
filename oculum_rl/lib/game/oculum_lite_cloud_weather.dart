part of 'oculum_lite_run.dart';

enum LiteCloudWeatherPhase { quiet, warning, storm }

class _LiteCloudWeatherState {
  _LiteCloudWeatherState(this.centers, List<LiteBush> existingShelters)
    : shelters = List.unmodifiable([
        ...existingShelters,
        for (final (index, center) in centers.indexed)
          LiteBush(90 + index, LiteBushKind.nuvola, center, _radiusX, _radiusY),
      ]);

  static const _quiet = 2.4;
  static const _warning = 1.2;
  static const _storm = 4.0;
  static const _stormAt = _quiet + _warning;
  static const _end = _stormAt + _storm;
  static const _firstPulse = _stormAt + .25;
  static const _pulseEvery = 1.0;
  static const _maxPulses = 4;
  static const _flash = .24;
  static const _radiusX = 1.1;
  static const _radiusY = .8;
  static const _maxShelters = 24;
  static const _maxStrikes = 6;

  final List<Point<double>> centers;
  final List<LiteBush> shelters;
  double elapsed = 0;
  int pulses = 0;
  List<Point<double>> strikes = const [];

  LiteCloudWeatherPhase get phase {
    if (elapsed < _quiet || elapsed >= _end) {
      return LiteCloudWeatherPhase.quiet;
    }
    return elapsed < _stormAt
        ? LiteCloudWeatherPhase.warning
        : LiteCloudWeatherPhase.storm;
  }

  double get remaining => switch (phase) {
    LiteCloudWeatherPhase.quiet => 0,
    LiteCloudWeatherPhase.warning => _stormAt - elapsed,
    LiteCloudWeatherPhase.storm => _end - elapsed,
  };

  double get flash => phase != LiteCloudWeatherPhase.storm || pulses == 0
      ? 0
      : max(0, _pulseAt(pulses - 1) + _flash - elapsed);

  static double _pulseAt(int index) => _firstPulse + index * _pulseEvery;

  static int _pulsesAt(double elapsed) {
    if (elapsed < _firstPulse) return 0;
    return min(_maxPulses, (elapsed - _firstPulse).floor() + 1);
  }

  List<Object> get frame => [
    elapsed,
    centers.map(_savePoint).toList(),
    if (flash > 0 && strikes.isNotEmpty) strikes.map(_savePoint).toList(),
  ];

  static _LiteCloudWeatherState? read(
    Object? frame,
    List<LiteBush> existingShelters,
  ) {
    if (frame is! List || frame.length < 2) return null;
    final elapsed = _num(frame[0], -1);
    if (elapsed < 0 || elapsed > _end) return null;
    final centers = _readPoints(frame[1], _maxShelters);
    if (centers.length + existingShelters.length < 2) return null;
    final state = _LiteCloudWeatherState(centers, existingShelters)
      ..elapsed = elapsed
      // Past pulses are represented by elapsed time, irrespective of flash.
      ..pulses = _pulsesAt(elapsed);
    if (state.flash > 0 && frame.length > 2) {
      state.strikes = _readPoints(frame[2], _maxStrikes);
    }
    return state;
  }

  static List<Point<double>> _readPoints(Object? values, int limit) =>
      List.unmodifiable([
        for (final raw in _list(values).take(limit))
          if (raw is List &&
              raw.length == 2 &&
              raw.every((value) => value is num && value.isFinite))
            _point(raw),
      ]);
}

extension LiteCloudWeather on LiteRun {
  bool get _inCloudWeatherRoom =>
      !inSecretAct && thirdEncounter?.region == LiteThirdRegion.nuvole;

  _LiteCloudWeatherState? get _roomCloudWeather =>
      _inCloudWeatherRoom ? _cloudWeather : null;

  LiteCloudWeatherPhase get cloudWeatherPhase =>
      _roomCloudWeather?.phase ?? LiteCloudWeatherPhase.quiet;

  double get cloudWeatherRemaining => _roomCloudWeather?.remaining ?? 0;
  int get cloudWeatherPulse => _roomCloudWeather?.pulses ?? 0;
  double get cloudWeatherFlash => _roomCloudWeather?.flash ?? 0;

  List<LiteBush> get _existingCloudShelters =>
      hasCloudCircuit ? LiteConcealment._cloudCircuitMists : const [];

  List<LiteBush> get cloudWeatherShelters => !_inCloudWeatherRoom || restHub
      ? const []
      : _roomCloudWeather?.shelters ?? _existingCloudShelters;

  List<Point<double>> get cloudWeatherStrikes =>
      cloudWeatherFlash > 0 ? _roomCloudWeather!.strikes : const [];

  bool isCloudWeatherSheltered(Point<double> at) =>
      cloudWeatherShelters.any((shelter) => shelter.contains(at));

  bool _isSafeFromCloudWeather(Point<double> at) =>
      restHub ||
      inExplorationAtrium(at) ||
      powerWellAt(at) ||
      switch (thirdMarket) {
        (_, final market, _) =>
          LiteRun._distanceSquared(market, at) <= _square(2),
        null => false,
      };

  void _prepareCloudWeather() {
    _cloudWeather = null;
    if (!_inCloudWeatherRoom) return;
    final forecast = _LiteRandom(seed ^ thirdRoom * 22877 ^ 0x4ab79)
      ..nextDouble();
    if (forecast.nextInt(5) != 0) return;
    final existing = _existingCloudShelters;
    final centers = _placeCloudWeatherShelters(existing);
    // A storm requires at least two usable places to get out of the open.
    if (centers.length + existing.length >= 2) {
      _cloudWeather = _LiteCloudWeatherState(centers, existing);
    }
  }

  List<Point<double>> _placeCloudWeatherShelters(List<LiteBush> existing) {
    final centers = <Point<double>>[];
    final occupied = [for (final shelter in existing) shelter.center];
    const radius = _LiteCloudWeatherState._radiusX;
    const clearance = radius + LiteRun._playerRadius;
    const separation = 4.4;
    final walkable = usesSuspendedFloor ? _cloudWalkableSlabs() : null;

    bool add(Point<double> at) {
      if (centers.length == _LiteCloudWeatherState._maxShelters ||
          _isSafeFromCloudWeather(at) ||
          (walkable != null && !walkable.any((slab) => slab.contains(at))) ||
          _blocked(at, clearance) ||
          occupied.any(
            (point) =>
                LiteRun._distanceSquared(point, at) < _square(separation),
          )) {
        return false;
      }
      occupied.add(at);
      centers.add(at);
      return true;
    }

    // Leave room beside the permanent stone, with enough floor for the whole
    // ring. Existing walk paths and collision stay as generated.
    for (final wall in obstacles) {
      if (!wall.fixedMap ||
          wall.breakable ||
          wall.atriumBarrier ||
          wall.dashGap ||
          wall.secretGate ||
          wall.solarGate) {
        continue;
      }
      final center = wall.center;
      [
        Point(wall.left + wall.width + clearance + .05, center.y),
        Point(wall.left - clearance - .05, center.y),
        Point(center.x, wall.top + wall.height + clearance + .05),
        Point(center.x, wall.top - clearance - .05),
      ].any(add);
    }

    // Broad solid slabs can have a marked low recess where no standalone
    // cover survived generation. Narrow bridges and jump-only islands do not.
    if (walkable != null) {
      for (final slab in walkable) {
        if (slab.bridge) continue;
        [
          for (final y in [.5, .27, .73])
            for (final x in [.5, .27, .73])
              Point(
                slab.left + (slab.right - slab.left) * x,
                slab.top + (slab.bottom - slab.top) * y,
              ),
        ].any(add);
      }
    } else {
      for (final anchor in const <Point<double>>[
        Point(4.8, 5),
        Point(7.5, 16.8),
        Point(15.1, 6.2),
        Point(17.5, 16.1),
        Point(25, 7.3),
        Point(23.5, 16.5),
      ]) {
        add(_bossHallPoint(anchor));
      }
    }
    return centers;
  }

  // Jump-only islands do not count as shelter approaches. Follow contiguous
  // ground from the entrance through seams at least one player wide.
  Set<LiteFloorPlatform> _cloudWalkableSlabs() {
    final platforms = visibleSuspendedPlatforms;
    final reached = platforms.where((p) => p.contains(_floorSpawn)).toSet();
    final pending = reached.toList();
    const diameter = 2 * LiteRun._playerRadius;
    for (var index = 0; index < pending.length; index++) {
      final current = pending[index];
      for (final next in platforms) {
        if (reached.contains(next)) continue;
        final x = min(current.right, next.right) - max(current.left, next.left);
        final y = min(current.bottom, next.bottom) - max(current.top, next.top);
        if ((x >= diameter && y >= 0) || (y >= diameter && x >= 0)) {
          reached.add(next);
          pending.add(next);
        }
      }
    }
    return reached;
  }

  void _tickCloudWeather(double seconds) {
    final weather = _roomCloudWeather;
    if (weather == null ||
        weather.elapsed >= _LiteCloudWeatherState._end ||
        restHub ||
        pocketWatchActive) {
      return;
    }
    if (weather.elapsed < _LiteCloudWeatherState._quiet &&
        !_cloudWeatherCombatantOutsideSafeArea()) {
      return;
    }
    weather.elapsed = min(
      _LiteCloudWeatherState._end,
      weather.elapsed + seconds,
    );
    final reached = _LiteCloudWeatherState._pulsesAt(weather.elapsed);
    if (reached > weather.pulses) {
      weather.pulses = reached;
      _applyCloudWeatherPulse(weather);
    } else if (weather.flash == 0) {
      weather.strikes = const [];
    }
  }

  bool _cloudWeatherCombatantOutsideSafeArea() =>
      (hp > 0 && !_isSafeFromCloudWeather(position)) ||
      coopFighters.any(
        (fighter) =>
            !fighter.hired &&
            fighter.connected &&
            fighter.hp > 0 &&
            !_isSafeFromCloudWeather(fighter.position),
      );

  bool _exposedToCloudWeather(Point<double> at) =>
      !_isSafeFromCloudWeather(at) && !isCloudWeatherSheltered(at);

  void _applyCloudWeatherPulse(_LiteCloudWeatherState weather) {
    final exposedHost = hp > 0 && _exposedToCloudWeather(position);
    final guests = [
      for (final fighter in coopFighters)
        if (!fighter.hired &&
            fighter.connected &&
            fighter.hp > 0 &&
            _exposedToCloudWeather(fighter.position))
          fighter,
    ];
    weather.strikes = List.unmodifiable([
      if (exposedHost) position,
      for (final fighter in guests) fighter.position,
    ]);
    final damage = 7 * difficulty.enemyStrength;
    if (exposedHost) {
      _damagePlayer(
        damage,
        terrainImpact: true,
        element: LiteDamageElement.fulmine,
      );
    }
    for (final fighter in guests) {
      if (fighter._movementProtection > 0) continue;
      _hitAlly(
        fighter,
        damage,
        terrainImpact: true,
        element: LiteDamageElement.fulmine,
      );
    }
  }
}
