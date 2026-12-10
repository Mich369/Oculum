part of 'oculum_lite_run.dart';

enum LiteMapSector {
  ingresso,
  fianco,
  cuore,
  retro,
  uscita,
  tesoro,
  parkour,
  deviazione,
  varco,
  galleria,
  alaAlta,
  alaBassa,
  corteEst,
  annessoEst,
}

/// Solid area of a suspended floor. Rectangles can overlap at bridge seams.
class LiteFloorPlatform {
  const LiteFloorPlatform(
    this.sector,
    this.left,
    this.top,
    this.right,
    this.bottom, {
    this.bridge = false,
  });

  final LiteMapSector sector;
  final double left, top, right, bottom;
  final bool bridge;

  bool contains(Point<double> point) => _contains(point.x, point.y);

  bool _contains(double x, double y) =>
      x >= left && x <= right && y >= top && y <= bottom;
}

class LiteFloorRoom {
  const LiteFloorRoom(
    this.sector,
    this.label,
    this.left,
    this.top,
    this.right,
    this.bottom,
  );
  final LiteMapSector sector;
  final String label;
  final double left, top, right, bottom;
  bool contains(Point<double> at) =>
      at.x >= left && at.x < right && at.y >= top && at.y < bottom;
  Point<double> get center => Point((left + right) / 2, (top + bottom) / 2);
}

enum _LiteAreaDetour {
  campo('Camminamento della palizzata', Point(24.15, 39.85), [
    LiteFloorPlatform(LiteMapSector.deviazione, 21.3, 36.7, 24.9, 41.05),
    LiteFloorPlatform(
      LiteMapSector.deviazione,
      23.7,
      38.75,
      27.75,
      41.05,
      bridge: true,
    ),
    LiteFloorPlatform(
      LiteMapSector.deviazione,
      25.65,
      33.35,
      27.75,
      39.7,
      bridge: true,
    ),
  ]),
  foresta('Isole delle radici', Point(8.15, 19.2), [
    LiteFloorPlatform(LiteMapSector.deviazione, 11.35, 17.85, 17.0, 20.5),
    LiteFloorPlatform(LiteMapSector.deviazione, 6.8, 17.65, 10.15, 21),
    LiteFloorPlatform(
      LiteMapSector.deviazione,
      5.0,
      20.15,
      9.0,
      23.7,
      bridge: true,
    ),
  ]),
  dungeon('Cripta laterale', Point(12.45, 44.1), [
    LiteFloorPlatform(LiteMapSector.deviazione, 14.05, 36.7, 21.1, 43.4),
    LiteFloorPlatform(LiteMapSector.deviazione, 10.65, 41.0, 17.2, 46.0),
  ]),
  postea('Binario di servizio', Point(44.65, 15.75), [
    LiteFloorPlatform(
      LiteMapSector.deviazione,
      34.5,
      15.45,
      37.2,
      21.05,
      bridge: true,
    ),
    LiteFloorPlatform(
      LiteMapSector.deviazione,
      36.3,
      14.65,
      45.7,
      16.9,
      bridge: true,
    ),
    LiteFloorPlatform(LiteMapSector.deviazione, 42.65, 14.1, 47.4, 18.25),
  ]),
  deserto('Costole di vetro', Point(36.75, 36.4), [
    LiteFloorPlatform(LiteMapSector.deviazione, 33.5, 34.85, 39.7, 37.65),
    LiteFloorPlatform(LiteMapSector.deviazione, 38.5, 35.35, 41.6, 37.25),
  ]),
  orea('Giardini dei due soli', Point(14.8, 9.4), [
    LiteFloorPlatform(LiteMapSector.deviazione, 18.2, 12.3, 23.0, 17.65),
    LiteFloorPlatform(LiteMapSector.deviazione, 18.4, 8.2, 23.15, 10.7),
    LiteFloorPlatform(LiteMapSector.deviazione, 12.7, 7.35, 19.6, 11.75),
  ]),
  inferno('Balcone delle scorie', Point(46.45, 42.6), [
    LiteFloorPlatform(LiteMapSector.deviazione, 43.4, 35.8, 48.0, 39.4),
    LiteFloorPlatform(LiteMapSector.deviazione, 42.9, 40.9, 49.6, 44.9),
  ]),
  caramella('Crosta di zucchero filato', Point(8.95, 38.45), [
    LiteFloorPlatform(LiteMapSector.deviazione, 14.75, 34.8, 19.15, 40.0),
    LiteFloorPlatform(LiteMapSector.deviazione, 10.75, 37.45, 16.3, 40.35),
    LiteFloorPlatform(LiteMapSector.deviazione, 6.85, 34.95, 12.25, 41.05),
  ]),
  oblio('Sepolcri sospesi', Point(11.85, 13.6), [
    LiteFloorPlatform(
      LiteMapSector.deviazione,
      16.6,
      14.1,
      19.35,
      17.65,
      bridge: true,
    ),
    LiteFloorPlatform(LiteMapSector.deviazione, 9.9, 11.65, 17.3, 15.5),
  ]),
  sommerso('Altari di marea', Point(39.75, 45.3), [
    LiteFloorPlatform(LiteMapSector.deviazione, 39.8, 38.6, 44.4, 42.35),
    LiteFloorPlatform(LiteMapSector.deviazione, 37.9, 43.7, 42.95, 47.15),
  ]),
  nuvole('Piattaforme del cumulonembo', Point(55.95, 13.05), [
    LiteFloorPlatform(LiteMapSector.deviazione, 45.15, 14.2, 49.9, 17.65),
    LiteFloorPlatform(LiteMapSector.deviazione, 51.5, 11.35, 57.9, 15.25),
  ]);

  const _LiteAreaDetour(this.label, this.chest, this.platforms);

  final String label;
  final Point<double> chest;
  final List<LiteFloorPlatform> platforms;
}

enum LiteFloorSite { atrio, art, merchant, encounter, arena }

class _LiteCompassChamber {
  const _LiteCompassChamber(this.center, this.platform, this.causeway);

  final Point<double> center;
  final LiteFloorPlatform platform;
  final List<LiteFloorPlatform> causeway;

  factory _LiteCompassChamber.make(int index, bool deep) {
    // Every approach starts on an existing walkable platform. Alternate ends
    // are beyond the central hub, with room for combatants and the exit.
    final (
      Point<double> center,
      List<Point<double>> approach,
    ) = switch (index) {
      0 => (
        const Point(38.45, 7.15),
        const [Point(23, 18.7), Point(23, 8.5), Point(38.45, 8.5)],
      ),
      1 => (
        const Point(61.5, 7.45),
        const [
          Point(44, 18.9),
          Point(57, 18.9),
          Point(57, 8.5),
          Point(61.5, 8.5),
        ],
      ),
      2 => (
        Point(deep ? 98.85 : 67.4, 27),
        [const Point(47, 27), Point(deep ? 94.2 : 65, 27)],
      ),
      3 => (
        const Point(61.5, 46.55),
        const [
          Point(44, 35.1),
          Point(57, 35.1),
          Point(57, 45.5),
          Point(61.5, 45.5),
        ],
      ),
      4 => (
        const Point(39.2, 50.55),
        const [Point(23, 35.3), Point(23, 49.3), Point(39.2, 49.3)],
      ),
      5 => (
        const Point(8.15, 46.55),
        const [Point(16.7, 35.5), Point(8.15, 35.5), Point(8.15, 45.5)],
      ),
      6 => (
        const Point(8.15, 18.75),
        const [Point(17, 26.9), Point(8.15, 26.9), Point(8.15, 18.75)],
      ),
      _ => (
        const Point(8.15, 7.45),
        const [Point(16.7, 18.5), Point(8.15, 18.5), Point(8.15, 8.5)],
      ),
    };
    final reach = deep ? 7.15 : 6.55;
    final room = LiteFloorPlatform(
      LiteMapSector.uscita,
      center.x - reach,
      center.y - 6.25,
      center.x + reach,
      center.y + 6.25,
    );
    final causeway = <LiteFloorPlatform>[
      for (var i = 1; i < approach.length; i++)
        LiteFloorPlatform(
          LiteMapSector.varco,
          min(approach[i - 1].x, approach[i].x) - 1.65,
          min(approach[i - 1].y, approach[i].y) - 1.65,
          max(approach[i - 1].x, approach[i].x) + 1.65,
          max(approach[i - 1].y, approach[i].y) + 1.65,
          bridge: true,
        ),
    ];
    return _LiteCompassChamber(center, room, List.unmodifiable(causeway));
  }
}

