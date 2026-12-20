import 'dart:math';
import 'dart:ui';

/// Screen-space only. Does not read or write initiative or VTT coordinates.
class FightFormation {
  final Map<String, Offset> centers = {};
  final Map<String, double> radii = {};
  final List<Rect> headers = [];
  final List<Offset> corners = [];

  final Rect field;

  /// Empty stretch along a ray before a token or nameplate would run
  /// into the HUD or another participant. This runs on layout, never per tick.
  double runway(String id, Offset ray, Rect result, {bool names = true}) {
    final r = radii[id]!, start = centers[id]!;
    if (ray.distanceSquared < .000001) return 0;
    final halfWidth = r * (names ? 1.26 : 1.04);
    final above = r * 1.02, below = r * (names ? 1.65 : 1.04);
    final safe = Rect.fromLTRB(
      field.left + halfWidth,
      field.top + above,
      field.right - halfWidth,
      field.bottom - below,
    );
    double distance = 84;
    if (ray.dx > .00001) {
      distance = min(distance, (safe.right - start.dx) / ray.dx);
    } else if (ray.dx < -.00001) {
      distance = min(distance, (safe.left - start.dx) / ray.dx);
    }
    if (ray.dy > .00001) {
      distance = min(distance, (safe.bottom - start.dy) / ray.dy);
    } else if (ray.dy < -.00001) {
      distance = min(distance, (safe.top - start.dy) / ray.dy);
    }
    // Intersect a moving rectangle with the static rectangles, including
    // diagonals that cross a corner before reaching their end position.
    void avoid(Rect obstacle) {
      final left = obstacle.left - halfWidth - start.dx;
      final right = obstacle.right + halfWidth - start.dx;
      final top = obstacle.top - below - start.dy;
      final bottom = obstacle.bottom + above - start.dy;
      double near = double.negativeInfinity, far = double.infinity;
      if (ray.dx.abs() < .00001) {
        if (left > 0 || right < 0) return;
      } else {
        near = min(left / ray.dx, right / ray.dx);
        far = max(left / ray.dx, right / ray.dx);
      }
      if (ray.dy.abs() < .00001) {
        if (top > 0 || bottom < 0) return;
      } else {
        near = max(near, min(top / ray.dy, bottom / ray.dy));
        far = min(far, max(top / ray.dy, bottom / ray.dy));
      }
      if (near > far || far < 0) return;
      // At rest a title may already touch the plate. Permit retreat.
      if (near < 0 && far < -near) return;
      distance = min(distance, max(0.0, near - 1));
    }

    for (final rect in headers) {
      avoid(rect);
    }
    avoid(result);
    for (final entry in centers.entries) {
      if (entry.key == id) continue;
      final other = radii[entry.key]!;
      avoid(
        Rect.fromCenter(
          center: entry.value + Offset(0, .31 * other),
          width: 2.52 * other,
          height: 2.62 * other,
        ),
      );
    }
    return max(0.0, distance);
  }

  /// Pick a short lateral step only when an event arrives. Protect nearby
  /// nameplates and leave the centre free for the outcome of the roll.
  Offset evade(String from, String to, Rect result) {
    final origin = centers[to]!, r = radii[to]!;
    final heading = (origin - centers[from]!).direction;
    final obstacles = [
      ...headers,
      result,
      for (final entry in centers.entries)
        if (entry.key != to)
          Rect.fromCenter(
            center: entry.value + Offset(0, radii[entry.key]! * .31),
            width: radii[entry.key]! * 2.52,
            height: radii[entry.key]! * 2.62,
          ),
    ];
    for (final length in [1.29, 1.05, .82, .59, .35, .18]) {
      for (final angle in [
        pi / 2,
        -pi / 2,
        pi / 3,
        -pi / 3,
        2 * pi / 3,
        -2 * pi / 3,
        pi / 5,
        -pi / 5,
        4 * pi / 5,
        -4 * pi / 5,
      ]) {
        final displacement = Offset.fromDirection(heading + angle, length * r);
        final rect = Rect.fromCenter(
          center: origin + displacement + Offset(0, r * .31),
          width: r * 2.52,
          height: r * 2.62,
        );
        if (field.contains(rect.topLeft) &&
            field.contains(rect.bottomRight) &&
            !obstacles.any(rect.overlaps)) {
          return displacement;
        }
      }
    }
    return Offset.zero;
  }

