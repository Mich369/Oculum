part of 'oculum_lite_run.dart';

extension LiteGhostBodyCombat on LiteRun {
  String? ghostBodyAttackName([LiteCoopFighter? fighter]) {
    final body = _controlledGhostBody(fighter?.id ?? 0);
    if (body == null) return null;
    if (_ghostSecretBossMove(body, 0) case final move?) {
      return move.value['name'] as String;
    }
    if (_ghostSecretRosterMove(body, 0) case final move?) return move.label;
    return switch (body.kind) {
      LiteEnemyKind.arconte => LiteArchonAttack.impact.label,
      LiteEnemyKind.aerovyr => 'Ventaglio di tempesta',
      LiteEnemyKind.granScostumato => 'Cannonata',
      LiteEnemyKind.veyrth => 'Sfere di Veyrth',
      LiteEnemyKind.megaPolloBionico => LiteMegaPolloAttack.raffica.label,
      LiteEnemyKind.scienziatoPazzo => LitePosteaScientistAttack.pugno.label,
      _ => 'Attacco · ${body.name}',
    };
  }

  String? ghostBodyTalentName([LiteCoopFighter? fighter]) {
    final body = _controlledGhostBody(fighter?.id ?? 0);
    if (body == null) return null;
    if (_ghostSecretBossMove(body, 1) case final move?) {
      return move.value['name'] as String;
    }
    if (_ghostSecretRosterMove(body, 1) case final move?) return move.label;
    return switch (body.kind) {
      LiteEnemyKind.arconte => LiteArchonAttack.fault.label,
      LiteEnemyKind.aerovyr => 'Croce della tempesta',
      LiteEnemyKind.granScostumato => 'Bombardamento',
      LiteEnemyKind.veyrth => 'Raggio di Veyrth',
      LiteEnemyKind.divoramitu ||
      LiteEnemyKind.divoramituBoss => 'Agguato sotterraneo',
      LiteEnemyKind.reGoblin => 'Carica del Re',
      LiteEnemyKind.diavolo => 'Salva delle fiamme',
      LiteEnemyKind.luce => 'Verdetto',
      LiteEnemyKind.ombra => 'Passo d’ombra',
      LiteEnemyKind.guardianoSolare ||
      LiteEnemyKind.eliteSolare => 'Raggio solare',
      LiteEnemyKind.custodeLunare ||
      LiteEnemyKind.eliteLunare => 'Falci lunari',
      LiteEnemyKind.vesanybel => 'Rintocco di bronzo',
      LiteEnemyKind.thalvyr => 'Schianto glaciale',
      LiteEnemyKind.baghest => 'Morsa scarlatta',
      LiteEnemyKind.fayrek => 'Morso di Fayrek',
      LiteEnemyKind.pustryth => 'Ragnatela di miasma',
      LiteEnemyKind.moscaCampana => 'Rintocco',
      LiteEnemyKind.rasvyr => 'Impatto astrale',
      LiteEnemyKind.megaPolloBionico => LiteMegaPolloAttack.carica.label,
      LiteEnemyKind.scienziatoPazzo => LitePosteaScientistAttack.schianto.label,
      _ => 'Talento · ${body.name}',
    };
  }

  String? ghostBodyOpenName([LiteCoopFighter? fighter]) {
    final body = _controlledGhostBody(fighter?.id ?? 0);
    return body == null ? null : _ghostBodyOpenTitle(body);
  }

  String? _ghostBodyOpenTitle(LiteEnemy body) {
    final species = secretEnemyId(body);
    if (_liteSecretBossData.containsKey(species)) {
      return _ghostSecretBossMove(body, 2)?.value['name'] as String?;
    }
    if (_secretRosterProfiles.containsKey(species)) {
      return _ghostSecretRosterMove(body, 2)?.label;
    }
    return switch (body.kind) {
      LiteEnemyKind.arconte => LiteArchonAttack.crown.label,
      LiteEnemyKind.aerovyr => 'Corona della tempesta',
      LiteEnemyKind.divoramitu ||
      LiteEnemyKind.divoramituBoss => 'Bocca della Cripta',
      LiteEnemyKind.guardianoSolare => 'Corona solare',
      LiteEnemyKind.custodeLunare => 'Eclissi lunare',
      LiteEnemyKind.baghest => 'Onda scarlatta',
      LiteEnemyKind.thalvyr => 'Corona glaciale',
      LiteEnemyKind.fayrek => 'Schianto del tronco',
      LiteEnemyKind.megaPolloBionico => LiteMegaPolloAttack.uova.label,
      LiteEnemyKind.scienziatoPazzo => LitePosteaScientistAttack.macerie.label,
      LiteEnemyKind.forestDemon => 'Schianto della foresta',
      LiteEnemyKind.costrutto => 'Onda del costrutto',
      LiteEnemyKind.miruscyrus => 'Carica di Miruscyrus',
      _ =>
        (LiteEnemyTactics._openTitles[_enemyNativeOpen(body)] ??
                body.kind.playableBoss ??
                _ghostBodyHero[body.kind])
            ?.openName,
    };
  }

