part of 'stage.dart';

/// The shared artwork is never altered. Even when an image fails to decode,
/// the stage falls back to the local ramp or the legacy single swatch.
class _PaintedField extends StatelessWidget {
  const _PaintedField(this.ink, this.image, this.tint);
  final InkRamp? ink;
  final ImageProvider? image;
  final Color tint;
  @override
  Widget build(BuildContext context) {
    final field = ink;
    if (field == null) return ColoredBox(color: tint, child: _image(image));
    final ground = DecoratedBox(
      decoration: BoxDecoration(
        gradient: field.gradient(opacity: field.strength),
      ),
    );
    return ColoredBox(
      color: _night,
      child: Stack(
        fit: StackFit.expand,
        children: [if (image != null) _image(image), ground],
      ),
    );
  }
}

typedef _InkSpot = ({
  Offset point,
  double spreadX,
  double spreadY,
  InkRamp ink,
});

/// Feathered pools of pigment and tapering contour strokes follow the
/// formation. All layers share a single static RepaintBoundary. No blur,
/// off-screen blending or continuous ticker on low-end devices.
class _FlankWash extends CustomPainter {
  const _FlankWash(this.spots, this.field);
  factory _FlankWash.forSides(
    List<List<Fighter>> sides,
    Map<String, Offset> pos,
    Rect field,
  ) {
    final spots = <_InkSpot>[];
    for (final side in sides) {
      final ramp = side.first.ink;
      if (ramp == null || ramp.strength == 0) continue;
      final center =
          side.fold<Offset>(Offset.zero, (p, a) => p + pos[a.id]!) /
          side.length.toDouble();
      final many = sides.length >= 3;
      final dx = side.map((a) => (pos[a.id]!.dx - center.dx).abs()).reduce(max);
      final dy = side.map((a) => (pos[a.id]!.dy - center.dy).abs()).reduce(max);
      spots.add((
        point: center,
        spreadX: max(dx + field.width * .19, field.width * (many ? .36 : .49)),
        spreadY: max(
          dy + field.height * .25,
          field.height * (many ? .42 : .82),
        ),
        ink: ramp,
      ));
    }
    return _FlankWash(spots, field);
  }
  final List<_InkSpot> spots;
  final Rect field;
  @override
  void paint(Canvas canvas, Size size) {
    if (field.isEmpty) return;
    final brush = Paint();
    for (final spot in spots) {
      final ink = spot.ink;
      final density = ink.strength;
      canvas.save();
      canvas.translate(spot.point.dx, spot.point.dy);
      canvas.scale(spot.spreadX, spot.spreadY);
      const disk = Rect.fromLTRB(-1, -1, 1, 1);
      void pool(Offset origin, Color c, double radius, double value) {
        brush.shader = ui.Gradient.radial(
          origin,
          radius,
          [
            alpha(c, density * value),
            alpha(c, density * value * .53),
            alpha(c, 0),
          ],
          [0, .54, 1],
        );
        canvas.drawCircle(origin, radius, brush);
      }

      if (ink.flow == InkFlow.radial) {
        pool(Offset.zero, ink.last, 1.07, .76);
        pool(Offset.zero, ink.first, .63, .93);
      } else {
        final v =
            ink.flow.end.alongSize(const Size(.64, .64)) -
            const Offset(.32, .32);
        pool(-v, ink.first, .91, .86);
        pool(v, ink.last, .93, .91);
      }
      // A broken halo in two inks, with successively finer dry edges.
      final shader = ink
          .gradient(opacity: .37 * density, edge: true)
          .createShader(disk);
      brush.shader = shader;
      for (final (angle, span, r, weight) in const [
        (-.8, .91, .65, .006),
        (.17, .45, .67, .003),
        (1.45, .93, .69, .006),
        (2.5, .61, .65, .004),
        (3.63, .72, .7, .003),
        (4.52, .56, .65, .005),
      ]) {
        final a = Offset.fromDirection(angle, r),
            b = Offset.fromDirection(angle + span, r);
        final mid = angle + span * .5;
        final crest = Offset.fromDirection(mid, r / cos(span * .5) + weight);
        final trough = Offset.fromDirection(mid, r / cos(span * .5) - weight);
        canvas.drawPath(
          Path()
            ..moveTo(a.dx, a.dy)
            ..quadraticBezierTo(crest.dx, crest.dy, b.dx, b.dy)
            ..quadraticBezierTo(trough.dx, trough.dy, a.dx, a.dy)
            ..close(),
          brush,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FlankWash old) =>
      field != old.field || !listEquals(spots, old.spots);
}
