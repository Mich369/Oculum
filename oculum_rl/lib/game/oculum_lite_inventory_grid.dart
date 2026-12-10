part of 'oculum_lite_run.dart';

typedef LiteInventoryPlacement = ({int x, int y, int turns});
typedef LiteInventoryExpansionOffer = ({
  String arena,
  int rank,
  int price,
  int baseSide,
  int side,
});

enum LiteInventoryKind { weapon, scroll, revivalToken, lunarFragments, relic }

class LiteInventoryShape {
  const LiteInventoryShape._(
    this.width,
    this.height,
    this._cells, {
    this.rotatable = true,
  });

  final int width, height;
  final List<Point<int>> _cells;
  final bool rotatable;

  Iterable<Point<int>> cellsAt(LiteInventoryPlacement placement) sync* {
    for (final cell in _cells) {
      final rotated = switch (placement.turns) {
        0 => cell,
        1 => Point(height - 1 - cell.y, cell.x),
        2 => Point(width - 1 - cell.x, height - 1 - cell.y),
        3 => Point(cell.y, width - 1 - cell.x),
        _ => throw ArgumentError.value(placement.turns, 'turns'),
      };
      yield rotated + Point(placement.x, placement.y);
    }
  }

  static const _unit = LiteInventoryShape._(1, 1, [
    Point(0, 0),
  ], rotatable: false);
  static const _short = LiteInventoryShape._(1, 2, [Point(0, 0), Point(0, 1)]);
  static const _long = LiteInventoryShape._(1, 3, [
    Point(0, 0),
    Point(0, 1),
    Point(0, 2),
  ]);
  static const _staff = LiteInventoryShape._(1, 4, [
    Point(0, 0),
    Point(0, 1),
    Point(0, 2),
    Point(0, 3),
  ]);
  static const _heavy = LiteInventoryShape._(2, 3, [
    Point(0, 0),
    Point(1, 0),
    Point(0, 1),
    Point(1, 1),
    Point(0, 2),
    Point(1, 2),
  ]);
  static const _hook = LiteInventoryShape._(2, 2, [
    Point(0, 0),
    Point(0, 1),
    Point(1, 1),
  ]);
  static const _circle = LiteInventoryShape._(2, 2, [
    Point(0, 0),
    Point(1, 0),
    Point(0, 1),
    Point(1, 1),
  ], rotatable: false);

  static LiteInventoryShape forWeapon(LiteWeapon weapon) =>
      switch (weapon.moveset) {
        LiteWeapon.scettro || LiteWeapon.piccaOssidiana => _staff,
        LiteWeapon.guanti ||
        LiteWeapon.falceRunica ||
        LiteWeapon.balestraRunica ||
        LiteWeapon.carabinaImpulsi ||
        LiteWeapon.fucileScostubandito => _heavy,
        LiteWeapon.boomerang => _hook,
        LiteWeapon.chakram => _circle,
        LiteWeapon.spadaScudo ||
        LiteWeapon.stareyes ||
        LiteWeapon.arco => _long,
        _ => _short,
      };
}

class LiteInventoryItem {
  const LiteInventoryItem._(
    this.id,
    this.label,
    this.kind,
    this.quantity,
    this.shape, {
    this.artwork,
    this.weapon,
    this.secondaryWeapon,
  });

  final String id, label;
  final String? artwork;
  final LiteWeapon? weapon, secondaryWeapon;

  static const revivalTokenArtwork =
      'assets/oculum/lite/oggetto-gettone-rinascita-ink.webp';
  static const lunarFragmentsArtwork = 'assets/oculum/lite/item-luna-ink.webp';
  final LiteInventoryKind kind;
  final int quantity;
  final LiteInventoryShape shape;

  static LiteInventoryItem _forScroll(LiteScroll scroll, int count) =>
      LiteInventoryItem._(
        'scroll:${scroll.name}',
        scroll.label,
        LiteInventoryKind.scroll,
        count,
        LiteInventoryShape._unit,
        artwork: scroll.artwork,
      );

  static const _revivalToken = LiteInventoryItem._(
    'revivalToken',
    'Gettone di resurrezione',
    LiteInventoryKind.revivalToken,
    1,
    LiteInventoryShape._unit,
    artwork: revivalTokenArtwork,
  );

  static LiteInventoryItem _forLunarFragments(int count) => LiteInventoryItem._(
    'lunarFragments',
    'Frammenti lunari',
    LiteInventoryKind.lunarFragments,
    count,
    LiteInventoryShape._unit,
    artwork: lunarFragmentsArtwork,
  );

  static LiteInventoryItem forWeapon(LiteWeapon weapon) => LiteInventoryItem._(
    'weapon:${weapon.name}',
    weapon.label,
    LiteInventoryKind.weapon,
    1,
    LiteInventoryShape.forWeapon(weapon),
    weapon: weapon,
  );

  static LiteInventoryItem _forFusion(LiteWeaponFusion fusion) =>
      LiteInventoryItem._(
        'weapon:${fusion.primary.name}',
        'Fusione · ${fusion.primary.label} + ${fusion.secondary.label}',
        LiteInventoryKind.weapon,
        1,
        LiteInventoryShape.forWeapon(fusion.primary),
        weapon: fusion.primary,
        secondaryWeapon: fusion.secondary,
      );
}

