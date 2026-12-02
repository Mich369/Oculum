part of 'oculum_lite_run.dart';

typedef LiteTemperMember = ({LiteWeapon weapon, int rank});

class LiteTemperOffer {
  LiteTemperOffer._(this.stamp, this.price, this.dust, List<LiteTemperMember> members)
    : members = List.unmodifiable(members);

  final String stamp;
  final int price;
  final int dust;
  final List<LiteTemperMember> members;
  Iterable<LiteTemperMember> get upgrades =>
      members.where((item) => item.rank < 12);
  bool get joint => upgrades.length == 2;
}

extension LiteStareyesTempering on LiteRun {
  static const _campaignTemperPrices = [
    25, 40, 55, 70, 90, 115, 145, 180, 220, 270, 330, 400,
  ];
  static const _campaignTemperDust = [1, 1, 1, 1, 2, 2, 2, 2, 2, 3, 3, 3];

  static int startingRank(LiteHero hero) => switch (hero) {
    LiteHero.pyrel || LiteHero.demoneMaggiore || LiteHero.cavaliereLunare => 3,
    LiteHero.demoneIntermedio => 2,
    LiteHero.demoneMinore => 1,
    _ => 0,
  };

  int effectiveForgeRank(LiteWeapon item, [LiteCoopFighter? fighter]) {
    final bought = (fighter?.supply ?? supply).forgeRank(item);
    if (item != LiteWeapon.stareyes ||
        tctMatch != null ||
        !(fighter?.ownedWeapons ?? ownedWeapons).contains(item)) {
      return bought;
    }
    return max(bought, startingRank(fighter?.hero ?? hero));
  }

  LiteTemperOffer? weaponTemperOffer([LiteCoopFighter? fighter]) {
    final primary = fighter?.weapon ?? weapon;
    final partner = tctMatch == null ? fusedWeapon(fighter) : null;
    final members = [
      (weapon: primary, rank: effectiveForgeRank(primary, fighter)),
      if (partner != null &&
          (primary == LiteWeapon.stareyes || partner == LiteWeapon.stareyes))
        (weapon: partner, rank: effectiveForgeRank(partner, fighter)),
    ];
    final applicable = members.where((item) => item.rank < 12).toList();
    if (applicable.isEmpty) return null;
    final rank = applicable.map((item) => item.rank).reduce(max);
    final single = tctMatch == null
        ? _campaignTemperPrices[rank]
        : LiteRestItem.tempra.basePrice + rank * 5;
    final price = partner == null ? single : (single * 135 + 99) ~/ 100;
    final dust = tctMatch == null ? _campaignTemperDust[rank] : 0;
    final kit = fighter?.supply ?? supply;
    final memberStamp = members
        .map((item) => '${item.weapon.name}-${item.rank}')
        .join('/');
    final stamp = '${kit.fusionRevision}:${kit._temperRevision}:'
        '$memberStamp:$price:$dust';
    return LiteTemperOffer._(stamp, price, dust, members);
  }

  bool buyWeaponTemper(String stamp, [LiteCoopFighter? fighter]) {
    final offer = weaponTemperOffer(fighter);
    if (offer == null ||
        offer.stamp != stamp ||
        !_forgeOpen(fighter) ||
        !_canAffordWeaponTemper(offer, fighter) ||
        (fighter != null && !coopFighters.contains(fighter))) {
      return false;
    }
    final kit = fighter?.supply ?? supply;
    final upgrades = offer.upgrades.toList();
    _spendAscensionDust(offer.dust, fighter);
    kit._temperRevision++;
    for (final item in upgrades) {
      kit._forgeRanks[item.weapon] = item.rank + 1;
    }
    if (fighter == null) {
      obser -= offer.price;
    } else {
      fighter.obser -= offer.price;
    }
    if (upgrades.any((item) => item.rank + 1 >= 3)) {
      achievements.add(
        fighter == null
            ? LiteRun.heroUnlockKey(LiteHero.fabbro)
            : _fabbroUnlockKey(fighter.account),
      );
    }
    final owner = fighter?.hero ?? hero;
    message = upgrades
        .map((item) {
          final rank = item.rank + 1;
          final unlocked = switch ((item.weapon, owner, rank)) {
            (
              LiteWeapon.spadoneBrigante,
              LiteHero.brigantePet,
              LiteBriganteDagger.forgeThreshold,
            ) =>
              ' Coltellino volante sbloccato.',
            (
              LiteWeapon.scettro,
              LiteHero.curatorePeste,
              LiteProjectileKind._plagueAcidRank,
            ) =>
              ' Dardo corrosivo sbloccato.',
            _ => '',
          };
          return '${item.weapon.label} · Tempra $rank/12.$unlocked';
        })
        .join(' ');
    return true;
  }