  static const _ghostBodyHero = {
    LiteEnemyKind.granScostumato: LiteHero.granScostumato,
    LiteEnemyKind.scostubandito: LiteHero.scostubandito,
    LiteEnemyKind.babyForestDemon: LiteHero.babyForestDemon,
    LiteEnemyKind.dronePostea: LiteHero.dronePostea,
    LiteEnemyKind.armadilloCorazzato: LiteHero.armadilloCorazzato,
    LiteEnemyKind.diavolo: LiteHero.diavolo,
    LiteEnemyKind.demoneIntermedio: LiteHero.demoneIntermedio,
    LiteEnemyKind.demoneMaggiore: LiteHero.demoneMaggiore,
    LiteEnemyKind.demoneMinore: LiteHero.demoneMinore,
  };

  bool canUseGhostBodyOpen([LiteCoopFighter? fighter]) {
    final state = _validPossession(fighter?.id ?? 0);
    final body = _controlledGhostBody(fighter?.id ?? 0);
    return isGhost(fighter) &&
        !finished &&
        !shopOpen &&
        !restHub &&
        !soloOpenFrozen &&
        body != null &&
        state != null &&
        _ghostBodyReady(body, state) &&
        _ghostBodyOpenTitle(body) != null &&
        openRoomsRemaining(fighter) == 0 &&
        (fighter?.oculum ?? oculum) >= LiteRun.granSummonCost;
  }

  bool _ghostBodyReady(LiteEnemy body, _LiteGhostPossession state) =>
      !body.blocking &&
      body.stunned <= 0 &&
      !body.conditions.frozen &&
      body.windup <= 0 &&
      state.recovery <= 0;

  bool _useGhostBodyOpen(Point<double> target, LiteCoopFighter? fighter) {
    if (!target.x.isFinite ||
        !target.y.isFinite ||
        fighter?.connected == false ||
        !canUseGhostBodyOpen(fighter)) {
      return false;
    }
    final actor = fighter?.id ?? 0;
    final body = _controlledGhostBody(actor)!;
    final state = _validPossession(actor)!;
    final title = _ghostBodyOpenTitle(body)!;
    final axis = _ghostAxis(body.position, target, fighter);
    _castGhostBodyMove(body, target, axis, fighter, special: true, open: true);
    _registerOpenRoom();
    if (fighter == null) {
      _openUsedInRoom = _openCombatRooms.length;
      oculum -= LiteRun.granSummonCost;
    } else {
      fighter._openUsedInRoom = _openCombatRooms.length;
      fighter.oculum -= LiteRun.granSummonCost;
    }
    state.recovery = max(1.4, body.windup + .4);
    message = 'Open · $title.';
    return true;
  }

  bool? _tryGhostBodyStrike(
    Point<double> target,
    LiteCoopFighter? fighter, {
    required bool special,
  }) {
    final actor = fighter?.id ?? 0;
    final state = _validPossession(actor);
    if (state == null) return null;
    final body = _controlledGhostBody(actor);
    if (body == null ||
        shopOpen ||
        restHub ||
        !_ghostBodyReady(body, state) ||
        special && state.talentRecovery > 0) {
      return false;
    }
    final axis = _ghostAxis(body.position, target, fighter);
    _castGhostBodyMove(body, target, axis, fighter, special: special);
    state.recovery = max(
      .48,
      max(body.windup, LiteRun._basicEnemyWindup(body.kind)) + .24,
    );
    if (special) state.talentRecovery = max(1.2, state.recovery * 2);
    return true;
  }

