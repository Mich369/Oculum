part of 'oculum_lite_run.dart';

enum LiteSecretRelic {
  clownHammer('Martello di clown'),
  stillnessRing('Anello d’invisibilità'),
  pocketWatch('Orologio da taschino');

  const LiteSecretRelic(this.label);
  final String label;
}

enum LiteHiddenTreasureRoute {
  loggia(
    'Loggia della cenere',
    LiteFloorPlatform(LiteMapSector.tesoro, 2.6, 5.4, 11.25, 15.75),
    [
      LiteFloorPlatform(
        LiteMapSector.tesoro,
        4.3,
        19.3,
        7.0,
        23.9,
        bridge: true,
      ),
      LiteFloorPlatform(
        LiteMapSector.tesoro,
        4.3,
        17.2,
        8.25,
        20.45,
        bridge: true,
      ),
      LiteFloorPlatform(
        LiteMapSector.tesoro,
        6.2,
        14.45,
        8.55,
        20.45,
        bridge: true,
      ),
    ],
  ),
  cripta(
    'Cripta delle anfore',
    LiteFloorPlatform(LiteMapSector.tesoro, 2.55, 41.35, 10.15, 51.45),
    [
      LiteFloorPlatform(
        LiteMapSector.tesoro,
        3.7,
        30.8,
        6.2,
        37.0,
        bridge: true,
      ),
      LiteFloorPlatform(
        LiteMapSector.tesoro,
        3.7,
        34.95,
        8.35,
        37.4,
        bridge: true,
      ),
      LiteFloorPlatform(
        LiteMapSector.tesoro,
        6.45,
        35.65,
        8.65,
        42.5,
        bridge: true,
      ),
    ],
  ),
  balcone(
    'Balcone dei custodi',
    LiteFloorPlatform(LiteMapSector.tesoro, 38.55, 44.9, 50.4, 52.15),
    [
      LiteFloorPlatform(
        LiteMapSector.tesoro,
        45.4,
        36.15,
        48.1,
        40.5,
        bridge: true,
      ),
      LiteFloorPlatform(
        LiteMapSector.tesoro,
        44.6,
        39.3,
        48.1,
        42.2,
        bridge: true,
      ),
      LiteFloorPlatform(
        LiteMapSector.tesoro,
        43.4,
        40.2,
        46.3,
        46.0,
        bridge: true,
      ),
    ],
  ),
  officina(
    'Officina sepolta di Postea',
    LiteFloorPlatform(LiteMapSector.tesoro, 39.35, 44.9, 51.25, 52.95),
    [
      LiteFloorPlatform(LiteMapSector.tesoro, 45.4, 36.15, 48.1, 39.15, bridge: true),
      LiteFloorPlatform(LiteMapSector.tesoro, 45.4, 38.50, 48.1, 40.50, bridge: true),
      LiteFloorPlatform(LiteMapSector.tesoro, 44.6, 39.30, 48.1, 42.20, bridge: true),
      LiteFloorPlatform(LiteMapSector.tesoro, 43.4, 40.50, 46.3, 44.10, bridge: true),
      LiteFloorPlatform(LiteMapSector.tesoro, 43.4, 43.30, 46.3, 46.0, bridge: true),
    ],
  );

  const LiteHiddenTreasureRoute(this.label, this.chamber, this.bridge);
  final String label;
  final LiteFloorPlatform chamber;
  final List<LiteFloorPlatform> bridge;
  static const _ordinary = [loggia, cripta, balcone];

  Point<double> get chest => Point(
    (chamber.left + chamber.right) / 2,
    (chamber.top + chamber.bottom) / 2,
  );
}

class _LiteHiddenTreasureTerrain {
  _LiteHiddenTreasureTerrain(
    List<LiteFloorPlatform> base,
    List<LiteFloorPlatform> bridge,
    LiteFloorPlatform chamber,
  ) : walkable = List.unmodifiable([...base, ...bridge, chamber]),
      revealed = List.unmodifiable([...base, chamber]);

  final List<LiteFloorPlatform> walkable, revealed;
}

enum _LiteSecretSide { north, south, west, east }

class _LiteAttachedSecret {
  _LiteAttachedSecret(this.left, this.top, this.side);

  static const width = 8.0, depth = 7.5, gap = 2.4, overlap = .85;
  final double left, top;
  final _LiteSecretSide side;

