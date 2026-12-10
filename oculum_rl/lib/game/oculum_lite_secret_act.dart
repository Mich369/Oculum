part of 'oculum_lite_run.dart';

/// This channel is post-victory and uses its own depth for save and co-op scope.
class LiteSecretFloor {
  LiteSecretFloor._(
    Map<String, dynamic> row, {
    List<LiteFloorPlatform> approach = const [],
  }) : depth = row['depth'] as int,
       label = row['label'] as String,
       plane = row['plane'] as String,
       hazardHint = row['hazardHint'] as String,
       waves = ((row['waves'] as List).cast<List>())
           .map((wave) => wave.cast<String>().toList(growable: false))
           .toList(growable: false),
       encounter = row['boss'] as String?,
       reward = row['reward'] as int,
       arrival = approach.isEmpty
           ? LiteSecretAct.arrival
           : LiteSecretAct._expandedArrival,
       _entryApproach = approach,
       platforms = List.unmodifiable([
         ...(row['platforms'] as List).cast<List>().map((rect) {
           final sector = switch (rect[0]) {
             'arrival' || 'threshold' => LiteMapSector.ingresso,
             'north' || 'north-niche' => LiteMapSector.fianco,
             'south' || 'south-niche' => LiteMapSector.retro,
             'west-join' || 'gate' || 'boss-floor' => LiteMapSector.uscita,
             'pocket' || 'island' => LiteMapSector.deviazione,
             _ => LiteMapSector.cuore,
           };
           return LiteFloorPlatform(
             sector,
             (rect[1] as num).toDouble(),
             (rect[2] as num).toDouble(),
             (rect[3] as num).toDouble(),
             (rect[4] as num).toDouble(),
             bridge: rect[0] == 'threshold',
           );
         }),
         ...approach,
       ]);

  final int depth, reward;
  final String label, plane, hazardHint;
  final String? encounter;
  final Point<double> arrival;
  final List<LiteFloorPlatform> platforms, _entryApproach;
  final List<List<String>> waves;

  late final List<LiteFloorPlatform> _walkablePlatforms = _fromArrival();

  // Orthogonal joins must be wide enough for an unupgraded fighter. A
  // flush seam still joins two slabs when they share a full-width opening.
  List<LiteFloorPlatform> _fromArrival() {
    const width = LiteRun._playerRadius * 2;
    final reachable = <LiteFloorPlatform>{
      ...platforms.where((platform) => platform.contains(arrival)),
    };
    final frontier = reachable.toList();
    for (var head = 0; head < frontier.length; head++) {
      final from = frontier[head];
      for (final next in platforms) {
        if (reachable.contains(next) ||
            next.right - next.left < width ||
            next.bottom - next.top < width) {
          continue;
        }
        final x = min(from.right, next.right) - max(from.left, next.left);
        final y = min(from.bottom, next.bottom) - max(from.top, next.top);
        if (x >= 0 && y >= width || y >= 0 && x >= width) {
          reachable.add(next);
          frontier.add(next);
        }
      }
    }
    return frontier;
  }

  Point<double> _groundedSite(
    Point<double> preferred,
    double clearance, {
    bool Function(Point<double>)? accepts,
  }) {
    Point<double>? best;
    var bestDistance = double.infinity;
    for (final slab in _walkablePlatforms) {
      if (slab.bridge) continue;
      final left = slab.left + clearance;
      final right = slab.right - clearance;
      final top = slab.top + clearance;
      final bottom = slab.bottom - clearance;
      if (left > right || top > bottom) continue;
      final nearest = Point<double>(
        preferred.x.clamp(left, right),
        preferred.y.clamp(top, bottom),
      );
      for (final site in [
        nearest,
        if (accepts != null) ...[
          Point<double>((left + right) / 2, (top + bottom) / 2),
          Point<double>(left, nearest.y),
          Point<double>(right, nearest.y),
          Point<double>(nearest.x, top),
          Point<double>(nearest.x, bottom),
        ],
      ]) {
        final distance = LiteRun._distanceSquared(site, preferred);
        if (distance < bestDistance && (accepts == null || accepts(site))) {
          bestDistance = distance;
          best = site;
        }
      }
    }
    if (best == null) {
      throw StateError('No reachable placement on secret floor $depth');
    }
    return best;
  }

  /// Optional disconnected islands remain available for intentional dashes.
  /// Chest and trap indices remain stable for existing save and co-op frames.
  late final List<Point<double>> _chestSites = List.unmodifiable([
    _groundedSite(const Point(27, 21), .85),
    _groundedSite(Point(49, depth.isEven ? 41 : 14), .85),
  ]);
  late final List<Point<double>> _trapSites = List.unmodifiable([
    _groundedSite(const Point(28.5, 31.5), .77),
    _groundedSite(Point(41, depth.isEven ? 39 : 17), .77),
    _groundedSite(const Point(57, 32), .77),
  ]);

  late final Point<double> _exit = _groundedSite(LiteSecretAct.exit, 1.0);
  late final Point<double> _reysercth = _groundedSite(const Point(13, 27), 1.15);
  final _marketPlaces = <LiteRestStation, Point<double>>{};
  final _terrainAnchors = <bool, Point<double>>{};
}

/// The exact hit volumes chosen by the master, usable by the arena painter.
class LiteSecretCue {
  const LiteSecretCue._(
    this.id,
    this.label,
    this.shape,
    this.origin,
    this.target,
    this.radius,
    this.width,
    this.span,
    this.remaining,
    this.duration, {
    this.element,
    this.support = false,
  });

  final String id, label, shape;
  final String? element;
  final bool support;
  final Point<double> origin, target;
  final double radius, width, span, remaining, duration;

  bool covers(Point<double> at) {
    final offset = at - origin;
    final baseline = target - origin;
    if (shape == 'ring') {
      final distance = target.distanceTo(at);
      return distance >= width && distance <= radius;
    }
    if (shape == 'circle') return at.distanceTo(target) <= radius;
    if (shape == 'sectors') {
      if (offset.magnitude < width || offset.magnitude > radius) return false;
      final bearing = atan2(offset.y, offset.x) - atan2(baseline.y, baseline.x);
      return cos(bearing * 2) > span;
    }
    final direction = LiteRun._unit(baseline);
    final along = offset.x * direction.x + offset.y * direction.y;
    final cross = offset.x * direction.y - offset.y * direction.x;
    if (shape == 'cone') {
      final facing = LiteRun._unit(offset);
      return offset.magnitude <= radius &&
          facing.x * direction.x + facing.y * direction.y >= span;
    }
    return along >= 0 && along <= radius && cross.abs() <= width;
  }
}

extension LiteSecretAct on LiteRun {
  static const planVersion = 1;
  static const stageCount = 33;
  static const completionKey = 'secret:33:clear';
  static const arrival = Point<double>(7, 27);
  static const exit = Point<double>(79, 27);
  static const _bossAnchor = Point<double>(69, 27);
  static const _expandedMapRevision = 1;
  static const _authoredHeight = 54.0;
  static const _expandedHeight = 84.0;
  static const _expandedArrival = Point<double>(7, 56);
  static const _expandedAtrium = LiteFloorPlatform(
    LiteMapSector.ingresso,
    2,
    51,
    19,
    69,
  );
  static const _mazeSocket = LiteFloorPlatform(
    LiteMapSector.deviazione,
    24,
    56,
    80,
    82,
  );
  static const _mazeSpur = LiteFloorPlatform(
    LiteMapSector.deviazione,
    17,
    61,
    25,
    65,
    bridge: true,
  );

  static final List<LiteSecretFloor> floors = _liteSecretFloorData
      .map(LiteSecretFloor._)
      .toList(growable: false);

  static final _approaches = List.generate(8, _buildApproach);
  static final _expandedLayouts = <(int, int), LiteSecretFloor>{};

  static List<LiteFloorPlatform> _buildApproach(int variant) {
    final westBend = 43.5 + (variant & 1) * 2.8;
    final westArrival = 5.2 + ((variant & 3) - 1) * .32;
    final eastStart = 15.8 + ((variant >> 1) - 1) * .32;
    final eastBend = 36.2 + (variant >> 1) * 1.25;
    final eastArrival = 12.8 - (variant & 3) * .44;

    LiteFloorPlatform lane(
      LiteMapSector sector,
      Point<double> start,
      Point<double> end,
    ) {
      const margin = 1.40;
      return LiteFloorPlatform(
        sector,
        min(start.x, end.x) - margin,
        min(start.y, end.y) - margin,
        max(start.x, end.x) + margin,
        max(start.y, end.y) + margin,
        bridge: true,
      );
    }

    // Both branches stay outside the authored map until they independently
    // enter its old atrium. The anchors, arena and exit keep their coordinates.
    return List.unmodifiable([
      _expandedAtrium,
      lane(LiteMapSector.fianco, const Point(5.2, 52), Point(5.2, westBend)),
      lane(
        LiteMapSector.fianco,
        Point(5.2, westBend),
        Point(westArrival, westBend),
      ),
      lane(
        LiteMapSector.fianco,
        Point(westArrival, westBend),
        Point(westArrival, 33),
      ),
      lane(
        LiteMapSector.retro,
        Point(eastStart, 52),
        Point(eastStart, eastBend),
      ),
      lane(
        LiteMapSector.retro,
        Point(eastStart, eastBend),
        Point(eastArrival, eastBend),
      ),
      lane(
        LiteMapSector.retro,
        Point(eastArrival, eastBend),
        Point(eastArrival, 33),
      ),
      _mazeSpur,
      _mazeSocket,
    ]);
  }

  LiteSecretFloor _expandedLayoutFor(int depth) {
    final variant = (seed ^ (seed >> 5) ^ depth * 53) & 7;
    return _expandedLayouts.putIfAbsent(
      (depth, variant),
      () => LiteSecretFloor._(
        _liteSecretFloorData[depth - 1],
        approach: _approaches[variant],
      ),
    );
  }

  static int get publicFloorCount => LiteRun.campaignRooms + LiteThirdAct.rooms.length;

  int get visibleCampaignFloors =>
      publicFloorCount + (canEnterSecretAct || inSecretAct ? stageCount : 0);

  int get visibleCampaignFloor =>
      inSecretAct ? publicFloorCount + secretDepth
      : inThirdAct ? LiteRun.campaignRooms + thirdRoom
      : stage;

  bool get inSecretAct => _secretDepth != 0;
  int get secretDepth => _secretDepth;
  bool get usesExpandedSecretFloor => _expandedSecretLayout != null;
  LiteSecretFloor? get secretFloor =>
      inSecretAct ? _expandedSecretLayout ?? floors[_secretDepth - 1] : null;
  Point<double> get secretFloorArrival => secretFloor?.arrival ?? arrival;
  LiteFloorPlatform? get secretMazeSocket =>
      usesExpandedSecretFloor ? _mazeSocket : null;