  void _castGhostBodyMove(
    LiteEnemy body,
    Point<double> target,
    Point<double> axis,
    LiteCoopFighter? fighter, {
    required bool special,
    bool open = false,
  }) {
    final actor = fighter?.id ?? 0;
    if (axis.x.abs() > .001) body._bodyFacingRight = axis.x >= 0;
    if (body._hasBossFacing) {
      body._faceBossAlong(axis);
    } else {
      body._poseFacing = LiteActorFacing.fromDirection(axis) ?? body._poseFacing;
    }
    final from = body.position;
    final aimed = target == from ? from + axis : target;
    final slot = open
        ? 2
        : special
        ? 1
        : 0;
    if (_ghostSecretBossMove(body, slot) case final move?) {
      _castGhostSecretBossMove(body, move, aimed, axis, actor);
      return;
    }
    if (_ghostSecretRosterMove(body, slot) case final move?) {
      _castGhostSecretRosterMove(body, move, aimed, axis, fighter);
      return;
    }
    if (body.kind == LiteEnemyKind.arconte) {
      final attack = open
          ? LiteArchonAttack.crown
          : special
          ? LiteArchonAttack.fault
          : LiteArchonAttack.impact;
      body
        ..attackTarget = attack == LiteArchonAttack.impact
            ? _frontierGround(
                from,
                axis,
                min(8.0, aimed.distanceTo(from).toDouble()),
              )
            : aimed
        ..archonAttack = attack
        ..windup = attack.windup;
      return;
    }
    if (body.kind == LiteEnemyKind.aerovyr) {
      final pattern = open
          ? LiteStormPattern.corona
          : special
          ? LiteStormPattern.croce
          : LiteStormPattern.ventaglio;
      final phase = aerovyrPhase(body);
      final mark = _frontierGround(
        from,
        axis,
        min(13.0, aimed.distanceTo(from).toDouble()),
      );
      body
        .._stormPattern = pattern
        .._stormPhase = phase
        ..attackTarget = mark
        ..windup = LiteStormWarning(pattern, from, mark, phase, 0).duration;
      return;
    }

    final power = body.attackDamage;
    body._strikePose = .28;
    if (open && _castGhostBodyNativeOpen(body, axis, actor, power)) return;
    if (_castGhostBodyFamilyMove(
      body,
      aimed,
      axis,
      fighter,
      special: special,
      open: open,
    )) {
      return;
    }

    final firstShot = projectiles.length;
    _mimicStrike(
      LiteMimicForm(body.kind, body.maxHp, body.hp, power),
      from,
      axis,
      fighter?.id,
      special: special,
      factor: open ? 1.65 : 1,
      possessedBody: body.id,
    );
    for (final shot in projectiles.skip(firstShot)) {
      shot.hit.add(body.id);
    }
    final after = fighter?.position ?? position;
    if (_blocked(after, body.radius) ||
        inExplorationAtrium(after) ||
        _keepOutsideExpansionArena(from, after, fighter) != after) {
      _placeGhostInBody(body, fighter);
    } else {
      body.position = after;
    }
  }

  void _tickGhostBodyAction(LiteEnemy body, double elapsed) {
    if (body.windup <= 0 || body.hp <= 0 || body.conditions.frozen) return;
    final actor = ghostControllerOf(body);
    if (actor == null) return;
    if (body.stunned > 0) {
      _cancelGhostBodyAttack(body);
      return;
    }
    final storm = stormWarning(body);
    body.windup = max(0, body.windup - elapsed);
    if (body.windup > 1e-9) return;
    body.windup = 0;
    if (body.archonAttack case final attack?) {
      _resolveArchonAttack(body, attack, ghostActor: actor);
      body.archonAttack = null;
    } else if (storm != null) {
      _releasePossessedStorm(body, storm, actor);
      body._stormPattern = null;
    }
    body.attackTarget = null;
  }

  Iterable<LiteEnemy> get _ghostBodyFoes => enemies.where(
    (foe) => foe.hp > 0 && !isGhostPossessedBody(foe) && !_enemyIntangible(foe),
  );

  void _ghostBodyHit(
    LiteEnemy foe,
    double damage,
    Point<double> origin,
    int actor, {
    bool magic = false,
    List<LiteCondition> conditions = const [],
  }) => _hitEnemy(
    foe,
    damage,
    ownerCanHeal: false,
    sourceCloneId: actor,
    vampireStrike: false,
    impactFrom: origin,
    briganteBoost: false,
    hitConditions: conditions,
    hitElement: magic ? _LiteHitElement.magic : _LiteHitElement.physical,
  );

