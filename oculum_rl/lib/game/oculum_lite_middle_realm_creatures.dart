part of 'oculum_lite_run.dart';

const _fayrekActionRecovery = 1.75;
const _fayrekBiteReach = 2.80;
const _fayrekTrunkReach = 4.28;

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
      return [
        (center: center, radius: fayrekBite ? 1.14 : 1.75, damageScale: 1),
      ];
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
      if (!guarding) _releaseFayrekAttack(enemy);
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
    if (enemy.cooldown <= 0 &&
        distance <= reach &&
        (!enemy.fayrekBite || recipient != null) &&
        !_lineBlocked(enemy.position, target)) {
      final guarding = enemy.combatCycle == 2;
      enemy
        ..attackTarget = guarding
            ? enemy.position
            : enemy.position + toward * min(distance, reach - .7)
        .._fayrekBiteRecipient = recipient
        .._fayrekTechniqueCommitted = guarding || enemy.fayrekBite
        ..windup = guarding
            ? _fayrekActionRecovery
            : enemy.fayrekBite
            ? .46
            : .86;
    } else if (distance > reach * .69) {
      enemy.position = _chooseLane(
        enemy.position,
        toward,
        elapsed * enemy.kind.speed,
        enemy.radius,
        rightFirst: enemy.id.isEven,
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
      ..cooldown = _fayrekActionRecovery;
  }

  void _releaseFayrekAttack(LiteEnemy enemy) {
    // Recipients apply the floor modifier where the damage lands.
    final damage =
        (enemy.attackDamage + 2) * difficulty.enemyStrength * _seedEnemyScale;
    for (final hit in enemy.middleRealmImpacts()) {
      if (enemy.fayrekBite) {
        _landMiddleRealmBite(
          enemy,
          hit,
          _fayrekBiteReach,
          enemy._fayrekBiteRecipient,
          damage,
        );
      } else {
        _astralImpact(hit.center, hit.radius, damage, paint: false);
      }
      _bestiaryCue(
        enemy.fayrekBite
            ? LiteBestiaryCue.fayrekBite
            : LiteBestiaryCue.fayrekTrunk,
        hit.center,
        LiteRun._unit(hit.center - enemy.position),
        hit.radius,
        -enemy.id,
      );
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
        _damagePlayer(damage, element: element);
    } else if (recipient != null) {
      final ally = _damageableAllies
          .where((ally) => ally.id == recipient && ally.hp > 0)
          .firstOrNull;
      if (ally != null && inBite(ally.position))
        _hitAlly(ally, damage, element: element);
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
