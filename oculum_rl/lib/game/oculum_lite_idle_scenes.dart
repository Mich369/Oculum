part of 'oculum_lite_run.dart';

extension LiteIdleScenes on LiteRun {
  double? idleSceneAge(int actorId) {
    final age = _idleFor[actorId] ?? 0;
    return age >= LiteRun.idleSceneDelay ? age - LiteRun.idleSceneDelay : null;
  }

  bool idleAssassinInvisible(int actorId) {
    if (idleSceneAge(actorId) == null) return false;
    final fighter = _coopFighterById(actorId);
    return (fighter?.hero ?? hero) == LiteHero.assassino &&
        (fighter?.weapon ?? weapon) != LiteWeapon.pistolaRicognitore;
  }

  void wakeIdleScene([int actorId = 0]) => _idleFor.remove(actorId);

  void _tickIdleScenes(double seconds, Point<double> move) {
    void record(int actor, bool active) {
      if (active) {
        _idleFor.remove(actor);
      } else {
        final age = (_idleFor[actor] ?? 0) + seconds;
        final character = _coopFighterById(actor)?.hero ?? hero;
        _idleFor[actor] = character == LiteHero.brigantePet
            ? age
            : min(60, age);
      }
    }

    record(
      0,
      hp <= 0 ||
          move.magnitude > .01 ||
          stride.speed > .1 ||
          blocking ||
          _attackHeld ||
          preparingAttack ||
          rescuing ||
          clashDashing ||
          assassinBoxActive ||
          gripRemaining() > 0 ||
          banditRopes() > 0 ||
          _night.active ||
          openProtects(0),
    );
    for (final fighter in coopFighters) {
      record(
        fighter.id,
        !fighter.connected ||
            fighter.hp <= 0 ||
            fighter.movement.magnitude > .01 ||
            fighter.stride.speed > .1 ||
            fighter.blocking ||
            fighter._attackHeld ||
            fighter.firing ||
            fighter.preparingAttack ||
            fighter._rescue != null ||
            fighter.assassinBoxActive ||
            fighter._night.active ||
            gripRemaining(fighter) > 0 ||
            banditRopes(fighter) > 0 ||
            openProtects(fighter.id),
      );
    }
  }
}

extension LiteIceChill on LiteRun {
  bool get inFrozenBiome => secretFloor?.plane == 'ghiaccio';

  bool _immuneToIceIdle(LiteHero character) => switch (character) {
    LiteHero.pyrel ||
    LiteHero.brigantePet ||
    LiteHero.polloMeccanico ||
    LiteHero.dronePostea ||
    LiteHero.ragnoSaldatore => true,
    _ => false,
  };

  double iceChillRemaining([LiteCoopFighter? fighter]) =>
      inFrozenBiome && !_immuneToIceIdle(fighter?.hero ?? hero)
      ? _iceChill[fighter?.id ?? 0] ?? 0
      : 0;

  double iceMovementScale([LiteCoopFighter? fighter]) =>
      iceChillRemaining(fighter) > 1e-9 ? .75 : 1;

  void _tickIceChill(double seconds) {
    if (!inFrozenBiome) {
      _iceChill.clear();
      return;
    }
    void update(int id, LiteHero actor, bool living) {
      if (!living || _immuneToIceIdle(actor)) {
        _iceChill.remove(id);
        return;
      }
      if (idleSceneAge(id) != null) {
        _iceChill[id] = 3;
        return;
      }
      final remaining = (_iceChill[id] ?? 0) - seconds;
      if (remaining <= 1e-9) {
        _iceChill.remove(id);
      } else {
        _iceChill[id] = remaining;
      }
    }

    update(0, hero, !hostDown);
    for (final actor in coopFighters) {
      update(actor.id, actor.hero, actor.connected && actor.hp > 0);
    }
  }
}
