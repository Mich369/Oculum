part of 'oculum_lite_run.dart';

enum LiteSolarPhase { courtyard, guard, rest, boss, cleared }

extension LiteSolarWarning on LiteEnemy {
  bool get solarRayBurns =>
      kind == LiteEnemyKind.guardianoSolare && combatCycle % 3 == 1;
}

extension LiteSolarDungeon on LiteRun {
  bool get inSolarDungeon => solarPhase != null;
  bool get solarBossWaiting => solarPhase == LiteSolarPhase.rest;

  int get _solarFloor => 2 + seed % 3;

  void _placeSolarGate() {
    if (stage != _solarFloor) return;
    const authoredSites = [
      Point<double>(17, 3.1),
      Point<double>(25, 5.2),
      Point<double>(18, 17.8),
      Point<double>(10.5, 3.2),
    ];
    // Both sides of the eastern terrace connect to its central entrance.
    const terraceEntrance = Point<double>(43, 27);
    const terraceSites = [
      Point<double>(43, 19.2),
      Point<double>(43, 34.8),
      Point<double>(46, 20.4),
      Point<double>(46, 33.6),
    ];
    for (final (point, isTerrace) in [
      for (final site in authoredSites) (floorPoint(site), false),
      if (usesSuspendedFloor)
        for (final site in terraceSites) (site, true),
    ]) {
      if (_blocked(point, 1.6) ||
          suspendedChestSites.any((chest) => chest.distanceTo(point) < 1.6) ||
          suspendedTrapSites.any((trap) => trap.distanceTo(point) < 1.6) ||
          isTerrace &&
              _lineBlocked(
                terraceEntrance,
                point,
                radius: LiteRun._playerRadius,
                ignoreBreakable: true,
              )) {
        continue;
      }
      final cover = LiteObstacle(
        point.x - .75,
        point.y - .6,
        1.5,
        1.2,
        breakable: true,
        solarGate: true,
        hp: 30,
      );
      if (_attackableCreatures.any(
        (actor) => cover.visibleAt(actor.position, actor.radius),
      )) {
        continue;
      }
      obstacles.add(cover);
      return;
    }
  }

  bool get canEnterSolarDungeon => canEnterSolarDungeonFor();

  bool canEnterSolarDungeonFor([LiteCoopFighter? fighter]) {
    final stairs = solarStairs;
    if (stairs == null ||
        inDesertEye ||
        !stageClear ||
        restHub ||
        inSolarDungeon ||
        finished ||
        shopOpen) {
      return false;
    }
    return fighter == null
        ? !hostDown && stairs.distanceTo(position) < 1.65
        : _solarGuestNear(fighter, stairs, 1.65);
  }

  bool canEnterSolarBossFor([LiteCoopFighter? fighter]) =>
      solarBossWaiting &&
      (fighter == null
          ? canHostUsePortal
          : coopPortalOpen &&
                !shopOpen &&
                _solarGuestNear(fighter, portalPosition, 2.2));

  bool _solarGuestNear(
    LiteCoopFighter fighter,
    Point<double> gate,
    double reach,
  ) =>
      !fighter.hired &&
      fighter.connected &&
      fighter.hp > 0 &&
      coopFighters.contains(fighter) &&
      !_dashLandings.containsKey(fighter.id) &&
      fighter.position.distanceTo(gate) < reach &&
      !_lineBlocked(fighter.position, gate);

  bool enterSolarDungeon([LiteCoopFighter? fighter]) {
    if (!canEnterSolarDungeonFor(fighter)) return false;
    _noteFaunaCleared();
    fauna.clear();
    loot.clear();
    projectiles.clear();
    groundShots.clear();
    _combatImpacts.clear();
    solarStairs = null;
    achievements.add('dungeon-solare-scoperto');
    _solarWave(LiteSolarPhase.courtyard);
    return true;
  }

  bool enterSolarBoss([LiteCoopFighter? fighter]) {
    if (!canEnterSolarBossFor(fighter)) return false;
    _consumeMealForVisit();
    _solarWave(LiteSolarPhase.boss);
    return true;
  }

