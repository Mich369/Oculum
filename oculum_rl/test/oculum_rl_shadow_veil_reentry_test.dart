import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _guestAt = Point<double>(43, 27);
const _enemyId = 801;

LiteRun _activeVeil({required bool coOp}) {
  final run =
      LiteRun(
          seed: 241,
          hero: LiteHero.duplicatore,
          weapon: LiteWeapon.spadaScudo,
          playerCount: coOp ? 2 : 1,
          explorationRoutes: true,
          suspendedRoutes: true,
          compassChambers: true,
        )
        ..enemies.clear()
        ..obstacles.clear()
        ..fauna.clear()
        ..clones.clear();
  if (coOp) {
    expect(run.inExplorationAtrium(run.position), isTrue);
    expect(
      run.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.assassino,
        LiteWeapon.doppieLame,
      ),
      isTrue,
    );
    run.coopFighter('guest')!
      ..position = _guestAt
      ..shield = 100000;
  } else {
    run
      ..position = _guestAt
      ..shield = 100000;
  }
  final enemy =
      LiteEnemy(_enemyId, LiteEnemyKind.ombra, const Point(46, 27), 200)
        ..cooldown = 100
        ..mirror =
            (LiteMirrorBuild(
                hero: LiteHero.assassino,
                weapon: LiteWeapon.doppieLame,
                slots: const [],
                quantities: const [],
                learned: const {},
                oculum: 0,
                damage: 5,
                shield: 0,
                sourceLevel: 7,
              )
              ..artCooldown = 100
              ..talentCooldown = 100
              ..signatureCooldown = 0);
  run.enemies.add(enemy);
  for (var i = 0; i < 60 && enemy.mirror!.shadowVeilRemaining == 0; i++) {
    if (coOp) {
      run.setCoopControls(
        'guest',
        const Point(0, 0),
        enemy.position,
        attack: false,
      );
    }
    run.step(1 / 120);
  }
  expect(enemy.mirror!.shadowVeilRemaining, LiteRun.shadowVeilDuration);
  return run;
}

void _advance(LiteRun run, int frames) {
  for (var i = 0; i < frames; i++) {
    run.step(1 / 120);
  }
}

LiteEnemy _shadow(LiteRun run) =>
    run.enemies.singleWhere((enemy) => enemy.id == _enemyId);

void main() {
  test('a guest projectile stopped by the shadow veil carries the cause', () {
    final run = _activeVeil(coOp: true);
    final shadow = _shadow(run);
    final guest = run.coopFighter('guest')!;
    final life = shadow.hp;
    run.projectiles.add(
      LiteProjectile(
        position: shadow.position - const Point<double>(.5, 0),
        direction: const Point(1, 0),
        speed: 60,
        remaining: 3,
        damage: 30,
        ownerCanHeal: false,
        sourceCloneId: guest.id,
      ),
    );
    run.step(1 / 120);
    expect(shadow.hp, life);
    final replica = LiteRun.fromJson(
      run.toJson(includeEffects: true),
      fromCoopFrame: true,
    );
    final denial = replica.combatImpacts.singleWhere(
      (hit) => hit.subjectId == shadow.id && hit.intangible,
    );
    expect(denial.intangibility, LiteEnemyIntangibility.shadowVeil);
  });

  test('the Ombra veil expires before a disconnected guest reenters', () {
    final run = _activeVeil(coOp: true);
    _advance(run, 800);
    expect(run.coopFighter('guest')!.connected, isFalse);
    final resumed = LiteRun.fromJson(run.toJson(includeEffects: true));
    final shadow = _shadow(resumed);
    expect(shadow.hp > 0, isTrue);
    expect(shadow.mirror!.shadowVeilRemaining, 0);
    final guest = resumed.coopFighter('guest')!;
    guest.position = shadow.position + const Point<double>(-1, 0);
    final oldLife = shadow.hp;
    expect(
      resumed.setCoopControls(
        'guest',
        const Point(0, 0),
        shadow.position,
        attack: true,
      ),
      isTrue,
    );
    _advance(resumed, 50);
    expect(guest.connected, isTrue);
    expect(shadow.hp < oldLife, isTrue);
  });

  test(
    'the solo veil lasts three simulation seconds and honors Pocket Watch',
    () {
      final run = _activeVeil(coOp: false);
      _advance(run, 180);
      final remaining = _shadow(run).mirror!.shadowVeilRemaining;
      expect((remaining - 1.5).abs() < 1e-8, isTrue);

      final snapshot = run.toJson(includeEffects: true)
        ..['pocketWatch'] = {'remaining': .5, 'frozenAt': run.time};
      final suspended = LiteRun.fromJson(snapshot);
      expect(suspended.pocketWatchActive, isTrue);
      _advance(suspended, 30);
      expect(_shadow(suspended).mirror!.shadowVeilRemaining, remaining);
      _advance(suspended, 220);
      expect(suspended.pocketWatchActive, isFalse);
      expect(_shadow(suspended).mirror!.shadowVeilRemaining, 0);
    },
  );
}
