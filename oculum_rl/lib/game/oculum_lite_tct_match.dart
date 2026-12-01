/// The separate Tutti contro tutti match. Its authority supplies admitted
/// slots, combat outcomes and catalog prices. The wallet,
/// shop access and receipts belong to this match alone.
enum LiteTctMode { local, online }

enum LiteTctPhase { fighting, shopping, completed }

typedef LiteTctRound = ({String match, int round});

class LiteTctAdmission {
  LiteTctAdmission(
    this.slot,
    Map<String, Iterable<String>> unlockedShops, {
    this.profileAccount,
  }) : unlockedShops = _freezeShops(unlockedShops);

  final String slot;
  final String? profileAccount;
  final Map<String, Set<String>> unlockedShops;
}

typedef LiteTctResult = ({LiteTctRound fight, String winner, int settledAt});

typedef LiteTctPurchase = ({
  int round,
  String slot,
  String order,
  String shop,
  String item,
  int price,
  int at,
});

class LiteTctMatch {
  factory LiteTctMatch.start({
    required String id,
    required String hostSlot,
    required LiteTctMode mode,
    required Iterable<LiteTctAdmission> admitted,
    required DateTime now,
  }) {
    final profiles = <String, String?>{};
    final shops = <String, Set<String>>{};
    for (final seat in admitted) {
      if (!_identifier(seat.slot) || profiles.containsKey(seat.slot)) {
        throw ArgumentError('Every admitted participant needs a unique slot');
      }
      profiles[seat.slot] = seat.profileAccount;
      for (final entry in seat.unlockedShops.entries) {
        (shops[entry.key] ??= {}).addAll(entry.value);
      }
    }
    if (!_identifier(id) ||
        !_validSeats(mode, hostSlot, profiles) ||
        !_validShops(shops)) {
      throw ArgumentError(
        'A match requires an ID, an admitted host and valid shops',
      );
    }
    return LiteTctMatch._(
      id,
      hostSlot,
      mode,
      profiles,
      shops,
      now.millisecondsSinceEpoch,
    );
  }

  LiteTctMatch._(
    this.id,
    this.hostSlot,
    this.mode,
    Map<String, String?> profiles,
    Map<String, Iterable<String>> shops,
    this.startedAt,
  ) : slots = Set.unmodifiable(profiles.keys),
      profilesBySlot = Map.unmodifiable(profiles),
      shopCatalog = _freezeShops(shops),
      _clock = startedAt;

  static const rounds = 3;
  static const winnerObser = 200;
  static const otherObser = 300;
  static const shopDuration = Duration(minutes: 10);

  final String id, hostSlot;
  final LiteTctMode mode;
  final Map<String, String?> profilesBySlot;
  final int startedAt;
  final Set<String> slots;
  final Map<String, Set<String>> shopCatalog;
  final _eliminated = <String>{};
  final _results = <LiteTctResult>[];
  final _purchases = <LiteTctPurchase>[];
  int _clock;

  String? onlineSlotFor(String profileAccount) => mode == LiteTctMode.online
      ? profilesBySlot.entries
            .where((entry) => entry.value == profileAccount)
            .firstOrNull
            ?.key
      : null;

  List<LiteTctResult> get results => List.unmodifiable(_results);
  List<LiteTctPurchase> purchasesOf(String slot) =>
      List.unmodifiable(_purchases.where((purchase) => purchase.slot == slot));

  int? get _lastShopDeadline => _results.isNotEmpty && _results.length < rounds
      ? _results.last.settledAt + shopDuration.inMilliseconds
      : null;

  LiteTctPhase get phase {
    if (_results.length == rounds) return LiteTctPhase.completed;
    final deadline = _lastShopDeadline;
    return deadline != null && _clock < deadline
        ? LiteTctPhase.shopping
        : LiteTctPhase.fighting;
  }

  LiteTctRound? get currentFight => phase == LiteTctPhase.fighting
      ? (match: id, round: _results.length + 1)
      : null;

  Duration? get shoppingRemaining => phase == LiteTctPhase.shopping
      ? Duration(milliseconds: _lastShopDeadline! - _clock)
      : null;

  bool advanceClock({required String authoritySlot, required DateTime now}) {
    if (authoritySlot != hostSlot) return false;
    final at = now.millisecondsSinceEpoch;
    if (at > _clock) _clock = at;
    return true;
  }

  bool isProtected(String slot) =>
      phase == LiteTctPhase.shopping && slots.contains(slot);

  bool canFight(LiteTctRound fight, String slot) =>
      currentFight == fight &&
      slots.contains(slot) &&
      !_eliminated.contains(slot);

