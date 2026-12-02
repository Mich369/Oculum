part of 'oculum_lite_run.dart';

enum LiteBountyContract {
  ashley(LiteHero.ashley, 'Ashley', LiteWeapon.guanti, 88, 'Pugno a molla'),
  evasore(
    LiteHero.evasore,
    'Schivata intangibile',
    LiteWeapon.arco,
    88,
    'Passo intangibile',
  ),
  pyrel(LiteHero.pyrel, 'Pyrel', LiteWeapon.scettro, 103, 'Palla di fuoco'),
  rasvyr(LiteHero.rasvyr, 'Rasvyr', LiteWeapon.guanti, 108, 'Chela di Rasvyr'),
  guardiaSolare(
    LiteHero.guardiaSolare,
    'Guardia Solare',
    LiteWeapon.spadaScudo,
    99,
    'Lampo solare',
  ),
  fabbro(
    LiteHero.fabbro,
    'Fabbro',
    LiteWeapon.martelloForgia,
    126,
    'Faglia del martello',
  ),
  cavaliere(
    LiteHero.cavaliereLunare,
    'Cavaliere Elité lunare',
    LiteWeapon.spadaScudo,
    137,
    'Evoca due Guardie Lunari',
  ),
  scostubandito(
    LiteHero.scostubandito,
    'Scostubandito',
    LiteWeapon.fucileScostubandito,
    110,
    'Pugno dello Scostubandito',
  ),
  vampiro(
    LiteHero.vampiro,
    'Vampiro',
    LiteWeapon.guanti,
    124,
    'Forma pipistrello',
  );

  const LiteBountyContract(
    this.hero,
    this.label,
    this.weapon,
    this.basePrice,
    this.talent,
  );
  final LiteHero hero;
  final String label;
  final LiteWeapon weapon;
  final int basePrice;
  final String talent;

  static const duration = 4;
  static const vendorLabel = 'Cacciatore di taglie';
}

extension LiteBountyHunter on LiteRun {
  Point<double>? get bountyHunterPosition {
    if (finished || (!restHub && !(inSecretAct && secretMarketOpen))) {
      return null;
    }
    final origin = restStationPoint(
      inSecretAct ? secretMarketStations.first : LiteRestStation.forge,
    );
    for (final offset in const <Point<double>>[
      Point(2.8, 2.2),
      Point(-2.8, 2.2),
      Point(0, -3.5),
    ]) {
      final at = origin + offset;
      if (!_blocked(at, 1.05) &&
          restStations.every(
            (station) => restStationPoint(station).distanceTo(at) > 2.3,
          ) &&
          at.distanceTo(rarePetVendorPosition ?? const Point(-50, -50)) > 3 &&
          at.distanceTo(petTraderPosition ?? const Point(-50, -50)) > 3) {
        return at;
      }
    }
    return null;
  }

  List<LiteBountyContract> get bountyOffers {
    if (bountyHunterPosition == null) return const [];
    final regional = inSecretAct ? secretDepth : stage;
    final candidates = List<LiteBountyContract>.of(LiteBountyContract.values);
    final roll = _LiteRandom(seed ^ (regional * 72241) ^ (biome.index * 433));
    for (var i = candidates.length - 1; i > 0; i--) {
      final j = roll.nextInt(i + 1);
      final first = candidates[i];
      candidates[i] = candidates[j];
      candidates[j] = first;
    }
    final local = switch (biome) {
      LiteBiome.campo => LiteBountyContract.scostubandito,
      LiteBiome.foresta => LiteBountyContract.cavaliere,
      LiteBiome.dungeon => LiteBountyContract.guardiaSolare,
      LiteBiome.postea => LiteBountyContract.fabbro,
      LiteBiome.deserto => LiteBountyContract.rasvyr,
      LiteBiome.orea => LiteBountyContract.pyrel,
    };
    candidates.remove(local);
    return [local, ...candidates.take(2)];
  }

  int bountyPrice(LiteBountyContract choice) =>
      choice.basePrice + (stage ~/ 6 + secretDepth ~/ 6).clamp(0, 10) * 8;