  late final chamber = LiteFloorPlatform(
    LiteMapSector.tesoro,
    left, top, left + width, top + depth,
  );

  Point<double> get center => Point(left + width / 2, top + depth / 2);

  late final bridge = switch (side) {
    _LiteSecretSide.north => LiteFloorPlatform(
      LiteMapSector.tesoro, center.x - .95, chamber.bottom - overlap,
      center.x + .95, chamber.bottom + gap + overlap, bridge: true,
    ),
    _LiteSecretSide.south => LiteFloorPlatform(
      LiteMapSector.tesoro, center.x - .95, top - gap - overlap,
      center.x + .95, top + overlap, bridge: true,
    ),
    _LiteSecretSide.west => LiteFloorPlatform(
      LiteMapSector.tesoro, chamber.right - overlap, center.y - .95,
      chamber.right + gap + overlap, center.y + .95, bridge: true,
    ),
    _LiteSecretSide.east => LiteFloorPlatform(
      LiteMapSector.tesoro, left - gap - overlap, center.y - .95,
      left + overlap, center.y + .95, bridge: true,
    ),
  };

  final terrain = Expando<_LiteHiddenTreasureTerrain>();

  List<num> get frame => [left, top, side.index];

  static _LiteAttachedSecret? read(Object? raw) {
    if (raw case [final num x, final num y, final int side]
        when x.isFinite &&
            y.isFinite &&
            side >= 0 &&
            side < _LiteSecretSide.values.length) {
      return _LiteAttachedSecret(x.toDouble(), y.toDouble(), _LiteSecretSide.values[side]);
    }
    return null;
  }

  bool fits(double width, double height) =>
      chamber.left >= .5 &&
      chamber.top >= .5 &&
      chamber.right <= width - .5 &&
      chamber.bottom <= height - .5;
}

class _LiteSecretRadar {
  _LiteSecretRadar(this.limit);

  int limit;
  final revealedArenas = <String>{};

  int get remaining => limit - revealedArenas.length;
  Object get frame => limit == 0 ? true : [limit, ...revealedArenas];

  static _LiteSecretRadar? read(Object? frame) {
    if (frame == true) return _LiteSecretRadar(0);
    if (frame case [final int limit, ...final arenas]
        when limit >= 4 && limit <= 6) {
      return _LiteSecretRadar(limit)
        ..revealedArenas.addAll(arenas.take(limit).whereType<String>());
    }
    return null;
  }
}

extension LiteHiddenTreasures on LiteRun {
  static final _treasureGeometry = Expando<
    Map<(LiteHiddenTreasureRoute, bool), _LiteHiddenTreasureTerrain>
  >();
  static const _rareTreasureChamber = LiteFloorPlatform(
    LiteMapSector.tesoro,
    1.0, 1.5, 5.60, 10.3,
  );
  static const _rareTreasureBridge = [
    LiteFloorPlatform(LiteMapSector.tesoro, 3.35, 17.50, 5.40, 19.75, bridge: true),
    LiteFloorPlatform(LiteMapSector.tesoro, 1.15, 12.65, 2.95, 14.95, bridge: true),
  ];
  static const _rareUrnSites = [
    Point<double>(1.84, 3.0),
    Point<double>(4.75, 3.0),
    Point<double>(1.84, 5.7),
    Point<double>(4.75, 5.7),
    Point<double>(1.84, 8.44),
    Point<double>(4.75, 8.44),
  ];

  List<LiteSecretRelic> secretRelics([LiteCoopFighter? fighter]) {
    final owned = _secretRelics[fighter?.account ?? ''];
    return [
      for (final relic in LiteSecretRelic.values)
        if (owned?.contains(relic) ?? false) relic,
    ];
  }

  bool hasSecretRelic(LiteSecretRelic relic, [LiteCoopFighter? fighter]) =>
      _secretRelics[fighter?.account ?? '']?.contains(relic) ?? false;

  bool stillnessRingInvisible(int actorId) {
    final idle = _idleFor[actorId] ?? 0;
    if (idle < LiteEyeRelicUpgrade.stillnessRing._upgraded) return false;
    final fighter = _coopFighterById(actorId);
    if (idle < stillnessRingDelay(fighter)) return false;
    return (actorId == 0 && !hostDown ||
            fighter != null && fighter.connected && fighter.hp > 0) &&
        hasSecretRelic(LiteSecretRelic.stillnessRing, fighter);
  }

