// Preserve the existing CLI filename.
// ignore_for_file: file_names

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:oculum_rl/game/oculum_lite_run.dart';

double unionArea(List<LiteFloorPlatform> tiles) {
  final xs = tiles.expand((p) => [p.left, p.right]).toSet().toList()..sort();
  var area = 0.0;
  for (var i = 1; i < xs.length; i++) {
    final x = (xs[i - 1] + xs[i]) / 2;
    final spans = [
      for (final p in tiles)
        if (x >= p.left && x < p.right) (p.top, p.bottom),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    var length = 0.0, end = double.negativeInfinity;
    for (final (top, bottom) in spans) {
      if (bottom > end) {
        length += bottom - (top > end ? top : end);
        end = bottom;
      }
    }
    area += (xs[i] - xs[i - 1]) * length;
  }
  return area;
}

bool _shareWalkableSeam(LiteFloorPlatform a, LiteFloorPlatform b) {
  const clearance = .84; // 2 × base player radius, as in the secret layout.
  if (b.right - b.left < clearance || b.bottom - b.top < clearance) {
    return false;
  }
  final x =
      (a.right < b.right ? a.right : b.right) -
      (a.left > b.left ? a.left : b.left);
  final y =
      (a.bottom < b.bottom ? a.bottom : b.bottom) -
      (a.top > b.top ? a.top : b.top);
  return x >= 0 && y >= clearance || y >= 0 && x >= clearance;
}

double secretWalkablePlatformArea(LiteSecretFloor floor) {
  final reached = floor.platforms
      .where((p) => p.contains(floor.arrival))
      .toSet();
  final queue = reached.toList();
  for (var i = 0; i < queue.length; i++) {
    for (final next in floor.platforms) {
      if (_shareWalkableSeam(queue[i], next) && reached.add(next)) {
        queue.add(next);
      }
    }
  }
  return unionArea(queue);
}

void _secretAudit() {
  const seed = 251;
  final run = LiteRun.fromJson(
    LiteRun(
        seed: seed,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        difficulty: LiteDifficulty.difficile,
      ).toJson()
      ..['stage'] = LiteRun.finalStage
      ..['thirdRoom'] = LiteThirdAct.rooms.length
      ..['thirdRoute'] = 2
      ..['stageClear'] = true
      ..['victorious'] = true
      ..['achievements'] = ['campagna-completata', 'atto-iii-completato'],
  );
  if (!run.enterSecretAct()) throw StateError('Unable to start secret audit');
  stdout.writeln(
    '| Piano | Nome | Regno (ID) | Geometria legacy→corrente (m²) | '
    'Ondate (ID) | Boss | Premio base | Pericolo |',
  );
  stdout.writeln('|---:|---|---|---:|---|---|---:|---|');
  for (final legacy in LiteSecretAct.floors) {
    final floor = run.secretFloor!;
    if (legacy.depth != floor.depth || !run.usesExpandedSecretFloor) {
      throw StateError('Unexpected layout at ${legacy.depth}');
    }
    String area(LiteSecretFloor layout) =>
        secretWalkablePlatformArea(layout).toStringAsFixed(1);
    final waves = floor.waves.map(
      (wave) => wave.map((id) => '`$id`').join(', '),
    );
    stdout.writeln(
      '| ${floor.depth} | ${floor.label} | `${floor.plane}` | '
      '${area(legacy)} → ${area(floor)} | ${waves.join(' / ')} | '
      '${floor.encounter ?? '—'} | ${floor.reward} | ${floor.hazardHint} |',
    );
    for (var wave = 0; wave < floor.waves.length && !run.stageClear; wave++) {
      for (final enemy in run.enemies) {
        enemy.hp = 0;
      }
      run.step(.065);
    }
    if (!run.stageClear) throw StateError('Room ${floor.depth} did not clear');
    if (floor.depth == LiteSecretAct.stageCount) break;
    run.position = run.portalPosition;
    if (!run.advance()) throw StateError('Portal ${floor.depth} did not open');
  }
}

/// Samples centres reachable on foot from the entrance. This deliberately
/// excludes jumps, counts breakable props and the opening barrier as removable,
/// and leaves the other fixed obstacles in place.
double areaFromEntrance(LiteRun run, {double cell = .25, bool dash = false}) =>
    _reachFromEntrance(run, cell: cell, dash: dash).area;

/// Checks a specific grounded approach using the same graph as the area audit.
bool canReachFromEntrance(
  LiteRun run,
  math.Point<double> target, {
  double cell = .25,
  bool dash = false,
}) => _reachFromEntrance(run, cell: cell, dash: dash, target: target).reached;

({double area, bool reached}) _reachFromEntrance(
  LiteRun run, {
  required double cell,
  required bool dash,
  math.Point<double>? target,
}) {
  if (!cell.isFinite || cell <= 0) throw ArgumentError.value(cell, 'cell');
  const radius = .42;
  const diagonal = radius * .7071067811865476;
  const offsets = [
    math.Point<double>(0, 0),
    math.Point<double>(radius, 0),
    math.Point<double>(-radius, 0),
    math.Point<double>(0, radius),
    math.Point<double>(0, -radius),
    math.Point<double>(diagonal, diagonal),
    math.Point<double>(diagonal, -diagonal),
    math.Point<double>(-diagonal, diagonal),
    math.Point<double>(-diagonal, -diagonal),
  ];
  final columns = run.width / cell, rows = run.height / cell;
  if (!columns.isFinite || !rows.isFinite || columns * rows > 2000000) {
    throw ArgumentError.value(
      cell,
      'cell',
      'Griglia oltre due milioni di celle',
    );
  }
  final w = columns.floor(), h = rows.floor();
  if (w == 0 || h == 0) return (area: 0, reached: false);
  final platforms = run.usesSuspendedFloor
      ? run.visibleSuspendedPlatforms
      : null;
  final obstacles = run.obstacles
      .where((wall) => !wall.breakable && !wall.atriumBarrier)
      .toList();
  bool walkable(math.Point<double> point) {
    if (point.x < radius ||
        point.x > run.width - radius ||
        point.y < radius ||
        point.y > run.height - radius)
      return false;
    if (platforms != null &&
        offsets.any(
          (offset) => !platforms.any((p) => p.contains(point + offset)),
        ))
      return false;
    return !obstacles.any((wall) => wall.visibleAt(point, radius));
  }

  final spawn = run.position;
  if (!walkable(spawn))
    throw StateError('Ingresso non calpestabile: ${run.inputArena}');
  final sx = (spawn.x / cell).floor();
  final sy = (spawn.y / cell).floor();
  final cells = Uint8List(w * h);
  final queue = Int32List(w * h);
  var tail = 0;
  math.Point<double> centre(int x, int y) =>
      math.Point((x + .5) * cell, (y + .5) * cell);

  bool joined(math.Point<double> a, math.Point<double> b) =>
      walkable((a + b) * .5) && walkable(b);

  int? attach(math.Point<double> point) {
    if (!walkable(point)) return null;
    final ox = (point.x / cell).floor(), oy = (point.y / cell).floor();
    int? best;
    var distance = double.infinity;
    for (var y = math.max(0, oy - 1); y <= math.min(h - 1, oy + 1); y++) {
      for (var x = math.max(0, ox - 1); x <= math.min(w - 1, ox + 1); x++) {
        final to = centre(x, y);
        final gap = point.distanceTo(to);
        if (gap < distance && joined(point, to)) {
          best = y * w + x;
          distance = gap;
        }
      }
    }
    return best;
  }

  final links = <int, Set<int>>{};
  if (dash) {
    for (final (from, aim) in _dashCandidates(run, platforms)) {
      final fromCell = attach(from);
      if (fromCell == null) continue;
      final landing = run.previewDashCrossing(from, aim);
      if (landing == null) continue;
      final toCell = attach(landing);
      if (toCell == null || fromCell == toCell) continue;
      (links[fromCell] ??= <int>{}).add(toCell);
    }
  }

  void visit(int index) {
    cells[index] = 2;
    queue[tail++] = index;
  }

  void add(int x, int y, math.Point<double> from) {
    if (x < 0 || y < 0 || x >= w || y >= h) return;
    final index = y * w + x;
    if (cells[index] != 0) return;
    final to = centre(x, y);
    if (!walkable(to)) {
      cells[index] = 1;
      return;
    }
    if (!walkable((from + to) * .5)) return;
    visit(index);
  }

  // The real spawn need not sit at the centre of its sampled cell.
  add(sx, sy, spawn);
  if (tail == 0) {
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      add(sx + dx, sy + dy, spawn);
    }
  }
  if (tail == 0)
    throw StateError('Ingresso non risolto dalla griglia: ${run.inputArena}');
  for (var head = 0; head < tail; head++) {
    final index = queue[head];
    final x = index % w, y = index ~/ w;
    final from = centre(x, y);
    add(x + 1, y, from);
    add(x - 1, y, from);
    add(x, y + 1, from);
    add(x, y - 1, from);
    for (final landing in links[index] ?? const <int>{}) {
      if (cells[landing] != 2) visit(landing);
    }
  }
  final targetIndex = target == null ? null : attach(target);
  return (
    area: tail * cell * cell,
    reached: targetIndex != null && cells[targetIndex] == 2,
  );
}