typedef LiteFloorLandmark = ({
  LiteFloorSite site,
  String label,
  Point<double> position,
});

extension LiteFloorExploration on LiteRun {
  bool get usesSeed67Map =>
      _seed67Map && stage == 0 && !usesSubArena && !inSecretAct;

  static const _seed67Arrival = Point<double>(8, 24);
  static const _seed67Merchant = Point<double>(22, 21);
  static const _seed67ChamberCenter = Point<double>(74.5, 33.5);
  static const _seed67Portal = Point<double>(78, 33.5);
  static const _seed67Fight = LiteFloorPlatform(
    LiteMapSector.uscita,
    67.5,
    27,
    81.5,
    40,
  );

  static const _seed67Platforms = [
    // Narrow causeways connect the three otherwise distinct silhouettes.
    LiteFloorPlatform(LiteMapSector.varco, 23, 26, 34.5, 29, bridge: true),
    LiteFloorPlatform(LiteMapSector.varco, 58, 30, 69, 33, bridge: true),
    // The asymmetric shoulder leaves the lower opening of the n empty.
    LiteFloorPlatform(LiteMapSector.ingresso, 5, 12, 11, 40),
    LiteFloorPlatform(LiteMapSector.fianco, 10, 12, 20, 19),
    LiteFloorPlatform(LiteMapSector.fianco, 18, 14, 24, 21),
    LiteFloorPlatform(LiteMapSector.fianco, 19, 18, 25, 40),
    // The o has four ledges, stepped corners and a real hole in the middle.
    LiteFloorPlatform(LiteMapSector.cuore, 37, 12, 55, 18),
    LiteFloorPlatform(LiteMapSector.cuore, 34, 15, 40, 22),
    LiteFloorPlatform(LiteMapSector.cuore, 52, 15, 58, 22),
    LiteFloorPlatform(LiteMapSector.cuore, 32, 19, 38, 33),
    LiteFloorPlatform(LiteMapSector.cuore, 54, 19, 60, 33),
    LiteFloorPlatform(LiteMapSector.cuore, 34, 30, 40, 37),
    LiteFloorPlatform(LiteMapSector.cuore, 52, 30, 58, 37),
    LiteFloorPlatform(LiteMapSector.cuore, 37, 34, 55, 40),
    _seed67Fight,
  ];

  bool get _hasRoutedFloor =>
      (inSecretAct || explorationRoutes && suspendedRoutes) &&
      _routedFloorArena == inputArena;

  bool get _deepChamber =>
      !inSecretAct &&
      _hasRoutedFloor &&
      (inActTwo ||
          inThirdAct ||
          isVeyrthArena ||
          isFinalFloor ||
          _encounterBeforeCycle(stage) == LiteEncounter.boss);

  bool get usesExplorableFloor =>
      usesSeed67Map ||
      _hasRoutedFloor ||
      explorationRoutes &&
          !usesSubArena &&
          !isVeyrthArena &&
          !isFinalFloor &&
          _encounterBeforeCycle(stage) != LiteEncounter.boss;

  bool get _farBossChamber => _remoteBossChamber && _deepChamber;

  void _prepareRoutedFloor() {
    _compassChamberIndex = null;
    _remoteBossChamber = false;
    _explorationMerchantSite = null;
    if (inSecretAct) {
      _routedFloorArena = inputArena;
      _suspendedFloor = _regionalRoutes = true;
      _reachedChamber = false;
      _resetFloorWings();
      return;
    }
    _routedFloorArena = !usesSeed67Map && explorationRoutes && suspendedRoutes
        ? inputArena
        : null;
    _suspendedFloor = suspendedRoutes && usesExplorableFloor;
    _regionalRoutes = _hasRoutedFloor;
    _remoteBossChamber = _deepChamber;
    // Keep the confirmed first Ristoro route on the published Campo seed.
    if (compassChambers &&
        _expandedArea &&
        !usesSubArena &&
        !(seed == 2 && _startingBiome == LiteBiome.campo && stage <= 5)) {
      _compassChamberIndex = _chooseCompassChamber();
    }
    _reachedChamber = false;
    _resetFloorWings();
  }

  int? _chooseCompassChamber() {
    final preferred =
        (seed ^ (seed >> 5) ^ stage * 3 ^ actRoom * 5 ^ thirdRoom * 7) & 7;
    if (!_keepsAuthoredSecret ||
        isVeyrthArena || isFinalFloor || secretRoomRevealed) {
      return preferred;
    }
    final treasure = _planHiddenTreasure();
    if (treasure == null) return preferred;
    final hiddenRoom = treasure.rare
        ? LiteHiddenTreasures._rareTreasureChamber
        : treasure.route.chamber;
    bool overlapsRoom(LiteFloorPlatform pad) =>
        pad.left < hiddenRoom.right &&
        pad.right > hiddenRoom.left &&
        pad.top < hiddenRoom.bottom &&
        pad.bottom > hiddenRoom.top;

    // Keep the secret route separate from the visible boss room and its approach.
    final layouts = _compassLayouts[_deepChamber ? 1 : 0];
    for (var offset = 0; offset < layouts.length; offset++) {
      final index = (preferred + offset) % layouts.length;
      final layout = layouts[index];
      if (!overlapsRoom(layout.platform) && !layout.causeway.any(overlapsRoom)) {
        return index;
      }
    }
    return null;
  }

  Point<double> _bossHallPoint(Point<double> original) =>
      _compassChamber != null
      ? _compassChamber!.center +
            Point(.43 * (original.x - 27.65), .59 * (original.y - 11))
      : _deepChamber
      ? Point(
          40.8 + (_farBossChamber ? _farChamberOffset : 0) + .62 * original.x,
          17.4 + .87 * original.y,
        )
      : original;

  LiteObstacle _bossHallCover(
    double x,
    double y,
    double width,
    double height, {
    bool breakable = false,
  }) {
    final at = _bossHallPoint(Point(x, y));
    return LiteObstacle(
      at.x,
      at.y,
      _compassChamber != null
          ? width * .43
          : _deepChamber
          ? width * .62
          : width,
      _compassChamber != null
          ? height * .59
          : _deepChamber
          ? height * .87
          : height,
      breakable: breakable,
    );
  }