  bool _inSecretAtrium(Point<double> at) =>
      (usesExpandedSecretFloor && _expandedAtrium.contains(at)) ||
      (at.x >= 2 && at.x <= 16 && at.y >= 21 && at.y <= 34);
  LiteBiome? get secretEnvironmentBiome => switch (secretFloor?.plane) {
    null => null,
    'foresta_elementale' => LiteBiome.foresta,
    'postea' => LiteBiome.postea,
    'sacro' || 'vero_inferno' => LiteBiome.deserto,
    'affogato' || 'isole' || 'ghiaccio' => LiteBiome.orea,
    _ => LiteBiome.dungeon,
  };
  bool get canEnterSecretAct =>
      victorious &&
      !dead &&
      !inSecretAct &&
      stage == LiteRun.finalStage &&
      thirdRoom == LiteThirdAct.rooms.length &&
      achievements.contains('atto-iii-completato') &&
      difficulty.index >= LiteDifficulty.difficile.index;

  bool enterSecretAct() {
    if (!canEnterSecretAct) return false;
    _inventoryDrops.clear();
    victorious = false;
    _secretDepth = 1;
    _openSecretFloor();
    return true;
  }

  bool advanceSecretAct({bool remote = false}) {
    if (!inSecretAct ||
        _secretDepth >= stageCount ||
        finished ||
        !stageClear ||
        (remote ? playerCount < 2 : !canActAsFighter() || !hasPortalNearby)) {
      return false;
    }
    _leaveInventoryDropRoom();
    _secretDepth++;
    _openSecretFloor();
    return true;
  }

  void _openSecretFloor() {
    final floor = _expandedSecretLayout = _expandedLayoutFor(_secretDepth);
    _consumeMealForVisit();
    _clearArenaActions();
    stageClear = eliteDefeated = shopOpen = restHub = restUsed = false;
    _reachedChamber = false;
    _secretWave = 0;
    _secretHazardSince = time;
    _secretHazardPulse = -1;
    _secretActors.clear();
    _secretMoves.clear();
    _secretMoveRound.clear();
    _prepareRoutedFloor();
    _registerOpenRoom();
    enemies.clear();
    fauna.clear();
    obstacles.clear();
    loot.clear();
    projectiles.clear();
    groundShots.clear();
    _combatImpacts.clear();
    _powerOffers.clear();
    _activeBeam = null;
    _hitProtectionRemaining = _attackCooldown = 0;
    _chickenTrial.clear();
    _optionalMissions.clear();
    final questPrefix = 'secret:${floor.depth}';
    final opponents = floor.waves.fold(0, (total, wave) => total + wave.length);
    quests
      ..clear()
      ..addAll([
        LiteQuest('$questPrefix:ondata', 'Supera lo scontro', opponents, 0),
        LiteQuest('$questPrefix:bottino', 'Raccogli il bottino', 2, 0),
        LiteQuest('$questPrefix:conquista', 'Conquista il piano', 1, 0),
      ]);
    position = floor.arrival;
    stride._reset();
    for (var index = 0; index < coopFighters.length; index++) {
      final fighter = coopFighters[index];
      fighter.position = _coopSpawn(index);
      fighter.stride._reset();
      fighter.restUsed = false;
    }
    clones.removeWhere((clone) => clone.expiresAfter != null);
    for (final clone in clones) {
      clone.position = position + const Point(0, 1.15);
      clone.stride._reset();
    }
    _openFloorMap();
    _placeSecretRoom();
    _placeSecretMazeReward();
    _spawnSecretWave();
    message = 'Piano $visibleCampaignFloor/$visibleCampaignFloors · ${floor.label}';
  }

  double get _secretDepthProgress => (secretDepth - 1) / (stageCount - 1);

  double get _secretLifeScale =>
      usesExpandedSecretFloor ? 1.15 + .30 * _secretDepthProgress : 1;

  double get _secretDamageScale =>
      usesExpandedSecretFloor ? 1.10 + .26 * _secretDepthProgress : 1;

  double get _secretRecoveryScale =>
      usesExpandedSecretFloor ? .90 - .14 * _secretDepthProgress : 1;

  static const _waveSpawns = <Point<double>>[
    Point(46, 20),
    Point(44, 39),
    Point(56, 27),
    Point(62, 26),
  ];

  void _spawnSecretWave() {
    final floor = secretFloor!;
    _secretActors.clear();
    _secretMoves.clear();
    _secretMoveRound.clear();
    if (floor.encounter == 'secret_iridefice') {
      for (final anchor in _secretCoreAnchors) {
        obstacles.add(
          LiteObstacle(
            anchor.x - .45,
            anchor.y - .45,
            .9,
            .9,
            breakable: true,
            hp: 140 * monsterLifeMultiplier,
          ),
        );
      }
    }
    final wave = floor.waves[_secretWave];
    for (var index = 0; index < wave.length; index++) {
      final species = wave[index];
      final profile = _liteSecretBossData[species];
      final ordinary = _secretRosterProfiles[species];
      final kind = profile != null
          ? LiteEnemyKind.arconte
          : LiteEnemyKind.gablyn;
      final health = profile == null
          ? (_secretRosterProfiles[species]?.hp ?? kind.health) *
                difficulty.enemyStrength *
                (2.4 + floor.depth * .045) *
                monsterLifeMultiplier
          : LiteEnemyKind.aerovyr.health *
                3.4 *
                difficulty.enemyStrength *
                (profile['vitality'] as double) *
                monsterLifeMultiplier;
      final radius = max(kind.radius, ordinary?.radius ?? 0.0);
      final preferred = profile == null ? _waveSpawns[index] : _bossAnchor;
      final spawn = floor._groundedSite(
        preferred,
        radius + .05,
        accepts: (site) =>
            !_blocked(site, radius) &&
            enemies.every(
              (enemy) =>
                  enemy.hp <= 0 ||
                  enemy.position.distanceTo(site) >= enemy.radius + radius,
            ) &&
            floor._trapSites.every((trap) => trap.distanceTo(site) > radius + .67) &&
            floor._chestSites.every((chest) => chest.distanceTo(site) > radius + .65),
      );
      final actor = _spawnEnemy(
        kind,
        spawn,
        maxHealth: health * _secretLifeScale,
        originFloor: 36 + floor.depth,
      );
      _secretActors[actor.id] = species;
      actor._secretRadius = ordinary?.radius;
      actor.cooldown += index * .24;
    }
  }

  String secretEnemyName(LiteEnemy enemy) {
    final species = secretEnemyId(enemy);
    if (species == null) return enemy.kind.label;
    return _liteSecretSpeciesNames[species] ??
        _liteSecretBossData[species]?['name'] as String? ??
        enemy.kind.label;
  }

  String? secretEnemyId(LiteEnemy enemy) =>
      controlledGhostBodySecretId(enemy) ??
      _nativeSecretEnemyId(enemy);

  String? _nativeSecretEnemyId(LiteEnemy enemy) =>
      _secretActors[enemy.id] ?? _floorWings.species[enemy.id];

  String get secretBossStatus {
    final boss = enemies.where((enemy) {
      return enemy.hp > 0 &&
          _liteSecretBossData.containsKey(_secretActors[enemy.id]);
    }).firstOrNull;
    if (boss == null) return '';
    final profile = _liteSecretBossData[_secretActors[boss.id]]!;
    final phases = (profile['phases'] as List).cast<Map>();
    final index = _secretBossPhaseIndex(boss, phases);
    final warning = secretBossCue(boss);
    return ' · ${secretEnemyName(boss)} ${index + 1}/${phases.length}'
        '${warning == null ? '' : ' · ${warning.label}'}';
  }

  int _secretBossPhaseIndex(LiteEnemy enemy, List<Map> phases) {
    final health = enemy.hp / enemy.maxHp;
    final index = phases.lastIndexWhere(
      (phase) => health <= (phase['enterAtHpFraction'] as num),
    );
    return max(0, index);
  }

  bool _completeSecretFloor() {
    if (!inSecretAct || stageClear) return false;
    final floor = secretFloor!;
    if (_secretWave + 1 < floor.waves.length) {
      _secretWave++;
      _spawnSecretWave();
      message = 'Altri avversari entrano nella sala.';
      return true;
    }
    stageClear = true;
    _awardCombatZoneDust();
    _progressQuest(2);
    final depth = floor.depth;
    final rewardKey = 'secret:$depth:clear';
    if (achievements.add(rewardKey)) _awardPartyObser(floor.reward);
    if (depth == stageCount) {
      victorious = true;
      projectiles.removeWhere((shot) => shot.fromEnemy);
      message = 'Iridefice sconfitto · 33 piani segreti completati.';
    } else {
      _offerPowers();
      message = secretMarketOpen
          ? '${floor.label} superato · Ristoro presso il varco. R per parlare.'
          : '${floor.label} superato · Raggiungi il varco.';
    }
    return true;
  }

  static const _secretCoreAnchors = <Point<double>>[
    Point(62, 15),
    Point(76, 15),
    Point(62, 38),
    Point(76, 38),
  ];

  List<Point<double>> secretBossAnchorMarkers(LiteEnemy enemy) {
    if (_secretMoves[enemy.id] != 'catene') return const [];
    return _activeSecretAnchors(enemy);
  }

  List<({Point<double> at, bool active, bool intact})>
  get secretIrideficeAnchors {
    if (secretFloor?.encounter != 'secret_iridefice') return const [];
    final boss = enemies
        .where(
          (enemy) =>
              enemy.hp > 0 && _secretActors[enemy.id] == 'secret_iridefice',
        )
        .firstOrNull;
    if (boss == null) return const [];
    final active = secretBossAnchorMarkers(boss);
    return [
      for (final anchor in _secretCoreAnchors)
        (
          at: anchor,
          active: active.contains(anchor),
          intact: _secretAnchorPresent(anchor),
        ),
    ];
  }

  List<Point<double>> _activeSecretAnchors(LiteEnemy enemy) =>
      enemy.combatCycle.isEven
      ? [_secretCoreAnchors[0], _secretCoreAnchors[3]]
      : [_secretCoreAnchors[1], _secretCoreAnchors[2]];

  /// Terrain warnings run on the authoritative simulation clock. Changing
  /// profiles alternates their lanes without drawing randomness on clients.
  static const _secretPulsePeriod = 5.2;
  static const _secretWarningStart = 2.1;
  static const _secretStrikeAt = 3.4;
  static const _secretTerrainFade = .22;

