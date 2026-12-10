part of 'oculum_lite_run.dart';

class _LiteCoopImpostor {
  _LiteCoopImpostor(this.target);
  final int target;
  bool unveiled = false;
  double opportunity = 0;
  final warned = <int>{};
  final sensedAt = <int, double>{};

  Map<String, Object> get frame => {
    'target': target,
    if (unveiled) 'unveiled': true,
    if (opportunity > 0) 'opportunity': opportunity,
    if (warned.isNotEmpty) 'warned': warned.toList(),
    if (sensedAt.isNotEmpty)
      'sensed': [
        for (final entry in sensedAt.entries) [entry.key, entry.value],
      ],
  };

  static _LiteCoopImpostor? read(Object? raw) {
    if (raw is! Map || raw['target'] is! int) return null;
    final actor = _LiteCoopImpostor(raw['target'] as int)
      ..unveiled = raw['unveiled'] == true
      ..opportunity = _num(raw['opportunity']).clamp(0, .36)
      ..warned.addAll(_list(raw['warned']).whereType<int>().take(6));
    for (final rawTime in _list(raw['sensed']).take(6)) {
      if (rawTime case [final int id, final num at] when at.isFinite) {
        actor.sensedAt[id] = at.toDouble();
      }
    }
    return actor;
  }
}

typedef _LiteSeparatedPlayer = ({
  int id,
  Point<double> at,
  LiteHero hero,
  Point<double> aim,
});

extension LiteCoopDoppelganger on LiteRun {
  static const _scentReach = 20.0;
  static const _warnReach = _scentReach * .75;
  static const _stabRange = 2.25;

  bool isCoopImpostor(LiteEnemy actor) => actor._coopImpostor != null;

  bool coopImpostorUndercover(LiteEnemy actor) =>
      actor._coopImpostor?.unveiled == false;

  bool coopImpostorFools(LiteEnemy actor, int viewer) =>
      coopImpostorUndercover(actor) &&
      !actor._coopImpostor!.warned.contains(viewer);

  String? coopImpostorHint([LiteCoopFighter? fighter]) {
    if ((fighter?.hero ?? hero) != LiteHero.brigantePet) return null;
    final actor = fighter?.id ?? 0;
    for (final enemy in enemies) {
      final noticed = enemy._coopImpostor?.sensedAt[actor];
      if (noticed != null && time - noticed < 3.2) {
        return 'Sento puzza di menzogne viventi.';
      }
    }
    return null;
  }

  List<_LiteSeparatedPlayer> _awakePartyForImpostor() => [
    if (!hostDown) (id: 0, at: position, hero: hero, aim: aim),
    for (final fighter in coopFighters)
      if (fighter.connected && fighter.hp > 0)
        (
          id: fighter.id,
          at: fighter.position,
          hero: fighter.hero,
          aim: fighter.aim,
        ),
  ];

  int get _impostorFloor => inThirdAct ? lastStage + 1 + thirdRoom : stage;

  void _maybeSpawnCoopImpostor() {
    if (coopFighters.isEmpty ||
        !explorationRoutes ||
        stage < 13 ||
        usesSubArena ||
        inSecretAct ||
        restHub ||
        isFinalFloor ||
        bossRushActive ||
        enemies.any(isCoopImpostor) ||
        _lastImpostorCheck == _impostorFloor) {
      return;
    }
    final party = _awakePartyForImpostor();
    if (party.length < 2) return;
    final floor = _impostorFloor;
    _impostorFloors.removeWhere((prior) => prior < floor - 11);
    if (_impostorFloors.length >= 3) return;
    for (final victim in party) {
      if (inExplorationAtrium(victim.at) ||
          party.any(
            (ally) =>
                ally.id != victim.id && ally.at.distanceTo(victim.at) < 13,
          )) {
        continue;
      }
      final others = party.where((ally) => ally.id != victim.id).toList()
        ..sort(
          (a, b) =>
              b.at.distanceTo(victim.at).compareTo(a.at.distanceTo(victim.at)),
        );
      final original = others.first;
      final point = _impostorSpawnPoint(victim);
      if (point == null) continue;
      _lastImpostorCheck = floor;
      final chance = min(.36, .08 + .012 * (floor - 13));
      final rng = _LiteRandom(seed ^ (floor * 291437) ^ (original.id * 70501));
      if (rng.nextDouble() >= chance) return;
      final source = _coopFighterById(original.id);
      final enemy = _spawnEnemy(
        LiteEnemyKind.ombra,
        point,
        maxHealth: source?.maxHp ?? maxHp,
        mirrorOf: source,
        alternateLivery: false,
        applyEnemyBalance: false,
        applySeedLife: false,
      );
      final copiedLife = source?.maxHp ?? maxHp;
      enemy
        .._maxHp = copiedLife
        ..hp = copiedLife
        .._coopImpostor = _LiteCoopImpostor(victim.id)
        ..profile = LiteEnemyProfile._(
          LiteEnemyRole.equilibrato,
          difficulty,
          floor,
          attributesOf(source),
          false,
        );
      enemy.mirror!.shield = source?.shield ?? shield;
      _impostorFloors.add(floor);
      return;
    }
  }

