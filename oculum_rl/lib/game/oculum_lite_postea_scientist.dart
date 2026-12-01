part of 'oculum_lite_run.dart';

enum LitePosteaScientistAttack {
  pugno('Pugno', .63, 2.85, 32),
  schianto('Salto e schianto', 1.18, 8.6, 39),
  macerie('Urlo e macerie', .9, 11.5, 37);

  const LitePosteaScientistAttack(
    this.label,
    this.windup,
    this.reach,
    this.damage,
  );
  final String label;
  final double windup, reach, damage;
}

class LitePosteaScientistCue {
  const LitePosteaScientistCue(this.attack, this.origin, this.mark);

  final LitePosteaScientistAttack attack;
  final Point<double> origin, mark;

  List<Object> get _frame => [
    attack.name,
    _savePoint(origin),
    _savePoint(mark),
  ];

  static LitePosteaScientistCue? _read(Object? raw) {
    if (raw is! List || raw.length != 3) return null;
    final attack = LitePosteaScientistAttack.values
        .where((pattern) => pattern.name == raw.first)
        .firstOrNull;
    if (attack == null) return null;
    Point<double>? readPoint(Object? value) => switch (value) {
      [final num x, final num y] when x.isFinite && y.isFinite => Point(
        x.toDouble(),
        y.toDouble(),
      ),
      _ => null,
    };
    final origin = readPoint(raw[1]);
    final mark = readPoint(raw[2]);
    if (origin == null || mark == null) return null;
    return LitePosteaScientistCue(attack, origin, mark);
  }
}

extension LitePosteaScientistEnemy on LiteEnemy {
  LitePosteaScientistCue? get scientistCue => attacking ? _scientistCue : null;

  double get scientistLeapHeight {
    final cue = scientistCue;
    if (cue?.attack != LitePosteaScientistAttack.schianto) return 0;
    final flight = LitePosteaScientist._leapProgress(windup);
    return 4 * flight * (1 - flight) * 1.65;
  }

  void _readScientistCue(Object? frame) {
    if (kind != LiteEnemyKind.scienziatoPazzo || !attacking) return;
    final cue = LitePosteaScientistCue._read(frame);
    if (cue == null) return;
    _scientistCue = cue;
    windup = windup.clamp(0, cue.attack.windup);
  }
}

extension LitePosteaScientist on LiteRun {
  static const defeatKey = 'scienziato-pazzo-sconfitto';
  static const punchPush = 1.0;
  static const slamRadius = 2.1;
  static const rubbleRadius = 1.12;
  static const _jumpSeconds = .49;
  static final _laboratory = LitePosteaOrganization._facility.firstWhere(
    (platform) => platform.contains(LitePosteaOrganization._boss),
  );

  static double _leapProgress(double pending) =>
      (1 - pending / _jumpSeconds).clamp(0, 1);

  bool _inPosteaLaboratory(Point<double> at) =>
      posteaOrganizationDiscovered && _laboratory.contains(at);

  bool get posteaScientistDefeated => achievements.contains(defeatKey);

  void _spawnPosteaScientist() {
    final site = posteaOrganizationBossSite;
    if (site == null ||
        posteaScientistDefeated ||
        bossRushActive ||
        enemies.any((enemy) => enemy.kind == LiteEnemyKind.scienziatoPazzo)) {
      return;
    }
    final entered =
        !hostDown && _inPosteaLaboratory(position) ||
        coopFighters.any(
          (fighter) =>
              fighter.connected &&
              fighter.hp > 0 &&
              _inPosteaLaboratory(fighter.position),
        );
    const kind = LiteEnemyKind.scienziatoPazzo;
    if (!entered || _blocked(site, kind.radius)) return;
    _spawnEnemy(kind, site, alternateLivery: false).cooldown = 1;
    message = 'Scienziato Pazzo · Le macerie cedono dopo l’urlo.';
  }

  Point<double> _scientistSweep(
    Point<double> from,
    Point<double> direction,
    double length,
    double radius,
  ) {
    final steps = max(1, (length / .10).ceil());
    var stoppedAt = from;
    for (var index = 1; index <= steps; index++) {
      final candidate = from + direction * (length * index / steps);
      if (_blocked(candidate, radius) || inExplorationAtrium(candidate)) break;
      stoppedAt = candidate;
    }
    return stoppedAt;
  }

  bool _scientistRubbleHasExit(Point<double> center) {
    const walkingEscape = 1.7;
    const minimumClearance = rubbleRadius + LiteRun._playerRadius;
    for (var index = 0; index < 8; index++) {
      final angle = pi * index / 4;
      final exit = _scientistSweep(
        center,
        Point(cos(angle), sin(angle)),
        walkingEscape,
        LiteRun._playerRadius,
      );
      if (exit.distanceTo(center) > minimumClearance + .07) return true;
    }
    return false;
  }

