part of 'oculum_lite_run.dart';

enum LiteFloorChestState { closed, open, awakened, defeated }

enum LiteRareFloorBuff {
  movimento('Velocità di movimento'),
  cadenza('Velocità d’attacco'),
  danno('Danni'),
  difesa('Difesa'),
  scudo('Scudo normale'),
  scudoOculum('Scudo Oculum'),
  revive('Rianimazione');

  const LiteRareFloorBuff(this.label);
  final String label;

  /// Independent of the run's combat RNG, the opener and save/restore.
  static LiteRareFloorBuff? roll({
    required int seed,
    required int floor,
    required LiteBiome biome,
    required int chest,
    required bool mimic,
  }) {
    final rng =
        _LiteRandom(
            seed ^
                ((floor + 1) * 59957) ^
                ((biome.index + 1) * 16211) ^
                ((chest + 1) * 69337) ^
                (mimic ? 0x42957 : 0x209a7),
          )
          ..nextDouble()
          ..nextDouble();
    if (rng.nextInt(100) >= (mimic ? 14 : 7)) return null;
    final drop = values[rng.nextInt(values.length)];
    if (drop != revive || rng.nextInt(4) == 0) return drop;
    // Keep the rare reward and distribute the remaining revival rolls among
    // the other buffs, which all precede revive in the table.
    return values[rng.nextInt(revive.index)];
  }
}

class LiteFloorChest {
  const LiteFloorChest(this.position, this.state);

  final Point<double> position;
  final LiteFloorChestState state;
}

class LiteFloorTrap {
  const LiteFloorTrap._(this.position, this.radius, this._age);

  static const _duration = .54;
  final Point<double> position;
  final double radius;
  final double? _age;

  bool get active => _age != null && _age < _duration;

  /// The stalagmite rises sharply, stays raised, then retracts.
  double get eruption {
    final age = _age;
    if (age == null || age >= _duration) return 0;
    return min(1.0, min(.29 + age / .10, (_duration - age) / .15));
  }

  bool contains(Point<double> at) => position.distanceTo(at) < radius;

  bool _crosses(Point<double> from, Point<double> to) {
    final motion = to - from;
    final length = motion.x * motion.x + motion.y * motion.y;
    if (length <= 1e-12) return false;
    final delta = position - from;
    final fraction = ((delta.x * motion.x + delta.y * motion.y) / length).clamp(
      0.0,
      1.0,
    );
    return contains(from + motion * fraction);
  }
}

class _LiteFloorEruption {
  _LiteFloorEruption(this.at);
  final double at;
  bool partyContact = false;
  final fighters = <int>{};
}

extension LiteFloorTreasures on LiteRun {
  static const _mimicTrigger = 1.3;
  static const _mimicReach = 1.35;
  // Bits 0–1 mark ordinary chests and 2–3 mark defeated mimics.
  static const _hiddenChestIndex = 4;
  static const _thirdSideChestSlot = 2;
  static const _thirdSideChestBit = 5;

  bool _isThirdSideChest(int index) =>
      index == _thirdSideChestSlot && hasThirdSideRoute;

  int _chestStateIndex(int index) =>
      _isThirdSideChest(index) ? _thirdSideChestBit : index;

  List<LiteFloorChest> get floorChests {
    if (!usesSuspendedFloor) return const [];
    return [
      for (final (index, at) in suspendedChestSites.indexed)
        LiteFloorChest(
          at,
          !_chestOpened(index)
              ? LiteFloorChestState.closed
              : _isMimicChest(index)
              ? enemies.any(
                      (foe) => foe._floorChestIndex == index && foe.hp > 0,
                    )
                    ? LiteFloorChestState.awakened
                    : LiteFloorChestState.defeated
              : LiteFloorChestState.open,
        ),
      if (hiddenTreasureRoute case final chamber? when _allowHiddenChest)
        LiteFloorChest(
          _treasureChest(chamber),
          _chestOpened(_hiddenChestIndex)
              ? LiteFloorChestState.open
              : LiteFloorChestState.closed,
        ),
    ];
  }

