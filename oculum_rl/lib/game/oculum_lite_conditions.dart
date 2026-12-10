part of 'oculum_lite_run.dart';

enum LiteCondition {
  avvelenato(duration: 3, maxGrade: 3, pacePenalty: .10),
  ustione(duration: 3, maxGrade: 3, pulseInterval: 1),
  corrosione(duration: 3, maxGrade: 1, pulseInterval: 1),
  rallentamentoGelido(duration: 3, maxGrade: 3, pacePenalty: .12),
  congelamento(duration: .48, maxGrade: 1);

  const LiteCondition({
    required this.duration,
    required this.maxGrade,
    this.pacePenalty = 0,
    this.pulseInterval = 0,
  });

  final double duration;
  final int maxGrade;
  final double pacePenalty;
  final double pulseInterval;
}

typedef _LiteTimedCondition = ({
  int grade,
  double remaining,
  double untilPulse,
});

const _coldHitConditions = [LiteCondition.rallentamentoGelido];

/// Combat conditions share the same grades, clock and save format for every actor.
class LiteConditionTimers {
  LiteConditionTimers._();

  Map<LiteCondition, _LiteTimedCondition>? _active;

  int grade(LiteCondition kind) => _active?[kind]?.grade ?? 0;
  double remaining(LiteCondition kind) => _active?[kind]?.remaining ?? 0;

  bool get frozen => remaining(LiteCondition.congelamento) > 0;

  double get _coldPace => frozen
      ? 0
      : 1 -
            grade(LiteCondition.rallentamentoGelido) *
                LiteCondition.rallentamentoGelido.pacePenalty;

  double get _pace =>
      (1 -
          grade(LiteCondition.avvelenato) *
              LiteCondition.avvelenato.pacePenalty) *
      _coldPace;

  void _onLandedHit(
    List<LiteCondition> conditions,
    double lifeLost,
    double lifeRemaining, {
    bool resistsFreeze = false,
  }) {
    if (lifeRemaining <= 0) {
      _active = null;
      return;
    }
    if (lifeLost <= 0) return;
    for (final kind in conditions) {
      final previous = _active?[kind];
      final previousGrade = previous?.grade ?? 0;
      final cold = kind == LiteCondition.rallentamentoGelido;
      final cap = cold && resistsFreeze ? kind.maxGrade - 1 : kind.maxGrade;
      final grade = min(cap, previousGrade + 1);
      (_active ??= {})[kind] = (
        grade: grade,
        remaining: kind.duration,
        untilPulse: previous?.untilPulse ?? kind.pulseInterval,
      );
      // Staying at the cap refreshes chill without allowing repeated freezes.
      if (cold && grade == kind.maxGrade && previousGrade < grade) {
        _active![LiteCondition.congelamento] = (
          grade: 1,
          remaining: LiteCondition.congelamento.duration,
          untilPulse: 0,
        );
      }
    }
  }

  /// Age states on the authoritative clock, with at most one pulse per effect
  /// per substep. Refreshing an effect preserves its pulse schedule.
  ({double burn, double corrosion}) _tick(
    double elapsed,
    double life,
    double maxLife,
  ) {
    final active = _active;
    if (active == null) return (burn: 0, corrosion: 0);
    if (life <= 0) {
      _active = null;
      return (burn: 0, corrosion: 0);
    }
    var burn = 0.0;
    var corrosion = 0.0;
    active.updateAll((kind, state) {
      var untilPulse = state.untilPulse;
      if (kind.pulseInterval > 0) {
        untilPulse -= min(elapsed, state.remaining);
        if (untilPulse <= 1e-9) {
          switch (kind) {
            case LiteCondition.ustione:
              burn = _ustioneDamage(state.grade, maxLife);
            case LiteCondition.corrosione:
              corrosion = 2;
            case LiteCondition.avvelenato:
            case LiteCondition.rallentamentoGelido:
            case LiteCondition.congelamento:
              break;
          }
          untilPulse += kind.pulseInterval;
        }
      }
      return (
        grade: state.grade,
        remaining: state.remaining - elapsed,
        untilPulse: untilPulse,
      );
    });
    active.removeWhere((_, state) => state.remaining <= 1e-9);
    if (active.isEmpty) _active = null;
    return (burn: burn, corrosion: corrosion);
  }

