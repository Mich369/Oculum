part of 'oculum_lite_run.dart';

/// One verified participant selection. Names and slot IDs have different
/// lifetimes: a slot persists across rounds and a profile may be shared locally.
typedef LiteTctFighterSelection = ({
  String name,
  LiteHero hero,
  LiteWeapon weapon,
});

extension LiteTctCombat on LiteRun {
  static LiteRun open(
    LiteTctMatch match,
    Map<String, LiteTctFighterSelection> selections, {
    required int seed,
  }) {
    final host = selections[match.hostSlot];
    if (host == null ||
        !match.slots.every(selections.containsKey) ||
        selections.length != match.slots.length) {
      throw ArgumentError('The roster requires one selection per slot');
    }
    if (match.currentFight?.round != 1 || match.results.isNotEmpty) {
      throw ArgumentError('A new arena requires a new match');
    }
    final run = LiteRun(
      seed: seed,
      enableSeed67Challenge: false,
      hero: host.hero,
      weapon: host.weapon,
      biome: LiteBiome.dungeon,
      enableSeed67Map: false,
      playerCount: match.slots.length,
    );
    run._tctMatch = match;
    for (final slot in match.slots) {
      if (slot == match.hostSlot) continue;
      final selection = selections[slot]!;
      if (!run.addCoopFighter(
        slot,
        selection.name,
        selection.hero,
        selection.weapon,
      )) {
        throw StateError('Combat roster could not admit $slot');
      }
    }
    run._beginTctFight(1);
    return run;
  }

  LiteTctMatch? get tctMatch => _tctMatch;

  /// The calling authority supplies its clock. A client view never advances it.
  void advanceTct(
    DateTime now, {
    required double seconds,
    Point<double> move = const Point(0, 0),
    bool walk = false,
  }) {
    final match = _tctMatch;
    if (match == null) return;
    match.advanceClock(authoritySlot: match.hostSlot, now: now);
    final fight = match.currentFight;
    if (fight == null) return;
    if (_tctRound != fight.round) _beginTctFight(fight.round);
    final previous = _tctSurvivors(fight);
    advanceFrame(seconds, move: move, walk: walk);
    final down = [
      for (final (slot, fighter) in _tctFighters)
        if (previous.containsKey(slot) && (fighter?.hp ?? hp) <= 0) slot,
    ];
    if (down.isEmpty) return;
    if (down.length == previous.length) {
      // Resolve a same-tick wipe by pre-hit health share, then roster order.
      final best = previous.entries.reduce(
        (a, b) => a.value >= b.value ? a : b,
      );
      down.remove(best.key);
      final fighter = coopFighter(best.key);
      if (fighter == null) {
        hp = 1;
      } else {
        fighter.hp = 1;
      }
    }
    match.recordEliminations(
      authoritySlot: match.hostSlot,
      fight: fight,
      slotsDown: down,
      now: now,
    );
    _tctRemoveEliminatedCompanions(down);
    if (match.currentFight != null) return;
    _clearArenaActions();
    projectiles.clear();
    groundShots.clear();
    clones.clear();
    _tctCompanions.clear();
    _tctShock.clear();
    _tctPetStun.clear();
    shopOpen = match.phase == LiteTctPhase.shopping;
  }

  Map<String, double> _tctSurvivors(LiteTctRound fight) => {
    for (final (slot, fighter) in _tctFighters)
      if (_tctMatch!.canFight(fight, slot))
        slot: (fighter?.hp ?? hp) / (fighter?.maxHp ?? maxHp),
  };

  Iterable<(String, LiteCoopFighter?)> get _tctFighters sync* {
    yield (_tctMatch!.hostSlot, null);
    for (final fighter in coopFighters) {
      yield (fighter.account, fighter);
    }
  }