  void _tickPosteaScientist(LiteEnemy boss, double elapsed, double reaction) {
    final cue = boss.scientistCue;
    final rubbleReleased = cue?.attack == LitePosteaScientistAttack.macerie;
    if (boss.stunned > 0) {
      boss.stunned = max(0, boss.stunned - elapsed);
      if (!rubbleReleased) {
        boss.windup = 0;
        boss._scientistCue = null;
        return;
      }
    }
    if (!rubbleReleased && _shadowRays.containsKey((true, boss.id))) return;
    if (cue != null) {
      boss.windup = max(0, boss.windup - (rubbleReleased ? reaction : elapsed));
      if (boss.windup <= 1e-9) boss.windup = 0;
      if (cue.attack == LitePosteaScientistAttack.schianto) {
        final progress = _leapProgress(boss.windup);
        boss.position = cue.origin + (cue.mark - cue.origin) * progress;
      }
      if (boss.windup > 0) return;
      boss._scientistCue = null;
      _resolvePosteaScientist(boss, cue);
      boss.cooldown = rubbleReleased ? 1.25 : .92;
      return;
    }
    boss.cooldown = max(0, boss.cooldown - elapsed);
    final target = _enemyAimFrom(boss.position);
    if (target == boss.position ||
        _inPosteaLaboratory(boss.position) && !_inPosteaLaboratory(target)) {
      return;
    }
    final reach = boss.position.distanceTo(target);
    final attack = LitePosteaScientistAttack
        .values[boss.combatCycle % LitePosteaScientistAttack.values.length];
    final occluded = _lineBlocked(boss.position, target);
    final direction = LiteRun._unit(target - boss.position);
    if (boss.strikePose <= 0) boss._faceBossAlong(direction);
    if (boss.cooldown == 0 && reach <= attack.reach && !occluded) {
      boss.combatCycle++;
      if (attack == LitePosteaScientistAttack.macerie &&
          !_scientistRubbleHasExit(target)) {
        boss.cooldown = .30;
        return;
      }
      final mark = attack == LitePosteaScientistAttack.schianto
          ? _scientistSweep(
              boss.position,
              direction,
              min(reach, 7.0),
              boss.radius,
            )
          : target;
      boss
        .._faceBossAlong(mark - boss.position)
        ..attackTarget = mark
        .._scientistCue = LitePosteaScientistCue(attack, boss.position, mark)
        ..windup = attack.windup;
      if (attack == LitePosteaScientistAttack.macerie) {
        message = 'Scienziato Pazzo · “ARRKH… RRAAAH!”';
      }
    } else if (reach > attack.reach * .80 || occluded) {
      boss.position = _chooseLane(
        boss.position,
        direction,
        elapsed * boss.kind.speed,
        boss.radius,
        rightFirst: boss.id.isEven,
      );
    }
  }

  void _resolvePosteaScientist(LiteEnemy boss, LitePosteaScientistCue cue) {
    final damage =
        cue.attack.damage *
        difficulty.enemyStrength *
        _challengeDamageScale(boss.kind, source: boss);
    boss._strikePose = .24;
    final punch = cue.attack == LitePosteaScientistAttack.pugno;
    final blast = cue.attack == LitePosteaScientistAttack.schianto
        ? slamRadius
        : rubbleRadius;
    if (!punch) {
      if (_combatImpacts.length >= 32) _combatImpacts.removeAt(0);
      _combatImpacts.add(
        LiteCombatImpact(
          LiteImpactTarget.scientistShock,
          boss.id,
          cue.mark,
          time,
          end: cue.mark + Point(blast, 0),
        ),
      );
    }
    final direction = LiteRun._unit(cue.mark - cue.origin);
    bool hits(Point<double> at, double personalRadius) {
      final origin = punch ? cue.origin : cue.mark;
      if (_lineBlocked(origin, at)) return false;
      return punch
          ? LiteRun._inArc(
              origin,
              direction,
              at,
              cue.attack.reach + personalRadius,
              minDot: .72,
            )
          : at.distanceTo(origin) <= blast + personalRadius;
    }

    if (!hostDown && hits(position, LiteRun._playerRadius)) {
      final at = position;
      final lifeBefore = hp;
      final shieldBefore = shield;
      _damagePlayer(damage);
      if (punch &&
          !hostDown &&
          position == at &&
          (hp < lifeBefore || shield < shieldBefore)) {
        position = _scientistSweep(
          at,
          LiteRun._unit(at - cue.origin),
          punchPush,
          LiteRun._playerRadius,
        );
      }
    }
    for (final ally in _damageableAllies) {
      final at = ally.position;
      if (ally.hp <= 0 || !hits(at, .42)) continue;
      final before = ally.hp;
      final shield = ally is LiteCoopFighter ? ally.shield : 0.0;
      _hitAlly(ally, damage);
      if (punch &&
          ally.hp > 0 &&
          ally.position == at &&
          (ally.hp < before ||
              ally is LiteCoopFighter && ally.shield < shield)) {
        ally.position = _scientistSweep(
          at,
          LiteRun._unit(at - cue.origin),
          punchPush,
          .42,
        );
      }
    }
  }
}
