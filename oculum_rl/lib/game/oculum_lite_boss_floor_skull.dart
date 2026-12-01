part of 'oculum_lite_run.dart';

extension LiteBossFloorSkull on LiteRun {
  static const breakupDuration = 1.65;

  Point<double>? get bossFloorSkullSite {
    if (restHub || bossRushActive) return null;
    if (secretFloor case final floor?) {
      return floor.encounter == null
          ? null
          : floor._groundedSite(floor._exit - const Point<double>(4.5, 0), 2);
    }
    return hasChamber ? chamberCenter : null;
  }

  double? get bossFloorSkullStartedAt {
    if (_bossFloorSkull case (final arena, final start)
        when stageClear && bossFloorSkullSite != null && arena == inputArena) {
      return start;
    }
    return null;
  }

  void _breakBossFloorSkull() {
    if (bossFloorSkullSite == null || _bossFloorSkull?.$1 == inputArena) return;
    _bossFloorSkull = (inputArena, time);
  }

  void _restoreBossFloorSkull(Object? raw) {
    if (raw case [final String arena, final num start]
        when arena == inputArena &&
            stageClear &&
            start.isFinite &&
            start >= 0 &&
            start <= time &&
            time - start < breakupDuration &&
            bossFloorSkullSite != null) {
      _bossFloorSkull = (arena, start.toDouble());
    }
  }
}