  List<LiteFloorTrap> get floorTraps {
    if (!usesSuspendedFloor) return const [];
    final visible = <LiteFloorTrap>[];
    for (final (index, site) in suspendedTrapSites.indexed) {
      final trap = _floorTrap(index, site);
      final eruptedUnderAlly =
          trap.active &&
          (_floorTrapEruptions[index]?.partyContact == true ||
              briganteTrapRescues.any((rescue) => rescue.trap == index));
      if (eruptedUnderAlly || _partyCanSeeFloorTrap(site)) visible.add(trap);
    }
    return visible;
  }

  LiteFloorTrap _floorTrap(int index, Point<double> site) {
    final risenAt = _floorTrapArena == inputArena
        ? _floorTrapEruptions[index]?.at
        : null;
    return LiteFloorTrap._(
      site,
      index.isOdd ? .67 : .58,
      risenAt == null ? null : max(0.0, time - risenAt),
    );
  }

  bool _partyCanSeeFloorTrap(Point<double> site) {
    bool sees(Point<double> from, Point<double> facing, {required bool bat}) {
      final delta = site - from;
      final distance = delta.magnitude;
      if (bat) {
        if (distance > 10) return false;
      } else if (distance > .001) {
        final heading = LiteRun._unit(facing);
        final alignment =
            (delta.x * heading.x + delta.y * heading.y) / distance;
        // cos(80°), the half-angle of a 160° cone.
        if (alignment < .17364817766693041) return false;
      }
      return !bushBlocksSight(from, site) && _floorTrapSightClear(from, site);
    }

    if (hp > 0 && sees(position, aim, bat: _night.bat > 0)) return true;
    return coopFighters.any(
      (fighter) =>
          fighter.connected &&
          fighter.hp > 0 &&
          sees(fighter.position, fighter.aim, bat: fighter.night.bat > 0),
    );
  }

  bool _floorTrapSightClear(Point<double> from, Point<double> to) {
    // Walls occlude the fragments, whereas open air between ledges does not.
    for (final wall in obstacles) {
      if (wall.dashGap) continue;
      var enter = 0.0;
      var exit = 1.0;

      bool crosses(double origin, double delta, double near, double far) {
        if (delta.abs() <= 1e-9) return origin >= near && origin <= far;
        final a = (near - origin) / delta;
        final b = (far - origin) / delta;
        enter = max(enter, min(a, b));
        exit = min(exit, max(a, b));
        return enter <= exit;
      }

      if (crosses(from.x, to.x - from.x, wall.left, wall.left + wall.width) &&
          crosses(from.y, to.y - from.y, wall.top, wall.top + wall.height)) {
        return false;
      }
    }
    return true;
  }

  bool isFloorMimic(LiteEnemy enemy) => enemy._floorChestIndex != null;

  bool _chestOpened(int index) =>
      (_openedFloorChests[inputArena] ?? 0) & (1 << _chestStateIndex(index)) != 0;

  void _markChestOpened(int index) => _openedFloorChests.update(
    inputArena,
    (opened) => opened | (1 << _chestStateIndex(index)),
    ifAbsent: () => 1 << _chestStateIndex(index),
  );

  bool _claimMimicReward(int index) {
    final state = _openedFloorChests[inputArena] ?? 0;
    final rewardBit = 1 << (index + 2);
    if (!_chestOpened(index) || state & rewardBit != 0) return false;
    _openedFloorChests[inputArena] = state | rewardBit;
    return true;
  }

  String _awardFloorRareDrop(
    int index,
    LiteCoopFighter? fighter, {
    required bool mimic,
  }) {
    final drop = LiteRareFloorBuff.roll(
      seed: seed,
      floor: stage,
      biome: biome,
      chest: index,
      mimic: mimic,
    );
    if (drop == null) return '';
    this._applyRareFloorBuff(drop, fighter);
    final recipient = fighter?.name ?? (playerCount > 1 ? 'il Master' : 'te');
    return ' · Dono raro · ${drop.label} per $recipient';
  }

