import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void main() {
  for (final (kind, guestControls) in [
    (LiteEnemyKind.baghest, false),
    (LiteEnemyKind.baghest, true),
    (LiteEnemyKind.megaPolloBionico, false),
    (LiteEnemyKind.scienziatoPazzo, false),
  ]) {
    test('possessed ${kind.name} keeps all eight movement and attack facings'
        '${guestControls ? ' for the guest' : ''}', () {
      final run = _scene(kind, guestControls: guestControls);
      final guest = guestControls ? run.coopFighter('guest') : null;
      final body = run.visibleFightBodies.singleWhere(run.isGhostPossessedBody);

      void move(Point<double> axis) {
        if (guest != null) {
          expect(
            run.setCoopControls(
              guest.account,
              axis,
              body.position,
              attack: false,
            ),
            isTrue,
          );
        }
        run.step(.04, move: guest == null ? axis : const Point(0, 0));
      }

      for (final facing in LiteBossFacing.values.reversed) {
        final origin = body.position;
        move(facing.direction);
        expect(body.position, isNot(origin));
        expect(body.bossFacing, facing);
      }
      move(const Point(0, 0));
      expect(body.bossFacing, LiteBossFacing.east);

      final cast = LiteBossFacing.southWest;
      final travel = LiteBossFacing.northEast;
      expect(run.ghostPunch(body.position + cast.direction * 3, guest), isTrue);
      expect(body.bossFacing, cast);
      final origin = body.position;
      move(travel.direction);
      expect(body.position, isNot(origin));
      expect(body.bossFacing, cast);

      final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
      expect(
        restored.visibleFightBodies
            .singleWhere(restored.isGhostPossessedBody)
            .bossFacing,
        cast,
      );

      _step(run, .35);
      move(travel.direction);
      expect(body.bossFacing, travel);
    });
  }

  for (final guestControls in [false, true]) {
    test(
      'possessed Archon resolves its three attacks for ${guestControls ? 'a guest' : 'the host'}',
      () {
        var run = _scene(LiteEnemyKind.arconte, guestControls: guestControls);
        LiteCoopFighter? controller() =>
            guestControls ? run.coopFighter('guest') : null;
        final victim = _target(run, 701, const Point(20, 15));
        final partyLife = guestControls ? run.hp : run.coopFighter('guest')!.hp;
        expect(run.ghostBodyAttackName(controller()), 'Frattura');
        expect(run.ghostTalentName(controller()), 'Spaccatura');
        expect(run.ghostBodyOpenName(controller()), 'Corona spezzata');

        expect(run.ghostPunch(victim.position, controller()), isTrue);
        expect(run.ghostPunch(victim.position, controller()), isFalse);
        expect(victim.hp, 400);
        _step(run, .4);
        run = LiteRun.fromJson(run.toJson(includeEffects: true));
        final restoredVictim = run.enemies.singleWhere(
          (enemy) => enemy.id == victim.id,
        );
        _step(run, 1.3);
        expect(restoredVictim.hp, lessThan(400));
        expect(
          guestControls ? run.hp : run.coopFighter('guest')!.hp,
          partyLife,
        );

        final original = restoredVictim.hp;
        expect(run.ghostTalent(restoredVictim.position, controller()), isTrue);
        _step(run, 1.45);
        expect(restoredVictim.hp, lessThan(original));

        final resource = controller()?.oculum ?? run.oculum;
        final partyResource = guestControls
            ? run.oculum
            : run.coopFighter('guest')!.oculum;
        if (guestControls) {
          expect(
            run.setCoopControls(
              'guest',
              const Point(0, 0),
              restoredVictim.position,
              attack: false,
              open: true,
            ),
            isTrue,
          );
        } else {
          expect(run.useOpen(restoredVictim.position), isTrue);
        }
        expect(
          controller()?.oculum ?? run.oculum,
          resource - LiteRun.granSummonCost,
        );
        expect(
          guestControls ? run.oculum : run.coopFighter('guest')!.oculum,
          partyResource,
        );
        expect(run.canUseGhostBodyOpen(controller()), isFalse);
        _step(run, 1.25);
        final crown = run.projectiles
            .where((shot) => shot.kind == LiteProjectileKind.veyrthSphere)
            .toList();
        expect(crown, hasLength(11));
        expect(crown.every((shot) => !shot.fromEnemy), isTrue);
        expect(
          guestControls ? run.hp : run.coopFighter('guest')!.hp,
          partyLife,
        );
      },
    );
  }

  test('releasing a body during its cast cancels the queued move', () {
    final run = _scene(LiteEnemyKind.arconte);
    final victim = _target(run, 701, const Point(20, 15));
    expect(run.ghostPunch(victim.position), isTrue);
    expect(run.tapGhostPossession(), isTrue);
    _step(run, 1.8);
    expect(victim.hp, 400);
    expect(run.hasControlledGhostBody(), isFalse);
  });

  test('a restored secret boss alias keeps its own attacks and shield', () {
    final template = _scene(LiteEnemyKind.arconte);
    final saved = template.toJson(includeEffects: true);
    final possession = (saved['ghostPossessions'] as Iterable).single as List;
    final run = LiteRun.fromJson({
      ...saved,
      'ghostPossessions': [
        [
          ...possession.take(11),
          'Dendral, custode dell’innesto',
          'secret_innesto',
        ],
      ],
    });
    final victim = _target(run, 701, const Point(20, 15));
    expect(run.ghostBodyAttackName(), 'Traccia dei sarmenti');
    expect(run.ghostTalentName(), 'Innesto a uncino');
    expect(run.ghostBodyOpenName(), 'Bolla di resina');
    expect(run.ghostPunch(victim.position), isTrue);
    expect(victim.hp, lessThan(400));
    _step(run, .8);
    expect(run.useOpen(victim.position), isTrue);
    final body = run.visibleFightBodies.singleWhere(run.isGhostPossessedBody);
    expect(body.erratoWard, closeTo(28, 1e-8));
  });

  test('Aerovyr fan fires allied storm bolts and cross checks its marks', () {
    final run = _scene(LiteEnemyKind.aerovyr);
    final victim = _target(run, 701, const Point(22, 15));
    expect(run.ghostPunch(victim.position), isTrue);
    _step(run, .70);
    expect(run.projectiles, hasLength(7));
    expect(run.projectiles.every((shot) => !shot.fromEnemy), isTrue);
    _step(run, .55);
    final before = victim.hp;
    expect(run.ghostTalent(victim.position), isTrue);
    _step(run, 1.1);
    expect(victim.hp, lessThan(before));
  });

  test(
    'Re Goblin Open calls allied retinue and spends the regular Open cost',
    () {
      final run = _scene(LiteEnemyKind.reGoblin);
      final initial = run.oculum;
      expect(run.useOpen(const Point(22, 15)), isTrue);
      expect(run.oculum, initial - LiteRun.granSummonCost);
      expect(run.enemies, isEmpty);
      expect(
        run.clones.map((ally) => ally.companion),
        containsAll([LiteCompanion.goblinColtello, LiteCompanion.goblinFango]),
      );
      expect(
        run.clones.every((ally) => !ally.corrupted && ally.ownerId == 0),
        isTrue,
      );
      _step(run, 2);
      expect(run.openRoomsRemaining(), greaterThan(0));
      expect(run.canUseGhostBodyOpen(), isFalse);
    },
  );
}