typedef LiteInventoryEntry = ({
  LiteInventoryItem item,
  LiteInventoryPlacement? placement,
});

class LiteInventoryDrop {
  LiteInventoryDrop._(
    this.id,
    this.position,
    this._arena,
    this.item, {
    this.weapon,
    this.scroll,
    this.fusion,
    this.forgeRank = 0,
    this.secondaryForgeRank = 0,
    this.stareyesSwings = 0,
  });

  final int id;
  final Point<double> position;
  final String _arena;
  final LiteInventoryItem item;
  final LiteWeapon? weapon;
  final LiteScroll? scroll;
  final LiteWeaponFusion? fusion;
  final int forgeRank, secondaryForgeRank, stareyesSwings;

  LiteInventoryDrop _at(Point<double> position) => LiteInventoryDrop._(
    id,
    position,
    _arena,
    item,
    weapon: weapon,
    scroll: scroll,
    fusion: fusion,
    forgeRank: forgeRank,
    secondaryForgeRank: secondaryForgeRank,
    stareyesSwings: stareyesSwings,
  );

  late final LiteLoot? visibleLoot = switch (item.kind) {
    LiteInventoryKind.weapon => LiteLoot(
      position,
      LiteLootKind.weapon,
      item.quantity,
      weapon: weapon,
    ),
    LiteInventoryKind.scroll => LiteLoot(
      position,
      LiteLootKind.scroll,
      item.quantity,
      scroll: scroll,
    ),
    LiteInventoryKind.lunarFragments => LiteLoot(
      position,
      LiteLootKind.lunarSymbol,
      item.quantity,
    ),
    LiteInventoryKind.revivalToken || LiteInventoryKind.relic => null,
  };

  Map<String, Object> get _frame => {
    'id': id,
    'position': _savePoint(position),
    'arena': _arena,
    // Older readers ignore the whole pair rather than showing half a fusion.
    'item': fusion?.frame ?? item.id,
    'amount': item.quantity,
    if (forgeRank > 0) 'forgeRank': forgeRank,
    if (secondaryForgeRank > 0) 'secondaryForgeRank': secondaryForgeRank,
    if (stareyesSwings > 0) 'stareyesSwings': stareyesSwings,
  };

  static LiteInventoryDrop? _read(Object? raw) {
    if (raw is! Map ||
        raw['id'] is! int ||
        _int(raw['id']) <= 0 ||
        raw['arena'] is! String ||
        raw['amount'] is! int) {
      return null;
    }
    final Point<double> at;
    if (raw['position'] case [final num x, final num y]
        when x.isFinite && y.isFinite) {
      at = Point(x.toDouble(), y.toDouble());
    } else {
      return null;
    }
    final amount = _int(raw['amount']);
    if (amount <= 0) return null;
    final id = raw['item'];
    final fusion = LiteWeaponFusion.read(id);
    if (fusion?.secondary == LiteWeapon.armamentoNaturale) return null;
    final weapon =
        fusion?.primary ??
        LiteWeapon.values
            .where((weapon) => id == 'weapon:${weapon.name}')
            .firstOrNull;
    final scroll = LiteScroll.values
        .where((scroll) => id == 'scroll:${scroll.name}')
        .firstOrNull;
    final LiteInventoryItem item;
    if (weapon != null &&
        weapon != LiteWeapon.armamentoNaturale &&
        amount == 1) {
      item = fusion == null
          ? LiteInventoryItem.forWeapon(weapon)
          : LiteInventoryItem._forFusion(fusion);
    } else if (scroll != null) {
      item = LiteInventoryItem._forScroll(scroll, amount);
    } else if (id == 'revivalToken' && amount == 1) {
      item = LiteInventoryItem._revivalToken;
    } else if (id == LiteFrozenTear.itemId && amount == 1) {
      item = LiteFrozenTear.item;
    } else if (id == 'lunarFragments') {
      item = LiteInventoryItem._forLunarFragments(amount);
    } else {
      return null;
    }
    return LiteInventoryDrop._(
      raw['id'] as int,
      at,
      raw['arena'] as String,
      item,
      weapon: weapon,
      scroll: scroll,
      fusion: fusion,
      forgeRank: weapon == null ? 0 : _int(raw['forgeRank']).clamp(0, 12),
      secondaryForgeRank: fusion == null
          ? 0
          : _int(raw['secondaryForgeRank']).clamp(0, 12),
      stareyesSwings:
          weapon == LiteWeapon.stareyes ||
              fusion?.secondary == LiteWeapon.stareyes
          ? _int(raw['stareyesSwings']).clamp(0, 2)
          : 0,
    );
  }
}

/// Read-only placement view of one actor's existing physical possessions.
/// An overflow item is still owned and can be repositioned if space opens.
class LiteInventoryGrid {
  LiteInventoryGrid._(
    this.side,
    this.dimensionRank,
    List<LiteInventoryEntry> entries,
    Map<Point<int>, String> occupied, {
    this.nearbyDrops = const [],
    this.droppableIds = const {},
    this.fusion,
  }) : entries = List.unmodifiable(entries),
       occupied = Map.unmodifiable(occupied);