  bool _isMimicChest(int index) {
    if (_isThirdSideChest(index)) return false;
    final rng = _LiteRandom(seed ^ ((stage + 1) * 71429) ^ (biome.index * 571));
    final roll = rng.nextInt(100);
    final ordinarySites = hasThirdSideRoute
        ? _thirdSideChestSlot
        : suspendedChestSites.length;
    return ordinarySites > 0 && roll < 72 && index == roll % ordinarySites;
  }

  bool _canReachFloorChest(LiteCoopFighter? fighter) =>
      fighter?.connected != false &&
      canActAsFighter(fighter) &&
      !_dashLandings.containsKey(fighter?.id ?? 0);

  bool _withinFloorChestReach(Point<double> from, Point<double> chest) =>
      from.distanceTo(chest) <= _mimicTrigger && !_lineBlocked(from, chest);

  int? _nearFloorChest(LiteCoopFighter? fighter) {
    if (!usesSuspendedFloor ||
        finished ||
        shopOpen ||
        !_canReachFloorChest(fighter)) {
      return null;
    }
    final at = fighter?.position ?? position;
    if (hiddenTreasureRoute case final chamber?
        when _allowHiddenChest &&
            !_chestOpened(_hiddenChestIndex) &&
            _withinFloorChestReach(at, _treasureChest(chamber))) {
      return _hiddenChestIndex;
    }
    for (final (index, site) in suspendedChestSites.indexed) {
      if (!_chestOpened(index) &&
          (!_isThirdSideChest(index) || _thirdSideChestUnlocked) &&
          !_isMimicChest(index) &&
          _withinFloorChestReach(at, site)) {
        return index;
      }
    }
    return null;
  }

  bool canOpenFloorChest([LiteCoopFighter? fighter]) =>
      _nearFloorChest(fighter) != null;

  bool openFloorChest([LiteCoopFighter? fighter]) {
    final index = _nearFloorChest(fighter);
    if (index == null) return false;
    final hidden = index == _hiddenChestIndex;
    final at = hidden
        ? _treasureChest(hiddenTreasureRoute!)
        : suspendedChestSites[index];
    _markChestOpened(index);
    final amount =
        (hidden
            ? 34
            : index == 0
            ? 10
            : 14) +
        (seed + stage * 3) % 5;
    _awardPartyObser(amount);
    loot.add(LiteLoot(at, LiteLootKind.greenStone, 1));
    final reward = hidden && hiddenTreasureCombat
        ? ' · ${_rewardHiddenChallenge(fighter).label}'
        : _awardFloorRareDrop(index, fighter, mimic: false);
    message = 'Baule aperto · +$amount Obser per combattente$reward.';
    return true;
  }

  void _wakeFloorMimic() {
    for (final (index, at) in suspendedChestSites.indexed) {
      if (_chestOpened(index) || !_isMimicChest(index)) continue;
      bool within(LiteCoopFighter? fighter) =>
          _canReachFloorChest(fighter) &&
          _withinFloorChestReach(fighter?.position ?? position, at);
      if (!within(null) && !coopFighters.any(within)) continue;
      _markChestOpened(index);
      final life =
          (39 + stage * 4.0) *
          difficulty.enemyStrength *
          monsterLifeMultiplier *
          _seedEnemyScale *
          LiteEnemyKind.slime.spawnLifeScale;
      enemies.add(
        LiteEnemy(_nextId++, LiteEnemyKind.slime, at, life)
          .._floorChestIndex = index
          ..cooldown = .48,
      );
      message = 'Il baule prende vita · Mimic!';
    }
  }

  void _defeatFloorMimic(LiteEnemy enemy, [LiteCoopFighter? fighter]) {
    final index = enemy._floorChestIndex!;
    if (!_claimMimicReward(index)) return;
    final amount = 16 + (seed ^ (stage * 317)) % 5;
    _awardPartyObser(amount);
    const scrolls = [LiteScroll.dardo, LiteScroll.velo, LiteScroll.linfaVerde];
    final scroll = scrolls[(seed + stage) % scrolls.length];
    loot.add(LiteLoot(enemy.position, LiteLootKind.scroll, 1, scroll: scroll));
    final rare = _awardFloorRareDrop(index, fighter, mimic: true);
    message = 'Mimic sconfitto · +$amount Obser per combattente$rare.';
  }

