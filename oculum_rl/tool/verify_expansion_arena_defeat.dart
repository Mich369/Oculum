// Run with the stand-alone Dart SDK on a source-only checkout.
// ignore_for_file: avoid_relative_lib_imports

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../lib/game/oculum_lite_run.dart';

const arena = LiteExpansionArena(
  id: 'campo:arena-nuova:uno',
  topLeft: Point(16, 8),
  bottomRight: Point(23, 15),
  entry: Point(18, 11),
  exit: Point(15.15, 11),
);

void check(bool value, String evidence) {
  if (!value) throw StateError(evidence);
}

LiteRun fight({int players = 1}) {
  final run =
      LiteRun(
          seed: 251,
          hero: LiteHero.duplicatore,
          weapon: LiteWeapon.scettro,
          playerCount: players,
          explorationRoutes: false,
        )
        ..position = arena.exit
        ..obstacles.clear()
        ..fauna.clear()
        ..enemies.clear();
  if (players > 1) addGuest(run, 'alfa');
  if (players > 2) addGuest(run, 'beta');
  run.enemies.add(
    LiteEnemy(8920, LiteEnemyKind.slime, const Point(25, 16), 500)
      ..stunned = .9
      ..cooldown = 100,
  );
  return run;
}

void addGuest(LiteRun run, String account) {
  check(
    run.addCoopFighter(account, 'Tour', LiteHero.evasore, LiteWeapon.scettro),
    'Actor joins the authoritative room',
  );
  connect(run, account);
}

void connect(LiteRun run, String account) {
  final actor = run.coopFighter(account)!;
  check(
    run.setCoopControls(
      account,
      const Point(0, 0),
      actor.position,
      attack: false,
    ),
    'Actor has connected controls',
  );
}

void impact(LiteRun run, Point<double> at, {double damage = 10000}) {
  run.projectiles.add(
    LiteProjectile(
      position: at - const Point(.15, 0),
      direction: const Point(1, 0),
      speed: 12,
      remaining: .28,
      damage: damage,
      fromEnemy: true,
    ),
  );
  run.advanceFrame(.025);
}

Map<String, dynamic> frame(LiteRun run, {bool effects = false}) =>
    jsonDecode(jsonEncode(run.toJson(includeEffects: effects)))
        as Map<String, dynamic>;

void soloDefeatUsesOriginalCurrentLifeOnce() {
  final run = fight()..hp = 80;
  final lives = run.livesRemaining;
  check(run.enterExpansionArena(arena), 'Valid new encounter admits actor');
  check(
    run.position == arena.entry,
    'The same entrance API moves to the arena',
  );
  run.hp = 91;
  check(
    !run.enterExpansionArena(arena),
    'Duplicate entry cannot replace snapshot',
  );
  impact(run, arena.entry);
  check(run.hp == 60, '80 current life at entry becomes 60 upon defeat');
  check(run.position == arena.exit && !run.dead, 'Returns outside alive');
  check(run.livesRemaining == lives, 'Ordinary revival lives are not consumed');
  check(run.expansionArenaDefeated(arena.id), 'Defeat recorded');
  check(
    !run.expansionArenaHasEntrant(arena.id),
    'Defeat consumes active entry',
  );
  impact(run, arena.entry);
  check(
    run.hp == 60 && run.position == arena.exit,
    'Second old hit cannot eject or heal again',
  );
  check(!run.enterExpansionArena(arena), 'Entrance is closed for this actor');
}

