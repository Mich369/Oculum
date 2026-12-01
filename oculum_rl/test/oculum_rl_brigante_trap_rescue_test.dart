import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _world({
  LiteHero hero = LiteHero.brigantePet,
  int players = 2,
  int rank = 0,
}) {
  final model = LiteRun(
    seed: 251,
    explorationRoutes: true,
    suspendedRoutes: true,
    hero: hero,
    weapon: LiteWeapon.guanti,
    playerCount: players,
  )..enemies.clear();
  final frame = model.toJson()..['powers'] = {'passo': rank};
  return LiteRun.fromJson(frame);
}

LiteCoopFighter _join(
  LiteRun run, {
  LiteHero hero = LiteHero.evasore,
  String id = 'guest',
}) {
  run.addCoopFighter(id, id, hero, LiteWeapon.guanti);
  final fighter = run.coopFighter(id)!;
  run.setCoopControls(id, const Point(0, 0), fighter.position, attack: false);
  return fighter;
}

void _finish(LiteRun run) {
  for (var i = 0; i < 25; i++) {
    run.step(.02);
  }
}

double _health(LiteRun run) => run.hp + run.shield;
double _guestHealth(LiteCoopFighter guest) => guest.hp + guest.shield;

void main() {
  for (final (distance, rank, loss) in [
    (3.0, 0, 0.0),
    (3.01, 0, 5.0),
    (4.0, 1, 0.0),
    (5.0, 2, 0.0),
    (6.0, 2, 5.0),
    (6.0, 3, 0.0),
  ]) {
    test('rescues at ${distance} m, Passo grade $rank, damage $loss', () {
      final run = _world(rank: rank);
      final trap = run.suspendedTrapSites.first;
      run.position = trap - Point(distance, 0);
      final guest = _join(run)..position = trap;
      final before = _health(run);
      final allyBefore = _guestHealth(guest);
      final briganteFrom = run.position;

      run.step(.02);
      expect(run.briganteTrapRescues, hasLength(1));
      expect(run.position, isNot(briganteFrom));
      expect(guest.position, trap);
      expect(guest.position.distanceTo(run.position), lessThan(distance));
      run.step(.24);
      expect(guest.position, isNot(trap));

      _finish(run);
      expect(run.briganteTrapRescues, isEmpty);
      expect(run.position.distanceTo(trap), greaterThan(1.0));
      expect(guest.position.distanceTo(trap), greaterThan(1.0));
      expect(_guestHealth(guest), allyBefore);
      expect(_health(run), closeTo(before - loss, 1e-7));
    });
  }

  test('out of range and solid walls preserve the normal trap hit', () {
    for (final wall in [false, true]) {
      final run = _world();
      final trap = run.suspendedTrapSites.first;
      run.position = trap - Point(wall ? 3.0 : 6.01, 0);
      if (wall) {
        run.obstacles.add(LiteObstacle(trap.x - 2, 0, .27, 56));
      }
      final guest = _join(run)..position = trap;
      final life = _guestHealth(guest);
      final before = run.position;
      _finish(run);
      expect(run.briganteTrapRescues, isEmpty);
      expect(_guestHealth(guest), lessThan(life));
      expect(run.position, before);
      expect(guest.position, trap);
      expect(run.toJson().containsKey('briganteTrapRooms'), isFalse);
    }
  });

  test('a gap rejects a rescue even when both actors stand on a platform', () {
    final run = _world();
    final trap = run.suspendedTrapSites.first;
    run.position = trap + const Point(5.0, 3.0);
    final guest = _join(run)..position = trap;
    expect(
      run.suspendedPlatforms.any((platform) => platform.contains(run.position)),
      isTrue,
    );
    expect(
      run.suspendedPlatforms.any(
        (platform) => platform.contains(guest.position),
      ),
      isTrue,
    );
    expect(run.position.distanceTo(trap), lessThan(6.0));
    final health = _guestHealth(guest);
    _finish(run);
    expect(run.briganteTrapRescues, isEmpty);
    expect(_guestHealth(guest), lessThan(health));
    expect(guest.position, trap);
  });

  test('stun stops a rescuer while an immobilized ally can be carried', () {
    for (final immobilizedHost in [true, false]) {
      final run = _world(
        hero: immobilizedHost ? LiteHero.brigantePet : LiteHero.evasore,
      );
      final trap = run.suspendedTrapSites.first;
      final guest = _join(
        run,
        hero: immobilizedHost ? LiteHero.evasore : LiteHero.brigantePet,
      );
      run.position = immobilizedHost ? trap - const Point(3.0, 0) : trap;
      guest.position = immobilizedHost ? trap : trap - const Point(3.0, 0);
      final frame = run.toJson()
        ..['night'] = (List<num>.filled(11, 0)..[10] = .9);
      final restored = LiteRun.fromJson(frame);
      expect(restored.night.stun, greaterThan(0));
      final before = (restored.position, _health(restored));
      restored.step(.05);
      expect(restored.briganteTrapRescues.length, immobilizedHost ? 0 : 1);
      _finish(restored);
      expect(restored.position == before.$1, immobilizedHost);
      expect(_health(restored), before.$2);
    }
  });

  test('the ally can be a grounded companion in solo', () {
    final run = _world(players: 1);
    final trap = run.suspendedTrapSites.first;
    run.position = trap - const Point(3.0, 0);
    final ally = LiteClone(
      trap,
      80,
      LiteWeapon.guanti,
      id: 600,
      companion: LiteCompanion.vedetta,
    );
    run.clones.add(ally);
    run.step(.01);
    expect(run.briganteTrapRescues.single.ally, ally.id);
    _finish(run);
    expect(ally.position.distanceTo(trap), greaterThan(.58));
    expect(ally.hp, ally.maxHp);
  });

  test(
    'guest Brigante saves the host, including a mid-transport checkpoint',
    () {
      final run = _world(hero: LiteHero.evasore);
      final trap = run.suspendedTrapSites.first;
      final guest = _join(run, hero: LiteHero.brigantePet)
        ..position = trap - const Point(4.0, 0);
      run.position = trap;
      final before = _health(run);
      final guestBefore = _guestHealth(guest);

      run.step(.12);
      run.step(.14);
      expect(run.briganteTrapRescues.single.brigante, guest.id);
      expect(run.briganteTrapRescues.single.ally, 0);
      expect(run.position, isNot(trap));
      final presentation = LiteRun.fromJson(run.toJson(includeEffects: true));
      final checkpoint = LiteRun.fromJson(run.toJson());
      for (final restored in [presentation, checkpoint]) {
        final restoredGuest = restored.coopFighters.single;
        expect(restored.position, run.position);
        expect(restoredGuest.position, guest.position);
        expect(restored.briganteTrapRescues.single.ally, 0);
        _finish(restored);
        expect(restored.position.distanceTo(trap), greaterThan(1));
        expect(restoredGuest.position.distanceTo(trap), greaterThan(1));
        expect(_health(restored), before);
        expect(_guestHealth(restoredGuest), closeTo(guestBefore - 5, 1e-7));
        _finish(restored);
        expect(_guestHealth(restoredGuest), closeTo(guestBefore - 5, 1e-7));
      }
    },
  );

  test('one charge in the room covers both self-dodge and ally rescue', () {
    final run = _world(players: 3);
    final trap = run.suspendedTrapSites.first;
    run.position = trap - const Point(3.0, 0);
    final first = _join(run, id: 'first')..position = trap;
    final second = _join(run, id: 'second')..position = trap;
    final firstHealth = _guestHealth(first);
    final secondHealth = _guestHealth(second);
    run.step(.01);
    expect(run.briganteTrapRescues.single.ally, first.id);
    expect(_guestHealth(first), firstHealth);
    expect(_guestHealth(second), lessThan(secondHealth));
    _finish(run);

    final restored = LiteRun.fromJson(run.toJson());
    restored.coopFighters.last.position = trap + const Point(.74, 0);
    restored.step(.10);
    final briganteHealth = _health(restored);
    restored.position = trap;
    restored.step(.01);
    expect(restored.briganteTrapRescues, isEmpty);
    expect(_health(restored), lessThan(briganteHealth));
  });

  test('loss of the rescuer during pickup resumes a normal trap hit', () {
    final run = _world();
    final trap = run.suspendedTrapSites.first;
    run.position = trap - const Point(3.0, 0);
    final guest = _join(run)..position = trap;
    final health = _guestHealth(guest);
    run.step(.05);
    expect(run.briganteTrapRescues, hasLength(1));
    run.hp = 0;
    run.step(.02);
    expect(run.briganteTrapRescues, isEmpty);
    expect(_guestHealth(guest), lessThan(health));
  });
}