  bool get usesSuspendedFloor =>
      usesSeed67Map || _suspendedFloor && usesExplorableFloor;

  bool get _expandedArea => _regionalRoutes && _hasRoutedFloor;

  Point<double> floorPoint(Point<double> original) {
    if (!usesSeed67Map) {
      return usesSuspendedFloor
          ? original + const Point<double>(15, 16)
          : original;
    }
    // Move ordinary props and encounters from their authored lanes onto the
    // two stems and the far side of the loop, outside the main fight.
    final x = original.x;
    final y = original.y;
    if (x < 11.5) return Point(6.35 + .30 * x, 18 + .9 * y);
    if (x < 23) return Point(19.8 + .24 * (x - 11.5), 18 + .9 * y);
    return Point(54.9 + .30 * (x - 23), 19.5 + .52 * y);
  }

  bool get _northParkour => switch (_compassChamberIndex) {
    0 => false,
    4 => true,
    _ => ((seed ^ (stage * 827)) & 1) == 0,
  };

  static final _compassLayouts = [
    for (final deep in [false, true])
      List<_LiteCompassChamber>.generate(
        8,
        (index) => _LiteCompassChamber.make(index, deep),
      ),
  ];
  static final _compassGeometry =
      Expando<Map<_LiteCompassChamber, List<LiteFloorPlatform>>>();
  _LiteCompassChamber? get _compassChamber =>
      _expandedArea && !inSecretAct && _compassChamberIndex != null
      ? _compassLayouts[_deepChamber ? 1 : 0][_compassChamberIndex!]
      : null;

  Point<double> _placeByChamber(Point<double> original) =>
      _compassChamber == null
      ? original
      : original + _compassChamber!.center - _legacyChamberCenter;

  List<LiteFloorPlatform> _withCompassChamber(List<LiteFloorPlatform> base) {
    final chamber = _compassChamber;
    if (chamber == null) return base;
    final layouts = _compassGeometry[base] ??= {};
    return layouts.putIfAbsent(
      chamber,
      () => List.unmodifiable([
        chamber.platform,
        for (final platform in base)
          if (platform.sector == LiteMapSector.uscita)
            LiteFloorPlatform(
              LiteMapSector.galleria,
              platform.left,
              platform.top,
              platform.right,
              platform.bottom,
              bridge: platform.bridge,
            )
          else
            platform,
        ...chamber.causeway,
      ]),
    );
  }

  static const _arenaPlatform = LiteFloorPlatform(
    LiteMapSector.uscita,
    52.45,
    21.3,
    62.65,
    32.7,
  );

  static const _suspendedBase = [
    LiteFloorPlatform(LiteMapSector.cuore, 15.2, 16.3, 24.7, 37.6),
    LiteFloorPlatform(LiteMapSector.fianco, 25.3, 20.1, 38.9, 23.2),
    LiteFloorPlatform(LiteMapSector.ingresso, 25.3, 23.2, 38.9, 30.8),
    LiteFloorPlatform(LiteMapSector.retro, 25.3, 30.8, 38.9, 33.9),
    LiteFloorPlatform(LiteMapSector.uscita, 39.48, 16.45, 48.75, 37.55),
    LiteFloorPlatform(
      LiteMapSector.fianco,
      23.4,
      20.62,
      27,
      22.85,
      bridge: true,
    ),
    LiteFloorPlatform(
      LiteMapSector.retro,
      23.75,
      31.15,
      28,
      33.5,
      bridge: true,
    ),
    LiteFloorPlatform(
      LiteMapSector.fianco,
      37.5,
      20.82,
      40.6,
      22.75,
      bridge: true,
    ),
    LiteFloorPlatform(
      LiteMapSector.uscita,
      37.4,
      25.35,
      40.6,
      28.65,
      bridge: true,
    ),
    LiteFloorPlatform(
      LiteMapSector.retro,
      37.8,
      31.35,
      40.6,
      33.5,
      bridge: true,
    ),
    LiteFloorPlatform(
      LiteMapSector.uscita,
      47.9,
      25.5,
      52.9,
      28.5,
      bridge: true,
    ),
    _arenaPlatform,
    LiteFloorPlatform(LiteMapSector.tesoro, 2.5, 22.3, 12.4, 31.7),
    LiteFloorPlatform(
      LiteMapSector.tesoro,
      11.5,
      25.55,
      16.35,
      28.45,
      bridge: true,
    ),
  ];

  static const _southIslands = [
    LiteFloorPlatform(LiteMapSector.parkour, 28.65, 33.25, 34.3, 39),
    LiteFloorPlatform(LiteMapSector.parkour, 28.7, 40.75, 34.25, 44.85),
    LiteFloorPlatform(LiteMapSector.parkour, 24, 46.55, 38.75, 52.8),
  ];
  static final _southPlatforms = List<LiteFloorPlatform>.unmodifiable([
    ..._suspendedBase,
    ..._southIslands,
  ]);
  static final _northPlatforms = List<LiteFloorPlatform>.unmodifiable([
    ..._suspendedBase,
    for (final p in _southIslands)
      LiteFloorPlatform(p.sector, p.left, 54 - p.bottom, p.right, 54 - p.top),
  ]);

  static const _upperCatwalk = [
    LiteFloorPlatform(
      LiteMapSector.fianco,
      33.4,
      17.75,
      36.2,
      21.45,
      bridge: true,
    ),
    LiteFloorPlatform(
      LiteMapSector.fianco,
      35.2,
      17.55,
      41.6,
      19.65,
      bridge: true,
    ),
  ];
  static const _upperTerrace = [
    LiteFloorPlatform(LiteMapSector.fianco, 21.6, 17.55, 28.0, 19.85),
    LiteFloorPlatform(LiteMapSector.fianco, 30.1, 18.05, 33.15, 21.65),
  ];
  static const _treasureLoop = [
    LiteFloorPlatform(
      LiteMapSector.tesoro,
      10.5,
      23.05,
      16.9,
      24.95,
      bridge: true,
    ),
  ];
  static const _bossHall = LiteFloorPlatform(
    LiteMapSector.uscita,
    39.48,
    16.45,
    62.65,
    37.55,
  );

  static const _farChamberOffset = 40.0;
  static final _farHall = LiteFloorPlatform(
    LiteMapSector.uscita,
    _bossHall.left + _farChamberOffset,
    _bossHall.top,
    _bossHall.right + _farChamberOffset,
    _bossHall.bottom,
  );

  static List<LiteFloorPlatform> _flipRoute(
    List<LiteFloorPlatform> platforms,
  ) => [
    for (final platform in platforms)
      LiteFloorPlatform(
        LiteMapSector.retro,
        platform.left,
        54 - platform.bottom,
        platform.right,
        54 - platform.top,
        bridge: platform.bridge,
      ),
  ];

  static final _routeBranches = <List<LiteFloorPlatform>>[
    const [],
    _upperCatwalk,
    _flipRoute(_upperCatwalk),
    _upperTerrace,
    _flipRoute(_upperTerrace),
    _treasureLoop,
  ];
  static final _routedPlatforms = [
    for (final base in [_southPlatforms, _northPlatforms])
      [
        for (final branch in _routeBranches)
          [
            List<LiteFloorPlatform>.unmodifiable([...base, ...branch]),
            List<LiteFloorPlatform>.unmodifiable([
              ...base,
              ...branch,
              _bossHall,
            ]),
          ],
      ],
  ];

