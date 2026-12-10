part of 'oculum_lite_run.dart';

enum LitePatalpaPose { bipede, scava, emerge, pasto }

enum _PatalpaPreyKind { host, guest, monster, npc, companion }

typedef _PatalpaPrey = ({_PatalpaPreyKind kind, int id, Point<double> at});

class _LitePatalpaState {
  int meals = 0;
  LitePatalpaPose pose = LitePatalpaPose.bipede;
  double remaining = 0;
  double nextMeal = 0;
  (_PatalpaPreyKind, int)? prey;

  void stop() {
    pose = LitePatalpaPose.bipede;
    remaining = 0;
    prey = null;
  }

  List<Object?> get frame => [
    meals,
    pose.name,
    remaining,
    nextMeal,
    prey?.$1.name,
    prey?.$2,
  ];

  static _LitePatalpaState? read(Object? data) {
    if (data is! List || data.length != 6) return null;
    final state = _LitePatalpaState()
      ..meals = _int(data[0]).clamp(0, 1000000)
      ..pose = _enum(LitePatalpaPose.values, data[1], LitePatalpaPose.bipede)
      ..remaining = _num(data[2]).clamp(0.0, LitePatalpaCombat.mealDuration)
      ..nextMeal = _num(data[3]).clamp(0.0, LitePatalpaCombat.mealRecovery);
    final kind = _PatalpaPreyKind.values
        .where((kind) => kind.name == data[4])
        .firstOrNull;
    final id = data[5];
    if (state.pose == LitePatalpaPose.pasto) {
      if (kind == null ||
          id is! int ||
          id < 0 ||
          kind == _PatalpaPreyKind.npc && id >= LiteRestStation.values.length) {
        state.stop();
      } else {
        state.prey = (kind, id);
      }
    }
    return state;
  }
}

extension LitePatalpaPresentation on LiteEnemy {
  LitePatalpaPose get patalpaPose => _patalpa?.pose ?? LitePatalpaPose.bipede;
  int get patalpaMeals => _patalpa?.meals ?? 0;
  double get patalpaScale => 1 + min(.65, patalpaMeals * .085);
  double get patalpaMealRemaining =>
      patalpaPose == LitePatalpaPose.pasto ? _patalpa!.remaining : 0;
  double get patalpaPoseRemaining => _patalpa?.remaining ?? 0;
  double get _patalpaDamageScale => 1 + min(1.2, patalpaMeals * .15);
  double get _patalpaMoveScale => 1 + min(.65, patalpaMeals * .085);
}

extension LitePatalpaCombat on LiteRun {
  static const shovelWindup = .54;
  static const shovelRecovery = 1.45;
  static const shovelStun = .30;
  static const shovelReach = 2.15;
  static const _shovelMinDot = .62;

  LiteSecretCue? patalpaShovelWarning(LiteEnemy enemy) {
    if (enemy.kind != LiteEnemyKind.patalpa ||
        enemy.hp <= 0 ||
        enemy.windup <= 0 ||
        enemy.stunned > 0) {
      return null;
    }
    final target = enemy.attackTarget;
    return target == null ? null : _patalpaShovelCone(enemy, target);
  }

  LiteSecretCue _patalpaShovelCone(LiteEnemy enemy, Point<double> target) =>
      LiteSecretCue._(
        'patalpa-shovel',
        'Colpo di pala',
        'cone',
        enemy.position,
        target,
        shovelReach * (enemy.profile?.reachScale ?? 1),
        0,
        _shovelMinDot,
        enemy.windup,
        shovelWindup,
      );

  void _resolvePatalpaShovel(LiteEnemy enemy, double damage) {
    final target = enemy.attackTarget;
    if (target == null) return;
    final cone = _patalpaShovelCone(enemy, target);
    _hitAndStunCombatants(
      (at) =>
          (at == cone.origin || cone.covers(at)) &&
          !_lineBlocked(cone.origin, at),
      damage,
      shovelStun,
      enemy.id,
    );
  }

  static const mealDuration = .9;
  static const mealRecovery = 2.1;
  static const _eatReach = .96;
  static const _losePreyReach = 1.75;
  static const _smellReach = 7.2;
  static const _digTime = .45;
  static const _emergeTime = .30;
  static const _lifeGrowth = .12;

  Point<double> get _patalpaBackupCounter =>
      floorPoint(const Point<double>(2.0, 11.0));

  bool patalpaStationReplaced(LiteRestStation station) =>
      _patalpaLostStation == (inputArena, station);

  static const _foragingChickenId = 23001;

