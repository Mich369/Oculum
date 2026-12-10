part of 'oculum_lite_run.dart';

enum _LiteGhostStrike { line, fan, orbit, marked, cross }

class _LiteGhostTalent {
  const _LiteGhostTalent(
    this.name,
    this.shape,
    this.reach,
    this.damage,
    this.cooldown,
    this.ink, {
    this.width = .65,
    this.stun = 0,
  });

  final String name;
  final _LiteGhostStrike shape;
  final double reach, damage, cooldown, width, stun;
  final LiteLearnedArt ink;

  static _LiteGhostTalent forHero(LiteHero hero) => switch (hero) {
    LiteHero.evasore || LiteHero.ombra => const _LiteGhostTalent(
      'Varco spettrale',
      _LiteGhostStrike.line,
      6,
      32,
      16,
      LiteLearnedArt.filoOmbra,
      width: .85,
    ),
    LiteHero.duplicatore ||
    LiteHero.doppelganger ||
    LiteHero.assassino => const _LiteGhostTalent(
      'Croce degli echi',
      _LiteGhostStrike.cross,
      4.1,
      34,
      19,
      LiteLearnedArt.lame,
      width: .65,
    ),
    LiteHero.ashley => const _LiteGhostTalent(
      'Molla dell’aldilà',
      _LiteGhostStrike.line,
      5.4,
      47,
      18,
      LiteLearnedArt.pattuglia,
      width: .78,
      stun: .85,
    ),
    LiteHero.scostubandito => const _LiteGhostTalent(
      'Salva dell’ultimo colpo',
      _LiteGhostStrike.fan,
      7,
      36,
      18,
      LiteLearnedArt.brace,
      width: .88,
    ),
    LiteHero.hires => const _LiteGhostTalent(
      'Esplosione del trapasso',
      _LiteGhostStrike.marked,
      7.5,
      39,
      21,
      LiteLearnedArt.basalto,
      width: 1.65,
    ),
    LiteHero.granScostumato => const _LiteGhostTalent(
      'Cannonata del trapasso',
      _LiteGhostStrike.marked,
      7.5,
      43,
      24,
      LiteLearnedArt.brace,
      width: 2.8,
      stun: .60,
    ),
    LiteHero.scostubanditoErrato ||
    LiteHero.scostubanditoVeteranoErrato => const _LiteGhostTalent(
      'Fendente dei dispersi',
      _LiteGhostStrike.fan,
      5.3,
      39,
      19,
      LiteLearnedArt.falci,
      width: .55,
    ),
    LiteHero.dronePostea || LiteHero.ragnoSaldatore => const _LiteGhostTalent(
      'Plasma residuo',
      _LiteGhostStrike.line,
      10,
      38,
      23,
      LiteLearnedArt.plasma,
      width: .82,
      stun: .45,
    ),
    LiteHero.sentinella ||
    LiteHero.lithra ||
    LiteHero.fabbro ||
    LiteHero.gablyn ||
    LiteHero.armadilloCorazzato => const _LiteGhostTalent(
      'Faglia dei sepolti',
      _LiteGhostStrike.line,
      6.5,
      42,
      21,
      LiteLearnedArt.basalto,
      width: 1,
      stun: .70,
    ),
    LiteHero.babyForestDemon ||
    LiteHero.raganella ||
    LiteHero.rasvyr => const _LiteGhostTalent(
      'Zampata d’oltretomba',
      _LiteGhostStrike.fan,
      4.6,
      40,
      18,
      LiteLearnedArt.lame,
      width: .30,
      stun: .55,
    ),
    LiteHero.curatorePeste ||
    LiteHero.funerys ||
    LiteHero.vampiro ||
    LiteHero.slimeBlu => const _LiteGhostTalent(
      'Sudario dei caduti',
      _LiteGhostStrike.marked,
      6.2,
      35,
      21,
      LiteLearnedArt.corruzione,
      width: 3,
      stun: 1.1,
    ),
    LiteHero.pyrel ||
    LiteHero.demoneMinore ||
    LiteHero.demoneIntermedio => const _LiteGhostTalent(
      'Brace delle ceneri',
      _LiteGhostStrike.fan,
      6.3,
      43,
      22,
      LiteLearnedArt.brace,
      width: .34,
    ),
    LiteHero.demoneMaggiore || LiteHero.diavolo => const _LiteGhostTalent(
      'Sigillo delle cinque ceneri',
      _LiteGhostStrike.marked,
      8,
      57,
      28,
      LiteLearnedArt.corruzione,
      width: 3.1,
      stun: .80,
    ),
    LiteHero.luce ||
    LiteHero.guardiaSolare ||
    LiteHero.eliteSolare ||
    LiteHero.guardianoSolare ||
    LiteHero.solrel ||
    LiteHero.aberrazioneSolare => const _LiteGhostTalent(
      'Ultima aurora',
      _LiteGhostStrike.fan,
      6.6,
      44,
      22,
      LiteLearnedArt.pattuglia,
      width: .62,
    ),
    LiteHero.lusierTre => const _LiteGhostTalent(
      'Carte dell’eclissi',
      _LiteGhostStrike.fan,
      8,
      46,
      24,
      LiteLearnedArt.falci,
      width: .72,
    ),
    LiteHero.cavaliereLunare ||
    LiteHero.lupoDiVaitern => const _LiteGhostTalent(
      'Falci della luna spenta',
      _LiteGhostStrike.fan,
      8.4,
      39,
      20,
      LiteLearnedArt.falci,
      width: .57,
    ),
    LiteHero.aerovyr || LiteHero.veyrth => const _LiteGhostTalent(
      'Costellazione infranta',
      _LiteGhostStrike.orbit,
      4.5,
      46,
      25,
      LiteLearnedArt.plasma,
      stun: .50,
    ),
    LiteHero.reGoblin => const _LiteGhostTalent(
      'Fango dei defunti',
      _LiteGhostStrike.marked,
      5.9,
      29,
      20,
      LiteLearnedArt.basalto,
      width: 2.85,
      stun: 1.25,
    ),
    LiteHero.pollo || LiteHero.polloMeccanico => const _LiteGhostTalent(
      'Nidi di fuoco fatuo',
      _LiteGhostStrike.marked,
      6.8,
      41,
      22,
      LiteLearnedArt.brace,
      width: 2.3,
    ),
    LiteHero.pipistrello ||
    LiteHero.vesanybel ||
    LiteHero.moscaCampana => const _LiteGhostTalent(
      'Rintocco senza corpo',
      _LiteGhostStrike.orbit,
      4.4,
      34,
      19,
      LiteLearnedArt.corruzione,
      stun: 1.35,
    ),
    LiteHero.brigantePet => const _LiteGhostTalent(
      'Taglio dietro il velo',
      _LiteGhostStrike.fan,
      4.8,
      40,
      21,
      LiteLearnedArt.filoOmbra,
      width: .65,
    ),
    LiteHero.pustryth => const _LiteGhostTalent(
      'Tela del sepolcro',
      _LiteGhostStrike.fan,
      5.3,
      40,
      23,
      LiteLearnedArt.corruzione,
      width: .62,
      stun: .57,
    ),
    LiteHero.vedettaEiva || LiteHero.pysciwarden => const _LiteGhostTalent(
      'Riflusso dell’Eiva',
      _LiteGhostStrike.fan,
      7,
      40,
      21,
      LiteLearnedArt.falci,
      width: .48,
      stun: .55,
    ),
  };
}

