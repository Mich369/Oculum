part of 'oculum_lite_run.dart';

enum _LiteHitElement { physical, magic, plagueAcid }

enum LiteMegaPolloAttack {
  raffica('Raffica a ventaglio', .72, 12.0, 19.0),
  carica('Carica a pistoni', .94, 7.8, 29.0),
  schianto('Schianto del motore', 1.05, 5.2, 33.0),
  segugio('Raffica Segugio', .86, 12.0, 8.0),
  uova('Uova esplosive', 1.0, 9.0, 20.0);

  const LiteMegaPolloAttack(this.label, this.windup, this.reach, this.damage);
  final String label;
  final double windup, reach, damage;
}

class LiteMegaPolloCue {
  LiteMegaPolloCue(
    this.attack, {
    required this.fractured,
    this.eggMarks = const [],
  });

  static const segugioWaves = 3;
  static const segugioShots = 6;
  final LiteMegaPolloAttack attack;
  final bool fractured;
  final List<Point<double>> eggMarks;
  int _wavesReleased = 0;

  int get segugioWave => _wavesReleased + 1;
  String get label => attack == LiteMegaPolloAttack.segugio
      ? '${attack.label} · ${segugioWave}/${segugioWaves}'
      : attack.label;
  double get _segugioInterval => fractured ? .47 : .60;
  double get windup => attack.windup * (fractured ? .78 : 1);
  double get _actionDuration => attack == LiteMegaPolloAttack.segugio
      ? windup + (segugioWaves - 1) * _segugioInterval
      : windup;
  double get currentWindup => _wavesReleased > 0 ? _segugioInterval : windup;
  double get width => fractured ? .88 : .70;
  double get blastRadius => fractured ? 2.0 : 1.68;
  double get chargeLength => fractured ? 7.4 : 6.0;
  int get shotCount => attack == LiteMegaPolloAttack.segugio
      ? segugioShots
      : fractured
      ? 13
      : 9;

  List<Object> get _frame => [
    attack.name,
    fractured,
    if (attack == LiteMegaPolloAttack.segugio) _wavesReleased,
    if (attack == LiteMegaPolloAttack.uova) eggMarks.map(_savePoint).toList(),
  ];

  static LiteMegaPolloCue? _read(Object? raw) {
    if (raw is! List || raw.length < 2 || raw[1] is! bool) return null;
    final attack = LiteMegaPolloAttack.values
        .where((attack) => attack.name == raw[0])
        .firstOrNull;
    if (attack == null) return null;
    final extra = raw.elementAtOrNull(2);
    return LiteMegaPolloCue(
        attack,
        fractured: raw[1] as bool,
        eggMarks: attack == LiteMegaPolloAttack.uova && extra is List
            ? [
                for (final mark in extra.take(5))
                  if (mark case [final num x, final num y]
                      when x.isFinite && y.isFinite)
                    Point(x.toDouble(), y.toDouble()),
              ]
            : const [],
      )
      .._wavesReleased = attack == LiteMegaPolloAttack.segugio && extra is int
          ? extra.clamp(0, segugioWaves - 1)
          : 0;
  }
}

class _LiteMegaPolloBreach {
  const _LiteMegaPolloBreach(this.origin, this.at);

  final Point<double> origin;
  final double at;

  List<double> get frame => [origin.x, origin.y, at];

  static _LiteMegaPolloBreach? read(Object? raw) {
    if (raw case [final num x, final num y, final num time]
        when x.isFinite && y.isFinite && time.isFinite && time >= 0) {
      return _LiteMegaPolloBreach(
        Point(x.toDouble(), y.toDouble()),
        time.toDouble(),
      );
    }
    return null;
  }
}

typedef LiteMegaPolloFragment = ({
  Point<double> ground,
  double height,
  double rotation,
});

extension LiteMegaPolloEnemy on LiteEnemy {
  int get megaPolloPhase => _megaPolloBreach == null ? 1 : 2;
  LiteMegaPolloCue? get megaPolloCue => attacking ? _megaPolloCue : null;

  void _readMegaPollo(Object? cue, Object? breach) {
    if (kind != LiteEnemyKind.megaPolloBionico) return;
    _megaPolloCue = attacking ? LiteMegaPolloCue._read(cue) : null;
    _megaPolloBreach = _LiteMegaPolloBreach.read(breach);
  }
}

