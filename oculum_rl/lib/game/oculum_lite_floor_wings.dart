part of 'oculum_lite_run.dart';

enum LiteFloorWingTerrain {
  local(''),
  flyingIslands('Isole volanti'),
  drownedRealm('Regno Affogato');

  const LiteFloorWingTerrain(this.label);
  final String label;
}

typedef _FloorWingLayout = ({
  List<LiteFloorPlatform> platforms,
  List<LiteFloorPlatform> rooms,
});

class _LiteFloorWingsState {
  String? arena;
  int visited = 0;
  int? unattributedRooms;
  final enemies = <int>{};
  final rooms = <int, int>{};
  final species = <int, String>{};

  void reset(String? room) {
    arena = room;
    visited = 0;
    unattributedRooms = null;
    enemies.clear();
    rooms.clear();
    species.clear();
  }
}

extension LiteFloorWings on LiteRun {
  static const double _floorWingsWidth = 132;
  static const _combatWingCount = 3;
  static const _maxWingDefenders = 3;
  static final _layouts = List<_FloorWingLayout>.generate(4, _makeFloorWings);
  static final _terrain = Expando<Map<int, List<LiteFloorPlatform>>>();

  bool get _canBuildFloorWings =>
      _expandedArea && !_deepChamber && !inSecretAct && !usesSubArena;

  bool get hasFloorWings =>
      _canBuildFloorWings && _floorWings.arena == inputArena;

  int get _floorWingEdition => (seed ^ (seed >> 4) ^ (stage * 139)) & 3;

  LiteFloorWingTerrain floorWingTerrain(LiteMapSector sector) {
    if (!hasFloorWings) return LiteFloorWingTerrain.local;
    return switch (sector) {
      LiteMapSector.alaAlta =>
        _floorWingEdition.isEven
            ? LiteFloorWingTerrain.flyingIslands
            : LiteFloorWingTerrain.drownedRealm,
      LiteMapSector.alaBassa =>
        _floorWingEdition.isEven
            ? LiteFloorWingTerrain.drownedRealm
            : LiteFloorWingTerrain.flyingIslands,
      _ => LiteFloorWingTerrain.local,
    };
  }

  LiteFloorWingTerrain floorWingTerrainAt(Point<double> point) =>
      floorWingTerrain(floorSectorAt(point) ?? LiteMapSector.ingresso);

  Iterable<LiteBush> _floorWingBushes(
    LiteBushKind local,
    bool alternate,
  ) sync* {
    for (final (index, room) in _layouts[_floorWingEdition].rooms.indexed) {
      final kind = switch (floorWingTerrain(room.sector)) {
        LiteFloorWingTerrain.flyingIslands => LiteBushKind.nuvola,
        LiteFloorWingTerrain.drownedRealm => LiteBushKind.corallo,
        LiteFloorWingTerrain.local => local,
      };
      final width = room.right - room.left;
      final height = room.bottom - room.top;
      for (var i = 0; i < 2; i++) {
        final left = i == 0;
        final nearTop = left != alternate;
        yield LiteBush(
          3 + index * 2 + i,
          kind,
          Point(
            room.left + width * (left ? .24 : .75),
            room.top + height * (nearTop ? .28 : .73),
          ),
          left ? 1.42 : 1.66,
          left ? .88 : 1.03,
        );
      }
    }
  }

  static const _flyingWingRoster = [
    'habitat_isole_razza_del_cielo_basso',
    'habitat_isole_falena_dei_cristalli_di_pioggia',
  ];
  static const _drownedWingRoster = [
    'base_affogato_04',
    'habitat_affogato_granchio_delle_anfore',
    'eiva_razza_cisterne_variante_natura',
  ];
  static const _drownedWingRosterWithPools = [..._drownedWingRoster, _frondRaiderId];

  List<String> _wingRoster(LiteFloorWingTerrain terrain) => switch (terrain) {
    LiteFloorWingTerrain.local => const [],
    LiteFloorWingTerrain.flyingIslands => _flyingWingRoster,
    LiteFloorWingTerrain.drownedRealm => canonicalEncounters
        ? _drownedWingRosterWithPools
        : _drownedWingRoster,
  };

