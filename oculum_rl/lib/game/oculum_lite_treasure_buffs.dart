part of 'oculum_lite_run.dart';

class _LiteTreasureBuffs {
  static const _persistent = {
    LiteRareFloorBuff.movimento,
    LiteRareFloorBuff.cadenza,
    LiteRareFloorBuff.danno,
    LiteRareFloorBuff.difesa,
    LiteRareFloorBuff.scudoOculum,
  };
  static const wardCapacity = 20.0;
  final _effects = <LiteRareFloorBuff>{};
  double ward = 0;

  bool get active => _effects.isNotEmpty;
  bool has(LiteRareFloorBuff effect) => _effects.contains(effect);
  List<Object> get frame => [
    for (final effect in _effects) effect.name,
    if (has(LiteRareFloorBuff.scudoOculum)) ward,
  ];

  void restore(Object? saved) {
    _effects.clear();
    ward = 0;
    if (saved is! List) return;
    for (final effect in _persistent) {
      if (saved.contains(effect.name)) _effects.add(effect);
    }
    if (has(LiteRareFloorBuff.scudoOculum) && saved.last is num) {
      ward = _num(saved.last).clamp(0.0, wardCapacity);
    }
  }

  void add(LiteRareFloorBuff effect) {
    if (!_persistent.contains(effect)) return;
    _effects.add(effect);
    if (effect == LiteRareFloorBuff.scudoOculum) rechargeWard();
  }

  void rechargeWard() {
    if (has(LiteRareFloorBuff.scudoOculum)) ward = wardCapacity;
  }

  double absorb(double amount) {
    final absorbed = min(ward, max(0.0, amount));
    ward -= absorbed;
    return absorbed;
  }
}

extension LiteTreasureBonuses on LiteRun {
  int rareFloorBuffRank(LiteRareFloorBuff buff, [LiteCoopFighter? fighter]) {
    final kit = fighter?.supply ?? supply;
    return (buff == LiteRareFloorBuff.revive
            ? kit.token
            : kit._treasureBuffs.has(buff))
        ? 1
        : 0;
  }

  double floorOculumWard([LiteCoopFighter? fighter]) =>
      (fighter?.supply ?? supply)._treasureBuffs.ward;

  double _treasureMoveScale([LiteCoopFighter? fighter]) =>
      rareFloorBuffRank(LiteRareFloorBuff.movimento, fighter) == 1 ? 1.08 : 1;

  double _treasureAttackScale([LiteCoopFighter? fighter]) =>
      rareFloorBuffRank(LiteRareFloorBuff.cadenza, fighter) == 1 ? 1.10 : 1;

  void _applyRareFloorBuff(LiteRareFloorBuff buff, [LiteCoopFighter? fighter]) {
    final kit = fighter?.supply ?? supply;
    switch (buff) {
      case LiteRareFloorBuff.scudo:
        if (fighter == null) {
          shield += 20;
        } else {
          fighter.shield += 20;
        }
      case LiteRareFloorBuff.revive:
        kit.token = true;
      default:
        kit._treasureBuffs.add(buff);
    }
  }
}