extension LiteMegaPolloCombat on LiteRun {
  static const defeatKey = 'mega-pollo-bionico-sconfitto';
  static const magicResistance = .50;
  static const plagueDartVulnerability = 2.0;
  static const shellFragmentCount = 9;
  static const eggRadius = 1.05;

  double _megaPolloDamageScale(
    LiteEnemy boss,
    _LiteHitElement element,
    LiteCondition? pulse,
  ) {
    if (boss.megaPolloPhase == 2 || pulse == LiteCondition.corrosione) return 1;
    if (pulse == LiteCondition.ustione) return magicResistance;
    return switch (element) {
      _LiteHitElement.physical => 1,
      _LiteHitElement.magic => magicResistance,
      _LiteHitElement.plagueAcid => plagueDartVulnerability,
    };
  }

  void _checkMegaPolloBreach(LiteEnemy boss) {
    if (boss._megaPolloBreach != null || boss.hp > boss.maxHp / 2) return;
    boss._megaPolloBreach = _LiteMegaPolloBreach(boss.position, time);
    boss.cooldown = min(.40, boss.cooldown);
  }

  Iterable<LiteMegaPolloFragment> megaPolloFragments(LiteEnemy boss) sync* {
    final breach = boss._megaPolloBreach;
    if (breach == null) return;
    for (var index = 0; index < shellFragmentCount; index++) {
      final angle = index * 2 * pi / shellFragmentCount + .21;
      final direction = Point(cos(angle), sin(angle));
      final age = (time - breach.at - index % 3 * .055).clamp(0.0, 1.0);
      final progress = (age / (.56 + (index % 4) * .075)).clamp(0.0, 1.0);
      final spread = (.8 + index % 4 * .30) * progress;
      yield (
        ground: breach.origin + direction * spread,
        height: (1 - progress) * (.96 + progress * 2.3),
        rotation: angle + progress * (2.4 + index % 3),
      );
    }
  }

  bool _megaDenSupports(Point<double> at, double radius) {
    final chamber = LiteHiddenTreasureRoute.officina.chamber;
    return chamber._contains(at.x - radius, at.y - radius) &&
        chamber._contains(at.x + radius, at.y + radius);
  }

  (Point<double>, Point<double>) megaPolloChargeLane(
    LiteEnemy boss,
    LiteMegaPolloCue cue,
  ) {
    final start = boss.position;
    final target = boss.attackTarget ?? start;
    final direction = LiteRun._unit(target - start);
    final limit = min(cue.chargeLength, start.distanceTo(target) + .75);
    final inDen = isMegaPolloInDen(boss);
    var end = start;
    for (var travel = .16; travel <= limit + 1e-8; travel += .16) {
      final next = start + direction * travel;
      if (_blocked(next, boss.radius) ||
          inExplorationAtrium(next) ||
          inDen && !_megaDenSupports(next, boss.radius)) {
        break;
      }
      end = next;
    }
    return (start, end);
  }

  Iterable<Point<double>> megaPolloSpread(
    LiteEnemy boss,
    LiteMegaPolloCue cue,
  ) sync* {
    final target = boss.attackTarget ?? boss.position + const Point(1, 0);
    final offset = target - boss.position;
    final aim = atan2(offset.y, offset.x);
    final segugio = cue.attack == LiteMegaPolloAttack.segugio;
    final spacing = segugio ? (cue.fractured ? .17 : .14) : .22;
    final bias = segugio ? (cue._wavesReleased - 1) * .045 : 0.0;
    for (var shot = 0; shot < cue.shotCount; shot++) {
      final angle = aim + (shot - (cue.shotCount - 1) / 2) * spacing + bias;
      yield Point(cos(angle), sin(angle));
    }
  }

  List<Point<double>> _megaPolloEggMarks(
    LiteEnemy boss,
    Point<double> target, {
    required bool fractured,
  }) {
    final forward = LiteRun._unit(target - boss.position);
    final side = Point(-forward.y, forward.x);
    final inDen = isMegaPolloInDen(boss);
    return [
      for (final mark in [
        target,
        target + side * 2.35,
        target - side * 2.35,
        if (fractured) target + forward * 2.35,
        if (fractured) target - forward * 2.35,
      ])
        if ((!inDen || _megaDenSupports(mark, .14)) &&
            !inExplorationAtrium(mark) &&
            !_blocked(mark, .14) &&
            !_lineBlocked(boss.position, mark))
          mark,
    ];
  }

