part of 'oculum_lite_run.dart';

enum LiteFieldEventKind {
  waxPinata('Pignatta di cera', 7),
  runawayEcho('Fuggiasco del Riflesso', 14);

  const LiteFieldEventKind(this.label, this.duration);
  final String label;
  final double duration;
}

enum LiteFieldEventPhase { ready, active, won, expired }

class LiteFieldEcho {
  LiteFieldEcho._(this.position, this.real, this.phase);
  Point<double> position;
  final bool real;
  final double phase;
  double heading = 0;

  List<Object> get _frame => [_savePoint(position), real, phase, heading];
}

class LiteFieldEvent {
  LiteFieldEvent._(this._arena, this.kind, this.position);

  final String _arena;
  final LiteFieldEventKind kind;
  final Point<double> position;
  LiteFieldEventPhase _phase = LiteFieldEventPhase.ready;
  double _elapsed = 0;
  final _scores = <int, int>{};
  final _recentHits = <int, double>{};
  final _echoes = <LiteFieldEcho>[];
  int _wave = 0;

  LiteFieldEventPhase get phase => _phase;
  double get elapsed => _elapsed;
  double get remaining => kind.duration - _elapsed;
  int get score => _scores.values.fold(0, (total, value) => total + value);
  bool get rhythmLit => (_elapsed % .88) < .26;
  Iterable<LiteFieldEcho> get echoes => UnmodifiableListView(_echoes);

  String get command => switch ((_phase, kind)) {
    (LiteFieldEventPhase.ready, _) => 'R · Avvia ${kind.label}',
    (LiteFieldEventPhase.active, LiteFieldEventKind.waxPinata) =>
      'Attacca quando brilla · ${remaining.ceil()} s · $score punti',
    (LiteFieldEventPhase.active, LiteFieldEventKind.runawayEcho) =>
      'R · Cattura quello con la scia dorata · ${remaining.ceil()} s',
    (LiteFieldEventPhase.won, _) => 'Sfida completata',
    (LiteFieldEventPhase.expired, _) => 'Tempo scaduto',
  };

  Map<String, Object> get _frame => {
    'arena': _arena,
    'kind': kind.name,
    'position': _savePoint(position),
    'phase': _phase.name,
    'time': _elapsed,
    if (_scores.isNotEmpty)
      'scores': {for (final e in _scores.entries) '${e.key}': e.value},
    if (_recentHits.isNotEmpty)
      'recent': {for (final e in _recentHits.entries) '${e.key}': e.value},
    if (_echoes.isNotEmpty)
      'echoes': _echoes.map((echo) => echo._frame).toList(),
    if (_wave > 0) 'wave': _wave,
  };

  static LiteFieldEvent? _read(Object? value, String arena) {
    if (value is! Map ||
        value['arena'] != arena ||
        value['position'] is! List) {
      return null;
    }
    final kind = LiteFieldEventKind.values
        .where((event) => event.name == value['kind'])
        .firstOrNull;
    if (kind == null) return null;
    final event = LiteFieldEvent._(arena, kind, _point(value['position']))
      .._phase = _enum(
        LiteFieldEventPhase.values,
        value['phase'],
        LiteFieldEventPhase.ready,
      )
      .._elapsed = _num(value['time']).clamp(0, kind.duration)
      .._wave = _int(value['wave']).clamp(0, 8);
    if (value['scores'] case final Map scores) {
      for (final e in scores.entries.take(LiteRun.maxCoopPlayers)) {
        final id = int.tryParse(e.key.toString());
        if (id != null && id >= 0) {
          event._scores[id] = _int(e.value).clamp(1, 40);
        }
      }
    }
    if (value['recent'] case final Map hits) {
      for (final e in hits.entries.take(LiteRun.maxCoopPlayers)) {
        final id = int.tryParse(e.key.toString());
        if (id != null && id >= 0) {
          event._recentHits[id] = _num(e.value).clamp(0, event.elapsed);
        }
      }
    }
    for (final row in _list(value['echoes']).take(4)) {
      if (row is! List || row.length != 4 || row[0] is! List) continue;
      event._echoes.add(
        LiteFieldEcho._(_point(row[0]), row[1] == true, _num(row[2]))
          ..heading = _num(row[3]),
      );
    }
    return event;
  }
}

extension LiteFieldEvents on LiteRun {
  LiteFieldEvent? get fieldEvent => switch (_fieldEvent) {
    final event? when event._arena == inputArena && !usesSubArena => event,
    _ => null,
  };

