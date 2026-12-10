part of 'oculum_lite_run.dart';

const _fayrekUpgradedLife = 166;
const _fayrekGuardDuration = 1.75;
const _fayrekActionRecovery = 1.75;
const _fayrekUpgradedRecovery = 1.15;
const _fayrekUpgradedPursuit = 1.32;
const _fayrekUpgradedTrunkScale = 1.45;
const _fayrekUpgradedBiteScale = 1.60;
const _fayrekSweepScale = 1.13;
typedef _FayrekFlight = ({Point<double> heading, double distance, int source});
const _fayrekBiteReach = 2.80;
const _fayrekTrunkReach = 4.28;

enum LiteFayrekAttack { trunk, bite, sweep }

extension LiteMiddleRealmCreature on LiteEnemyKind {
  bool get fordBoar =>
      this == LiteEnemyKind.mudBoar || this == LiteEnemyKind.bipedMudBoar;
}

extension LiteMiddleRealmAttack on LiteEnemy {
  static const middleRealmStrikePose = .37;

  bool get fordCharging =>
      kind == LiteEnemyKind.mudBoar &&
      combatCycle % 3 == 0 &&
      windup > 0 &&
      windup <= .18;

  bool get fayrekGuarding =>
      kind == LiteEnemyKind.fayrek && windup > 0 && combatCycle == 2;
  bool get fordGuarding =>
      kind == LiteEnemyKind.mudBoar &&
      (combatCycle % 3 == 1 && windup > 0 ||
          combatCycle % 3 == 2 && cooldown > 0 && windup == 0);
  bool get fayrekBite => kind == LiteEnemyKind.fayrek && combatCycle == 1;
  bool get fayrekSweeping =>
      _upgradedFayrek && combatCycle >= 3 && combatCycle.isOdd;

  bool get _hasFayrekReleasedPose =>
      kind == LiteEnemyKind.fayrek &&
      hp > 0 &&
      !attacking &&
      strikePose > 0 &&
      clashRemaining <= 0 &&
      _poseFacing != null;

  /// The attack that finished winding up, for the current strike pose only.
  LiteFayrekAttack? get fayrekReleasedAttack =>
      _hasFayrekReleasedPose ? _fayrekReleasedAttack : null;

  void _restoreFayrekReleasedAttack(Object? value) {
    if (value is String && _hasFayrekReleasedPose) {
      _fayrekReleasedAttack = LiteFayrekAttack.values
          .where((attack) => attack.name == value)
          .firstOrNull;
    }
  }

  // Fayrek's two Oculum fund the bite and the guard once per encounter.
  // An announced technique has already committed its point.
  int get fayrekOculum => kind != LiteEnemyKind.fayrek
      ? 0
      : switch (combatCycle) {
          0 => 2,
          1 => attacking || _fayrekTechniqueCommitted ? 1 : 2,
          2 => attacking || _fayrekTechniqueCommitted ? 0 : 1,
          _ => 0,
        };

  List<LiteThirdImpact> middleRealmImpacts() {
    final center = attackTarget;
    if (center == null || fayrekGuarding || fordGuarding) return const [];
    if (kind == LiteEnemyKind.fayrek) {
      if (fayrekSweeping) {
        final direction = LiteRun._unit(center - position);
        return [
          for (final angle in [-.73, 0.0, .73])
            (
              center:
                  position +
                  Point(
                        direction.x * cos(angle) - direction.y * sin(angle),
                        direction.x * sin(angle) + direction.y * cos(angle),
                      ) *
                      2.45,
              radius: 1.43,
              damageScale: 1,
            ),
        ];
      }
      final radius = fayrekBite
          ? 1.14
          : _upgradedFayrek
          ? 2.05
          : 1.75;
      return [(center: center, radius: radius, damageScale: 1)];
    }
    if (kind == LiteEnemyKind.bipedMudBoar) {
      return [(center: center, radius: .80, damageScale: 1)];
    }
    if (kind == LiteEnemyKind.mudBoar) {
      return [
        (
          center: center,
          radius: 1.05 + (combatCycle % 3) * .17,
          damageScale: 1,
        ),
      ];
    }
    return const [];
  }
}

extension LiteMiddleRealmEncounters on LiteRun {
  static LiteEnemyKind mudBoarFormForRoll(int roll) =>
      roll == 1 ? LiteEnemyKind.bipedMudBoar : LiteEnemyKind.mudBoar;

