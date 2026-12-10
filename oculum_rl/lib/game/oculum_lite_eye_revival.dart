part of 'oculum_lite_run.dart';

class _LiteRevivalEye {
  static const maxCharges = 12;
  static const triggerRadius = .92;
  static const coffinReach = 1.65;

  final spentRooms = <String>{};
  (String, LiteBiome, bool, bool)? cachedLayout;
  Point<double>? position;
  bool coffin = false;
}

extension LiteRevivalEye on LiteRun {
  static const _explorationRevivalSites = [
    Point<double>(7.5, 5.8),
    Point<double>(6.5, 17),
    Point<double>(2.8, 13.6),
  ];
  static const _arenaRevivalSites = [
    Point<double>(15.7, 2.5),
    Point<double>(16.5, 19.4),
    Point<double>(21.8, 2.5),
  ];
  static const _secretRevivalSites = [
    Point<double>(27.5, 26),
    Point<double>(32.5, 24),
    Point<double>(33, 32.8),
  ];

  Point<double>? get revivalEyePosition {
    final at = _revivalSite();
    return _revivalEye.coffin ? null : at;
  }

  Point<double>? get vampireCoffinPosition {
    final at = _revivalSite();
    return _revivalEye.coffin ? at : null;
  }

  bool get vampireCoffinOpened =>
      vampireCoffinPosition != null && revivalEyeSpent;

  Point<double>? _revivalSite() {
    if (restHub ||
        inBanditEscape && banditEscapeRoom == 0 ||
        desertEyeOutcome?.positive == true) {
      return null;
    }

    final room = inputArena;
    final layout = (room, biome, usesExplorableFloor, usesSuspendedFloor);
    if (_revivalEye.cachedLayout == layout) return _revivalEye.position;
    _revivalEye.cachedLayout = layout;
    _revivalEye.position = null;
    _revivalEye.coffin = false;

    var roomSeed = 0x510cb3d ^ (seed & 0x3fffffff) ^ (biome.index * 883);
    for (final unit in room.codeUnits) {
      roomSeed = ((roomSeed << 5) - roomSeed + unit) & 0x3fffffff;
    }
    final rng = _LiteRandom(roomSeed)..nextDouble();
    if (rng.nextInt(3) != 0) return null;
    // Secret floors share the first hall beyond the entrance bridge.
    final sites = inSecretAct
        ? _secretRevivalSites
        : usesExplorableFloor
        ? _explorationRevivalSites
        : _arenaRevivalSites;
    final first = rng.nextInt(sites.length);
    final coffin = rng.nextInt(3) == 0;
    // Keep the original kind and placement rolls. An independent draw can
    // remove a site from new campaigns without changing the combat RNG.
    if (rareRevivalSites &&
        (_LiteRandom(roomSeed ^ 0x1af260b7)..nextDouble()).nextInt(2) != 0) {
      return null;
    }
    _revivalEye.coffin = coffin;
    for (var index = 0; index < sites.length; index++) {
      final site = sites[(first + index) % sites.length];
      final at = inSecretAct ? site : floorPoint(site);
      if (!_blockedAt(at.x, at.y, .46, ignoreBreakable: true)) {
        return _revivalEye.position = at;
      }
    }
    return null;
  }

  bool canOpenVampireCoffin([LiteCoopFighter? fighter]) {
    final at = vampireCoffinPosition;
    final id = fighter?.id ?? 0;
    if (at == null ||
        finished ||
        shopOpen ||
        revivalEyeCharges <= 0 ||
        revivalEyeSpent ||
        (fighter?.hp ?? hp) <= 0 ||
        fighter?.connected == false ||
        gripRemaining(fighter) > 0 ||
        banditRopes(fighter) > 0 ||
        _dashLandings.containsKey(id) ||
        _freeDashOrigins.containsKey(id)) {
      return false;
    }
    final opener = fighter?.position ?? position;
    return opener.distanceTo(at) <= _LiteRevivalEye.coffinReach &&
        !_blocked(at, LiteRun._playerRadius) &&
        !_lineBlocked(opener, at);
  }

  bool openVampireCoffin([LiteCoopFighter? fighter]) {
    if (!canOpenVampireCoffin(fighter)) return false;
    final at = vampireCoffinPosition!;
    final fallenHost = _canRaisePlayerWithRevivalEye();
    final fallenGuest = fallenHost
        ? null
        : coopFighters
              .where(
                (guest) =>
                    guest.connected && _canRaisePlayerWithRevivalEye(guest),
              )
              .firstOrNull;
    _revivalEye.spentRooms.add(inputArena);
    _unlockCoffinVampire(fighter);
    if (fallenHost || fallenGuest != null) {
      _raisePlayerFromRevivalEye(at, fallenGuest, atCoffin: true);
      _unlockCoffinVampire(fallenGuest);
      final name = fallenGuest?.name ?? 'Il Master';
      message = 'Bara del Vampiro · $name è tornato. Vampiro sbloccato.';
    } else {
      message = 'Hai liberato il Vampiro dalla bara. Vampiro sbloccato.';
    }
    return true;
  }

