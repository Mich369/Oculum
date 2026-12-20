import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/game/oculum_monster_effect_gate.dart';

void main() {
  test('FX follow applied movement once across a snapshot and reconnect', () {
    final gate = MonsterEffectGate('room');
    bool move(
      int sequence, {
      bool applied = true,
      bool historical = false,
      bool visible = true,
      bool moved = true,
    }) => gate.movement(
      appliedRoom: 'room',
      verifiedSequence: sequence,
      historical: historical,
      visible: visible,
      applied: applied,
      before: (0.0, 0.0),
      after: (moved ? 0.5 : 0.0, 0.0),
    );
    expect(move(2, applied: false), isFalse);
    expect(move(2), isTrue);
    expect(move(2), isFalse);
    expect(move(1), isTrue);
    gate.snapshotApplied(2);
    expect(move(1), isFalse);
    expect(move(3, historical: true), isFalse);
    expect(move(3), isFalse);
    expect(move(4, visible: false), isFalse);
    expect(move(4), isFalse);
    expect(move(5, moved: false), isFalse);
    expect(move(6), isTrue);
  });

  test('impact is scoped to encounter, request and target', () {
    final gate = MonsterEffectGate('room');
    bool impact(
      String id,
      String target, {
      bool landed = true,
      bool historical = false,
    }) => gate.impact(
      appliedRoom: 'room',
      encounter: 'fight',
      request: id,
      target: target,
      pendingToResolved: true,
      landed: landed,
      historical: historical,
      visible: true,
    );
    expect(impact('attack', 'a'), isTrue);
    expect(impact('attack', 'a'), isFalse);
    expect(impact('attack', 'b'), isTrue);
    expect(impact('miss', 'a', landed: false), isFalse);
    expect(impact('restored', 'a', historical: true), isFalse);
    expect(impact('restored', 'a'), isFalse);
  });
}
