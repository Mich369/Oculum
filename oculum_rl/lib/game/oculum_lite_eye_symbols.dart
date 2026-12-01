part of 'oculum_lite_run.dart';

enum LiteEyeRelicUpgrade {
  stillnessRing(LiteSecretRelic.stillnessRing, 1, 3, 2),
  clownHammer(LiteSecretRelic.clownHammer, 2, 1, 1.25);

  const LiteEyeRelicUpgrade(this.relic, this.cost, this._base, this._upgraded);

  final LiteSecretRelic relic;
  final int cost;
  final double _base;
  final double _upgraded;

  String effectLabel({required bool upgraded}) {
    final value = upgraded ? _upgraded : _base;
    return switch (this) {
      stillnessRing => 'Invisibilità dopo ${value.round()} s da fermo.',
      clownHammer =>
        value == 1
            ? 'Danno base del colpo orbitante.'
            : 'Colpo orbitante · +${((value - 1) * 100).round()}% danni prima delle difese.',
    };
  }
}

extension LiteEyeSymbols on LiteRun {
  /// Available in this run. Pass the guest whose personal balance is shown.
  int eyeSymbolsOf([LiteCoopFighter? fighter]) =>
      fighter?._eyeSymbols ?? _eyeSymbols;

  bool eyeRelicUpgraded(
    LiteEyeRelicUpgrade upgrade, [
    LiteCoopFighter? fighter,
  ]) => _eyeRelicUpgrades[fighter?.account ?? '']?.contains(upgrade) ?? false;

  bool canBuyEyeRelicUpgrade(
    LiteEyeRelicUpgrade upgrade, [
    LiteCoopFighter? fighter,
  ]) =>
      _tctMatch == null &&
      !finished &&
      (fighter == null
          ? !hostDown && !soloOpenFrozen
          : coopFighters.contains(fighter) &&
                fighter.connected &&
                fighter.hp > 0) &&
      hasSecretRelic(upgrade.relic, fighter) &&
      !eyeRelicUpgraded(upgrade, fighter) &&
      eyeSymbolsOf(fighter) >= upgrade.cost;

  /// Runs locally for a solo player and on the match authority for co-op.
  /// A rank can be purchased once, so retransmission after rejoin is harmless.
  bool buyEyeRelicUpgrade(
    LiteEyeRelicUpgrade upgrade, {
    LiteCoopFighter? fighter,
  }) {
    if (!canBuyEyeRelicUpgrade(upgrade, fighter)) return false;
    (_eyeRelicUpgrades[fighter?.account ?? ''] ??= {}).add(upgrade);
    if (fighter == null) {
      _eyeSymbols -= upgrade.cost;
    } else {
      fighter._eyeSymbols -= upgrade.cost;
    }
    return true;
  }

  double _eyeRelicEffectValue(
    LiteEyeRelicUpgrade upgrade,
    LiteCoopFighter? fighter,
  ) => eyeRelicUpgraded(upgrade, fighter) ? upgrade._upgraded : upgrade._base;

  double stillnessRingDelay([LiteCoopFighter? fighter]) =>
      _eyeRelicEffectValue(LiteEyeRelicUpgrade.stillnessRing, fighter);

  Map<String, List<String>> get _eyeRelicUpgradeFrame => {
    for (final entry in _eyeRelicUpgrades.entries)
      entry.key: [for (final upgrade in entry.value) upgrade.name],
  };

  void _restoreEyeRelicUpgrades(Object? raw) {
    if (raw is! Map) return;
    for (final fighter in <LiteCoopFighter?>[null, ...coopFighters]) {
      final key = fighter?.account ?? '';
      if (raw[key] case final List saved) {
        final purchased = {
          for (final upgrade in LiteEyeRelicUpgrade.values)
            if (saved.contains(upgrade.name) &&
                hasSecretRelic(upgrade.relic, fighter))
              upgrade,
        };
        if (purchased.isNotEmpty) _eyeRelicUpgrades[key] = purchased;
      }
    }
  }

  // Called at the same terminal encounter defeat that enters the Boss Rush
  // roster. The ledger records the boss instance, independently of balances.
  void _awardEyeSymbolForBoss(LiteEnemy enemy) {
    if (enemy.id <= 0 ||
        _tctMatch != null ||
        _rushBossFor(enemy) != null ||
        !_eyeSymbolBosses.add(enemy.id)) {
      return;
    }
    _eyeSymbols++;
    for (final fighter in coopFighters) {
      // As with other party rewards, a connected actor shares the defeat
      // while down. The authority settles the recipients at the kill.
      if (fighter.connected) fighter._eyeSymbols++;
    }
  }

  void _restoreEyeSymbols(Map<String, dynamic> frame) {
    _eyeSymbols = max(0, _int(frame['eyeSymbols']));
    _eyeSymbolBosses.addAll(
      _list(frame['eyeSymbolBosses']).whereType<int>().where((id) => id > 0),
    );
  }
}