  void _unlockCoffinVampire(LiteCoopFighter? fighter) {
    achievements.add(
      fighter == null
          ? LiteRun.heroUnlockKey(LiteHero.vampiro)
          : _vampirePactKey(fighter.account),
    );
  }

  bool get revivalEyeSpent => _revivalEye.spentRooms.contains(inputArena);

  int get revivalEyeCharges =>
      _LiteRevivalEye.maxCharges - _revivalEye.spentRooms.length;

  bool get _revivalEyeReady =>
      !finished &&
      !shopOpen &&
      revivalEyeCharges > 0 &&
      revivalEyePosition != null &&
      !revivalEyeSpent;

  bool get revivalEyeCanAct {
    if (!_revivalEyeReady) return false;
    if (_canRaisePlayerWithRevivalEye() ||
        coopFighters.any(_canRaisePlayerWithRevivalEye)) {
      return true;
    }
    final room = inputArena;
    return clones.any((ally) => _canRaiseWithRevivalEye(ally, room));
  }

  bool _canRaisePlayerWithRevivalEye([LiteCoopFighter? fighter]) =>
      (fighter == null ? hostDown : fighter.hp <= 0) && !isGhost(fighter);

  bool _atRevivalEye(Point<double> eye, Point<double> at, int id) =>
      !_dashLandings.containsKey(id) &&
      !_freeDashOrigins.containsKey(id) &&
      LiteRun._distanceSquared(eye, at) <=
          _LiteRevivalEye.triggerRadius * _LiteRevivalEye.triggerRadius;

  bool _canRaiseWithRevivalEye(LiteClone ally, String room) =>
      ally.hp <= 0 &&
      ally.canBeRevived &&
      ally.expiresAfter == null &&
      (ally._revivalEyeCorpseArena == null ||
          ally._revivalEyeCorpseArena == room);

  bool _holdCorpseForRevivalEye(LiteClone ally) {
    if (!ally.canBeRevived || ally.expiresAfter != null || !_revivalEyeReady) {
      return false;
    }
    final room = inputArena;
    if (!_canRaiseWithRevivalEye(ally, room)) return false;
    ally._revivalEyeCorpseArena = room;
    return true;
  }

  void _tickRevivalEye() {
    if (!_revivalEyeReady) return;
    final eye = revivalEyePosition!;
    final steppedOn =
        hp > 0 && _atRevivalEye(eye, position, 0) ||
        coopFighters.any(
          (fighter) =>
              fighter.connected &&
              fighter.hp > 0 &&
              _atRevivalEye(eye, fighter.position, fighter.id),
        );
    if (!steppedOn) return;

    final room = inputArena;
    var raised = 0;

    if (_canRaisePlayerWithRevivalEye()) {
      _raisePlayerFromRevivalEye(eye, null);
      raised++;
    }
    for (final fighter in coopFighters) {
      if (!_canRaisePlayerWithRevivalEye(fighter)) continue;
      _raisePlayerFromRevivalEye(eye, fighter);
      raised++;
    }
    for (final ally in clones) {
      if (!_canRaiseWithRevivalEye(ally, room)) continue;
      ally
        ..hp = ally.maxHp * .35
        ..downRemaining = 0
        .._revivalEyeCorpseArena = null
        ..position = _revivalEyeGround(ally.position, eye, .42);
      raised++;
    }

    if (raised == 0) return;
    _revivalEye.spentRooms.add(room);
    message = raised == 1
        ? 'Occhio di Rinascita · un alleato è tornato in piedi.'
        : 'Occhio di Rinascita · $raised alleati sono tornati in piedi.';
  }

  Point<double> _revivalEyeGround(
    Point<double> origin,
    Point<double> eye,
    double radius,
  ) => _blocked(origin, radius) ? _safePoint(eye, radius, _floorSpawn) : origin;

  void _raisePlayerFromRevivalEye(
    Point<double> eye,
    LiteCoopFighter? fighter, {
    bool atCoffin = false,
  }) {
    final id = fighter?.id ?? 0;
    _clearCoopDownState(id);
    _dashLandings.remove(id);
    _freeDashOrigins.remove(id);
    endRescue(fighter);
    if (fighter == null) {
      position = _revivalEyeGround(
        atCoffin ? eye : position,
        eye,
        LiteRun._playerRadius,
      );
      hp = maxHp * .35;
      _hitProtectionRemaining = max(
        _hitProtectionRemaining,
        LiteRun.shieldHitProtection,
      );
      _rescuedAt = time;
      return;
    }
    fighter
      ..position = _revivalEyeGround(
        atCoffin ? eye : fighter.position,
        eye,
        LiteRun._playerRadius,
      )
      ..hp = fighter.maxHp * .35
      .._protection = max(fighter._protection, LiteRun.shieldHitProtection)
      .._rescuedAt = time;
  }

  void _restoreRevivalEye(Object? data) {
    for (final raw in _list(data).take(_LiteRevivalEye.maxCharges)) {
      if (raw is String && raw.isNotEmpty && raw.length <= 80) {
        _revivalEye.spentRooms.add(raw);
      }
    }
  }
}