  void _ghostBodyArea(
    Point<double> center,
    double radius,
    double damage,
    int actor, {
    bool magic = false,
    double stun = 0,
    double push = 0,
  }) {
    _recordImpact(LiteImpactTarget.explosion, _nextId++, center);
    for (final foe in _ghostBodyFoes.toList(growable: false)) {
      final point = foe.closestHitboxPoint(center);
      if (point.distanceTo(center) > radius + foe.hitboxRadius ||
          _lineBlocked(center, point))
        continue;
      final before = foe.hp;
      _ghostBodyHit(foe, damage, center, actor, magic: magic);
      if (foe.hp <= 0 || foe.hp >= before) continue;
      final capped = foe.kind.boss
          ? min(.24, stun)
          : foe.kind.elite
          ? min(.48, stun)
          : stun;
      foe.stunned = max(foe.stunned, capped);
      if (push > 0) {
        foe.position = _moveEnemyFromImpact(
          foe,
          LiteRun._unit(foe.position - center) * push,
        );
      }
    }
  }

  LiteProjectile _ghostBodyProjectile(
    LiteEnemy body,
    Point<double> axis,
    int actor,
    LiteProjectileKind kind,
    double damage, {
    double speed = 16,
    double range = 12,
    bool magic = false,
    int bounces = 0,
  }) => LiteProjectile(
    position: body.position,
    direction: axis,
    speed: speed,
    remaining: range,
    damage: damage,
    kind: kind,
    ownerCanHeal: false,
    sourceCloneId: actor,
    magic: magic,
    bounces: bounces,
  )..hit.add(body.id);

  Point<double> _ghostBodyCharge(
    LiteEnemy body,
    Point<double> axis,
    double reach,
    LiteCoopFighter? fighter,
  ) {
    final from = body.position;
    var at = from;
    final steps = max(1, (reach / .20).ceil());
    for (var index = 0; index < steps; index++) {
      final next = _move(at, axis * (reach / steps), body.radius);
      if (inExplorationAtrium(next) ||
          _keepOutsideExpansionArena(from, next, fighter) != next)
        break;
      at = next;
    }
    body.position = at;
    _placeGhostInBody(body, fighter);
    return at;
  }

  void _releasePossessedStorm(LiteEnemy body, LiteStormWarning cue, int actor) {
    body._strikePose = .24;
    final damage = body.attackDamage * (cue.phase == 3 ? 1.76 : 1.43);
    if (cue.pattern == LiteStormPattern.ventaglio) {
      for (final angle in cue.spread) {
        projectiles.add(
          _ghostBodyProjectile(
            body,
            _rotate(cue.direction, angle),
            actor,
            LiteProjectileKind.veyrthSphere,
            damage * .77,
            speed: 12 + cue.phase.toDouble(),
            magic: true,
          ),
        );
      }
      return;
    }
    for (final foe in _ghostBodyFoes.toList(growable: false)) {
      final at = foe.closestHitboxPoint(cue.target);
      final radius = at.distanceTo(cue.target);
      final hit = cue.pattern == LiteStormPattern.corona
          ? radius >= cue.inner - foe.hitboxRadius &&
                radius <= cue.outer + foe.hitboxRadius
          : cue.marks.any(
              (mark) => mark.distanceTo(at) <= cue.radius + foe.hitboxRadius,
            );
      if (hit && !_lineBlocked(cue.origin, at)) {
        _ghostBodyHit(foe, damage, cue.target, actor, magic: true);
      }
    }
    _recordStormEffect(
      LiteCombatImpact(
        LiteImpactTarget.stormRelease,
        body.id,
        cue.origin,
        time,
        life: cue.phase.toDouble(),
        shield: cue.pattern.index.toDouble(),
        end: cue.target,
        enemyKind: body.kind,
      ),
    );
  }