  void _tickFloorMimic(LiteEnemy enemy, double elapsed) {
    if (enemy.stunned > 0) {
      enemy.stunned = max(0, enemy.stunned - elapsed);
      enemy.windup = 0;
      enemy.attackTarget = null;
      return;
    }
    final index = enemy._floorChestIndex!;
    final sites = suspendedChestSites;
    if (index >= sites.length) return;
    final origin = sites[index];
    if (enemy.windup > 0) {
      final landing = enemy.attackTarget ?? enemy.position;
      if (enemy.windup <= .17) {
        final delta = landing - enemy.position;
        final stride = min(elapsed * 12.5, max(0.0, delta.magnitude - .33));
        enemy.position = _move(
          enemy.position,
          LiteRun._unit(delta) * stride,
          enemy.radius,
        );
      }
      enemy.windup = max(0.0, enemy.windup - elapsed);
      if (enemy.windup > 0) return;
      enemy._strikePose = .28;
      enemy.cooldown = .9;
      final damage = (11 + stage * .76) * _seedEnemyScale;
      bool reached(Point<double> at) =>
          enemy.position.distanceTo(at) <= _mimicReach &&
          !_lineBlocked(enemy.position, at);
      if (!hostDown && reached(position)) {
        _damagePlayer(
          damage,
          hostileSourceId: enemy.id,
        );
      }
      for (final ally in _damageableAllies) {
        if (reached(ally.position)) {
          _hitAlly(
            ally,
            damage,
            hostileSourceId: enemy.id,
          );
        }
      }
      return;
    }
    enemy.cooldown = max(0.0, enemy.cooldown - elapsed);
    final target = _enemyAimFrom(enemy.position);
    final pursuing =
        target != enemy.position &&
        target.distanceTo(origin) < 7.6 &&
        !_lineBlocked(enemy.position, target);
    if (pursuing &&
        enemy.cooldown <= 0 &&
        enemy.position.distanceTo(target) <= 2.45) {
      enemy.attackTarget = target;
      enemy.windup = .63;
      return;
    }
    final destination = pursuing ? target : origin;
    final delta = destination - enemy.position;
    if (delta.magnitude <= (pursuing ? .88 : .10)) return;
    enemy.position = _chooseLane(
      enemy.position,
      LiteRun._unit(delta),
      min(elapsed * (pursuing ? 3.25 : 2.2), delta.magnitude),
      enemy.radius,
      rightFirst: enemy.id.isEven,
    );
  }

  void _tickFloorTreasures() {
    if (!usesSuspendedFloor || finished) return;
    _wakeFloorMimic();
    final arena = inputArena;
    if (_floorTrapArena != arena) {
      _floorTrapArena = arena;
      _floorTrapEruptions.clear();
      _floorTrapEnemyHits.clear();
    }
    final traps = [
      for (final (index, site) in suspendedTrapSites.indexed) _floorTrap(index, site),
    ];
    if (_briganteTrapArena != arena) {
      _briganteTrapArena = arena;
      _briganteTrapRooms.clear();
    }
    final brigantes = <LiteCoopFighter?>[
      if (hero == LiteHero.brigantePet && !hostDown) null,
      ..._trapFighters.where(
        (fighter) => fighter.hero == LiteHero.brigantePet &&
            _trapActorActive(fighter.id, fighter),
      ),
    ];
    for (final (index, trap) in traps.indexed) {
      final onTrap = <(int, LiteClone?)>[
        if (!hostDown && trap.contains(position) && !_dashLandings.containsKey(0))
          (0, null),
        for (final fighter in coopFighters)
          if (_trapActorActive(fighter.id, fighter) &&
              !_dashLandings.containsKey(fighter.id) && trap.contains(fighter.position))
            (fighter.id, fighter),
        // Grounded companions can trigger a rescue in a solo Brigante run.
        if (brigantes.isNotEmpty)
          for (final ally in clones)
            if (ally.id > 0 && _trapActorActive(ally.id, ally) &&
                !_dashLandings.containsKey(ally.id) && trap.contains(ally.position))
              (ally.id, ally),
      ];
      final previous = _floorTrapEruptions[index];
      if (previous != null && !trap.active) {
        if (onTrap.isEmpty &&
            !enemies.any(
              (enemy) => enemy.hp > 0 && trap.contains(enemy.position),
            )) {
          _floorTrapEruptions.remove(index);
        }
        continue;
      }
      if (onTrap.isEmpty) continue;
      final eruption =
          previous ?? (_floorTrapEruptions[index] = _LiteFloorEruption(time));
      eruption.partyContact = true;
      final damage = _floorTrapDamage(index);
      for (final (id, ally) in onTrap) {
        if (briganteTrapMoving(id) || eruption.fighters.contains(id)) continue;
        final fighter = ally is LiteCoopFighter ? ally : null;
        if ((id == 0 || fighter != null) &&
            _briganteAvoidsTrap(index, traps, fighter)) {
          eruption.fighters.add(id);
          continue;
        }
        if (!_floorTrapProtected(id, ally) &&
            _startBriganteTrapRescue(index, traps, id, ally, brigantes)) {
          continue;
        }
        eruption.fighters.add(id);
        _damageFloorTrap(ally, damage);
        if (finished) return;
      }
    }
  }

