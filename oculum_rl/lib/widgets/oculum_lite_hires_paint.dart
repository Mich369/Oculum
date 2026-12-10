part of 'oculum_lite_arena.dart';

const _hiresArtwork = AssetImage('assets/oculum/lite/hires-oculum.png');
const _hiresLight = Color(0xfff8d3a2);

void _paintHiresSight(Canvas canvas, LiteHiresSight sight, Rect visible) {
  final at = _offset(sight.origin);
  final reach = Rect.fromCircle(center: at, radius: LiteHiresSight.radius);
  if (!visible.overlaps(reach)) return;
  final ring = Paint()
    ..color = _hiresLight.withValues(alpha: .64)
    ..style = PaintingStyle.stroke
    ..strokeWidth = .045;
  final localGlow = Rect.fromCircle(center: at, radius: 1.65);
  canvas.drawOval(
    localGlow,
    Paint()
      ..shader = const RadialGradient(
        colors: [Color(0x38f8d3a2), Color(0x13f8d3a2), Color(0x00f8d3a2)],
        stops: [0, .51, 1],
      ).createShader(localGlow),
  );

  canvas.save();
  canvas.clipPath(Path()..addOval(reach));
  for (final support in sight.hiddenSupports) {
    final rect = _platformRect(support);
    canvas.drawRect(rect, Paint()..color = const Color(0x875b494d));
    canvas.drawRect(rect, ring);
    canvas.save();
    canvas.clipRect(rect.deflate(.04));
    final hatch = Paint()
      ..strokeWidth = .031
      ..color = _hiresLight.withValues(alpha: .33);
    for (var y = rect.top; y < rect.bottom + .40; y += .18) {
      canvas.drawLine(
        Offset(rect.left, y),
        Offset(rect.left + .40, y - .40),
        hatch,
      );
    }
    canvas.restore();
  }
  for (final trap in sight.traps) {
    final center = _offset(trap.position);
    for (var i = 0; i < 12; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: trap.radius),
        i * math.pi / 6,
        math.pi / 10,
        false,
        ring,
      );
    }
  }
  canvas.restore();
}

void _paintHiresDetail(Canvas canvas, LiteObstacle detail) {
  final center = _offset(detail.center);
  final size = math.min(.36, math.min(detail.width, detail.height) * .44);
  canvas.drawPath(
    Path()
      ..moveTo(center.dx, center.dy - size)
      ..lineTo(center.dx + size, center.dy)
      ..lineTo(center.dx, center.dy + size)
      ..lineTo(center.dx - size, center.dy)
      ..close(),
    Paint()
      ..color = _hiresLight
      ..style = PaintingStyle.stroke
      ..strokeWidth = .064,
  );
}

void _paintHiresActor(
  Canvas canvas,
  ui.Image sprite,
  Offset aiming,
  double time, {
  required bool moving,
  required bool dashing,
  required bool fallen,
  required bool winding,
}) {
  canvas.save();
  if (aiming.dx > 0) canvas.scale(-1, 1);
  if (fallen) {
    canvas.rotate(-1.43);
  } else {
    final bob = moving ? math.sin(time * 17).abs() * .095 : 0.0;
    canvas.translate(0, -bob);
    canvas.rotate(
      dashing
          ? -.15
          : winding
          ? .11
          : 0,
    );
  }
  canvas.drawImageRect(
    sprite,
    Rect.fromLTWH(0, 0, sprite.width.toDouble(), sprite.height.toDouble()),
    const Rect.fromLTWH(-1.44, -2.29, 2.46, 2.46),
    Paint()..filterQuality = FilterQuality.medium,
  );
  canvas.restore();
}