  bool _castGhostBodyNativeOpen(
    LiteEnemy body,
    Point<double> axis,
    int actor,
    double damage,
  ) {
    final from = body.position;
    switch (_enemyNativeOpen(body)) {
      case _EnemyOpen.solrel:
        _solrelVolley(from, axis, damage * 1.38, shooter: actor, fan: 2);
      case _EnemyOpen.campana:
        _bestiaryCue(LiteBestiaryCue.bell, from, axis * pi, 6, actor);
        _ghostBodyArea(from, 6, damage * 1.36, actor, stun: .68);
      case _EnemyOpen.pustryth:
        _putridWeb(
          from,
          axis,
          reach: 7,
          damage: damage * 1.4,
          open: true,
          owner: actor,
        );
      case _EnemyOpen.rasvyr:
        _ghostBodyArea(from, 4.1, damage * 1.44, actor, push: 2.9);
      case _EnemyOpen.ragno || _EnemyOpen.eliteSolare:
        projectiles.add(
          _ghostBodyProjectile(
            body,
            axis,
            actor,
            LiteProjectileKind.plasma,
            damage * 1.36,
            speed: 37,
            range: 13,
            magic: true,
          ),
        );
      case _EnemyOpen.goblin:
        final rank = LiteRun.openGradeFor(
          _coopFighterById(actor)?.level ?? level,
        );
        _goblinRetinue(from, axis, actor, rank);
        if (body.glueRetinue &&
            !clones.any(
              (ally) =>
                  ally.hp > 0 &&
                  ally.ownerId == actor &&
                  ally.companion == LiteCompanion.goblinColla,
            )) {
          _summonCompanions(
            LiteCompanion.goblinColla,
            1,
            from,
            axis,
            actor,
            rank,
            damageMultiplier: LiteRun.openPower,
          );
        }
      case _EnemyOpen.mirror || null:
        return false;
    }
    return true;
  }

  MapEntry<String, Map>? _ghostSecretBossMove(LiteEnemy body, int slot) {
    final moves = _liteSecretBossData[secretEnemyId(body)]?['moves'];
    if (moves is! Map || moves.isEmpty) return null;
    final entry = moves.entries.elementAtOrNull(slot);
    final selected = entry ?? (slot == 2 ? null : moves.entries.first);
    if (selected == null) return null;
    return MapEntry(selected.key as String, selected.value as Map);
  }

  _SecretRosterMove? _ghostSecretRosterMove(LiteEnemy body, int slot) {
    final moves = _secretRosterProfiles[secretEnemyId(body)]?.moves;
    if (moves == null || moves.isEmpty) return null;
    final open = moves.last.id == 'tempesta-fulmine' ? moves.last : null;
    if (slot == 2) return open;
    final selected = moves.elementAtOrNull(slot);
    return selected == null || selected == open ? moves.first : selected;
  }

  void _castGhostSecretBossMove(
    LiteEnemy body,
    MapEntry<String, Map> move,
    Point<double> target,
    Point<double> axis,
    int actor,
  ) {
    final parameters = move.value;
    final pattern = parameters['pattern'];
    body._strikePose = .28;
    if (pattern == 'stationaryShield') {
      body.erratoWard = max(
        body.erratoWard,
        body.maxHp * (parameters['shieldFraction'] as num).toDouble(),
      );
      _recordImpact(LiteImpactTarget.chamberStrike, _nextId++, body.position);
      return;
    }
    if (pattern == 'projectileFan') {
      final count = _int(parameters['rays']).clamp(2, 20);
      final sweep = _num(parameters['fanDegrees']) * pi / 180;
      for (var ray = 0; ray < count; ray++) {
        projectiles.add(
          _ghostBodyProjectile(
            body,
            _rotate(axis, sweep * (ray / (count - 1) - .5)),
            actor,
            LiteProjectileKind.veyrthSphere,
            body.attackDamage * .75,
            speed: 12,
            magic: true,
          ),
        );
      }
      return;
    }
    final aimed = _frontierGround(
      body.position,
      axis,
      min(13.0, body.position.distanceTo(target).toDouble()),
    );
    final cue = _secretBossCueFor(body, move.key, parameters, aimed, 0);
    _resolveGhostSecretCue(cue, body.attackDamage, actor, magic: true);
  }