  final int side, dimensionRank;
  final List<LiteInventoryEntry> entries;
  final Map<Point<int>, String> occupied;
  final List<LiteInventoryDrop> nearbyDrops;
  final Set<String> droppableIds;
  final LiteWeaponFusion? fusion;

  bool isFusionComponent(String id) {
    final pair = fusion;
    return pair != null &&
        (id == 'weapon:${pair.primary.name}' ||
            id == 'weapon:${pair.secondary.name}');
  }

  Iterable<LiteInventoryEntry> get overflow =>
      entries.where((entry) => entry.placement == null);

  static int sideForWill(int will, {int dimensionRank = 0}) =>
      3 + 3 * dimensionRank.clamp(0, 3) + max(0, will) ~/ 10;

  bool canPlace(String id, LiteInventoryPlacement placement) {
    final entry = entries.where((entry) => entry.item.id == id).firstOrNull;
    return entry != null &&
        _fitsInventory(side, entry.item, placement, occupied);
  }

  /// Pure fit preview for the owner before a new physical item is awarded.
  LiteInventoryPlacement? spaceFor(
    LiteInventoryItem item, {
    String? releasing,
  }) {
    if (entries.any((entry) => entry.item.id == item.id)) return null;
    final occupiedAfter = releasing == null
        ? occupied
        : {
            for (final entry in occupied.entries)
              if (entry.value != releasing) entry.key: entry.value,
          };
    return _firstInventoryFit(side, item, occupiedAfter);
  }
}

typedef _LiteInventoryArrival = ({
  LiteInventoryGrid grid,
  String id,
  LiteInventoryPlacement placement,
  String? releasing,
  LiteCoopFighter? fighter,
  bool alreadyPlaced,
});

bool _fitsInventory(
  int side,
  LiteInventoryItem item,
  LiteInventoryPlacement placement,
  Map<Point<int>, String> occupied,
) {
  if (placement.x < 0 ||
      placement.y < 0 ||
      placement.turns < 0 ||
      placement.turns > 3 ||
      (!item.shape.rotatable && placement.turns != 0)) {
    return false;
  }
  final even = placement.turns.isEven;
  final width = even ? item.shape.width : item.shape.height;
  final height = even ? item.shape.height : item.shape.width;
  if (placement.x > side - width || placement.y > side - height) return false;
  return item.shape
      .cellsAt(placement)
      .every((cell) => occupied[cell] == null || occupied[cell] == item.id);
}

LiteInventoryPlacement? _firstInventoryFit(
  int side,
  LiteInventoryItem item,
  Map<Point<int>, String> occupied,
) => _inventoryFits(side, item, occupied).firstOrNull;

Iterable<LiteInventoryPlacement> _inventoryFits(
  int side,
  LiteInventoryItem item,
  Map<Point<int>, String> occupied,
) sync* {
  for (var y = 0; y < side; y++) {
    for (var x = 0; x < side; x++) {
      for (var turns = 0; turns < (item.shape.rotatable ? 4 : 1); turns++) {
        final at = (x: x, y: y, turns: turns);
        if (_fitsInventory(side, item, at, occupied)) yield at;
      }
    }
  }
}

class _LiteInventoryLayout {
  // The attribute-growth system can allocate at most 40,000 bonus points.
  static const _maxCoordinate = 4013;
  static final _itemIds = {
    for (final item in LiteWeapon.values)
      if (item != LiteWeapon.armamentoNaturale) 'weapon:${item.name}',
    for (final item in LiteScroll.values) 'scroll:${item.name}',
    'revivalToken',
    'lunarFragments',
    LiteFrozenTear.itemId,
  };

  final _positions = <String, LiteInventoryPlacement>{};
  int _dimensionRank = 0;
  int? _lastExpansionStage;
  bool get active => _dimensionRank > 0 || _positions.isNotEmpty;

  Map<String, Object> get frame => {
    if (_dimensionRank > 0) 'dimensionRank': _dimensionRank,
    'lastExpansionStage': ?_lastExpansionStage,
    if (_positions.isNotEmpty)
      'positions': {
        for (final entry in _positions.entries)
          entry.key: [entry.value.x, entry.value.y, entry.value.turns],
      },
  };

  void restore(Object? raw) {
    _positions.clear();
    _dimensionRank = raw is Map ? _int(raw['dimensionRank']).clamp(0, 3) : 0;
    _lastExpansionStage = null;
    if (raw is! Map) return;
    if (raw['lastExpansionStage'] case final int stage
        when _dimensionRank > 0 && stage >= 0) {
      _lastExpansionStage = stage;
    }
    if (raw['positions'] is! Map) return;
    final positions = raw['positions'] as Map;
    for (final id in _itemIds) {
      if (positions[id] case [final int x, final int y, final int turns]
          when x >= 0 &&
              x < _maxCoordinate &&
              y >= 0 &&
              y < _maxCoordinate &&
              turns >= 0 &&
              turns <= 3) {
        _positions[id] = (x: x, y: y, turns: turns);
      }
    }
  }