  bool canDamage(LiteTctRound fight, String attacker, String target) =>
      attacker != target &&
      canFight(fight, attacker) &&
      canFight(fight, target);

  int rewardFor(LiteTctRound fight, String slot) {
    if (fight.match != id ||
        !slots.contains(slot) ||
        fight.round < 1 ||
        fight.round > _results.length) {
      return 0;
    }
    return _results[fight.round - 1].winner == slot ? winnerObser : otherObser;
  }

  int balanceOf(String slot) {
    if (!slots.contains(slot)) return 0;
    return _earned(slot, _results.length) - _spent(slot);
  }

  int _earned(String slot, int through) => _results
      .take(through)
      .fold(
        0,
        (amount, result) =>
            amount + (result.winner == slot ? winnerObser : otherObser),
      );

  int _spent(String slot) => _purchases
      .where((purchase) => purchase.slot == slot)
      .fold(0, (amount, purchase) => amount + purchase.price);

  /// This operation consumes elimination reports for the active fight only.
  /// A batch that would leave zero survivors has no result. The combat authority
  /// can resolve that outcome before submitting the surviving slot.
  bool recordEliminations({
    required String authoritySlot,
    required LiteTctRound fight,
    required Iterable<String> slotsDown,
    required DateTime now,
  }) {
    if (fight.match != id ||
        !advanceClock(authoritySlot: authoritySlot, now: now) ||
        currentFight != fight) {
      return false;
    }
    final down = slotsDown.toSet();
    if (!slots.containsAll(down)) return false;
    final combined = {..._eliminated, ...down};
    if (combined.length == _eliminated.length ||
        combined.length >= slots.length) {
      return false;
    }
    if (combined.length == slots.length - 1) {
      final winner = slots.singleWhere((slot) => !combined.contains(slot));
      _results.add((fight: fight, winner: winner, settledAt: _clock));
      _eliminated.clear();
    } else {
      _eliminated.addAll(down);
    }
    return true;
  }

  bool canShop(String slot, String shop, [String? item]) =>
      isProtected(slot) && _offers(shop, item);

  bool _offers(String shop, String? item) => item == null
      ? shopCatalog.containsKey(shop)
      : shopCatalog[shop]?.contains(item) == true;

  /// The UI submits the order identity and item. Only the match authority may
  /// resolve the price using its local catalog before calling this method.
  LiteTctPurchase? buy({
    required String authoritySlot,
    required LiteTctRound afterFight,
    required String slot,
    required String order,
    required String shop,
    required String item,
    required int authoritativePrice,
    required DateTime now,
  }) {
    if (afterFight.match != id ||
        !advanceClock(authoritySlot: authoritySlot, now: now) ||
        afterFight.round != _results.length ||
        !_identifier(order) ||
        !canShop(slot, shop, item) ||
        authoritativePrice <= 0 ||
        authoritativePrice > balanceOf(slot) ||
        _hasOrder(slot, afterFight.round, order)) {
      return null;
    }
    final receipt = (
      round: afterFight.round,
      slot: slot,
      order: order,
      shop: shop,
      item: item,
      price: authoritativePrice,
      at: _clock,
    );
    _purchases.add(receipt);
    return receipt;
  }

  bool _hasOrder(String slot, int round, String order) => _purchases.any(
    (prior) =>
        prior.slot == slot && prior.round == round && prior.order == order,
  );

  Map<String, Object> toJson() => {
    'version': 1,
    'id': id,
    'hostSlot': hostSlot,
    'mode': mode.name,
    'seats': [
      for (final entry in profilesBySlot.entries) [entry.key, entry.value],
    ],
    'shops': {
      for (final entry in shopCatalog.entries) entry.key: entry.value.toList(),
    },
    'startedAt': startedAt,
    'clock': _clock,
    'eliminated': _eliminated.toList(),
    'results': [
      for (final result in _results)
        [result.fight.round, result.winner, result.settledAt],
    ],
    'purchases': [
      for (final item in _purchases)
        [
          item.round,
          item.slot,
          item.order,
          item.shop,
          item.item,
          item.price,
          item.at,
        ],
    ],
  };