  void _beginTctFight(int round) {
    _clearArenaActions();
    _tctRound = round;
    _tctFoodGuardSpent.clear();
    stage = round - 1;
    stageClear = true;
    shopOpen = false;
    enemies.clear();
    obstacles
      ..clear()
      ..addAll([
        LiteObstacle(12.3, 5.2, 1.15, 1.2, breakable: true, hp: 18),
        LiteObstacle(21.9, 14.9, 1.3, 1.1, breakable: true, hp: 18),
        LiteObstacle(13.1, 14.75, 1.2, 1.2, breakable: true, hp: 18),
      ]);
    fauna.clear();
    loot.clear();
    clones.clear();
    _tctCompanions.clear();
    _tctShock.clear();
    _tctPetStun.clear();
    groundShots.clear();
    projectiles.clear();
    _combatImpacts.clear();
    _registerOpenRoom();
    for (final (index, (_, fighter)) in _tctFighters.indexed) {
      final angle = 2 * pi * index / playerCount + (round - 1) * pi / 6;
      final at = Point(
        width / 2 + 5.5 * cos(angle),
        height / 2 + 5.5 * sin(angle),
      );
      final facing = LiteRun._unit(Point(width / 2, height / 2) - at);
      final block = fighter?._block ?? _block;
      block
        ..restore(const [0, 0])
        ..held = false
        ..exposedFor = 0;
      if (fighter == null) {
        position = at;
        aim = facing;
        hp = maxHp;
        oculum = maxOculum;
        shield = _tctOpeningShield();
        _arrows = LiteRun.bowCapacity;
        _attackCooldown = _dodgeRecharge = _dashCooldown = 0;
        _invulnerability = _hitProtectionRemaining = 0;
        conditions._restore(null, hp);
        _night.reset();
      } else {
        fighter
          ..position = at
          ..aim = facing
          ..hp = fighter.maxHp
          ..oculum = fighter.maxOculum
          ..shield = _tctOpeningShield(fighter)
          ..arrows = LiteRun.bowCapacity
          ..cooldown = 0
          .._dodgeCooldown = 0
          .._dashCooldown = 0
          .._protection = 0
          .._shadowProtection = 0;
        fighter.conditions._restore(null, fighter.hp);
        fighter._night.reset();
      }
    }
    _spawnTctCompanions(round);
  }

  void _restoreTct(Object? frame, Object? roundFrame) {
    if (frame == null) return;
    final match = LiteTctMatch.fromJson(frame);
    final activeRound = match.currentFight?.round ?? match.results.length;
    // The host can close the app immediately after the market deadline,
    // before the first simulation tick of the next fight.
    final validRound =
        roundFrame is int &&
        roundFrame >= 1 &&
        (roundFrame == activeRound || roundFrame == activeRound - 1);
    final actors = {
      match.hostSlot,
      ...coopFighters.map((fighter) => fighter.account),
    };
    if (!validRound ||
        playerCount != match.slots.length ||
        playerCount != actors.length ||
        !actors.containsAll(match.slots) ||
        stage != roundFrame - 1) {
      throw const FormatException(
        'Free-for-all combat and match frames disagree',
      );
    }
    _tctMatch = match;
    _tctRound = roundFrame;
    shopOpen = match.phase == LiteTctPhase.shopping;
  }

  bool switchTctWeapon(String slot) {
    final match = _tctMatch;
    final fight = match?.currentFight;
    if (match == null || fight == null || !match.canFight(fight, slot)) {
      return false;
    }
    if (slot == match.hostSlot) return switchWeapon();
    final fighter = coopFighter(slot);
    if (fighter == null ||
        fighter.hp <= 0 ||
        fighter._windup > 0 ||
        fighter.ownedWeapons.length < 2) {
      return false;
    }
    final available = fighter.ownedWeapons.toList(growable: false);
    final next = (available.indexOf(fighter.weapon) + 1) % available.length;
    fighter
      ..weapon = available[next]
      .._weaponReleasedAt = null;
    return true;
  }

  bool useTctCharacterAbility(String slot, Point<double> target) {
    final match = _tctMatch;
    final fight = match?.currentFight;
    if (match == null || fight == null || !match.canFight(fight, slot)) {
      return false;
    }
    final fighter = coopFighter(slot);
    return switch (fighter?.hero ?? hero) {
      LiteHero.scostubandito => _throwBanditBomb(target, fighter),
      LiteHero.lusierTre => callSolarRetinue(fighter),
      LiteHero.slimeBlu => _slimeDash(target, fighter),
      LiteHero.reGoblin => _raiseByRoyalCall(fighter),
      _ => false,
    };
  }

  String? _tctAttackSlot(int? sourceId) {
    if (sourceId == null || sourceId == 0) return _tctMatch!.hostSlot;
    if (_coopFighterById(sourceId) case final fighter?) {
      return fighter.account;
    }
    if (_tctCompanions[sourceId] case final receipt?) return receipt.slot;
    final clone = clones.where((clone) => clone.id == sourceId).firstOrNull;
    // Actor IDs increase as summons are created, so the owner chain terminates.
    if (clone != null && !clone.corrupted && clone.ownerId < sourceId) {
      return _tctAttackSlot(clone.ownerId);
    }
    return null;
  }

  bool _tctSlotFighting(String slot, LiteTctRound fight) {
    final match = _tctMatch!;
    if (fight.round != _tctRound || !match.canFight(fight, slot)) return false;
    return (slot == match.hostSlot ? hp : coopFighter(slot)?.hp ?? 0) > 0;
  }

