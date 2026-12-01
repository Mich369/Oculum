part of 'oculum_lite_run.dart';

class LiteBriganteDagger {
  LiteBriganteDagger(this.position);

  static const forgeThreshold = 6;
  Point<double> position;
  Point<double> direction = const Point(1, 0);
  double recharge = 0;
  int? target;
  int? opponent;
  double feint = 0;

  List<Object?> get _frame => [
    _savePoint(position), _savePoint(direction), recharge, target, opponent, feint,
  ];

  static LiteBriganteDagger? _read(Object? value) {
    if (value is! List || value.length != 6) return null;
    return LiteBriganteDagger(_point(value[0]))
      ..direction = LiteRun._unit(_point(value[1]))
      ..recharge = _num(value[2]).clamp(0.0, 2.0)
      ..target = value[3] is int ? value[3] as int : null
      ..opponent = value[4] is int ? value[4] as int : null
      ..feint = _num(value[5]).clamp(0.0, .28);
  }
}

extension LiteBriganteDaggerPlay on LiteRun {
  Iterable<LiteBriganteDagger> get briganteDaggers => _briganteDaggers.values;

  bool briganteDaggerUnlocked([LiteCoopFighter? fighter]) {
    if ((fighter?.hero ?? hero) != LiteHero.brigantePet) return false;
    final kit = fighter?.supply ?? supply;
    if (kit.forgeRank(LiteWeapon.spadoneBrigante) < LiteBriganteDagger.forgeThreshold) {
      return false;
    }
    final equipped = fighter?.weapon ?? weapon;
    final pair = weaponFusion(fighter);
    return equipped == LiteWeapon.spadoneBrigante ||
        pair?.primary == equipped && pair?.secondary == LiteWeapon.spadoneBrigante;
  }

  void _tickBriganteDagger(double elapsed, [LiteCoopFighter? fighter]) {
    final id = fighter?.id ?? 0;
    if (!briganteDaggerUnlocked(fighter) ||
        (fighter?.hp ?? hp) <= 0 ||
        fighter?.connected == false ||
        idleSceneAge(id) != null ||
        restHub || stageClear) {
      _briganteDaggers.remove(id);
      return;
    }
    final at = fighter?.position ?? position;
    final aim = fighter?.aim ?? this.aim;
    final dagger = _briganteDaggers.putIfAbsent(id, () => LiteBriganteDagger(at));
    dagger.recharge = max(0, dagger.recharge - elapsed);
    if (dagger.opponent != null) return;
    LiteEnemy? target;
    var nearest = 6.4;
    if (dagger.recharge == 0) {
      for (final enemy in enemies) {
        if (!enemyEngagedForMusic(enemy) ||
            _enemyIntangible(enemy) || _lineBlocked(at, enemy.position)) continue;
        final distance = at.distanceTo(enemy.position);
        if (distance >= nearest) continue;
        target = enemy;
        nearest = distance;
      }
    }
    final to = target?.position ?? at + _rotate(aim, 1.4) * 1.05;
    final delta = to - dagger.position;
    if (delta.magnitude > .03) {
      dagger.direction = LiteRun._unit(delta);
      dagger.position = _move(dagger.position,
        dagger.direction * min(delta.magnitude, 15 * elapsed), .14);
    }
    dagger.target = target?.id;
    if (target != null && dagger.position.distanceTo(target.position) <= target.radius + .22 &&
        !_lineBlocked(dagger.position, target.position)) {
      _briganteDaggerDamage(target, dagger.position, fighter);
      dagger.recharge = .90;
      dagger.target = null;
    }
  }

  void _briganteDaggerDamage(LiteEnemy target, Point<double> origin, LiteCoopFighter? fighter,
    {bool counter = false}) {
    final damage = 7 + 1.7 * (fighter?.level ?? level);
    _hitEnemy(target, damage * (counter ? 1.5 : 1.0),
      ownerCanHeal: fighter == null, sourceCloneId: fighter?.id, impactFrom: origin);
  }

  bool _enemySwingsAtBriganteDagger(LiteEnemy enemy, double elapsed) {
    if (enemy.hp <= 0 || _enemyIntangible(enemy) || enemy.stunned > 0 || !enemyEngagedForMusic(enemy)) {
      return false;
    }
    for (final entry in _briganteDaggers.entries) {
      final dagger = entry.value;
      final owner = _coopFighterById(entry.key);
      if (dagger.opponent == enemy.id) {
        dagger.feint = max(0, dagger.feint - elapsed);
        if (dagger.feint > 0) return true;
        dagger.opponent = null;
        dagger.recharge = max(dagger.recharge, .65);
        enemy.cooldown = max(enemy.cooldown, .5);
        enemy._strikePose = .24;
        _briganteDaggerDamage(enemy, dagger.position, owner, counter: true);
        return true;
      }
      if (dagger.opponent != null || enemy.windup > 0 || enemy.cooldown > .10 ||
          _daggerDeceivedEnemies.contains(enemy.id) ||
          enemy.position.distanceTo(dagger.position) > enemy.radius + 1.15 ||
          _lineBlocked(enemy.position, dagger.position)) continue;
      _daggerDeceivedEnemies.add(enemy.id);
      dagger
        ..direction = LiteRun._unit(enemy.position - dagger.position)
        ..opponent = enemy.id
        ..feint = .28;
      return true;
    }
    return false;
  }

  void _finishMissingDaggerFeints() {
    for (final dagger in _briganteDaggers.values) {
      if (dagger.opponent case final opponent?
          when !enemies.any((enemy) => enemy.id == opponent && enemy.hp > 0)) {
        dagger
          ..opponent = null
          ..feint = 0;
      }
    }
  }
}