  Point<double>? _impostorSpawnPoint(_LiteSeparatedPlayer target) {
    final at = target.at;
    final heading = LiteRun._unit(target.aim);
    final sector = floorSectorAt(at);
    for (final turn in [pi, pi * .68, -pi * .68, .45, -.45]) {
      final angle = atan2(heading.y, heading.x) + turn;
      for (final reach in [6.4, 4.8]) {
        final point = at + Point(cos(angle), sin(angle)) * reach;
        if (_blocked(point, LiteEnemyKind.ombra.radius) ||
            inExplorationAtrium(point) ||
            usesSuspendedFloor && floorSectorAt(point) != sector ||
            _lineBlocked(at, point) ||
            enemies.any(
              (enemy) => enemy.hp > 0 && enemy.position.distanceTo(point) < 1.5,
            )) {
          continue;
        }
        return point;
      }
    }
    return null;
  }

  bool _tickCoopImpostor(LiteEnemy enemy, double elapsed) {
    final mask = enemy._coopImpostor;
    if (mask == null || mask.unveiled) return false;
    final party = _awakePartyForImpostor();
    for (final brigante in party) {
      if (brigante.hero != LiteHero.brigantePet ||
          brigante.at.distanceTo(enemy.position) > _scentReach) {
        continue;
      }
      mask.sensedAt.putIfAbsent(brigante.id, () => time);
      for (final listener in party) {
        if (listener.at.distanceTo(brigante.at) <= _warnReach) {
          mask.warned.add(listener.id);
        }
      }
    }
    final victim = party.where((actor) => actor.id == mask.target).firstOrNull;
    if (victim == null) {
      mask.unveiled = true;
      return false;
    }
    final original = party
        .where((actor) => actor.id == enemy.mirror?.playerId)
        .firstOrNull;
    if (original != null && original.at.distanceTo(enemy.position) < 4.5) {
      mask.unveiled = true;
      return false;
    }
    if (inExplorationAtrium(victim.at) || enemy.stunned > 0) {
      enemy.stunned = max(0, enemy.stunned - elapsed);
      mask.opportunity = 0;
      return true;
    }
    final delta = victim.at - enemy.position;
    final distance = delta.magnitude;
    final toward = LiteRun._unit(delta);
    final aim = LiteRun._unit(victim.aim);
    final dot = -(toward.x * aim.x + toward.y * aim.y);
    final line =
        !_lineBlocked(enemy.position, victim.at) &&
        !bushBlocksSight(enemy.position, victim.at);
    enemy.attackTarget = null;
    if (line && distance <= _stabRange && dot < -.30) {
      mask.opportunity += elapsed;
      if (mask.opportunity >= .34) {
        mask.unveiled = true;
        enemy
          ..windup = 0
          .._strikePose = .26
          ..cooldown = .8;
        final damage =
            (enemy.mirror?.damage ?? enemy.kind.damage.toDouble()) * 6;
        if (victim.id == 0) {
          _damagePlayer(damage, hostileSourceId: enemy.id);
        } else if (_coopFighterById(victim.id) case final fighter?) {
          _hitAlly(fighter, damage, hostileSourceId: enemy.id);
        }
      }
      return true;
    }
    mask.opportunity = 0;
    if (distance > 1.65) {
      final next = _chooseLane(
        enemy.position,
        toward,
        min(distance - 1.55, elapsed * (line ? 3.55 : 4.25)),
        enemy.radius,
        rightFirst: enemy.id.isEven,
      );
      if (!inExplorationAtrium(next)) enemy.position = next;
    }
    return true;
  }
}
