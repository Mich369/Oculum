part of 'oculum_lite_run.dart';

enum LiteThreatRank {
  normal(.20, .56),
  elite(.35, .62),
  miniBoss(.40, .68),
  boss(.50, .74);

  const LiteThreatRank(this.openHealthThreshold, this.oculumOpenChance);
  final double openHealthThreshold;
  final double oculumOpenChance;
}

// Membership is taken from the runtime and the approved Bestiary's explicit role.
const _secretMiniBosses = {
  'smiling_storm',
  'habitat_postea_regina_delle_officine',
  'habitat_ghiaccio_regina_del_disgelo_nero',
  'habitat_sacro_serpente_del_sigillo_santo',
  'habitat_sotterraneo_maggiore_pipistrello_del_buio_minerale',
};

enum _EnemyOpen {
  mirror(.88, 10.5),
  solrel(1.06, 9.8),
  campana(.91, 6.0),
  pustryth(1.04, 7.0),
  rasvyr(.93, 4.1),
  ragno(1.08, 13),
  eliteSolare(1.14, 13),
  goblin(1.0, 9);

  const _EnemyOpen(this.warning, this.reach);
  final double warning, reach;
}

extension LiteEnemyTactics on LiteRun {
  LiteThreatRank threatRankFor(LiteEnemy enemy) {
    if (enemy._floorPrincipalRank case final rank?) return rank;
    final identity = _secretActors[enemy.id];
    if (enemy.kind == LiteEnemyKind.divoramitu ||
        _secretMiniBosses.contains(identity)) {
      return LiteThreatRank.miniBoss;
    }
    if (enemy.banditWarden) return LiteThreatRank.elite;
    if (enemy.kind.boss || _liteSecretBossData.containsKey(identity)) {
      return LiteThreatRank.boss;
    }
    return enemy.kind.elite || enemy.chamberSeat != null
        ? LiteThreatRank.elite
        : LiteThreatRank.normal;
  }

  bool _openEmergency(LiteEnemy enemy) =>
      difficulty == LiteDifficulty.oculum &&
      enemy.hp <= enemy.maxHp * threatRankFor(enemy).openHealthThreshold;

  double _enemyOpenProbability(LiteEnemy enemy) {
    if (_openEmergency(enemy)) return threatRankFor(enemy).oculumOpenChance;
    return switch (difficulty) {
      LiteDifficulty.moltoFacile => .0015,
      LiteDifficulty.facile => .003,
      LiteDifficulty.medio => .006,
      LiteDifficulty.difficile => .012,
      LiteDifficulty.oculum => .018,
    };
  }

  double _enemySkillRecovery(LiteEnemy enemy, LiteEnemyRole role) {
    final adaptation = switch (difficulty) {
      LiteDifficulty.moltoFacile => -.12,
      LiteDifficulty.facile => -.06,
      LiteDifficulty.medio => 0.0,
      LiteDifficulty.difficile => .12,
      LiteDifficulty.oculum => .22,
    };
    final emphasis = switch (role) {
      LiteEnemyRole.assaltatore => 1.03,
      LiteEnemyRole.difensore => .72,
      LiteEnemyRole.incantatore => 1.25,
      LiteEnemyRole.tiratore => .94,
      LiteEnemyRole.equilibrato => .80,
    };
    return (enemy.profile?.recoveryRate ?? 1) * (1 + adaptation * emphasis);
  }

  // Invoked only from a validated action opportunity. A newly reached emergency
  // grants one earlier check. Ordinary misses wait for the separate decision timer.
  bool _enemyOpenReady(LiteEnemy enemy) =>
      !enemy._openSpent &&
      !enemy.kind.echo &&
      !enemy.mirrorSummon &&
      (time + 1e-9 >= enemy._openDecisionAt ||
          _openEmergency(enemy) && !enemy._openEmergencyChecked);

  bool _considerEnemyOpen(LiteEnemy enemy) {
    if (!_enemyOpenReady(enemy)) return false;
    enemy._openEmergencyChecked |= _openEmergency(enemy);
    enemy._openDecisionAt = time + 5.4 - difficulty.index * .60;
    var arenaSalt = 17;
    for (final unit in inputArena.codeUnits) {
      arenaSalt = (arenaSalt * 31 + unit) & 0x7fffffff;
    }
    final decision = ++enemy._openDecisionNumber;
    final random =
        _LiteRandom(seed ^ arenaSalt ^ (enemy.id * 181081) ^ (decision * 79333))
          ..nextDouble()
          ..nextDouble();
    if (random.nextDouble() >= _enemyOpenProbability(enemy)) return false;
    enemy._openSpent = true;
    return true;
  }

