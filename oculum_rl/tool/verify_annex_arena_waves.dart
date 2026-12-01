// Run with the stand-alone Dart SDK on a source-only checkout.
// ignore_for_file: avoid_relative_lib_imports

import 'dart:io';
import 'dart:math';

import '../lib/game/oculum_lite_run.dart';
import 'verify_annex_arena_gate.dart';

void advanceWave(LiteRun run, int wave) {
  for (var tick = 0; tick < 72 && run.annexArenaWave < wave; tick++) {
    run.advanceFrame(.025);
  }
  check(run.annexArenaWave == wave, 'Reached wave $wave');
}

void winWave(LiteRun run) {
  for (final enemy in gateEnemies(run, 'fighters')) {
    fireAt(run, enemy.position);
  }
  run.advanceFrame(.03);
  check(
    gateEnemies(run, 'fighters').isEmpty,
    'All defeats go through real combat',
  );
}

LiteRun reachFinal({int players = 1}) {
  var run = ready(players: players);
  final arena = run.annexArena!;
  check(run.interact(), 'Real entrance started the first wave');
  if (players > 1) {
    final guest = run.coopFighter('ospite')!..position = arena.exit;
    check(
      run.setCoopControls(
        'ospite',
        const Point(0, 0),
        arena.entry,
        attack: false,
        rest: true,
      ),
      'Co-op entry follows the same wave schedule',
    );
    check(arena.contains(guest.position), 'Guest enters same region');
  }
  final lineups = <String>{};
  final observedShapes = <String>{};
  for (var wave = 1; wave <= 6; wave++) {
    advanceWave(run, wave);
    final round = gateEnemies(run, 'fighters');
    check(
      round.isNotEmpty &&
          round.every((enemy) => arena.contains(enemy.position)),
      'Wave $wave starts on the arena platform',
    );
    lineups.add(round.map((enemy) => enemy.kind.name).join(' '));
    if (players == 1) {
      run.position = Point(
        arena.entry.x,
        (arena.topLeft.y + arena.bottomRight.y) * .5,
      );
      for (var tick = 0; tick < 100; tick++) {
        run.advanceFrame(.021);
        observedShapes.addAll(
          round.map(run.annexArenaWarning).nonNulls.map((cue) => cue.shape),
        );
      }
    }
    winWave(run);
    if (wave == 3 || wave == 6) {
      final nextAt = (frame(run)['annexArena'] as Map)['nextAt'];
      check(
        nextAt is num && nextAt > run.time,
        'The intermission has an authoritative deadline',
      );
      run = restore(run);
      check(
        run.annexArenaWave == wave && gateEnemies(run, 'fighters').isEmpty,
        'Checkpoint retains intermission without spawning twice',
      );
    }
  }
  check(lineups.length == 6, 'The six rounds use different lineups');
  if (players == 1) {
    check(
      observedShapes.containsAll(['cone', 'line', 'circle', 'ring', 'sectors']),
      'Five distinct attack geometries are actually telegraphed: $observedShapes',
    );
  }
  advanceWave(run, 7);
  check(
    gateEnemies(run, 'fighters').length == 5,
    'Final starts five actual rivals',
  );
  return run;
}

void rivalsAttackOtherRivalsBeforeThePlayerWins() {
  final run = reachFinal();
  final participants = gateEnemies(run, 'fighters');
  final life = {for (final actor in participants) actor.id: actor.hp};
  final startingLoot = run.loot.length;
  final startingOculum = run.oculum;
  Set<String> readFocus() =>
      ((frame(run)['annexArena'] as Map)['focus'] as Map?)?.values
          .whereType<String>()
          .toSet() ??
      const {};
  var sampledRivalFocus = false;
  var hitAnNpc = false;
  for (var tick = 0; tick < 210; tick++) {
    run.advanceFrame(.02);
    if (tick % 4 == 0) {
      sampledRivalFocus |= readFocus().any(
        (target) => target.startsWith('rival:'),
      );
    }
    hitAnNpc |= participants.any((actor) => actor.hp < life[actor.id]!);
    if (sampledRivalFocus && hitAnNpc) break;
  }
  check(
    sampledRivalFocus && hitAnNpc,
    'An actual arena NPC targeted and damaged another without player attacks',
  );
  check(
    run.loot.length <= startingLoot && run.oculum == startingOculum,
    'Rival attacks do not mint player loot or Oculum',
  );
  final resumed = restore(run);
  check(
    gateEnemies(
          resumed,
          'fighters',
        ).map((actor) => (actor.id, actor.hp)).toList().toString() ==
        gateEnemies(
          run,
          'fighters',
        ).map((actor) => (actor.id, actor.hp)).toList().toString(),
    'Mid-final checkpoint retains roster, IDs and injuries',
  );
  winWave(resumed);
  check(
    resumed.annexArenaPhase == LiteAnnexArenaPhase.cleared &&
        resumed.position == resumed.annexArena!.exit,
    'Winning actor returns outside after the real final',
  );
  check(!resumed.canUseAnnexArenaGate(), 'Cleared encounter does not repeat');
}

void finalWithGuestsStillEjectsOnlyTheDefeated() {
  final run = reachFinal(players: 2);
  final arena = run.annexArena!;
  final guest = run.coopFighter('ospite')!;
  guest.position = arena.entry + const Point(2.6, 0);
  guest.shield = 0;
  check(
    run.setCoopControls(
      'ospite',
      const Point(0, 0),
      guest.position,
      attack: false,
    ),
    'Guest reconnects to running final',
  );
  fireAt(run, guest.position, hostile: true);
  check(
    guest.position == arena.exit &&
        run.expansionArenaDefeated(arena.id, fighter: guest),
    'Guest alone is defeated in the final',
  );
  check(
    run.annexArenaWave == 7 && arena.contains(run.position),
    'Master stays in final',
  );
  final replay = restore(run);
  final other = replay.coopFighter('ospite')!;
  check(
    replay.expansionArenaDefeated(arena.id, fighter: other) &&
        !replay.canUseAnnexArenaGate(other),
    'Final defeat lock survives co-op serialization',
  );
  check(
    gateEnemies(replay, 'fighters').length ==
        gateEnemies(run, 'fighters').length,
    'Final is not duplicated',
  );
}

void main() {
  rivalsAttackOtherRivalsBeforeThePlayerWins();
  stdout.writeln(
    'PASS sei formazioni, finale con cinque rivali, danni fra NPC, recupero e checkpoint',
  );
  finalWithGuestsStillEjectsOnlyTheDefeated();
  stdout.writeln('PASS finale co-op simulato, esclusione singola e ripresa');
}
