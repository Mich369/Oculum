part of 'motion.dart';

// Each gesture has a stem angle, a signed sweep, a radial seat and a pressure.
// The negative sweeps are backstrokes. Keep gaps above the shoulder and in
// front of the portrait. Neither the spacing nor pressure repeats by sector.
typedef _Gesture = (double, double, double, double);
const _wreath = <_Gesture>[
  (4.29, .72, 1.24, .148),
  (5.55, 1.37, 1.18, .236),
  (.66, .64, 1.24, .093),
  (1.43, -.40, 1.12, .099),
  (1.38, .65, 1.25, .085),
  (2.84, -1.19, 1.22, .235),
  (3.00, .94, 1.13, .215),
  (3.78, .54, 1.22, .089),
];
const _sickle = <_Gesture>[
  (3.22, 1.40, 1.17, .124),
  (3.14, -.96, 1.29, .093),
  (2.36, -.94, 1.14, .143),
  (4.37, .98, 1.31, .070),
  (5.01, 1.40, 1.15, .132),
  (.99, -1.17, 1.30, .102),
  (1.44, -.72, 1.10, .061),
];
const _sprig = <_Gesture>[
  (1.49, .85, 1.16, .163),
  (1.62, -.78, 1.17, .131),
  (2.16, .94, 1.20, .191),
  (1.04, -.92, 1.22, .170),
  (2.84, .89, 1.30, .117),
  (.33, -.79, 1.19, .187),
  (3.57, .81, 1.11, .129),
  (5.80, -.85, 1.28, .091),
];
const _broken = <_Gesture>[
  (3.40, .78, 1.13, .169),
  (4.32, .62, 1.33, .090),
  (5.43, -.76, 1.15, .154),
  (5.62, .79, 1.23, .169),
  (.11, .53, 1.33, .099),
  (1.22, -.74, 1.13, .194),
  (1.38, .82, 1.28, .120),
  (2.12, -.46, 1.11, .131),
  (2.36, .88, 1.18, .172),
];

