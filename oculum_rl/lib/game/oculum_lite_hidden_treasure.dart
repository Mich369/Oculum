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

  bool get _canAddHiddenTreasure =>
      usesSuspendedFloor &&
      !inSecretAct &&
      hasSecretRoom &&
      // The Campo Goblin sigil and the Baghest altar keep their own rooms.
      !(!inActTwo && !inThirdAct && stage >= 6 && stage < 12) &&
      !(stage >= 6 && biome == LiteBiome.dungeon && !usesSubArena);

  LiteHiddenTreasureRoute? get hiddenTreasureRoute => switch (_hiddenTreasure) {
    (final arena, final route, _, _)
        when arena == inputArena && usesSuspendedFloor =>
      route,
    _ => null,
  };

  bool get hiddenTreasureRare =>
      hiddenTreasureRoute != null && _hiddenTreasure!.$4;

  LiteFloorPlatform _treasureChamber(LiteHiddenTreasureRoute route) =>
      hiddenTreasureRare ? _rareTreasureChamber : route.chamber;

  LiteFloorPlatform? secretRadarChamber({
    LiteCoopFighter? fighter,
    bool nearby = false,
  }) {
    final kit = fighter?.supply ?? supply;
    if (!kit.hasSecretRadar ||
        finished ||
        (fighter?.hp ?? hp) <= 0 ||
        fighter?.connected == false ||
        secretRoomRevealed ||
        restHub ||
        inSolarDungeon ||
        goblinCamp ||
        inDesertEye ||
        inBanditEscape) {
      return null;
    }
    final route = hiddenTreasureRoute;
    final LiteFloorPlatform chamber;
    if (route != null) {
      chamber = _treasureChamber(route);
    } else {
      final gate = obstacles.where((wall) => wall.secretGate).firstOrNull;
      if (gate == null) return null;
      final top = floorPoint(const Point<double>(0, 0)).y;
      chamber = LiteFloorPlatform(
        LiteMapSector.tesoro,
        gate.left,
        top,
        gate.left + gate.width,
        gate.top,
      );
    }
    if (!nearby) return chamber;
    final at = fighter?.position ?? position;
    final nearest = Point<double>(
      at.x.clamp(chamber.left, chamber.right),
      at.y.clamp(chamber.top, chamber.bottom),
    );
    return LiteRun._distanceSquared(at, nearest) <= 36 ? chamber : null;
  }

  Point<double> _treasureChest(LiteHiddenTreasureRoute route) =>
      hiddenTreasureRare
      ? const Point<double>(3.3, 5.9)
      : route.chest;

  List<LiteFloorPlatform> _treasureBridge(LiteHiddenTreasureRoute route) =>
      hiddenTreasureRare ? _rareTreasureBridge : route.bridge;

  bool _placeHiddenTreasure() {
    if (!_canAddHiddenTreasure) return false;
    final routeSeed =
        seed ^
        ((stage + 1) * 76483) ^
        ((actRoom + 1) * 10243) ^
        ((thirdRoom + 1) * 17519) ^
        ((realm?.index ?? 0) * 7469);
    final rng = _LiteRandom(routeSeed)..nextDouble();
    final rareRoll = _LiteRandom(routeSeed ^ 0x918E7)..nextDouble();
    final rare = rareRoll.nextInt(100) < 9;
    final ordinary = rare
        ? LiteHiddenTreasureRoute.loggia
        : LiteHiddenTreasureRoute._ordinary[
            rng.nextInt(LiteHiddenTreasureRoute._ordinary.length)
          ];
    final combat = !rare && rng.nextInt(2) == 0;
    final route = biome == LiteBiome.postea && combat &&
            !achievements.contains(LiteMegaPolloCombat.defeatKey)
        ? LiteHiddenTreasureRoute.officina
        : ordinary;
    _hiddenTreasure = (inputArena, route, combat, rare);
    _hiddenChallenge.restore(null);
    return true;
  }

  void _restoreHiddenTreasure(Object? raw) {
    _hiddenTreasure = null;
    if (raw is! List ||
        (raw.length < 2 || raw.length > 4) ||
        raw.first != inputArena ||
        !_canAddHiddenTreasure) {
      return;
    }
    final route = LiteHiddenTreasureRoute.values
        .where((value) => value.name == raw[1])
        .firstOrNull;
    if (route != null) {
      final rare = raw.length == 4 &&
          raw[3] == true && route == LiteHiddenTreasureRoute.loggia;
      final combat = !rare && raw.length >= 3 && raw[2] == true;
      if (route == LiteHiddenTreasureRoute.officina &&
          (biome != LiteBiome.postea || !combat)) {
        return;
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
    final cache = _treasureGeometry[base] ??= {};
    final terrain = cache.putIfAbsent(
      (route, hiddenTreasureRare),
      () => _LiteHiddenTreasureTerrain(
        base,
        _treasureBridge(route),
        _treasureChamber(route),
      ),
    );
    return visibleOnly ? terrain.revealed : terrain.walkable;
  }

  /// Only the living player on a zolla can see its materialising surface.
  /// Camera view and collision remain independent of other players' positions.
  LiteFloorPlatform? hiddenTreasureSupportUnder(int actorId) {
    final route = hiddenTreasureRoute;
    if (route == null || _dashLandings.containsKey(actorId)) return null;
    final fighter = _coopFighterById(actorId);
    final Point<double> at;
    if (actorId == 0) {
      if (hp <= 0) return null;
      at = position;
    } else {
      if (fighter == null || !fighter.connected || fighter.hp <= 0) return null;
      at = fighter.position;
    }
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
      if (fighter == null ? hostDown : !fighter.connected || fighter.hp <= 0) {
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
      seed ^ ((stage + 1) * 28493) ^ ((actRoom + thirdRoom) * 73513),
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
          ? _rareUrnSites[i]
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