  bool canSpeakToBountyHunter([LiteCoopFighter? buyer]) {
    final at = bountyHunterPosition;
    final canAct = buyer == null
        ? !hostDown && hp > 0
        : buyer.hp > 0 && buyer.connected && coopFighters.contains(buyer);
    if (at == null || !canAct) return false;
    final from = buyer?.position ?? position;
    final distance = at.distanceTo(from);
    if (distance > 2.1 || !distance.isFinite) return false;

    // Both pages check the hunter before the other counters. When their reach
    // overlaps in a Secret market, let R open the closer available counter.
    final station = inSecretAct ? restStationNearby(buyer) : null;
    return station == null ||
        distance <= from.distanceTo(restStationPoint(station));
  }

  LiteCoopFighter? hiredAlly([LiteCoopFighter? buyer]) {
    final id = buyer?.id ?? 0;
    return clones
        .whereType<LiteCoopFighter>()
        .where(
          (ally) =>
              ally.hired &&
              ally.ownerId == id &&
              (ally.hp > 0 || ally.down) &&
              !_contractExpired(ally),
        )
        .firstOrNull;
  }

  bool canHireBounty(LiteBountyContract choice, [LiteCoopFighter? buyer]) =>
      canSpeakToBountyHunter(buyer) &&
      bountyOffers.contains(choice) &&
      !_hiredAt.contains((buyer?.id ?? 0, inputArena)) &&
      hiredAlly(buyer) == null &&
      (buyer?.obser ?? obser) >= bountyPrice(choice);

  bool hireBounty(LiteBountyContract choice, [LiteCoopFighter? buyer]) {
    if (!canHireBounty(choice, buyer)) return false;
    _spawnBountyActor(
      choice,
      buyer,
      untilRoom: _openCombatRooms.length + LiteBountyContract.duration,
    );
    if (buyer == null) {
      obser -= bountyPrice(choice);
    } else {
      buyer.obser -= bountyPrice(choice);
    }
    _hiredAt.add((buyer?.id ?? 0, inputArena));
    message =
        '${choice.label} si unisce alla squadra per quattro nuove stanze.';
    return true;
  }

  LiteCoopFighter _spawnBountyActor(
    LiteBountyContract choice,
    LiteCoopFighter? buyer, {
    required int untilRoom,
  }) {
    final id = _nextId++;
    final owner = buyer?.id ?? 0;
    final from = buyer?.position ?? position;
    final actor =
        LiteCoopFighter(
            'contratto-$id',
            choice.label,
            choice.hero,
            _safePoint(from + const Point(-.85, 1.0), .35, from),
            72,
            choice.hero.startingWeapon(choice.weapon),
            id: id,
            ownerId: owner,
            hiredUntilRoom: untilRoom,
          )
          .._inputAge = 0
          ..experience = buyer?.experience ?? this.exp;
    actor.hp = actor.maxHp;
    actor.oculum = actor.maxOculum;
    actor.shield = LiteRun._startingShield(actor.hero, actor.weapon);
    clones.add(actor);
    return actor;
  }

  LiteCoopFighter? _contractFighterById(int id) => id == 0
      ? null
      : clones
            .whereType<LiteCoopFighter>()
            .where((ally) => ally.hired && ally.id == id)
            .firstOrNull;

  LiteCoopFighter? _escortOwnerById(int id) =>
      id == 0 ? null : _coopFighterById(id) ?? _contractFighterById(id);

  bool _contractExpired(LiteCoopFighter actor) =>
      _tctCompanions.containsKey(actor.id)
          ? _tctRound > actor._hiredUntilRoom!
          : _openCombatRooms.length > actor._hiredUntilRoom!;

  _LiteCompanionTarget? _bountyCampaignTarget(
    LiteCoopFighter actor,
    Point<double> owner,
  ) {
    final enemy = _companionTarget(actor, owner);
    if (enemy == null) return null;
    return (
      actor: null,
      position: enemy.position,
      maxHp: enemy.maxHp,
      attacking: enemy.attacking,
    );
  }

