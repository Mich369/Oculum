import 'dart:math';

enum LiteArenaTemperament {
  aggressive(proximity: 1.65, pressure: 1.9, opening: .75, safety: .60),
  cautious(proximity: .85, pressure: .50, opening: .85, safety: 1.80),
  opportunistic(proximity: .95, pressure: .65, opening: 1.70, safety: .85);

  const LiteArenaTemperament({
    required this.proximity,
    required this.pressure,
    required this.opening,
    required this.safety,
  });

  final double proximity, pressure, opening, safety;
}

/// A combatant as perceived by one arena opponent. Positions, health bands,
/// actions and conditions come from that observer's own sight or recent cues.
/// Use actor IDs unique within the arena and a shared side only for allies.
class LiteArenaObservation {
  const LiteArenaObservation({
    required this.id,
    required this.position,
    required this.combatant,
    required this.visible,
    this.side,
    this.defeated = false,
    this.healthEstimate,
    this.observedPressure = 0,
    this.engagedOpponentId,
    this.interruptibleWindup = false,
    this.visibleRecovery = false,
    this.guarding = false,
    this.impaired = false,
    this.attackLineClear = false,
    this.dodgeRouteClear = false,
    this.approachHazard = 0,
  }) : assert(
         healthEstimate == null || healthEstimate >= 0 && healthEstimate <= 1,
       ),
       assert(observedPressure >= 0 && observedPressure <= 1),
       assert(approachHazard >= 0 && approachHazard <= 1);

  final String id;
  final String? side;
  final Point<double> position;
  final bool combatant, visible, defeated;
  final double? healthEstimate;
  final double observedPressure;
  final String? engagedOpponentId;
  final bool interruptibleWindup, visibleRecovery, guarding, impaired;
  final bool attackLineClear, dodgeRouteClear;
  final double approachHazard;
}

/// Selects a visible opponent from the observations supplied by the authority.
/// Recovery reflects a visible action, and pressure reflects observed threats.
/// Each spectator, defeated fighter, ally and concealed opponent is excluded.
String? liteArenaTarget({
  required String observerId,
  required Point<double> position,
  required double attackReach,
  required LiteArenaTemperament temperament,
  required Iterable<LiteArenaObservation> observations,
  String? observerSide,
  String? currentTargetId,
}) {
  assert(attackReach.isFinite && attackReach > 0);
  String? target;
  var best = double.negativeInfinity;
  for (final candidate in observations) {
    if (!candidate.combatant ||
        candidate.defeated ||
        !candidate.visible ||
        candidate.id == observerId ||
        observerSide != null && candidate.side == observerSide) {
      continue;
    }

    final distance = position.distanceTo(candidate.position);
    final proximity = attackReach / (attackReach + distance);
    final interruptible =
        candidate.interruptibleWindup &&
        candidate.attackLineClear &&
        distance <= attackReach;
    final distracted =
        candidate.engagedOpponentId != null &&
        candidate.engagedOpponentId != observerId;
    final pressure = candidate.observedPressure + (interruptible ? .65 : 0);
    final opening =
        1 -
        (candidate.healthEstimate ?? 1) +
        (distracted ? .48 : 0) +
        (candidate.visibleRecovery ? .38 : 0) +
        (candidate.impaired ? .28 : 0) -
        (candidate.guarding ? .44 : 0);
    final safety =
        (candidate.attackLineClear ? .40 : -.40) +
        (candidate.dodgeRouteClear ? .45 : 0) -
        candidate.approachHazard * 1.75;
    final score =
        proximity * temperament.proximity +
        pressure * temperament.pressure +
        opening * temperament.opening +
        safety * temperament.safety +
        (candidate.id == currentTargetId ? .14 : 0);
    if (target == null ||
        score > best ||
        score == best && candidate.id.compareTo(target) < 0) {
      best = score;
      target = candidate.id;
    }
  }
  return target;
}