  void _solarWave(LiteSolarPhase phase) {
    _clearArenaActions();
    solarPhase = phase;
    restHub = false;
    stageClear = false;
    _registerOpenRoom();
    projectiles.clear();
    groundShots.clear();
    position = LiteRun._spawn;
    for (var i = 0; i < coopFighters.length; i++) {
      coopFighters[i].position = _coopSpawn(i);
    }
    _dismissRoomWolves();
    for (final clone in clones) {
      clone.position = position + const Point(0, 1.6);
    }
    obstacles
      ..clear()
      ..addAll([
        LiteObstacle(12, 5.1, 2.2, 1.8, breakable: true, hp: 30),
        LiteObstacle(15.5, 14.8, 1.65, 1.6),
        LiteObstacle(22.5, 8.2, 1.7, 1.9, breakable: true, hp: 25),
      ]);
    switch (phase) {
      case LiteSolarPhase.courtyard:
        _spawnEnemy(LiteEnemyKind.guardiaSolare, const Point(23, 8));
        _spawnEnemy(LiteEnemyKind.guardiaSolare, const Point(25.4, 14.8));
        _spawnEnemy(LiteEnemyKind.solrel, const Point(21.5, 11));
        message = 'Dungeon solare · Primo cortile.';
      case LiteSolarPhase.guard:
        _spawnEnemy(LiteEnemyKind.eliteSolare, const Point(26.8, 11));
        _spawnEnemy(LiteEnemyKind.guardiaSolare, const Point(22, 5.5));
        _spawnEnemy(LiteEnemyKind.guardiaSolare, const Point(23.4, 15.5));
        _spawnEnemy(LiteEnemyKind.aberrazioneSolare, const Point(27, 14.8));
        message = 'Dungeon solare · Elité, due Guardie e un’Aberrazione.';
      case LiteSolarPhase.boss:
        _spawnEnemy(LiteEnemyKind.guardianoSolare, const Point(27.8, 11));
        message = 'Il Guardiano Solare si risveglia.';
      case LiteSolarPhase.rest || LiteSolarPhase.cleared:
        break;
    }
  }

  void _awardPartyObser(int reward) {
    obser += reward;
    for (final fighter in coopFighters) {
      if (fighter.connected) fighter.obser += reward;
    }
  }

  bool _advanceSolarEncounter() {
    switch (solarPhase) {
      case LiteSolarPhase.courtyard:
        achievements.add(LiteRun.heroUnlockKey(LiteHero.guardiaSolare));
        _solarWave(LiteSolarPhase.guard);
        return true;
      case LiteSolarPhase.guard:
        _awardCombatZoneDust();
        achievements.add(LiteRun.heroUnlockKey(LiteHero.eliteSolare));
        _awardPartyObser(72);
        solarPhase = LiteSolarPhase.rest;
        stageClear = true;
        _openSupplyRoom();
        message = 'Guardie sconfitte · +72 Obser. Ristoro prima del Guardiano Solare.';
        return true;
      case LiteSolarPhase.boss:
        _awardCombatZoneDust();
        achievements.add(LiteRun.heroUnlockKey(LiteHero.guardianoSolare));
        achievements.add(LiteRun.heroUnlockKey(LiteHero.aberrazioneSolare));
        _awardPartyObser(96);
        solarPhase = LiteSolarPhase.cleared;
        stageClear = true;
        achievements.add('guardiano-solare-sconfitto');
        message = 'Guardiano Solare sconfitto · +96 Obser. Il portale riporta alla run.';
        return true;
      case LiteSolarPhase.rest || LiteSolarPhase.cleared || null:
        return false;
    }
  }

