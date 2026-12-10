part of 'oculum_lite_run.dart';

/// The follower retains the defeated creature's identity. The authority owns
/// its attack and follow state while the presentation reuses the enemy rig.
class LiteCapturedMonster {
  const LiteCapturedMonster._({
    required this.kind,
    required this.radius,
    required this.damage,
    required this.pace,
    required this.reach,
    required this.recovery,
    required this.ranged,
    this.secretId,
    this.livery,
    this.mirror,
    this.banditWarden = false,
    this.floorMimic,
    this.fiveFlames = false,
    this.patalpaMeals = 0,
  });

  final LiteEnemyKind kind;
  final String? secretId;
  final LiteEnemyLivery? livery;
  final LiteMirrorBuild? mirror;
  final bool banditWarden;
  final int? floorMimic;
  final bool fiveFlames;
  final int patalpaMeals;
  final double radius, damage, pace, reach, recovery;
  final bool ranged;

  String get name =>
      _liteSecretSpeciesNames[secretId] ??
      _liteSecretBossData[secretId]?['name'] as String? ??
      (banditWarden
          ? 'Gran Scostumato Elité'
          : fiveFlames
          ? 'Diavolo delle Cinque Fiamme'
          : kind.label);

  LiteEnemy visualActor(LiteClone follower) {
    final facing = LiteActorFacing.playable(
      stride: follower.stride,
      aim: follower.poseAim,
      committedAttack: follower.preparingPose > 0 || follower.swing > 0
          ? follower.poseAim
          : null,
    );
    final actor = LiteEnemy(follower.id, kind, follower.position, follower.maxHp);
    if (actor._hasBossFacing) {
      actor._bossFacing = facing;
    } else {
      actor._poseFacing = facing;
    }
    return actor
      ..hp = follower.hp
      ..livery = livery
      ..mirror = mirror
      .._banditWarden = banditWarden
      .._floorChestIndex = floorMimic
      ..fiveFlames = fiveFlames
      .._patalpa = patalpaMeals > 0
          ? (_LitePatalpaState()..meals = patalpaMeals)
          : null
      .._secretRadius = radius
      .._bodyFacingRight = follower.poseAim.x >= 0
      .._strikePose = follower.swing
      ..windup = follower.preparingPose
      ..archonAttack = kind == LiteEnemyKind.arconte && follower.preparingPose > 0
          ? LiteCapturedFollowers._capturedArchonMoves[follower._capturedMove % 3]
          : null
      ..attackTarget = follower.preparingPose > 0
          ? follower._capturedAttackMark ??
                follower.position + follower.poseAim * reach
          : null
      ..stride._restore(
        follower.stride._frame(),
        facing: follower.stride._frameFacing,
      );
  }

  Map<String, dynamic> get frame => {
    'kind': kind.name,
    if (secretId != null) 'secretId': secretId,
    if (livery != null) 'livery': livery!.name,
    if (mirror != null) 'mirror': mirror!._json(),
    if (banditWarden) 'banditWarden': true,
    if (floorMimic != null) 'floorMimic': floorMimic,
    if (fiveFlames) 'fiveFlames': true,
    if (patalpaMeals > 0) 'patalpaMeals': patalpaMeals,
    'radius': radius,
    'damage': damage,
    'pace': pace,
    'reach': reach,
    'recovery': recovery,
    if (ranged) 'ranged': true,
  };

  static LiteCapturedMonster? _read(Object? raw) {
    if (raw is! Map || raw['kind'] is! String) return null;
    final kind = LiteEnemyKind.values
        .where((item) => item.name == raw['kind'])
        .firstOrNull;
    if (kind == null) return null;
    final species = raw['secretId'];
    final mirror = raw['mirror'];
    return LiteCapturedMonster._(
      kind: kind,
      secretId:
          species is String &&
              (_secretRosterProfiles.containsKey(species) ||
                  _liteSecretBossData.containsKey(species))
          ? species
          : null,
      livery: LiteEnemyLivery.values
          .where((item) => item.name == raw['livery'])
          .firstOrNull,
      mirror: mirror is Map
          ? LiteMirrorBuild._read(Map<String, dynamic>.from(mirror))
          : null,
      banditWarden: raw['banditWarden'] == true,
      floorMimic: raw['floorMimic'] is int
          ? _int(raw['floorMimic']).clamp(0, 40)
          : null,
      fiveFlames: kind == LiteEnemyKind.diavolo && raw['fiveFlames'] == true,
      patalpaMeals: kind == LiteEnemyKind.patalpa
          ? _int(raw['patalpaMeals']).clamp(0, 1000000)
          : 0,
      radius: _num(raw['radius'], kind.radius).clamp(.32, 2.50),
      damage: _num(raw['damage'], 7).clamp(4, 54),
      pace: _num(raw['pace'], kind.speed).clamp(2.4, 5.0),
      reach: _num(raw['reach'], 2).clamp(1.5, 8.5),
      recovery: _num(raw['recovery'], .8).clamp(.42, 1.65),
      ranged: raw['ranged'] == true,
    );
  }
}