  Map<String, List<String>> get _secretRelicFrame => {
    for (final entry in _secretRelics.entries)
      entry.key: [
        for (final type in LiteSecretRelic.values)
          if (entry.value.contains(type)) type.name,
      ],
  };

  void _restoreSecretRelics(Object? raw) {
    if (raw is! Map) return;
    for (final account in [
      '',
      ...coopFighters.map((fighter) => fighter.account),
    ]) {
      final saved = raw[account];
      if (saved is! List) continue;
      final owned = LiteSecretRelic.values
          .where((relic) => saved.contains(relic.name))
          .toSet();
      if (owned.isNotEmpty) _secretRelics[account] = owned;
    }
  }

  bool get _keepsAuthoredSecret =>
      !inSecretAct && !usesSeed67Map && _legacyHasSecretRoom;

  String get _addedSecretGateKey => 'sala-segreta-generata:$inputArena';

  bool get _hasAuthoredSecretGate =>
      _keepsAuthoredSecret ||
      (secretRoomRevealed && hiddenTreasureRoute == null &&
        !achievements.contains(_addedSecretGateKey));

  bool get _canonicalGoblinSecret =>
      _hasAuthoredSecretGate && !inSecretAct &&
      !inActTwo && !inThirdAct && stage >= 6 && stage < 12;

  bool get _canonicalBaghestSecret =>
      _hasAuthoredSecretGate && !inSecretAct &&
      !usesSubArena && stage >= 6 && biome == LiteBiome.dungeon;

  bool get _canAddHiddenTreasure =>
      usesSuspendedFloor && hasSecretRoom &&
      !_canonicalGoblinSecret && !_canonicalBaghestSecret;

  _LiteAttachedSecret? _findAttachedSecret() {
    final authored = usesExpandedSecretFloor
        ? LiteSecretAct.floors[secretDepth - 1]
        : null;
    final base = authored?.platforms ?? _baseSuspendedPlatforms;
    final origin = authored?.arrival ?? _floorSpawn;
    final approach = _expandedSecretLayout?._entryApproach ?? const [];
    final connected = <LiteFloorPlatform>{
      ...base.where((pad) => pad.contains(origin)),
    };
    final frontier = connected.toList();
    for (var i = 0; i < frontier.length; i++) {
      final from = frontier[i];
      for (final pad in base) {
        if (connected.contains(pad)) continue;
        final x = min(from.right, pad.right) - max(from.left, pad.left);
        final y = min(from.bottom, pad.bottom) - max(from.top, pad.top);
        if (x >= 0 && y >= 1 || y >= 0 && x >= 1) {
          connected.add(pad);
          frontier.add(pad);
        }
      }
    }

    bool overlaps(LiteFloorPlatform a, LiteFloorPlatform b) =>
        a.left < b.right && a.right > b.left &&
        a.top < b.bottom && a.bottom > b.top;

    final candidates = <_LiteAttachedSecret>[];
    const halfWidth = _LiteAttachedSecret.width / 2;
    const halfDepth = _LiteAttachedSecret.depth / 2;
    const gap = _LiteAttachedSecret.gap;
    for (final donor in frontier) {
      if (donor.bridge || donor.sector == LiteMapSector.uscita) continue;
      for (final fraction in const [.25, .50, .75]) {
        final x = donor.left + (donor.right - donor.left) * fraction;
        final y = donor.top + (donor.bottom - donor.top) * fraction;
        final sites = [
          if (donor.right - donor.left >= 4) ...[
            _LiteAttachedSecret(x - halfWidth, donor.top - gap - 2 * halfDepth, _LiteSecretSide.north),
            _LiteAttachedSecret(x - halfWidth, donor.bottom + gap, _LiteSecretSide.south),
          ],
          if (donor.bottom - donor.top >= 4) ...[
            _LiteAttachedSecret(donor.left - gap - 2 * halfWidth, y - halfDepth, _LiteSecretSide.west),
            _LiteAttachedSecret(donor.right + gap, y - halfDepth, _LiteSecretSide.east),
          ],
        ];
        for (final site in sites) {
          if (!site.fits(
                width,
                authored == null ? height : LiteSecretAct._authoredHeight,
              ) ||
              approach.any(
                (pad) =>
                    overlaps(pad, site.chamber) || overlaps(pad, site.bridge),
              ) ||
              base.any(
                (pad) =>
                    overlaps(pad, site.chamber) ||
                    pad != donor && overlaps(pad, site.bridge),
              )) {
            continue;
          }
          final entry = switch (site.side) {
            _LiteSecretSide.north => Point(x, donor.top + .8),
            _LiteSecretSide.south => Point(x, donor.bottom - .8),
            _LiteSecretSide.west => Point(donor.left + .8, y),
            _LiteSecretSide.east => Point(donor.right - .8, y),
          };
          if (!_blockedAt(entry.x, entry.y, .52, ignoreBreakable: true) &&
              !obstacles.any((wall) =>
                  !wall.breakable &&
                  (wall.center.distanceTo(entry) < 1.65 ||
                      wall._intersects(site.center.x, site.center.y, 1)))) {
            candidates.add(site);
          }
        }
      }
    }
    if (candidates.isEmpty) return null;
    final placement = _LiteRandom(_hiddenTreasureSeed ^ 0x7f31)..nextDouble();
    return candidates[placement.nextInt(candidates.length)];
  }