  _LiteAreaDetour? get _areaDetour {
    if (!_expandedArea) return null;
    return switch ((thirdEncounter?.region, realm, biome)) {
      (LiteThirdRegion.oblio, _, _) => _LiteAreaDetour.oblio,
      (LiteThirdRegion.sommerso, _, _) => _LiteAreaDetour.sommerso,
      (LiteThirdRegion.nuvole, _, _) => _LiteAreaDetour.nuvole,
      (_, LiteRealm.inferno, _) => _LiteAreaDetour.inferno,
      (_, LiteRealm.caramella, _) => _LiteAreaDetour.caramella,
      (_, LiteRealm.postea, _) ||
      (_, _, LiteBiome.postea) => _LiteAreaDetour.postea,
      (_, _, LiteBiome.campo) => _LiteAreaDetour.campo,
      (_, _, LiteBiome.foresta) => _LiteAreaDetour.foresta,
      (_, _, LiteBiome.dungeon) => _LiteAreaDetour.dungeon,
      (_, _, LiteBiome.deserto) => _LiteAreaDetour.deserto,
      (_, _, LiteBiome.orea) => _LiteAreaDetour.orea,
    };
  }

  static const _exitFork = [
    LiteFloorPlatform(LiteMapSector.varco, 61.35, 22.4, 66.1, 31.6),
    LiteFloorPlatform(
      LiteMapSector.varco,
      63.7,
      17.35,
      66.0,
      24.6,
      bridge: true,
    ),
    LiteFloorPlatform(
      LiteMapSector.varco,
      65.0,
      16.9,
      75.4,
      19.4,
      bridge: true,
    ),
    LiteFloorPlatform(
      LiteMapSector.varco,
      73.3,
      18.72,
      75.55,
      23.75,
      bridge: true,
    ),
    LiteFloorPlatform(
      LiteMapSector.varco,
      63.7,
      29.4,
      66.0,
      36.65,
      bridge: true,
    ),
    LiteFloorPlatform(
      LiteMapSector.varco,
      65.0,
      34.6,
      75.4,
      37.1,
      bridge: true,
    ),
    LiteFloorPlatform(
      LiteMapSector.varco,
      73.3,
      30.25,
      75.55,
      35.28,
      bridge: true,
    ),
    LiteFloorPlatform(LiteMapSector.varco, 67.55, 25.45, 70.85, 28.55),
    LiteFloorPlatform(LiteMapSector.varco, 72.95, 20.4, 82.6, 33.6),
  ];

  static const _northGallery = [
    LiteFloorPlatform(
      LiteMapSector.galleria,
      47.95,
      17.4,
      51.65,
      19.65,
      bridge: true,
    ),
    LiteFloorPlatform(LiteMapSector.galleria, 50.5, 15.6, 56.45, 20.4),
    LiteFloorPlatform(
      LiteMapSector.galleria,
      54.3,
      19.4,
      56.15,
      22.7,
      bridge: true,
    ),
  ];
  static final _southGallery = [
    for (final plate in _northGallery)
      LiteFloorPlatform(
        plate.sector,
        plate.left,
        54 - plate.bottom,
        plate.right,
        54 - plate.top,
        bridge: plate.bridge,
      ),
  ];

  static final _regionalGeometry = [
    for (final detour in _LiteAreaDetour.values)
      [
        for (final (index, side) in _routedPlatforms.indexed)
          [
            for (final branch in side)
              [
                for (final base in branch)
                  List<LiteFloorPlatform>.unmodifiable([
                    ...base,
                    ...detour.platforms,
                    ...(index == 0 ? _northGallery : _southGallery),
                    ..._exitFork,
                  ]),
              ],
          ],
      ],
  ];

  static final _farRegionalGeometry = [
    for (final region in _regionalGeometry)
      [
        for (final side in region)
          [
            for (final branch in side)
              List<LiteFloorPlatform>.unmodifiable([
                _farHall,
                for (final plate in branch[1])
                  if (plate.sector == LiteMapSector.uscita)
                    LiteFloorPlatform(
                      LiteMapSector.galleria,
                      plate.left,
                      plate.top,
                      plate.right,
                      plate.bottom,
                      bridge: plate.bridge,
                    )
                  else
                    plate,
              ]),
          ],
      ],
  ];

  int get _routeBranch =>
      (seed ^ (seed >> 7) ^ stage * 173 ^ actRoom * 67 ^ thirdRoom * 39) %
      _routeBranches.length;

  List<LiteFloorPlatform> get suspendedPlatforms =>
      _includeHiddenTreasure(_baseSuspendedPlatforms, visibleOnly: false);

  List<LiteFloorPlatform> get visibleSuspendedPlatforms =>
      _includeHiddenTreasure(_baseSuspendedPlatforms, visibleOnly: true);

  List<LiteFloorPlatform> get _baseSuspendedPlatforms {
    if (secretFloor case final floor?) return floor.platforms;
    if (usesSeed67Map) return _seed67Platforms;
    if (!usesSuspendedFloor) return const [];
    if (_hasRoutedFloor) {
      final detour = _areaDetour;
      if (_farBossChamber && detour != null) {
        return _includeThirdSideRoute(
          _withCompassChamber(
            _farRegionalGeometry[detour.index][_northParkour
                ? 1
                : 0][_routeBranch],
          ),
        );
      }
      final geometry = detour == null
          ? _routedPlatforms
          : _regionalGeometry[detour.index];
      return _withCompassChamber(
        _includePosteaOrganization(
          _includeFloorWings(
            geometry[_northParkour ? 1 : 0][_routeBranch][_deepChamber ? 1 : 0],
          ),
        ),
      );
    }
    return _northParkour ? _northPlatforms : _southPlatforms;
  }

  static const _southCrossings = [
    (Point<double>(31.25, 37.8), Point<double>(31.25, 41.75)),
    (Point<double>(31.25, 44.15), Point<double>(31.25, 47.55)),
  ];
  static const _northCrossings = [
    (Point<double>(31.25, 16.2), Point<double>(31.25, 12.25)),
    (Point<double>(31.25, 9.85), Point<double>(31.25, 6.45)),
  ];

  List<(Point<double>, Point<double>)> get suspendedCrossings =>
      usesSeed67Map || inSecretAct || !usesSuspendedFloor
      ? const []
      : _northParkour
      ? _northCrossings
      : _southCrossings;

  List<Point<double>> get suspendedChestSites =>
      usesSeed67Map
      ? const [Point(46, 15), Point(46, 37)]
      : secretFloor?._chestSites ??
      (!usesSuspendedFloor
          ? const []
          : [
              _areaDetour?.chest ?? const Point<double>(7, 27),
              Point<double>(31.25, _northParkour ? 4.2 : 49.8),
              if (_thirdSideRoute case final route?) route.chest,
            ]);

  List<Point<double>> get suspendedTrapSites =>
      usesSeed67Map
      ? const [Point(35, 32), Point(57, 22)]
      : secretFloor?._trapSites ??
      (!usesSuspendedFloor
          ? const []
          : [
              const Point<double>(10.9, 27),
              Point<double>(29, _northParkour ? 5.1 : 48.9),
              Point<double>(45.1, _northParkour ? 24.7 : 29.3),
            ]);

