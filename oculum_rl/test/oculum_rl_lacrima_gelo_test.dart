import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

import 'oculum_lite_frozen_tear_test.dart' as fixture;

const _tear = LiteRestItem.lacrimaCongelata;
const _chill = LiteCondition.rallentamentoGelido;

LiteRun _restore(LiteRun run, {bool combatFixture = false}) {
  final frame = jsonDecode(
    jsonEncode(run.toJson(includeEffects: true)),
  ) as Map<String, dynamic>;
  if (combatFixture) {
    // Exercise freely moving combat after the dedicated merchant purchase.
    frame
      ..['explorationRoutes'] = false
      ..['suspendedRoutes'] = false
      ..['regionalRoutes'] = false;
  }
  return LiteRun.fromJson(frame);
}

void _fire(
  LiteRun run,
  Point<double> at, {
  bool chill = false,
  bool fromEnemy = false,
  int? source,
}) {
  run.projectiles.add(
    LiteProjectile(
      position: at - const Point(.16, 0),
      direction: const Point(1, 0),
      speed: 12,
      remaining: 1,
      damage: 2,
      magic: chill,
      fromEnemy: fromEnemy,
      ownerCanHeal: !fromEnemy && source == null,
      sourceCloneId: source,
      kind: chill ? LiteProjectileKind.frostBolt : LiteProjectileKind.normal,
      carriesChill: chill,
    ),
  );
  fixture.advance(run, .02);
}

void main() {
  test('Lacrima and Gelo multiply actual boss cooldown and restore their independent caps', () {
    final run = fixture.candidate()
      ..obser = 200
      ..position = const Point(11, 12);
    run.position = run.restStationPoint(fixture.stall);
    expect(run.buyRestItem(_tear), isTrue);
    final combat = _restore(run, combatFixture: true);
    fixture.practice(combat);
    final boss = LiteEnemy(85, LiteEnemyKind.reGoblin, fixture.target, 9000)
      ..cooldown = 20;
    combat.enemies
      ..clear()
      ..add(boss);
    for (var hit = 0; hit < 27; hit++) {
      _fire(combat, boss.position, chill: hit >= 24);
    }
    expect(boss.frozenTearStacks(combat.time), 20);
    expect(boss.frozenTearPace(combat.time), .90);
    expect(boss.conditions.grade(_chill), 2);
    expect(boss.conditions.frozen, isFalse);
    final restored = _restore(combat);
    final savedBoss = restored.enemies.single;
    expect(savedBoss.frozenTearStacks(restored.time), 20);
    expect(
      savedBoss.conditions.remaining(_chill),
      boss.conditions.remaining(_chill),
    );
    const duration = .20;
    final cooldown = savedBoss.cooldown;
    fixture.advance(restored, duration);
    expect(cooldown - savedBoss.cooldown, closeTo(duration * .90 * .76, 1e-8));
    fixture.advance(restored, 2.45);
    expect(savedBoss.frozenTearStacks(restored.time), lessThan(20));
    expect(savedBoss.conditions.grade(_chill), 2);
    fixture.advance(restored, .50);
    expect(savedBoss.frozenTearStacks(restored.time), 0);
    expect(savedBoss.conditions.grade(_chill), 0);
  });

  test(
    'guest purchase survives rejoin once and only an owned hit slows its enemy',
    () {
      final run = fixture.candidate(2)..obser = 250;
      final guest = run.coopFighters.single..obser = 150;
      guest.position = const Point(4, 4);
      expect(run.buyRestItem(_tear, fighter: guest), isFalse);
      expect(guest.obser, 150);
      guest.position = run.restStationPoint(fixture.stall);
      expect(run.buyRestItem(_tear, fighter: guest), isTrue);
      final paid = 150 - run.restPrice(_tear, fighter: guest);
      expect(guest.obser, paid);

      final restored = _restore(run);
      final returned = restored.coopFighters.single;
      returned.position = restored.restStationPoint(fixture.stall);
      expect(restored.buyRestItem(_tear, fighter: returned), isFalse);
      expect(returned.obser, paid);
      expect(restored.obser, 250);
      final combat = _restore(restored, combatFixture: true);
      final enemy = fixture.practice(combat);
      final fighter = combat.coopFighters.single;
      fighter
        ..position = const Point(14, 12)
        ..shield = 0;
      expect(
        combat.setCoopControls(
          'guest',
          const Point(0, 0),
          const Point(15, 12),
          attack: false,
        ),
        isTrue,
      );
      final before = fighter.hp;
      _fire(combat, fighter.position, chill: true, fromEnemy: true);
      expect(fighter.hp, lessThan(before));
      expect(fighter.conditions.grade(_chill), 1);
      expect(enemy.frozenTearStacks(combat.time), 0);
      _fire(combat, enemy.position);
      expect(enemy.frozenTearStacks(combat.time), 0);
      _fire(combat, enemy.position, source: fighter.id);
      expect(enemy.frozenTearStacks(combat.time), 1);
      expect(enemy.conditions.grade(_chill), 0);
    },
  );

  test(
    'full grid rejects the purchase before charging or changing positions',
    () {
      final run = fixture.candidate()..obser = 200;
      run.position = run.restStationPoint(fixture.stall);
      run.ownedWeapons.add(LiteWeapon.guanti);
      for (final scroll in LiteScroll.values) {
        run.scrolls[scroll.index] = 1;
      }
      final full = run.inventoryGrid();
      expect(full.occupied, hasLength(full.side * full.side));
      expect(run.canBuyRestItem(_tear), isTrue);
      expect(run.buyRestItem(_tear), isFalse);
      expect(run.obser, 200);
      expect(run.inventoryGrid().occupied, full.occupied);
      run.ownedWeapons.remove(LiteWeapon.guanti);
      run.scrolls.fillRange(0, LiteScroll.values.length, 0);
      expect(run.buyRestItem(_tear), isTrue);
      expect(run.obser, 128);
    },
  );

  test('Lacrima also slows the actual pursuit of hostile fauna', () {
    final merchant = fixture.candidate()..obser = 200;
    merchant.position = merchant.restStationPoint(fixture.stall);
    expect(merchant.buyRestItem(_tear), isTrue);
    final combat = _restore(merchant, combatFixture: true)..stage = 6;
    final run = LiteRun.fromJson({
      ...combat.toJson(includeEffects: true),
      'provokedRooms': [0, 1, 2, 3, 4, 5],
    });
    expect(run.faunaAggressive, isTrue);
    fixture.practice(run);
    final animal = LiteEnemy(86, LiteEnemyKind.pollo, fixture.target, 90);
    run
      ..enemies.clear()
      ..fauna.add(animal);
    _fire(run, animal.position);
    expect(animal.frozenTearStacks(run.time), 1);

    final slowed = _restore(run);
    final plainFrame = jsonDecode(
      jsonEncode(run.toJson(includeEffects: true)),
    ) as Map<String, dynamic>;
    ((plainFrame['fauna'] as List).single as Map).remove('frozenTear');
    final plain = LiteRun.fromJson(plainFrame);
    final start = animal.position;
    fixture.advance(slowed, .20);
    fixture.advance(plain, .20);
    final plainTravel = plain.fauna.single.position.distanceTo(start);
    expect(plainTravel, greaterThan(.5));
    expect(
      slowed.fauna.single.position.distanceTo(start),
      closeTo(plainTravel * .995, 1e-8),
    );
  });
}