  bool _isDrownedWingSpecies(String species) =>
      _drownedWingRoster.contains(species) ||
      canonicalEncounters && species == _frondRaiderId;

  Set<String> get floorWingCreatureRoster => hasFloorWings
      ? {..._flyingWingRoster, ..._wingRoster(LiteFloorWingTerrain.drownedRealm)}
      : const {};

  bool _floorWingMayPursue(LiteEnemy enemy, Point<double> target) {
    final species = _floorWings.species[enemy.id];
    if (species == null) return true;
    final terrain = _isDrownedWingSpecies(species)
        ? LiteFloorWingTerrain.drownedRealm
        : LiteFloorWingTerrain.flyingIslands;
    return floorWingTerrainAt(target) == terrain;
  }

  Map<String, Object?> get _floorWingsFrame => {
    'arena': _floorWings.arena,
    'visited': _floorWings.visited,
    if (_floorWings.enemies.isNotEmpty) 'enemies': _floorWings.enemies.toList(),
    if (_floorWings.rooms.isNotEmpty)
      'rooms': _floorWings.rooms.map((id, wing) => MapEntry('$id', wing)),
    'unattributedRooms': ?_floorWings.unattributedRooms,
    if (_floorWings.species.isNotEmpty)
      'species': {
        for (final entry in _floorWings.species.entries)
          if (_floorWings.enemies.contains(entry.key))
            '${entry.key}': [
              entry.value,
              _secretMoves[entry.key],
              _secretMoveRound[entry.key] ?? 0,
            ],
      },
  };

  static _FloorWingLayout _makeFloorWings(int variant) {
    final highAnnex = variant.isEven;
    final shifted = variant >= 2;
    final north = LiteFloorPlatform(
      LiteMapSector.alaAlta,
      shifted ? 59.5 : 59.0,
      shifted ? 3.2 : 2.2,
      shifted ? 80.4 : 79.2,
      14.8,
    );
    final south = LiteFloorPlatform(
      LiteMapSector.alaBassa,
      shifted ? 59.1 : 58.65,
      39.2,
      shifted ? 82.2 : 80.5,
      shifted ? 51.2 : 52.4,
    );
    final court = LiteFloorPlatform(
      LiteMapSector.corteEst,
      86,
      shifted ? 17.65 : 18.1,
      112.05,
      shifted ? 36.05 : 35.5,
    );
    final annex = LiteFloorPlatform(
      LiteMapSector.annessoEst,
      113.5,
      highAnnex ? 2.4 : 38.5,
      128.85,
      highAnnex ? 15.5 : 51.6,
    );
    LiteFloorPlatform bridge(
      LiteMapSector sector,
      double left,
      double top,
      double right,
      double bottom,
    ) => LiteFloorPlatform(sector, left, top, right, bottom, bridge: true);
    final yNorth = shifted ? 10.6 : 8.3;
    final xNorth = shifted ? 93.5 : 91.9;
    final ySouth = shifted ? 43.45 : 45.35;
    final xSouth = shifted ? 95.2 : 94.6;
    final rooms = List<LiteFloorPlatform>.unmodifiable([
      north,
      south,
      court,
      annex,
    ]);
    return (
      rooms: rooms,
      platforms: List<LiteFloorPlatform>.unmodifiable([
        ...rooms,
        bridge(north.sector, 46.3, 11.45, 49.0, 17.4),
        bridge(north.sector, 48.25, 10.95, 60.2, 13.95),
        bridge(south.sector, 46.35, 36.95, 49.15, 43.1),
        bridge(south.sector, 48.45, 40.7, 60.0, 43.7),
        bridge(north.sector, 69.0, 14.25, 72.25, 18.3),
        bridge(north.sector, 77.5, yNorth, xNorth + 2.8, yNorth + 2.95),
        bridge(court.sector, xNorth, yNorth + 2.35, xNorth + 2.8, 18.85),
        bridge(south.sector, 67.2, 36.5, 70.45, 39.95),
        bridge(south.sector, 79, ySouth, xSouth + 2.8, ySouth + 2.98),
        bridge(court.sector, xSouth, 34.8, xSouth + 2.8, ySouth + .7),
        bridge(court.sector, 81.8, 25.55, 87.0, 28.75),
        bridge(
          annex.sector,
          110.9,
          highAnnex ? 21.45 : 29.65,
          121.9,
          highAnnex ? 24.45 : 32.65,
        ),
        bridge(
          annex.sector,
          119.0,
          highAnnex ? 14.95 : 31.95,
          121.9,
          highAnnex ? 22.25 : 39.25,
        ),
      ]),
    );
  }

