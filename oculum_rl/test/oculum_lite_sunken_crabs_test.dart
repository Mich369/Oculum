import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _chill = LiteCondition.rallentamentoGelido;

LiteRun _arena({bool guest = false}) {
  final run =
      LiteRun(
          seed: 251,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          playerCount: guest ? 2 : 1,
        )
        ..position = const Point(8, 11)
        ..shield = 0
        ..enemies.clear()
        ..obstacles.clear()
        ..fauna.clear();
  if (guest) {
    expect(
      run.addCoopFighter('ospite', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    run.coopFighters.single
      ..position = run.position
      ..shield = 0;
    run.position = const Point(8, 15);
  }
  return run;
}

LiteEnemy _addCrab(LiteRun run, LiteEnemyKind kind) {
  final enemy = LiteEnemy(101, kind, const Point(6.5, 11), 100)..cooldown = 0;
  run.enemies.add(enemy);
  return enemy;
}

void _finishMove(LiteRun run) {
  final crab = run.enemies.single;
  expect(crab.attacking, isTrue);
  for (var i = 0; i < 180 && crab.attacking; i++) {
    run.step(1 / 120);
  }
  expect(crab.attacking, isFalse);
}

LiteRun _restore(LiteRun run) =>
    LiteRun.fromJson(run.toJson(includeEffects: true));

LiteRun _iceWindup({required bool critical, bool guest = false}) {
  final run = _arena(guest: guest);
  _addCrab(run, LiteEnemyKind.gelycryn);
  final checkpoint = run.toJson(includeEffects: true);
  // These states put the next authoritative roll on opposite sides of 25%.
  checkpoint['rng'] = critical ? 1 : 25000;
  final restored = LiteRun.fromJson(checkpoint)..step(1 / 120);
  expect(
    restored.enemies.single.sunkenCrabMove,
    critical ? LiteSunkenCrabMove.glacygrip : LiteSunkenCrabMove.gelypinch,
  );
  return restored;
}

void main() {
  test('the two crabs remain in their Regno Sommerso encounters', () {
    for (final kind in [LiteEnemyKind.sacrycrab, LiteEnemyKind.gelycryn]) {
      final rooms = LiteThirdAct.rooms.where(
        (room) => room.enemies.contains(kind),
      );
      expect(rooms, isNotEmpty);
      expect(
        rooms.every((room) => room.region == LiteThirdRegion.sommerso),
        isTrue,
      );
      expect(kind.boss, isFalse);
    }
  });

  test('Saxypinch applies actual Roccia damage and replicates the impact', () {
    final run = _arena();
    _addCrab(run, LiteEnemyKind.sacrycrab);
    run.step(1 / 120);
    expect(run.enemies.single.sunkenCrabMove, LiteSunkenCrabMove.saxypinch);
    final resumed = _restore(run);
    _finishMove(resumed);
    final impact = _restore(resumed).combatImpacts
        .singleWhere((impact) => impact.target == LiteImpactTarget.player);
    expect(impact.element, LiteDamageElement.roccia);
    expect(impact.life, greaterThan(0));
    expect(run.hp - resumed.hp, closeTo(impact.life, 1e-8));
    expect(resumed.conditions.grade(_chill), 0);
  });

  test(
    'Lapyguard stores its Scudo and absorbs a guest hit separately from F',
    () {
      var run = _arena(guest: true);
      var crab = _addCrab(run, LiteEnemyKind.sacrycrab)
        ..hp = 60
        ..combatCycle = 1;
      for (var i = 0; i < 120 && !crab.attacking; i++) {
        run.step(1 / 120);
      }
      expect(crab.sunkenCrabMove, LiteSunkenCrabMove.lapyguard);
      run = _restore(run);
      crab = run.enemies.single;
      _finishMove(run);
      expect(crab.blocking, isFalse);
      expect(crab.lapyguardShield, 18);
      expect(run.coopFighters.single.hp, run.coopFighters.single.maxHp);
      expect(run.combatImpacts, isEmpty);

      run = _restore(run);
      crab = run.enemies.single..stunned = 1;
      final guest = run.coopFighters.single;
      void guestShot(double damage) {
        final toward = crab.position - guest.position;
        run.projectiles.add(
          LiteProjectile(
            position: guest.position,
            direction: toward * (1 / toward.magnitude),
            speed: 15,
            remaining: 5,
            damage: damage,
            fromEnemy: false,
            sourceCloneId: guest.id,
          ),
        );
        run.step(.25);
      }

      guestShot(9);
      expect(crab.hp, 60);
      expect(crab.lapyguardShield, 9);
      expect(crab.blocking, isFalse);
      expect(run.combatImpacts.last.shield, 9);
      guestShot(15);
      expect(crab.lapyguardShield, 0);
      expect(crab.hp, 54);
      expect(_restore(run).enemies.single.hp, 54);
    },
  );

  test(
    'Gelypinch damages with Ghiaccio and Glacygrip is the only critical',
    () {
      final plain = _iceWindup(critical: false);
      final critical = _restore(_iceWindup(critical: true));
      expect(
        critical.enemies.single.sunkenCrabMove,
        LiteSunkenCrabMove.glacygrip,
      );
      expect(critical.enemies.single.thirdGroundConditions, contains(_chill));
      _finishMove(plain);
      _finishMove(critical);
      expect(plain.conditions.grade(_chill), 0);
      expect(critical.conditions.grade(_chill), 1);
      for (final run in [plain, critical]) {
        final impact = run.combatImpacts.singleWhere(
          (impact) => impact.target == LiteImpactTarget.player,
        );
        expect(impact.life, greaterThan(0));
        expect(impact.element, LiteDamageElement.ghiaccio);
      }
      expect(
        critical.maxHp - critical.hp,
        closeTo((plain.maxHp - plain.hp) * 1.5, 1e-8),
      );
    },
  );

  test('a guest receives Gelo only when a critical hit gets through Scudo', () {
    final guarded = _iceWindup(critical: true, guest: true);
    final guardedGuest = guarded.coopFighters.single..shield = 100;
    _finishMove(guarded);
    expect(guardedGuest.shield, lessThan(100));
    expect(guardedGuest.hp, guardedGuest.maxHp);
    expect(guardedGuest.conditions.grade(_chill), 0);
    expect(guarded.hp, guarded.maxHp);

    final exposed = _iceWindup(critical: true, guest: true);
    final guest = exposed.coopFighters.single;
    _finishMove(exposed);
    expect(guest.hp, lessThan(guest.maxHp));
    expect(guest.conditions.grade(_chill), 1);
    expect(exposed.hp, exposed.maxHp);
    final frame = _restore(exposed);
    expect(frame.coopFighters.single.conditions.remaining(_chill), 3);
    final impact = frame.combatImpacts.singleWhere(
      (impact) => impact.target == LiteImpactTarget.ally,
    );
    expect(impact.subjectId, guest.id);
    expect(impact.element, LiteDamageElement.ghiaccio);
  });

  test('legacy checkpoints resolve a pending leap as Gelypinch', () {
    final run = _iceWindup(critical: true);
    final save = run.toJson();
    (save['enemies'] as List).single.remove('sunkenCrabMove');
    final restored = LiteRun.fromJson(save);
    expect(
      restored.enemies.single.sunkenCrabMove,
      LiteSunkenCrabMove.gelypinch,
    );
    _finishMove(restored);
    expect(restored.hp, lessThan(restored.maxHp));
    expect(restored.conditions.grade(_chill), 0);
  });
}