  void _solarVolley(LiteEnemy enemy, Point<double> direction, double damage) {
    if (enemy.kind == LiteEnemyKind.eliteSolare) {
      _fireSun(enemy.position, direction, damage, enemy: true, ray: true);
      return;
    }
    final mode = enemy.combatCycle % 3;
    final ignites = enemy.solarRayBurns;
    enemy.combatCycle++;
    if (mode == 2) {
      _astralImpact(
        enemy.position + direction * 1.1,
        2.9,
        damage * 1.3,
        hostileSourceId: enemy.id,
      );
      return;
    }
    _fireSun(
      enemy.position,
      direction,
      damage * (mode == 1 ? 1.05 : .72),
      enemy: true,
      ray: mode == 1,
      ignites: ignites,
    );
  }

  void _fireSun(
    Point<double> origin,
    Point<double> direction,
    double damage, {
    int? owner,
    bool enemy = false,
    bool ray = false,
    bool ignites = false,
  }) {
    final heading = atan2(direction.y, direction.x);
    final offsets = ray ? const [0.0] : const [-.115, .115];
    for (final spread in offsets) {
      final angle = heading + spread;
      projectiles.add(
        LiteProjectile(
          position: origin,
          direction: Point(cos(angle), sin(angle)),
          speed: ray ? 32 : 16,
          remaining: ray ? 16 : 13,
          damage: damage,
          fromEnemy: enemy,
          magic: true,
          kind: ray
              ? LiteProjectileKind.solarRay
              : LiteProjectileKind.solarBolt,
          ownerCanHeal: !enemy && owner == null,
          sourceCloneId: owner,
          ignites: ignites,
        ),
      );
    }
  }

  void _astralImpact(
    Point<double> at,
    double radius,
    double damage, {
    bool paint = true,
    required int hostileSourceId,
    List<LiteCondition> hitConditions = const [],
    LiteDamageElement? element,
  }) {
    if (paint) _recordImpact(LiteImpactTarget.explosion, _nextId++, at);
    if (at.distanceTo(position) < radius && !_lineBlocked(at, position)) {
      _damagePlayer(
        damage,
        hitConditions: hitConditions,
        element: element,
        hostileSourceId: hostileSourceId,
      );
    }
    for (final ally in _damageableAllies) {
      if (ally.hp > 0 &&
          at.distanceTo(ally.position) < radius &&
          !_lineBlocked(at, ally.position)) {
        _hitAlly(
          ally,
          damage,
          hitConditions: hitConditions,
          element: element,
          hostileSourceId: hostileSourceId,
        );
      }
    }
  }

  void _solarPlayerGuard(
    LiteHero character,
    Point<double> at,
    Point<double> direction,
    LiteCoopFighter? fighter,
    int grade, {
    bool open = false,
  }) {
    final power = open ? LiteRun.openPower : 1.0;
    var landing = at;
    if (character == LiteHero.aberrazioneSolare) {
      (fighter?._night ?? _night).solarMantle = 2.25 + grade * .5;
      if (fighter == null) {
        shield += (8 + 5 * grade) * power;
      } else {
        fighter.shield += (8 + 5 * grade) * power;
      }
    } else {
      landing = _playableShadowStep(
        at,
        direction,
        fighter,
        distance: 2.1 + grade * .32,
        protection: .25,
      );
    }
    _openBurst(
      landing,
      2.2,
      (12 + grade * 5) * power,
      fighter?.id ?? 0,
      push: 1.2,
    );
  }

  void _sunGlare(
    Point<double> at,
    Point<double> direction,
    int? owner,
    int talentSteps,
  ) {
    final reach = 3.4 + talentSteps * .2;
    for (final enemy in enemies) {
      if (enemy.hp <= 0 ||
          enemy.kind.boss ||
          !LiteRun._inArc(at, direction, enemy.position, reach, minDot: .55) ||
          _lineBlocked(at, enemy.position))
        continue;
      enemy.stunned = max(.65 + talentSteps * .08, enemy.stunned);
      _hitEnemy(
        enemy,
        11 + talentSteps * 3.0,
        ownerCanHeal: owner == null,
        sourceCloneId: owner,
      );
    }
    _recordImpact(LiteImpactTarget.explosion, _nextId++, at + direction);
  }
}