  void _placePatalpaEncounter() {
    _patalpaLostStation = null;
    fauna.removeWhere((animal) => animal.id == _foragingChickenId);
    if (realm != LiteRealm.caramella || actRoom != 2) return;
    final site = restStationPoint(explorationMerchant);
    final offset = usesSuspendedFloor && site.y > 27 ? -1.0 : 1.0;
    const kind = LiteEnemyKind.patalpa;
    bool grounded(Point<double> at, double radius) =>
        !_blocked(at, radius) && !inExplorationAtrium(at);
    final candidate = [
      site + Point(1.35, 3.6 * offset),
      site + Point(-1.35, 3.6 * offset),
      site + Point(1.4, 2.4 * offset),
    ].where((at) => grounded(at, kind.radius)).firstOrNull;
    if (candidate == null) return;
    final predator = _spawnEnemy(kind, candidate, alternateLivery: false);
    predator._patalpa = _LitePatalpaState()
      ..pose = LitePatalpaPose.scava
      ..remaining = _digTime;

    const prey = LiteEnemyKind.pollo;
    final foraging = candidate + Point(-1.45, .55 * offset);
    if (grounded(foraging, prey.radius)) {
      fauna.add(
        LiteEnemy(_foragingChickenId, prey, foraging, prey.health.toDouble()),
      );
    }
  }

  Iterable<_PatalpaPrey> _patalpaPrey() sync* {
    bool grounded(Point<double> at, int id) =>
        !inExplorationAtrium(at) && !_dashLandings.containsKey(id);
    if (hp > 0 &&
        !invulnerable &&
        !stillnessRingInvisible(0) &&
        grounded(position, 0)) {
      yield (kind: _PatalpaPreyKind.host, id: 0, at: position);
    }
    for (final guest in coopFighters) {
      if (guest.connected &&
          guest.hp > 0 &&
          !guest.protected &&
          !openProtects(guest.id) &&
          !stillnessRingInvisible(guest.id) &&
          grounded(guest.position, guest.id)) {
        yield (kind: _PatalpaPreyKind.guest, id: guest.id, at: guest.position);
      }
    }
    for (final other in _attackableCreatures) {
      if (other.hp > 0 &&
          other.kind != LiteEnemyKind.patalpa &&
          !other.kind.boss &&
          !other.kind.elite &&
          !other.kind.echo &&
          other.burrow == null &&
          other.chamberSeat == null &&
          !isFloorMimic(other) &&
          !isCoopImpostor(other) &&
          !_enemyIntangible(other) &&
          grounded(other.position, other.id)) {
        yield (
          kind: _PatalpaPreyKind.monster,
          id: other.id,
          at: other.position,
        );
      }
    }
    for (final ally in clones) {
      if (ally.hp > 0 &&
          !ally.forgedWeapon &&
          !ally.assassinDecoy &&
          !ally.forgedProtected &&
          grounded(ally.position, ally.id)) {
        yield (
          kind: _PatalpaPreyKind.companion,
          id: ally.id,
          at: ally.position,
        );
      }
    }
    final service = explorationMerchant;
    if (usesExplorableFloor &&
        _patalpaLostStation?.$1 != inputArena &&
        restStations.contains(service)) {
      final at = restStationPoint(service);
      if (grounded(at, -1)) {
        yield (kind: _PatalpaPreyKind.npc, id: service.index, at: at);
      }
    }
  }

  bool _patalpaCanReach(LiteEnemy predator, _PatalpaPrey prey, double reach) =>
      predator.position.distanceTo(prey.at) <= reach &&
      !_blockedAt(prey.at.x, prey.at.y, .2, ignoreAmphorae: true) &&
      !_lineBlocked(predator.position, prey.at);

