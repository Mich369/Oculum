// Run with the stand-alone Dart SDK on a source-only checkout.
// ignore_for_file: avoid_relative_lib_imports

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../lib/game/oculum_lite_run.dart';

const seed = 251;
const path = <Point<double>>[
  Point(31.25, 21.9),
  Point(38, 21.9),
  Point(38, 21.48),
  Point(42.1, 21.48),
  Point(44.65, 27),
  Point(47.66, 19.8),
  Point(47.66, 12.4),
  Point(61.5, 12.4),
  Point(69.1, 8.5),
  Point(77.8, 9.75),
  Point(93.25, 9.75),
  Point(93.25, 20.25),
  Point(103, 22.95),
  Point(113.0, 22.95),
  Point(120.5, 22.95),
  Point(120.5, 16.05),
  Point(120.5, 14.15),
];

void check(bool value, String evidence) {
  if (!value) throw StateError(evidence);
}

LiteRun campaign({int players = 1}) {
  final run = LiteRun(
    seed: seed,
    hero: LiteHero.duplicatore,
    weapon: LiteWeapon.scettro,
    biome: LiteBiome.campo,
    explorationRoutes: true,
    suspendedRoutes: true,
    playerCount: players,
  )..shield = 100000;
  if (players == 2) {
    check(
      run.addCoopFighter(
        'ospite',
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.scettro,
      ),
      'Prepared guest',
    );
  }
  return run;
}

Map<String, dynamic> frame(LiteRun run) =>
    jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
        as Map<String, dynamic>;

LiteRun restore(LiteRun run) => LiteRun.fromJson(frame(run));

List<LiteEnemy> gateEnemies(LiteRun run, String group) {
  final state = frame(run)['annexArena'] as Map;
  final ids = (state[group] as List).cast<int>();
  return run.enemies
      .where((enemy) => ids.contains(enemy.id) && enemy.hp > 0)
      .toList();
}

LiteRun discover({int players = 1}) {
  final run = campaign(players: players);
  check(
    run.annexArenaPhase == LiteAnnexArenaPhase.hidden,
    'The map starts with the gate concealed',
  );
  check(
    !run.explorationLandmarks.any((mark) => mark.label == LiteAnnexArena.label),
    'Unseen gate has no map marker',
  );
  for (final waypoint in path) {
    for (var i = 0; i < 450 && run.position.distanceTo(waypoint) >= .09; i++) {
      for (final enemy in run.enemies) {
        enemy.stunned = 200;
      }
      run.advanceFrame(.02, move: waypoint - run.position, walk: true);
    }
    check(
      run.position.distanceTo(waypoint) < .09,
      'Walk reaches $waypoint from ${run.position}',
    );
  }
  check(
    run.hasMapped(LiteMapSector.corteEst) &&
        run.hasMapped(LiteMapSector.annessoEst),
    'Both branch sectors were physically visited',
  );
  check(
    run.annexArenaPhase == LiteAnnexArenaPhase.guarded &&
        !run.canUseAnnexArenaGate(),
    'Approaching reveals a locked gate',
  );
  check(
    run.explorationLandmarks.any((mark) => mark.label == LiteAnnexArena.label),
    'Exploration reveals the gate map marker',
  );
  return run;
}

void fireAt(
  LiteRun run,
  Point<double> at, {
  bool hostile = false,
  int? allyId,
}) {
  run.projectiles.add(
    LiteProjectile(
      position: at - const Point(.13, 0),
      direction: const Point(1, 0),
      speed: 15,
      remaining: .27,
      damage: 10000,
      fromEnemy: hostile,
      magic: true,
      ownerCanHeal: allyId == null,
      sourceCloneId: allyId,
    ),
  );
  run.advanceFrame(.025);
}

void reachAndDefeatTheTwoGuardians() {
  final run = discover();
  final guardians = gateEnemies(run, 'guardians');
  check(guardians.length == 2, 'The new preliminary encounter exists');
  final normal = run.enemies.firstWhere(
    (other) =>
        other.kind == LiteEnemyKind.scostubandito && !guardians.contains(other),
  );
  check(
    guardians.every((guard) => guard.hp == normal.maxHp * 2),
    'Each has exactly 100% more life than an ordinary foe',
  );

  final checkpoint = restore(run);
  check(
    gateEnemies(checkpoint, 'guardians')
        .map((enemy) => enemy.id)
        .toSet()
        .containsAll(guardians.map((enemy) => enemy.id)),
    'The checkpoint retains both guardian IDs',
  );
  final first = gateEnemies(checkpoint, 'guardians').first;
  fireAt(checkpoint, first.position);
  checkpoint.advanceFrame(.025);
  check(
    gateEnemies(checkpoint, 'guardians').length == 1 &&
        !checkpoint.canUseAnnexArenaGate(),
    'One live guardian is enough to keep it locked',
  );
  final finalGuard = gateEnemies(checkpoint, 'guardians').single;
  fireAt(checkpoint, finalGuard.position);
  checkpoint.advanceFrame(.025);
  check(
    checkpoint.annexArenaPhase == LiteAnnexArenaPhase.ready &&
        checkpoint.canUseAnnexArenaGate(),
    'Both kills open the real gate',
  );
  final accessible = restore(checkpoint);
  check(
    accessible.canUseAnnexArenaGate() &&
        gateEnemies(accessible, 'guardians').isEmpty,
    'Opened gate remains open after restore',
  );
}

