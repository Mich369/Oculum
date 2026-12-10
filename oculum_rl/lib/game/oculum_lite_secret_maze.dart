part of 'oculum_lite_run.dart';

/// Seeded geometry for the side route in the Secret Act. Only the ordinary
/// Obser drop is included in checkpoints and multiplayer frames.
class LiteSecretMaze {
  LiteSecretMaze._(this._socket, int seed, this._depth)
    : columns = 7 + (_depth - 1) ~/ 4,
      rows = 4 + (_depth - 1) ~/ 8 {
    final xs = List.generate(columns + 1, (i) {
      return _socket.left + (_socket.right - _socket.left) * i / columns;
    });
    final ys = [
      _socket.top,
      entry.y - 2,
      for (var i = 0; i <= rows - 2; i++)
        entry.y + 2 + (_socket.bottom - (entry.y + 2)) * i / (rows - 2),
    ];
    const directions = [(-1, 0), (1, 0), (0, -1), (0, 1)];
    final random = _LiteRandom((seed % 2147483646) * 127 + _depth * 7919);
    final openEdges = <(int, int)>{};
    final distance = List.filled(columns * rows, -1);
    // The spur opens into the second row, whose centre is at the door.
    final stack = [columns];
    distance[columns] = 0;
    var farthest = columns;
    while (stack.isNotEmpty) {
      final current = stack.last;
      final column = current % columns;
      final row = current ~/ columns;
      final candidates = <int>[];
      for (final (dx, dy) in directions) {
        final x = column + dx, y = row + dy;
        if (x < 0 || x >= columns || y < 0 || y >= rows) continue;
        final next = y * columns + x;
        if (distance[next] < 0) candidates.add(next);
      }
      if (candidates.isEmpty) {
        stack.removeLast();
        continue;
      }
      final next = candidates[random.nextInt(candidates.length)];
      distance[next] = distance[current] + 1;
      openEdges.add(_edge(current, next));
      stack.add(next);
      if (distance[next] > distance[farthest]) farthest = next;
    }
    final farColumn = farthest % columns, farRow = farthest ~/ columns;
    rewardSite = Point(
      (xs[farColumn] + xs[farColumn + 1]) / 2,
      (ys[farRow] + ys[farRow + 1]) / 2,
    );

    final walls = <LiteObstacle>[];
    void horizontal(double y, double left, double right) => walls.add(
      LiteObstacle(left, y - _halfWall, right - left, _halfWall * 2),
    );
    void vertical(double x, double top, double bottom) => walls.add(
      LiteObstacle(x - _halfWall, top, _halfWall * 2, bottom - top),
    );

    horizontal(_socket.top + _halfWall, _socket.left, _socket.right);
    horizontal(_socket.bottom - _halfWall, _socket.left, _socket.right);
    vertical(_socket.right - _halfWall, _socket.top, _socket.bottom);
    vertical(_socket.left + _halfWall, _socket.top, entry.y - 1.55);
    vertical(_socket.left + _halfWall, entry.y + 1.55, _socket.bottom);
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        final cell = row * columns + column;
        if (column + 1 < columns && !openEdges.contains((cell, cell + 1))) {
          vertical(xs[column + 1], ys[row], ys[row + 1]);
        }
        if (row + 1 < rows && !openEdges.contains((cell, cell + columns))) {
          horizontal(ys[row + 1], xs[column], xs[column + 1]);
        }
      }
    }
    this.walls = List.unmodifiable(walls);
  }

  static const _halfWall = .42;
  final LiteFloorPlatform _socket;
  final int _depth;
  final int columns, rows;
  late final List<LiteObstacle> walls;
  late final Point<double> rewardSite;

  Point<double> get entry => Point(_socket.left, _socket.top + 7);
  int get reward => 12 + (_depth - 1) ~/ 2;

  static (int, int) _edge(int a, int b) => a < b ? (a, b) : (b, a);

  Iterable<LiteObstacle> wallsIn(
    double left,
    double top,
    double right,
    double bottom,
  ) sync* {
    if (left > _socket.right ||
        right < _socket.left ||
        top > _socket.bottom ||
        bottom < _socket.top) {
      return;
    }
    for (final wall in walls) {
      if (wall.left <= right &&
          wall.left + wall.width >= left &&
          wall.top <= bottom &&
          wall.top + wall.height >= top) {
        yield wall;
      }
    }
  }

  bool _blocksPoint(double x, double y, double radius, [LiteObstacle? ignore]) {
    return wallsIn(x - radius, y - radius, x + radius, y + radius).any(
      (wall) =>
          !identical(wall, ignore) && wall._intersects(x, y, radius * radius),
    );
  }

  bool _blocksAxis(
    double fromX,
    double fromY,
    double toX,
    double toY,
    double radius,
  ) {
    final left = min(fromX, toX), top = min(fromY, toY);
    final right = max(fromX, toX), bottom = max(fromY, toY);
    return wallsIn(
      left - radius,
      top - radius,
      right + radius,
      bottom + radius,
    ).any((wall) {
      final x = wall.center.x.clamp(left, right);
      final y = wall.center.y.clamp(top, bottom);
      return wall._intersects(x, y, radius * radius);
    });
  }
}

extension LiteSecretMazeRun on LiteRun {
  LiteSecretMaze? get secretMaze {
    final socket = secretMazeSocket;
    if (socket == null) return null;
    final cached = _secretMazeCache;
    if (cached != null && cached._depth == secretDepth) return cached;
    return _secretMazeCache = LiteSecretMaze._(socket, seed, secretDepth);
  }

  void _placeSecretMazeReward() {
    if (secretMaze case final maze?) {
      loot.add(LiteLoot(maze.rewardSite, LiteLootKind.obser, maze.reward));
    }
  }
}