  LiteSecretCue? get secretTerrainCue {
    if (!inSecretAct || stageClear || finished) return null;
    final elapsed = max(0.0, time - _secretHazardSince);
    final pulse = elapsed ~/ _secretPulsePeriod;
    final within = elapsed - pulse * _secretPulsePeriod;
    if (within < _secretWarningStart ||
        within >= _secretStrikeAt + _secretTerrainFade) {
      return null;
    }
    return _secretTerrainMark(pulse, max(0.0, _secretStrikeAt - within));
  }

  LiteSecretCue _secretTerrainMark(int pulse, double remaining) {
    final floor = secretFloor!;
    final high = (pulse + secretDepth).isEven;
    final y = high ? 20.5 : 36.5;
    final mid = Point<double>(43.5 + (secretDepth % 3), y);
    final (
      label,
      shape,
      origin,
      target,
      extent,
      halfWidth,
      spread,
    ) = switch (floor.plane) {
      'foresta_elementale' => (
        'Radici in tensione',
        'ring',
        mid,
        mid,
        3.8,
        1.35,
        0.0,
      ),
      'sotterraneo_maggiore' => (
        'Calcinaccio delle volte',
        'circle',
        mid,
        Point<double>(52, y),
        2.20,
        0.0,
        0.0,
      ),
      'affogato' => (
        'Corrente laterale',
        'line',
        mid,
        Point<double>(58, y),
        14.0,
        1.05,
        0.0,
      ),
      'isole' => (
        'Raffica di sponda',
        'cone',
        Point<double>(36, y),
        mid,
        10.0,
        0.0,
        .86,
      ),
      'postea' => (
        'Circuito di scarica',
        'line',
        Point<double>(33, y),
        Point<double>(57, y + (high ? 2 : -1.7)),
        21.0,
        .65,
        0.0,
      ),
      'ghiaccio' => (
        'Frattura nella brina',
        'circle',
        mid,
        Point<double>(39, y),
        2.9,
        0.0,
        0.0,
      ),
      'morti' => (
        'Passaggio della processione',
        'line',
        Point<double>(34, y),
        mid,
        23.8,
        .8,
        0.0,
      ),
      'oblio' => (
        'Margine della pagina',
        'ring',
        mid,
        Point<double>(51, y),
        4.8,
        2.8,
        0.0,
      ),
      'sacro' => (
        'Nota di pietra',
        'cone',
        Point<double>(55, y),
        mid,
        9.8,
        0.0,
        .89,
      ),
      'shadow_hell' => (
        'Doppio riflesso',
        'sectors',
        mid,
        Point<double>(mid.x + 1, y + (high ? 1 : -1)),
        5.5,
        1.2,
        .44,
      ),
      _ => (
        'Vena di basalto',
        'ring',
        Point<double>(68, y + (high ? 1.5 : -2.5)),
        Point<double>(68, y + (high ? 1.5 : -2.5)),
        4.6,
        2.1,
        0.0,
      ),
    };
    final pointEffect = shape == 'ring' || shape == 'circle';
    final anchor = pointEffect ? target : origin;
    final ground = floor._terrainAnchors.putIfAbsent(
      high,
      () => floor._groundedSite(anchor, 1.08),
    );
    final shift = ground - anchor;
    return LiteSecretCue._(
      'terrain:$secretDepth:$pulse',
      label,
      shape,
      origin + shift,
      target + shift,
      extent,
      halfWidth,
      spread,
      remaining,
      _secretStrikeAt - _secretWarningStart,
    );
  }

  void _tickSecretTerrain() {
    if (!inSecretAct || stageClear || finished) return;
    final elapsed = max(0.0, time - _secretHazardSince);
    final pulse = elapsed ~/ _secretPulsePeriod;
    if (elapsed - pulse * _secretPulsePeriod < _secretStrikeAt ||
        pulse <= _secretHazardPulse) {
      return;
    }
    _secretHazardPulse = pulse;
    final cue = _secretTerrainMark(pulse, 0);
    final damage =
        difficulty.enemyStrength * (15 + .44 * secretDepth) * _secretDamageScale;
    final platforms = secretFloor!.platforms;
    bool hits(Point<double> at) =>
        platforms.any((platform) => platform.contains(at)) &&
        cue.covers(at);
    if (canActAsFighter() && hits(position)) _damagePlayer(damage);
    for (final ally in _damageableAllies) {
      if ((ally.hp > 0 ||
              ally is LiteCoopFighter && hasControlledGhostBody(ally)) &&
          hits(ally.position)) {
        _hitAlly(ally, damage);
      }
    }
  }

  LiteSecretCue? secretBossCue(LiteEnemy enemy) {
    if (enemy.windup <= 0 || enemy.attackTarget == null) return null;
    final fields = _secretMoves[enemy.id];
    final data = _liteSecretBossData[_secretActors[enemy.id]];
    final move = (data?['moves'] as Map?)?[fields] as Map?;
    if (move == null) return null;
    return _secretBossCueFor(enemy, fields!, move, enemy.attackTarget!,
      _secretMoveRound[enemy.id] ?? 0);
  }

  LiteSecretCue _secretBossCueFor(
    LiteEnemy enemy,
    String fields,
    Map move,
    Point<double> target,
    int round,
  ) {
    final pattern = move['pattern'] as String;
    final shape = switch (pattern) {
      'annularHazard' => 'ring',
      'invertingSectors' || 'rotatingBars' => 'sectors',
      'oppositeJumps' || 'telegraphedReplay' || 'timedCoreAndEcho' => 'circle',
      'projectileFan' || 'doubleSwipe' || 'pairedCones' => 'cone',
      _ => 'line',
    };
    double value(String key, double fallback) =>
        (move[key] as num?)?.toDouble() ?? fallback;
    final halfAngle = value('coneDegrees', value('fanDegrees', 74)) / 2;
    final radius = shape == 'line'
        ? value('travel', value('reach', 12))
        : shape == 'ring'
        ? value('outer', 5.5)
        : shape == 'circle'
        ? value('markRadius', 1.7)
        : 7.8;
    final width = switch (shape) {
      'ring' => value('inner', 2.6),
      'sectors' => value('centerImmuneMeters', 1.15),
      'line' =>
        value('width', value('beamWidth', value('laneWidth', 1.34))) / 2,
      _ => 0.0,
    };
    return LiteSecretCue._(
      fields,
      move['name'] as String,
      shape,
      enemy.position,
      target,
      radius,
      width,
      shape == 'cone' ? cos(halfAngle * pi / 180) : .28,
      enemy.windup,
      round == 0
          ? value('telegraphSeconds', 1)
          : value('gapSeconds', value('impactGapSeconds', .9)),
    );
  }

  bool _tickSecretBoss(LiteEnemy enemy, double elapsed) {
    final identity = _secretActors[enemy.id];
    final profile = _liteSecretBossData[identity];
    if (profile == null) return false;
    if (secretBossCue(enemy) case final cue?) {
      enemy.windup = max(0, enemy.windup - elapsed);
      if (enemy.windup > 0) return true;
      final move = (profile['moves'] as Map)[cue.id] as Map;
      _releaseSecretCue(enemy, cue, move);
      final round = _secretMoveRound[enemy.id] ?? 0;
      final repeats = switch (move['pattern']) {
        'invertingSectors' => (
          move['pulses'] as int,
          move['gapSeconds'] as double,
        ),
        'timedCoreAndEcho' => (
          move['markCount'] as int,
          move['impactGapSeconds'] as double,
        ),
        _ => (1, 0.0),
      };
      if (round + 1 < repeats.$1 && !dead) {
        _secretMoveRound[enemy.id] = round + 1;
        final axis = LiteRun._unit(cue.target - cue.origin);
        enemy
          ..attackTarget = move['pattern'] == 'invertingSectors'
              ? cue.origin +
                    Point(-axis.y, axis.x) *
                        max(1, cue.origin.distanceTo(cue.target))
              : cue.target +
                    Point(-axis.y, axis.x) * (round.isEven ? 1.9 : -3.8)
          ..windup = repeats.$2;
        return true;
      }
      _secretMoves.remove(enemy.id);
      _secretMoveRound.remove(enemy.id);
      enemy.attackTarget = null;
      enemy.combatCycle++;
      enemy.cooldown = max(
        enemy.cooldown,
        (move['recoverySeconds'] as num) * _secretRecoveryScale,
      );
      return true;
    }
    enemy.windup = 0;
    enemy.cooldown = max(0, enemy.cooldown - elapsed);
    final target = _enemyAimFrom(enemy.position);
    final distance = enemy.position.distanceTo(target);
    if (distance > 13) return true;
    if (enemy.cooldown > 0) {
      if (identity != 'secret_iridefice' &&
          enemy.strikePose <= 0 &&
          distance > 3.7) {
        final forward = LiteRun._unit(target - enemy.position);
        final flank =
            Point(-forward.y, forward.x) *
            (enemy.combatCycle.isEven ? 1.0 : -1.0);
        final direction = LiteRun._unit(
          forward * (distance > 7 ? .85 : .20) + flank,
        );
        final speed = switch (identity) {
          'secret_vaelis' => 4.5,
          'secret_cartografo' => 3.4,
          'secret_innesto' || 'secret_argine09' => 2.35,
          _ => 2.8,
        };
        final before = enemy.position;
        enemy.position = _chooseLane(
          enemy.position,
          direction,
          elapsed * speed,
          enemy.radius,
          rightFirst: enemy.combatCycle.isEven,
        );
        if ((enemy.position.x - before.x).abs() > .002) {
          enemy._bodyFacingRight = enemy.position.x > before.x;
        }
      }
      return true;
    }
    final phases = (profile['phases'] as List).cast<Map>();
    final phase = phases[_secretBossPhaseIndex(enemy, phases)];
    final rotation = (phase['rotation'] as List).cast<String>();
    var moveId = rotation[enemy.combatCycle % rotation.length];
    if (moveId == 'catene' &&
        _activeSecretAnchors(
          enemy,
        ).every((anchor) => !_secretAnchorPresent(anchor))) {
      moveId = 'chiusura';
    }
    final move = (profile['moves'] as Map)[moveId] as Map;
    _secretMoves[enemy.id] = moveId;
    enemy
      ..attackTarget = target
      ..windup = (move['telegraphSeconds'] as num).toDouble();
    return true;
  }

  bool _secretAnchorPresent(Point<double> anchor) => obstacles.any(
    (cover) => cover.center.distanceTo(anchor) < .1 && cover.hp > 0,
  );