  bool _tickPatalpa(LiteEnemy enemy, double elapsed) {
    // Let the shared enemy tick finish the Clash retreat before hunting.
    if (enemy.clashRemaining > 0) return false;
    final state = enemy._patalpa ??= _LitePatalpaState();
    if (enemy.stunned > 0 || enemy.muddied > 0) {
      _interruptPatalpaMeal(enemy);
      return false;
    }
    if (state.pose == LitePatalpaPose.scava ||
        state.pose == LitePatalpaPose.emerge) {
      state.remaining = max(0.0, state.remaining - elapsed);
      if (state.remaining <= 1e-9) {
        if (state.pose == LitePatalpaPose.scava) {
          state
            ..pose = LitePatalpaPose.emerge
            ..remaining = _emergeTime;
        } else {
          state.stop();
        }
      }
      return true;
    }
    if (state.prey case final key?) {
      final selected = _patalpaPrey()
          .where((prey) => (prey.kind, prey.id) == key)
          .firstOrNull;
      if (selected == null ||
          !_patalpaCanReach(enemy, selected, _losePreyReach)) {
        _interruptPatalpaMeal(enemy);
        return true;
      }
      enemy.attackTarget = selected.at;
      state.remaining = max(0.0, state.remaining - elapsed);
      if (state.remaining <= 1e-9) {
        state
          ..stop()
          ..nextMeal = mealRecovery;
        if (_consumePatalpaPrey(enemy, selected))
          _growAfterPatalpaMeal(enemy, state);
      }
      return true;
    }
    state.nextMeal = max(0.0, state.nextMeal - elapsed);
    if (enemy.windup > 0) {
      enemy.windup = max(0.0, enemy.windup - elapsed);
      if (enemy.windup <= 1e-9) {
        enemy.windup = 0;
        _resolveEnemyAttack(enemy, false);
        enemy._strikePose = .24;
      }
      return true;
    }
    if (state.nextMeal > 0) return false;

    _PatalpaPrey? target;
    var limit = _smellReach;
    for (final candidate in _patalpaPrey()) {
      if (!_patalpaCanReach(enemy, candidate, limit)) continue;
      target = candidate;
      limit = enemy.position.distanceTo(candidate.at);
    }
    if (target == null) return false;
    enemy.attackTarget = target.at;
    if (limit <= _eatReach) {
      state
        ..pose = LitePatalpaPose.pasto
        ..remaining = mealDuration
        ..prey = (target.kind, target.id);
      return true;
    }
    enemy.cooldown = max(0.0, enemy.cooldown - elapsed);
    final armedPrey =
        target.kind == _PatalpaPreyKind.host ||
        target.kind == _PatalpaPreyKind.guest ||
        target.kind == _PatalpaPreyKind.companion;
    if (armedPrey &&
        enemy.cooldown <= 1e-9 &&
        limit <= shovelReach * (enemy.profile?.reachScale ?? 1)) {
      enemy.windup = shovelWindup;
      return true;
    }
    enemy.position = _chooseLane(
      enemy.position,
      LiteRun._unit(target.at - enemy.position),
      min(
        (limit - _eatReach * .8),
        elapsed *
            enemy.kind.speed *
            enemy._patalpaMoveScale *
            enemy.conditions._pace *
            _divoramituFieldPace(enemy.position),
      ),
      enemy.radius,
      rightFirst: enemy.id.isEven,
    );
    return true;
  }

  void _interruptPatalpaMeal(LiteEnemy enemy) {
    if (enemy._patalpa case final state?
        when state.pose == LitePatalpaPose.pasto) {
      state
        ..stop()
        ..nextMeal = mealRecovery;
    }
  }

  bool _consumePatalpaPrey(LiteEnemy predator, _PatalpaPrey prey) {
    switch (prey.kind) {
      case _PatalpaPreyKind.host:
        _damagePlayer(4 * (hp + shield + 5));
        return hp <= 0;
      case _PatalpaPreyKind.guest:
        final guest = _coopFighterById(prey.id);
        if (guest == null) return false;
        _hitAlly(guest, 4 * (guest.hp + guest.shield + 5));
        return guest.hp <= 0;
      case _PatalpaPreyKind.companion:
        final ally = clones.where((ally) => ally.id == prey.id).firstOrNull;
        if (ally == null) return false;
        _hitAlly(ally, 4 * (ally.hp + 5));
        return ally.hp <= 0;
      case _PatalpaPreyKind.monster:
        final target = _attackableCreatures
            .where((enemy) => enemy.id == prey.id)
            .firstOrNull;
        if (target == null) return false;
        _hitEnemy(
          target,
          4 * (target.hp + target.erratoWard + 5),
          ownerCanHeal: false,
          vampireStrike: false,
          impactFrom: predator.position,
        );
        return target.hp <= 0;
      case _PatalpaPreyKind.npc:
        final station = LiteRestStation.values[prey.id];
        _patalpaLostStation = (inputArena, station);
        message =
            '${station.label} divorato · Il servizio resta al banco di riserva.';
        return true;
    }
  }

  void _growAfterPatalpaMeal(LiteEnemy enemy, _LitePatalpaState state) {
    final baseLife = enemy.maxHp / (1 + _lifeGrowth * state.meals);
    state.meals++;
    final extraLife = baseLife * _lifeGrowth;
    enemy._maxHp += extraLife;
    enemy.hp = min(enemy.maxHp, enemy.hp + extraLife);
  }

  void _restorePatalpaService(Object? data) {
    if (data is! List ||
        data.length != 2 ||
        data[0] != inputArena ||
        realm != LiteRealm.caramella ||
        actRoom != 2)
      return;
    final station = LiteRestStation.values
        .where((kind) => kind.name == data[1])
        .firstOrNull;
    if (station != null) _patalpaLostStation = (inputArena, station);
  }
}