  void _castGhostSecretRosterMove(
    LiteEnemy body,
    _SecretRosterMove move,
    Point<double> target,
    Point<double> axis,
    LiteCoopFighter? fighter,
  ) {
    final actor = fighter?.id ?? 0;
    final from = body.position;
    final strength = move.damage;
    final reach = min(move.startRange, from.distanceTo(target).toDouble());
    final aimed = _frontierGround(from, axis, reach);
    body._strikePose = .28;
    if (move.guard > 0) {
      body.erratoWard = max(body.erratoWard, body.maxHp * move.guard);
    }
    final cold = move.element == 'ghiaccio';
    switch (move.action) {
      case _SecretRosterAction.heal:
        final patient = visibleFightBodies
            .where(
              (other) =>
                  isGhostPossessedBody(other) &&
                  other.hp < other.maxHp &&
                  other.position.distanceTo(from) <= move.startRange &&
                  !_lineBlocked(from, other.position),
            )
            .fold(
              body,
              (best, other) =>
                  other.position.distanceTo(target) <
                      best.position.distanceTo(target)
                  ? other
                  : best,
            );
        final healed = min(
          patient.maxHp - patient.hp,
          patient.maxHp * strength,
        );
        patient.hp += healed;
        if (healed > 0) {
          _recordImpact(
            LiteImpactTarget.bunnysHeal,
            patient.id,
            patient.position,
            life: healed,
          );
        }
        return;
      case _SecretRosterAction.sidestep:
        _ghostBodyCharge(body, axis, min(move.extent, reach), fighter);
        return;
      case _SecretRosterAction.ward:
        return;
      case _SecretRosterAction.spike:
        final kind = switch (move.element) {
          'ghiaccio' => LiteProjectileKind.frostBolt,
          'solare' || 'luce' || 'angelico' => LiteProjectileKind.solarBolt,
          _ => LiteProjectileKind.veyrthSphere,
        };
        projectiles.add(
          _ghostBodyProjectile(
            body,
            axis,
            actor,
            kind,
            strength,
            speed: 11,
            range: move.extent,
            magic: true,
          ),
        );
        return;
      case _SecretRosterAction.cover:
        final mark = from + axis * min(1.7, reach);
        if (obstacles.any(
          (cover) => cover.secretRosterCoverOwner == body.id && cover.hp > 0,
        ))
          return;
        _spawnWovenCover(
          body,
          LiteSecretCue._(
            move.id,
            move.label,
            move.shape,
            from,
            mark,
            move.extent,
            move.width,
            0,
            0,
            move.windup,
            support: true,
          ),
        );
        return;
      default:
        break;
    }
    if (move.action == _SecretRosterAction.pounce) {
      _ghostBodyCharge(
        body,
        axis,
        min(move.extent, max(0.0, reach - .88)),
        fighter,
      );
    }
    final origin = body.position;
    final cue = LiteSecretCue._(
      move.id,
      move.label,
      move.shape,
      origin,
      aimed == origin ? origin + axis : aimed,
      move.extent,
      move.shape == 'line' ? move.width : 0,
      move.shape == 'cone' ? move.width : 0,
      0,
      move.windup,
      element: move.element,
    );
    final dealt = _resolveGhostSecretCue(
      cue,
      strength,
      actor,
      magic: move.element != null,
      singleTarget: move.singleTarget,
      conditions: cold ? _coldHitConditions : const [],
      push: switch (move.action) {
        _SecretRosterAction.repel => 2.15,
        _SecretRosterAction.grapple => -.85,
        _ => 0,
      },
    );
    if (move.action == _SecretRosterAction.leech) {
      body.hp = min(body.maxHp, body.hp + dealt * .10);
    }
  }

  double _resolveGhostSecretCue(
    LiteSecretCue cue,
    double damage,
    int actor, {
    required bool magic,
    bool singleTarget = false,
    double push = 0,
    List<LiteCondition> conditions = const [],
  }) {
    final targets = _ghostBodyFoes.where((foe) {
      final point = foe.closestHitboxPoint(cue.origin);
      return cue.covers(point) && !_lineBlocked(cue.origin, point);
    }).toList();
    if (singleTarget) {
      targets.sort(
        (a, b) => a.position
            .distanceTo(cue.origin)
            .compareTo(b.position.distanceTo(cue.origin)),
      );
    }
    var dealt = 0.0;
    for (final foe in singleTarget ? targets.take(1) : targets) {
      final before = foe.hp;
      _ghostBodyHit(
        foe,
        damage,
        cue.origin,
        actor,
        magic: magic,
        conditions: conditions,
      );
      dealt += max(0, before - foe.hp);
      if (push != 0 && foe.hp > 0 && foe.hp < before) {
        foe.position = _moveEnemyFromImpact(
          foe,
          LiteRun._unit(foe.position - cue.origin) * push,
        );
      }
    }
    _recordImpact(LiteImpactTarget.chamberStrike, _nextId++, cue.target);
    return dealt;
  }