LiteRun _scene(LiteEnemyKind kind, {bool guestControls = false}) {
  const ghostStart = Point<double>(15, 15);
  const allyStart = Point<double>(20, 15);
  final initial = LiteRun(
    seed: 52337,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.guanti,
    playerCount: 2,
  );
  expect(
    initial.addCoopFighter(
      'guest',
      'Ospite',
      LiteHero.ashley,
      LiteWeapon.guanti,
    ),
    isTrue,
  );
  final initialGuest = initial.coopFighter('guest')!;
  if (guestControls) initialGuest.hp = 0;
  final run =
      LiteRun.fromJson({
          ...initial.toJson(),
          if (!guestControls) 'hp': 0,
          'ghosts': [
            [guestControls ? initialGuest.id : 0, 11, 0, 0, 0, 0, 0, false, 7],
          ],
          'ghostVictories': ['${kind.name}:boss'],
        })
        ..position = guestControls ? allyStart : ghostStart
        ..oculum = 12
        ..enemies.clear()
        ..obstacles.clear()
        ..projectiles.clear()
        ..fauna.clear();
  final guest = run.coopFighter('guest')!
    ..position = guestControls ? ghostStart : allyStart
    ..oculum = 12;
  final body = LiteEnemy(700, kind, ghostStart + const Point<double>(1, 0), 200)
    ..hp = 49
    ..cooldown = 100;
  run.enemies.add(body);
  final controller = guestControls ? guest : null;
  expect(run.tapGhostPossession(controller), isTrue);
  for (var tap = 0; tap < 5; tap++) {
    _step(run, .36);
    expect(run.tapGhostPossession(controller), isTrue);
  }
  expect(run.hasControlledGhostBody(controller), isTrue);
  return run;
}

LiteEnemy _target(LiteRun run, int id, Point<double> at) {
  final target = LiteEnemy(id, LiteEnemyKind.slime, at, 400)
    ..cooldown = 100
    ..stunned = 30;
  run.enemies.add(target);
  return target;
}

void _step(LiteRun run, double seconds) {
  for (var elapsed = 0.0; elapsed < seconds - 1e-8; elapsed += .03) {
    final guest = run.coopFighter('guest')!;
    run.setCoopControls(
      guest.account,
      const Point(0, 0),
      guest.position,
      attack: false,
    );
    run.step(min(.03, seconds - elapsed));
  }
}