  bool _supportedBySuspendedFloor(double x, double y, double radius) {
    final platforms = suspendedPlatforms;
    final left = x - radius;
    final top = y - radius;
    final right = x + radius;
    final bottom = y + radius;
    final diagonal = radius * .7071067811865476;
    const allSamples = (1 << 9) - 1;
    var coveredSamples = 0;
    for (final platform in platforms) {
      if (platform.left > right ||
          platform.right < left ||
          platform.top > bottom ||
          platform.bottom < top) {
        continue;
      }
      if (platform.left <= left &&
          platform.right >= right &&
          platform.top <= top &&
          platform.bottom >= bottom) {
        return true;
      }
      // At a bridge seam different slabs can support the same fighter.
      // Collect the very same nine support points in a single slab scan.
      final inside = platform._contains;
      coveredSamples |=
          (inside(x, y) ? 1 << 0 : 0) |
          (inside(left, y) ? 1 << 1 : 0) |
          (inside(right, y) ? 1 << 2 : 0) |
          (inside(x, top) ? 1 << 3 : 0) |
          (inside(x, bottom) ? 1 << 4 : 0) |
          (inside(x - diagonal, y - diagonal) ? 1 << 5 : 0) |
          (inside(x + diagonal, y - diagonal) ? 1 << 6 : 0) |
          (inside(x - diagonal, y + diagonal) ? 1 << 7 : 0) |
          (inside(x + diagonal, y + diagonal) ? 1 << 8 : 0);
      if (coveredSamples == allSamples) return true;
    }
    return false;
  }

  LiteMapSector? floorSectorAt(Point<double> point) => usesSuspendedFloor
      ? suspendedPlatforms
            .where((platform) => platform.contains(point))
            .firstOrNull
            ?.sector
      : floorRooms.where((room) => room.contains(point)).firstOrNull?.sector;

  static const _atrium = LiteFloorRoom(
    LiteMapSector.ingresso,
    'Atrio',
    11,
    7.2,
    21.5,
    14.8,
  );
  static const _explorationStart = Point<double>(16.25, 11);
  static const _artPoint = Point<double>(13.5, 10);
  static const _merchantPoint = Point<double>(19, 10);
  static const _encounterPoint = Point<double>(5.2, 11);

  bool inExplorationAtrium(Point<double> at) => inSecretAct
      ? _inSecretAtrium(at)
      : usesSeed67Map
      ? at.x >= 5 && at.x <= 11 && at.y >= 20 && at.y <= 30
      : usesExplorableFloor &&
            !bossRushActive &&
            _atrium.contains(
              usesSuspendedFloor ? at - const Point<double>(15, 16) : at,
            );

  LiteRestStation get explorationMerchant {
    if (stage == 0) {
      final landmark = switch (seed) {
        251 => LiteRestStation.forge,
        72241 => LiteRestStation.merchant,
        41119 => LiteRestStation.seer,
        60803 => LiteRestStation.tavern,
        _ => null,
      };
      if (landmark != null && biome == LiteBiome.startingZone(seed)) {
        return landmark;
      }
    }
    if (_ambientRelicMerchantAvailable) return LiteRestStation.relics;
    const merchants = [
      LiteRestStation.forge,
      LiteRestStation.merchant,
      LiteRestStation.seer,
      LiteRestStation.tavern,
    ];
    return merchants[(seed ^ (stage * 101)) % merchants.length];
  }

  List<LiteRestStation> get explorationStations => usesExplorableFloor
      ? [
          LiteRestStation.art,
          explorationMerchant,
          if (thirdMarket case (final station, _, _)
              when station != explorationMerchant)
            station,
        ]
      : const [];

  Point<double> restStationPoint(LiteRestStation station) {
    if (patalpaStationReplaced(station)) return _patalpaBackupCounter;
    if (inSecretAct) return _secretMarketPlace(station);
    if (thirdMarket case (final booth, final at, _) when booth == station) return at;
    if (usesSeed67Map) {
      return station == LiteRestStation.art
          ? const Point(8, 17)
          : _seed67Merchant;
    }
    if (_explorationMerchantSite case (final arena, final at)
        when arena == inputArena && station == explorationMerchant) {
      return at;
    }
    if (_hasRoutedFloor) {
      final north = (station == LiteRestStation.art) == _routeBranch.isEven;
      return north ? const Point(17.3, 21.2) : const Point(21.15, 35.3);
    }
    if (!usesExplorableFloor) return station.position;
    return floorPoint(
      station == LiteRestStation.art ? _artPoint : _merchantPoint,
    );
  }

  void _placeDistantExplorationMerchant() {
    if (!usesSuspendedFloor || !_expandedArea || _deepChamber || usesSubArena ||
        (seed == 2 && _startingBiome == LiteBiome.campo && stage <= 5)) {
      return;
    }
    // Stay on the west terrace. The chests and the trap keep their own space.
    const shop = Point<double>(4.5, 29.4);
    if (_blocked(shop, 1.1) ||
        suspendedChestSites.any((chest) => chest.distanceTo(shop) < 3)) {
      return;
    }
    final hazards = [
      for (final (index, spot) in suspendedTrapSites.indexed)
        (spot, _floorTrap(index, spot).radius + .12),
      if (desertEyePosition case final eye?) (eye, 1.02),
      for (final chest in suspendedChestSites) (chest, 1.42),
    ];
    for (final bridgeY in const [21.9, 32.1]) {
      final route = [
        _floorSpawn,
        Point(_floorSpawn.x, bridgeY),
        Point(17.8, bridgeY),
        const Point(17.8, 26.14),
        const Point(11.65, 26.14),
        const Point(11.65, 29.4),
        shop,
      ];
      // These lanes are axis-aligned, so collision clearance works both ways.
      if (_isMerchantRouteClear(route, hazards)) {
        _explorationMerchantSite = (inputArena, shop);
        return;
      }
    }
  }

  bool _isMerchantRouteClear(
    List<Point<double>> route,
    List<(Point<double>, double)> hazards,
  ) {
    for (var index = 1; index < route.length; index++) {
      final start = route[index - 1];
      final delta = route[index] - start;
      final samples = max(1, (delta.magnitude / .16).ceil());
      for (var sample = 0; sample <= samples; sample++) {
        final at = start + delta * (sample / samples);
        if (_blockedAt(
              at.x, at.y, LiteRun._playerRadius, ignoreAmphorae: true,
            ) ||
            hazards.any((hazard) => at.distanceTo(hazard.$1) < hazard.$2)) {
          return false;
        }
      }
    }
    return true;
  }

  Map<String, Object?> get _floorExplorationFrame => {
    if (hiddenTreasureRoute case final route?) ...{
      'hiddenTreasure': [
        inputArena,
        route.name,
        hiddenTreasureCombat,
        if (hiddenTreasureRare || _attachedSecret != null) hiddenTreasureRare,
        if (_attachedSecret case final site?) site.frame,
      ],
      if (hiddenTreasureCombat && secretRoomRevealed)
        'hiddenTreasureChallenge': _hiddenChallenge.frame,
    },
    if (_explorationMerchantSite case (final arena, final at)
        when arena == inputArena)
      'explorationMerchantSite': [arena, _savePoint(at)],
    if (_patalpaLostStation case (final arena, final station)
        when arena == inputArena)
      'patalpaService': [arena, station.name],
    if (hasSecretRoom &&
        hiddenTreasureRoute == null &&
        !secretRoomRevealed &&
        !obstacles.any((wall) => wall.secretGate))
      'secretRoomSuppressed': true,
    if (fieldEvent case final event?) 'fieldEvent': event._frame,
    if (_briganteTrapArena == inputArena && _briganteTrapRooms.isNotEmpty) ...{
      'briganteTrapArena': _briganteTrapArena,
      'briganteTrapRooms': [
        for (final (actor, room) in _briganteTrapRooms) [actor, room.name],
      ],
    },
  };

