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
        _idleFor[actor] = min(60, (_idleFor[actor] ?? 0) + seconds);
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