  void _placeFieldEvent() {
    _fieldEvent = null;
    if (!usesExplorableFloor ||
        usesSubArena ||
        _legacyHasSecretRoom ||
        bossRushActive ||
        isFinalFloor) {
      return;
    }
    final rng = _LiteRandom(seed ^ ((stage + 3) * 78211))..nextDouble();
    if (rng.nextInt(100) >= 38) return;
    final kind = LiteFieldEventKind
        .values[rng.nextInt(LiteFieldEventKind.values.length)];
    final candidates = [
      floorPoint(const Point(5.0, 13.6)),
      floorPoint(const Point(7.0, 8.0)),
      floorPoint(const Point(10.5, 15.5)),
      floorPoint(const Point(28.6, 14.4)),
      floorPoint(const Point(27.1, 8.4)),
    ];
    final start = rng.nextInt(candidates.length);
    for (var i = 0; i < candidates.length; i++) {
      final at = candidates[(start + i) % candidates.length];
      final clearance = kind == LiteFieldEventKind.runawayEcho ? 1.5 : .83;
      if (_blocked(at, clearance) ||
          inExplorationAtrium(at) ||
          portalPosition.distanceTo(at) < 4.5 ||
          explorationLandmarks.any(
            (site) => site.position.distanceTo(at) < 2.6,
          ) ||
          floorChests.any((chest) => chest.position.distanceTo(at) < 2.0)) {
        continue;
      }
      _fieldEvent = LiteFieldEvent._(inputArena, kind, at);
      return;
    }
  }

  bool _validFieldParticipant(LiteCoopFighter? actor) =>
      !finished &&
      !shopOpen &&
      actor?.connected != false &&
      canActAsFighter(actor) &&
      !_dashLandings.containsKey(actor?.id ?? 0);

  LiteFieldEcho? _reachableFieldEcho(LiteFieldEvent event, Point<double> from) {
    LiteFieldEcho? nearest;
    var range = 1.05;
    for (final echo in event._echoes) {
      final distance = echo.position.distanceTo(from);
      if (distance <= range &&
          !_lineBlocked(from, echo.position) &&
          !bushBlocksSight(from, echo.position)) {
        range = distance;
        nearest = echo;
      }
    }
    return nearest;
  }

  bool canUseFieldEvent([LiteCoopFighter? actor]) {
    final event = fieldEvent;
    if (event == null || !_validFieldParticipant(actor)) return false;
    final at = actor?.position ?? position;
    if (coopPortalOpen && at.distanceTo(portalPosition) < 2.2) {
      return false;
    }
    if (event.phase == LiteFieldEventPhase.ready) {
      return at.distanceTo(event.position) <= 1.30 &&
          !_lineBlocked(at, event.position) &&
          !bushBlocksSight(at, event.position);
    }
    return event.phase == LiteFieldEventPhase.active &&
        event.kind == LiteFieldEventKind.runawayEcho &&
        event.elapsed >= .80 &&
        _reachableFieldEcho(event, at) != null;
  }

  bool useFieldEvent([LiteCoopFighter? fighter]) {
    if (!canUseFieldEvent(fighter)) return false;
    final event = fieldEvent!;
    if (event.phase == LiteFieldEventPhase.ready) {
      event._phase = LiteFieldEventPhase.active;
      if (event.kind == LiteFieldEventKind.runawayEcho) {
        event._echoes.add(LiteFieldEcho._(event.position, true, 0));
        _scatterFieldEchoes(event);
      }
      message = '${event.kind.label} · Sfida iniziata.';
      return true;
    }
    final echo = _reachableFieldEcho(event, fighter?.position ?? position)!;
    if (!echo.real) {
      event._echoes.remove(echo);
      message = 'L’esca si sfalda · Segui le orme dorate.';
      return true;
    }
    event._phase = LiteFieldEventPhase.won;
    event._echoes.clear();
    _awardFieldObser(45, fighter);
    final kit = fighter?.supply ?? supply;
    kit.scrolls.update(
      LiteScroll.velo,
      (count) => count + 1,
      ifAbsent: () => 1,
    );
    final catcher = fighter == null ? 'Hai' : '${fighter.name} ha';
    message = '$catcher catturato il Fuggiasco · 45 Obser e Velo.';
    return true;
  }

  void _awardFieldObser(int amount, LiteCoopFighter? fighter) {
    if (fighter == null) {
      obser += amount;
    } else {
      fighter.obser += amount;
    }
  }

