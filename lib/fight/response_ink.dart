part of 'motion.dart';

/// Trace the motion of the vanished target. The long streaks cross its former
/// position without an impact flash or a hit marker.
extension _InkResponse on FlightPainter {
  void _sidestep(Canvas c, Offset b, double r, double t) {
    final fade = unit(1 - t * 1.35);
    final delta = geo.evade;
    final side = delta != null && delta.distance > 0
        ? Offset.fromDirection(delta.direction)
        : Offset(-geo.normal.dy, geo.normal.dx);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final n = detail == Detail.light ? 3 : 6;
    for (int j = 0; j < n; j++) {
      final u = unit(t * 1.8 + j * .064);
      final a = b + geo.normal * ((j / (n - 1) - .5) * r * 1.3);
      final tip = a + side * r * (.84 + u * .88);
      final tail = a - side * r * (1.12 - u * 1.7);
      final control = a + geo.normal * (.28 * r);
      pen
        ..shader = ui.Gradient.linear(
          tail,
          tip,
          [
            alpha(mint, 0),
            alpha(cyan, fade),
            alpha(ivory, fade * .9),
            alpha(cyan, 0),
          ],
          [0, .48, .69, 1],
        )
        ..strokeWidth = max(1, r * (j.isEven ? .055 : .025));
      c.drawPath(
        Path()
          ..moveTo(tail.dx, tail.dy)
          ..quadraticBezierTo(control.dx, control.dy, tip.dx, tip.dy),
        pen,
      );
    }
    for (int i = 0; i < (detail == Detail.full ? 3 : 1); i++) {
      final d = unit((t + .22) * (1 + i * .36));
      c.drawPath(
        polygon(b + side * (r * (d - .18)), r * (1 - d * .2), 6),
        pen
          ..shader = null
          ..strokeWidth = 1.6
          ..color = alpha(mint, .52 * (1 - d)),
      );
    }
  }

  /// Two mirror seals open by unspooling the same outline. This is purely
  /// decorative, actual summoned portraits come from the encounter roster.
  void _mirror(Canvas c, Offset b, double r, double t) {
    final f = unit((1 - t) * 2.1);
    final u = 1 - pow(1 - t, 3).toDouble();
    final count = detail == Detail.light ? 1 : 3;
    c.save();
    c.translate(b.dx, b.dy);
    c.rotate(-.16);
    for (final sign in [-1.0, 1.0]) {
      final core = Offset(r * sign * u * 1.24, -r * sin(t * pi) * .47);
      for (int j = 0; j < count; j++) {
        final p = core * (1 - j * .16);
        final s = r * (.86 - j * .09);
        final color = sign < 0 ? purple : mint;
        final path = polygon(
          p,
          s,
          6,
          spin: -pi / 2 + sign * (1 - u) * pi * .66,
        );
        if (j == 0) {
          c.drawPath(path, Paint()..color = alpha(color, f * .13));
          for (int k = 0; k < 6; k++) {
            final a = Offset.fromDirection(pi * k / 3 - pi / 2, s);
            line(c, a, core + a, alpha(color, f * .58), 1.2);
          }
        }
        c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = j == 0 ? 2 : 1
            ..color = alpha(j == 0 ? ivory : color, f * (.93 - j * .24)),
        );
      }
    }
    c.restore();
  }

  /// Gold pinions opening from the seal distinguish rebirth from healing.
  void _aurora(Canvas c, Offset b, double r, double t) {
    final rise = sin(pi * sqrt(t));
    final fade = unit((1 - t) * 1.8);
    final n = detail == Detail.light ? 4 : 9;
    for (final sign in [-1.0, 1.0]) {
      c.save();
      c.translate(b.dx, b.dy);
      c.scale(sign * r, r);
      for (int i = 0; i < n; i++) {
        final p = i / n;
        final x = (.7 + rise * 1.35) * (1 - .45 * p);
        final y = .28 - rise * 1.45 + p * 1.1;
        final base = Offset(.29 + p * .14, .38);
        final feather = Path()
          ..moveTo(base.dx, base.dy)
          ..quadraticBezierTo(x * .56, y - .12, x, y - .55 * rise)
          ..quadraticBezierTo(x * .91, y + .17, base.dx, base.dy)
          ..close();
        c.drawPath(
          feather,
          Paint()
            ..shader = ui.Gradient.linear(
              base,
              Offset(x, y),
              [alpha(gold, .02), alpha(gold, fade * .8), alpha(ivory, fade)],
              [0, .69, 1],
            ),
        );
        c.drawPath(
          feather,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = .018
            ..color = alpha(ivory, fade * .85),
        );
      }
      c.restore();
    }
  }
}
