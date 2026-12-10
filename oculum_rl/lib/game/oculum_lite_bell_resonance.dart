part of 'oculum_lite_run.dart';

enum LiteHeroTier {
  s([4, 7, 10]),
  a([6, 11, 15]),
  b([8, 14, 20]),
  c([10, 17, 25]);

  const LiteHeroTier(this.bellChances);

  final List<int> bellChances;

  int bellChance(int rank) =>
      rank <= 0 ? 0 : bellChances[rank.clamp(1, bellChances.length) - 1];
}

extension LiteHeroBalance on LiteHero {
  LiteHeroTier get balanceTier => switch (this) {
    LiteHero.brigantePet ||
    LiteHero.vampiro ||
    LiteHero.pyrel ||
    LiteHero.curatorePeste ||
    LiteHero.cavaliereLunare ||
    LiteHero.diavolo ||
    LiteHero.lusierTre => LiteHeroTier.s,
    LiteHero.fabbro ||
    LiteHero.reGoblin ||
    LiteHero.granScostumato ||
    LiteHero.assassino ||
    LiteHero.ashley ||
    LiteHero.duplicatore ||
    LiteHero.evasore ||
    LiteHero.luce ||
    LiteHero.ombra ||
    LiteHero.polloMeccanico ||
    LiteHero.pysciwarden ||
    LiteHero.aerovyr ||
    LiteHero.veyrth ||
    LiteHero.demoneMaggiore ||
    LiteHero.solrel ||
    LiteHero.hires => LiteHeroTier.a,
    LiteHero.scostubandito ||
    LiteHero.scostubanditoVeteranoErrato ||
    LiteHero.eliteSolare ||
    LiteHero.guardianoSolare ||
    LiteHero.aberrazioneSolare ||
    LiteHero.lithra ||
    LiteHero.sentinella ||
    LiteHero.vedettaEiva ||
    LiteHero.vesanybel ||
    LiteHero.pustryth ||
    LiteHero.funerys ||
    LiteHero.gablyn ||
    LiteHero.ragnoSaldatore ||
    LiteHero.rasvyr ||
    LiteHero.lupoDiVaitern ||
    LiteHero.slimeBlu => LiteHeroTier.b,
    LiteHero.guardiaSolare ||
    LiteHero.dronePostea ||
    LiteHero.demoneMinore ||
    LiteHero.demoneIntermedio ||
    LiteHero.babyForestDemon ||
    LiteHero.doppelganger ||
    LiteHero.moscaCampana ||
    LiteHero.armadilloCorazzato ||
    LiteHero.pipistrello ||
    LiteHero.pollo ||
    LiteHero.raganella ||
    LiteHero.scostubanditoErrato => LiteHeroTier.c,
  };

  int bellChance(int rank) => balanceTier.bellChance(rank);
}

typedef _LiteBellStrike = ({int actor, int chance});