  void _addFordFauna() {
    if (stage < 2 || (biome != LiteBiome.campo && biome != LiteBiome.foresta)) {
      return;
    }
    final arrival = _LiteRandom(seed ^ (stage + 1) * 18019);
    if (arrival.nextInt(5) != 0) return;
    final roll = 1 + arrival.nextInt(100);
    final kind = mudBoarFormForRoll(roll);
    final at = _safePoint(
      floorPoint(const Point(12.7, 16.9)),
      kind.radius,
      _spawnForFauna,
    );
    fauna.add(
      LiteEnemy(_nextId++, kind, at, kind.health.toDouble())
        ..guard = LiteGuard(at),
    );
  }

  void _tickFordBoar(LiteEnemy boar, double elapsed) {
    boar.shockRemaining = max(0, boar.shockRemaining - elapsed);
    boar.hitFlash = max(0, boar.hitFlash - elapsed);
    if (boar.shockRemaining <= 0) boar.shockSource = null;
    final target = _enemyAimFrom(boar.position);
    final post = boar.guard?.post ?? boar.position;
    final near =
        !inExplorationAtrium(target) && target.distanceTo(post) <= 4.25;
    if (boar.windup > 0 || near || boar.shockSource != null) {
      _tickMiddleRealmEnemy(boar, elapsed);
      return;
    }
    boar.cooldown = max(0, boar.cooldown - elapsed);
    boar.attackTarget = null;
    final home = post - boar.position;
    if (home.magnitude > .22) {
      boar.position = _move(
        boar.position,
        LiteRun._unit(home) * min(home.magnitude, elapsed * 1.4),
        boar.radius,
      );
    }
  }

  bool _tickFayrek(LiteEnemy enemy, double elapsed) {
    if (enemy.strikePose > 0) return true;
    if (!enemy.attacking && enemy._fayrekTechniqueCommitted) {
      // A clash or a stun can interrupt the move after its cost is committed.
      _finishFayrekAction(enemy);
      return true;
    }
    if (enemy.windup > 0) {
      final guarding = enemy.fayrekGuarding;
      enemy.windup = max(0, enemy.windup - elapsed);
      if (enemy.windup > 0) return true;
      if (guarding) {
        enemy._fayrekReleasedAttack = null;
      } else {
        _releaseFayrekAttack(enemy);
      }
      _finishFayrekAction(enemy);
      enemy._strikePose = guarding
          ? .13
          : LiteMiddleRealmAttack.middleRealmStrikePose;
      return true;
    }

    enemy.cooldown = max(0, enemy.cooldown - elapsed);
    int? recipient;
    final target = _enemyAimFrom(
      enemy.position,
      onVisibleRecipient: enemy.fayrekBite ? (id) => recipient = id : null,
    );
    final distance = target.distanceTo(enemy.position);
    final toward = LiteRun._unit(target - enemy.position);
    final reach = enemy.fayrekBite ? _fayrekBiteReach : _fayrekTrunkReach;
    final blocked = distance <= reach && _lineBlocked(enemy.position, target);
    if (enemy.cooldown <= 0 &&
        distance <= reach &&
        (!enemy.fayrekBite || recipient != null) &&
        !blocked) {
      final guarding = enemy.combatCycle == 2;
      enemy
        ..attackTarget = guarding
            ? enemy.position
            : enemy.position + toward * min(distance, reach - .7)
        .._fayrekBiteRecipient = recipient
        .._fayrekTechniqueCommitted = guarding || enemy.fayrekBite
        ..windup = guarding
            ? _fayrekGuardDuration
            : enemy.fayrekBite
            ? .46
            : enemy.fayrekSweeping
            ? .70
            : .86;
    } else if (distance > reach * .69 || (enemy._upgradedFayrek && blocked)) {
      final rightFirst = enemy.id.isEven;
      final heading = enemy._upgradedFayrek && blocked
          ? _rotate(toward, rightFirst ? .95 : -.95)
          : toward;
      final pace =
          enemy.kind.speed *
          (enemy._upgradedFayrek ? _fayrekUpgradedPursuit : 1);
      enemy.position = _chooseLane(
        enemy.position,
        heading,
        elapsed * pace,
        enemy.radius,
        rightFirst: rightFirst,
      );
    }
    return true;
  }