extension LiteCapturedFollowers on LiteRun {
  static const captureLimit = 3;

  String get _briganteFloorScope =>
      switch ((inSecretAct, inThirdAct, inActTwo)) {
        (true, _, _) => 'secret:$secretDepth',
        (_, true, _) => 'third:$thirdRoom',
        (_, _, true) => 'second:${realm!.name}:$actRoom',
        _ => 'campaign:$stage',
      };

  int briganteCapturesOnFloor([LiteCoopFighter? fighter]) {
    final kit = fighter?.supply ?? supply;
    if (kit._briganteCaptureFloor == _briganteFloorScope) {
      return kit._briganteCaptureCount;
    }
    if (kit._briganteCaptureFloor != null) return 0;
    // Legacy saves only know the surviving follower records, not their
    // original capture receipts. Count records from the same campaign stage.
    final ownerId = fighter?.id ?? 0;
    return clones
        .where(
          (ally) =>
              ally.ownerId == ownerId &&
              ally.capturedMonster != null &&
              ally.recruitedFloor == stage,
        )
        .length
        .clamp(0, captureLimit);
  }

  void _claimCapturedEnemy(LiteEnemy enemy, LiteCoopFighter? owner) {
    final actor = owner?.hero ?? hero;
    if (actor != LiteHero.brigantePet ||
        (owner?.hp ?? hp) <= 0 ||
        !enemies.contains(enemy))
      return;
    final ownerId = owner?.id ?? 0;
    final roster = clones
        .where(
          (ally) => ally.ownerId == ownerId && ally.capturedMonster != null,
        )
        .toList();
    final used = briganteCapturesOnFloor(owner);
    if (used >= captureLimit ||
        roster.where((ally) => ally.hp > 0).length >= captureLimit)
      return;
    if (roster.length >= captureLimit) {
      final replaced = roster.where((ally) => ally.hp <= 0).firstOrNull;
      if (replaced != null) clones.remove(replaced);
    }
    final secret = secretEnemyId(enemy);
    final ordinary = _secretRosterProfiles[secret];
    final primary = ordinary?.moves.firstOrNull;
    final ranged = primary == null
        ? LiteRun._ranged(enemy.kind)
        : primary.action == _SecretRosterAction.spike ||
              (primary.shape == 'line' && primary.startRange > 5.5);
    final creature = LiteCapturedMonster._(
      kind: enemy.kind,
      secretId: secret,
      livery: enemy.livery,
      mirror: enemy.mirror,
      banditWarden: enemy.banditWarden,
      floorMimic: enemy._floorChestIndex,
      fiveFlames: enemy.fiveFlames,
      patalpaMeals: enemy.patalpaMeals,
      radius: enemy.radius,
      damage: ((primary?.damage ?? enemy._baseAttackDamage) * .68).clamp(
        4.0,
        54.0,
      ),
      pace: (ordinary?.pace ?? enemy.kind.speed).clamp(2.4, 5.0),
      reach: (primary?.startRange ?? (ranged ? 7.0 : 2.3)).clamp(1.5, 8.5),
      recovery: (primary?.recovery ?? (ranged ? .92 : .72)).clamp(.42, 1.65),
      ranged: ranged,
    );
    final life = (enemy.maxHp * .45).clamp(18.0, 180.0);
    final follower = LiteClone(
      enemy.position,
      life,
      LiteWeapon.guanti,
      ownerId: ownerId,
      id: _nextId++,
      recruitedFloor: stage,
    ).._capturedMonster = creature;
    follower._growWith(owner?.level ?? level);
    clones.add(follower);
    (owner?.supply ?? supply)
      .._briganteCaptureFloor = _briganteFloorScope
      .._briganteCaptureCount = used + 1;
    message = '${creature.name} · Segue il brigante.';
  }

