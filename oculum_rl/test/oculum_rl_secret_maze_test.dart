import 'dart:collection';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const guestAccount = 'maze-guest';

LiteRun _enter(
  int seed,
  int targetDepth, {
  bool coop = false,
  LiteHero hero = LiteHero.evasore,
}) {
  final run = LiteRun(
    seed: seed,
    hero: hero,
    weapon: LiteWeapon.arco,
    difficulty: LiteDifficulty.difficile,
    explorationRoutes: true,
    suspendedRoutes: true,
    playerCount: coop ? 2 : 1,
  );
  if (coop) {
    expect(
      run.addCoopFighter(
        guestAccount,
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.arco,
      ),
      isTrue,
    );
  }
  run
    ..stage = LiteRun.finalStage
    ..thirdRoom = LiteThirdAct.rooms.length
    ..stageClear = true
    ..victorious = true
    ..achievements.add('atto-iii-completato');
  expect(run.enterSecretAct(), isTrue);
  while (run.secretDepth < targetDepth) {
    run
      ..stageClear = true
      ..position = run.portalPosition;
    expect(run.advanceSecretAct(), isTrue);
  }
  // Isolate normal movement and collection from the main combat encounters.
  run.enemies.clear();
  run.stageClear = true;
  return run;
}

LiteRun _restore(LiteRun run, {bool network = false}) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: network)))
      as Map<String, dynamic>,
);

void _walk(LiteRun run, Point<double> destination, {bool guest = false}) {
  Point<double> position() =>
      guest ? run.coopFighter(guestAccount)!.position : run.position;
  for (var tick = 0; tick < 800; tick++) {
    final delta = destination - position();
    if (delta.magnitude <= .075) return;
    if (guest) {
      expect(
        run.setCoopControls(
          guestAccount,
          delta,
          destination,
          attack: false,
          slow: true,
        ),
        isTrue,
      );
      run.step(.037);
    } else {
      run.step(.037, move: delta, walk: true);
    }
  }
  fail('Piano ${run.secretDepth}: ${position()} non arriva a $destination');
}

/// Find the path independently by walking a half-metre occupancy grid.
/// The test never uses the generator's internal tree or its chosen solution.
List<Point<double>> _route(LiteRun run) {
  final maze = run.secretMaze!;
  final slab = run.secretMazeSocket!;
  const clearance = .58;
  final origin = maze.entry;
  final start = (0, 0);
  final goal = (
    ((maze.rewardSite.x - origin.x) * 2).round(),
    ((maze.rewardSite.y - origin.y) * 2).round(),
  );
  Point<double> world((int, int) cell) =>
      origin + Point(cell.$1 * .5, cell.$2 * .5);
  final pending = Queue.of([start]);
  final parents = <(int, int), (int, int)?>{start: null};
  while (pending.isNotEmpty && !parents.containsKey(goal)) {
    final cell = pending.removeFirst();
    for (final (dx, dy) in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
      final next = (cell.$1 + dx, cell.$2 + dy);
      if (parents.containsKey(next)) continue;
      final at = world(next);
      if (at.x < slab.left ||
          at.x >= slab.right ||
          at.y <= slab.top ||
          at.y >= slab.bottom ||
          maze.walls.any((wall) => wall.visibleAt(at, clearance))) {
        continue;
      }
      pending.add(next);
      parents[next] = cell;
    }
  }
  expect(parents, contains(goal), reason: 'Obser al piano ${run.secretDepth}');
  final points = <Point<double>>[];
  for ((int, int)? at = goal; at != null; at = parents[at]) {
    points.add(world(at));
  }
  final forward = points.reversed.toList();
  return [
    forward.first,
    for (var i = 1; i < forward.length - 1; i++)
      if (forward[i] - forward[i - 1] != forward[i + 1] - forward[i])
        forward[i],
    forward.last,
    maze.rewardSite,
  ];
}