extension LiteGhostCombat on LiteRun {
  String ghostTalentName([LiteCoopFighter? fighter]) =>
      ghostBodyTalentName(fighter) ??
      _LiteGhostTalent.forHero(fighter?.hero ?? hero).name;

  bool ghostPunch(Point<double> target, [LiteCoopFighter? fighter]) {
    final state = _readyGhost(target, fighter);
    if (state == null) return false;
    final bodyStrike = _tryGhostBodyStrike(target, fighter, special: false);
    if (bodyStrike != null) return bodyStrike;
    if (state.punchRemaining > 0) return false;

    final from = fighter?.position ?? position;
    final axis = _ghostAxis(from, target, fighter);
    LiteEnemy? nearest;
    var nearestDistance = double.infinity;
    for (final enemy in enemies) {
      if (enemy.hp <= 0 || isGhostPossessedBody(enemy)) continue;
      final point = enemy.closestHitboxPoint(from);
      final offset = point - from;
      final distance = offset.magnitude;
      if (distance - enemy.hitboxRadius > 1.25 ||
          distance >= nearestDistance ||
          _ghostDot(offset, axis) < .50 * distance ||
          !_floorTrapSightClear(from, point)) {
        continue;
      }
      nearest = enemy;
      nearestDistance = distance;
    }

    if (nearest != null) {
      _ghostHit(nearest, 2 * state.outgoingMultiplier, from, fighter);
    }
    _markArtCast(
      LiteLearnedArt.filoOmbra,
      from + axis * .62,
      axis,
      1,
      casterId: fighter?.id ?? 0,
    );
    state
      ..punchPose = .22
      ..punchRemaining = state.weakened ? 2 : 1;
    return true;
  }

