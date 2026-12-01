import 'oculum_lite_run.dart';
import 'oculum_lite_tct_match.dart';

enum LiteMusicPhase {
  esplorazione,
  sospetto,
  allerta,
  combattimento,
  intenso,
  miniBoss,
  boss,
  arena,
  conclusione,
}

class LiteAdaptiveSoundtrack {
  static const _hearingRange = 14.0;
  static const _targetedRange = 24.0;
  static const _releaseGrace = .9;
  final _banditIntroductions = <String>{};
  (String, int)? _scope;
  int? _seed;
  double _time = 0;
  double _lastThreatTime = double.negativeInfinity;
  String? _lastCombatTrack;
  LiteMusicPhase phase = LiteMusicPhase.esplorazione;

  double get gain => switch (phase) {
    LiteMusicPhase.sospetto => .78,
    LiteMusicPhase.allerta => .88,
    LiteMusicPhase.conclusione => .82,
    _ => 1,
  };

  ({String track, bool banditIntro}) cue(LiteRun run, {int viewerId = 0}) {
    if (run.seed != _seed || run.time < _time) {
      reset();
      _seed = run.seed;
    }
    _time = run.time;
    final scope = (run.inputArena, viewerId);
    if (scope != _scope) {
      _scope = scope;
      _lastCombatTrack = null;
      _lastThreatTime = double.negativeInfinity;
    }
    if (run.tctMatch case final match?) {
      final fighting = match.phase == LiteTctPhase.fighting;
      phase = fighting ? LiteMusicPhase.arena : LiteMusicPhase.esplorazione;
      return (
        track: '${fighting ? 'scontro' : 'quiete'}-${run.biome.name}',
        banditIntro: false,
      );
    }
    final viewer = run.coopFighters
        .where((fighter) => fighter.id == viewerId && fighter.connected)
        .firstOrNull;
    final listener = viewer?.position ?? run.position;
    var engaged = 0;
    var attacking = 0;
    var suspect = false;
    var miniBoss = false;
    var boss = false;
    var banditIntroReady = false;
    String? bossTrack;
    var bossPriority = 0;
    if (!run.restHub && !run.finished) {
      for (final enemy in run.enemies) {
        if (enemy.hp <= 0 || run.coopImpostorUndercover(enemy)) continue;
        final distance = enemy.position.distanceTo(listener);
        final targetDistance =
            enemy.attackTarget?.distanceTo(listener) ?? double.infinity;
        if (distance > _hearingRange &&
            (distance > _targetedRange || targetDistance > 2.4)) {
          continue;
        }
        suspect |= enemy.guard?.mode == LiteGuardMode.indaga;
        if (!run.enemyEngagedForMusic(enemy)) continue;
        engaged++;
        if (enemy.attacking || targetDistance <= 2.4) attacking++;
        final rank = run.threatRankFor(enemy);
        boss |= rank == LiteThreatRank.boss;
        miniBoss |= rank == LiteThreatRank.miniBoss;
        final (track, priority) = switch (enemy.kind) {
          LiteEnemyKind.veyrth => ('veyrth', 4),
          LiteEnemyKind.granScostumato
              when enemy.errato == null &&
                  (!run.inBanditEscape || enemy.banditWarden) =>
            ('boss-banda', 3),
          LiteEnemyKind.luce => ('luce', 2),
          LiteEnemyKind.ombra => ('ombra', 2),
          _ when rank != LiteThreatRank.normal => ('elite', 1),
          _ => (null, 0),
        };
        if (track == 'boss-banda' && run.banditBossIntroReady(enemy)) {
          banditIntroReady = true;
        }
        if (priority > bossPriority) {
          bossTrack = track;
          bossPriority = priority;
        }
      }
    }
    final biome = (run.goblinCamp || run.inBanditEscape)
        ? LiteBiome.campo
        : switch (run.thirdEncounter?.region) {
            LiteThirdRegion.oblio ||
            LiteThirdRegion.sommerso => LiteBiome.dungeon,
            LiteThirdRegion.nuvole => LiteBiome.postea,
            null when run.realm == LiteRealm.postea => LiteBiome.postea,
            _ => run.secretEnvironmentBiome ?? run.biome,
          };
    if (engaged > 0) {
      final arena = run.annexArena;
      final inAnnex =
          arena != null &&
          run.annexArenaPhase == LiteAnnexArenaPhase.fighting &&
          run.expansionArenaHasEntrant(arena.id, fighter: viewer);
      phase = switch ((
        run.bossRushActive || run.arenaTrial != null || inAnnex,
        boss,
        miniBoss,
      )) {
        (true, _, _) => LiteMusicPhase.arena,
        (_, true, _) => LiteMusicPhase.boss,
        (_, _, true) => LiteMusicPhase.miniBoss,
        _ when engaged >= 4 || attacking >= 3 => LiteMusicPhase.intenso,
        _ when attacking > 0 => LiteMusicPhase.combattimento,
        _ => LiteMusicPhase.allerta,
      };
      final track = bossTrack ?? 'scontro-${biome.name}';
      _lastThreatTime = run.time;
      _lastCombatTrack = track;
      return (
        track: track,
        banditIntro:
            track == 'boss-banda' &&
            banditIntroReady &&
            _banditIntroductions.add(run.inputArena),
      );
    }
    final previous = _lastCombatTrack;
    if (!run.restHub &&
        !run.finished &&
        previous != null &&
        run.time - _lastThreatTime < _releaseGrace) {
      phase = LiteMusicPhase.conclusione;
      return (track: previous, banditIntro: false);
    }
    phase = suspect ? LiteMusicPhase.sospetto : LiteMusicPhase.esplorazione;
    return (track: 'quiete-${biome.name}', banditIntro: false);
  }

  void reset() {
    _seed = null;
    _time = 0;
    _scope = null;
    _lastThreatTime = double.negativeInfinity;
    _lastCombatTrack = null;
    _banditIntroductions.clear();
    phase = LiteMusicPhase.esplorazione;
  }
}