  void _finishFayrekAction(LiteEnemy enemy) {
    enemy
      ..attackTarget = null
      .._fayrekBiteRecipient = null
      .._fayrekTechniqueCommitted = false
      ..combatCycle = enemy.combatCycle + 1
      ..cooldown = enemy._upgradedFayrek
          ? _fayrekUpgradedRecovery
          : _fayrekActionRecovery;
  }

  void _releaseFayrekAttack(LiteEnemy enemy) {
    final attack = enemy.fayrekBite
        ? LiteFayrekAttack.bite
        : enemy.fayrekSweeping
        ? LiteFayrekAttack.sweep
        : LiteFayrekAttack.trunk;
    // Legacy windups can still have the committed target without an af field.
    enemy._poseFacing ??= enemy._markedPoseFacing ?? enemy.poseFacing;
    enemy._fayrekReleasedAttack = attack;
    // Recipients apply the floor modifier where the damage lands.
    final force = !enemy._upgradedFayrek
        ? 1.0
        : switch (attack) {
            LiteFayrekAttack.trunk => _fayrekUpgradedTrunkScale,
            LiteFayrekAttack.bite => _fayrekUpgradedBiteScale,
            LiteFayrekAttack.sweep => _fayrekSweepScale,
          };
    final floorRatio = enemy._upgradedFayrek ? _rushDamageRatio(enemy) : 1.0;
    final damage =
        (enemy.attackDamage * force + 2) *
        difficulty.enemyStrength *
        _seedEnemyScale *
        floorRatio;
    final impacts = enemy.middleRealmImpacts();
    if (enemy._upgradedFayrek && impacts.isNotEmpty) {
      _resolveFayrekBlow(enemy, impacts, damage);
    }
    for (final hit in impacts) {
      if (!enemy._upgradedFayrek && enemy.fayrekBite) {
        _landMiddleRealmBite(
          enemy,
          hit,
          _fayrekBiteReach,
          enemy._fayrekBiteRecipient,
          damage,
        );
      } else if (!enemy._upgradedFayrek) {
        _astralImpact(
          hit.center,
          hit.radius,
          damage,
          paint: false,
          hostileSourceId: enemy.id,
        );
      }
      _bestiaryCue(
        switch (attack) {
          LiteFayrekAttack.trunk => LiteBestiaryCue.fayrekTrunk,
          LiteFayrekAttack.bite => LiteBestiaryCue.fayrekBite,
          LiteFayrekAttack.sweep => LiteBestiaryCue.fayrekSweep,
        },
        hit.center,
        LiteRun._unit(hit.center - enemy.position),
        hit.radius,
        -enemy.id,
      );
    }
  }

  void _fayrekDashAfterHit(LiteEnemy enemy, Point<double> source) {
    if (enemy.hp <= 0 ||
        enemy.attacking ||
        enemy.stunned > 0 ||
        enemy.conditions.frozen ||
        enemy.muddied > 0 ||
        enemy.tacticallyDashing ||
        enemy.clashRemaining > 0 ||
        time < enemy._tacticalDashAvailableAt) {
      return;
    }
    final fromSource = LiteRun._unit(enemy.position - source);
    if (fromSource.magnitude < .9) return;
    final lateral = Point(-fromSource.y, fromSource.x);
    final first = enemy.id.isEven ? lateral : lateral * -1;
    final second = first * -1;
    final a = _freeEnemyDashLength(enemy, first, 2.65);
    final b = _freeEnemyDashLength(enemy, second, 2.65);
    if (max(a, b) < 1.25) return;
    _beginTacticalDash(
      enemy,
      a >= b ? first : second,
      max(a, b),
      advance: false,
    );
    // Keep an opening after the hit before another evasive burst.
    enemy._tacticalDashAvailableAt = time + enemyDashRecovery(enemy) * .53;
  }