  bool ghostTalent(Point<double> target, [LiteCoopFighter? fighter]) {
    final state = _readyGhost(target, fighter);
    if (state == null) return false;
    final bodyStrike = _tryGhostBodyStrike(target, fighter, special: true);
    if (bodyStrike != null) return bodyStrike;
    if (state.talentRemaining > 0) return false;

    final talent = _LiteGhostTalent.forHero(fighter?.hero ?? hero);
    final damage = talent.damage * state.outgoingMultiplier;
    final from = fighter?.position ?? position;
    final axis = _ghostAxis(from, target, fighter);
    final axisNormal = Point(-axis.y, axis.x);
    final center = talent.shape == _LiteGhostStrike.marked
        ? from + axis * min(talent.reach, target.distanceTo(from))
        : from;
    final originBlocked = center != from && !_floorTrapSightClear(from, center);
    for (final enemy in enemies.toList(growable: false)) {
      if (originBlocked || enemy.hp <= 0 || isGhostPossessedBody(enemy)) continue;
      final point = enemy.closestHitboxPoint(center);
      final offset = point - center;
      final along = _ghostDot(offset, axis);
      final across = _ghostDot(offset, axisNormal);
      final edge = enemy.hitboxRadius;
      final hits = switch (talent.shape) {
        _LiteGhostStrike.line =>
          along >= -edge &&
              along <= talent.reach + edge &&
              across.abs() <= talent.width + edge,
        _LiteGhostStrike.fan =>
          offset.magnitude <= talent.reach + edge &&
              along + edge >= talent.width * offset.magnitude,
        _LiteGhostStrike.orbit => offset.magnitude <= talent.reach + edge,
        _LiteGhostStrike.marked => offset.magnitude <= talent.width + edge,
        _LiteGhostStrike.cross =>
          along.abs() <= talent.reach + edge &&
              across.abs() <= talent.reach + edge &&
              (along.abs() - across.abs()).abs() <= talent.width + edge,
      };
      if (!hits || !_floorTrapSightClear(center, point)) continue;

      final before = enemy.hp;
      _ghostHit(enemy, damage, center, fighter);
      if (talent.stun > 0 && enemy.hp > 0 && enemy.hp < before) {
        final duration = enemy.kind.boss
            ? talent.stun * .23
            : enemy.kind.elite || enemy.banditWarden
            ? talent.stun * .50
            : talent.stun;
        enemy.stunned = max(enemy.stunned, duration);
      }
    }

    _markArtCast(talent.ink, center, axis, 2, casterId: fighter?.id ?? 0);
    state
      ..talentPose = .50
      ..talentRemaining = talent.cooldown * (state.weakened ? 2 : 1);
    return true;
  }

  _LiteGhostState? _readyGhost(Point<double> target, LiteCoopFighter? fighter) {
    if (finished ||
        fighter?.connected == false ||
        !target.x.isFinite ||
        !target.y.isFinite ||
        !isGhost(fighter)) {
      return null;
    }
    return _ghosts[fighter?.id ?? 0];
  }

  Point<double> _ghostAxis(
    Point<double> origin,
    Point<double> target,
    LiteCoopFighter? fighter,
  ) {
    final direction = LiteRun._unit(target - origin);
    return direction.magnitude > 0 ? direction : fighter?.aim ?? aim;
  }

  double _ghostDot(Point<double> a, Point<double> b) => a.x * b.x + a.y * b.y;

  void _ghostHit(
    LiteEnemy enemy,
    double amount,
    Point<double> origin,
    LiteCoopFighter? fighter,
  ) => _hitEnemy(
    enemy,
    amount,
    ownerCanHeal: false,
    sourceCloneId: fighter?.id,
    vampireStrike: false,
    impactFrom: origin,
    spectralStrike: true,
  );
}
