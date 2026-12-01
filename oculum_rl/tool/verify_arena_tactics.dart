// Run with the stand-alone Dart SDK on a source-only checkout.
// ignore_for_file: avoid_relative_lib_imports

import 'dart:io';
import 'dart:math';

import '../lib/game/oculum_lite_arena_tactics.dart';

LiteArenaObservation seen(
  String id,
  double x, {
  String? side,
  bool combatant = true,
  bool visible = true,
  bool defeated = false,
  double? health,
  double pressure = 0,
  String? fighting,
  bool windup = false,
  bool recovery = false,
  bool guarding = false,
  bool impaired = false,
  bool line = true,
  bool dodgeRoute = true,
  double hazard = 0,
}) => LiteArenaObservation(
  id: id,
  side: side,
  position: Point(x, 0),
  combatant: combatant,
  visible: visible,
  defeated: defeated,
  healthEstimate: health,
  observedPressure: pressure,
  engagedOpponentId: fighting,
  interruptibleWindup: windup,
  visibleRecovery: recovery,
  guarding: guarding,
  impaired: impaired,
  attackLineClear: line,
  dodgeRouteClear: dodgeRoute,
  approachHazard: hazard,
);

String? pick(
  Iterable<LiteArenaObservation> observations, {
  LiteArenaTemperament temperament = LiteArenaTemperament.opportunistic,
  String? current,
}) => liteArenaTarget(
  observerId: 'observer',
  observerSide: 'party',
  position: const Point(0, 0),
  attackReach: 4,
  temperament: temperament,
  observations: observations,
  currentTargetId: current,
);

void expectTarget(String? target, String? expected) {
  if (target != expected) throw StateError('Expected $expected, got $target');
}

void excludesInvalidOpponents() {
  final invalid = [
    seen('observer', 0),
    seen('ally', .1, side: 'party', pressure: 1),
    seen('spectator', .2, combatant: false, pressure: 1),
    seen('down', .2, defeated: true, pressure: 1),
    seen('concealed', .2, visible: false, pressure: 1, health: .01),
  ];
  expectTarget(pick(invalid, current: 'concealed'), null);
  expectTarget(pick([...invalid, seen('opponent', 8)]), 'opponent');
}

void temperamentChangesPriorities() {
  final observations = [
    seen('threat', 3, pressure: 1, windup: true),
    seen(
      'opening',
      3,
      health: .25,
      fighting: 'third',
      recovery: true,
      impaired: true,
    ),
  ];
  expectTarget(
    pick(observations, temperament: LiteArenaTemperament.aggressive),
    'threat',
  );
  expectTarget(pick(observations), 'opening');
}

void obstaclesAndDodgeRoutesMatter() {
  final observations = [
    seen('hazard', .8, health: .3, line: false, dodgeRoute: false, hazard: .85),
    seen('safeLane', 3.5),
  ];
  expectTarget(
    pick(observations, temperament: LiteArenaTemperament.cautious),
    'safeLane',
  );
}

void onlyInterruptsReachableWindups() {
  final distant = seen('visibleThreat', 5);
  final windup = seen('nearWindup', 3, windup: true);
  final screened = seen('nearWindup', 3, windup: true, line: false);
  expectTarget(
    pick([distant, windup], temperament: LiteArenaTemperament.aggressive),
    'nearWindup',
  );
  expectTarget(
    pick([distant, screened], temperament: LiteArenaTemperament.aggressive),
    'visibleThreat',
  );
}

void distractionAndVisibleConditionsMatter() {
  final guarding = seen('guarding', 3, guarding: true, fighting: 'observer');
  final recovering = seen(
    'recovering',
    3,
    fighting: 'somebodyElse',
    recovery: true,
    impaired: true,
  );
  expectTarget(pick([guarding, recovering]), 'recovering');
}

void stableThroughTiesAndPreferenceForCurrentTarget() {
  final first = seen('a', 3);
  final second = seen('b', 3, health: 1);
  expectTarget(pick([first, second]), 'a');
  expectTarget(pick([second, first]), 'a');
  expectTarget(pick([first, second], current: 'b'), 'b');
}

void sixParticipantsCanChooseEachOther() {
  final observations = [
    seen('player', 0),
    seen('arena-1', .4),
    seen('arena-2', 7),
    seen('arena-3', 7.4),
    seen('arena-4', 15),
    seen('arena-5', 15.4),
  ];
  final decisions = {
    for (final actor in observations)
      actor.id: liteArenaTarget(
        observerId: actor.id,
        position: actor.position,
        attackReach: 4,
        temperament: LiteArenaTemperament.cautious,
        observations: observations.reversed,
      ),
  };
  expectTarget(decisions['arena-1'], 'player');
  expectTarget(decisions['arena-2'], 'arena-3');
  expectTarget(decisions['arena-3'], 'arena-2');
  expectTarget(decisions['arena-4'], 'arena-5');
  expectTarget(decisions['arena-5'], 'arena-4');
}

void main() {
  final checks = {
    'Esclusione di alleati, spettatori, sconfitti e non visibili':
        excludesInvalidOpponents,
    'Profili aggressivo e opportunista': temperamentChangesPriorities,
    'Ostacoli, traiettorie di schivata e rischi': obstaclesAndDodgeRoutesMatter,
    'Interruzione raggiungibile': onlyInterruptsReachableWindups,
    'Distrazione e condizioni osservate': distractionAndVisibleConditionsMatter,
    'Selezione deterministica e bersaglio corrente':
        stableThroughTiesAndPreferenceForCurrentTarget,
    'Sei partecipanti, anche NPC contro NPC': sixParticipantsCanChooseEachOther,
  };
  for (final check in checks.entries) {
    check.value();
    stdout.writeln('PASS ${check.key}');
  }
}