  void _tickBountyFighter(LiteCoopFighter actor, double elapsed) {
    final owner = _coopFighterById(actor.ownerId);
    if (_tctMatch == null && actor.ownerId != 0 && owner?.connected != true) return;
    final from = owner?.position ?? position;
    final xp = owner?.experience ?? this.exp;
    if (xp != actor.experience) {
      final before = actor.hp / actor.maxHp;
      actor.experience = xp;
      actor.hp = before * actor.maxHp;
      actor.oculum = min(actor.maxOculum, actor.oculum + 2);
    }
    actor._inputAge = 0;
    actor.oculum = min(actor.maxOculum, actor.oculum + elapsed * .65);
    actor._escortSkillCooldown = max(0, actor._escortSkillCooldown - elapsed);
    final nearby = actor.position.distanceTo(from) >= 12
        ? null
        : _tctMatch == null
        ? _bountyCampaignTarget(actor, from)
        : _tctCompanionTarget(actor, from);
    final direction = nearby == null
        ? const Point(0.0, 0.0)
        : LiteRun._unit(nearby.position - actor.position);
    final range =
        nearby?.position.distanceTo(actor.position) ?? double.infinity;
    final visible =
        nearby != null && !_lineBlocked(actor.position, nearby.position);
    final ranged = actor.weapon.range >= 5;
    final desiredRange = ranged
        ? actor.weapon.range * .72
        : actor.weapon.range * .84;
    final goal = nearby == null
        ? from + const Point(-.8, 1.1)
        : nearby.position;
    if (nearby == null || range > desiredRange || !visible) {
      final gap = goal.distanceTo(actor.position);
      final next = _chooseLane(
        actor.position,
        LiteRun._unit(goal - actor.position),
        .24,
        .35,
        rightFirst: actor.id.isEven,
      );
      actor.movement = gap > 1.1
          ? LiteRun._unit(next - actor.position)
          : const Point(0, 0);
    } else {
      actor.movement = ranged && range < 2.4
          ? direction * -1
          : const Point(0, 0);
    }
    actor.aim = direction.magnitude > 0
        ? direction
        : (actor.movement.magnitude > 0 ? actor.movement : actor.aim);
    actor.firing = visible && range <= actor.weapon.range * .92;
    if (actor.arrows <= 0 && actor._reload <= 0) {
      actor._reload = LiteRun.reloadDuration;
    }

    if (nearby != null && visible && actor._dashRemaining <= 0) {
      final dangerous = nearby.attacking && range < 3.2;
      final needsGap = range > 6.5 && !ranged && actor.movement.magnitude > .01;
      final tacticalBat = _tctMatch != null && actor.hero == LiteHero.vampiro;
      if (tacticalBat &&
          dangerous &&
          actor._night.bat <= 0 &&
          actor._windup <= 0 &&
          actor._escortSkillCooldown <= 0) {
        _useCoopTalent(actor);
        actor._escortSkillCooldown = 4.5;
        actor.firing = false;
        _tickCoopFighter(actor, elapsed, trackStride: false);
        return;
      }
      if (dangerous || needsGap) {
        final escape = _rotate(direction, actor.id.isOdd ? pi / 2 : -pi / 2);
        final heading = dangerous ? escape : actor.movement;
        if (_move(actor.position, heading * .65, .35) != actor.position) {
          _startCoopDash(actor, heading);
        }
      }
      if (actor._dashRemaining <= 0 && actor._windup <= 0) {
        final group = _tctMatch == null
            ? enemies
                  .where(
                    (enemy) =>
                        enemy.hp > 0 &&
                        enemy.position.distanceTo(actor.position) < 6,
                  )
                  .take(3)
                  .length
            : _tctTargets(actor.id)
                  .where(
                    (opponent) => (opponent?.position ?? position)
                        .distanceTo(actor.position) < 6,
                  )
                  .take(3)
                  .length;
        final strong = nearby.maxHp >= 140 || group >= 3;
        if (strong &&
            range <= min(actor.weapon.range + 1.5, 7.0) &&
            _useOpen(nearby.position, actor)) {
          actor.firing = false;
        } else if (!tacticalBat &&
            range <= (ranged ? 7.0 : 4.1) &&
            actor._dodgeCooldown <= 0 &&
            actor._escortSkillCooldown <= 0) {
          _useCoopTalent(actor);
          actor._escortSkillCooldown = 2.5;
        }
      }
    }
    _tickCoopFighter(actor, elapsed, trackStride: false);
  }
}