  void _releaseSecretCue(LiteEnemy enemy, LiteSecretCue cue, Map move) {
    enemy._strikePose = .24;
    final strength =
        difficulty.enemyStrength *
        (34 + 1.12 * secretDepth) *
        _seedEnemyScale *
        _secretDamageScale *
        (cue.id == 'chiusura' ? 1.12 : 1);
    if (move['pattern'] == 'stationaryShield') {
      enemy.erratoWard = enemy.maxHp * (move['shieldFraction'] as num);
      _recordImpact(LiteImpactTarget.chamberStrike, _nextId++, enemy.position);
      return;
    }
    if (move['pattern'] == 'projectileFan') {
      final count = move['rays'] as int;
      final angle = (move['fanDegrees'] as num) * pi / 180;
      final basis = LiteRun._unit(cue.target - cue.origin);
      for (var ray = 0; ray < count; ray++) {
        _thirdShot(
          enemy,
          _rotate(basis, angle * (ray / (count - 1) - .5)),
          strength * .75,
          12,
        );
      }
      return;
    }
    if (move['pattern'] == 'linkedAnchors' &&
        _activeSecretAnchors(
          enemy,
        ).any((anchor) => !_secretAnchorPresent(anchor))) {
      enemy.cooldown = max(enemy.cooldown, 2.8);
      enemy.erratoWard = 0;
      return;
    }
    if (canActAsFighter() &&
        cue.covers(position) &&
        !_lineBlocked(cue.origin, position)) {
      _damagePlayer(strength, hostileSourceId: enemy.id);
    }
    for (final ally in _damageableAllies) {
      if ((ally.hp > 0 ||
              ally is LiteCoopFighter && hasControlledGhostBody(ally)) &&
          cue.covers(ally.position) &&
          !_lineBlocked(cue.origin, ally.position)) {
        _hitAlly(ally, strength, hostileSourceId: enemy.id);
      }
    }
    if (move['pattern'] == 'chargeRail') {
      final path = LiteRun._unit(cue.target - cue.origin);
      final distance = (move['travel'] as num).toDouble();
      for (var passed = .2; passed <= distance; passed += .2) {
        final point = cue.origin + path * passed;
        if (_blocked(point, enemy.radius)) break;
        enemy.position = point;
      }
    }
    if (move['pattern'] == 'timedCoreAndEcho') {
      enemy.cooldown = max(enemy.cooldown, 3.2);
      enemy.erratoWard = 0;
    }
    _recordImpact(LiteImpactTarget.chamberStrike, _nextId++, cue.target);
  }

  Map<String, dynamic> _secretFrame() => {
    'depth': _secretDepth,
    'wave': _secretWave,
    'version': planVersion,
    'placementVersion': 1,
    if (usesExpandedSecretFloor) 'mapRevision': _expandedMapRevision,
    'hazardSince': _secretHazardSince,
    'hazardPulse': _secretHazardPulse,
    'actors': {
      for (final item in _secretActors.entries) '${item.key}': item.value,
    },
    'moves': {
      for (final item in _secretMoves.entries) '${item.key}': item.value,
    },
    'moveRounds': {
      for (final item in _secretMoveRound.entries) '${item.key}': item.value,
    },
  };

  void _repairLegacySecretPlacements(Object? value) {
    final floor = secretFloor;
    if (floor == null || (value is Map && value['placementVersion'] == 1)) {
      return;
    }
    for (final enemy in enemies) {
      if (enemy.hp <= 0 || !_blocked(enemy.position, enemy.radius)) continue;
      enemy.position = floor._groundedSite(
        enemy.position,
        enemy.radius + .05,
        accepts: (site) => !_blocked(site, enemy.radius),
      );
    }
    for (final drop in loot) {
      const radius = .18;
      if (!_blocked(drop.position, radius)) continue;
      drop.position = floor._groundedSite(
        drop.position,
        radius + .05,
        accepts: (site) => !_blocked(site, radius),
      );
    }
  }

  void _restoreSecretFrame(Object? value) {
    if (value is! Map ||
        value['version'] != planVersion ||
        stage != LiteRun.finalStage ||
        thirdRoom != LiteThirdAct.rooms.length ||
        difficulty.index < LiteDifficulty.difficile.index ||
        !achievements.contains('atto-iii-completato'))
      return;
    final depth = _int(value['depth']);
    if (depth < 1 || depth > stageCount) return;
    final floor = floors[depth - 1];
    final wave = _int(value['wave']);
    if (wave < 0 || wave >= floor.waves.length) return;
    _secretDepth = depth;
    if (value['mapRevision'] == _expandedMapRevision) {
      _expandedSecretLayout = _expandedLayoutFor(depth);
    }
    _secretWave = wave;
    _secretHazardSince = _num(value['hazardSince'], time).clamp(0.0, time);
    _secretHazardPulse = _int(
      value['hazardPulse'],
      -1,
    ).clamp(-1, ((time - _secretHazardSince) / _secretPulsePeriod).floor());
    final actorData = value['actors'];
    final moveData = value['moves'];
    final rounds = value['moveRounds'];
    if (actorData is! Map) return;
    for (var index = 0; index < enemies.length; index++) {
      var enemy = enemies[index];
      final species = actorData['${enemy.id}'];
      if (species is! String ||
          (!floor.waves[wave].contains(species) &&
              _rushBossFor(enemy)?.secretId != species)) {
        continue;
      }
      final ordinary = _secretRosterProfiles[species];
      if (ordinary != null) {
        if (enemy.kind != LiteEnemyKind.gablyn) {
          final saved = enemy._json(includeEffects: true)
            ..['kind'] = LiteEnemyKind.gablyn.name;
          enemy = enemies[index] = LiteEnemy._read(saved);
        }
        enemy._secretRadius = ordinary.radius;
      }
      _secretActors[enemy.id] = species;
      if (moveData is! Map) continue;
      final move = moveData['${enemy.id}'];
      final profile = _liteSecretBossData[species];
      final bossMoves = profile?['moves'] as Map?;
      if (move is String &&
          (bossMoves?.containsKey(move) == true ||
              _canRestoreRosterMove(species, move))) {
        _secretMoves[enemy.id] = move;
        if (rounds is Map) {
          final round = _int(rounds['${enemy.id}']).clamp(0, 2);
          if (round != 0) _secretMoveRound[enemy.id] = round;
        }
      }
    }
  }
}