  bool _canAffordWeaponTemper(LiteTemperOffer offer, LiteCoopFighter? fighter) =>
      (fighter?.obser ?? obser) >= offer.price &&
      ascensionDustOf(fighter) >= offer.dust;
}

class LiteStareyesWave {
  LiteStareyesWave._(
    this.arena,
    this.caster,
    this.rank,
    this.impactAt,
    this._damage,
    Iterable<Point<double>> points, [
    this._resolved = false,
  ]) : points = List.unmodifiable(points);

  static const impactRadius = .48;
  static const impactFade = .18;
  static const _pointUnits = 1000;

  final String arena;
  final int caster, rank;
  final double impactAt, _damage;
  final List<Point<double>> points;
  bool _resolved;
  bool get resolved => _resolved;

  static int starsPerWave(int rank) => 6 + rank.clamp(0, 12) ~/ 2;

  List<Object> get _frame => [
    arena,
    caster,
    rank,
    impactAt,
    _damage,
    resolved,
    [
      for (final point in points)
        [(point.x * _pointUnits).round(), (point.y * _pointUnits).round()],
    ],
  ];

  static LiteStareyesWave? _read(Object? raw, LiteRun world) {
    if (raw
        case [
          final String arena,
          final int caster,
          final int rank,
          final num at,
          final num damage,
          final bool resolved,
          final List points,
        ]
        when arena == world.inputArena &&
            (caster == 0 || world._coopFighterById(caster) != null) &&
            rank >= 0 &&
            rank <= 12 &&
            at.isFinite &&
            at >= world.time - impactFade &&
            at <= world.time + .91 &&
            damage.isFinite &&
            damage > 0 &&
            points.length == starsPerWave(rank)) {
      final impacts = <Point<double>>[];
      for (final point in points) {
        if (point case [final int x, final int y]
            when x.abs() <= 150000 && y.abs() <= 150000) {
          impacts.add(Point(x / _pointUnits, y / _pointUnits));
        } else {
          return null;
        }
      }
      return LiteStareyesWave._(
        arena,
        caster,
        rank,
        at.toDouble(),
        damage.toDouble(),
        impacts,
        resolved,
      );
    }
    return null;
  }
}

extension LiteStareyesCombat on LiteRun {
  List<LiteStareyesWave> get stareyesWaves => List.unmodifiable(_stareyesWaves);

  bool _canTargetStareyes(LiteEnemy enemy, int caster) =>
      enemy.hp > 0 &&
      enemy._patalpa == null &&
      !_enemyIntangible(enemy) &&
      _annexAllowsPartyHit(
        enemy,
        host: caster == 0,
        sourceId: caster == 0 ? null : caster,
      );