  void _restoreFloorExploration(Map<String, Object?> frame) {
    _restoreHiddenTreasure(frame['hiddenTreasure']);
    if (hiddenTreasureCombat) {
      _hiddenChallenge.restore(frame['hiddenTreasureChallenge']);
    }
    _restoreExplorationMerchantSite(frame['explorationMerchantSite']);
    _restorePatalpaService(frame['patalpaService']);
    _fieldEvent = LiteFieldEvent._read(frame['fieldEvent'], inputArena);
    _restoreBriganteTrapRooms(frame);
  }

  void _restoreExplorationMerchantSite(Object? value) {
    _explorationMerchantSite = null;
    if (!usesSuspendedFloor || !_expandedArea || _deepChamber) return;
    if (value case [final String arena, [final num x, final num y]]
        when arena == inputArena && x.isFinite && y.isFinite &&
            _supportedBySuspendedFloor(x.toDouble(), y.toDouble(), 1.1)) {
      _explorationMerchantSite = (arena, Point(x.toDouble(), y.toDouble()));
    }
  }

  String get _atriumLabel => switch (biome) {
    LiteBiome.campo => 'Atrio della Brace',
    LiteBiome.foresta => 'Radice quieta',
    LiteBiome.dungeon => 'Atrio delle lampade',
    LiteBiome.postea => 'Atrio isolato',
    LiteBiome.deserto => 'Lastra asciutta',
    LiteBiome.orea => 'Conca dei due soli',
  };

  Point<double> get _explorationCachePoint => floorPoint(
    biome == LiteBiome.deserto ? const Point(5.2, 14) : _encounterPoint,
  );

  String get _explorationEncounterLabel => switch (biome) {
    LiteBiome.campo => 'Rifornimenti della palizzata',
    LiteBiome.foresta => 'Scorta tra le radici',
    LiteBiome.dungeon => 'Nicchia delle offerte',
    LiteBiome.postea => liteResertchWorkshopLabel,
    LiteBiome.deserto => 'Scorta della scarpata',
    LiteBiome.orea => 'Scorta delle colline lilla',
  };

  List<LiteFloorLandmark> get explorationLandmarks => inSecretAct
      ? [
          (
            site: LiteFloorSite.atrio,
            label: 'Approdo',
            position: secretFloorArrival,
          ),
          for (final station in restStations)
            (
              site: station == LiteRestStation.art
                  ? LiteFloorSite.art
                  : LiteFloorSite.merchant,
              label: restStationName(station),
              position: restStationPoint(station),
            ),
          (
            site: LiteFloorSite.arena,
            label: secretFloor!.label,
            position: portalPosition,
          ),
        ]
      : usesExplorableFloor
      ? [
          (
            site: LiteFloorSite.atrio,
            label: _atriumLabel,
            position: _floorSpawn,
          ),
          (
            site: LiteFloorSite.art,
            label: restStationName(LiteRestStation.art),
            position: restStationPoint(LiteRestStation.art),
          ),
          (
            site: LiteFloorSite.merchant,
            label: restStationName(explorationMerchant),
            position: restStationPoint(explorationMerchant),
          ),
          if (thirdMarket case (final station, _, _)
              when station != explorationMerchant)
            (
              site: LiteFloorSite.merchant,
              label: restStationName(station),
              position: restStationPoint(station),
            ),
          (
            site: LiteFloorSite.encounter,
            label: _explorationEncounterLabel,
            position: _explorationCachePoint,
          ),
          (
            site: LiteFloorSite.arena,
            label: chamberTitle,
            position: chamberCenter,
          ),
          ..._floorWingLandmarks,
          if (_thirdSideRoute case final route?) ...[
            (
              site: LiteFloorSite.encounter,
              label: route.court.label,
              position: route.chest,
            ),
            (
              site: LiteFloorSite.atrio,
              label: route.lookoutLabel,
              position: route.lookout,
            ),
          ],
          ?_annexArenaLandmark,
          ?_posteaOrganizationLandmark,
        ]
      : const [];

  void _buildExplorationLayout() {
    // The two gates go around the chamber wall, then converge at its entrance.
    final narrowNorth = (seed ^ (stage * 827)).isOdd;
    final shift = usesSuspendedFloor
        ? const Point<double>(15, 16)
        : const Point<double>(0, 0);
    LiteObstacle wall(
      double x,
      double y,
      double width,
      double height, {
      bool breakable = false,
      bool atriumBarrier = false,
    }) => LiteObstacle(
      x + shift.x,
      y + shift.y,
      width,
      height,
      fixedMap: !breakable,
      breakable: breakable,
      atriumBarrier: atriumBarrier,
    );
    obstacles.addAll([
      wall(10.55, 6.8, .45, 8.4),
      if (_expandedArea) ...[
        wall(21.5, 6.8, .45, 2.5),
        wall(21.5, 9.3, .45, 3.4, breakable: true, atriumBarrier: true),
        wall(21.5, 12.7, .45, 2.5),
      ] else
        wall(21.5, 6.8, .45, 8.4),
      for (final y in const [6.8, 14.8]) ...[
        wall(11, y, 3.6, .4),
        wall(17.9, y, 3.6, .4),
      ],
      wall(24.7, 6.1, .56, 3),
      wall(24.7, 12.9, .56, 3),
      if (usesSuspendedFloor) ...[
        wall(13.65, narrowNorth ? 4.6 : 16.37, 1.45, .81, breakable: true),
        wall(19.2, narrowNorth ? 16.72 : 4.26, 1.6, .93, breakable: true),
        wall(-8.5, 7.05, 1.8, 1.25, breakable: true),
        wall(43.0, 6.7, 1.55, 1.9, breakable: true),
      ] else ...[
        wall(11.9, narrowNorth ? 3.1 : 17.0, 1.45, 1.5, breakable: true),
        wall(20.1, narrowNorth ? 17.4 : 2.6, 1.6, 1.75, breakable: true),
      ],
      wall(29.1, 5.5, 1.8, 1.2, breakable: true),
      wall(27.5, 16.2, 1.9, 1.25),
    ]);
  }

  void _stockExplorationCache() {
    loot.add(
      LiteLoot(
        _explorationCachePoint,
        LiteLootKind.obser,
        6 + ((seed ^ (stage * 19)) % 5),
      ),
    );
  }

  bool get _approachingBossHall =>
      _deepChamber && !hasMapped(LiteMapSector.uscita) && !bossRushActive;

  void _trackChamberApproach() {
    if ((!usesSeed67Map && !_expandedArea) || _reachedChamber || bossRushActive) {
      return;
    }
    final chamber = usesSeed67Map
        ? _seed67Fight
        : _compassChamber?.platform ??
              (_farBossChamber ? _farHall : _arenaPlatform);
    bool reached(Point<double> at) => chamber.contains(at);
    _reachedChamber =
        canActAsFighter() && reached(position) ||
        coopFighters.any(
          (fighter) =>
              fighter.connected &&
              canActAsFighter(fighter) &&
              reached(fighter.position),
        );
  }