  List<LiteFloorPlatform> _includeFloorWings(List<LiteFloorPlatform> base) {
    if (!hasFloorWings) return base;
    final editions = _terrain[base] ??= {};
    return editions.putIfAbsent(
      _floorWingEdition,
      () => List.unmodifiable([
        ...base,
        ..._layouts[_floorWingEdition].platforms,
      ]),
    );
  }

  List<LiteFloorPlatform> get _floorWingRooms =>
      hasFloorWings ? _layouts[_floorWingEdition].rooms : const [];

  (String, String, String, String) get _floorWingNames => switch (biome) {
    LiteBiome.campo => (
      'Vedetta della palizzata',
      'Fosso dei picchetti',
      'Piazza degli Scostubanditi',
      'Deposito del fango',
    ),
    LiteBiome.foresta => (
      'Tetto delle fronde',
      'Terrazza dei rovi',
      'Radura delle radici intrecciate',
      'Nido di corteccia',
    ),
    LiteBiome.dungeon => (
      'Galleria dei minerali',
      'Androne della faglia',
      'Corte delle colonne rotte',
      'Camera del minerale morto',
    ),
    LiteBiome.postea => (
      'Ballatoio degli stampi',
      'Banco dei pistoni',
      'Corte di montaggio',
      'Cella dei trasformatori',
    ),
    LiteBiome.deserto => (
      'Dorsale di vetro azzurro',
      'Sabbia cristallina umida',
      'Conca delle lame',
      'Nicchia delle radici',
    ),
    LiteBiome.orea => (
      'Colline delle sfere',
      'Passaggio delle ombre lilla',
      'Conca dei due riflessi',
      'Serra delle campanelle',
    ),
  };

  String _floorWingName(int index) {
    final terrain = floorWingTerrain(_floorWingRooms[index].sector);
    if (terrain == LiteFloorWingTerrain.flyingIslands) {
      return "Isole volanti · Terrazze della pioggia";
    }
    if (terrain == LiteFloorWingTerrain.drownedRealm) {
      return "Regno Affogato · Arcata delle cisterne";
    }
    final (north, south, court, annex) = _floorWingNames;
    return [north, south, court, annex][index];
  }

  bool isFloorWingEnemy(LiteEnemy enemy) =>
      _floorWings.enemies.contains(enemy.id);

  Iterable<LiteFloorLandmark> get _floorWingLandmarks sync* {
    for (final (index, room) in _floorWingRooms.indexed) {
      yield (
        site: LiteFloorSite.encounter,
        label: _floorWingName(index),
        position: _floorWingCenter(room),
      );
    }
  }

  Point<double> _floorWingCenter(LiteFloorPlatform room) =>
      Point((room.left + room.right) / 2, (room.top + room.bottom) / 2);

  Point<double> _floorWingSpawnPoint(
    Point<double> center,
    int slot,
    _LiteRandom rng, {
    required bool themed,
  }) {
    final spread = themed ? 2.55 : 2.15;
    final depth = themed ? .95 : .85;
    final offset = switch (slot) {
      0 => Point(-spread, -depth),
      1 => Point(spread, depth),
      _ => const Point<double>(0, -2.8),
    };
    return center +
        offset +
        Point(
          (rng.nextDouble() - .5) * (themed ? .70 : .65),
          (rng.nextDouble() - .5) * .60,
        );
  }

  void _resetFloorWings() {
    for (final id in _floorWings.species.keys) {
      _secretMoves.remove(id);
      _secretMoveRound.remove(id);
    }
    _floorWings.reset(_canBuildFloorWings ? inputArena : null);
  }