void activePlayersContinueAndBanUsesStableAccount() {
  final run = fight(players: 3)..hp = 80;
  final alfa = run.coopFighter('alfa')!..hp = 80;
  final beta = run.coopFighter('beta')!..hp = 73;
  check(run.enterExpansionArena(arena), 'Master enters');
  check(run.enterExpansionArena(arena, fighter: alfa), 'First guest enters');
  check(run.enterExpansionArena(arena, fighter: beta), 'Second guest enters');
  alfa.position = const Point(19.5, 9.5);
  beta.position = const Point(21, 12.5);
  impact(run, alfa.position);
  check(
    alfa.hp == 60 && alfa.position == arena.exit,
    'Only defeated guest is ejected',
  );
  check(run.hp == 80 && beta.hp == 73 && !run.finished, 'Others keep playing');
  check(
    run.expansionArenaHasEntrant(arena.id, fighter: beta),
    'Second guest keeps membership',
  );
  check(run.expansionArenaHasEntrant(arena.id), 'Master keeps membership');

  final online = frame(run, effects: true);
  final actors = online['fighters'] as List;
  final returning =
      actors.singleWhere((actor) => actor['account'] == 'alfa') as Map;
  returning['id'] = alfa.id + 9100;
  returning['connected'] = false;
  final resumed = LiteRun.fromJson(online);
  connect(resumed, 'alfa');
  final rejoined = resumed.coopFighter('alfa')!;
  final other = resumed.coopFighter('beta')!;
  check(rejoined.id != alfa.id, 'Fixture changes transient network actor ID');
  check(
    resumed.expansionArenaDefeated(arena.id, fighter: rejoined),
    'Ban follows the same immutable account',
  );
  check(
    !resumed.expansionArenaDefeated(arena.id, fighter: other),
    'Equal display name carries no shared penalty',
  );
  check(
    !resumed.enterExpansionArena(arena, fighter: rejoined),
    'Rejoin cannot clear arena lock',
  );
  check(
    resumed.expansionArenaHasEntrant(arena.id, fighter: other),
    'Other actor resumes the fight across frame',
  );
}

void hostDoesNotEndCoopWhenEjected() {
  final run = fight(players: 2)..hp = 80;
  final guest = run.coopFighter('alfa')!..hp = 71;
  check(run.enterExpansionArena(arena), 'Master enters');
  check(run.enterExpansionArena(arena, fighter: guest), 'Guest enters');
  guest.position = const Point(21, 10.1);
  impact(run, arena.entry);
  check(
    run.hp == 60 &&
        run.position == arena.exit &&
        !run.hostDown &&
        !run.finished,
    'Master is alive outside',
  );
  check(
    guest.hp == 71 && run.expansionArenaHasEntrant(arena.id, fighter: guest),
    'Guest remains inside without team reset',
  );
  impact(run, guest.position, damage: 9);
  check(guest.hp < 71, 'Combat continues after Master exits');
}

void savesBeforeAndAfterDefeatAndBlocksPhysicalReturn() {
  final run = fight()..hp = 80;
  check(run.enterExpansionArena(arena), 'Enter before checkpoint');
  run.hp = 7;
  final before = LiteRun.fromJson(frame(run));
  impact(before, arena.entry);
  check(
    before.hp == 60,
    'Checkpoint remembers entry life, not current 7 or max life',
  );
  final after = LiteRun.fromJson(frame(before));
  check(
    after.hp == 60 && after.expansionArenaDefeated(arena.id),
    'Defeat and recovered life persist',
  );
  check(after.dash(arena.entry), 'Dash itself remains available outside');
  for (var i = 0; i < 40; i++) {
    after.advanceFrame(.018, move: const Point(1, 0));
    check(
      !arena.contains(after.position),
      'Movement and dash cannot cross the arena boundary',
    );
  }
  check(
    !after.enterExpansionArena(arena),
    'Reloaded run rejects the old arena',
  );
}

void blockedExitFallsBackToSupportedExterior() {
  final run = fight()..hp = 80;
  check(run.enterExpansionArena(arena), 'Initial exit is valid');
  run.obstacles.add(LiteObstacle(14.55, 10.5, 1, 1));
  impact(run, arena.entry);
  check(run.hp == 60 && run.position != arena.exit, 'Blocked exit is avoided');
  check(
    !arena.contains(run.position) && run.position.x > 0 && run.position.y > 0,
    'Fallback is outside on navigable floor',
  );
}

