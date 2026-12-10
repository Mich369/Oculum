part of 'oculum_lite_arena.dart';

void _paintSecretMaze(
  Canvas canvas,
  LiteSecretMaze maze,
  Rect visible,
  _Palette palette,
  math.Point<double> viewer,
  LiteHiresSight? sight,
) {
  const touchRadius = 1.65;
  final range = sight == null ? touchRadius : LiteHiresSight.radius;
  final scan = visible.intersect(
    Rect.fromCircle(center: _offset(viewer), radius: range),
  );
  if (scan.isEmpty) return;
  final wash = Paint();
  final dryInk = Paint()..strokeCap = StrokeCap.round;
  for (final wall in maze.wallsIn(
    scan.left,
    scan.top,
    scan.right,
    scan.bottom,
  )) {
    final bounds = Rect.fromLTWH(wall.left, wall.top, wall.width, wall.height);
    final face = math.Point<double>(
      viewer.x.clamp(bounds.left, bounds.right),
      viewer.y.clamp(bounds.top, bounds.bottom),
    );
    final distance = viewer.distanceTo(face);
    final lit = sight?.illuminates(face, surface: wall) ?? false;
    if (distance >= touchRadius && !lit) continue;

    final visibility = math.max(
      (1 - distance / touchRadius).clamp(0.0, 1.0),
      lit ? (1 - distance / range).clamp(0.0, 1.0) * .70 : 0.0,
    );
    final faceOffset = _offset(face);
    final span = .45 + visibility * 1.75;
    final horizontal = bounds.width > bounds.height;
    final patch = bounds.intersect(
      Rect.fromCenter(
        center: faceOffset,
        width: horizontal ? span * 2 : 2,
        height: horizontal ? 2 : span * 2,
      ),
    );
    final center = patch.center;
    final paint = Color.lerp(palette.edge, palette.light, lit ? .75 : .30)!;
    canvas.drawOval(
      patch.deflate(.10),
      wash..color = paint.withValues(alpha: .36 * visibility),
    );
    dryInk
      ..color = paint.withValues(alpha: .82 * visibility)
      ..strokeWidth = .075;
    final along = horizontal ? Offset(1, 0) : Offset(0, 1);
    final across = horizontal ? Offset(0, 1) : Offset(1, 0);
    final length = (horizontal ? patch.width : patch.height) * .46;
    canvas.drawLine(
      center - along * length,
      center + along * length * .56,
      dryInk,
    );
    dryInk.strokeWidth = .034;
    canvas.drawLine(
      center - along * length * .25 + across * .16,
      center + along * length * .82 + across * .12,
      dryInk,
    );
  }
}