  bool _megaPolloSameArea(Point<double> origin, Point<double> at) {
    if (inExplorationAtrium(at)) return false;
    final chamber = LiteHiddenTreasureRoute.officina.chamber;
    return hiddenTreasureRoute != LiteHiddenTreasureRoute.officina ||
        chamber.contains(origin) == chamber.contains(at);
  }

  bool _megaPolloCanTarget(LiteProjectile shot, LiteClone? ally) {
    final at = ally?.position ?? position;
    if (!_megaPolloSameArea(shot.origin, at) ||
        stillnessRingInvisible(ally?.id ?? 0) ||
        bushBlocksSight(shot.position, at)) {
      return false;
    }
    if (ally == null) {
      return !_assassinVeiled && _night.bat <= 0 && !assassinBoxActive;
    }
    return !ally.corrupted &&
        !ally.burrowing &&
        !ally.forgedProtected &&
        !companionConcealed(ally) &&
        (ally is! LiteCoopFighter ||
            ally.night.bat <= 0 && !ally.assassinBoxActive);
  }

  void _explodeMegaPolloEgg(LiteProjectile shot) {
    bool hits(Point<double> at, double margin) =>
        _megaPolloSameArea(shot.origin, at) &&
        at.distanceTo(shot.position) <= eggRadius + margin &&
        !_lineBlocked(shot.position, at);

    if (!hostDown && hits(position, LiteRun._playerRadius)) {
      _damagePlayer(shot.damage, hostileSourceId: shot.hostileSourceId);
    }
    for (final ally in _damageableAllies) {
      if (ally.hp > 0 && !ally.corrupted && hits(ally.position, .42)) {
        _hitAlly(ally, shot.damage, hostileSourceId: shot.hostileSourceId);
      }
    }
  }

  void _tickMegaPollo(LiteEnemy boss, double elapsed) {
    _checkMegaPolloBreach(boss);
    final fractured = boss.megaPolloPhase == 2;
    if (boss.megaPolloCue case final cue?) {
      final remaining = boss.windup - elapsed;
      if (remaining > 1e-9) {
        boss.windup = remaining;
        return;
      }
      boss.windup = 0;
      _resolveMegaPolloAttack(boss, cue);
      if (cue.attack == LiteMegaPolloAttack.segugio &&
          ++cue._wavesReleased < LiteMegaPolloCue.segugioWaves) {
        boss.windup = cue._segugioInterval + remaining;
        return;
      }
      boss._megaPolloCue = null;
      boss.cooldown = difficulty._attackRecovery(
        fractured ? .60 : 1.16,
        cue._actionDuration,
      );
      return;
    }
    boss._megaPolloCue = null;
    boss.cooldown = max(0, boss.cooldown - elapsed);
    final inDen = isMegaPolloInDen(boss);
    final target = _enemyAimFrom(
      boss.position,
      targetArea: inDen ? LiteHiddenTreasureRoute.officina.chamber : null,
    );
    if (target == boss.position) return;
    final direction = LiteRun._unit(target - boss.position);
    if (boss.strikePose <= 0) boss._faceBossAlong(direction);
    const armoredOrder = [
      LiteMegaPolloAttack.raffica,
      LiteMegaPolloAttack.carica,
      LiteMegaPolloAttack.schianto,
      LiteMegaPolloAttack.segugio,
      LiteMegaPolloAttack.uova,
    ];
    const fracturedOrder = [
      LiteMegaPolloAttack.carica,
      LiteMegaPolloAttack.raffica,
      LiteMegaPolloAttack.segugio,
      LiteMegaPolloAttack.schianto,
      LiteMegaPolloAttack.uova,
      LiteMegaPolloAttack.raffica,
    ];
    final order = fractured ? fracturedOrder : armoredOrder;
    final attack = order[boss.combatCycle % order.length];
    final distance = boss.position.distanceTo(target);
    final occluded = _lineBlocked(boss.position, target);
    if (boss.cooldown == 0 && distance <= attack.reach && !occluded) {
      final eggMarks = attack == LiteMegaPolloAttack.uova
          ? _megaPolloEggMarks(boss, target, fractured: fractured)
          : const <Point<double>>[];
      final selected = attack == LiteMegaPolloAttack.uova && eggMarks.isEmpty
          ? LiteMegaPolloAttack.raffica
          : attack;
      final cue = LiteMegaPolloCue(
        selected,
        fractured: fractured,
        eggMarks: eggMarks,
      );
      boss.combatCycle++;
      boss
        .._faceBossAlong(direction)
        ..attackTarget = target
        .._megaPolloCue = cue
        ..windup = cue.windup;
      return;
    }
    if (distance > min(4.0, attack.reach) || occluded) {
      final next = _chooseLane(
        boss.position,
        direction,
        elapsed * boss.kind.speed * (fractured ? 1.30 : 1),
        boss.radius,
        rightFirst: boss.id.isEven,
      );
      if (!inDen || _megaDenSupports(next, boss.radius)) boss.position = next;
    }
  }