const _liteSecretFloorData = [
  {
    "depth": 1,
    "label": "Vivaio delle radici cucite",
    "plane": "foresta_elementale",
    "hazardHint":
        "Tre radici pulsano da ovest a est; il lato quieto cambia dopo ogni onda.",
    "waves": [
      ["base_foresta_02", "habitat_foresta_elementale_mantide_dell_aureola"],
      ["habitat_foresta_elementale_pantera_del_sottobosco_oscuro"],
    ],
    "boss": null,
    "reward": 10,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 32, 12, 59, 23],
      ["south", 34, 34, 59, 47],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["crossing", 35, 25, 56, 30],
      ["pocket", 43, 8, 51, 15],
    ],
  },
  {
    "depth": 2,
    "label": "Galleria della resina fredda",
    "plane": "foresta_elementale",
    "hazardHint":
        "Chiazze d’ambra rallentano finché resti dentro; i sentieri esterni rimangono asciutti.",
    "waves": [
      ["base_foresta_03", "habitat_foresta_elementale_scarabeo_del_prisma"],
      [
        "habitat_foresta_elementale_tartaruga_delle_radici",
        "habitat_foresta_elementale_gufo_della_nebbia_viva",
      ],
    ],
    "boss": null,
    "reward": 10,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 33, 9, 59, 23],
      ["south", 32, 34, 59, 44],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["ring-link", 40, 21, 44, 36],
      ["pocket", 49, 38, 55, 46],
    ],
  },
  {
    "depth": 3,
    "label": "Occhio dell’Innesto",
    "plane": "foresta_elementale",
    "hazardHint":
        "Le tre aiuole si associano alle tre trecce del custode; le trecce esterne non hanno una stessa area di colpo.",
    "waves": [
      ["secret_innesto"],
    ],
    "boss": "secret_innesto",
    "reward": 36,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 31, 14, 59, 23],
      ["south", 35, 34, 59, 47],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["boss-floor", 60, 14, 82, 42],
      ["pocket", 40, 44, 48, 50],
    ],
  },
  {
    "depth": 4,
    "label": "Pozzo del ferro lunare",
    "plane": "sotterraneo_maggiore",
    "hazardHint":
        "I crolli cadono su bande che scintillano prima dell’urto, con almeno una via laterale aperta.",
    "waves": [
      [
        "habitat_sotterraneo_maggiore_rospo_del_ferro_lunare",
        "base_sotterraneo_01",
      ],
      ["base_sotterraneo_03"],
    ],
    "boss": null,
    "reward": 11,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 32, 11, 59, 23],
      ["south", 33, 34, 59, 44],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["keystone", 35, 20, 45, 26],
      ["pocket", 48, 27, 58, 33],
    ],
  },
  {
    "depth": 5,
    "label": "Arco del minerale spento",
    "plane": "sotterraneo_maggiore",
    "hazardHint":
        "Scegli il ramo asciutto o distruggi il riparo fragile del Pipistrello; il ramo asciutto gira dietro a due ripari.",
    "waves": [
      ["base_sotterraneo_02", "base_sotterraneo_10"],
      ["habitat_sotterraneo_maggiore_pipistrello_del_buio_minerale"],
    ],
    "boss": null,
    "reward": 11,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 33, 8, 59, 23],
      ["south", 31, 34, 59, 47],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["inner-turn", 37, 28, 48, 36],
      ["return-turn", 45, 23, 49, 30],
    ],
  },
  {
    "depth": 6,
    "label": "Sala delle montagne sospese",
    "plane": "sotterraneo_maggiore",
    "hazardHint":
        "I pilastri delimitano una traversata alternativa dietro la regina, anche quando ne crolla uno.",
    "waves": [
      ["habitat_sotterraneo_maggiore_regina_delle_montagne_rovesciate"],
    ],
    "boss": "habitat_sotterraneo_maggiore_regina_delle_montagne_rovesciate",
    "reward": 36,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 31, 13, 59, 23],
      ["south", 34, 34, 59, 44],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["boss-floor", 60, 14, 82, 42],
      ["pocket", 40, 41, 48, 47],
    ],
  },
  {
    "depth": 7,
    "label": "Mosaico delle anfore sommerse",
    "plane": "affogato",
    "hazardHint":
        "Le correnti spingono lungo la corsia bassa; le mensole di pietra permettono di aggirarle a piedi.",
    "waves": [
      [
        "eiva_serracapo_mosaici_variante_acqua",
        "affogato_razziatore_delle_fronde",
      ],
      ["habitat_affogato_granchio_delle_anfore"],
    ],
    "boss": null,
    "reward": 12,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 32, 10, 59, 23],
      ["south", 32, 34, 59, 47],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["ring-link", 40, 21, 44, 36],
      ["pocket", 49, 41, 55, 49],
    ],
  },
  {
    "depth": 8,
    "label": "Cisterne della lampada annegata",
    "plane": "affogato",
    "hazardHint":
        "La medusa si sente prima di vederla tra le colonne. Le bolle precedono ciascuna risalita.",
    "waves": [
      ["eiva_razza_cisterne_variante_natura", "base_affogato_04"],
      [
        "affogato_tessitore_della_corrente_variante_spirituale",
        "habitat_affogato_medusa_del_porto_nero",
      ],
    ],
    "boss": null,
    "reward": 12,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 33, 7, 59, 23],
      ["south", 35, 34, 59, 44],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["island", 43, 25, 49, 31],
      ["pocket", 45, 41, 53, 47],
    ],
  },
  {
    "depth": 9,
    "label": "Conca del respiro rubato",
    "plane": "affogato",
    "hazardHint":
        "Il canale centrale si abbassa soltanto dopo il suono delle conchiglie. Le cornici rimangono percorribili.",
    "waves": [
      ["habitat_affogato_regina_degli_abissi_respirabili"],
    ],
    "boss": "habitat_affogato_regina_degli_abissi_respirabili",
    "reward": 36,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 31, 12, 59, 23],
      ["south", 33, 34, 59, 47],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["boss-floor", 60, 14, 82, 42],
      ["pocket", 40, 44, 48, 50],
    ],
  },
  {
    "depth": 10,
    "label": "Passerella dei nastri strappati",
    "plane": "isole",
    "hazardHint":
        "Le vele mostrano il verso delle raffiche. Lungo il bordo colpisce una fascia, mai entrambe insieme.",
    "waves": [
      [
        "habitat_isole_razza_del_cielo_basso",
        "habitat_isole_falena_dei_cristalli_di_pioggia",
      ],
    ],
    "boss": null,
    "reward": 13,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 32, 9, 59, 23],
      ["south", 31, 34, 59, 44],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["keystone", 35, 20, 45, 26],
      ["pocket", 48, 27, 58, 33],
    ],
  },
  {
    "depth": 11,
    "label": "Terrazza del sorriso",
    "plane": "isole",
    "hazardHint":
        "La Tempesta sferza un ponte alla volta. La spirale del Soffio Violento indica da dove è ancora possibile passare.",
    "waves": [
      ["smiling_storm"],
    ],
    "boss": null,
    "reward": 13,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 33, 14, 59, 23],
      ["south", 34, 34, 59, 47],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["crossing", 35, 25, 56, 30],
      ["pocket", 43, 10, 51, 17],
    ],
  },
  {
    "depth": 12,
    "label": "Nido degli anemometri",
    "plane": "isole",
    "hazardHint":
        "Due ripari a ventaglio ruotano quando le uova si aprono; rimane praticabile un corridoio radente.",
    "waves": [
      ["habitat_isole_regina_dei_nidi_tempestosi"],
    ],
    "boss": "habitat_isole_regina_dei_nidi_tempestosi",
    "reward": 36,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 31, 11, 59, 23],
      ["south", 32, 34, 59, 44],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["boss-floor", 60, 14, 82, 42],
      ["pocket", 40, 41, 48, 47],
    ],
  },
  {
    "depth": 13,
    "label": "Corridoio a pressione",
    "plane": "postea",
    "hazardHint":
        "Una valvola mostra la runa prima di aprire la condotta; puoi spegnere il getto girandole attorno.",
    "waves": [
      [
        "habitat_postea_ratto_portabatterie",
        "habitat_postea_mantide_a_pistoni",
      ],
      ["habitat_postea_anguilla_del_trasformatore"],
    ],
    "boss": null,
    "reward": 14,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 32, 8, 59, 23],
      ["south", 35, 34, 59, 47],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["inner-turn", 37, 28, 48, 36],
      ["return-turn", 45, 23, 49, 30],
    ],
  },
  {
    "depth": 14,
    "label": "Officina delle quattro ali",
    "plane": "postea",
    "hazardHint":
        "Le piste si accendono trasversalmente. Il trasformatore espone la radice dell’ala quando cura.",
    "waves": [
      [
        "habitat_postea_granchio_delle_rotaie",
        "habitat_postea_falena_al_neon_runico",
      ],
      ["habitat_postea_regina_delle_officine"],
    ],
    "boss": null,
    "reward": 14,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 33, 13, 59, 23],
      ["south", 33, 34, 59, 44],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["ring-link", 40, 21, 44, 36],
      ["pocket", 49, 38, 55, 46],
    ],
  },
  {
    "depth": 15,
    "label": "Banco di collaudo interdetto",
    "plane": "postea",
    "hazardHint":
        "I morsetti portano corrente alternata a est e a ovest; il circuito scorre nella sola metà segnata.",
    "waves": [
      ["secret_argine09"],
    ],
    "boss": "secret_argine09",
    "reward": 36,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 31, 10, 59, 23],
      ["south", 31, 34, 59, 47],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["boss-floor", 60, 14, 82, 42],
      ["pocket", 40, 44, 48, 50],
    ],
  },
  {
    "depth": 16,
    "label": "Piana delle orme bianche",
    "plane": "ghiaccio",
    "hazardHint":
        "I gradoni di pietra non scivolano. Le strie della brina fanno vedere la precisione minore di una partenza rapida.",
    "waves": [
      [
        "habitat_ghiaccio_granchio_del_lago_cieco",
        "habitat_ghiaccio_lumaca_della_brina_cava",
      ],
      ["habitat_ghiaccio_ragno_del_cristallo_gelato"],
    ],
    "boss": null,
    "reward": 15,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 32, 7, 59, 23],
      ["south", 34, 34, 59, 44],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["keystone", 35, 20, 45, 26],
      ["pocket", 48, 27, 58, 33],
    ],
  },
  {
    "depth": 17,
    "label": "Volta delle aurore prestate",
    "plane": "ghiaccio",
    "hazardHint":
        "Quando la volta si illumina, le spine emergono nel settore già segnato; puoi attendere sul lastrone vicino.",
    "waves": [
      [
        "habitat_ghiaccio_riccio_delle_schegge_pallide",
        "habitat_ghiaccio_tessitrice_delle_aurore",
      ],
      ["habitat_ghiaccio_regina_del_disgelo_nero"],
    ],
    "boss": null,
    "reward": 15,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 33, 12, 59, 23],
      ["south", 32, 34, 59, 47],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["island", 43, 25, 49, 31],
      ["pocket", 45, 44, 53, 50],
    ],
  },
  {
    "depth": 18,
    "label": "Cratere della notte polare",
    "plane": "ghiaccio",
    "hazardHint":
        "Due crepacci fiancheggiano una pedana ad anello. Il soffio segue l’ultima posizione marcata, con un ritardo visibile.",
    "waves": [
      ["habitat_ghiaccio_drago_della_notte_polare"],
    ],
    "boss": "habitat_ghiaccio_drago_della_notte_polare",
    "reward": 36,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 31, 9, 59, 23],
      ["south", 35, 34, 59, 44],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["boss-floor", 60, 14, 82, 42],
      ["pocket", 40, 41, 48, 47],
    ],
  },
  {
    "depth": 19,
    "label": "Argine delle urne",
    "plane": "morti",
    "hazardHint":
        "Un carro di urne attraversa la corsia segnando il terreno con una lanterna, poi consente il passaggio.",
    "waves": [
      ["habitat_morti_topo_delle_urne", "habitat_morti_falena_del_sudario"],
      ["blade_skull"],
    ],
    "boss": null,
    "reward": 16,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 32, 14, 59, 23],
      ["south", 33, 34, 59, 47],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["crossing", 35, 25, 56, 30],
      ["pocket", 43, 10, 51, 17],
    ],
  },
  {
    "depth": 20,
    "label": "Ossario del traghetto fermo",
    "plane": "morti",
    "hazardHint":
        "La lastra sfonda un solo riparo dopo tre colpi di campana e apre un percorso invece di sigillarlo.",
    "waves": [
      [
        "habitat_morti_scheletro_del_traghettatore",
        "habitat_morti_ragno_di_falangi",
      ],
      ["habitat_morti_serpente_delle_vertebre"],
    ],
    "boss": null,
    "reward": 16,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 33, 11, 59, 23],
      ["south", 31, 34, 59, 44],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["ring-link", 40, 21, 44, 36],
      ["pocket", 49, 38, 55, 46],
    ],
  },
  {
    "depth": 21,
    "label": "Piazza del corteo senza fine",
    "plane": "morti",
    "hazardHint":
        "La processione percorre corsie numerate. Le navette ferme fanno da ripari fino al termine del raggio.",
    "waves": [
      ["habitat_morti_re_del_corteo_senza_fine"],
    ],
    "boss": "habitat_morti_re_del_corteo_senza_fine",
    "reward": 36,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 31, 8, 59, 23],
      ["south", 34, 34, 59, 47],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["boss-floor", 60, 14, 82, 42],
      ["pocket", 40, 44, 48, 50],
    ],
  },
  {
    "depth": 22,
    "label": "Stanza delle pagine non scritte",
    "plane": "oblio",
    "hazardHint":
        "Una pedana secondaria sbiadisce in due tempi e si ricompone. Il tragitto principale rimane ancorato.",
    "waves": [
      [
        "habitat_oblio_falena_delle_pagine_vuote",
        "habitat_oblio_segugio_senza_ricordo",
      ],
    ],
    "boss": null,
    "reward": 17,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 32, 13, 59, 23],
      ["south", 32, 34, 59, 44],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["island", 43, 25, 49, 31],
      ["pocket", 45, 41, 53, 47],
    ],
  },
  {
    "depth": 23,
    "label": "Scaffale dei nomi rubati",
    "plane": "oblio",
    "hazardHint":
        "L’eco ripete una traiettoria telegrafata. Puoi interrompere il Serpente prima che ricucia le ferite del Segugio.",
    "waves": [
      [
        "habitat_oblio_serpente_dei_nomi_rubati",
        "habitat_oblio_segugio_senza_ricordo",
      ],
      ["habitat_oblio_falena_delle_pagine_vuote"],
    ],
    "boss": null,
    "reward": 17,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 33, 10, 59, 23],
      ["south", 35, 34, 59, 47],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["inner-turn", 37, 28, 48, 36],
      ["return-turn", 45, 23, 49, 30],
    ],
  },
  {
    "depth": 24,
    "label": "Leggio degli ultimi nomi",
    "plane": "oblio",
    "hazardHint":
        "Tre leggii di rame mantengono leggibile l’area centrale; i loro fasci ripetono il movimento già mostrato.",
    "waves": [
      ["habitat_oblio_divoratore_degli_ultimi_nomi"],
    ],
    "boss": "habitat_oblio_divoratore_degli_ultimi_nomi",
    "reward": 36,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 31, 7, 59, 23],
      ["south", 33, 34, 59, 44],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["boss-floor", 60, 14, 82, 42],
      ["pocket", 40, 41, 48, 47],
    ],
  },
  {
    "depth": 25,
    "label": "Deambulatorio dei ceri",
    "plane": "sacro",
    "hazardHint":
        "Steli di cera ardente disegnano i bordi del fascio. Il fianco della Falena si apre prima della cura.",
    "waves": [
      [
        "habitat_sacro_falena_dei_ceri_eterni",
        "habitat_sacro_segugio_delle_reliquie",
      ],
      ["habitat_sacro_scarabeo_dell_altare_solare"],
    ],
    "boss": null,
    "reward": 18,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 32, 12, 59, 23],
      ["south", 31, 34, 59, 47],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["ring-link", 40, 21, 44, 36],
      ["pocket", 49, 41, 55, 49],
    ],
  },
  {
    "depth": 26,
    "label": "Altare del coro diviso",
    "plane": "sacro",
    "hazardHint":
        "Le navate alternano due note. Rompere il riparo intrecciato del Serpente riapre la visuale verso il suo nucleo.",
    "waves": [
      [
        "habitat_sacro_aberrazione_del_coro_diviso",
        "habitat_sacro_serpente_del_sigillo_santo",
      ],
    ],
    "boss": null,
    "reward": 18,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 33, 9, 59, 23],
      ["south", 34, 34, 59, 44],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["keystone", 35, 22, 45, 28],
      ["pocket", 48, 27, 58, 33],
    ],
  },
  {
    "depth": 27,
    "label": "Cantoria del nono giorno",
    "plane": "sacro",
    "hazardHint":
        "Tre archi proiettano note visibili sul pavimento. Puoi sempre trovare una nicchia tra gli archi attivi.",
    "waves": [
      ["secret_vaelis"],
    ],
    "boss": "secret_vaelis",
    "reward": 36,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 31, 14, 59, 23],
      ["south", 32, 34, 59, 47],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["boss-floor", 60, 14, 82, 42],
      ["pocket", 40, 44, 48, 50],
    ],
  },
  {
    "depth": 28,
    "label": "Atrio dei riflessi obliqui",
    "plane": "shadow_hell",
    "hazardHint":
        "Un riflesso conserva per un istante l’ultima direzione del Segugio. Il margine tratteggiato mostra il punto in cui si ferma.",
    "waves": [
      [
        "habitat_shadow_hell_segugio_dal_riflesso_obliterato",
        "habitat_shadow_hell_falena_dell_aureola_infetta",
      ],
    ],
    "boss": null,
    "reward": 19,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 32, 11, 59, 23],
      ["south", 35, 34, 59, 44],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["crossing", 35, 25, 56, 30],
      ["pocket", 43, 7, 51, 14],
    ],
  },
  {
    "depth": 29,
    "label": "Sentiero dei sigilli corrotti",
    "plane": "shadow_hell",
    "hazardHint":
        "Il reticolo proietta un’unica diagonale per battito. Aggira i sigilli tra un’emissione e l’altra.",
    "waves": [
      [
        "habitat_shadow_hell_ragno_dei_sigilli_corrotti",
        "habitat_shadow_hell_serpente_dell_ombra_diabolica",
      ],
      ["habitat_shadow_hell_falena_dell_aureola_infetta"],
    ],
    "boss": null,
    "reward": 19,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 33, 8, 59, 23],
      ["south", 33, 34, 59, 47],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["inner-turn", 37, 28, 48, 36],
      ["return-turn", 45, 23, 49, 30],
    ],
  },
  {
    "depth": 30,
    "label": "Quadrante della meridiana",
    "plane": "shadow_hell",
    "hazardHint":
        "Due lati della sala recano rune complementari. Una sola coppia indica il prossimo settore oscurato.",
    "waves": [
      ["secret_cartografo"],
    ],
    "boss": "secret_cartografo",
    "reward": 36,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 31, 13, 59, 23],
      ["south", 31, 34, 59, 44],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["boss-floor", 60, 14, 82, 42],
      ["pocket", 40, 41, 48, 47],
    ],
  },
  {
    "depth": 31,
    "label": "Scaloni delle falene del giudizio",
    "plane": "vero_inferno",
    "hazardHint":
        "Le braci saltano gradone per gradone. Due falsi gradoni tremano prima di spegnersi, senza tagliare la via centrale.",
    "waves": [
      [
        "habitat_vero_inferno_falena_dell_ultimo_giudizio",
        "habitat_vero_inferno_falena_dell_ultimo_giudizio",
      ],
      ["habitat_vero_inferno_falena_dell_ultimo_giudizio"],
    ],
    "boss": null,
    "reward": 20,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 32, 10, 59, 23],
      ["south", 34, 34, 59, 47],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["island", 43, 25, 49, 31],
      ["pocket", 45, 44, 53, 50],
    ],
  },
  {
    "depth": 32,
    "label": "Soglia della prima fiamma",
    "plane": "vero_inferno",
    "hazardHint":
        "Il Sovrano della fiamma originaria presidia il penultimo varco da solo. Il calore fa brillare i bordi dei ripari prima dei suoi affondi.",
    "waves": [
      ["habitat_vero_inferno_sovrano_della_fiamma_originaria"],
    ],
    "boss": "habitat_vero_inferno_sovrano_della_fiamma_originaria",
    "reward": 36,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 33, 7, 59, 23],
      ["south", 32, 34, 59, 44],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["crossing", 35, 25, 56, 30],
      ["pocket", 43, 3, 51, 10],
    ],
  },
  {
    "depth": 33,
    "label": "Officina della soglia inversa",
    "plane": "vero_inferno",
    "hazardHint":
        "Quattro ingressi del nucleo sono legati visibilmente ad ancore esterne. Le fasi cambiano l’area sicura e l’apertura del nucleo.",
    "waves": [
      ["secret_iridefice"],
    ],
    "boss": "secret_iridefice",
    "reward": 0,
    "platforms": [
      ["arrival", 2, 21, 16, 34],
      ["threshold", 14, 25, 25, 30],
      ["hub", 24, 18, 37, 37],
      ["north", 31, 12, 59, 23],
      ["south", 35, 34, 59, 47],
      ["west-join", 54, 22, 62, 36],
      ["gate", 62, 22, 82, 34],
      ["boss-floor", 60, 12, 82, 42],
      ["north-niche", 66, 8, 72, 15],
      ["south-niche", 66, 39, 72, 46],
    ],
  },
];

