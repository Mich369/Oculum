import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _arena() =>
    LiteRun(
        seed: 251,
        hero: LiteHero.duplicatore,
        weapon: LiteWeapon.spadaScudo,
      )
      ..position = const Point(12, 11)
      ..stageClear = false
      ..restHub = false
      ..enemies.clear()
      ..fauna.clear()
      ..obstacles.clear();

LiteClone _escort(LiteRun run, LiteCompanion companion) {
  final value = LiteClone(
    const Point(14, 11),
    70,
    companion.weapon,
    id: 911,
    companion: companion,
  );
  run.clones.add(value);
  return value;
}

LiteEnemy _dummy(LiteRun run, double delta) {
  final value = LiteEnemy(
    910,
    LiteEnemyKind.costrutto,
    Point(14 + delta, 11),
    100,
  )..stunned = 20;
  run.enemies.add(value);
  return value;
}

void main() {
  const escorts = [LiteCompanion.babyForestDemon, LiteCompanion.drone];
  for (final companion in escorts) {
    test(companion.name + ' dashes in combat and retains it when restored', () {
      final run = _arena();
      final pet = _escort(run, companion);
      _dummy(run, companion == LiteCompanion.drone ? 2.4 : 5.5);
      expect(companion.discovery, isNull);
      final origin = pet.position;
      run.step(1 / 120);
      expect(pet.petDashing, isTrue);
      expect(pet.position, origin);
      expect(run.burstTraceFor(pet.id), isNotNull);
      for (final effects in [false, true]) {
        final resumed = LiteRun.fromJson(run.toJson(includeEffects: effects));
        final restored = resumed.clones.single;
        expect(restored.petDashing, isTrue);
        resumed.step(1 / 120);
        expect(restored.position.distanceTo(origin), greaterThan(0));
        expect(restored.position.distanceTo(origin), lessThan(.3));
      }
      expect(run.discoveredPets, isNot(contains(companion)));
    });

    test(
      companion.name + ' uses its level one ability and respects stealth',
      () {
        final run = _arena();
        final pet = _escort(run, companion)..cooldown = 0;
        expect(pet.level, 1);
        final target = _dummy(
          run,
          companion == LiteCompanion.drone ? 2.3 : 3.1,
        );
        run.step(1 / 120);
        expect(pet.swing, greaterThan(0));
        expect(target.hp, lessThan(target.maxHp));
        if (companion == LiteCompanion.drone) {
          expect(target.shockRemaining, greaterThan(0));
          expect(target.shockSource, pet.position);
        }
        final snapshot = run.toJson(includeEffects: true);
        final snapshotPet = (snapshot['clones'] as List).single as Map;
        expect(snapshotPet['escortSkillCooldown'], LiteRun.springCooldown);
        final returned = LiteRun.fromJson(snapshot);
        expect(
          (returned.toJson()['clones'] as List).single['escortSkillCooldown'],
          LiteRun.springCooldown,
        );

        final hidden = _arena();
        final quietPet = _escort(hidden, companion)..cooldown = 0;
        final untouched = _dummy(
          hidden,
          companion == LiteCompanion.drone ? 2.3 : 3.1,
        );
        untouched.guard = LiteGuard(untouched.position)
          ..facing = const Point(1, 0);
        expect(hidden.companionConcealed(quietPet), isTrue);
        hidden.step(1 / 120);
        expect(quietPet.petDashing, isFalse);
        expect(quietPet.swing, 0);
        expect(untouched.hp, untouched.maxHp);
      },
    );
  }
}