  LiteInventoryGrid project(
    int will,
    List<LiteInventoryItem> items, {
    required List<LiteInventoryDrop> nearbyDrops,
    required Set<String> droppableIds,
    LiteWeaponFusion? fusion,
  }) {
    final side = LiteInventoryGrid.sideForWill(
      will,
      dimensionRank: _dimensionRank,
    );
    final occupied = <Point<int>, String>{};
    final placed = <String, LiteInventoryPlacement>{};

    void place(LiteInventoryItem item, LiteInventoryPlacement spot) {
      placed[item.id] = spot;
      for (final cell in item.shape.cellsAt(spot)) {
        occupied[cell] = item.id;
      }
    }

    // Reserve preferences first and keep invalid preferences for future capacity.
    for (final item in items) {
      final preferred = _positions[item.id];
      if (preferred != null &&
          _fitsInventory(side, item, preferred, occupied)) {
        place(item, preferred);
      }
    }
    for (final item in items) {
      if (_positions.containsKey(item.id)) continue;
      if (_firstInventoryFit(side, item, occupied) case final spot?) {
        place(item, spot);
      }
    }
    return LiteInventoryGrid._(
      side,
      _dimensionRank,
      [for (final item in items) (item: item, placement: placed[item.id])],
      occupied,
      nearbyDrops: List.unmodifiable(nearbyDrops),
      droppableIds: Set.unmodifiable(droppableIds),
      fusion: fusion,
    );
  }

  bool place(
    LiteInventoryGrid grid,
    String id,
    LiteInventoryPlacement destination,
  ) {
    if (!grid.canPlace(id, destination)) return false;
    remember(grid, id, destination);
    return true;
  }

  void remember(
    LiteInventoryGrid grid,
    String id,
    LiteInventoryPlacement destination, {
    String? releasing,
  }) {
    final placements = {
      for (final entry in grid.entries)
        if (entry.item.id != releasing)
          entry.item.id: ?(entry.placement ?? _positions[entry.item.id]),
      id: destination,
    };
    _positions
      ..clear()
      ..addAll(placements);
  }
}

extension LiteGoblinInventoryExpansion on LiteRun {
  // Provisional economy values. The specification fixes the sizes and
  // scarcity curve, while leaving the prices and exact percentages open.
  static const _prices = [90, 160, 250];

  static int chanceAtStage(int stage) => min(35, 5 + max(0, stage) ~/ 2 * 2);

  static int _stockRoll(int seed, int stage) {
    final stock = _LiteRandom(seed ^ ((stage + 1) * 1948021) ^ 0x5ca7a7)
      ..nextDouble();
    return stock.nextInt(100);
  }

  int get inventoryExpansionRevision =>
      supply._inventoryLayout._dimensionRank +
      coopFighters.fold<int>(
        0,
        (total, fighter) =>
            total + fighter.supply._inventoryLayout._dimensionRank,
      );

  LiteInventoryExpansionOffer? inventoryExpansionOffer([
    LiteCoopFighter? fighter,
  ]) {
    if (tctMatch != null ||
        !hubGoblin ||
        (fighter != null &&
            (fighter.hired ||
                !fighter.connected ||
                !coopFighters.contains(fighter))) ||
        !(fighter == null && shopOpen && canOpenShop ||
            canUseRestStation(LiteRestStation.merchant, fighter))) {
      return null;
    }
    final layout = (fighter?.supply ?? supply)._inventoryLayout;
    final rank = layout._dimensionRank + 1;
    if (rank > _prices.length ||
        layout._lastExpansionStage == stage ||
        _stockRoll(seed, stage) >= chanceAtStage(stage)) {
      return null;
    }
    return (
      arena: inputArena,
      rank: rank,
      price: _prices[rank - 1],
      baseSide: LiteInventoryGrid.sideForWill(0, dimensionRank: rank),
      side: LiteInventoryGrid.sideForWill(
        _inventoryWill(fighter),
        dimensionRank: rank,
      ),
    );
  }

  bool buyInventoryExpansion(
    int rank,
    String arena, [
    LiteCoopFighter? fighter,
  ]) {
    final offer = inventoryExpansionOffer(fighter);
    if (offer == null ||
        offer.rank != rank ||
        offer.arena != arena ||
        (fighter?.obser ?? obser) < offer.price) {
      return false;
    }
    final layout = (fighter?.supply ?? supply)._inventoryLayout;
    if (fighter == null) {
      obser -= offer.price;
    } else {
      fighter.obser -= offer.price;
    }
    layout
      .._dimensionRank = rank
      .._lastExpansionStage = stage;
    message = 'Espansione della propria dimensione · Grado $rank.';
    return true;
  }
}

extension LiteRunInventoryGrid on LiteRun {
  static const noInventorySpace =
      'Fai spazio nella griglia prima di acquistare.';
  // Bound the new inventory data in a co-op checkpoint and in each frame.
  static const _maxCoopInventoryDrops = 16;

  _LiteInventoryArrival? _inventoryWeaponArrival(
    LiteWeapon weapon,
    LiteCoopFighter? fighter, {
    LiteWeapon? releasing,
  }) => _inventoryItemArrival(
    LiteInventoryItem.forWeapon(weapon),
    fighter,
    releasing: releasing == null ? null : 'weapon:${releasing.name}',
  );