  LiteHiddenTreasureRoute? get hiddenTreasureRoute => switch (_hiddenTreasure) {
    (final arena, final route, _, _)
        when arena == inputArena && usesSuspendedFloor =>
      route,
    _ => null,
  };

  bool get hiddenTreasureRare =>
      hiddenTreasureRoute != null && _hiddenTreasure!.$4;

  /// Physical outline of this floor's secret, independent of discovery and gear.
  LiteFloorPlatform? get secretRoomChamber {
    if (hiddenTreasureRoute case final route?) return _treasureChamber(route);
    final gate = obstacles.where((wall) => wall.secretGate).firstOrNull;
    if (gate != null) {
      return LiteFloorPlatform(
        LiteMapSector.tesoro,
        gate.left,
        gate.top - 3.6,
        gate.left + gate.width,
        gate.top,
      );
    }
    if (!secretRoomRevealed || !hasSecretRoom) return null;
    final corner = floorPoint(const Point<double>(3.6, 0));
    return LiteFloorPlatform(
      LiteMapSector.tesoro, corner.x, corner.y, corner.x + 3.8, corner.y + 3.6,
    );
  }

  LiteFloorPlatform _treasureChamber(LiteHiddenTreasureRoute route) =>
      _attachedSecret?.chamber ??
      (hiddenTreasureRare ? _rareTreasureChamber : route.chamber);

  int _secretRadarRoll(int ownerId) {
    final roll = _LiteRandom(seed ^ (ownerId * 7247) ^ 0x6a8b)
      ..nextDouble()
      ..nextDouble();
    return 4 + roll.nextInt(3);
  }

  void _grantSecretRadar(LiteRestLoadout kit, int ownerId) {
    kit._secretRadar = _LiteSecretRadar(_secretRadarRoll(ownerId));
    _recordRadarChamber(kit, ownerId);
  }

  void _refreshSecretRadar({bool legacyOnly = false}) {
    _recordRadarChamber(supply, 0, legacyOnly: legacyOnly);
    for (final fighter in coopFighters) {
      _recordRadarChamber(fighter.supply, fighter.id, legacyOnly: legacyOnly);
    }
  }

  void _recordRadarChamber(
    LiteRestLoadout kit,
    int ownerId, {
    bool legacyOnly = false,
  }) {
    final radar = kit._secretRadar;
    if (radar == null) return;
    if (radar.limit == 0) {
      radar.limit = _secretRadarRoll(ownerId);
    } else if (legacyOnly) {
      return;
    }
    if (radar.remaining == 0 ||
        !hasSecretRoom ||
        finished ||
        secretRoomRevealed ||
        radar.revealedArenas.contains(inputArena) ||
        secretRoomChamber == null) {
      return;
    }
    radar.revealedArenas.add(inputArena);
  }