/// Paint just the freehand border. Source, impact and the QA study all call
/// this primitive with a 0..1 phase, never the wall clock or a random stream.
void paintFightCorona(
  Canvas canvas,
  Offset center,
  double radius,
  Pigment pigment,
  double phase,
  Detail detail, {
  bool release = false,
  double pressure = 1,
  double angle = 0,
  bool compact = false,
}) {
  if (radius < 2 || phase <= 0 || phase >= 1 || pressure <= 0) return;
  final style = pigment.brush;
  final foliage = style == InkBrush.leaf || style == InkBrush.feather;
  final broken =
      style == InkBrush.fork ||
      style == InkBrush.facet ||
      style == InkBrush.fang;
  final fast = style == InkBrush.gust || style == InkBrush.edge;
  final gestures = foliage
      ? _sprig
      : broken
      ? _broken
      : fast ||
            style == InkBrush.crescent ||
            style == InkBrush.chime ||
            style == InkBrush.star
      ? _sickle
      : _wreath;
  final full = detail == Detail.full && !compact;
  final light = detail == Detail.light;
  final intensity = unit(phase * (release ? 12 : 6)) * unit((1 - phase) * 4);
  final wet = unit(pressure) * intensity;
  final swell = 1 - pow(1 - phase, 3).toDouble();
  final grow = unit(phase * (release ? 4.7 : 3.2));
  final fade = unit((phase - .62) / .38);
  final rotation = foliage
      ? sin(phase * 5) * .044
      : (swell - .58) *
            (fast
                ? 1.9
                : broken
                ? .45
                : .75);
  final expand = release
      ? .85 + .15 * grow + .19 * fade * fade
      : 1.06 - .085 * swell + .018 * sin(phase * 7);
  final brush = Paint();
  final grainPath = full && radius >= 66 ? Path() : null;
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(angle + rotation);
  canvas.scale(radius * expand);
  // A variable bearing and length move through the shape. A second,
  // independent crest ripples through the edge instead of rotating the rim.
  for (int i = 0; i < gestures.length; ++i) {
    if (light && i.isOdd) continue;
    final (theta, length, base, size) = gestures[i];
    final alt = i * 2.396;
    final speed =
        (fast
            ? 12
            : foliage
            ? 4
            : 7.3) +
        i * .29;
    final local = phase * speed + alt;
    final flex = sin(local), gust = cos(local * 1.3);
    final start =
        theta + (.037 * flex + (.21 * fade - .085 * (1 - grow)) * length.sign);
    final reach =
        length * (.5 + .5 * grow) * (1 + .075 * gust) * (1 - .4 * fade);
    final r = base + .023 * sin(local * 1.14) + fade * .051 * sin(alt);
    final w =
        size *
        (.56 + .48 * grow) *
        (1 - .73 * fade) *
        (.92 + .13 * flex) *
        (light ? .8 : 1.08);
    // Interpolate the angle and radius in the sweep's own coordinates.
    // The local lift bends the tip at a different rate from the base.
    Offset at(double x, double y) {
      final a = start + reach * x;
      final h = r + w * (y + x * (x - .3) * .45 * gust) + .018 * x * flex;
      return Offset.fromDirection(a, max(.947, h));
    }

    final wash = _Wash(canvas, at, brush, pigment, wet, detail);
    final long = length.abs() > .83;
    wash.run(.38 * flex + .18 * gust, i.isOdd, long: long);
    if (grainPath != null) {
      // A sliver along the middle of the stroke, avoiding the face.
      final g = _Wash(canvas, at, brush, pigment, wet, detail);
      g.start(.07, 0);
      g.bend(.37, .82, .48, .63, .86, 0);
      g.bend(.57, -.15, .42, -.81, .07, 0);
      grainPath.addPath(g._path, Offset.zero);
    }
    if (full && style == InkBrush.fire && long) {
      for (int strand = 0; strand < 3; strand++) {
        final sign = (strand == 1 && i != 1) ? -1.0 : 1.0;
        final mark = i * 7 + strand * 2;
        final offset = (strand == 0 ? .02 : .38) + .08 * sin(local + mark);
        final length = .27 + seed(mark) * .33;
        final bias = (.77 + .19 * seed(9 + mark)) * sign;
        Offset split(double x, double y) {
          final bend = (.21 + .39 * gust) * sin(3.7 * x + mark) + .37 * x;
          return at(offset + length * x, bias + .30 * y + sign * bend);
        }

        final plume = _Wash(
          canvas,
          split,
          brush,
          pigment,
          wet * .94,
          Detail.balanced,
        );
        plume.tongue(.43 * sin(phase * 11 + mark), strand.isEven);
      }
    }
    if (!full) continue;
    if ((i.isOdd && style != InkBrush.fire) || style == InkBrush.gust) {
      final sign = (i == 6 || i == 3) ? -1.0 : 1.0;
      final y = (1.24 + .37 * flex) * sign;
      wash.hair(.19 + .091 * gust, y, .63, .49 * gust, .34, pigment.body, .95);
      wash.hair(
        .29 + .091 * gust,
        y - .12,
        .42,
        .29 * gust,
        .086,
        pigment.light,
        .94,
      );
    }
    if (style == InkBrush.chime) {
      wash.hair(-.14, 1.56, 1.14, -.38 + flex * .51, .21, pigment.light, .82);
      wash.hair(.07, 2.1, .71, -.2, .11, pigment.paper, .72);
    }
    if (style == InkBrush.vein) {
      final a = at(.33, 1.1), d = Offset(0, .13 + .17 * (1 + flex));
      final p = Path()
        ..moveTo(a.dx - .027, a.dy)
        ..cubicTo(
          a.dx - .02,
          a.dy + .22 * d.dy,
          a.dx - .067,
          a.dy + d.dy,
          a.dx,
          a.dy + d.dy,
        )
        ..cubicTo(
          a.dx + .047,
          a.dy + d.dy,
          a.dx + .012,
          a.dy + .5 * d.dy,
          a.dx + .027,
          a.dy,
        );
      canvas.drawPath(p, brush..color = alpha(pigment.body, wet * .81));
      canvas.drawCircle(
        a + d - const Offset(.011, .013),
        .013,
        brush..color = alpha(pigment.paper, wet),
      );
    }
    if (style == InkBrush.star || style == InkBrush.crescent) {
      final a = at(.08, 1.92);
      final v = .04 + .064 * (1 + flex);
      final star = Path()..moveTo(a.dx, a.dy - v);
      for (int j = 1; j <= 4; j++) {
        final k = -pi * .5 + j * pi * .5;
        final tip = a + Offset.fromDirection(k, j.isEven ? v : v * .7);
        star.quadraticBezierTo(a.dx, a.dy, tip.dx, tip.dy);
      }
      canvas.drawPath(star, brush..color = alpha(pigment.paper, wet));
    }
  }
  if (grainPath != null) {
    canvas.drawPath(
      grainPath,
      Paint()
        ..shader = _grain
        ..color = alpha(Colors.white, wet),
    );
  }
  if (full) {
    for (int j = 0; j < (fast ? 10 : 17); j++) {
      final a = seed(j + 21) * 2 * pi + phase * (.34 + seed(j + 4) * .43);
      final f = (phase + seed(j + 88)) % 1;
      final start = Offset.fromDirection(a, 1.21 + f * f * .38);
      final lift = Offset.fromDirection(a + 1.12, .02 + .063 * seed(j));
      final k = Offset.fromDirection(a, .005 + .013 * seed(j + 8));
      final sliver = Path()
        ..moveTo(start.dx, start.dy)
        ..relativeQuadraticBezierTo(k.dx, k.dy, lift.dx, lift.dy)
        ..quadraticBezierTo(
          start.dx - k.dx,
          start.dy - k.dy,
          start.dx,
          start.dy,
        );
      canvas.drawPath(
        sliver,
        brush
          ..color = alpha(
            j % 3 == 0 ? pigment.paper : pigment.light,
            wet * sin(pi * f),
          ),
      );
    }
  }
  canvas.restore();
}
