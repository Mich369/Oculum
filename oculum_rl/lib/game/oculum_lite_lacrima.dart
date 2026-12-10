part of 'oculum_lite_run.dart';

extension LiteFrozenTear on LiteRun {
  static const itemId = 'relic:lacrimaCongelata';
  static const maxStacks = 20;
  static const duration = 3.0;
  static const slowPerStack = .005;
  static const item = LiteInventoryItem._(
    itemId,
    'Lacrima Congelata',
    LiteInventoryKind.relic,
    1,
    LiteInventoryShape._short,
    artwork: 'assets/oculum/lite/lacrima-congelata-ink.png',
  );

  bool get relicMerchantAvailable =>
      thirdMarket?.$1 == LiteRestStation.relics || _ambientRelicMerchantAvailable;

  bool get _ambientRelicMerchantAvailable {
    final floor = visibleCampaignFloor;
    if (floor < 4 || inSecretAct || tctMatch != null) return false;
    final chance = min(28, 8 + floor ~/ 3 + difficulty.index * 2);
    final stock = _LiteRandom(seed ^ (stage * 18947) ^ 0x32154)
      ..nextDouble();
    return stock.nextInt(100) < chance;
  }

  bool _frozenTearEquipped(LiteCoopFighter? fighter) =>
      (fighter?.supply ?? supply)._ownsFrozenTear &&
      inventoryGrid(fighter).entries.any(
        (entry) => entry.item.id == itemId && entry.placement != null,
      );
}

extension LiteFrozenTearEnemy on LiteEnemy {
  void _pruneFrozenTear(double time) {
    final expiry = _tearUntil;
    expiry?.removeWhere((end) => time >= end - 1e-8);
    if (expiry?.isEmpty == true) _tearUntil = null;
  }

  void _addFrozenTear(double time) {
    _pruneFrozenTear(time);
    final expiry = _tearUntil ??= [];
    if (expiry.length < LiteFrozenTear.maxStacks) {
      expiry.add(time + LiteFrozenTear.duration);
    }
  }

  int frozenTearStacks(double time) =>
      _tearUntil?.where((end) => time < end - 1e-8).length ?? 0;

  double frozenTearPace(double time) =>
      1.0 - LiteFrozenTear.slowPerStack * frozenTearStacks(time);

  void _restoreFrozenTear(Object? saved) {
    if (hp <= 0 || saved is! List) return;
    final expiry = <double>[
      for (final end in saved.take(LiteFrozenTear.maxStacks))
        if (end is num && end.isFinite && end > 0) end.toDouble(),
    ];
    if (expiry.isNotEmpty) _tearUntil = expiry;
  }
}