  _LiteInventoryArrival? _inventoryItemArrival(
    LiteInventoryItem item,
    LiteCoopFighter? fighter, {
    String? releasing,
  }) {
    final grid = inventoryGrid(fighter);
    final stackable =
        item.kind == LiteInventoryKind.scroll ||
        item.kind == LiteInventoryKind.lunarFragments;
    final existingStack = stackable
        ? grid.entries.where((entry) => entry.item.id == item.id).firstOrNull
        : null;
    // An overflowed stack needs a free cell before it accepts another scroll.
    final placement = existingStack == null
        ? grid.spaceFor(item, releasing: releasing)
        : existingStack.placement ??
              _firstInventoryFit(grid.side, item, grid.occupied);
    return placement == null
        ? null
        : (
            grid: grid,
            id: item.id,
            placement: placement,
            releasing: releasing,
            fighter: fighter,
            alreadyPlaced: existingStack?.placement != null,
          );
  }

  bool canFitInventoryWeapon(LiteWeapon item, [LiteCoopFighter? fighter]) =>
      tctMatch != null || _inventoryWeaponArrival(item, fighter) != null;

  void _rememberInventoryArrival(_LiteInventoryArrival arrival) {
    if (arrival.alreadyPlaced) return;
    (arrival.fighter?.supply ?? supply)._inventoryLayout.remember(
      arrival.grid,
      arrival.id,
      arrival.placement,
      releasing: arrival.releasing,
    );
  }

  LiteInventoryItem? _newRestInventoryItem(
    LiteRestItem item,
    LiteCoopFighter? fighter,
  ) {
    if (item.weapon case final weapon?) {
      return LiteInventoryItem.forWeapon(weapon);
    }
    if (item.scroll case final scroll?) {
      return LiteInventoryItem._forScroll(scroll, 1);
    }
    if (item == LiteRestItem.lacrimaCongelata) return LiteFrozenTear.item;
    if (item == LiteRestItem.token && !(fighter?.supply ?? supply).token) {
      return LiteInventoryItem._revivalToken;
    }
    return null;
  }

  bool canFitRestItem(LiteRestItem item, [LiteCoopFighter? fighter]) {
    if (tctMatch != null) return true;
    final physical = _newRestInventoryItem(item, fighter);
    return physical == null || _inventoryItemArrival(physical, fighter) != null;
  }

  bool _reserveRestInventoryItem(LiteRestItem item, LiteCoopFighter? fighter) =>
      _reserveInventoryItem(_newRestInventoryItem(item, fighter), fighter);

  bool _reserveInventoryWeapon(LiteWeapon item, LiteCoopFighter? fighter) =>
      _reserveInventoryItem(LiteInventoryItem.forWeapon(item), fighter);

  bool _reserveInventoryItem(
    LiteInventoryItem? item,
    LiteCoopFighter? fighter,
  ) {
    if (tctMatch != null || item == null) return true;
    final arrival = _inventoryItemArrival(item, fighter);
    if (arrival == null) {
      message = noInventorySpace;
      return false;
    }
    _rememberInventoryArrival(arrival);
    return true;
  }

  // Existing combat sheets start at ten in every attribute. The grid derives
  // its Volontà from the acquired portion so a new actor starts at 3×3.
  int _inventoryWill(LiteCoopFighter? fighter) =>
      _attributeGain(LiteAttribute.volonta, fighter);

  int _inventoryScrollCount(LiteScroll scroll, LiteCoopFighter? fighter) =>
      fighter == null
      ? scrolls[scroll.index]
      : fighter.supply.scrolls[scroll] ?? 0;

  bool _canReceiveInventoryScroll(
    LiteScroll scroll,
    int amount,
    LiteCoopFighter? fighter,
  ) =>
      fighter == null ||
      _inventoryScrollCount(scroll, fighter) + amount <=
          LiteRestLoadout._maxScrollStack;

  bool _canReceiveLunarFragments(int amount, LiteCoopFighter? fighter) =>
      (fighter?.supply ?? supply).lunarPieces + amount <= 255;

  LiteInventoryGrid inventoryGrid([LiteCoopFighter? fighter]) {
    final kit = fighter?.supply ?? supply;
    final weapons = (fighter?.ownedWeapons ?? ownedWeapons).toSet().toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    final items = [
      for (final weapon in weapons)
        if (weapon != LiteWeapon.armamentoNaturale)
          LiteInventoryItem.forWeapon(weapon),
      for (final scroll in LiteScroll.values)
        if (_inventoryScrollCount(scroll, fighter) > 0)
          LiteInventoryItem._forScroll(
            scroll,
            _inventoryScrollCount(scroll, fighter),
          ),
      if (kit.token) LiteInventoryItem._revivalToken,
      if (kit._ownsFrozenTear) LiteFrozenTear.item,
      if (kit.lunarPieces > 0)
        LiteInventoryItem._forLunarFragments(kit.lunarPieces),
    ];
    final canDrop = _canMoveInventoryDrop(fighter);
    final fusion = weaponFusion(fighter);
    return kit._inventoryLayout.project(
      _inventoryWill(fighter),
      items,
      nearbyDrops: canDrop ? _nearbyInventoryDrops(fighter).toList() : const [],
      droppableIds: {
        if (canDrop)
          for (final item in items)
            if (_canDropInventoryItem(item, fighter, fusion)) item.id,
      },
      fusion: fusion,
    );
  }

