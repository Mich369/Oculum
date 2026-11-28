part of 'oculum_lite_run.dart';

extension _LiteSolrelCombat on LiteRun {
  void _solrelHeroAttack(
    Point<double> from,
    Point<double> direction,
    LiteCoopFighter? fighter, {
    bool opening = false,
    bool ordinary = false,
  }) {
    final sourceLevel = fighter?.level ?? level;
    final power = ordinary
        ? 8 + sourceLevel * 1.25 + _attributeDamage(fighter)
        : (10 + LiteRun.openGradeFor(sourceLevel) * 2.4) *
              (opening ? LiteRun.openPower : 1);
    _encounterNoise(from, 8);
    _solrelVolley(
      from,
      direction,
      power,
      shooter: fighter?.id,
      fan: ordinary
          ? 0
          : opening
          ? 2
          : 1,
      reach: (ordinary ? 7.4 : 9.7) * attributeAttackReach(fighter),
    );
  }

  /// Three speeds keep the petals of the fan separate even on a close target.
  void _solrelVolley(
    Point<double> source,
    Point<double> direction,
    double power, {
    int? hostile,
    int? shooter,
    int fan = 0,
    double reach = 9.8,
  }) {
    final headings = switch (fan) {
      0 => const [0.0],
      1 => const [-.32, .0, .32],
      _ => const [-.68, -.34, .0, .34, .68],
    };
    final layers = fan == 2 ? 3 : 1;
    for (var layer = 0; layer < layers; layer++) {
      for (final angle in headings) {
        final flight = _rotate(
          direction,
          angle + (layer - 1) * (fan == 2 ? .028 : 0),
        );
        projectiles.add(
          LiteProjectile(
            position: source,
            direction: flight,
            speed: 13 + layer * 5.5,
            remaining: reach,
            damage:
                power *
                (fan == 2
                    ? .43
                    : fan == 1
                    ? .74
                    : 1),
            fromEnemy: hostile != null,
            ownerCanHeal: hostile == null && shooter == null,
            sourceCloneId: hostile ?? shooter,
            magic: true,
            kind: LiteProjectileKind.solrelDisc,
          ),
        );
      }
    }
  }

  List<List<Object>> _saveSolrelMarks() => [
    for (final MapEntry(key: (hostile, shooter, target), value: (count, ends))
        in _solrelMarks.entries)
      if (ends > time) [hostile, shooter, target, count, ends - time],
  ];

  void _restoreSolrelMarks(Object? data) {
    if (data is! List) return;
    for (final mark in data.take(256)) {
      if (mark
          case [
            final bool hostile,
            final int shooter,
            final int target,
            final int count,
            final num remaining,
          ]
          when count >= 1 &&
              count <= 2 &&
              remaining.isFinite &&
              remaining > 0) {
        _solrelMarks[(hostile, shooter, target)] = (
          count,
          time + remaining.toDouble().clamp(0.0, 6.5),
        );
      }
    }
  }

  bool _solrelThirdHit(LiteProjectile disc, int target) {
    _solrelMarks.removeWhere((_, mark) => mark.$2 <= time);
    final key = (disc.fromEnemy, disc.sourceCloneId ?? 0, target);
    final hits = (_solrelMarks[key]?.$1 ?? 0) + 1;
    if (hits == 3) {
      _solrelMarks.remove(key);
      return true;
    }
    _solrelMarks[key] = (hits, time + 6.5);
    return false;
  }

  void _solrelPetrifyEnemy(LiteProjectile disc, LiteEnemy target) {
    if (!_solrelThirdHit(disc, target.id)) return;
    final duration = target.kind.boss
        ? .24
        : target.kind.elite
        ? .54
        : .9;
    target.stunned = max(target.stunned, duration);
    target.windup = 0;
    _bestiaryCue(
      LiteBestiaryCue.gold,
      target.position,
      const Point(1, 0),
      duration,
      target.id,
    );
  }

  void _solrelPetrifyAlly(LiteProjectile disc, LiteClone? target) {
    if (!_solrelThirdHit(disc, target?.id ?? 0)) return;
    const duration = .88;
    if (target is LiteCoopFighter) {
      target._night.stun = max(target._night.stun, duration);
      target._windup = 0;
      target._block.held = false;
    } else if (target == null) {
      _night.stun = max(_night.stun, duration);
      _windup = 0;
      _block.held = false;
    } else {
      target.cooldown = max(target.cooldown, duration);
      target._preparingPose = 0;
    }
    _bestiaryCue(
      LiteBestiaryCue.gold,
      target?.position ?? position,
      const Point(1, 0),
      duration,
      target?.id ?? 0,
    );
  }
}