/// Candidate aims only; the game engine decides whether a crossing exists.
/// The free-jump sample is intentionally bounded to facing slab edges, so this
/// is a lower-coverage audit rather than an exhaustive sweep of every angle.
Iterable<(math.Point<double>, math.Point<double>)> _dashCandidates(
  LiteRun run,
  List<LiteFloorPlatform>? platforms,
) sync* {
  final pads = run.dashPads;
  for (var i = 0; i + 1 < pads.length; i += 2) {
    yield (pads[i], pads[i + 1]);
    yield (pads[i + 1], pads[i]);
  }
  if (platforms == null) return;
  final tried = <(math.Point<double>, math.Point<double>)>{};
  for (final a in platforms) {
    for (final b in platforms) {
      if (identical(a, b)) continue;
      for (final (alongX, gap, from, to, start, end) in [
        (
          true,
          b.left - a.right,
          a.right - .46,
          b.left + .55,
          math.max(a.top, b.top),
          math.min(a.bottom, b.bottom),
        ),
        (
          true,
          a.left - b.right,
          a.left + .46,
          b.right - .55,
          math.max(a.top, b.top),
          math.min(a.bottom, b.bottom),
        ),
        (
          false,
          b.top - a.bottom,
          a.bottom - .46,
          b.top + .55,
          math.max(a.left, b.left),
          math.min(a.right, b.right),
        ),
        (
          false,
          a.top - b.bottom,
          a.top + .46,
          b.bottom - .55,
          math.max(a.left, b.left),
          math.min(a.right, b.right),
        ),
      ]) {
        if (gap <= 0 || gap > 4.7 || end - start < .84) continue;
        for (final t in const [.15, .50, .85]) {
          final lane = start + .42 + (end - start - .84) * t;
          final candidate = alongX
              ? (math.Point(from, lane), math.Point(to, lane))
              : (math.Point(lane, from), math.Point(lane, to));
          if (tried.add(candidate)) yield candidate;
        }
      }
    }
  }
}