  bool placeInventoryItem(
    String id,
    LiteInventoryPlacement placement, [
    LiteCoopFighter? fighter,
  ]) {
    if (finished ||
        tctMatch != null ||
        (fighter != null &&
            (fighter.hired ||
                !fighter.connected ||
                !coopFighters.contains(fighter)))) {
      return false;
    }
    return (fighter?.supply ?? supply)._inventoryLayout.place(
      inventoryGrid(fighter),
      id,
      placement,
    );
  }

  Iterable<LiteInventoryDrop> get inventoryDrops {
    final arena = inputArena;
    return _inventoryDrops.where((drop) => drop._arena == arena);
  }

  bool _canMoveInventoryDrop(LiteCoopFighter? fighter) {
    if (finished ||
        tctMatch != null ||
        (fighter?.hp ?? hp) <= 0 ||
        _dashLandings.containsKey(fighter?.id ?? 0) ||
        (fighter != null &&
            (!fighter.connected ||
                fighter.hired ||
                !coopFighters.contains(fighter)))) {
      return false;
    }
    final at = fighter?.position ?? position;
    return at.x.isFinite &&
        at.y.isFinite &&
        !_blockedAt(at.x, at.y, LiteRun._playerRadius, ignoreAmphorae: true);
  }

  bool _inventoryWeaponProtected(LiteWeapon blade, LiteCoopFighter? fighter) =>
      blade == LiteWeapon.armamentoNaturale ||
      blade == (fighter?.hero ?? hero).fixedWeapon ||
      blade == LiteWeapon.pistolaRicognitore &&
          (fighter?.assassinTactical ?? assassinTactical);

  LiteWeapon? _fusionDropReplacement(
    LiteWeaponFusion pair,
    LiteCoopFighter? fighter,
  ) {
    final owned = fighter?.ownedWeapons ?? ownedWeapons;
    return [...combatWeaponSlots(fighter).whereType<LiteWeapon>(), ...owned]
        .where(
          (choice) =>
              choice != pair.primary &&
              choice != pair.secondary &&
              owned.contains(choice) &&
              _assassinCanEquip(choice, fighter),
        )
        .firstOrNull;
  }

  bool _canDropInventoryItem(
    LiteInventoryItem item,
    LiteCoopFighter? fighter,
    LiteWeaponFusion? fusion,
  ) {
    if (item.kind != LiteInventoryKind.weapon) return true;
    final blade = LiteWeapon.values
        .where((weapon) => item.id == 'weapon:${weapon.name}')
        .firstOrNull;
    if (blade == null || _inventoryWeaponProtected(blade, fighter)) {
      return false;
    }
    final equipped = fighter?.weapon ?? weapon;
    if (fusion != null &&
        (blade == fusion.primary || blade == fusion.secondary)) {
      if (_inventoryWeaponProtected(fusion.primary, fighter) ||
          _inventoryWeaponProtected(fusion.secondary, fighter)) {
        return false;
      }
      return (equipped != fusion.primary && equipped != fusion.secondary) ||
          ((fighter?._windup ?? _windup) <= 0 &&
              _fusionDropReplacement(fusion, fighter) != null);
    }
    final savedPair = (fighter?.supply ?? supply)._fusion;
    return blade != equipped &&
        blade != savedPair?.primary &&
        blade != savedPair?.secondary;
  }

  Iterable<LiteInventoryDrop> _nearbyInventoryDrops(LiteCoopFighter? fighter) {
    final at = fighter?.position ?? position;
    return inventoryDrops.where(
      (drop) =>
          LiteRun._distanceSquared(at, drop.position) <= 1.4 * 1.4 &&
          !_lineBlocked(at, drop.position),
    );
  }

  Point<double>? _inventoryDropSite(Point<double> origin) {
    const itemRadius = .18;
    if (!_blocked(origin, itemRadius)) return origin;
    const playerRadius = LiteRun._playerRadius;
    if (_blockedAt(origin.x, origin.y, playerRadius, ignoreAmphorae: true)) {
      return null;
    }
    // Actors can walk through an intact amphora, but it blocks pickup sight.
    // Find a nearby landing that can also hold a player at pickup time.
    const clearance = playerRadius + .02;
    final sector = usesSuspendedFloor ? floorSectorAt(origin) : null;
    Point<double>? best;
    var closest = 1.4 * 1.4;
    for (final urn in obstacles) {
      if (urn.amphoraObser == null || !urn.visibleAt(origin, itemRadius)) {
        continue;
      }
      for (final site in [
        Point(urn.left - clearance, origin.y),
        Point(urn.left + urn.width + clearance, origin.y),
        Point(origin.x, urn.top - clearance),
        Point(origin.x, urn.top + urn.height + clearance),
      ]) {
        final distance = LiteRun._distanceSquared(origin, site);
        if (distance < closest &&
            (!usesSuspendedFloor || floorSectorAt(site) == sector) &&
            !_blocked(site, playerRadius) &&
            !_lineBlocked(
              origin,
              site,
              ignoreAmphorae: true,
              radius: playerRadius,
            )) {
          best = site;
          closest = distance;
        }
      }
    }
    return best;
  }