  void _chargeStareyes(
    Point<double> from,
    Point<double> direction,
    double swordDamage,
    LiteCoopFighter? ally,
    LiteRestLoadout kit,
  ) {
    if (restHub || tctMatch != null || ally?.hired == true) return;
    kit._stareyesSwings = (kit._stareyesSwings + 1) % 3;
    if (kit._stareyesSwings != 0) return;

    final caster = ally?.id ?? 0;
    final grade = effectiveForgeRank(LiteWeapon.stareyes, ally).clamp(0, 12);
    final count = LiteStareyesWave.starsPerWave(grade);
    final aimPosition = from + direction * 5.0;
    final targets =
        enemies
            .where(
              (enemy) =>
                  _canTargetStareyes(enemy, caster) &&
                  enemy.position.distanceTo(from) <= 9 &&
                  !_lineBlocked(from, enemy.position),
            )
            .toList()
          ..sort((a, b) {
            final distance = a.position
                .distanceTo(aimPosition)
                .compareTo(b.position.distanceTo(aimPosition));
            if (distance != 0) return distance;
            final vitality = (a.hp / a.maxHp).compareTo(b.hp / b.maxHp);
            return vitality != 0 ? vitality : a.id.compareTo(b.id);
          });

    final anchors = [
      for (final enemy in targets) _stareyesLead(from, enemy, grade),
    ];
    if (anchors.isEmpty) {
      anchors.add(_lineBlocked(from, aimPosition) ? from : aimPosition);
    }
    final spread = .36 - grade * .012;
    final damage = max(1.0, swordDamage * (.13 + grade * .007));
    for (var wave = 0; wave < 3; wave++) {
      final stars = <Point<double>>[];
      for (var star = 0; star < count; star++) {
        final anchor = anchors[(wave * count + star) % anchors.length];
        final angle = star * 2.39996323 + wave * .53;
        final offset = Point(cos(angle) * spread, sin(angle) * spread);
        final point = _lineBlocked(anchor, anchor + offset)
            ? anchor
            : anchor + offset;
        const units = LiteStareyesWave._pointUnits;
        stars.add(
          Point(
            (point.x * units).round() / units,
            (point.y * units).round() / units,
          ),
        );
      }
      _stareyesWaves.add(
        LiteStareyesWave._(
          inputArena,
          caster,
          grade,
          time + .3 * (wave + 1),
          damage,
          stars,
        ),
      );
    }
  }

  Point<double> _stareyesLead(Point<double> from, LiteEnemy enemy, int rank) {
    final velocity = enemy.stride._velocity * (.09 + rank * .01);
    final limit = .18 + rank * .035;
    final lead = velocity.magnitude > limit
        ? LiteRun._unit(velocity) * limit
        : velocity;
    final target = enemy.position + lead;
    return _lineBlocked(from, target) ? enemy.position : target;
  }

  void _tickStareyes() {
    if (_stareyesWaves.isEmpty) return;
    final arena = inputArena;
    _stareyesWaves.removeWhere(
      (wave) =>
          wave.arena != arena ||
          time > wave.impactAt + LiteStareyesWave.impactFade,
    );
    for (final wave in List.of(_stareyesWaves)) {
      if (wave.resolved || time + 1e-9 < wave.impactAt) continue;
      wave._resolved = true;
      for (final point in wave.points) {
        if (!_stareyesWaves.contains(wave)) return;
        LiteEnemy? victim;
        var distance = double.infinity;
        for (final enemy in enemies) {
          if (!_canTargetStareyes(enemy, wave.caster)) continue;
          final hit = enemy.closestHitboxPoint(point);
          final at = hit.distanceTo(point);
          if (at >= distance ||
              at > LiteStareyesWave.impactRadius + enemy.hitboxRadius ||
              _lineBlocked(point, hit)) {
            continue;
          }
          distance = at;
          victim = enemy;
        }
        if (victim != null) {
          _hitEnemy(
            victim,
            wave._damage,
            ownerCanHeal: wave.caster == 0,
            sourceCloneId: wave.caster == 0 ? null : wave.caster,
            vampireStrike: false,
            briganteBoost: false,
            impactFrom: point,
            fromStareyes: true,
          );
          if (victim.hp <= 0) _learnStareyesDefeat(victim, wave.caster);
        }
      }
    }
  }