  void _scatterFieldEchoes(LiteFieldEvent event) {
    final real = event._echoes.first;
    event._wave++;
    final angle = (event._wave * 1.49 + (seed % 9) * .37) % (2 * pi);
    for (final (index, side) in [-1, 1, 3].indexed) {
      final bearing = angle + side * .93;
      final spawn = _move(
        real.position,
        Point(cos(bearing), sin(bearing)) * (1.15 + index * .23),
        .24,
      );
      event._echoes.add(LiteFieldEcho._(spawn, false, bearing));
    }
  }

  void _tickFieldEvent(double seconds) {
    final event = fieldEvent;
    if (event == null || event.phase != LiteFieldEventPhase.active) return;
    event._elapsed = min(event.kind.duration, event._elapsed + seconds);
    if (event.remaining <= 1e-9) {
      event._elapsed = event.kind.duration;
      _resolveFieldTimer(event);
      return;
    }
    if (event.kind != LiteFieldEventKind.runawayEcho || event._echoes.isEmpty) {
      return;
    }
    if (event._wave <= (event.elapsed / 3.65).floor()) {
      event._echoes.removeWhere((echo) => !echo.real);
      _scatterFieldEchoes(event);
    }
    final living = [
      if (canActAsFighter()) position,
      for (final fighter in coopFighters)
        if (fighter.connected && canActAsFighter(fighter)) fighter.position,
    ];
    for (final echo in event._echoes) {
      final offset = echo.position - event.position;
      final theta =
          echo.phase +
          event.elapsed * (echo.real ? 2.0 : 2.65) +
          (seed % 19) * .57;
      var direction = Point(cos(theta), sin(theta));
      var nearest = 9.0;
      for (final player in living) {
        final distance = player.distanceTo(echo.position);
        if (distance < nearest && distance > .1) {
          nearest = distance;
          direction = LiteRun._unit(
            direction * .65 +
                LiteRun._unit(echo.position - player) *
                    (echo.real ? 1.24 : .80),
          );
        }
      }
      if (offset.magnitude > 3.6) {
        direction = LiteRun._unit(
          direction * .45 - LiteRun._unit(offset) * 1.25,
        );
      }
      final previous = echo.position;
      echo.position = _chooseLane(
        previous,
        direction,
        seconds * (echo.real ? 3.0 : 3.4),
        .24,
        rightFirst: echo.real,
      );
      final motion = echo.position - previous;
      if (motion.magnitude > .001) echo.heading = atan2(motion.y, motion.x);
    }
  }

  void _resolveFieldTimer(LiteFieldEvent event) {
    if (event.kind == LiteFieldEventKind.runawayEcho || event._scores.isEmpty) {
      event._phase = LiteFieldEventPhase.expired;
      event._echoes.clear();
      message = '${event.kind.label} · Tempo scaduto.';
      return;
    }
    event._phase = LiteFieldEventPhase.won;
    for (final entry in event._scores.entries) {
      final fighter = _coopFighterById(entry.key);
      if (entry.key != 0 && fighter == null) continue;
      final score = entry.value;
      _awardFieldObser(5 + score * 3, fighter);
      if (score >= 8) {
        final kit = fighter?.supply ?? supply;
        kit.scrolls.update(
          LiteScroll.dardo,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }
    }
    message =
        'Pignatta aperta · ${event.score} punti. Premiate le abilità di chi ha colpito.';
  }

  LiteFieldEvent? get _activePinata => switch (fieldEvent) {
    final event?
        when event.kind == LiteFieldEventKind.waxPinata &&
            event.phase == LiteFieldEventPhase.active =>
      event,
    _ => null,
  };

  void _scorePinata(LiteFieldEvent event, int id) {
    if (event.elapsed - (event._recentHits[id] ?? -1) < .38) return;
    event._recentHits[id] = event.elapsed;
    event._scores.update(
      id,
      (score) => score + (event.rhythmLit ? 2 : 1),
      ifAbsent: () => event.rhythmLit ? 2 : 1,
    );
    _recordImpact(LiteImpactTarget.fissure, _nextId++, event.position);
  }

  bool _pinataProjectile(LiteProjectile shot, Point<double> next) {
    final event = _activePinata;
    if (event == null ||
        shot.fromEnemy ||
        shot.damage <= 0 ||
        next.distanceTo(event.position) > .70) {
      return false;
    }
    final fighter = shot.ownerCanHeal
        ? null
        : _coopFighterById(shot.sourceCloneId);
    if ((!shot.ownerCanHeal && fighter == null) ||
        !_validFieldParticipant(fighter)) {
      return false;
    }
    if (_lineBlocked(shot.position, event.position)) return false;
    _scorePinata(event, fighter?.id ?? 0);
    return true;
  }
}