  LiteFloorPlatform? secretRadarChamber({
    LiteCoopFighter? fighter,
    bool nearby = false,
  }) {
    final radar = (fighter?.supply ?? supply)._secretRadar;
    if (radar == null ||
        !hasSecretRoom ||
        finished ||
        !canActAsFighter(fighter) ||
        fighter?.connected == false ||
        secretRoomRevealed ||
        !radar.revealedArenas.contains(inputArena)) {
      return null;
    }
    final chamber = secretRoomChamber;
    if (chamber == null || !nearby) return chamber;
    final at = fighter?.position ?? position;
    final nearest = Point<double>(
      at.x.clamp(chamber.left, chamber.right),
      at.y.clamp(chamber.top, chamber.bottom),
    );
    return LiteRun._distanceSquared(at, nearest) <= 36 ? chamber : null;
  }

  Point<double> _treasureChest(LiteHiddenTreasureRoute route) =>
      _attachedSecret?.center ??
      (hiddenTreasureRare ? const Point<double>(3.3, 5.9) : route.chest);

  List<LiteFloorPlatform> _treasureBridge(LiteHiddenTreasureRoute route) =>
      _attachedSecret == null
      ? hiddenTreasureRare ? _rareTreasureBridge : route.bridge
      : [_attachedSecret!.bridge];

  int get _hiddenTreasureSeed =>
      seed ^
      ((stage + 1) * 76483) ^
      ((actRoom + 1) * 10243) ^
      ((thirdRoom + 1) * 17519) ^
      ((realm?.index ?? 0) * 7469) ^
      (secretDepth * 47623);

  ({LiteHiddenTreasureRoute route, bool combat, bool rare})?
  _planHiddenTreasure() {
    if (!_canAddHiddenTreasure) return null;
    final routeSeed = _hiddenTreasureSeed;
    final rng = _LiteRandom(routeSeed)..nextDouble();
    final rareRoll = _LiteRandom(routeSeed ^ 0x918E7)..nextDouble();
    final rare = rareRoll.nextInt(100) < 9;
    final ordinary = rare
        ? LiteHiddenTreasureRoute.loggia
        : LiteHiddenTreasureRoute._ordinary[
            rng.nextInt(LiteHiddenTreasureRoute._ordinary.length)
          ];
    final combat = !rare && rng.nextInt(2) == 0;
    final route = _keepsAuthoredSecret && biome == LiteBiome.postea && combat &&
            !achievements.contains(LiteMegaPolloCombat.defeatKey)
        ? LiteHiddenTreasureRoute.officina
        : ordinary;
    return (route: route, combat: combat, rare: rare);
  }

  bool _placeHiddenTreasure() {
    final plan = _planHiddenTreasure();
    if (plan == null) return false;
    _attachedSecret = _keepsAuthoredSecret ? null : _findAttachedSecret();
    if (!_keepsAuthoredSecret && _attachedSecret == null) return false;
    _hiddenTreasure = (inputArena, plan.route, plan.combat, plan.rare);
    _hiddenChallenge.restore(null);
    return true;
  }

  void _restoreHiddenTreasure(Object? raw) {
    _hiddenTreasure = null;
    _attachedSecret = null;
    if (raw is! List ||
        (raw.length < 2 || raw.length > 5) ||
        raw.first != inputArena ||
        !_canAddHiddenTreasure) {
      return;
    }
    final route = LiteHiddenTreasureRoute.values
        .where((value) => value.name == raw[1])
        .firstOrNull;
    if (route != null) {
      final rare = raw.length >= 4 &&
          raw[3] == true && route == LiteHiddenTreasureRoute.loggia;
      final combat = !rare && raw.length >= 3 && raw[2] == true;
      if (route == LiteHiddenTreasureRoute.officina &&
          (biome != LiteBiome.postea || !combat)) {
        return;
      }
      if (raw.length == 5) {
        final attached = _LiteAttachedSecret.read(raw[4]);
        if (attached == null || !attached.fits(width, height) ||
            route == LiteHiddenTreasureRoute.officina) {
          return;
        }
        _attachedSecret = attached;
      }
      _hiddenTreasure = (inputArena, route, combat, rare);
    }
  }

  List<LiteFloorPlatform> _includeHiddenTreasure(
    List<LiteFloorPlatform> base, {
    required bool visibleOnly,
  }) {
    final route = hiddenTreasureRoute;
    if (route == null || visibleOnly && !secretRoomRevealed) return base;
    _LiteHiddenTreasureTerrain create() => _LiteHiddenTreasureTerrain(
      base, _treasureBridge(route), _treasureChamber(route),
    );
    final attached = _attachedSecret;
    final _LiteHiddenTreasureTerrain terrain;
    if (attached != null) {
      terrain = attached.terrain[base] ??= create();
    } else {
      final cache = _treasureGeometry[base] ??= {};
      terrain = cache.putIfAbsent((route, hiddenTreasureRare), create);
    }
    return visibleOnly ? terrain.revealed : terrain.walkable;
  }

