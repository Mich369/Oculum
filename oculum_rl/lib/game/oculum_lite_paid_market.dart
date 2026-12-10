part of 'oculum_lite_run.dart';

typedef _MarketBoost = ({LitePowerUp power, double perRank, int opensAfter});

const _marketBoosts = <LiteRestItem, _MarketBoost>{
  LiteRestItem.lenteGittata: (
    power: LitePowerUp.occhioLungo,
    perRank: .04,
    opensAfter: 5,
  ),
  LiteRestItem.irideAttrazione: (
    power: LitePowerUp.irideVorace,
    perRank: .60,
    opensAfter: 4,
  ),
  LiteRestItem.richiamoDellaSquadra: (
    power: LitePowerUp.legameVigile,
    perRank: .06,
    opensAfter: 9,
  ),
  LiteRestItem.sigilloDelloScudo: (
    power: LitePowerUp.pelleRunica,
    perRank: 5,
    opensAfter: 12,
  ),
  LiteRestItem.impugnaturaDifensiva: (
    power: LitePowerUp.ferroVivo,
    perRank: 8,
    opensAfter: 16,
  ),
  LiteRestItem.sigilloDelRiflusso: (
    power: LitePowerUp.riflusso,
    perRank: 3,
    opensAfter: 19,
  ),
  LiteRestItem.incisoDelleSchegge: (
    power: LitePowerUp.schegge,
    perRank: 5,
    opensAfter: 24,
  ),
};

final _marketPowerItems = {
  for (final entry in _marketBoosts.entries) entry.value.power: entry.key,
};

extension LitePaidMarket on LiteRun {
  static const _marketFloors = {6, 12, 18, 24, 32};

  bool get secretMarketOpen =>
      inSecretAct &&
      stageClear &&
      !finished &&
      _marketFloors.contains(secretDepth);

  List<LiteRestStation> get secretMarketStations {
    if (!secretMarketOpen) return const [];
    if (secretDepth == 32)
      return const [
        LiteRestStation.forge,
        LiteRestStation.merchant,
        LiteRestStation.art,
      ];
    final vendor = (seed ^ (secretDepth * 901 + secretDepth ~/ 6)).isEven
        ? LiteRestStation.merchant
        : LiteRestStation.forge;
    return [vendor, LiteRestStation.art];
  }

  Point<double> _secretMarketPlace(LiteRestStation station) {
    final floor = secretFloor!;
    final preferred = switch (station) {
      LiteRestStation.forge => const Point<double>(62.6, 21.1),
      LiteRestStation.merchant => const Point<double>(69.2, 20.4),
      LiteRestStation.art => const Point<double>(72.7, 32.0),
      LiteRestStation.tavern => const Point<double>(60.3, 31.3),
      LiteRestStation.seer => const Point<double>(74, 23.1),
      LiteRestStation.relics => const Point<double>(73, 26.4),
    };
    return floor._marketPlaces.putIfAbsent(
      station,
      () => floor._groundedSite(preferred, 2.4),
    );
  }

  int get _marketProgress => max(
    milestoneFloors,
    inSecretAct ? 36 + secretDepth : stage + actRoom + thirdRoom,
  );

  bool isPaidMarketBoost(LiteRestItem item) => _marketBoosts.containsKey(item);
  int paidMarketRank(LiteRestItem item) => _marketRanks[item] ?? 0;

  int paidMarketRankLimit(LiteRestItem item) =>
      rankLimitForProgress(item, _marketProgress);

  static int priceForRank(LiteRestItem item, int currentRank) =>
      item.basePrice + currentRank * 26;

  static bool containsBoost(LiteRestItem item) => _marketBoosts.containsKey(item);

  static int rankLimitForProgress(LiteRestItem item, int clearedFloors) {
    final entry = _marketBoosts[item];
    if (entry == null) return 0;
    final beyond = clearedFloors - entry.opensAfter;
    return beyond < 0
        ? 0
        : beyond < 10
        ? 1
        : beyond < 22
        ? 2
        : 3;
  }

  bool restItemInStock(LiteRestItem item) {
    if (thirdMarketOfferLocked(item)) return false;
    if (item == LiteRestItem.radarSegreto) return tctMatch == null;
    if (item == LiteRestItem.occhioAnima) return tctMatch == null;
    if (!isPaidMarketBoost(item)) return true;
    if (paidMarketRankLimit(item) == 0) return false;
    if (!inSecretAct) return true;
    if (!secretMarketOpen || !secretMarketStations.contains(item.station))
      return false;
    if (secretDepth == 32) return true;
    final eligible = _marketBoosts.keys
        .where((offer) => offer.station == item.station)
        .toList();
    final selected =
        (seed ^ (secretDepth * 41 + secretDepth ~/ 6)) % eligible.length;
    return item == eligible[selected] ||
        item == eligible[(selected + 1) % eligible.length];
  }

  double _paidMarketPower(LitePowerUp power) {
    final item = _marketPowerItems[power];
    return item == null
        ? 0
        : _marketBoosts[item]!.perRank * paidMarketRank(item);
  }

  void _grantPaidMarketBoost(LiteRestItem item) {
    final entry = _marketBoosts[item]!;
    _marketRanks[item] = paidMarketRank(item) + 1;
    switch (entry.power) {
      case LitePowerUp.pelleRunica:
        if (!hostDown) shield += entry.perRank;
        for (final fighter in coopFighters) {
          if (fighter.hp > 0) fighter.shield += entry.perRank;
        }
      case LitePowerUp.ferroVivo:
        for (final fighter in coopFighters) {
          fighter._teamBlockBonus = _power(LitePowerUp.ferroVivo).round();
        }
      default:
        break;
    }
  }

  void _restorePaidMarketRanks(Object? raw) {
    if (raw is! Map) return;
    for (final item in _marketBoosts.keys) {
      final rank = _int(raw[item.name]).clamp(0, 3);
      if (rank > 0) _marketRanks[item] = rank;
    }
  }
}