  bool _enemyCanSeeOpenTarget(
    LiteEnemy enemy,
    double reach, {
    Point<double>? aimedAt,
  }) {
    if (_assassinVeiled || restHub || _combatantsSheltered) return false;
    final guard = enemy.guard;
    if (guard != null &&
        (guard.mode != LiteGuardMode.allerta ||
            !_guardCanCompleteAttack(enemy))) {
      return false;
    }
    final mind = _aggressiveSight[enemy.id];
    bool visible(Point<double> at, int id) =>
        (aimedAt == null || at.distanceTo(aimedAt) < .1) &&
        enemy.position.distanceTo(at) <= reach &&
        !inExplorationAtrium(at) &&
        !stillnessRingInvisible(id) &&
        !_boxHiddenFrom(id, enemy.id) &&
        !_lineBlocked(enemy.position, at) &&
        !bushBlocksSight(
          enemy.position,
          at,
          ignoreBush: mind?._bushEntries[id],
        );
    return _humanEyes.any(
          (actor) => actor.active && visible(actor.at, actor.id),
        ) ||
        clones.any(
          (ally) =>
              ally.hp > 0 &&
              !ally.corrupted &&
              !companionConcealed(ally) &&
              visible(ally.position, ally.id),
        );
  }

  _EnemyOpen? _enemyNativeOpen(LiteEnemy enemy) => switch (enemy.kind) {
    LiteEnemyKind.solrel => _EnemyOpen.solrel,
    LiteEnemyKind.moscaCampana => _EnemyOpen.campana,
    LiteEnemyKind.pustryth => _EnemyOpen.pustryth,
    LiteEnemyKind.rasvyr => _EnemyOpen.rasvyr,
    LiteEnemyKind.ragnoSaldatore => _EnemyOpen.ragno,
    LiteEnemyKind.eliteSolare => _EnemyOpen.eliteSolare,
    LiteEnemyKind.reGoblin => _EnemyOpen.goblin,
    _ => null,
  };

  static const _openTitles = {
    _EnemyOpen.solrel: LiteHero.solrel,
    _EnemyOpen.campana: LiteHero.moscaCampana,
    _EnemyOpen.pustryth: LiteHero.pustryth,
    _EnemyOpen.rasvyr: LiteHero.rasvyr,
    _EnemyOpen.ragno: LiteHero.ragnoSaldatore,
    _EnemyOpen.eliteSolare: LiteHero.eliteSolare,
    _EnemyOpen.goblin: LiteHero.reGoblin,
  };

  bool _goblinRetinueMissing(LiteEnemy enemy) =>
      enemies
              .where(
                (ally) =>
                    ally.hp > 0 && ally.kind == LiteEnemyKind.goblinColtello,
              )
              .length <
          2 ||
      !enemies.any(
        (ally) => ally.hp > 0 && ally.kind == LiteEnemyKind.goblinFango,
      ) ||
      enemy.glueRetinue &&
          !enemies.any(
            (ally) => ally.hp > 0 && ally.kind == LiteEnemyKind.goblinColla,
          );

  bool _beginEnemyOpen(LiteEnemy enemy, _EnemyOpen kind, Point<double> target) {
    if (!_enemyOpenReady(enemy) ||
        !enemies.contains(enemy) ||
        (kind == _EnemyOpen.goblin &&
            (enemy.summonIn < 2 || !_goblinRetinueMissing(enemy))) ||
        !_enemyCanSeeOpenTarget(enemy, kind.reach, aimedAt: target) ||
        !_considerEnemyOpen(enemy)) {
      return false;
    }
    enemy
      .._openQueued = kind
      ..attackTarget = target
      ..windup = kind.warning;
    return true;
  }

  Iterable<LiteSecretCue> enemyOpenWarnings(LiteEnemy enemy) sync* {
    final attack = enemy._openQueued;
    final target = enemy.attackTarget;
    if (attack == null || target == null || enemy.hp <= 0 || !enemy.attacking)
      return;
    final from = enemy.position;
    final label =
        (enemy.mirror?.hero ?? _openTitles[attack])?.openName ?? 'Open';
    LiteSecretCue cue(
      String shape,
      Point<double> end,
      double radius, {
      double width = 0,
      double span = 0,
      bool support = false,
    }) => LiteSecretCue._(
      'enemy-open-' + attack.name,
      label,
      shape,
      from,
      end,
      radius,
      width,
      span,
      enemy.windup,
      attack.warning,
      support: support,
    );
    switch (attack) {
      case _EnemyOpen.mirror || _EnemyOpen.goblin:
        yield cue(
          'ring',
          from,
          1.55 + enemy.radius,
          width: .62 + enemy.radius,
          support: true,
        );
      case _EnemyOpen.rasvyr || _EnemyOpen.campana:
        yield cue('circle', from, attack.reach);
      case _EnemyOpen.solrel:
        yield cue('cone', target, attack.reach, span: cos(.72));
      case _EnemyOpen.pustryth:
        final direction = LiteRun._unit(target - from);
        for (final endpoint in _miasmaLaneEnds(from, direction, attack.reach)) {
          yield cue(
            'line',
            endpoint,
            from.distanceTo(endpoint),
            width: liteMiasmaLaneWidth,
          );
        }
      case _EnemyOpen.ragno || _EnemyOpen.eliteSolare:
        yield cue('line', target, attack.reach, width: .35);
    }
  }