  static double _ustioneDamage(int grade, double maxLife) {
    const rates = [.01, .02, .04];
    const ceilings = [3.0, 6.0, 12.0];
    return (maxLife * rates[grade - 1]).clamp(1.0, ceilings[grade - 1]);
  }

  Object? get _frame => switch (_active) {
    final map? => [
      for (final entry in map.entries)
        [
          entry.key.name,
          entry.value.grade,
          entry.value.remaining,
          if (entry.key.pulseInterval > 0) entry.value.untilPulse,
        ],
    ],
    null => null,
  };

  void _restore(Object? data, double life) {
    _active = null;
    if (life <= 0 || data is! List) return;
    for (final item in data.take(LiteCondition.values.length)) {
      if (item is! List || item.length < 3 || item.length > 4) continue;
      if (item[0] is String && item[1] is int && item[2] is num) {
        final kind = LiteCondition.values
            .where((entry) => entry.name == item[0])
            .firstOrNull;
        final grade = item[1] as int;
        final time = item[2] as num;
        if (kind == null || grade <= 0 || !time.isFinite || time <= 0) continue;
        final pulse = item.length == 4 && item[3] is num
            ? item[3] as num
            : null;
        (_active ??= {})[kind] = (
          grade: min(kind.maxGrade, grade),
          remaining: min(kind.duration, time.toDouble()),
          untilPulse: pulse?.isFinite == true && pulse! > 0
              ? min(kind.pulseInterval, pulse.toDouble())
              : kind.pulseInterval,
        );
      }
    }
  }
}

extension _LiteConditionProjectile on LiteProjectile {
  List<LiteCondition> get _conditionsOnHit => switch (kind) {
    LiteProjectileKind.plagueDart => const [LiteCondition.avvelenato],
    LiteProjectileKind.plagueAcidDart => const [
      LiteCondition.avvelenato,
      LiteCondition.corrosione,
    ],
    LiteProjectileKind.frostBolt when _carriesChill => _coldHitConditions,
    LiteProjectileKind.fireball || LiteProjectileKind.solarRay when _ignites =>
      const [LiteCondition.ustione],
    _ => const [],
  };
}

extension _LiteConditionPlay on LiteRun {
  void _applyEnemyHitConditions(
    LiteEnemy enemy,
    List<LiteCondition> hitConditions,
    double lifeLost,
  ) {
    enemy.conditions._onLandedHit(
      hitConditions,
      lifeLost,
      enemy.hp,
      resistsFreeze:
          enemy.kind.boss ||
          enemy.kind.elite ||
          _liteSecretBossData.containsKey(secretEnemyId(enemy)),
    );
  }

  void _tickHostConditions(double elapsed) {
    if (conditions._active == null) return;
    final pulse = conditions._tick(elapsed, hp, maxHp);
    if (pulse.burn > 0) {
      _damagePlayer(pulse.burn, conditionPulse: LiteCondition.ustione);
    }
    if (pulse.corrosion > 0 && hp > 0 && !hostDown) {
      _damagePlayer(pulse.corrosion, conditionPulse: LiteCondition.corrosione);
    }
  }

  void _tickAllyConditions(LiteClone ally, double elapsed) {
    if (ally.conditions._active == null) return;
    final pulse = ally.conditions._tick(elapsed, ally.hp, ally.maxHp);
    if (pulse.burn > 0) {
      _hitAlly(ally, pulse.burn, conditionPulse: LiteCondition.ustione);
    }
    if (pulse.corrosion > 0 && ally.hp > 0) {
      _hitAlly(ally, pulse.corrosion, conditionPulse: LiteCondition.corrosione);
    }
  }

  void _tickEnemyConditions(LiteEnemy enemy, double elapsed) {
    if (enemy.conditions._active == null) return;
    final pulse = enemy.conditions._tick(elapsed, enemy.hp, enemy.maxHp);
    if (pulse.burn > 0) {
      _hitEnemy(
        enemy,
        pulse.burn,
        ownerCanHeal: false,
        vampireStrike: false,
        conditionPulse: LiteCondition.ustione,
      );
    }
    if (pulse.corrosion > 0 && enemy.hp > 0) {
      _hitEnemy(
        enemy,
        pulse.corrosion,
        ownerCanHeal: false,
        vampireStrike: false,
        conditionPulse: LiteCondition.corrosione,
      );
    }
  }
}