  void _resolveMegaPolloAttack(LiteEnemy boss, LiteMegaPolloCue cue) {
    final origin = boss.position;
    final target = boss.attackTarget;
    if (target == null) return;
    boss._strikePose = .24;
    final damage =
        cue.attack.damage *
        difficulty.enemyStrength *
        difficulty._enemyAttackPower *
        _challengeDamageScale(boss.kind, source: boss) *
        (cue.fractured ? 1.18 : 1);
    if (cue.attack == LiteMegaPolloAttack.raffica ||
        cue.attack == LiteMegaPolloAttack.segugio) {
      final segugio = cue.attack == LiteMegaPolloAttack.segugio;
      for (final direction in megaPolloSpread(boss, cue)) {
        projectiles.add(
          LiteProjectile(
              position: origin,
              direction: direction,
              speed: segugio
                  ? (cue.fractured ? 15 : 12)
                  : (cue.fractured ? 21 : 17),
              remaining: 17,
              damage: damage,
              fromEnemy: true,
              hostileSourceId: boss.id,
              kind: segugio
                  ? LiteProjectileKind.megaPolloSegugio
                  : LiteProjectileKind.megaPolloRaffica,
            )
            .._staffSeek = segugio
                ? _LiteStaffSeek(cue.fractured ? 10 : 9)
                : null,
        );
      }
      return;
    }
    if (cue.attack == LiteMegaPolloAttack.uova) {
      for (final mark in cue.eggMarks) {
        projectiles.add(
          LiteProjectile(
            position: origin,
            direction: LiteRun._unit(mark - origin),
            speed: cue.fractured ? 16 : 13,
            remaining: max(.001, origin.distanceTo(mark)),
            damage: damage,
            fromEnemy: true,
            hostileSourceId: boss.id,
            kind: LiteProjectileKind.posteaEgg,
          ),
        );
      }
      return;
    }
    final charge = cue.attack == LiteMegaPolloAttack.carica;
    final (_, end) = charge ? megaPolloChargeLane(boss, cue) : (origin, target);
    if (charge && end == origin) return;
    if (charge) {
      boss.position = end;
    } else {
      _recordImpact(LiteImpactTarget.verdict, boss.id, target);
    }
    bool hits(Point<double> at, double radius) {
      if (_lineBlocked(origin, at)) return false;
      if (!charge) return at.distanceTo(target) <= cue.blastRadius + radius;
      final axis = LiteRun._unit(end - origin);
      final offset = at - origin;
      final along = offset.x * axis.x + offset.y * axis.y;
      final across = (offset.x * axis.y - offset.y * axis.x).abs();
      return along >= 0 &&
          along <= origin.distanceTo(end) + radius &&
          across <= cue.width + radius;
    }

    if (!hostDown && hits(position, LiteRun._playerRadius))
      _damagePlayer(damage, hostileSourceId: boss.id);
    for (final ally in _damageableAllies) {
      if (ally.hp > 0 && hits(ally.position, .42)) {
        _hitAlly(ally, damage, hostileSourceId: boss.id);
      }
    }
  }
}