  static LiteTctMatch fromJson(Object? frame) {
    if (frame is! Map ||
        frame['version'] != 1 ||
        frame['id'] is! String ||
        frame['hostSlot'] is! String ||
        frame['startedAt'] is! int ||
        frame['clock'] is! int ||
        frame['shops'] is! Map ||
        frame['results'] is! List ||
        frame['purchases'] is! List) {
      throw const FormatException('Invalid Tutti contro tutti checkpoint');
    }
    final id = frame['id'] as String;
    final hostSlot = frame['hostSlot'] as String;
    final mode = LiteTctMode.values
        .where((entry) => entry.name == frame['mode'])
        .firstOrNull;
    final profiles = _readSeats(frame['seats']);
    final shops = <String, Set<String>>{};
    for (final entry in (frame['shops'] as Map).entries) {
      if (entry.key is! String || !_identifier(entry.key as String)) {
        throw const FormatException('Invalid shop ID');
      }
      shops[entry.key as String] = _readIds(entry.value);
    }
    final startedAt = frame['startedAt'] as int;
    final clock = frame['clock'] as int;
    if (!_identifier(id) ||
        mode == null ||
        !_validSeats(mode, hostSlot, profiles) ||
        clock < startedAt) {
      throw const FormatException('Invalid match identity or clock');
    }
    final match = LiteTctMatch._(id, hostSlot, mode, profiles, shops, startedAt)
      .._clock = clock;
    match._readResults(frame['results'] as List);
    match._readPurchases(frame['purchases'] as List);
    final eliminated = _readIds(frame['eliminated']);
    if (!match.slots.containsAll(eliminated) ||
        eliminated.length > match.slots.length - 2 ||
        (match.phase != LiteTctPhase.fighting && eliminated.isNotEmpty)) {
      throw const FormatException('Invalid live elimination state');
    }
    match._eliminated.addAll(eliminated);
    return match;
  }

  void _readResults(List<Object?> rows) {
    var earliest = startedAt;
    for (final row in rows) {
      if (row case [final int number, final String winner, final int at]
          when number == _results.length + 1 &&
              number <= rounds &&
              slots.contains(winner) &&
              at >= earliest &&
              at <= _clock) {
        _results.add((
          fight: (match: id, round: number),
          winner: winner,
          settledAt: at,
        ));
        earliest = at + shopDuration.inMilliseconds;
      } else {
        throw const FormatException('Invalid round result');
      }
    }
  }

  void _readPurchases(List<Object?> rows) {
    var earliest = startedAt;
    for (final row in rows) {
      if (row
          case [
            final int round,
            final String slot,
            final String order,
            final String shop,
            final String item,
            final int price,
            final int at,
          ]
          when round >= 1 &&
              round < rounds &&
              round <= _results.length &&
              slots.contains(slot) &&
              _identifier(order) &&
              _offers(shop, item) &&
              at >= earliest &&
              at <= _clock &&
              price > 0) {
        final settledAt = _results[round - 1].settledAt;
        if (at >= settledAt &&
            at < settledAt + shopDuration.inMilliseconds &&
            !_hasOrder(slot, round, order) &&
            price <= _earned(slot, round) - _spent(slot)) {
          _purchases.add((
            round: round,
            slot: slot,
            order: order,
            shop: shop,
            item: item,
            price: price,
            at: at,
          ));
          earliest = at;
          continue;
        }
      }
      throw const FormatException('Invalid match purchase');
    }
  }
}

bool _identifier(String value) => value.isNotEmpty && value.trim() == value;

Map<String, Set<String>> _freezeShops(Map<String, Iterable<String>> values) =>
    Map.unmodifiable({
      for (final entry in values.entries)
        entry.key: Set<String>.unmodifiable(entry.value),
    });

bool _validShops(Map<String, Set<String>> shops) => shops.entries.every(
  (entry) => _identifier(entry.key) && entry.value.every(_identifier),
);

Set<String> _readIds(Object? data) {
  if (data is! List) throw const FormatException('Invalid IDs');
  final result = <String>{};
  for (final value in data) {
    if (value is! String || !_identifier(value) || !result.add(value)) {
      throw const FormatException('Invalid or repeated ID');
    }
  }
  return result;
}

bool _validSeats(
  LiteTctMode mode,
  String hostSlot,
  Map<String, String?> profiles,
) {
  if (profiles.length < 2 || !profiles.containsKey(hostSlot)) return false;
  final identified = profiles.values.nonNulls;
  if (!identified.every(_identifier)) return false;
  return mode == LiteTctMode.local ||
      identified.toSet().length == profiles.length;
}

Map<String, String?> _readSeats(Object? rows) {
  if (rows is! List) throw const FormatException('Invalid lobby seats');
  final seats = <String, String?>{};
  for (final row in rows) {
    if (row case [
      final String slot,
      final String? account,
    ] when _identifier(slot) && !seats.containsKey(slot)) {
      seats[slot] = account;
    } else {
      throw const FormatException('Invalid or repeated slot');
    }
  }
  return seats;
}