  bool _tctCanAttack(int? sourceId) {
    final fight = _tctMatch?.currentFight;
    if (fight == null) return false;
    final slot = _tctAttackSlot(sourceId);
    return slot != null && _tctSlotFighting(slot, fight);
  }

  Iterable<LiteClone?> _tctTargets(int? sourceId) sync* {
    final match = _tctMatch;
    final fight = match?.currentFight;
    if (match == null || fight == null) return;
    final attacker = _tctAttackSlot(sourceId);
    if (attacker == null || !_tctSlotFighting(attacker, fight)) return;
    for (final (slot, fighter) in _tctFighters) {
      if (slot != attacker && _tctSlotFighting(slot, fight)) yield fighter;
    }
    for (final clone in clones) {
      final owner = _tctOwnedReceipt(clone)?.slot;
      if (clone.hp > 0 &&
          !clone.corrupted &&
          !_tctGuardLacksContractor(clone) &&
          owner != null &&
          owner != attacker &&
          _tctSlotFighting(owner, fight)) {
        yield clone;
      }
    }
  }

  void _tctHit(
    LiteClone? fighter,
    double damage, {
    List<LiteCondition> hitConditions = const [],
  }) {
    if (damage <= 0) return;
    if (fighter == null) {
      _damagePlayer(damage, hitConditions: hitConditions);
    } else {
      _hitAlly(fighter, damage, hitConditions: hitConditions);
    }
  }

  void _tctMelee(
    Point<double> origin,
    bool Function(Point<double>, double) withinBlade,
    double damage,
    int? sourceId,
  ) {
    for (final target in _tctTargets(sourceId)) {
      final at = target?.position ?? position;
      if (withinBlade(at, LiteRun._playerRadius) && !_lineBlocked(origin, at)) {
        _tctHit(target, damage);
      }
    }
  }

  void _tctBurst(
    Point<double> source,
    double radius,
    double damage,
    int ownerId,
    double shock,
    double push,
  ) {
    for (final target in _tctTargets(ownerId)) {
      final at = target?.position ?? position;
      if (at.distanceTo(source) > radius + LiteRun._playerRadius ||
          _lineBlocked(source, at)) {
        continue;
      }
      final previous = target?.hp ?? hp;
      _tctHit(target, damage);
      final current = target?.hp ?? hp;
      if (current <= 0 || current >= previous) continue;
      _tctStagger(target, shock);
      if (push <= 0) continue;
      final next = _move(
        at,
        LiteRun._unit(at - source) * push,
        LiteRun._playerRadius,
      );
      if (target == null) {
        position = next;
      } else {
        target.position = next;
      }
    }
  }

  void _tctStagger(LiteClone? target, double shock) {
    if (shock <= 0) return;
    final night = switch (target) {
      null => _night,
      LiteCoopFighter() => target._night,
      _ => null,
    };
    if (night != null) {
      night.stun = max(night.stun, shock);
    } else if (target != null) {
      _tctPetStun.update(
        target.id,
        (time) => max(time, shock),
        ifAbsent: () => shock,
      );
    }
  }

  bool _tctEggContact(LiteProjectile shot) =>
      _tctTargets(shot.sourceCloneId).any(
        (target) =>
            (target?.position ?? position).distanceTo(shot.position) <=
            LiteRun._playerRadius + .14,
      );

  bool _tctProjectileContact(
    LiteProjectile shot,
    Point<double> before,
    Point<double> next,
    double radius,
  ) {
    final delta = next - before;
    final byDistance = <(double, LiteClone?, int)>[];
    final squaredLength = _square(delta.x) + _square(delta.y);
    for (final target in _tctTargets(shot.sourceCloneId)) {
      final targetId = -(target?.id ?? 0) - 2;
      final protected = switch (target) {
        null => invulnerable,
        LiteCoopFighter() => target.protected,
        _ => false,
      };
      if (shot.hit.contains(targetId) || protected) {
        continue;
      }
      final at = target?.position ?? position;
      final offset = at - before;
      final fraction = squaredLength <= 1e-9
          ? 0.0
          : ((offset.x * delta.x + offset.y * delta.y) / squaredLength).clamp(
              0.0,
              1.0,
            );
      final contact = before + delta * fraction;
      if (contact.distanceTo(at) <= radius && !_lineBlocked(before, at)) {
        byDistance.add((fraction, target, targetId));
      }
    }
    byDistance.sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, target, id) in byDistance) {
      shot.hit.add(id);
      if ((target == null || target is LiteCoopFighter) &&
          _rollMateriaDodge(shot, target as LiteCoopFighter?)) {
        continue;
      }
      _tctHit(target, shot.damage, hitConditions: shot._conditionsOnHit);
      if (!shot.boomerang) return true;
    }
    return false;
  }
}