  void _learnStareyesDefeat(LiteEnemy enemy, int caster) {
    if (!_hasEnemyTacticalDash(enemy)) return;
    _learnEnemyTactic(enemy, caster, LiteObservedTactic.stareyes);
  }

  (Point<double>, double)? _stareyesEvasion(LiteEnemy enemy) {
    if (_stareyesWaves.isEmpty) return null;
    final radius = LiteStareyesWave.impactRadius + enemy.hitboxRadius;
    for (final wave in _stareyesWaves) {
      final delay = wave.impactAt - time;
      if (wave.resolved ||
          wave.arena != inputArena ||
          delay <= .08 ||
          delay > LiteEnemyDashes._dashDuration) {
        continue;
      }
      final experience = enemyLearnedTactics(
        enemy,
        wave.caster,
        LiteObservedTactic.stareyes,
      );
      final required = difficulty.index >= LiteDifficulty.difficile.index
          ? 1
          : 2;
      if (experience < required || delay > min(.26, .19 + experience * .025)) {
        continue;
      }
      final threatened = wave.points.where(
        (point) =>
            point.distanceTo(enemy.position) < radius + .22 &&
            !_lineBlocked(enemy.position, point),
      );
      final nearest = threatened.firstOrNull;
      if (nearest == null) continue;
      final retreat = enemy.position - nearest;
      final away = retreat.magnitude <= .02
          ? Point<double>(enemy.id.isEven ? 1 : -1, 0)
          : LiteRun._unit(retreat);
      final side = Point(-away.y, away.x);
      final maxTravel =
          LiteEnemyDashes._dashDuration * LiteEnemyDashes._dashSpeed;
      final beforeImpact = (delay - .025) * LiteEnemyDashes._dashSpeed;
      final clear = radius + .10;
      (Point<double>, double)? best;
      var bestClearance = clear;
      for (final heading in [away, side, side * -1.0, away * -1.0]) {
        final free = _freeEnemyDashLength(enemy, heading, maxTravel);
        if (free < 1.25) continue;
        final atImpact = enemy.position + heading * min(free, beforeImpact);
        final clearance = wave.points
            .map((point) => point.distanceTo(atImpact))
            .reduce(min);
        if (clearance <= bestClearance) continue;
        bestClearance = clearance;
        best = (heading, free);
      }
      if (best != null) return best;
    }
    return null;
  }

  void _restoreStareyes(Object? raw) {
    if (tctMatch != null) return;
    for (final frame in _list(raw).take(LiteRun.maxCoopPlayers * 6)) {
      if (LiteStareyesWave._read(frame, this) case final wave?) {
        _stareyesWaves.add(wave);
      }
    }
  }
}

extension LiteStareyesMerchant on LiteRun {
  static const price = 300;
  static const firstFloor = 18;
  static const chancePercent = 1;
  static const _saleKey = 'stareyes-ceduta-dal-fabbro';

  bool get stareyesForSale {
    final floor = stage + 1;
    if (!restHub ||
        !stageClear ||
        finished ||
        tctMatch != null ||
        inSecretAct ||
        floor < firstFloor ||
        floor % 6 != 0 ||
        stage >= lastStage ||
        achievements.contains(_saleKey) ||
        ownedWeapons.contains(LiteWeapon.stareyes) ||
        coopFighters.any(
          (fighter) => fighter.ownedWeapons.contains(LiteWeapon.stareyes),
        )) {
      return false;
    }
    final roll = _LiteRandom(seed ^ floor * 79493 ^ 0x5a4ec27)
      ..nextDouble()
      ..nextDouble();
    return roll.nextInt(100) < chancePercent;
  }

  bool _canClaimStareyesAtForge(LiteCoopFighter? fighter) =>
      stareyesForSale &&
      (fighter == null
          ? !hostDown
          : fighter.connected &&
                !fighter.hired &&
                coopFighters.contains(fighter));

  void _markStareyesSold() => achievements.add(_saleKey);
}