const _liteSecretBossData = {
  "secret_innesto": {
    "name": "Dendral, custode dell’innesto",
    "vitality": 0.66,
    "phases": [
      {
        "enterAtHpFraction": 1,
        "rotation": ["traccia", "presa"],
        "onEnter": null,
      },
      {
        "enterAtHpFraction": 0.45,
        "rotation": ["presa", "traccia", "resina"],
        "onEnter": null,
      },
    ],
    "moves": {
      "traccia": {
        "id": "traccia",
        "name": "Traccia dei sarmenti",
        "pattern": "staggeredCorridors",
        "telegraphSeconds": 1.05,
        "recoverySeconds": 0.86,
        "counterplay":
            "Passa nella corsia centrale mentre i due sarmenti esterni si chiudono.",
        "laneWidth": 1.7,
        "strikes": 2,
      },
      "presa": {
        "id": "presa",
        "name": "Innesto a uncino",
        "pattern": "pullLine",
        "telegraphSeconds": 0.94,
        "recoverySeconds": 1.2,
        "counterplay":
            "Scarta nel fianco al lampo del rame per raggiungere il ventre.",
        "reach": 7.2,
        "width": 1.2,
        "pullMeters": 2.2,
      },
      "resina": {
        "id": "resina",
        "name": "Bolla di resina",
        "pattern": "stationaryShield",
        "telegraphSeconds": 0.8,
        "recoverySeconds": 1.15,
        "counterplay":
            "Esca l’uncino, poi spezza la bolla che protegge solo il fronte.",
        "shieldFraction": 0.14,
        "duration": 2.2,
      },
    },
  },
  "habitat_sotterraneo_maggiore_regina_delle_montagne_rovesciate": {
    "name": "Regina delle montagne rovesciate",
    "vitality": 0.72,
    "phases": [
      {
        "enterAtHpFraction": 1,
        "rotation": ["urto", "piastre"],
        "onEnter": null,
      },
      {
        "enterAtHpFraction": 0.5,
        "rotation": ["urto", "urto", "piastre"],
        "onEnter": null,
      },
    ],
    "moves": {
      "urto": {
        "id": "urto",
        "name": "Urto della parete",
        "pattern": "chargeRail",
        "telegraphSeconds": 1.0,
        "recoverySeconds": 1.1,
        "counterplay": "Avvicinati lateralmente dopo l’urto.",
        "travel": 8.0,
        "collisionRadius": 1.2,
      },
      "piastre": {
        "id": "piastre",
        "name": "Piastre sovrapposte",
        "pattern": "stationaryShield",
        "telegraphSeconds": 0.85,
        "recoverySeconds": 0.93,
        "counterplay": "Colpisci la cerniera ventrale.",
        "shieldFraction": 0.18,
        "duration": 2.75,
      },
    },
  },
  "habitat_affogato_regina_degli_abissi_respirabili": {
    "name": "Regina degli abissi respirabili",
    "vitality": 0.77,
    "phases": [
      {
        "enterAtHpFraction": 1,
        "rotation": ["onda", "piastre"],
        "onEnter": null,
      },
      {
        "enterAtHpFraction": 0.5,
        "rotation": ["piastre", "onda", "marea"],
        "onEnter": null,
      },
    ],
    "moves": {
      "onda": {
        "id": "onda",
        "name": "Onda di risacca",
        "pattern": "annularHazard",
        "telegraphSeconds": 0.96,
        "recoverySeconds": 0.94,
        "counterplay":
            "Rimani vicino al centro della spirale o allontanati oltre il disco esterno.",
        "inner": 2.4,
        "outer": 5.8,
      },
      "piastre": {
        "id": "piastre",
        "name": "Piastre sovrapposte",
        "pattern": "stationaryShield",
        "telegraphSeconds": 0.83,
        "recoverySeconds": 0.95,
        "counterplay": "Raggiungi il fianco scoperto durante la chiusura.",
        "shieldFraction": 0.14,
        "duration": 2.4,
      },
      "marea": {
        "id": "marea",
        "name": "Strappo di marea",
        "pattern": "crossCurrent",
        "telegraphSeconds": 1.22,
        "recoverySeconds": 1.14,
        "counterplay":
            "Attraversa una sporgenza asciutta per annullare la spinta.",
        "channelWidth": 2.0,
        "pullMeters": 2.0,
      },
    },
  },
  "habitat_isole_regina_dei_nidi_tempestosi": {
    "name": "Regina dei nidi tempestosi",
    "vitality": 0.83,
    "phases": [
      {
        "enterAtHpFraction": 1,
        "rotation": ["ventaglio", "piastre"],
        "onEnter": null,
      },
      {
        "enterAtHpFraction": 0.58,
        "rotation": ["innesto_vento", "ventaglio", "piastre"],
        "onEnter": null,
      },
    ],
    "moves": {
      "ventaglio": {
        "id": "ventaglio",
        "name": "Sferzata del nido",
        "pattern": "projectileFan",
        "telegraphSeconds": 0.83,
        "recoverySeconds": 1.0,
        "counterplay": "Scegli un intervallo tra le lame prima dello scatto.",
        "rays": 5,
        "fanDegrees": 78,
      },
      "piastre": {
        "id": "piastre",
        "name": "Piastre sovrapposte",
        "pattern": "stationaryShield",
        "telegraphSeconds": 0.84,
        "recoverySeconds": 0.92,
        "counterplay": "Aggira le membrane piegate sul fronte.",
        "shieldFraction": 0.14,
        "duration": 2,
      },
      "innesto_vento": {
        "id": "innesto_vento",
        "name": "Raffica della deposizione",
        "pattern": "movingRectangles",
        "telegraphSeconds": 1.37,
        "recoverySeconds": 1.17,
        "counterplay":
            "Scegli il bordo con le vele immobili e aspetta il ritorno della calma.",
        "rectCount": 2,
        "width": 2.5,
      },
    },
  },
  "secret_argine09": {
    "name": "Argine-09, ispettore delle rotaie",
    "vitality": 0.88,
    "phases": [
      {
        "enterAtHpFraction": 1,
        "rotation": ["rotaia", "serra"],
        "onEnter": null,
      },
      {
        "enterAtHpFraction": 0.6,
        "rotation": ["serra", "rotaia", "massa"],
        "onEnter": null,
      },
      {
        "enterAtHpFraction": 0.24,
        "rotation": ["massa", "serra", "rotaia"],
        "onEnter": null,
      },
    ],
    "moves": {
      "rotaia": {
        "id": "rotaia",
        "name": "Carro di prova",
        "pattern": "chargeRail",
        "telegraphSeconds": 1.05,
        "recoverySeconds": 1.08,
        "counterplay": "Spostati tra le traversine, fuori dal binario acceso.",
        "travel": 10,
        "collisionRadius": 1.4,
      },
      "serra": {
        "id": "serra",
        "name": "Pinze di sovraccarico",
        "pattern": "doubleSwipe",
        "telegraphSeconds": 0.96,
        "recoverySeconds": 1.18,
        "counterplay":
            "I morsetti lampeggiano uno alla volta; scarta verso il morsetto che ha già colpito.",
        "sweepDegrees": 110,
        "strikes": 2,
        "secondDelay": 0.37,
      },
      "massa": {
        "id": "massa",
        "name": "Messa a terra",
        "pattern": "destructibleAnchors",
        "telegraphSeconds": 1.3,
        "recoverySeconds": 1.42,
        "counterplay":
            "Spezza un isolatore per aprire la piastra oppure riparati nel terzo settore spento.",
        "anchorCount": 2,
        "openSeconds": 2.6,
        "failSeconds": 5,
      },
    },
  },
  "habitat_ghiaccio_drago_della_notte_polare": {
    "name": "Drago della notte polare",
    "vitality": 0.96,
    "phases": [
      {
        "enterAtHpFraction": 1,
        "rotation": ["soffio", "piastre"],
        "onEnter": null,
      },
      {
        "enterAtHpFraction": 0.5,
        "rotation": ["crepa", "soffio", "piastre"],
        "onEnter": null,
      },
    ],
    "moves": {
      "soffio": {
        "id": "soffio",
        "name": "Soffio polare",
        "pattern": "lockedBeam",
        "telegraphSeconds": 1.18,
        "recoverySeconds": 1.05,
        "counterplay":
            "Scarta dopo che il lucore del ventre smette di seguire la mira.",
        "beamWidth": 1.7,
        "beamSeconds": 0.78,
      },
      "piastre": {
        "id": "piastre",
        "name": "Piastre sovrapposte",
        "pattern": "stationaryShield",
        "telegraphSeconds": 0.76,
        "recoverySeconds": 1.06,
        "counterplay":
            "Colpisci da una lastra asciutta quando la piastra ruota.",
        "shieldFraction": 0.16,
        "duration": 2.0,
      },
      "crepa": {
        "id": "crepa",
        "name": "Doppia aurora",
        "pattern": "staggeredCorridors",
        "telegraphSeconds": 1.14,
        "recoverySeconds": 0.98,
        "counterplay": "Cambia lastra fra il primo e il secondo bagliore.",
        "laneWidth": 1.85,
        "strikes": 2,
      },
    },
  },
  "habitat_morti_re_del_corteo_senza_fine": {
    "name": "Re del corteo senza fine",
    "vitality": 1.02,
    "phases": [
      {
        "enterAtHpFraction": 1,
        "rotation": ["raggio", "piastre"],
        "onEnter": null,
      },
      {
        "enterAtHpFraction": 0.42,
        "rotation": ["corteo", "raggio", "piastre"],
        "onEnter": null,
      },
    ],
    "moves": {
      "raggio": {
        "id": "raggio",
        "name": "Raggio necromantico",
        "pattern": "lockedBeam",
        "telegraphSeconds": 1.14,
        "recoverySeconds": 1.2,
        "counterplay": "Usa la navetta come riparo o aggira il raggio.",
        "beamWidth": 1.45,
        "beamSeconds": 0.85,
      },
      "piastre": {
        "id": "piastre",
        "name": "Piastre sovrapposte",
        "pattern": "stationaryShield",
        "telegraphSeconds": 0.88,
        "recoverySeconds": 1.03,
        "counterplay": "Punta alla giuntura mentre le piastre convergono.",
        "shieldFraction": 0.17,
        "duration": 2.25,
      },
      "corteo": {
        "id": "corteo",
        "name": "Corteo incrociato",
        "pattern": "movingRectangles",
        "telegraphSeconds": 1.28,
        "recoverySeconds": 1.08,
        "counterplay": "Attraversa la prima corsia appena passa la bara.",
        "rectCount": 3,
        "width": 1.75,
      },
    },
  },
  "habitat_oblio_divoratore_degli_ultimi_nomi": {
    "name": "Divoratore degli ultimi nomi",
    "vitality": 1.08,
    "phases": [
      {
        "enterAtHpFraction": 1,
        "rotation": ["orlo", "piastre"],
        "onEnter": null,
      },
      {
        "enterAtHpFraction": 0.49,
        "rotation": ["eco", "orlo", "piastre"],
        "onEnter": null,
      },
    ],
    "moves": {
      "orlo": {
        "id": "orlo",
        "name": "Orlo della cancellatura",
        "pattern": "crossCurrent",
        "telegraphSeconds": 1.18,
        "recoverySeconds": 1.18,
        "counterplay": "Fermati sul lato graffiato del segno, fuori dal getto.",
        "channelWidth": 1.7,
        "pullMeters": 1.35,
      },
      "piastre": {
        "id": "piastre",
        "name": "Piastre sovrapposte",
        "pattern": "stationaryShield",
        "telegraphSeconds": 0.76,
        "recoverySeconds": 0.96,
        "counterplay": "Aggira l’ombra mentre le due placche si incontrano.",
        "shieldFraction": 0.17,
        "duration": 2.1,
      },
      "eco": {
        "id": "eco",
        "name": "Restituzione del nome",
        "pattern": "telegraphedReplay",
        "telegraphSeconds": 1.35,
        "recoverySeconds": 1.16,
        "counterplay":
            "Esci dal tracciato delle impronte mostrate, che resta congelato prima del colpo.",
        "historySeconds": 1.2,
        "marks": 4,
      },
    },
  },
  "secret_vaelis": {
    "name": "Vaelis, cantore del nono giorno",
    "vitality": 1.15,
    "phases": [
      {
        "enterAtHpFraction": 1,
        "rotation": ["esteso", "nota"],
        "onEnter": null,
      },
      {
        "enterAtHpFraction": 0.56,
        "rotation": ["nota", "diapason", "esteso"],
        "onEnter": null,
      },
      {
        "enterAtHpFraction": 0.23,
        "rotation": ["diapason", "nota", "esteso"],
        "onEnter": null,
      },
    ],
    "moves": {
      "esteso": {
        "id": "esteso",
        "name": "Arco di cantoria",
        "pattern": "crossCurrent",
        "telegraphSeconds": 1.03,
        "recoverySeconds": 1.2,
        "counterplay": "Passa oltre l’arco di ottone che è rimasto spento.",
        "channelWidth": 1.9,
        "pullMeters": 1.2,
      },
      "nota": {
        "id": "nota",
        "name": "Nota sotto la lingua",
        "pattern": "lockedBeam",
        "telegraphSeconds": 1.28,
        "recoverySeconds": 1.3,
        "counterplay":
            "Lascia il quadrante della luce subito dopo il secondo rintocco.",
        "beamWidth": 1.4,
        "beamSeconds": 0.8,
      },
      "diapason": {
        "id": "diapason",
        "name": "Diapason divisi",
        "pattern": "pairedCones",
        "telegraphSeconds": 1.25,
        "recoverySeconds": 1.4,
        "counterplay":
            "Ripara nella nicchia tra i due coni; in squadra basta una posizione sicura per ciascuno.",
        "coneDegrees": 54,
        "safeArcDegrees": 60,
      },
    },
  },
  "secret_cartografo": {
    "name": "Cartografo dell’ombra",
    "vitality": 1.21,
    "phases": [
      {
        "enterAtHpFraction": 1,
        "rotation": ["riga", "fuga"],
        "onEnter": null,
      },
      {
        "enterAtHpFraction": 0.55,
        "rotation": ["specchio", "riga", "fuga"],
        "onEnter": null,
      },
      {
        "enterAtHpFraction": 0.2,
        "rotation": ["fuga", "specchio", "riga"],
        "onEnter": null,
      },
    ],
    "moves": {
      "riga": {
        "id": "riga",
        "name": "Meridiana tagliente",
        "pattern": "staggeredCorridors",
        "telegraphSeconds": 1.17,
        "recoverySeconds": 1.3,
        "counterplay":
            "La riga tratteggiata è l’eco successiva, quella piena colpisce per prima.",
        "laneWidth": 1.35,
        "strikes": 2,
      },
      "fuga": {
        "id": "fuga",
        "name": "Fuga sul quadrante",
        "pattern": "oppositeJumps",
        "telegraphSeconds": 1.21,
        "recoverySeconds": 1.16,
        "counterplay":
            "Lascia entrambi i punti marcati e torna quando la sagoma tocca terra.",
        "jumpMeters": 6.4,
        "impacts": 2,
      },
      "specchio": {
        "id": "specchio",
        "name": "Impronta rovesciata",
        "pattern": "telegraphedReplay",
        "telegraphSeconds": 1.27,
        "recoverySeconds": 1.46,
        "counterplay":
            "Lo specchio ripete l’ultima carica del Cartografo, collaudabile senza predire la mossa altrui.",
        "historySeconds": 1.4,
        "marks": 5,
      },
    },
  },
  "habitat_vero_inferno_sovrano_della_fiamma_originaria": {
    "name": "Sovrano della fiamma originaria",
    "vitality": 1.13,
    "phases": [
      {
        "enterAtHpFraction": 1,
        "rotation": ["affondo", "piastre"],
        "onEnter": null,
      },
      {
        "enterAtHpFraction": 0.5,
        "rotation": ["croce", "affondo", "piastre"],
        "onEnter": null,
      },
    ],
    "moves": {
      "affondo": {
        "id": "affondo",
        "name": "Affondo delle braci",
        "pattern": "chargeRail",
        "telegraphSeconds": 1.09,
        "recoverySeconds": 1.24,
        "counterplay":
            "Scarta dietro i ripari appena il solco smette di seguire.",
        "travel": 9.1,
        "collisionRadius": 1.35,
      },
      "piastre": {
        "id": "piastre",
        "name": "Piastre sovrapposte",
        "pattern": "stationaryShield",
        "telegraphSeconds": 0.82,
        "recoverySeconds": 1.25,
        "counterplay": "Cambia fronte durante il recupero.",
        "shieldFraction": 0.17,
        "duration": 2.25,
      },
      "croce": {
        "id": "croce",
        "name": "Incrocio nella cenere",
        "pattern": "staggeredCorridors",
        "telegraphSeconds": 1.22,
        "recoverySeconds": 1.17,
        "counterplay":
            "La fascia sottile si spegne per prima e diventa il primo riparo.",
        "laneWidth": 1.65,
        "strikes": 2,
      },
    },
  },
  "secret_iridefice": {
    "name": "Iridefice, architetto della soglia inversa",
    "vitality": 1.34,
    "phases": [
      {
        "enterAtHpFraction": 1,
        "rotation": ["orlo", "esterno"],
        "onEnter": null,
      },
      {
        "enterAtHpFraction": 0.68,
        "rotation": ["catene", "chiusura", "orlo"],
        "onEnter": "Collega a turno due coppie di ancore al cuore.",
      },
      {
        "enterAtHpFraction": 0.3,
        "rotation": ["chiusura", "frattura", "orlo"],
        "onEnter":
            "Sposta le nicchie sicure e mantieni il centro raggiungibile.",
      },
    ],
    "moves": {
      "orlo": {
        "id": "orlo",
        "name": "Orlo del diaframma",
        "pattern": "rotatingBars",
        "telegraphSeconds": 1.15,
        "recoverySeconds": 1.1,
        "counterplay":
            "Segui il limite tratteggiato con due movimenti brevi verso la nicchia più vicina.",
        "bars": 2,
        "width": 1.2,
        "arcDegrees": 82,
        "sweepSeconds": 1.15,
      },
      "esterno": {
        "id": "esterno",
        "name": "Battuta del contrappeso",
        "pattern": "annularHazard",
        "telegraphSeconds": 0.98,
        "recoverySeconds": 1.08,
        "counterplay":
            "Tieni il nucleo tra te e il bordo oppure esci dall’anello prima del colpo.",
        "inner": 2.7,
        "outer": 5.5,
      },
      "catene": {
        "id": "catene",
        "name": "Ancore del rovescio",
        "pattern": "linkedAnchors",
        "telegraphSeconds": 1.6,
        "recoverySeconds": 1.55,
        "counterplay":
            "Spezza una delle due ancore attive per cambiare la fessura del diaframma e aprire il nucleo. Una via protetta rimane anche se ne ignori entrambe.",
        "anchorCount": 4,
        "activeCount": 2,
        "switchesOneAnchor": true,
        "openSeconds": 2.8,
        "pulseDelaySeconds": 2.4,
        "anchors": [
          [62, 15],
          [76, 15],
          [62, 38],
          [76, 38],
        ],
      },
      "chiusura": {
        "id": "chiusura",
        "name": "Chiusura dell’iride",
        "pattern": "invertingSectors",
        "telegraphSeconds": 1.42,
        "recoverySeconds": 1.35,
        "counterplay":
            "Prima luce diagonale e poi luce ortogonale. Rimani vicino al margine spento per cambiare settore dopo il primo impulso.",
        "safeArcDegrees": 56,
        "pulses": 2,
        "gapSeconds": 0.9,
        "safeSelection": [
          ["northeast", "southwest"],
          ["north", "south"],
        ],
        "centerImmuneMeters": 1.15,
      },
      "frattura": {
        "id": "frattura",
        "name": "Frattura del contrappeso",
        "pattern": "timedCoreAndEcho",
        "telegraphSeconds": 1.58,
        "recoverySeconds": 1.5,
        "counterplay":
            "Lascia i segni congelati, poi rientra entro la finestra bianca. Il nucleo resta aperto anche se sei solo.",
        "markCount": 3,
        "markRadius": 1.25,
        "impactGapSeconds": 0.38,
        "openSeconds": 3.2,
      },
    },
  },
};