({double first, double second, double third}) campaignArea(
  int seed,
  double cell, {
  bool dash = false,
}) {
  final run = LiteRun(
    seed: seed,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    biome: LiteBiome.startingZone(seed),
    explorationRoutes: true,
    suspendedRoutes: true,
    compassChambers: true,
  );
  double area(LiteRun world) => areaFromEntrance(world, cell: cell, dash: dash);
  var first = 0.0, second = 0.0, third = 0.0;
  Map<String, dynamic>? secondEntrance;
  while (true) {
    first += area(run);
    if (run.stage == LiteRun.secondActEntranceFloor)
      secondEntrance = run.toJson();
    if (run.stage == LiteRun.finalStage) break;
    run.stageClear = true;
    run.position = run.portalPosition;
    if (!run.advance(run.routeBiomes.first))
      throw StateError('Atto I: ${run.inputArena}');
  }
  // Branch from the actual entrance floor rather than transplanting a final
  // arena into Act II. No other dimensions or authored layout flags change.
  final visit = LiteRun.fromJson(secondEntrance!)
    ..restHub = true
    ..stageClear = true;
  visit.position = visit.portalPosition;
  if (!visit.enterSecondAct(visit.seededRealm))
    throw StateError('Ingresso Atto II');
  for (var room = 1; room <= LiteSecondAct.actTwoRooms; room++) {
    second += area(visit);
    if (room == LiteSecondAct.actTwoRooms) break;
    visit.stageClear = true;
    visit.position = visit.portalPosition;
    if (!visit.advanceActTwo())
      throw StateError('Atto II: ${visit.inputArena}');
  }

  // Enter as a campaign winner; don't simulate combat or import a real save.
  final finalist = LiteRun.fromJson(
    run.toJson()
      ..['stageClear'] = true
      ..['victorious'] = true
      ..['achievements'] = ['campagna-completata'],
  );
  if (!finalist.enterThirdAct()) throw StateError('Ingresso Atto III');
  for (var room = 1; room <= LiteThirdAct.rooms.length; room++) {
    third += area(finalist);
    if (room == LiteThirdAct.rooms.length) break;
    finalist.stageClear = true;
    finalist.position = finalist.portalPosition;
    if (!finalist.advanceThirdAct())
      throw StateError('Atto III: ${finalist.inputArena}');
  }
  return (first: first, second: second, third: third);
}

void main(List<String> args) {
  if (args.firstOrNull == '--atti') {
    final positional = args.skip(1).where((arg) => arg != '--scatti').toList();
    final dash = args.contains('--scatti');
    if (positional.length > 2)
      throw ArgumentError('Uso: --atti [seed] [passo] [--scatti]');
    final seed = positional.isNotEmpty ? int.parse(positional[0]) : 251;
    final cell = positional.length > 1 ? double.parse(positional[1]) : .25;
    final measured = campaignArea(seed, cell, dash: dash);
    final baseline = measured.first + measured.second;
    String n(double value) => value.toStringAsFixed(2);
    stdout.writeln(
      'Seed $seed | griglia $cell m | superficie ${dash ? 'a piedi e scatti campionati' : 'a piedi'} (m²)',
    );
    stdout.writeln(
      'I: ${n(measured.first)} | II: ${n(measured.second)} | III: ${n(measured.third)}',
    );
    stdout.writeln(
      'III/(I+II): ${n(measured.third / baseline)} | obiettivo: ${n(baseline * 1.5)} m²',
    );
    return;
  }
  if (args.contains('--segreti')) {
    _secretAudit();
    return;
  }
  for (final biome in LiteBiome.values) {
    final measured = <double>[];
    for (var seed = 186; seed < 210; seed++) {
      final run = LiteRun(
        seed: seed,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        biome: biome,
        explorationRoutes: true,
        suspendedRoutes: true,
      );
      measured.add(unionArea(run.suspendedPlatforms));
    }
    measured.sort();
    stdout.writeln(
      '${biome.name}: ${measured.first.toStringAsFixed(1)}–${measured.last.toStringAsFixed(1)} m²',
    );
  }
}