  void _restoreFloorWings(Object? raw) {
    _floorWings.reset(null);
    if (!_canBuildFloorWings || raw is! Map || raw['arena'] != inputArena) {
      return;
    }
    _floorWings.arena = inputArena;
    _floorWings.visited = _int(raw['visited']).clamp(0, 15);
    final restored = _list(raw['enemies'])
        .take(_combatWingCount * _maxWingDefenders)
        .whereType<int>()
        .toSet();
    _floorWings.enemies.addAll(
      enemies
          .where((enemy) => restored.contains(enemy.id) && enemy.hp > 0)
          .map((enemy) => enemy.id),
    );
    if (raw['rooms'] case final Map rooms) {
      for (final id in _floorWings.enemies) {
        final wing = rooms['$id'];
        if (wing is int && wing >= 0 && wing < _combatWingCount) {
          _floorWings.rooms[id] = wing;
        }
      }
    }
    if (raw['species'] case final Map identities) {
      for (final enemy in enemies) {
        if (!_floorWings.enemies.contains(enemy.id)) continue;
        final saved = identities['${enemy.id}'];
        if (saved is! List || saved.length != 3) continue;
        final species = saved[0];
        if (species is! String ||
            !_flyingWingRoster.contains(species) && !_isDrownedWingSpecies(species)) continue;
        final profile = _secretRosterProfiles[species];
        if (profile == null) continue;
        _floorWings.species[enemy.id] = species;
        enemy._secretRadius = profile.radius;
        final moveId = saved[1];
        if (moveId is String && _canRestoreRosterMove(species, moveId)) {
          _secretMoves[enemy.id] = moveId;
          final round = _int(saved[2]).clamp(0, 2);
          if (round != 0) _secretMoveRound[enemy.id] = round;
        }
      }
    }
    final visitedRooms = _floorWings.visited & 7;
    if (raw['unattributedRooms'] case final int mask
        when mask >= 0 && mask <= 7) {
      // Recreating a missing AI guard uses the actor's current coordinates.
      // Preserve the original ambiguity even if a later save has a guard post.
      _floorWings.unattributedRooms = mask & visitedRooms;
      return;
    }
    for (final enemy in enemies) {
      final id = enemy.id;
      if (!_floorWings.enemies.contains(id) ||
          _floorWings.rooms.containsKey(id)) {
        continue;
      }
      final wing = _legacyFloorWingRoom(enemy, visitedRooms);
      if (wing == null) {
        _floorWings.unattributedRooms = visitedRooms;
      } else {
        _floorWings.rooms[id] = wing;
      }
    }
  }

  int? _legacyFloorWingRoom(LiteEnemy enemy, int visitedRooms) {
    final species = _floorWings.species[enemy.id];
    final post = enemy.guard?.post;
    // Theme species are exclusive to one wing. Other defenders may have a
    // saved guard post at their spawn, regardless of where they are now.
    for (final (index, room)
        in _floorWingRooms.take(_combatWingCount).indexed) {
      final matchesOrigin = species != null
          ? _wingRoster(floorWingTerrain(room.sector)).contains(species)
          : post != null && room.contains(post);
      if (matchesOrigin) {
        return (visitedRooms & (1 << index)) != 0 ? index : null;
      }
    }
    return switch (visitedRooms) {
      1 => 0,
      2 => 1,
      4 => 2,
      _ => null,
    };
  }