  bool dropInventoryItem(String id, [LiteCoopFighter? fighter]) {
    if (!_canMoveInventoryDrop(fighter)) return false;
    if (playerCount > 1 && _inventoryDrops.length >= _maxCoopInventoryDrops) {
      message = 'Il gruppo ha già lasciato 16 oggetti a terra.';
      return false;
    }
    final grid = inventoryGrid(fighter);
    if (!grid.droppableIds.contains(id)) return false;
    final at = _inventoryDropSite(fighter?.position ?? position);
    if (at == null) {
      message = 'Avvicinati a un punto libero per lasciare l’oggetto.';
      return false;
    }
    final fusion = grid.isFusionComponent(id) ? grid.fusion : null;
    final item = fusion == null
        ? grid.entries.firstWhere((entry) => entry.item.id == id).item
        : LiteInventoryItem._forFusion(fusion);
    final kit = fighter?.supply ?? supply;
    LiteWeapon? blade;
    LiteScroll? scroll;
    var forgeRank = 0;
    var secondaryForgeRank = 0;
    var swings = 0;
    switch (item.kind) {
      case LiteInventoryKind.weapon:
        blade =
            fusion?.primary ??
            LiteWeapon.values.firstWhere(
              (entry) => id == 'weapon:${entry.name}',
            );
        if (fusion != null) {
          final equipped = fighter?.weapon ?? weapon;
          if (equipped == fusion.primary || equipped == fusion.secondary) {
            final replacement = _fusionDropReplacement(fusion, fighter);
            if (replacement == null) return false;
            _applyQuickWeapon(replacement, fighter);
          }
          secondaryForgeRank = _removeDroppedWeapon(fusion.secondary, fighter);
          kit._replaceFusion(null);
        }
        forgeRank = _removeDroppedWeapon(blade, fighter);
        if (blade == LiteWeapon.stareyes ||
            fusion?.secondary == LiteWeapon.stareyes) {
          swings = kit._stareyesSwings;
          kit._stareyesSwings = 0;
        }
      case LiteInventoryKind.scroll:
        scroll = LiteScroll.values.firstWhere(
          (entry) => id == 'scroll:${entry.name}',
        );
        if (fighter == null) {
          scrolls[scroll.index] = 0;
        } else {
          kit.scrolls.remove(scroll);
        }
      case LiteInventoryKind.revivalToken:
        kit.token = false;
      case LiteInventoryKind.lunarFragments:
        kit.lunarPieces = 0;
      case LiteInventoryKind.relic:
        kit._ownsFrozenTear = false;
    }
    kit._inventoryLayout._positions.remove(id);
    _inventoryDrops.add(
      LiteInventoryDrop._(
        _nextId++,
        at,
        inputArena,
        item,
        weapon: blade,
        scroll: scroll,
        fusion: fusion,
        forgeRank: forgeRank,
        secondaryForgeRank: secondaryForgeRank,
        stareyesSwings: swings,
      ),
    );
    message =
        '${item.label} a terra. Recuperalo dalla griglia prima di lasciare il piano.';
    return true;
  }

  int _removeDroppedWeapon(LiteWeapon blade, LiteCoopFighter? fighter) {
    final kit = fighter?.supply ?? supply;
    if (fighter == null) {
      ownedWeapons.remove(blade);
    } else {
      fighter.ownedWeapons.remove(blade);
    }
    _forgetQuickWeapon(blade, fighter);
    kit._inventoryLayout._positions.remove('weapon:${blade.name}');
    return kit._forgeRanks.remove(blade) ?? 0;
  }

  bool pickUpInventoryDrop(int id, [LiteCoopFighter? fighter]) {
    if (!_canMoveInventoryDrop(fighter)) return false;
    final drop = _nearbyInventoryDrops(fighter)
        .where((drop) => drop.id == id)
        .firstOrNull;
    if (drop == null) return false;
    if (drop.fusion case final pair?) {
      if (!_pickUpInventoryFusion(drop, pair, fighter)) return false;
      _inventoryDrops.remove(drop);
      message = '${drop.item.label} raccolta.';
      return true;
    }
    final item = drop.item;
    if (drop.scroll case final scroll?
        when !_canReceiveInventoryScroll(scroll, item.quantity, fighter)) {
      message = 'Pila di ${scroll.label} piena. Le pergamene restano a terra.';
      return false;
    }
    final arrival = _inventoryItemArrival(item, fighter);
    if (arrival == null) {
      message =
          'Fai spazio nella griglia o controlla se possiedi già l’oggetto.';
      return false;
    }
    final kit = fighter?.supply ?? supply;
    switch (item.kind) {
      case LiteInventoryKind.weapon:
        final blade = drop.weapon!;
        // A legacy save may still reserve a forge rank for this weapon type.
        // Keep both possessions intact until that reservation is resolved.
        if (kit.forgeRank(blade) > 0) return false;
        _giveDroppedWeapon(blade, drop.forgeRank, drop.stareyesSwings, fighter);
      case LiteInventoryKind.scroll:
        final scroll = drop.scroll!;
        if (fighter == null) {
          scrolls[scroll.index] += item.quantity;
        } else {
          kit.scrolls.update(
            scroll,
            (amount) => amount + item.quantity,
            ifAbsent: () => item.quantity,
          );
        }
      case LiteInventoryKind.revivalToken:
        kit.token = true;
      case LiteInventoryKind.lunarFragments:
        if (!_canReceiveLunarFragments(item.quantity, fighter)) {
          message = 'Fai spazio ai frammenti lunari prima di raccoglierli.';
          return false;
        }
        kit.lunarPieces += item.quantity;
      case LiteInventoryKind.relic:
        kit._ownsFrozenTear = true;
    }
    _rememberInventoryArrival(arrival);
    _inventoryDrops.remove(drop);
    message = '${item.label} raccolto.';
    return true;
  }

