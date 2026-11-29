part of 'oculum_lite_run.dart';

extension LiteMiddleRealmCreature on LiteEnemyKind {
  bool get fordBoar =>
      this == LiteEnemyKind.mudBoar || this == LiteEnemyKind.bipedMudBoar;
}

extension LiteMiddleRealmAttack on LiteEnemy {
  bool get fayrekGuarding =>
      kind == LiteEnemyKind.fayrek && windup > 0 && combatCycle == 2;
  bool get fordGuarding => kind.fordBoar && windup > 0 && combatCycle % 3 == 1;
  bool get fayrekBite => kind == LiteEnemyKind.fayrek && combatCycle == 1;

  List<LiteThirdImpact> middleRealmImpacts() {
    final center = attackTarget;
    if (center == null || fayrekGuarding || fordGuarding) return const [];
    if (kind == LiteEnemyKind.fayrek) {
      return [
        (center: center, radius: fayrekBite ? 1.14 : 1.75, damageScale: 1),
      ];
    }
    if (kind.fordBoar) {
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

  bool _tickMiddleRealmEnemy(LiteEnemy enemy, double elapsed) {
    final kind = enemy.kind;
    final fayrek = kind == LiteEnemyKind.fayrek;
    if (!fayrek && !kind.fordBoar) return false;
    if (enemy.strikePose > 0) return true;
    if (enemy.windup > 0) {
      final guard = enemy.fayrekGuarding || enemy.fordGuarding;
      if (enemy.attackTarget case final mark?
          when kind.fordBoar &&
              enemy.combatCycle % 3 == 0 &&
              enemy.windup <= .18) {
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
        final extra = fayrek ? 2.0 : 1.0 + element;
        final damage =
            (enemy.attackDamage + extra) *
            difficulty.enemyStrength *
            _floorDamageScale;
        for (final hit in enemy.middleRealmImpacts()) {
          _astralImpact(hit.center, hit.radius, damage, paint: false);
          final direction = LiteRun._unit(hit.center - enemy.position);
          _bestiaryCue(
            fayrek
                ? (enemy.fayrekBite
                      ? LiteBestiaryCue.fayrekBite
                      : LiteBestiaryCue.fayrekTrunk)
                : LiteBestiaryCue.values[LiteBestiaryCue.boarMud.index +
                      element],
            hit.center,
            direction,
            hit.radius,
            -enemy.id,
          );
        }
      }
      enemy.attackTarget = null;
      enemy.combatCycle++;
      enemy.cooldown = fayrek ? 1.75 : 1.18;
      enemy._strikePose = guard ? .13 : .37;
      return true;
    }
    enemy.cooldown = max(0, enemy.cooldown - elapsed);
    final target = _enemyAimFrom(enemy.position);
    final distance = target.distanceTo(enemy.position);
    final toward = LiteRun._unit(target - enemy.position);
    final reach = fayrek ? (enemy.fayrekBite ? 2.80 : 4.28) : 2.40;
    if (enemy.cooldown <= 0 &&
        distance <= reach &&
        !_lineBlocked(enemy.position, target)) {
      final guarding = fayrek
          ? enemy.combatCycle == 2
          : enemy.combatCycle % 3 == 1;
      enemy.attackTarget = guarding
          ? enemy.position
          : enemy.position + toward * min(distance, reach - .7);
      enemy.windup = guarding
          ? .94
          : fayrek
          ? (enemy.fayrekBite ? .46 : .86)
          : .54;
    } else if (distance > reach * (fayrek ? .69 : .82)) {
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