  void _tickFloorWingEncounters() {
    if (!hasFloorWings || bossRushActive || finished) return;
    if (_floorWings.enemies.isNotEmpty) {
      _floorWings.enemies.removeWhere(
        (id) => !enemies.any((enemy) => enemy.id == id && enemy.hp > 0),
      );
      _floorWings.rooms.removeWhere(
        (id, _) => !_floorWings.enemies.contains(id),
      );
    }
    _floorWings.species.removeWhere((id, _) {
      if (_floorWings.enemies.contains(id)) return false;
      _secretMoves.remove(id);
      _secretMoveRound.remove(id);
      return true;
    });
    if (_floorWings.visited == 15) return;
    for (final (index, room) in _floorWingRooms.indexed) {
      final flag = 1 << index;
      if (_floorWings.visited & flag != 0) continue;
      bool inside(Point<double> location) =>
          location.x >= room.left + 1.4 &&
          location.x <= room.right - 1.4 &&
          location.y >= room.top + 1.4 &&
          location.y <= room.bottom - 1.4;
      final approached =
          !hostDown && inside(position) ||
          coopFighters.any(
            (fighter) =>
                fighter.connected && fighter.hp > 0 && inside(fighter.position),
          );
      if (!approached) continue;
      _floorWings.visited |= flag;
      final center = _floorWingCenter(room);
      if (index == _combatWingCount) {
        loot.add(LiteLoot(center, LiteLootKind.obser, 5));
        continue;
      }
      final rng =
          _LiteRandom(
              seed ^
                  (stage * 81817) ^
                  (index * 47051) ^
                  (center.x * 100).round() * 4937 ^
                  (center.y * 100).round() * 7331,
            )
            ..nextDouble()
            ..nextDouble();
      if (index != 2 && rng.nextInt(5) == 0) continue;

      final count = _maxWingDefenders - 1 + rng.nextInt(2);
      final terrain = floorWingTerrain(room.sector);
      final wingRoster = _wingRoster(terrain);
      if (wingRoster.isNotEmpty) {
        // Keep the original position RNG draws for the wing. Only the new
        // composition uses a separate stream; content must not move terrain.
        final placementRoster = terrain == LiteFloorWingTerrain.drownedRealm
            ? _drownedWingRoster
            : wingRoster;
        final remaining = placementRoster.toList();
        final composition = canonicalEncounters && terrain == LiteFloorWingTerrain.drownedRealm
            ? _drownedWingComposition(count, _LiteRandom(seed ^ (stage * 6317) ^ (index * 22739))..nextDouble())
            : null;
        for (var slot = 0; slot < count; slot++) {
          if (remaining.isEmpty) remaining.addAll(placementRoster);
          final legacyDraw = remaining.removeAt(rng.nextInt(remaining.length));
          final species = composition?[slot] ?? legacyDraw;
          final profile = _secretRosterProfiles[species]!;
          final at = _floorWingSpawnPoint(center, slot, rng, themed: true);
          final enemy = _spawnEnemy(
            LiteEnemyKind.gablyn,
            at,
            maxHealth:
                profile.hp *
                difficulty.enemyStrength *
                (1.0 + stage * .075) *
                monsterLifeMultiplier,
          );
          enemy._secretRadius = profile.radius;
          _floorWings.species[enemy.id] = species;
          _floorWings.enemies.add(enemy.id);
          _floorWings.rooms[enemy.id] = index;
        }
        continue;
      }
      final roster = switch (biome) {
        LiteBiome.campo => const [LiteEnemyKind.scostubandito],
        LiteBiome.foresta => const [
          LiteEnemyKind.babyForestDemon,
          LiteEnemyKind.moscaCampana,
          LiteEnemyKind.slime,
        ],
        LiteBiome.dungeon => const [LiteEnemyKind.slime, LiteEnemyKind.gablyn],
        LiteBiome.postea => const [
          LiteEnemyKind.ragnoSaldatore,
          LiteEnemyKind.dronePostea,
        ],
        LiteBiome.deserto => const [LiteEnemyKind.rasvyr],
        LiteBiome.orea => const [LiteEnemyKind.orbryx],
      };
      final remaining = roster.toList();
      for (var slot = 0; slot < count; slot++) {
        if (remaining.isEmpty) remaining.addAll(roster);
        final kind = solarCampaign && slot == 1
            ? (rng.nextInt(2) == 0
                  ? LiteEnemyKind.guardiaLunare
                  : LiteEnemyKind.lupoLunare)
            : remaining.removeAt(rng.nextInt(remaining.length));
        final at = _floorWingSpawnPoint(center, slot, rng, themed: false);
        final enemy = _spawnEnemy(kind, at);
        _floorWings.enemies.add(enemy.id);
        _floorWings.rooms[enemy.id] = index;
      }
    }
  }

  void _recordFloorWingDefeat(LiteEnemy enemy) {
    final wing = _floorWings.rooms.remove(enemy.id);
    if (wing != null &&
        ((_floorWings.unattributedRooms ?? 0) & (1 << wing)) == 0 &&
        !_floorWings.rooms.containsValue(wing)) {
      _awardCombatZoneDust('wing/$wing');
    }
  }
}