  bool _waitingAtChamberDoor(LiteEnemy enemy) =>
      _expandedArea &&
      !_reachedChamber &&
      !bossRushActive &&
      enemy.chamberSeat != null &&
      (_compassChamber?.platform.contains(enemy.position) ??
          (_farBossChamber
              ? _farHall.contains(enemy.position)
              : enemy.position.x >= 49 && _bossHall.contains(enemy.position)));

  bool get _combatantsSheltered =>
      usesSeed67Map && !_reachedChamber ||
      _approachingBossHall ||
      usesExplorableFloor &&
          (!canActAsFighter() || inExplorationAtrium(position)) &&
          coopFighters.every(
            (fighter) =>
                !fighter.connected ||
                !canActAsFighter(fighter) ||
                inExplorationAtrium(fighter.position),
          );

  bool get hasFloorMap => _mappedFloor == inputArena;
  bool hasMapped(LiteMapSector room) =>
      (_mappedSectors & (1 << room.index)) != 0;
  int get mappedSectors => _mappedSectors;
  bool get mapShortcutOpen =>
      hasFloorMap &&
      mapHasShortcut &&
      !obstacles.any((wall) => wall.mapShortcut);
  bool get mapHasShortcut =>
      !usesSubArena &&
      !usesExplorableFloor &&
      biome == LiteBiome.dungeon &&
      !isVeyrthArena &&
      !isFinalFloor;
  bool get hasDrownedCrossing =>
      thirdEncounter?.region == LiteThirdRegion.sommerso;

  double get _mapForkX => 8.4 + (seed % 5) * .17;
  double get _mapNorth =>
      7.4 + ((seed + stage + actRoom + thirdRoom) % 4) * .46;
  double get _mapSouth => 14.8 + ((seed + stage + thirdRoom) % 3) * .44;
  double get _mapExitX => 24.4 + ((seed + stage * 3) % 4) * .32;

  List<LiteFloorRoom> get floorRooms {
    if (secretFloor case final floor?) {
      return [
        for (final (sector, label) in [
          (LiteMapSector.ingresso, 'Approdo'),
          (LiteMapSector.fianco, 'Passaggio alto'),
          (LiteMapSector.cuore, 'Camera centrale'),
          (LiteMapSector.retro, 'Passaggio basso'),
          (LiteMapSector.uscita, floor.label),
        ])
          if (floor.platforms.any((platform) => platform.sector == sector))
            _suspendedRoom(sector, label),
      ];
    }
    final (
      entry,
      upper,
      center,
      lower,
      exit,
    ) = switch (thirdEncounter?.region) {
      LiteThirdRegion.oblio => (
        'Soglia',
        'Cappelle',
        'Navata',
        'Cripte',
        'Passaggio',
      ),
      LiteThirdRegion.sommerso => (
        'Approdo',
        'Sentiero emerso',
        'Acque basse',
        'Altari sommersi',
        'Abside',
      ),
      LiteThirdRegion.nuvole => (
        'Pilone',
        'Passerella alta',
        'Terrazza',
        'Binari bassi',
        'Varco',
      ),
      _ => switch (realm) {
        LiteRealm.inferno => (
          'Soglia',
          'Galleria di scorie',
          'Faglia',
          'Terrazza di cenere',
          'Varco',
        ),
        LiteRealm.caramella => (
          'Sponda',
          'Costone di zucchero',
          'Piana dello sciroppo',
          'Lembi di crosta',
          'Varco',
        ),
        LiteRealm.postea => (
          'Ingresso',
          'Manutenzione',
          'Linea di montaggio',
          'Deposito',
          'Varco',
        ),
        null => switch (biome) {
          LiteBiome.campo => (
            'Bivio',
            'Sentiero del mercante',
            'Accampamento',
            'Fianco della palizzata',
            'Uscita',
          ),
          LiteBiome.foresta => (
            'Ingresso',
            'Sentiero dei rovi',
            'Radura',
            'Sentiero delle radici',
            'Uscita',
          ),
          LiteBiome.dungeon => (
            'Atrio',
            'Galleria alta',
            'Sala delle colonne',
            'Galleria bassa',
            'Uscita',
          ),
          LiteBiome.postea => (
            'Ingresso',
            'Manutenzione',
            'Fonderia',
            'Condotto basso',
            'Uscita',
          ),
          LiteBiome.deserto => (
            'Sponda',
            'Costone azzurro',
            'Sabbia cristallina',
            'Margine umido',
            'Uscita',
          ),
          LiteBiome.orea => (
            'Soglia',
            'Colline lilla',
            'Conca dei due soli',
            'Sentiero delle sfere',
            'Uscita',
          ),
        },
      },
    };
    if (usesSeed67Map) {
      return [
        _suspendedRoom(LiteMapSector.ingresso, _atriumLabel),
        _suspendedRoom(LiteMapSector.fianco, 'Passaggio'),
        _suspendedRoom(LiteMapSector.cuore, _explorationEncounterLabel),
        _suspendedRoom(LiteMapSector.uscita, '$chamberGrade · $chamberTitle'),
        _suspendedRoom(LiteMapSector.varco, 'Passerelle'),
      ];
    }
    if (usesSuspendedFloor) {
      return [
        for (final (sector, label) in [
          (LiteMapSector.ingresso, _atriumLabel),
          (LiteMapSector.fianco, upper),
          (LiteMapSector.cuore, _explorationEncounterLabel),
          (LiteMapSector.retro, lower),
          (LiteMapSector.uscita, '$chamberGrade · $chamberTitle'),
          (LiteMapSector.tesoro, 'Deposito sospeso'),
          (LiteMapSector.parkour, 'Isole dei salti'),
          if (_areaDetour case final detour?)
            (LiteMapSector.deviazione, detour.label),
          if (_expandedArea) ...[
            (LiteMapSector.varco, 'Bivio del varco'),
            (LiteMapSector.galleria, _chamberGalleryLabel),
          ],
          for (final (index, site) in _floorWingRooms.indexed)
            (site.sector, _floorWingName(index)),
          if (_thirdSideRoute case final route?)
            (_LiteThirdSideRoute.sector, route.label),
        ])
          _suspendedRoom(sector, label),
      ];
    }
    if (usesExplorableFloor) {
      return [
        LiteFloorRoom(
          LiteMapSector.ingresso,
          _atriumLabel,
          _atrium.left,
          _atrium.top,
          _atrium.right,
          _atrium.bottom,
        ),
        LiteFloorRoom(
          LiteMapSector.fianco,
          upper,
          0,
          0,
          _atrium.right,
          _atrium.top,
        ),
        LiteFloorRoom(
          LiteMapSector.cuore,
          _explorationEncounterLabel,
          0,
          _atrium.top,
          _atrium.left,
          _atrium.bottom,
        ),
        LiteFloorRoom(
          LiteMapSector.retro,
          lower,
          0,
          _atrium.bottom,
          _atrium.right,
          height,
        ),
        LiteFloorRoom(
          LiteMapSector.uscita,
          '$chamberGrade · $chamberTitle',
          _atrium.right,
          0,
          width,
          height,
        ),
      ];
    }
    return [
      LiteFloorRoom(LiteMapSector.ingresso, entry, 0, 0, _mapForkX, height),
      LiteFloorRoom(
        LiteMapSector.fianco,
        upper,
        _mapForkX,
        0,
        _mapExitX,
        _mapNorth,
      ),
      LiteFloorRoom(
        LiteMapSector.cuore,
        center,
        _mapForkX,
        _mapNorth,
        _mapExitX,
        _mapSouth,
      ),
      LiteFloorRoom(
        LiteMapSector.retro,
        lower,
        _mapForkX,
        _mapSouth,
        _mapExitX,
        height,
      ),
      LiteFloorRoom(
        LiteMapSector.uscita,
        hasChamber ? '$chamberGrade · $chamberTitle' : exit,
        _mapExitX,
        0,
        width,
        height,
      ),
    ];
  }