const _liteSecretSpeciesNames = {
  "affogato_razziatore_delle_fronde": "Razziatore delle Fronde",
  "affogato_tessitore_della_corrente_variante_spirituale":
      "Undathread Spirituale",
  "base_affogato_04": "Carpa Lanterna",
  "base_foresta_02": "Riccio di Ambra Viva",
  "base_foresta_03": "Volpe delle Radici",
  "base_sotterraneo_01": "Granchio di Basalto",
  "base_sotterraneo_02": "Pipistrello Risonante",
  "base_sotterraneo_03": "Scarabeo Ferrigno",
  "base_sotterraneo_10": "Lucertola Scavatrice",
  "blade_skull": "Teschio della Lama",
  "eiva_razza_cisterne_variante_natura":
      "Razza delle cisterne Delle radichette",
  "eiva_serracapo_mosaici_variante_acqua": "Malleysaw Della marea chiara",
  "habitat_affogato_granchio_delle_anfore": "Granchio delle anfore",
  "habitat_affogato_medusa_del_porto_nero": "Medusa del porto nero",
  "habitat_affogato_regina_degli_abissi_respirabili":
      "Regina degli abissi respirabili",
  "habitat_foresta_elementale_gufo_della_nebbia_viva": "Gufo della nebbia viva",
  "habitat_foresta_elementale_mantide_dell_aureola": "Mantide dell’aureola",
  "habitat_foresta_elementale_pantera_del_sottobosco_oscuro":
      "Pantera del sottobosco oscuro",
  "habitat_foresta_elementale_scarabeo_del_prisma": "Scarabeo del prisma",
  "habitat_foresta_elementale_tartaruga_delle_radici": "Tartaruga delle radici",
  "habitat_ghiaccio_drago_della_notte_polare": "Drago della notte polare",
  "habitat_ghiaccio_granchio_del_lago_cieco": "Granchio del lago cieco",
  "habitat_ghiaccio_lumaca_della_brina_cava": "Lumaca della brina cava",
  "habitat_ghiaccio_ragno_del_cristallo_gelato": "Ragno del cristallo gelato",
  "habitat_ghiaccio_regina_del_disgelo_nero": "Regina del disgelo nero",
  "habitat_ghiaccio_riccio_delle_schegge_pallide":
      "Riccio delle schegge pallide",
  "habitat_ghiaccio_tessitrice_delle_aurore": "Tessitrice delle aurore",
  "habitat_isole_falena_dei_cristalli_di_pioggia":
      "Falena dei cristalli di pioggia",
  "habitat_isole_razza_del_cielo_basso": "Razza del cielo basso",
  "habitat_isole_regina_dei_nidi_tempestosi": "Regina dei nidi tempestosi",
  "habitat_morti_falena_del_sudario": "Falena del sudario",
  "habitat_morti_ragno_di_falangi": "Ragno di falangi",
  "habitat_morti_re_del_corteo_senza_fine": "Re del corteo senza fine",
  "habitat_morti_scheletro_del_traghettatore": "Scheletro del traghettatore",
  "habitat_morti_serpente_delle_vertebre": "Serpente delle vertebre",
  "habitat_morti_topo_delle_urne": "Topo delle urne",
  "habitat_oblio_divoratore_degli_ultimi_nomi": "Divoratore degli ultimi nomi",
  "habitat_oblio_falena_delle_pagine_vuote": "Falena delle pagine vuote",
  "habitat_oblio_segugio_senza_ricordo": "Segugio senza ricordo",
  "habitat_oblio_serpente_dei_nomi_rubati": "Serpente dei nomi rubati",
  "habitat_postea_anguilla_del_trasformatore": "Anguilla del trasformatore",
  "habitat_postea_falena_al_neon_runico": "Falena al neon runico",
  "habitat_postea_granchio_delle_rotaie": "Granchio delle rotaie",
  "habitat_postea_mantide_a_pistoni": "Mantide a pistoni",
  "habitat_postea_ratto_portabatterie": "Ratto portabatterie",
  "habitat_postea_regina_delle_officine": "Regina delle officine",
  "habitat_sacro_aberrazione_del_coro_diviso": "Aberrazione del coro diviso",
  "habitat_sacro_falena_dei_ceri_eterni": "Falena dei ceri eterni",
  "habitat_sacro_scarabeo_dell_altare_solare": "Scarabeo dell’altare solare",
  "habitat_sacro_segugio_delle_reliquie": "Segugio delle reliquie",
  "habitat_sacro_serpente_del_sigillo_santo": "Serpente del sigillo santo",
  "habitat_shadow_hell_falena_dell_aureola_infetta":
      "Falena dell’aureola infetta",
  "habitat_shadow_hell_ragno_dei_sigilli_corrotti":
      "Ragno dei sigilli corrotti",
  "habitat_shadow_hell_segugio_dal_riflesso_obliterato":
      "Segugio dal riflesso obliterato",
  "habitat_shadow_hell_serpente_dell_ombra_diabolica":
      "Serpente dell’ombra diabolica",
  "habitat_sotterraneo_maggiore_pipistrello_del_buio_minerale":
      "Pipistrello del buio minerale",
  "habitat_sotterraneo_maggiore_regina_delle_montagne_rovesciate":
      "Regina delle montagne rovesciate",
  "habitat_sotterraneo_maggiore_rospo_del_ferro_lunare":
      "Rospo del ferro lunare",
  "habitat_vero_inferno_falena_dell_ultimo_giudizio":
      "Falena dell’ultimo giudizio",
  "habitat_vero_inferno_sovrano_della_fiamma_originaria":
      "Sovrano della fiamma originaria",
  "smiling_storm": "Tempesta Sorridente",
};