  void _resolveFayrekBlow(
    LiteEnemy enemy,
    List<LiteThirdImpact> impacts,
    double damage,
  ) {
    final bite = enemy.fayrekBite;
    final distance = bite
        ? 1.8
        : enemy.fayrekSweeping
        ? 3.6
        : 3.2;
    bool hits(int id, Point<double> at) =>
        (!bite ||
            (id == enemy._fayrekBiteRecipient &&
                at.distanceTo(enemy.position) <= _fayrekBiteReach)) &&
        !_lineBlocked(enemy.position, at) &&
        impacts.any(
          (edge) =>
              at.distanceTo(edge.center) < edge.radius &&
              !_lineBlocked(edge.center, at),
        );

    if (hp > 0 && hits(0, position)) {
      final before = hp + shield + floorOculumWard();
      final at = position;
      _damagePlayer(damage, hostileSourceId: enemy.id);
      if (hp > 0 &&
          position == at &&
          hp + shield + floorOculumWard() < before) {
        _queueFayrekFlight(enemy, 0, at, distance);
        _burstTime = _clashRemaining = 0;
      }
    }
    for (final ally in _damageableAllies.toList()) {
      if (ally.hp <= 0 || !hits(ally.id, ally.position)) continue;
      final fighter = ally is LiteCoopFighter ? ally : null;
      double reserve() =>
          ally.hp +
          (fighter == null
              ? ally.erratoWard
              : fighter.shield + floorOculumWard(fighter));
      final before = reserve();
      final at = ally.position;
      _hitAlly(ally, damage, hostileSourceId: enemy.id);
      if (ally.hp > 0 && ally.position == at && reserve() < before) {
        _queueFayrekFlight(enemy, ally.id, at, distance);
        _stopPetDash(ally);
        if (fighter != null) {
          fighter
            .._dashRemaining = 0
            ..movement = const Point(0, 0)
            ..firing = false;
        }
      }
    }
  }

  void _queueFayrekFlight(
    LiteEnemy enemy,
    int id,
    Point<double> at,
    double distance,
  ) {
    final heading = LiteRun._unit(at - enemy.position);
    if (heading.magnitude < .9) return;
    _fayrekFlights.putIfAbsent(
      id,
      () => (heading: heading, distance: distance, source: enemy.id),
    );
  }

  void _restoreFayrekFlights(Object? saved) {
    for (final raw in _list(saved).take(96)) {
      if (raw is! List || raw.length != 4 || raw[0] is! int || raw[3] is! int)
        continue;
      final id = raw[0] as int;
      final heading = LiteRun._unit(_point(raw[1]));
      final distance = _num(raw[2]);
      if (id < 0 || heading.magnitude < .9 || distance <= 0 || distance > 3.6) {
        continue;
      }
      _fayrekFlights[id] = (
        heading: heading,
        distance: distance,
        source: raw[3] as int,
      );
    }
  }

  void _tickFayrekFlights(double elapsed) {
    if (_fayrekFlights.isEmpty) return;
    for (final id in _fayrekFlights.keys.toList()) {
      final ally = id == 0
          ? null
          : _coopFighterById(id) ??
                clones.where((candidate) => candidate.id == id).firstOrNull;
      if ((id != 0 && ally == null) || (ally?.hp ?? hp) <= 0) {
        _fayrekFlights.remove(id);
        continue;
      }
      final flight = _fayrekFlights[id]!;
      final at = ally?.position ?? position;
      final length = min(flight.distance, elapsed * 18);
      final radius = ally == null || ally is LiteCoopFighter
          ? LiteRun._playerRadius
          : .35;
      final next = _stepEnemyDash(at, flight.heading, length, radius);
      if (next != at) {
        if (ally == null) {
          position = next;
        } else {
          ally.position = next;
        }
        final remaining = flight.distance - length;
        if (remaining > 1e-8) {
          _fayrekFlights[id] = (
            heading: flight.heading,
            distance: remaining,
            source: flight.source,
          );
          continue;
        }
      }
      _fayrekFlights.remove(id);
      if (next != at) continue;
      final attempted = at + flight.heading * length;
      final cover = obstacles
          .where(
            (wall) =>
                !wall.dashGap &&
                !wall.atriumBarrier &&
                wall.visibleAt(attempted, radius),
          )
          .firstOrNull;
      if (cover == null) continue;
      if (cover.breakable) _destroyCover(cover);
      final source = enemies
          .where((enemy) => enemy.id == flight.source)
          .firstOrNull;
      final impact =
          7 *
          difficulty.enemyStrength *
          (source == null ? 1 : _rushDamageRatio(source));
      _bestiaryCue(
        LiteBestiaryCue.fayrekCrash,
        at,
        flight.heading,
        1,
        -flight.source,
      );
      if (ally == null) {
        _damagePlayer(
          impact,
          hostileSourceId: flight.source,
          terrainImpact: true,
        );
      } else {
        _hitAlly(
          ally,
          impact,
          hostileSourceId: flight.source,
          terrainImpact: true,
        );
      }
    }
  }