  bool _floorTrapProtected(int id, LiteClone? actor) => switch (actor) {
    null => invulnerable,
    LiteCoopFighter fighter => fighter.protected || openProtects(id),
    _ => actor.forgedProtected,
  };

  void _damageFloorTrap(LiteClone? actor, double damage) {
    if (actor == null) {
      _damagePlayer(damage);
    } else {
      _hitAlly(actor, damage);
    }
  }

  bool _briganteAvoidsTrap(
    int index,
    List<LiteFloorTrap> traps,
    LiteCoopFighter? fighter,
  ) {
    final id = fighter?.id ?? 0;
    if ((fighter?.hero ?? hero) != LiteHero.brigantePet ||
        _floorTrapProtected(id, fighter) ||
        !_trapActorCanMove(id, fighter)) {
      return false;
    }
    final trap = traps[index];
    final room = floorSectorAt(trap.position);
    if (room == null || _briganteTrapRooms.contains((id, room))) return false;
    final start = fighter?.position ?? position;
    final facing = LiteRun._unit(fighter?.aim ?? aim);
    final back = facing.magnitude > 0 ? facing * -1.0 : const Point<double>(-1, 0);
    final clearance = trap.radius + LiteRun._playerRadius + .14;
    for (final turn in const [0, 1, -1, 2, -2]) {
      final direction = _rotate(back, turn * pi / 6);
      for (final distance in const [2.65, 2.15, 1.65, 1.3]) {
        final landing = start + direction * distance;
        if (landing.distanceTo(trap.position) < clearance ||
            !_briganteSafeTrapStrip(start, landing, traps, index)) {
          continue;
        }
        _briganteTrapRooms.add((id, room));
        _beginTravel(direction, distance, .28, fighter, protection: 2);
        return true;
      }
    }
    return false;
  }

  double _floorTrapDamage(int index) => index.isOdd ? 14 : 10;

  void _resolveEnemyFloorTrap(LiteEnemy enemy, Point<double> before) {
    if (!usesSuspendedFloor ||
        enemy.hp <= 0 ||
        before == enemy.position ||
        stageClear && !isFloorMimic(enemy)) {
      return;
    }
    for (final (index, site) in suspendedTrapSites.indexed) {
      final trap = _floorTrap(index, site);
      if (_floorTrapEruptions.containsKey(index) && !trap.active) continue;
      final proposed = enemy.position;
      if (!trap._crosses(before, proposed)) continue;

      // The seed, floor, site and stable enemy id determine the one in five
      // result. Waiting at an edge or reloading cannot reroll it.
      final roll = _LiteRandom(
        seed ^
            ((stage + 1) * 17389) ^
            (enemy.id * 9973) ^
            ((index + 1) * 27191),
      )..nextDouble();
      if (roll.nextInt(5) == 0 &&
          _floorTrapEnemyHits[index]?.contains(enemy.id) != true) {
        if (_enemyIntangible(enemy)) return;
        (_floorTrapEnemyHits[index] ??= {}).add(enemy.id);
        _floorTrapEruptions[index] ??= _LiteFloorEruption(time);
        _hitEnemy(
          enemy,
          _floorTrapDamage(index),
          ownerCanHeal: false,
          vampireStrike: false,
        );
        return;
      }

      // Redirect the rejected approach along the edge, respecting the same
      // bridge/obstacle collision sweep as ordinary monster movement.
      if (trap.contains(before)) continue;
      final radial = LiteRun._unit(before - site);
      final tangent =
          Point(-radial.y, radial.x) * (enemy.id.isEven ? 1.0 : -1.0);
      final distance = min(.3, before.distanceTo(proposed));
      for (final direction in [tangent, tangent * -1.0, radial]) {
        final candidate = _move(
          before,
          LiteRun._unit(direction + radial * .21) * distance,
          enemy.radius,
        );
        if (candidate != before && !trap._crosses(before, candidate)) {
          enemy.position = candidate;
          return;
        }
      }
      enemy.position = before;
      return;
    }
  }

