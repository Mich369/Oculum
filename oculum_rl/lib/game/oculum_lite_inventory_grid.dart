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
        LiteWeapon.spadaScudo || LiteWeapon.stareyes || LiteWeapon.arco => _long,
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
  });

  final String id, label;
  final String? artwork;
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
      );

  static const _revivalToken = LiteInventoryItem._(
    'revivalToken',
    'Gettone di resurrezione',
    LiteInventoryKind.revivalToken,
    1,
    LiteInventoryShape._unit,
  );

  static LiteInventoryItem forWeapon(LiteWeapon weapon) => LiteInventoryItem._(
    'weapon:${weapon.name}',
    weapon.label,
    LiteInventoryKind.weapon,
    1,
    LiteInventoryShape.forWeapon(weapon),
  );
}

typedef LiteInventoryEntry = ({
  LiteInventoryItem item,
  LiteInventoryPlacement? placement,
});

/// Read-only placement view of one actor's existing physical possessions.
/// An overflow item is still owned and can be repositioned if space opens.
class LiteInventoryGrid {
  LiteInventoryGrid._(
    this.side,
    this.dimensionRank,
    List<LiteInventoryEntry> entries,
    Map<Point<int>, String> occupied,
  ) : entries = List.unmodifiable(entries),
      occupied = Map.unmodifiable(occupied);

  final int side, dimensionRank;
  final List<LiteInventoryEntry> entries;
  final Map<Point<int>, String> occupied;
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
) {
  for (var y = 0; y < side; y++) {
    for (var x = 0; x < side; x++) {
      for (var turns = 0; turns < (item.shape.rotatable ? 4 : 1); turns++) {
        final at = (x: x, y: y, turns: turns);
        if (_fitsInventory(side, item, at, occupied)) return at;
      }
    }
  }
  return null;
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

  LiteInventoryGrid project(int will, List<LiteInventoryItem> items) {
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
    return LiteInventoryGrid._(side, _dimensionRank, [
      for (final item in items) (item: item, placement: placed[item.id]),
    ], occupied);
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
    final stackable = item.kind == LiteInventoryKind.scroll;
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
      fighter == null ? scrolls[scroll.index] : fighter.supply.scrolls[scroll] ?? 0;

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
        LiteInventoryItem._(
          'lunarFragments',
          'Frammenti lunari',
          LiteInventoryKind.lunarFragments,
          kit.lunarPieces,
          LiteInventoryShape._unit,
        ),
    ];
    return kit._inventoryLayout.project(_inventoryWill(fighter), items);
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
}