  void _tickCapturedMonster(
    LiteClone clone,
    LiteCapturedMonster creature,
    Point<double> owner,
    double elapsed,
  ) {
    clone.cooldown = max(0, clone.cooldown - elapsed);
    if (clone._preparingPose > 0) {
      clone._preparingPose = max(0, clone._preparingPose - elapsed);
      if (clone._preparingPose > 0) return;
      final target = enemies
          .where(
            (enemy) => enemy.id == clone._capturedAttackTarget && enemy.hp > 0,
          )
          .firstOrNull;
      final mark = clone._capturedAttackMark ?? target?.position;
      clone._capturedAttackTarget = null;
      clone._capturedAttackMark = null;
      final training = 1 + .035 * (clone.level - 1).clamp(0, 12);
      final damage = creature.damage * training;
      if (mark != null && creature.kind == LiteEnemyKind.arconte) {
        clone._swing = .23;
        final heading = LiteRun._unit(mark - clone.position);
        if (heading.magnitude > 0) clone._poseAim = heading;
        _resolveCapturedSignature(clone, creature, mark, clone.poseAim, damage);
        return;
      }
      clone._swing = .23;
      if (target == null ||
          clone.position.distanceTo(target.position) > creature.reach + .5 ||
          _lineBlocked(clone.position, target.position))
        return;
      final direction = LiteRun._unit(target.position - clone.position);
      clone._poseAim = direction;
      if (_resolveCapturedSignature(
        clone,
        creature,
        target.position,
        direction,
        damage,
      )) {
        return;
      }
      if (creature.ranged) {
        projectiles.add(
          LiteProjectile(
            position: clone.position,
            direction: direction,
            speed: 13,
            remaining: creature.reach + .5,
            damage: damage,
            ownerCanHeal: false,
            sourceCloneId: clone.id,
            kind: switch (creature.kind) {
              LiteEnemyKind.scostubandito => LiteProjectileKind.rifleBullet,
              LiteEnemyKind.granScostumato => LiteProjectileKind.cannon,
              LiteEnemyKind.ragnoSaldatore => LiteProjectileKind.plasma,
              LiteEnemyKind.veyrth => LiteProjectileKind.veyrthSphere,
              _ => LiteProjectileKind.pulse,
            },
            magic:
                creature.kind == LiteEnemyKind.ragnoSaldatore ||
                creature.kind == LiteEnemyKind.veyrth,
          ),
        );
      } else {
        _hitEnemy(
          target,
          damage,
          ownerCanHeal: false,
          sourceCloneId: clone.id,
          impactFrom: clone.position,
        );
      }
      return;
    }
    final threat = _companionTarget(clone, owner);
    final away = clone.position.distanceTo(owner) > 10;
    final target = away ? null : threat;
    final delta = target == null
        ? owner +
              Point(cos(clone.id * 2.4), sin(clone.id * 2.4)) * 1.72 -
              clone.position
        : target.position - clone.position;
    final heading = LiteRun._unit(delta);
    if (target != null &&
        delta.magnitude <= creature.reach &&
        !_lineBlocked(clone.position, target.position)) {
      if (clone.cooldown <= 0) {
        clone
          .._capturedAttackTarget = target.id
          .._capturedAttackMark = creature.kind == LiteEnemyKind.arconte
              ? target.position
              : null
          .._preparingPose = _capturedWindup(clone, creature)
          .._poseAim = heading
          ..cooldown = creature.recovery;
      }
      return;
    }
    if (delta.magnitude < .55) return;
    if (target != null &&
        _tryPetDash(
          clone,
          target,
          heading,
          delta.magnitude - creature.reach * .75,
        ))
      return;
    final travel =
        _alliedMovementTime(elapsed) *
        creature.pace *
        terrainSpeedAt(clone.position, enemy: false);
    clone.position = _chooseLane(
      clone.position,
      heading,
      travel,
      creature.radius,
      rightFirst: clone.id.isEven,
    );
  }

  static const _capturedArchonMoves = [
    LiteArchonAttack.impact,
    LiteArchonAttack.fault,
    LiteArchonAttack.crown,
  ];

  double _capturedWindup(LiteClone clone, LiteCapturedMonster creature) {
    if (creature.kind == LiteEnemyKind.arconte) {
      return _capturedArchonMoves[clone._capturedMove %
              _capturedArchonMoves.length]
          .windup;
    }
    if (creature.kind == LiteEnemyKind.aerovyr) {
      return const LiteStormWarning(
        LiteStormPattern.ventaglio,
        Point(0, 0),
        Point(1, 0),
        1,
        0,
      ).duration;
    }
    return creature.ranged ? .44 : .31;
  }

  bool _resolveCapturedSignature(
    LiteClone clone,
    LiteCapturedMonster creature,
    Point<double> target,
    Point<double> direction,
    double damage,
  ) {
    if (creature.kind == LiteEnemyKind.arconte) {
      final move =
          _capturedArchonMoves[clone._capturedMove %
              _capturedArchonMoves.length];
      clone._capturedMove =
          (clone._capturedMove + 1) % _capturedArchonMoves.length;
      final body = creature.visualActor(clone)..attackTarget = target;
      _resolveArchonAttack(
        body,
        move,
        ghostActor: clone.id,
        allyDamage: damage,
      );
      clone.cooldown = max(clone.cooldown, 1.14);
      return true;
    }
    if (creature.kind == LiteEnemyKind.aerovyr) {
      final warning = LiteStormWarning(
        LiteStormPattern.ventaglio,
        clone.position,
        target,
        clone.hp <= clone.maxHp / 2 ? 3 : 1,
        0,
      );
      final body = creature.visualActor(clone);
      for (final angle in warning.spread) {
        projectiles.add(
          _ghostBodyProjectile(
            body,
            _rotate(direction, angle),
            clone.id,
            LiteProjectileKind.veyrthSphere,
            damage * .68,
            speed: 12,
            range: creature.reach + 2,
            magic: true,
          ),
        );
      }
      clone.cooldown = max(clone.cooldown, 1.14);
      return true;
    }
    return false;
  }
}