  String get _chamberGalleryLabel => switch (biome) {
    LiteBiome.campo => 'Ballatoio della ronda',
    LiteBiome.foresta => 'Loggia delle radici',
    LiteBiome.dungeon => 'Corridoio delle lanterne',
    LiteBiome.postea => 'Sala dei telai runici',
    LiteBiome.deserto => 'Passerella del vetro',
    LiteBiome.orea => 'Portico dei due soli',
  };

  LiteFloorRoom _suspendedRoom(LiteMapSector sector, String label) {
    final pads = _baseSuspendedPlatforms.where(
      (platform) => platform.sector == sector,
    );
    return LiteFloorRoom(
      sector,
      label,
      pads.map((platform) => platform.left).reduce(min),
      pads.map((platform) => platform.top).reduce(min),
      pads.map((platform) => platform.right).reduce(max),
      pads.map((platform) => platform.bottom).reduce(max),
    );
  }

  int get _allMappedSectors {
    if (usesSeed67Map) {
      return 1 << LiteMapSector.ingresso.index |
          1 << LiteMapSector.fianco.index |
          1 << LiteMapSector.cuore.index |
          1 << LiteMapSector.uscita.index |
          1 << LiteMapSector.varco.index;
    }
    if (!usesSuspendedFloor) return 31;
    final count = _areaDetour == null
        ? LiteMapSector.deviazione.index
        : hasFloorWings
        ? LiteMapSector.values.length
        : LiteMapSector.galleria.index + 1;
    return ((1 << count) - 1) |
        (hasThirdSideRoute ? 1 << _LiteThirdSideRoute.sector.index : 0);
  }

  void _openFloorMap() {
    _mappedFloor = inputArena;
    _mappedSectors = 1;
    _mapWaypoint = null;
    if (inSecretAct || usesSeed67Map) return;
    _placeCrossing();
    if (usesExplorableFloor) {
      _buildExplorationLayout();
      return;
    }
    final camp = campPatrols;
    // External paths both reconnect to the battle room. The sideways gaps
    // leave clearance for enemies and allies alike.
    if (camp || mapHasShortcut) {
      obstacles.add(
        LiteObstacle(
          _mapForkX,
          _mapNorth,
          .66,
          _mapSouth - _mapNorth,
          fixedMap: true,
        ),
      );
      if (mapHasShortcut) {
        obstacles.add(
          LiteObstacle(
            11,
            4.4,
            1.3,
            2.34,
            breakable: true,
            mapShortcut: true,
            hp: 17,
          ),
        );
      }
    } else if (!isVeyrthArena &&
        (!isFinalFloor || inThirdAct) &&
        !hasDrownedCrossing) {
      obstacles.add(
        LiteObstacle(
          _mapForkX + .7,
          _mapNorth + .85,
          1.1,
          max(1.7, _mapSouth - _mapNorth - 2.05),
          fixedMap: true,
        ),
      );
    }
    if (!isVeyrthArena &&
        (!isFinalFloor || inThirdAct) &&
        !hasDrownedCrossing) {
      // Two real openings around each side cell. The shorter divider switches
      // ends with the seed so the middle lane doesn't have one fixed approach.
      final flip = (seed ^ stage ^ actRoom ^ thirdRoom ^ biome.index).isOdd;
      obstacles.addAll([
        LiteObstacle(
          flip ? 17 : 13.1,
          _mapNorth - .22,
          2.45,
          .52,
          fixedMap: true,
        ),
        LiteObstacle(
          flip ? 13.1 : 17,
          _mapSouth - .27,
          2.25,
          .50,
          fixedMap: true,
        ),
        if (dashPads.isEmpty)
          LiteObstacle(_mapExitX - .18, 1.7, .66, 2.2, fixedMap: true),
        LiteObstacle(_mapExitX, 6.6, .46, 1.3, fixedMap: true),
        LiteObstacle(_mapExitX, 14.55, .46, 1.3, fixedMap: true),
        LiteObstacle(_mapExitX - .18, height - 4, .66, 2.4, fixedMap: true),
      ]);
    }
  }

  void _discoverFloorMap() {
    _discoverHiddenTreasure();
    _tickHiddenTreasurePlates();
    if (!hasFloorMap || _mappedSectors == _allMappedSectors) return;
    void discover(Point<double> at) {
      if (usesSuspendedFloor) {
        final sector = floorSectorAt(at);
        if (sector != null) _mappedSectors |= 1 << sector.index;
        return;
      }
      if (usesExplorableFloor) {
        final sector = at.x >= _atrium.right
            ? LiteMapSector.uscita
            : at.y < _atrium.top
            ? LiteMapSector.fianco
            : at.y >= _atrium.bottom
            ? LiteMapSector.retro
            : at.x < _atrium.left
            ? LiteMapSector.cuore
            : LiteMapSector.ingresso;
        _mappedSectors |= 1 << sector.index;
        return;
      }
      final sector = at.x < _mapForkX
          ? LiteMapSector.ingresso
          : at.x >= _mapExitX
          ? LiteMapSector.uscita
          : at.y < _mapNorth
          ? LiteMapSector.fianco
          : at.y >= _mapSouth
          ? LiteMapSector.retro
          : LiteMapSector.cuore;
      _mappedSectors |= 1 << sector.index;
    }

    discover(position);
    for (final guest in coopFighters) {
      if (guest.connected && canActAsFighter(guest)) discover(guest.position);
    }
  }

  Point<double>? get mapWaypoint => _mapWaypoint;
  void markMapPoint(Point<double>? point) {
    if (point == null) {
      _mapWaypoint = null;
      return;
    }
    if (!point.x.isFinite ||
        !point.y.isFinite ||
        secretRadarChamber()?.contains(point) == true) {
      return;
    }
    if (floorSectorAt(point) case final sector? when hasMapped(sector)) {
      _mapWaypoint = point;
    }
  }

  List<(double, double, double, double)> get drownedPools => hasDrownedCrossing
      ? [(8, _mapNorth, 15.3, _mapSouth), (17.2, _mapNorth, 25, _mapSouth)]
      : const [];

  int drownedPoolAt(Point<double> at) => drownedPools.indexWhere(
    (pool) =>
        at.x >= pool.$1 && at.y >= pool.$2 && at.x < pool.$3 && at.y < pool.$4,
  );

  bool isInDrownedWater(Point<double> at) => drownedPoolAt(at) >= 0;

  double _explorationTerrainSpeedAt(Point<double> point) =>
      isInDrownedWater(point) ? .77 : 1;
}
