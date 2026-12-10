import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _frozen = [
  ['congelamento', 1, .46],
];

LiteRun _run(int seed, {int players = 1}) => LiteRun(
  seed: seed,
  hero: LiteHero.brigantePet,
  weapon: LiteWeapon.spadoneBrigante,
  difficulty: LiteDifficulty.difficile,
  explorationRoutes: true,
  suspendedRoutes: true,
  compassChambers: true,
  playerCount: players,
)..enemies.clear();

void main() {
  test('seed 67: the passive retreats on a clear line around the corner', () {
    final run = _run(67);
    final trap = run.suspendedTrapSites.first;
    run
      ..position = trap
      ..aim = const Point(1, -1);
    final life = run.hp;
    run.step(.25);
    run.step(.07);

    final trace = run.burstTraceFor(0)!;
    final displacement = run.position - trap;
    final lateral =
        displacement.x * trace.direction.y - displacement.y * trace.direction.x;
    expect(trace.finished, isTrue);
    expect(lateral, closeTo(0, .02));
    expect(displacement.magnitude, greaterThan(1.14));
    expect(displacement.x - displacement.y, lessThan(0));
    expect(run.hp, life);
  });

  test('a solid wall covering the retreat preserves the passive charge', () {
    final run = _run(251);
    final trap = run.suspendedTrapSites.first;
    run.obstacles.add(LiteObstacle(trap.x - .8, trap.y - 4, .3, 8));
    run
      ..position = trap
      ..aim = const Point(1, 0);
    final life = run.hp;
    run.step(.02);

    expect(run.position, trap);
    expect(run.hp, lessThan(life));
    expect(run.burstTraceFor(0), isNull);
    expect(run.toJson().containsKey('briganteTrapRooms'), isFalse);
  });

  test('a frozen Brigante cannot spend the charge on an immobile dodge', () {
    final source = _run(67);
    final trap = source.suspendedTrapSites.first;
    source.position = trap;
    final run = LiteRun.fromJson(source.toJson()..['conditions'] = _frozen);
    final life = run.hp;
    expect(run.conditions.frozen, isTrue);
    run.step(.02);

    expect(run.position, trap);
    expect(run.hp, lessThan(life));
    expect(run.burstTraceFor(0), isNull);
    expect(run.toJson().containsKey('briganteTrapRooms'), isFalse);
  });

  test('freezing the rescuer during approach resumes the normal trap hit', () {
    final source = _run(251, players: 2);
    final trap = source.suspendedTrapSites.first;
    source.position = trap - const Point(3, 0);
    expect(
      source.addCoopFighter(
        'guest',
        'Guest',
        LiteHero.evasore,
        LiteWeapon.arco,
      ),
      isTrue,
    );
    source.coopFighters.single.position = trap;
    expect(
      source.setCoopControls('guest', const Point(0, 0), trap, attack: false),
      isTrue,
    );
    source.step(.10);
    expect(source.briganteTrapRescues, hasLength(1));

    final run = LiteRun.fromJson(source.toJson()..['conditions'] = _frozen);
    final guest = run.coopFighters.single;
    final life = guest.hp;
    final position = run.position;
    run.step(.025);
    expect(run.briganteTrapRescues, isEmpty);
    expect(run.position, position);
    expect(guest.position, trap);
    expect(guest.hp, lessThan(life));
    final afterHit = guest.hp;
    run.step(.10);
    expect(guest.hp, afterHit);
  });
}