  void _landMiddleRealmBite(
    LiteEnemy enemy,
    LiteThirdImpact hit,
    double reach,
    int? recipient,
    double damage, {
    LiteDamageElement? element,
  }) {
    bool inBite(Point<double> at) =>
        at.distanceTo(hit.center) < hit.radius &&
        at.distanceTo(enemy.position) <= reach &&
        !_lineBlocked(enemy.position, at);
    if (recipient == 0) {
      if (!hostDown && inBite(position))
        _damagePlayer(damage, element: element, hostileSourceId: enemy.id);
    } else if (recipient != null) {
      final ally = _damageableAllies
          .where((ally) => ally.id == recipient && ally.hp > 0)
          .firstOrNull;
      if (ally != null && inBite(ally.position))
        _hitAlly(ally, damage, element: element, hostileSourceId: enemy.id);
    }
  }

  bool _tickMiddleRealmEnemy(LiteEnemy enemy, double elapsed) {
    final kind = enemy.kind;
    if (kind == LiteEnemyKind.fayrek) return _tickFayrek(enemy, elapsed);
    if (!kind.fordBoar) return false;
    final biped = kind == LiteEnemyKind.bipedMudBoar;
    const reach = 2.40;
    if (enemy.strikePose > 0) return true;
    if (enemy.windup > 0) {
      final guard = enemy.fordGuarding;
      if (enemy.attackTarget case final mark?
          when !biped && enemy.combatCycle % 3 == 0 && enemy.windup <= .18) {
        final delta = mark - enemy.position;
        final speed = elapsed * 6;
        enemy.position = _move(
          enemy.position,
          LiteRun._unit(delta) * min(delta.magnitude, speed),
          enemy.radius,
        );
      }
      enemy.windup = max(0, enemy.windup - elapsed);
      if (enemy.windup > 0) return true;
      if (!guard) {
        final element = enemy.combatCycle % 3;
        final extra = biped ? 3 : (element == 0 ? 8 : 4);
        // The recipient applies the floor modifier when the impact lands.
        final damage =
            (enemy.attackDamage + extra) *
            difficulty.enemyStrength *
            (fauna.contains(enemy) ? 1 : _seedEnemyScale);
        for (final hit in enemy.middleRealmImpacts()) {
          if (biped) {
            _landMiddleRealmBite(
              enemy,
              hit,
              reach,
              enemy._clayTuskVictim,
              damage,
              element: LiteDamageElement.fango,
            );
          } else {
            _astralImpact(
              hit.center,
              hit.radius,
              damage,
              paint: false,
              hostileSourceId: enemy.id,
              element: element == 0
                  ? LiteDamageElement.fango
                  : LiteDamageElement.roccia,
            );
          }
          final direction = LiteRun._unit(hit.center - enemy.position);
          _bestiaryCue(
            biped || element == 0
                ? LiteBestiaryCue.boarMud
                : LiteBestiaryCue.boarStone,
            hit.center,
            direction,
            hit.radius,
            -enemy.id,
          );
        }
      }
      enemy.attackTarget = null;
      enemy._clayTuskVictim = null;
      enemy.combatCycle++;
      enemy.cooldown = biped ? 2 : 1.18;
      enemy._strikePose = guard
          ? .13
          : LiteMiddleRealmAttack.middleRealmStrikePose;
      return true;
    }
    enemy.cooldown = max(0, enemy.cooldown - elapsed);
    int? recipient;
    final target = _enemyAimFrom(
      enemy.position,
      onVisibleRecipient: (id) => recipient = id,
    );
    final distance = target.distanceTo(enemy.position);
    final toward = LiteRun._unit(target - enemy.position);
    if (enemy.cooldown <= 0 &&
        recipient != null &&
        distance <= reach &&
        !_lineBlocked(enemy.position, target)) {
      final guarding = !biped && enemy.combatCycle % 3 == 1;
      enemy.attackTarget = guarding ? enemy.position : target;
      if (biped) enemy._clayTuskVictim = recipient;
      enemy.windup = guarding ? .94 : .54;
    } else if (distance > reach * .82) {
      enemy.position = _chooseLane(
        enemy.position,
        toward,
        elapsed * kind.speed,
        enemy.radius,
        rightFirst: enemy.id.isEven,
      );
    }
    return true;
  }
}