void main() {
  for (final (depth, seed) in const [(1, 67), (17, 72241), (33, 131)]) {
    test('piano $depth seed $seed: andata, Obser una volta e ritorno', () {
      var run = _enter(seed, depth);
      final maze = run.secretMaze!;
      final route = _route(run);
      final arrival = run.position;
      final before = run.obser;
      final checkpoint = route.length ~/ 2;
      final walls = maze.walls.map((wall) => wall.center).toList();
      expect(run.obstacles.any(maze.walls.contains), isFalse);
      expect(run.loot.single.position, maze.rewardSite);
      _walk(run, const Point(17, 63));
      for (final at in route.take(checkpoint)) {
        _walk(run, at);
      }
      final savedAt = run.position;
      run = _restore(run);
      expect(run.position, savedAt);
      expect(run.secretMaze!.walls.map((wall) => wall.center), walls);
      expect(run.secretMaze!.rewardSite, maze.rewardSite);
      for (final at in route.skip(checkpoint)) {
        _walk(run, at);
      }
      expect(run.obser, before + maze.reward);
      expect(run.loot, isEmpty);
      run = _restore(run);
      for (final at in route.reversed) {
        _walk(run, at);
      }
      _walk(run, const Point(17, 63));
      _walk(run, arrival);
      expect(run.obser, before + maze.reward);
      expect(run.loot, isEmpty);
    });
  }

  test('ospite autoritativo attraversa il labirinto e raccoglie una volta', () {
    var run = _enter(251, 17, coop: true);
    final maze = run.secretMaze!;
    final route = _route(run);
    final arrival = run.coopFighter(guestAccount)!.position;
    final hostBefore = run.obser;
    final guestBefore = run.coopFighter(guestAccount)!.obser;
    final checkpoint = route.length ~/ 2;
    _walk(run, const Point(17, 63), guest: true);
    for (final at in route.take(checkpoint)) {
      _walk(run, at, guest: true);
    }
    final savedAt = run.coopFighter(guestAccount)!.position;
    run = _restore(run, network: true);
    expect(run.coopFighter(guestAccount)!.position, savedAt);
    for (final at in route.skip(checkpoint)) {
      _walk(run, at, guest: true);
    }
    expect(run.obser, hostBefore + maze.reward);
    expect(run.coopFighter(guestAccount)!.obser, guestBefore + maze.reward);
    run = _restore(run, network: true);
    for (final at in route.reversed) {
      _walk(run, at, guest: true);
    }
    _walk(run, const Point(17, 63), guest: true);
    _walk(run, arrival, guest: true);
    expect(run.obser, hostBefore + maze.reward);
    expect(run.coopFighter(guestAccount)!.obser, guestBefore + maze.reward);
    expect(run.loot, isEmpty);
  });

  test('un muro invisibile ferma cammino, scatto e richiamo degli Obser', () {
    final run = LiteRun.fromJson({
      ..._enter(131, 33).toJson(),
      'powers': {'irideVorace': 2},
    });
    final maze = run.secretMaze!;
    final wall = maze.walls.firstWhere(
      (wall) => wall.width < wall.height && wall.left > 30 && wall.left < 72,
    );
    final origin = wall.center - const Point<double>(1.05, 0);
    final beyond = wall.center + const Point<double>(1.05, 0);
    final before = run.obser;
    run
      ..position = origin
      ..loot.clear()
      ..loot.add(LiteLoot(beyond, LiteLootKind.obser, 5));
    expect(run.obserPullRadius(), greaterThan(origin.distanceTo(beyond)));
    for (var tick = 0; tick < 24; tick++) {
      run.step(.037, move: const Point(1, 0));
    }
    expect(run.position.x, lessThan(wall.left));
    expect(run.dash(beyond), isTrue);
    for (var tick = 0; tick < 24; tick++) {
      run.step(.037);
    }
    expect(run.position.x, lessThan(wall.left));
    expect(run.loot.single.position, beyond);
    expect(run.obser, before);
  });

  testWidgets('il muro emerge da vicino e con la luce personale di Hires', (
    tester,
  ) async {
    final ordinary = _enter(67, 1);
    final hires = _enter(67, 1, hero: LiteHero.hires);
    final westWall = hires.secretMaze!.walls.firstWhere(
      (wall) => wall.left == 24 && wall.top == 56 && wall.width < wall.height,
    );
    final face = Point<double>(westWall.left + westWall.width, 59);

    Future<bool> paintsWall(LiteRun run, double x) async {
      run.position = Point(x, 59);
      final arena = OculumLiteArena(run: run);
      await tester.pumpWidget(MaterialApp(home: arena));
      final painter = tester
          .widget<CustomPaint>(
            find
                .descendant(
                  of: find.byType(OculumLiteArena),
                  matching: find.byType(CustomPaint),
                )
                .first,
          )
          .painter!;
      final canvas = _OvalRecorder();
      painter.paint(canvas, const Size(800, 600));
      return canvas.ovals.any(
        (oval) =>
            (oval.center.dx - westWall.center.x).abs() < .001 &&
            (oval.center.dy - face.y).abs() < .001,
      );
    }

    expect(await paintsWall(ordinary, 28.5), isFalse);
    expect(await paintsWall(ordinary, 26), isTrue);
    expect(await paintsWall(hires, 28.5), isTrue);
    final sight = hires.hiresSightFor(0)!;
    expect(sight.illuminates(face, surface: westWall), isTrue);
    expect(sight.illuminates(const Point(23.8, 59)), isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  test('33 piani diversi e checkpoint precedente privo del labirinto', () {
    final run = _enter(41119, 1);
    final layouts = <List<Point<double>>>[];
    var previousCells = 0;
    for (var depth = 1; depth <= LiteSecretAct.stageCount; depth++) {
      final maze = run.secretMaze!;
      final cells = maze.rows * maze.columns;
      expect(cells, greaterThanOrEqualTo(previousCells));
      previousCells = cells;
      _route(run);
      layouts.add(maze.walls.map((wall) => wall.center).toList());
      if (depth == LiteSecretAct.stageCount) break;
      run
        ..stageClear = true
        ..position = run.portalPosition;
      expect(run.advanceSecretAct(), isTrue);
    }
    expect(layouts.map((walls) => walls.join('|')).toSet(), hasLength(33));
    final old = run.toJson();
    (old['secret'] as Map).remove('mapRevision');
    (old['loot'] as List).clear();
    final legacy = LiteRun.fromJson(old);
    expect(legacy.secretMaze, isNull);
    expect(legacy.loot, isEmpty);
  });
}

class _OvalRecorder implements Canvas {
  final ovals = <Rect>[];

  @override
  void drawOval(Rect rect, Paint paint) => ovals.add(rect);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