void guardianUsesTwoReadableAttackWindows() {
  final run = discover();
  final guardians = gateEnemies(run, 'guardians');
  final striker = guardians.firstWhere((guard) => guard.combatCycle.isEven)
    ..stunned = 0
    ..cooldown = 0;
  run.position = striker.position + const Point(1.6, 0);
  LiteSecretCue waitForCue() {
    for (var i = 0; i < 240; i++) {
      run.advanceFrame(.01);
      if (run.annexArenaWarning(striker) case final cue?) return cue;
    }
    throw StateError('Expected guardian telegraph');
  }

  final sweep = waitForCue();
  check(
    sweep.shape == 'cone' && sweep.duration == .57,
    'A directional fendente attacks first',
  );
  while (striker.windup > 0) {
    run.advanceFrame(.01);
  }
  check(
    striker.cooldown <= .48 && striker.cooldown > .46,
    'First attack waits before another telegraph',
  );
  final slam = waitForCue();
  check(
    slam.shape == 'circle' &&
        slam.duration == .92 &&
        slam.radius > sweep.radius,
    'Second committed attack is an area slam',
  );
  final saved = restore(run);
  final restored = saved.enemies.singleWhere((enemy) => enemy.id == striker.id);
  check(
    saved.annexArenaWarning(restored)?.id == slam.id,
    'Attack type and timing survive checkpoint',
  );
}

LiteRun ready({int players = 1}) {
  final run = discover(players: players);
  for (final guard in gateEnemies(run, 'guardians')) {
    fireAt(run, guard.position);
  }
  run.advanceFrame(.05);
  check(run.canUseAnnexArenaGate(), 'Gate is ready');
  return run;
}

void actualDoorStartsTheEncounterAndEjectsOneActor() {
  final run = ready(players: 2);
  final shell = run.annexArena!;
  final guest = run.coopFighter('ospite')!..position = shell.exit;
  guest.hp = 80;
  check(
    run.setCoopControls(
      'ospite',
      const Point(0, 0),
      shell.entry,
      attack: false,
      rest: true,
    ),
    'Co-op R is routed to the authoritative door',
  );
  check(
    run.annexArenaPhase == LiteAnnexArenaPhase.fighting &&
        guest.position == shell.entry,
    'The guest R starts the first encounter',
  );
  check(run.interact(), 'The real local R uses the same gate');
  run.position = shell.entry + const Point(2.6, 0);
  check(
    gateEnemies(run, 'fighters').length == 1,
    'No duplicate fighter after two entrants',
  );
  final resumed = restore(run);
  final restoredGuest = resumed.coopFighter('ospite')!;
  fireAt(resumed, restoredGuest.position, hostile: true);
  check(
    restoredGuest.hp == 60 && restoredGuest.position == shell.exit,
    'Actual encounter ejects guest at 75% of entry life',
  );
  check(
    resumed.annexArenaPhase == LiteAnnexArenaPhase.fighting &&
        shell.contains(resumed.position),
    'Master continues the same encounter',
  );
  check(
    !resumed.canUseAnnexArenaGate(restoredGuest),
    'The defeated guest cannot reuse the actual gate',
  );
  final opponent = gateEnemies(resumed, 'fighters').single;
  final life = opponent.hp;
  fireAt(resumed, opponent.position, allyId: restoredGuest.id);
  check(
    opponent.hp == life,
    'The eliminated guest cannot attack across the threshold',
  );
  fireAt(resumed, opponent.position);
  for (var i = 0; i < 40 && resumed.annexArenaWave == 1; i++) {
    resumed.advanceFrame(.03);
  }
  check(
    resumed.annexArenaWave == 2 &&
        resumed.annexArenaPhase == LiteAnnexArenaPhase.fighting &&
        shell.contains(resumed.position),
    'Master can enter the second fight after the guest is ejected',
  );
}

void main() {
  reachAndDefeatTheTwoGuardians();
  stdout.writeln(
    'PASS seed $seed, cammino fino al varco, Vita raddoppiata, apertura e salvataggio',
  );
  guardianUsesTwoReadableAttackWindows();
  stdout.writeln('PASS fendente e schianto con due attese separate');
  actualDoorStartsTheEncounterAndEjectsOneActor();
  stdout.writeln(
    'PASS R in solo e co-op simulato, esclusione singola e avanzamento',
  );
}
