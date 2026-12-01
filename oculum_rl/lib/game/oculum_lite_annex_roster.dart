part of 'oculum_lite_run.dart';

enum _AnnexTactic {
  thrust('Affondo', 'cone', 1.96, .49, .93, span: .65),
  rifle('Tiro in linea', 'line', 6.40, .78, 1.21, width: .43, minimum: 2),
  sweep('Fendente largo', 'cone', 2.92, .64, 1.18, span: .46),
  slam('Schianto', 'circle', 3.08, .93, 1.38),
  ring('Anello d’urto', 'ring', 3.65, 1.01, 1.44, width: 1.05, minimum: 1.28),
  split('Doppia fenditura', 'sectors', 3.54, .87, 1.46, span: .51, width: .55),
  guardSweep('Fendente della guardia', 'cone', 2.35, .57, .48, span: .62),
  guardSlam('Schianto del varco', 'circle', 2.85, .92, 1.43);

  const _AnnexTactic(
    this.label,
    this.shape,
    this.radius,
    this.windup,
    this.recovery, {
    this.width = 0,
    this.span = 0,
    this.minimum = 0,
  });
  final String label, shape;
  final double radius, windup, recovery, width, span, minimum;
}

typedef _AnnexRole = (LiteEnemyKind, _AnnexTactic, LiteArenaTemperament);

const _ground = LiteArenaTemperament.aggressive;
const _cover = LiteArenaTemperament.cautious;
const _ambush = LiteArenaTemperament.opportunistic;
const _annexRounds = <List<_AnnexRole>>[
  [(LiteEnemyKind.goblinColtello, _AnnexTactic.thrust, _ground)],
  [
    (LiteEnemyKind.scostubandito, _AnnexTactic.rifle, _cover),
    (LiteEnemyKind.gablyn, _AnnexTactic.thrust, _ambush),
  ],
  [
    (LiteEnemyKind.costrutto, _AnnexTactic.slam, _ground),
    (LiteEnemyKind.guardiaLunare, _AnnexTactic.sweep, _cover),
  ],
  [
    (LiteEnemyKind.moscaCampana, _AnnexTactic.ring, _cover),
    (LiteEnemyKind.ragnoSaldatore, _AnnexTactic.rifle, _ambush),
  ],
  [
    (LiteEnemyKind.rasvyr, _AnnexTactic.sweep, _ground),
    (LiteEnemyKind.orbryx, _AnnexTactic.ring, _cover),
    (LiteEnemyKind.gablyn, _AnnexTactic.thrust, _ambush),
  ],
  [
    (LiteEnemyKind.guardiaSolare, _AnnexTactic.split, _cover),
    (LiteEnemyKind.demoneMinore, _AnnexTactic.slam, _ground),
    (LiteEnemyKind.moscaCampana, _AnnexTactic.ring, _ambush),
  ],
  [
    (LiteEnemyKind.guardiaLunare, _AnnexTactic.sweep, _cover),
    (LiteEnemyKind.gablyn, _AnnexTactic.thrust, _ambush),
    (LiteEnemyKind.rasvyr, _AnnexTactic.slam, _ground),
    (LiteEnemyKind.scostubandito, _AnnexTactic.rifle, _cover),
    (LiteEnemyKind.demoneMinore, _AnnexTactic.split, _ambush),
  ],
];

typedef _AnnexTarget = ({
  String id,
  Point<double> at,
  LiteCoopFighter? guest,
  LiteEnemy? rival,
});

extension on LiteRun {
  bool _annexAllowsPartyHit(
    LiteEnemy enemy, {
    required bool host,
    required int? sourceId,
  }) {
    final state = _annexArena;
    if (state == null ||
        !state.fighters.contains(enemy.id) ||
        state.room != inputArena) {
      return true;
    }
    final arena = annexArena;
    if (arena == null) return true;
    bool admitted(LiteCoopFighter? guest) =>
        expansionArenaHasEntrant(arena.id, fighter: guest) &&
        arena.contains(guest?.position ?? position);
    if (host) return admitted(null);
    if (_coopFighterById(sourceId) case final guest?) return admitted(guest);
    // Effects with no party owner, such as terrain, remain valid inside.
    if (sourceId == null) return true;
    final companion = clones.where((ally) => ally.id == sourceId).firstOrNull;
    if (companion == null || !arena.contains(companion.position)) return false;
    if (companion.ownerId == 0) return admitted(null);
    final owner = _coopFighterById(companion.ownerId);
    return owner != null && admitted(owner);
  }

  void _startAnnexWave(
    LiteExpansionArena arena,
    _LiteAnnexArenaState state,
    int wave,
  ) {
    state.wave = wave;
    state.nextAt = null;
    state.fighters.clear();
    state.focus.clear();
    final far = arena.entry.y < arena.exit.y ? -1.0 : 1.0;
    const placement = [
      (-3.9, 3.15),
      (3.9, 3.15),
      (0.0, 4.65),
      (-3.9, 1.0),
      (3.9, 1.0),
    ];
    for (final (index, role) in _annexRounds[wave - 1].indexed) {
      final (x, y) = placement[index];
      final candidate = arena.entry + Point(x, y * far);
      final opponent = _spawnEnemy(role.$1, candidate, alternateLivery: false);
      opponent
        ..guard = null
        .._maxHp *= 1 + .065 * (wave - 1)
        ..hp = opponent.maxHp
        ..cooldown = .60 + .22 * index;
      state.fighters.add(opponent.id);
    }
    message = wave < _annexRounds.length
        ? '${LiteAnnexArena.label} · Scontro $wave di 6.'
        : '${LiteAnnexArena.label} · Uno contro tutti.';
  }