  void _giveDroppedWeapon(
    LiteWeapon blade,
    int rank,
    int stareyesSwings,
    LiteCoopFighter? fighter,
  ) {
    final kit = fighter?.supply ?? supply;
    if (fighter == null) {
      ownedWeapons.add(blade);
    } else {
      fighter.ownedWeapons.add(blade);
    }
    if (rank > 0) kit._forgeRanks[blade] = rank;
    if (blade == LiteWeapon.stareyes) kit._stareyesSwings = stareyesSwings;
  }

  bool _pickUpInventoryFusion(
    LiteInventoryDrop drop,
    LiteWeaponFusion pair,
    LiteCoopFighter? fighter,
  ) {
    final kit = fighter?.supply ?? supply;
    final owned = fighter?.ownedWeapons ?? ownedWeapons;
    if (kit._fusion != null ||
        !hasWeaponArt(fighter) ||
        !_assassinCanEquip(pair.primary, fighter) ||
        owned.contains(pair.primary) ||
        owned.contains(pair.secondary) ||
        kit.forgeRank(pair.primary) > 0 ||
        kit.forgeRank(pair.secondary) > 0) {
      message =
          'Serve una fusione libera e compatibile con il tuo equipaggiamento.';
      return false;
    }
    final grid = inventoryGrid(fighter);
    final secondary = LiteInventoryItem.forWeapon(pair.secondary);
    final occupied = Map.of(grid.occupied);
    for (final first in _inventoryFits(grid.side, drop.item, grid.occupied)) {
      final cells = drop.item.shape.cellsAt(first).toList();
      occupied.addEntries(cells.map((cell) => MapEntry(cell, drop.item.id)));
      final second = _firstInventoryFit(grid.side, secondary, occupied);
      if (second != null) {
        _giveDroppedWeapon(
          pair.primary,
          drop.forgeRank,
          drop.stareyesSwings,
          fighter,
        );
        _giveDroppedWeapon(
          pair.secondary,
          drop.secondaryForgeRank,
          drop.stareyesSwings,
          fighter,
        );
        kit._inventoryLayout.remember(grid, drop.item.id, first);
        kit._inventoryLayout._positions[secondary.id] = second;
        kit._replaceFusion(pair);
        return true;
      }
      for (final cell in cells) {
        occupied.remove(cell);
      }
    }
    message = 'Fai spazio nella griglia per entrambe le armi della fusione.';
    return false;
  }

  void _restoreInventoryDrops(Object? raw) {
    if (raw is! List) return;
    final ids = <int>{};
    for (final saved in raw) {
      final drop = LiteInventoryDrop._read(saved);
      if (drop != null && ids.add(drop.id)) {
        _inventoryDrops.add(drop);
        _nextId = max(_nextId, drop.id + 1);
      }
    }
  }

  void _repairInventoryDropsUnderAmphorae() {
    final arena = inputArena;
    for (var index = 0; index < _inventoryDrops.length; index++) {
      final drop = _inventoryDrops[index];
      if (drop._arena != arena) continue;
      final at = _inventoryDropSite(drop.position);
      if (at != null && at != drop.position) {
        _inventoryDrops[index] = drop._at(at);
      }
    }
  }

  void _leaveInventoryDropRoom() {
    final arena = inputArena;
    _inventoryDrops.removeWhere((drop) => drop._arena == arena);
  }

  void _discardDropsFromAbandonedRooms() {
    final floor = '$stage';
    final rest = '$stage:rest';
    final arena = inputArena;
    final act = realm;
    // Both exits are one-way. A returnable excursion has a different arena
    // key and must keep the abandoned-floor test from matching.
    if (arena == rest) {
      _inventoryDrops.removeWhere((drop) => drop._arena == floor);
    } else if (act != null && arena == '$stage:${act.name}:$actRoom') {
      _inventoryDrops.removeWhere(
        (drop) => drop._arena == floor || drop._arena == rest,
      );
    }
    // The Eye can only be entered once per floor. Old saves made after the
    // return can still carry its now-unreachable drops and fill the co-op cap.
    if (!inDesertEye && achievements.contains(_desertEyeKey)) {
      _inventoryDrops.removeWhere(
        (drop) =>
            drop._arena.startsWith('$floor:') &&
            drop._arena.endsWith(':occhio-divoratore'),
      );
    }
  }
}