  FightFormation({
    required this.field,
    required List<List<String>> groups,
    required bool compact,
  }) {
    final triangle = groups.length >= 3;
    final w = field.width, h = field.height;
    Rect zone(double x, double y, double width, double height) => Rect.fromLTWH(
      field.left + x * w,
      field.top + y * h,
      width * w,
      height * h,
    );

    for (final (index, group) in groups.indexed) {
      final count = group.length;
      if (!triangle) {
        final side = compact ? .345 : .41;
        final area = zone(index == 0 ? 0 : 1 - side, 0, side, 1);
        final rows = compact || count < 3
            ? count
            : max(2, sqrt(count * 1.5).ceil() - 1);
        _place(
          group,
          area,
          (count / rows).ceil(),
          compact
              ? 42
              : groups.fold<int>(0, (n, g) => n + g.length) <= 2
              ? 101
              : 70,
          flank: index,
        );
        continue;
      }

      // Every viewer owns the left flank. Reserve the middle for the roll,
      // with the other two vertices on the right, and any extra teams
      // between them. The viewer can also be the neutral participant.
      final leftWidth = compact ? .317 : .385;
      final rightStart = compact ? .515 : .52;
      final extras = groups.length - 3;
      final middleHeight = extras <= 1 ? .238 : min(.46, extras * .145);
      final wing = (.97 - middleHeight) * .5;
      final area = switch (index) {
        0 => zone(.006, .01, leftWidth, .98),
        1 => zone(rightStart, .005, .99 - rightStart, wing),
        2 => zone(rightStart, .995 - wing, .99 - rightStart, wing),
        _ => zone(
          compact ? .689 : .617,
          .5 - middleHeight * .5 + (index - 3) * middleHeight / extras,
          compact ? .305 : .377,
          middleHeight / extras,
        ),
      };
      final titleHeight = min(area.height * .19, compact ? 22.0 : 25.0);
      headers.add(Rect.fromLTWH(area.left, area.top, area.width, titleHeight));
      final body = Rect.fromLTRB(
        area.left,
        area.top + titleHeight,
        area.right,
        area.bottom,
      );
      if (index < 3) corners.add(body.center);
      final limit = compact ? 44.0 : 72.0;
      // Try both a row and a stack. Keep the final row centred when a
      // summoned actor changes the party size in portrait orientation.
      double score = -1;
      int columns = 1;
      for (int cols = 1; cols <= count; cols++) {
        final rows = (count / cols).ceil();
        final size = min(
          limit,
          min(body.width / (cols * 2.85), body.height / (rows * 3.1)),
        );
        final weight = size * (1 - .025 * min(6, rows - 1));
        if (weight > score) {
          score = weight;
          columns = cols;
        }
      }
      _place(group, body, columns, limit);
    }
  }

  void _place(
    List<String> group,
    Rect area,
    int columns,
    double limit, {
    int? flank,
  }) {
    final rows = (group.length / columns).ceil();
    final dx = area.width / columns, dy = area.height / rows;
    final r = max(
      1.0,
      min(limit, min(dx / (flank == null ? 2.85 : 2.95), dy / 3.12)),
    );
    final stride = flank == null ? min(dx, r * 3.66) : dx;
    for (final (i, id) in group.indexed) {
      final col = i % columns, row = i ~/ columns;
      final rem = min(columns, group.length - row * columns);
      final inner =
          flank != null && columns == 2 && (flank == 0 ? col == 1 : col == 0);
      final y =
          area.top +
          dy * (row + .435 + (inner ? (row == 0 ? .076 : -.076) : 0));
      centers[id] = Offset(area.center.dx + (col - (rem - 1) * .5) * stride, y);
      radii[id] = r;
    }
  }
}