  _AnnexRole _annexRole(_LiteAnnexArenaState state, LiteEnemy enemy) {
    final index = state.fighters.toList().indexOf(enemy.id);
    final roster = _annexRounds[state.wave - 1];
    return index >= 0 && index < roster.length
        ? roster[index]
        : (enemy.kind, _AnnexTactic.thrust, _ground);
  }

  Iterable<_AnnexTarget> _annexTargets(
    LiteExpansionArena arena,
    _LiteAnnexArenaState state,
    LiteEnemy enemy, {
    required bool guard,
  }) sync* {
    final party = _annexActors(arena, guard: guard).toList();
    for (final actor in party) {
      yield (
        id: _expansionActorKey(actor.fighter),
        at: actor.at,
        guest: actor.fighter,
        rival: null,
      );
    }
    if (guard || state.wave != _annexRounds.length || party.isEmpty) return;
    for (final rival in enemies) {
      if (rival.id != enemy.id &&
          state.fighters.contains(rival.id) &&
          rival.hp > 0 &&
          !_enemyIntangible(rival) &&
          arena.contains(rival.position)) {
        yield (
          id: 'rival:${rival.id}',
          at: rival.position,
          guest: null,
          rival: rival,
        );
      }
    }
  }

  bool _annexVisible(LiteEnemy enemy, _AnnexTarget target) {
    if (bushBlocksSight(enemy.position, target.at) ||
        _lineBlocked(enemy.position, target.at)) {
      return false;
    }
    if (target.rival != null) return true;
    final guest = target.guest;
    final id = guest?.id ?? 0;
    return !stillnessRingInvisible(id) &&
        !_boxHiddenFrom(id, enemy.id) &&
        (guest?._night.bat ?? _night.bat) <= 0 &&
        (id != 0 || !_assassinVeiled);
  }

  _AnnexTarget? _annexFinalTarget(
    LiteExpansionArena arena,
    _LiteAnnexArenaState state,
    LiteEnemy enemy,
    List<_AnnexTarget> candidates,
    _AnnexTactic tactic,
  ) {
    final visible = candidates
        .where((target) => _annexVisible(enemy, target))
        .toList();
    final temperament = _annexRole(state, enemy).$3;
    final focus = liteArenaTarget(
      observerId: 'rival:${enemy.id}',
      position: enemy.position,
      attackReach: tactic.radius,
      temperament: temperament,
      currentTargetId: state.focus[enemy.id],
      observations: visible.map((target) {
        final rival = target.rival;
        final guest = target.guest;
        final lifeRatio = rival != null
            ? rival.hp / rival.maxHp
            : guest != null
            ? guest.hp / guest.maxHp
            : hp / maxHp;
        final posing =
            rival?.attacking ?? (guest?.preparingAttack ?? preparingAttack);
        final attackPose = rival?.strikePose ?? 0;
        final toward = LiteRun._unit(target.at - enemy.position);
        final side = Point(-toward.y, toward.x);
        final aimed = rival?.attackTarget;
        final observedFocus = aimed == null || !posing
            ? null
            : aimed.distanceTo(enemy.position) < .55
            ? 'rival:${enemy.id}'
            : visible
                  .where((other) => other.at.distanceTo(aimed) < .55)
                  .firstOrNull
                  ?.id;
        bool open(Point<double> at) =>
            arena.contains(at) && !_blocked(at, enemy.radius);
        return LiteArenaObservation(
          id: target.id,
          side: rival == null ? 'party' : null,
          position: target.at,
          combatant: true,
          visible: true,
          healthEstimate: lifeRatio.clamp(0, 1),
          observedPressure: posing
              ? .7
              : attackPose > 0
              ? .43
              : .15,
          engagedOpponentId: observedFocus,
          interruptibleWindup: posing,
          visibleRecovery: attackPose > 0,
          guarding: rival == null && (guest?.blocking ?? blocking),
          impaired: rival != null
              ? rival.stunned > 0
              : (guest?.night.stun ?? night.stun) > 0,
          attackLineClear: true,
          dodgeRouteClear:
              open(enemy.position + side * .9) ||
              open(enemy.position - side * .9),
        );
      }),
    );
    if (focus == null) {
      state.focus.remove(enemy.id);
      return null;
    }
    state.focus[enemy.id] = focus;
    return visible.firstWhere((target) => target.id == focus);
  }

  void _hitAnnexRival(LiteEnemy rival, double damage) {
    if (rival.hp <= 0 || _enemyIntangible(rival)) return;
    final life = min(rival.hp, max(1.0, damage - (rival.kind.elite ? 2 : 0)));
    rival
      ..hp -= life
      ..hitFlash = .14;
    _recordImpact(
      rival.hp <= 0 ? LiteImpactTarget.defeat : LiteImpactTarget.enemy,
      rival.id,
      rival.position,
      life: life,
      enemyKind: rival.kind,
    );
  }
}