void suspendedArenaRequiresAnActualPlatform() {
  final run =
      LiteRun(
          seed: 251,
          hero: LiteHero.duplicatore,
          weapon: LiteWeapon.scettro,
          explorationRoutes: true,
          suspendedRoutes: true,
        )
        ..obstacles.clear()
        ..fauna.clear()
        ..enemies.clear()
        ..hp = 80;
  const entry = Point<double>(44.5, 27);
  run.enemies.add(
    LiteEnemy(8920, LiteEnemyKind.slime, entry + const Point(1, 0), 500)
      ..stunned = .9
      ..cooldown = 100,
  );
  final safePlatform = run.position;
  check(
    run.usesSuspendedFloor && run.inExplorationAtrium(safePlatform),
    'A real suspended floor has a safe outside platform',
  );
  LiteExpansionArena zone(Point<double> outside) => LiteExpansionArena(
    id: 'campo:arena-nuova:sospesa',
    topLeft: const Point(43, 23),
    bottomRight: const Point(49, 31),
    entry: entry,
    exit: outside,
  );
  check(
    !run.enterExpansionArena(zone(const Point(8, 17))),
    'An exterior point in the void cannot be registered',
  );
  final suspended = zone(safePlatform);
  check(
    run.enterExpansionArena(suspended),
    'A registered exterior platform is valid',
  );
  impact(run, entry);
  check(
    run.hp == 60 &&
        run.position == safePlatform &&
        run.inExplorationAtrium(run.position),
    'Lethal hit returns to the real safe platform',
  );
}

void legacyModesDoNotTriggerAnArenaRecovery() {
  final legacy = fight()
    ..arenaTrial = LiteArenaTrial.caccia
    ..livesRemaining = 0
    ..hp = 80
    ..position = arena.entry;
  check(
    !frame(legacy).containsKey('expansionArenas'),
    'No state added to old format',
  );
  impact(legacy, arena.entry);
  check(
    legacy.dead && legacy.hp == 0,
    'Ordinary trial still has ordinary death',
  );

  final original = fight()..hp = 80;
  check(
    original.enterExpansionArena(arena),
    'Creates a committed new entrance',
  );
  final rushFrame = frame(original);
  rushFrame['bossRush'] = {
    'arena': original.inputArena,
    'roster': [
      ['luce', 13],
    ],
    'elapsed': 0,
    'deployed': [0],
  };
  final rush = LiteRun.fromJson(rushFrame)..livesRemaining = 0;
  check(
    rush.bossRushActive && !rush.enterExpansionArena(arena),
    'Boss Rush cannot admit expansion-arena actors',
  );
  check(
    !rush.expansionArenaHasEntrant(arena.id),
    'Stale memberships are ignored in Boss Rush',
  );
  impact(rush, arena.entry);
  check(rush.hp == 0 && rush.dead, 'Boss Rush keeps normal loss handling');
}

void main() {
  final checks = {
    'Primo ingresso e sconfitta 80→60 una sola volta':
        soloDefeatUsesOriginalCurrentLifeOnce,
    'Guest, continuità del gruppo e rientro account':
        activePlayersContinueAndBanUsesStableAccount,
    'Sconfitta Master e continuità per l’ospite': hostDoesNotEndCoopWhenEjected,
    'Checkpoint, movimento e dash verso varco chiuso':
        savesBeforeAndAfterDefeatAndBlocksPhysicalReturn,
    'Appoggio esterno se il punto previsto è ostruito':
        blockedExitFallsBackToSupportedExterior,
    'Piattaforma sospesa reale e rifiuto di un’uscita nel vuoto':
        suspendedArenaRequiresAnActualPlatform,
    'Isolamento Boss Rush e vecchie sfide':
        legacyModesDoNotTriggerAnArenaRecovery,
  };
  for (final check in checks.entries) {
    check.value();
    stdout.writeln('PASS ${check.key}');
  }
}
