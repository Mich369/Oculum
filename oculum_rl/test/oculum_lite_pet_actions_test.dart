import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _arena({int playerCount = 1}) =>
    LiteRun(
        seed: 251,
        hero: LiteHero.duplicatore,
        weapon: LiteWeapon.spadaScudo,
        playerCount: playerCount,
      )
      ..position = const Point(12, 11)
      ..stageClear = false
      ..restHub = false
      ..enemies.clear()
      ..fauna.clear()
      ..obstacles.clear();

LiteEnemy _dummy(int id, Point<double> position) =>
    LiteEnemy(id, LiteEnemyKind.costrutto, position, 10000)..stunned = 20;

void _step(LiteRun run, int frames) {
  for (var i = 0; i < frames; i++) {
    run.step(1 / 120);
  }
}

void main() {
  test('every recruitable pet dashes in combat without teleporting', () {
    final roster = LiteCompanion.values.where((pet) => pet.discovery != null);
    expect(roster, hasLength(10));
    for (final species in roster) {
      final run = _arena();
      expect(run.bringStarterPet(species), isTrue, reason: species.name);
      final pet = run.clones.single;
      const origin = Point<double>(14, 11);
      pet.position = origin;
      final dx = switch (species) {
        LiteCompanion.divoramituMini => 8.1,
        LiteCompanion.bunnys => 4.0,
        _ when pet.weapon.range > 5 && pet.weapon != LiteWeapon.boomerang =>
          2.4,
        _ => 5.5,
      };
      if (species == LiteCompanion.bunnys) run.position = const Point(22, 11);
      run.enemies.add(_dummy(990, origin + Point(dx, 0)));
      _step(run, 1);
      expect(pet.petDashing, isTrue, reason: species.name);
      expect(pet.position, origin, reason: species.name);
      expect(run.burstTraceFor(pet.id), isNotNull, reason: species.name);
      _step(run, 5);
      expect(
        pet.position.distanceTo(origin),
        inInclusiveRange(.50, .90),
        reason: species.name,
      );
    }
  });

  test('guest pet dash crosses save and frame, then stops before a wall', () {
    final host = _arena(playerCount: 2);
    host.addCoopFighter('guest', 'Ospite', LiteHero.ashley, LiteWeapon.guanti);
    final guest = host.coopFighter('guest')!..position = const Point(13, 11);
    host.setCoopControls(
      'guest',
      const Point(0, 0),
      guest.position,
      attack: false,
    );
    final pet = LiteClone(
      const Point(14, 11),
      75,
      LiteCompanion.armadilloCompagno.weapon,
      id: 991,
      ownerId: guest.id,
      companion: LiteCompanion.armadilloCompagno,
    );
    host.clones.add(pet);
    host.enemies.add(_dummy(990, const Point(19.5, 11)));
    _step(host, 6);
    expect(pet.petDashing, isTrue);

    final frame = LiteRun.fromJson(host.toJson(includeEffects: true));
    final save = LiteRun.fromJson(host.toJson());
    expect(frame.burstTraceFor(pet.id)?.end, host.burstTraceFor(pet.id)?.end);
    expect(save.burstTraceFor(pet.id), isNull);
    for (final resumed in [frame, save]) {
      expect(resumed.clones.single.ownerId, guest.id);
      expect(resumed.clones.single.petDashing, isTrue);
      expect(resumed.clones.single.position, pet.position);
    }
    final wall = pet.position.x + .72;
    for (final run in [host, frame, save]) {
      run.obstacles.add(LiteObstacle(wall, 9, .35, 4));
      _step(run, 7);
      expect(run.clones.single.petDashing, isFalse);
      expect(run.clones.single.position.x, lessThan(wall - .34));
    }
    expect(frame.clones.single.position, host.clones.single.position);
    expect(save.clones.single.position, host.clones.single.position);
  });

  test('concealed pets and pets outside combat never dash', () {
    for (final cleared in [false, true]) {
      final run = _arena()..stageClear = cleared;
      expect(run.bringStarterPet(LiteCompanion.armadilloCompagno), isTrue);
      final pet = run.clones.single..position = const Point(14, 11);
      final dummy = _dummy(990, const Point(19.5, 11));
      if (!cleared) {
        dummy.guard = LiteGuard(dummy.position)..facing = const Point(1, 0);
      }
      run.enemies.add(dummy);
      expect(run.companionConcealed(pet), !cleared);
      _step(run, 15);
      expect(pet.petDashing, isFalse);
      expect(run.burstTraceFor(pet.id), isNull);
    }
  });

  test(
    'pincer, rolling strike and echo have distinct effects on hostiles only',
    () {
      for (final species in [
        LiteCompanion.piccolaMarea,
        LiteCompanion.orbietto,
        LiteCompanion.lumin,
      ]) {
        final run = _arena()..position = const Point(12, 7);
        expect(run.bringStarterPet(species), isTrue);
        final pet = run.clones.single
          ..position = const Point(12, 11)
          ..cooldown = 0;
        final first = _dummy(
          990,
          Point(species == LiteCompanion.lumin ? 17.4 : 13.45, 11),
        );
        final second = _dummy(
          991,
          Point(12, species == LiteCompanion.lumin ? 17.5 : 12.75),
        );
        final gambio = LiteEnemy(
          992,
          LiteEnemyKind.gambio,
          const Point(13, 11.1),
          40,
        );
        run.enemies.addAll([first, second]);
        run.fauna.add(gambio);
        _step(run, 1);
        if (species == LiteCompanion.lumin) {
          expect(first.shockRemaining, LiteRun.staffShockSlow);
          final frame = LiteRun.fromJson(run.toJson(includeEffects: true));
          final echoed = frame.enemies.singleWhere(
            (enemy) => enemy.id == first.id,
          );
          expect(echoed.shockRemaining, first.shockRemaining);
          expect(echoed.shockSource, pet.position);
          expect(second.hp, second.maxHp);
        } else {
          expect(first.hp, lessThan(first.maxHp));
          expect(second.hp < second.maxHp, species == LiteCompanion.orbietto);
        }
        expect(pet.cooldown, greaterThan(1));
        expect(gambio.hp, gambio.maxHp);
      }
    },
  );

  test('corruption and stepping through a portal cancel the active dash', () {
    for (final corrupt in [true, false]) {
      final run = _arena(playerCount: 2);
      expect(run.bringStarterPet(LiteCompanion.armadilloCompagno), isTrue);
      final pet = run.clones.single..position = const Point(14, 11);
      run.enemies.add(_dummy(990, const Point(19.5, 11)));
      _step(run, 7);
      final trace = run.burstTraceFor(pet.id);
      expect(pet.petDashing, isTrue);
      expect(trace?.finished, isFalse);
      if (corrupt) {
        pet.corrupted = true;
        _step(run, 1);
        expect(trace?.finished, isTrue);
        pet.corrupted = false;
        _step(run, 10);
        expect(run.burstTraceFor(pet.id), same(trace));
      } else {
        run
          ..enemies.clear()
          ..stageClear = true
          ..position = run.portalPosition;
        expect(run.advanceCoop(LiteBiome.foresta), isTrue);
        expect(run.burstTraceFor(pet.id), isNull);
      }
      expect(pet.petDashing, isFalse);
      expect(LiteRun.fromJson(run.toJson()).clones.single.petDashing, isFalse);
    }
  });
}