  bool _tickQueuedEnemyOpen(LiteEnemy enemy, double elapsed) {
    final kind = enemy._openQueued;
    if (kind == null) return false;
    final target = enemy.attackTarget;
    if (!enemy.attacking ||
        enemy.stunned > 0 ||
        enemy.muddied > 0 ||
        enemy.clashRemaining > 0 ||
        target == null ||
        !_enemyCanSeeOpenTarget(enemy, kind.reach + .8)) {
      enemy
        .._openQueued = null
        ..windup = 0
        ..cooldown = max(.28, enemy.cooldown);
      return false;
    }
    enemy.windup = max(0, enemy.windup - elapsed);
    if (enemy.attacking) return true;
    enemy._openQueued = null;
    final from = enemy.position;
    final heading = LiteRun._unit(target - from);
    if (kind == _EnemyOpen.mirror) {
      if (enemy.mirror != null &&
          _copyOpen(enemy, heading, from.distanceTo(target))) {
        enemy.cooldown = .85;
      }
      return true;
    }
    final damage =
        enemy.attackDamage *
        difficulty.enemyStrength *
        (1 + .05 * max(0, stage - 1)) *
        _seedEnemyScale *
        _rushDamageRatio(enemy);
    switch (kind) {
      case _EnemyOpen.solrel:
        _solrelVolley(from, heading, damage * 1.38, hostile: enemy.id, fan: 2);
      case _EnemyOpen.campana:
        _hostileBell(enemy, heading, kind.reach, damage * 1.36, stun: .68);
      case _EnemyOpen.pustryth:
        _putridWeb(
          from,
          heading,
          reach: kind.reach,
          damage: damage * 1.4,
          open: true,
          caster: enemy,
        );
      case _EnemyOpen.rasvyr:
        void push(Point<double> at, void Function(Point<double>) move) {
          if (from.distanceTo(at) > kind.reach || _lineBlocked(from, at))
            return;
          final displacement = LiteRun._unit(at - from) * 2.9;
          var chosen = at;
          for (var i = 0; i < 12; i++) {
            chosen = _move(chosen, displacement * (1 / 12), .35);
          }
          move(chosen);
        }
        final party = _damageableAllies;
        final vitality = {for (final ally in party) ally.id: ally.hp};
        final before = hp;
        _astralImpact(from, kind.reach, damage * 1.44, hostileSourceId: enemy.id);
        if (hp < before && hp > 0) push(position, (at) => position = at);
        for (final ally in party) {
          if (ally.hp > 0 && ally.hp < vitality[ally.id]!) {
            push(ally.position, (at) => ally.position = at);
          }
        }
      case _EnemyOpen.ragno || _EnemyOpen.eliteSolare:
        _milestoneWave(
          this,
          from,
          heading,
          damage * 1.36,
          null,
          kind: LiteProjectileKind.plasma,
          range: kind.reach,
          speed: kind == _EnemyOpen.ragno ? 37 : 42,
          hostile: true,
        );
      case _EnemyOpen.goblin:
        _goblinSummons(enemy, enemy.summonIn);
      case _EnemyOpen.mirror:
        break;
    }
    enemy
      .._strikePose = .28
      ..cooldown = 1.45;
    return true;
  }

  bool _tryMirrorOpenWarning(LiteEnemy enemy, Point<double> target) {
    final mirror = enemy.mirror;
    if (mirror == null ||
        mirror.openUses > 0 ||
        mirror.openCooldown > 0 ||
        mirror.oculum < LiteRun.granSummonCost ||
        _openScenes.isNotEmpty ||
        mirror.hero == LiteHero.doppelganger) {
      return false;
    }
    final grade = LiteRun.openGradeFor(mirror.sourceLevel);
    final reach = switch (mirror.hero) {
      LiteHero.assassino => 4.6,
      LiteHero.moscaCampana => 5.8 + grade * .36,
      LiteHero.solrel => 9.2,
      LiteHero.pustryth => 6.8 + grade * .25,
      LiteHero.armadilloCorazzato => 6.3,
      LiteHero.gablyn => 8.8,
      LiteHero.ashley => 5.5 + .45 * (grade - 1),
      LiteHero.babyForestDemon => 5.6,
      LiteHero.slimeBlu => 3.3,
      LiteHero.demoneIntermedio ||
      LiteHero.vesanybel ||
      LiteHero.dronePostea => 4.5 + grade * .4,
      LiteHero.brigantePet || LiteHero.fabbro => 8,
      _ => _EnemyOpen.mirror.reach,
    };
    return enemy.position.distanceTo(target) <= reach &&
        _beginEnemyOpen(enemy, _EnemyOpen.mirror, target);
  }
}
