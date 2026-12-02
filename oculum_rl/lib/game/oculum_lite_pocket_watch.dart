part of 'oculum_lite_run.dart';

class _LiteWatchHit {
  static const _stareyesSource = 'source:stareyes';

  final int enemy;
  final double amount, launch;
  final bool owner, vampire, force, spectral, boost, fromStareyes;
  final bool targetedBoarBelly;
  final int? source, volley;
  final Point<double>? origin;
  final List<LiteCondition> hitConditions;
  final _LiteHitElement hitElement;

  const _LiteWatchHit.at(this.enemy, this.amount, this.owner, this.source,
    this.vampire, this.volley, this.origin, this.force, this.launch, this.spectral,
    this.boost, this.hitConditions, this.hitElement, {
      this.fromStareyes = false, this.targetedBoarBelly = false});

  List<Object?> get frame => [
    enemy, amount, owner, source, vampire, volley,
    if (origin case final p?) _savePoint(p) else null,
    force, launch, spectral, boost,
    if (fromStareyes)
      [for (final condition in hitConditions) condition.name, _stareyesSource]
    else if (hitConditions.length == 1)
      hitConditions.single.name
    else if (hitConditions.length > 1)
      [for (final condition in hitConditions) condition.name],
    if (hitElement != _LiteHitElement.physical || targetedBoarBelly) ...[
      if (hitConditions.isEmpty && !fromStareyes) null,
      hitElement.name,
    ],
    if (targetedBoarBelly) true,
  ];

  static _LiteWatchHit? read(Object? value) {
    if (value is! List || value.length < 11 || value.length > 14 ||
        value[0] is! int) return null;
    final amount = _num(value[1]);
    if (amount <= 0 || !amount.isFinite) return null;
    final conditions = switch (value.length < 12 ? null : value[11]) {
      final String name => {name},
      final List names => names.whereType<String>().toSet(),
      _ => const <String>{},
    };
    final element = value.length >= 13
        ? _enum(_LiteHitElement.values, value[12], _LiteHitElement.physical)
        : _LiteHitElement.physical;
    return _LiteWatchHit.at(value[0] as int, amount, value[2] == true,
      value[3] as int?, value[4] == true, value[5] as int?,
      value[6] == null ? null : _point(value[6]), value[7] == true,
      _num(value[8]), value[9] == true, value[10] == true,
      LiteCondition.values.where((kind) => conditions.contains(kind.name)).toList(),
      element, fromStareyes: conditions.contains(_stareyesSource),
      targetedBoarBelly: value.length == 14 && value[13] == true);
  }
}

class _LitePocketWatch {
  double remaining = 0;
  double frozenAt = 0;
  final hits = <_LiteWatchHit>[];
  final pushes = <int, Point<double>>{};
  bool get active => remaining > 1e-9;

  void clear() {
    remaining = frozenAt = 0;
    hits.clear();
    pushes.clear();
  }

  Map<String, Object?> get frame => {
    'remaining': remaining, 'frozenAt': frozenAt,
    'hits': hits.map((hit) => hit.frame).toList(),
    'pushes': {
      for (final entry in pushes.entries)
        entry.key.toString(): _savePoint(entry.value),
    },
  };

  void restore(Object? raw) {
    clear();
    if (raw is! Map) return;
    remaining = _num(raw['remaining']).clamp(0.0, 3.0);
    if (!active) return;
    frozenAt = _num(raw['frozenAt']);
    hits.addAll(_list(raw['hits']).map(_LiteWatchHit.read).nonNulls);
    if (raw['pushes'] case final Map entries) {
      for (final entry in entries.entries) {
        final id = int.tryParse(entry.key.toString());
        if (id != null) pushes[id] = _point(entry.value);
      }
    }
  }
}

extension LitePocketWatch on LiteRun {
  bool get pocketWatchActive => _pocketWatch.active;
  double get pocketWatchRemaining => _pocketWatch.remaining;
  double get pocketWatchEnemyTime => pocketWatchActive ? _pocketWatch.frozenAt : time;

  void _activatePocketWatch(LiteCoopFighter? owner) {
    if (!hasSecretRelic(LiteSecretRelic.pocketWatch, owner)) return;
    if (!pocketWatchActive) _pocketWatch.frozenAt = time;
    _pocketWatch.remaining = 3;
  }

  Point<double> _moveEnemyFromImpact(LiteEnemy enemy, Point<double> delta) {
    if (pocketWatchActive && enemies.contains(enemy)) {
      _pocketWatch.pushes.update(enemy.id, (before) => before + delta,
        ifAbsent: () => delta);
      return enemy.position;
    }
    return _move(enemy.position, delta, enemy.radius);
  }

  void _tickPocketWatch(double seconds) {
    if (!pocketWatchActive) return;
    final watch = _pocketWatch;
    watch.remaining = max(0, watch.remaining - seconds);
    if (watch.active) return;
    final targets = {for (final enemy in enemies) enemy.id: enemy};
    final strikes = List<_LiteWatchHit>.of(watch.hits);
    final pushes = Map<int, Point<double>>.of(watch.pushes);
    watch.clear();
    for (final strike in strikes) {
      final enemy = targets[strike.enemy];
      if (enemy == null || enemy.hp <= 0) continue;
      _hitEnemy(enemy, strike.amount, ownerCanHeal: strike.owner,
        sourceCloneId: strike.source, vampireStrike: strike.vampire,
        lusierVolley: strike.volley, impactFrom: strike.origin,
        forceImpact: strike.force, launch: strike.launch,
        spectralStrike: strike.spectral, briganteBoost: strike.boost,
        hitConditions: strike.hitConditions, hitElement: strike.hitElement,
        targetedBoarBelly: strike.targetedBoarBelly);
      final caster = strike.owner ? 0 : strike.source;
      if (strike.fromStareyes && caster != null && enemy.hp <= 0) {
        _learnStareyesDefeat(enemy, caster);
      }
    }
    for (final entry in pushes.entries) {
      final enemy = targets[entry.key];
      if (enemy == null || enemy.hp <= 0) continue;
      enemy.position = _moveEnemyFromImpact(enemy, entry.value);
    }
  }

  double _pocketWatchShotTime(LiteProjectile shot, double elapsed) {
    if (!shot.fromEnemy || shot.direction.magnitude <= 1e-9) return elapsed;
    bool aboutToHit(Point<double> at) {
      final toward = at - shot.position;
      if (toward.magnitude > 2) return false;
      final aim = LiteRun._unit(shot.direction);
      final lead = toward.x * aim.x + toward.y * aim.y;
      final cross = toward.x * aim.y - toward.y * aim.x;
      return lead >= 0 && cross.abs() < LiteRun._playerRadius + .30;
    }
    if (!hostDown && hasSecretRelic(LiteSecretRelic.pocketWatch) && aboutToHit(position)) {
      return elapsed * .42;
    }
    for (final fighter in coopFighters) {
      if (fighter.connected && fighter.hp > 0 &&
          hasSecretRelic(LiteSecretRelic.pocketWatch, fighter) && aboutToHit(fighter.position)) {
        return elapsed * .42;
      }
    }
    return elapsed;
  }
}