  bool _castGhostBodyFamilyMove(
    LiteEnemy body,
    Point<double> target,
    Point<double> axis,
    LiteCoopFighter? fighter, {
    required bool special,
    required bool open,
  }) {
    final from = body.position;
    final actor = fighter?.id ?? 0;
    final damage =
        body.attackDamage *
        (open
            ? 1.7
            : special
            ? 1.25
            : 1);
    Point<double> mark(double reach) => _frontierGround(
      from,
      axis,
      min(reach, from.distanceTo(target).toDouble()),
    );
    void fan(
      LiteProjectileKind kind,
      List<double> spread, {
      double speed = 16,
      double range = 12,
      bool magic = false,
      int bounces = 0,
    }) {
      for (final angle in spread) {
        projectiles.add(
          _ghostBodyProjectile(
            body,
            _rotate(axis, angle),
            actor,
            kind,
            damage * (spread.length > 1 ? .73 : 1),
            speed: speed,
            range: range,
            magic: magic,
            bounces: bounces,
          ),
        );
      }
    }

    void area(
      Point<double> at,
      double radius, {
      bool magic = false,
      double stun = 0,
      double push = 0,
    }) => _ghostBodyArea(
      at,
      radius,
      damage,
      actor,
      magic: magic,
      stun: stun,
      push: push,
    );
    Point<double> charge(double reach) => _ghostBodyCharge(
      body,
      axis,
      min(reach, from.distanceTo(target).toDouble()),
      fighter,
    );

    switch (body.kind) {
      case LiteEnemyKind.granScostumato:
        if (special) {
          final impact = mark(10.5);
          area(impact, open ? 4.6 : 2.85, stun: .6);
        } else {
          fan(LiteProjectileKind.cannon, const [0], speed: 15, range: 14);
        }
      case LiteEnemyKind.scostubandito when special:
        area(mark(7.5), open ? 3.4 : 2.15, stun: .32);
      case LiteEnemyKind.goblinFango || LiteEnemyKind.goblinColla:
        final kind = body.kind == LiteEnemyKind.goblinColla
            ? LiteProjectileKind.glue
            : LiteProjectileKind.mud;
        fan(
          kind,
          special ? const [-.22, 0, .22] : const [0],
          speed: 9.5,
          range: 8.5,
        );
      case LiteEnemyKind.luce:
        area(
          mark(special ? 9.5 : 2.6),
          open
              ? 4.25
              : special
              ? 2.6
              : 1.1,
          magic: special,
          stun: special ? .45 : 0,
        );
      case LiteEnemyKind.ombra:
        area(
          special ? charge(open ? 7.3 : 4.7) : from + axis * .9,
          open
              ? 3.2
              : special
              ? 2.1
              : 1.0,
          stun: special ? .35 : 0,
        );
      case LiteEnemyKind.veyrth:
        if (special && !open) {
          _ghostBodyBeam(body, axis, actor, damage);
        } else if (open) {
          for (var index = 0; index < LiteRun.finalSphereCount; index++) {
            projectiles.add(
              _ghostBodyProjectile(
                body,
                _rotate(axis, index * 2 * pi / LiteRun.finalSphereCount),
                actor,
                LiteProjectileKind.veyrthSphere,
                damage,
                speed: 7.2,
                range: 24,
                magic: true,
              ),
            );
          }
        } else {
          fan(
            LiteProjectileKind.veyrthSphere,
            const [-.36, 0, .36],
            speed: 7.2,
            range: 24,
            magic: true,
          );
        }
      case LiteEnemyKind.divoramitu || LiteEnemyKind.divoramituBoss:
        final impact = special ? charge(open ? 8.0 : 5.2) : from + axis * 1.1;
        area(
          impact,
          open
              ? 3.8
              : special
              ? 2.75
              : 1.65,
          push: special ? 1 : 0,
        );
        if (special)
          _divoramituFields.add(LiteDivoramituField(impact, damage * .2));
      case LiteEnemyKind.guardianoSolare || LiteEnemyKind.eliteSolare:
        fan(
          special ? LiteProjectileKind.solarRay : LiteProjectileKind.solarBolt,
          open ? const [-.55, -.28, 0, .28, .55] : const [0],
          speed: special ? 28 : 14,
          magic: true,
        );
      case LiteEnemyKind.custodeLunare || LiteEnemyKind.eliteLunare:
        if (special) {
          fan(
            LiteProjectileKind.lunarCrescent,
            open ? const [-.8, -.4, 0, .4, .8] : const [-.28, 0, .28],
            magic: true,
          );
        } else {
          area(from + axis * .9, 2.7);
        }
      case LiteEnemyKind.diavolo ||
              LiteEnemyKind.demoneIntermedio ||
              LiteEnemyKind.demoneMaggiore ||
              LiteEnemyKind.demoneMinore
          when special || body.kind == LiteEnemyKind.diavolo:
        fan(
          LiteProjectileKind.fireball,
          open ? const [-.65, -.32, 0, .32, .65] : const [-.28, 0, .28],
          speed: 12,
          range: 14,
          magic: true,
          bounces: 1,
        );
      case LiteEnemyKind.reGoblin ||
              LiteEnemyKind.fayrek ||
              LiteEnemyKind.miruscyrus ||
              LiteEnemyKind.armadilloCorazzato ||
              LiteEnemyKind.rasvyr
          when special:
        area(charge(open ? 6.4 : 4.1), open ? 3.7 : 2.6, stun: .52, push: 1.35);
      case LiteEnemyKind.baghest:
        if (special) {
          area(mark(7.5), open ? 4.2 : 2.85, magic: true, stun: .68);
        } else {
          fan(
            LiteProjectileKind.normal,
            const [-.46, -.23, 0, .23, .46],
            speed: 10.8,
            range: 11,
            magic: true,
          );
        }
      case LiteEnemyKind.sacrycrab ||
              LiteEnemyKind.gelycryn ||
              LiteEnemyKind.thalvyr
          when special:
        area(
          charge(body.kind == LiteEnemyKind.thalvyr ? 5.3 : 3.4),
          open ? 4.25 : 2.6,
          stun: .6,
        );
        if (body.kind == LiteEnemyKind.thalvyr) {
          fan(
            LiteProjectileKind.frostBolt,
            open ? const [-.95, -.55, 0, .55, .95] : const [-.55, 0, .55],
            magic: true,
          );
        }
      case LiteEnemyKind.vesanybel || LiteEnemyKind.moscaCampana:
        final radius = open
            ? 6.2
            : special
            ? 4.4
            : 3.25;
        _bestiaryCue(LiteBestiaryCue.bell, from, axis * pi, radius, actor);
        area(from, radius, stun: special ? .68 : .25);
      case LiteEnemyKind.forestDemon ||
              LiteEnemyKind.babyForestDemon ||
              LiteEnemyKind.costrutto ||
              LiteEnemyKind.golemCarne
          when special:
        area(mark(3.0), open ? 4.3 : 2.7, stun: .55, push: 1.4);
      case LiteEnemyKind.megaPolloBionico:
        if (open) {
          final impact = mark(9.0);
          final flank = Point(-axis.y, axis.x);
          for (final step in const [-1.0, 0.0, 1.0]) {
            final egg = impact + flank * (1.7 * step);
            if (!_lineBlocked(from, egg)) area(egg, 1.75);
          }
        } else if (special) {
          area(charge(7.8), 2.35, stun: .5, push: 1.3);
        } else {
          fan(LiteProjectileKind.megaPolloRaffica, const [
            -.44,
            -.33,
            -.22,
            -.11,
            0,
            .11,
            .22,
            .33,
            .44,
          ]);
        }
      case LiteEnemyKind.scienziatoPazzo:
        if (open) {
          area(mark(11.5), 3.4, stun: .68);
          fan(LiteProjectileKind.looseRock, const [-.42, -.21, 0, .21, .42]);
        } else {
          area(
            special ? charge(8.6) : from + axis * 1.25,
            special ? 3.1 : 1.55,
            stun: special ? .45 : 0,
          );
        }
      default:
        return false;
    }
    return true;
  }

  void _ghostBodyBeam(
    LiteEnemy body,
    Point<double> axis,
    int actor,
    double damage,
  ) {
    final from = body.position;
    var reach = _boundBeam(from, axis);
    for (final wall in obstacles) {
      reach = min(reach, LiteRun._beamCoverDistance(from, axis, wall, reach));
    }
    final end = from + axis * reach;
    _recordStormEffect(
      LiteCombatImpact(
        LiteImpactTarget.fissure,
        _nextId++,
        from,
        time,
        end: end,
      ),
    );
    for (final foe in _ghostBodyFoes.toList(growable: false)) {
      final point = foe.closestHitboxPoint(from);
      final delta = point - from;
      final along = _ghostDot(delta, axis);
      final across = (delta.x * axis.y - delta.y * axis.x).abs();
      if (along >= 0 &&
          along <= reach &&
          across <= .85 + foe.hitboxRadius &&
          !_lineBlocked(from, point)) {
        _ghostBodyHit(foe, damage, from, actor, magic: true);
      }
    }
  }
}