  /// Only the living player on a zolla can see its materialising surface.
  /// Camera view and collision remain independent of other players' positions.
  LiteFloorPlatform? hiddenTreasureSupportUnder(int actorId) {
    final route = hiddenTreasureRoute;
    if (route == null || _dashLandings.containsKey(actorId)) return null;
    final fighter = _coopFighterById(actorId);
    if (actorId != 0 && (fighter == null || !fighter.connected)) return null;
    if (!canActAsFighter(fighter)) return null;
    final at = fighter?.position ?? position;
    final support = _treasureBridge(route)
        .where((platform) => platform.contains(at))
        .firstOrNull;
    // A solid visible ledge takes precedence when a zolla overlaps it.
    if (support == null ||
        visibleSuspendedPlatforms.any((platform) => platform.contains(at)) ||
        _blockedAt(at.x, at.y, LiteRun._playerRadius, ignoreAmphorae: true)) {
      return null;
    }
    return support;
  }

  void _discoverHiddenTreasure() {
    final route = hiddenTreasureRoute;
    if (route == null || secretRoomRevealed) return;
    final chamber = _treasureChamber(route);
    bool reached(LiteCoopFighter? fighter) {
      if (fighter?.connected == false || !canActAsFighter(fighter)) {
        return false;
      }
      final at = fighter?.position ?? position;
      // Trigger only after entering the room. Passing over in a dash leaves it hidden.
      return !_dashLandings.containsKey(fighter?.id ?? 0) &&
          chamber._contains(at.x - .45, at.y - .45) &&
          chamber._contains(at.x + .45, at.y + .45);
    }

    final guest = coopFighters.where(reached).firstOrNull;
    final witness = reached(null) ? position : guest?.position;
    if (witness == null || !achievements.add(_secretRoomKey)) return;
    achievements.add('sala-segreta-scoperta');
    if (hiddenTreasureCombat) _beginHiddenChallenge(route, witness);
    final random = _LiteRandom(
      seed ^ ((stage + 1) * 28493) ^ ((actRoom + thirdRoom) * 73513) ^
          (secretDepth * 9211),
    );
    final rare = hiddenTreasureRare;
    final count = rare ? _rareUrnSites.length : 8 + random.nextInt(3);
    final width = chamber.right - chamber.left;
    final depth = chamber.bottom - chamber.top;
    final angleOffset = random.nextDouble() * 2 * pi;
    final lunarUrn = rare && random.nextInt(100) < 35
        ? random.nextInt(count)
        : null;
    for (var i = 0; i < count; i++) {
      final angle = angleOffset + i * 2 * pi / count;
      final at = rare
          ? _attachedSecret == null
              ? _rareUrnSites[i]
              : Point(
                  chamber.left + width * (i.isEven ? .21 : .79),
                  chamber.top + depth * (.20 + (i ~/ 2) * .30),
                )
          : _treasureChest(route) +
              Point(cos(angle) * width * .35, sin(angle) * depth * .35);
      if (hiddenTreasureCombat &&
          enemies.any(
            (enemy) =>
                _hiddenChallenge.guards.contains(enemy.id) &&
                enemy.position.distanceTo(at) <= enemy.kind.radius + .42,
          ))
        continue;
      final amount = rare
          ? 60 + random.nextInt(11)
          : random.nextInt(100) < 60
          ? 21 + random.nextInt(50)
          : 0;
      obstacles.add(
        LiteObstacle(
          at.x - .32,
          at.y - .28,
          .64,
          .56,
          breakable: true,
          hp: 12,
          amphoraObser: amount,
          amphoraLunar: i == lunarUrn,
        ),
      );
    }
    _mappedSectors |= 1 << LiteMapSector.tesoro.index;
    if (!hiddenTreasureCombat) {
      message = rare
          ? '${route.label} scoperta · Baule e sei anfore pregiate.'
          : '${route.label} scoperta · Baule e anfore.';
    }
  }
}