extension _LiteBellCombat on LiteRun {
  _LiteBellStrike? _enemyBellStrike(LiteEnemy enemy) {
    if (enemy.mirror case final mirror?) {
      if (enemy.kind.echo) return null;
      final rank = mirror.powers[LitePowerUp.rintocco] ?? 1;
      return (actor: enemy.id, chance: mirror.hero.bellChance(rank));
    }
    if (enemy.errato case final errato?) {
      return (actor: enemy.id, chance: errato.hero.bellChance(2));
    }
    final character = switch (enemy.kind) {
      LiteEnemyKind.scostubandito => LiteHero.scostubandito,
      LiteEnemyKind.granScostumato => LiteHero.granScostumato,
      LiteEnemyKind.costrutto => LiteHero.sentinella,
      LiteEnemyKind.dronePostea => LiteHero.dronePostea,
      LiteEnemyKind.babyForestDemon => LiteHero.babyForestDemon,
      LiteEnemyKind.eliteLunare => LiteHero.cavaliereLunare,
      LiteEnemyKind.slime => LiteHero.slimeBlu,
      LiteEnemyKind.reGoblin => LiteHero.reGoblin,
      LiteEnemyKind.pollo => LiteHero.pollo,
      LiteEnemyKind.raganella => LiteHero.raganella,
      LiteEnemyKind.pipistrello => LiteHero.pipistrello,
      LiteEnemyKind.guardiaSolare => LiteHero.guardiaSolare,
      LiteEnemyKind.eliteSolare => LiteHero.eliteSolare,
      LiteEnemyKind.guardianoSolare => LiteHero.guardianoSolare,
      LiteEnemyKind.aberrazioneSolare => LiteHero.aberrazioneSolare,
      LiteEnemyKind.demoneMinore => LiteHero.demoneMinore,
      LiteEnemyKind.demoneIntermedio => LiteHero.demoneIntermedio,
      LiteEnemyKind.demoneMaggiore => LiteHero.demoneMaggiore,
      LiteEnemyKind.diavolo => LiteHero.diavolo,
      LiteEnemyKind.vesanybel => LiteHero.vesanybel,
      LiteEnemyKind.veyrth => LiteHero.veyrth,
      LiteEnemyKind.aerovyr => LiteHero.aerovyr,
      LiteEnemyKind.ragnoSaldatore => LiteHero.ragnoSaldatore,
      LiteEnemyKind.rasvyr => LiteHero.rasvyr,
      LiteEnemyKind.lupoLunare => LiteHero.lupoDiVaitern,
      LiteEnemyKind.thalvyr => LiteHero.pysciwarden,
      LiteEnemyKind.gablyn => LiteHero.gablyn,
      LiteEnemyKind.funerys => LiteHero.funerys,
      LiteEnemyKind.moscaCampana => LiteHero.moscaCampana,
      LiteEnemyKind.armadilloCorazzato => LiteHero.armadilloCorazzato,
      LiteEnemyKind.solrel => LiteHero.solrel,
      LiteEnemyKind.pustryth => LiteHero.pustryth,
      _ => null,
    };
    if (character == null) return null;
    final rank = character == LiteHero.moscaCampana ? 3 : 2;
    return (actor: enemy.id, chance: character.bellChance(rank));
  }

  // Capture the attack's origin when it is created. Projectiles retain it even
  // if the caster dies or the checkpoint is reloaded before they reach a target.
  void _tickResonantEnemy(
    LiteEnemy enemy,
    double elapsed, {
    double? reactionSeconds,
  }) {
    final strike = _enemyBellStrike(enemy);
    if (strike == null) {
      _enemyTick(enemy, elapsed, reactionSeconds: reactionSeconds);
      return;
    }
    final firstShot = projectiles.length;
    _activeBellStrike = strike;
    try {
      _enemyTick(enemy, elapsed, reactionSeconds: reactionSeconds);
      for (var index = firstShot; index < projectiles.length; index++) {
        final shot = projectiles[index];
        if (shot.fromEnemy) shot._bellStrike = strike;
      }
    } finally {
      _activeBellStrike = null;
    }
  }

  bool _rollBellStrike(_LiteBellStrike strike, int target) =>
      _LiteRandom(
        seed ^
            (stage + 1) * 92821 ^
            (strike.actor + 1) * 13517 ^
            (target + 1) * 90149 ^
            (time * 600).round() * 70583,
      ).nextInt(100) <
      strike.chance;

  void _ringEnemy(
    LiteEnemy enemy,
    LiteCoopFighter? fighter, {
    required bool hostOwner,
  }) {
    final rank = powerRank(LitePowerUp.rintocco);
    if (rank <= 0 ||
        (!hostOwner && fighter == null) ||
        enemy.hp <= 0 ||
        enemy._bellReadyAt > time) {
      return;
    }
    final character = fighter?.hero ?? hero;
    final strike = (
      actor: fighter?.id ?? 0,
      chance: character.bellChance(rank),
    );
    enemy._bellReadyAt = time + .45;
    if (!_rollBellStrike(strike, enemy.id)) return;
    final duration = enemy.kind.boss || enemy.mirror != null
        ? .18
        : enemy.kind.elite || enemy.banditWarden
        ? .30
        : .55;
    enemy._bellReadyAt = time + 1.4;
    enemy.stunned = max(enemy.stunned, duration);
    enemy.shockRemaining = max(enemy.shockRemaining, duration);
    _recordImpact(LiteImpactTarget.bellResonance, enemy.id, enemy.position);
  }

  void _ringFighter(
    _NightKit kit,
    Point<double> at,
    int target,
    _LiteBellStrike? projectileStrike,
  ) {
    final strike = projectileStrike ?? _activeBellStrike;
    if (strike == null || kit.bellReadyAt > time) return;
    kit.bellReadyAt = time + .45;
    if (!_rollBellStrike(strike, -target - 1)) return;
    kit.bellReadyAt = time + 1.4;
    kit.stun = max(kit.stun, .45);
    _recordImpact(LiteImpactTarget.bellResonance, target, at);
  }
}