  List<Object?> get _floorTrapFrames => [
    for (final index in {
      ..._floorTrapEruptions.keys,
      ..._floorTrapEnemyHits.keys,
    })
      [
        index,
        _floorTrapEruptions[index]?.at,
        _floorTrapEnemyHits[index]?.toList() ?? const <int>[],
        _floorTrapEruptions[index]?.fighters.toList() ?? const <int>[],
        if (_floorTrapEruptions[index]?.partyContact == true) true,
      ],
  ];

  void _restoreBriganteTrapRooms(Map<String, Object?> frame) {
    _briganteTrapRooms.clear();
    for (final record in _list(frame['briganteTrapRooms']).take(84)) {
      if (record case [final int actor, final String sector]) {
        final room = LiteMapSector.values
            .where((room) => room.name == sector)
            .firstOrNull;
        if (room != null) _briganteTrapRooms.add((actor, room));
      }
    }
    final savedArena = frame['briganteTrapArena'];
    _briganteTrapArena = _briganteTrapRooms.isEmpty
        ? null
        : savedArena is String
        ? savedArena
        : inputArena;
  }

  void _restoreFloorTreasures(Map<String, dynamic> json) {
    if (json['openedFloorChests'] case final Map opened) {
      for (final entry in opened.entries.take(128)) {
        if (entry.key is String && entry.value is int) {
          final arena = entry.key as String;
          final state = entry.value as int;
          if (arena.length <= 48 &&
              state > 0 &&
              state < 1 << (_thirdSideChestBit + 1)) {
            _openedFloorChests[arena] = state;
          }
        }
      }
    }
    final savedArena = json['floorTrapArena'];
    if (savedArena is! String || savedArena.length > 48) return;
    _floorTrapArena = savedArena;
    for (final raw in _list(json['floorContactTraps']).take(3)) {
      if (raw is! List || raw.length < 3) continue;
      final index = _int(raw[0], -1);
      if (index < 0 || index > 2) continue;
      final risenAt = raw[1];
      if (risenAt is num &&
          risenAt.isFinite &&
          risenAt >= 0 &&
          risenAt <= time) {
        final eruption = _LiteFloorEruption(risenAt.toDouble());
        _floorTrapEruptions[index] = eruption;
        if (raw.length >= 4) {
          eruption.fighters.addAll(
            _list(raw[3]).whereType<int>().take(LiteRun.maxCoopPlayers),
          );
        } else if (index < suspendedTrapSites.length) {
          final trap = _floorTrap(index, suspendedTrapSites[index]);
          if (trap.contains(position)) eruption.fighters.add(0);
          for (final fighter in coopFighters) {
            if (trap.contains(fighter.position))
              eruption.fighters.add(fighter.id);
          }
        }
        eruption.partyContact =
            eruption.fighters.isNotEmpty || (raw.length >= 5 && raw[4] == true);
      }
      final hit = _list(raw[2])
          .whereType<int>()
          .where((id) => id > 0)
          .take(128);
      if (hit.isNotEmpty) _floorTrapEnemyHits[index] = hit.toSet();
    }
  }
}
