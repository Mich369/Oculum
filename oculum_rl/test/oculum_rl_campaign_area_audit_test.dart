import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

import '../tool/misura-superficie.dart';

LiteRun _arena({bool suspended = false}) => LiteRun(
  seed: 251,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.arco,
  explorationRoutes: suspended,
  suspendedRoutes: suspended,
)..obstacles.clear();

void main() {
  test('an opaque wall separates the entrance area from the other half', () {
    final run = _arena();
    final whole = areaFromEntrance(run);
    run.obstacles.add(LiteObstacle(16.5, 0, 1, run.height));
    expect(areaFromEntrance(run), inExclusiveRange(whole * .45, whole / 2));
    expect(canReachFromEntrance(run, Point(30, run.height / 2)), isFalse);
    run.position = Point(30, run.height / 2);
    expect(areaFromEntrance(run), inExclusiveRange(whole * .45, whole / 2));
  });

  test('removable barriers do not erase routes from the forecast', () {
    final run = _arena();
    final whole = areaFromEntrance(run);
    run.obstacles.addAll([
      LiteObstacle(16.5, 0, 1, run.height, breakable: true),
      LiteObstacle(22, 0, 1, run.height, atriumBarrier: true),
    ]);
    expect(areaFromEntrance(run), whole);
    expect(() => areaFromEntrance(run, cell: 1e-300), throwsArgumentError);
  });

  test('the suspended floor does not count its void as walkable', () {
    final run = _arena(suspended: true);
    expect(run.usesSuspendedFloor, isTrue);
    final area = areaFromEntrance(run);
    expect(area, greaterThan(0));
    expect(area, lessThan(run.width * run.height * .65));
    expect(areaFromEntrance(run, cell: .125), closeTo(area, area * .06));
  });

  test(
    'a real pad landing adds walkable area, but a blocked landing does not',
    () {
      final run = LiteRun(
        seed: 251,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        explorationRoutes: true,
      )..enemies.clear();
      final [from, to] = run.dashPads;
      run.position = from;
      final snapshot = run.toJson(includeEffects: true);
      expect(run.previewDashCrossing(from, to), to);
      expect(run.toJson(includeEffects: true), snapshot);
      expect(
        areaFromEntrance(run, dash: true),
        greaterThan(areaFromEntrance(run)),
      );
      expect(run.dash(to), isTrue);
      for (var i = 0; i < 50; i++) {
        run.step(1 / 120);
      }
      expect(run.position, to);

      final blocked = LiteRun.fromJson(snapshot)
        ..obstacles.add(LiteObstacle(to.x - .5, to.y - .5, 1, 1));
      expect(blocked.previewDashCrossing(from, to), isNull);
      expect(areaFromEntrance(blocked, dash: true), areaFromEntrance(blocked));
    },
  );

  test(
    'suspended parkour adds reachable islands without counting empty ground',
    () {
      final run = _arena(suspended: true);
      final walk = areaFromEntrance(run);
      final withDash = areaFromEntrance(run, dash: true);
      expect(withDash, greaterThan(walk));
      expect(withDash, lessThan(run.width * run.height * .75));
    },
  );
}
