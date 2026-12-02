part of 'oculum_lite_run.dart';

extension LiteAscensionDust on LiteRun {
  int ascensionDustOf([LiteCoopFighter? fighter]) =>
      fighter?.ascensionDust ?? ascensionDust;

  void _spendAscensionDust(int amount, [LiteCoopFighter? fighter]) {
    assert(amount >= 0 && amount <= ascensionDustOf(fighter));
    if (fighter == null) {
      ascensionDust -= amount;
    } else {
      fighter.ascensionDust -= amount;
    }
  }

  String _dustZone([String encounter = 'combat']) => '$inputArena/$encounter';

  void _awardCombatZoneDust([String encounter = 'combat']) {
    if (_tctMatch != null) return;
    final zone = _dustZone(encounter);
    if (!_dustZones.add(zone)) return;
    if (!_legacyHostDustZones.remove(zone)) ascensionDust++;
    for (final fighter in coopFighters) {
      if (fighter.connected && !fighter.hired) fighter.ascensionDust++;
    }
  }

  void _restoreDustAwards(Map<String, dynamic> frame) {
    if (_tctMatch != null) return;
    _dustZones.addAll(_list(frame['dustZones']).whereType<String>());
    _legacyHostDustZones.addAll(
      _list(frame['legacyHostDustZones']).whereType<String>(),
    );
    if (frame['dustZones'] is List || ascensionDust <= 0) return;

    // Previous builds paid the host as soon as an elite fell. These scene
    // loaders reset the elite marker when opening a new encounter.
    // A resumed completion can still pay eligible guests without crediting
    // the same host twice. Balances and unrelated crystal rewards stay intact.
    final mainFloor =
        !usesSubArena &&
        realm == null &&
        frame['baghestArena'] == null;
    if (!stageClear &&
        eliteDefeated &&
        !restHub &&
        !bossRushActive &&
        (mainFloor || inSecretAct || inDesertEye)) {
      _legacyHostDustZones.add(_dustZone());
    }
  }
}
