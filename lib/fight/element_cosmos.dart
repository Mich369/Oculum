part of 'motion.dart';

/// Deterministic impact drawings in token space. Keep the centre readable:
/// the bolder strokes land on the rim, past the portrait.
void cosmos(Canvas c, String id, double t, Color ink, int quality) {
  const tau = 2 * pi;
  const night = Color(0xff120e28);
  final q = quality.clamp(0, 2);
  final pearl = Color.lerp(ink, ivory, .76)!;
  final pen = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;
  final brush = Paint();
  Paint stroke(Color color, [double w = 4, double opacity = 1]) => pen
    ..color = color.withValues(alpha: opacity)
    ..strokeWidth = w;
  Paint fill(Color color, [double opacity = 1]) =>
      brush..color = color.withValues(alpha: opacity);
  Offset at(double a, double r) => Offset.fromDirection(a, r);
  void ring(
    double r,
    double a,
    double sweep,
    Color color, [
    double w = 4,
    double opacity = 1,
  ]) {
    c.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: r),
      a,
      sweep,
      false,
      stroke(color, w, opacity),
    );
  }

  void kite(
    Offset origin,
    double a,
    double length,
    double width,
    Color color, [
    double opacity = 1,
  ]) {
    final x = at(a, length), y = at(a + pi / 2, width);
    c.drawPath(
      Path()..addPolygon([
        origin + x,
        origin + y,
        origin - x * .65,
        origin - y,
      ], true),
      fill(color, opacity),
    );
  }

  void flare(Offset center, double radius, double a) {
    kite(center, a, radius, radius * .24, pearl);
    kite(center, a + pi / 2, radius * .85, radius * .2, pearl);
    c.drawCircle(center, radius * .18, fill(ivory));
  }

  final wind = 1 - t;
  final open = 1 - pow(max(0.0, 1 - 3.2 * t), 3).toDouble();
  final crest = sin(pi * t);
  final rim = 95 + open * 17 + crest * 7;
  final turn = t * 1.8 + open * .45;
  c.save();
  switch (id) {
    case 'gravita':
      // Light bends around a contracting, inclined accretion disc.
      c.rotate(-.32);
      for (int i = 0; i <= q + 1; i++) {
        final radius = 116 + 67 * wind * wind + i * 7;
        final lens = Rect.fromCenter(
          center: Offset.zero,
          width: radius * 2,
          height: 40 + radius * .54,
        );
        final phase = t * 4.6 + i * 2.45;
        c.drawArc(lens, phase, 4.3, false, stroke(ink, 9 - i * 1.5, .59));
        c.drawArc(lens, phase + 3.2, 1.1, false, stroke(pearl, 3.7));
        final head = phase + 4.3;
        c.drawCircle(
          Offset(radius * cos(head), lens.height * .5 * sin(head)),
          5.5,
          fill(ivory),
        );
      }
      for (final side in [-1.0, 1.0]) {
        final a = side * pi / 2;
        ring(102 + 46 * wind, a - .56, 1.12, ink, 6);
        kite(at(a, 118 + 48 * wind), -a, 18, 12, pearl);
      }
    case 'vuoto':
      // Dark apertures fold inwards with an illuminated torn edge.
      final n = 5 + 2 * q;
      for (int i = 0; i < n; i++) {
        final a = tau * i / n - turn;
        final outer = at(a, 126 + 70 * wind);
        final hook = at(a + .45, 136 + 39 * wind);
        final tip = at(a + 1.08, 81 + 21 * wind);
        final edge = Path()
          ..moveTo(outer.dx, outer.dy)
          ..quadraticBezierTo(hook.dx, hook.dy, tip.dx, tip.dy);
        c.drawPath(edge, stroke(ink, 7));
        final fold = at(a + .2, 74);
        edge
          ..quadraticBezierTo(fold.dx, fold.dy, outer.dx, outer.dy)
          ..close();
        final upper = ((72 - outer.dy) / 80).clamp(0.0, 1.0);
        c.drawPath(edge, fill(night, .35 + .53 * upper));
        if (q > 0) {
          final point = Offset.lerp(hook, tip, .2 + .75 * t)!;
          kite(point, a + .2, 13 * wind + 3, 2.4, ink, .78);
        }
        kite(tip, a + .2, 10, 4, pearl);
      }
    case 'sogno':
      // A luminous moth rises out of a constellation of sleep bubbles.
      for (int i = 0; i < 4 + 3 * q; i++) {
        final f = (t + i * .381) % 1;
        final side = i.isEven ? 1.0 : -1.0;
        final p = Offset(side * (112 + 23 * sin(f * 6 + i)), 94 - f * 222);
        c.drawCircle(p, 6 + 13 * sin(f * pi), stroke(ink, 3, .64));
        if (q > 0) flare(p, 8, f);
      }
      c.translate(0, -89 - 57 * t);
      c.rotate(.15 * sin(t * tau));
      for (final side in [-1.0, 1.0]) {
        c.save();
        c.scale(side * (.62 + .35 * cos(13 * t)), 1);
        final wing = Path()
          ..moveTo(1, 0)
          ..cubicTo(27, -37, 89, -47, 72, -20)
          ..quadraticBezierTo(65, -2, 38, 6)
          ..cubicTo(62, 18, 35, 54, 7, 18)
          ..close();
        c.drawPath(wing, fill(ink, .52));
        c.drawPath(wing, stroke(pearl));
        kite(const Offset(35, -12), -.58, 18, 5, ivory);
        c.restore();
      }
      kite(Offset.zero, pi / 2, 25, 6, pearl);
    case 'oculum':
      // Keep the crown below the carousel even at maximum aperture.
      c.translate(0, -98 - crest * 8);
      final lid = 10 + 64 * open * (1 - .5 * t * t);
      final eye = Path()
        ..moveTo(-105, 0)
        ..quadraticBezierTo(0, -lid * 1.45, 105, 0)
        ..quadraticBezierTo(0, lid * 1.03, -105, 0)
        ..close();
      c.drawPath(eye, fill(night, .94));
      c.drawPath(eye, stroke(ink, 7));
      c.save();
      c.clipPath(eye);
      c.translate(sin(6 * t) * 13, -5);
      c.drawCircle(Offset.zero, 31, fill(ink));
      c.drawCircle(Offset.zero, 23, stroke(pearl, 3));
      if (q > 0) {
        final fibers = q * 9;
        for (int i = 0; i < fibers; i++) {
          final a = tau * i / fibers + turn;
          c.drawLine(
            at(a, i.isEven ? 13 : 17),
            at(a + .07, 27),
            stroke(night, 1.9, .55),
          );
        }
      }
      kite(Offset.zero, -pi / 2, 30, 9, night);
      flare(const Offset(-11, -11), 9, t);
      c.restore();
      for (int i = -2; i <= 2; i++) {
        final a = -pi / 2 + i * .36;
        final base = 17 + .53 * lid;
        kite(at(a, base), a, i == 0 ? 24 : 14, 5, pearl);
      }
      final tear = Offset(0, 42 + 35 * t * t);
      kite(tear, pi / 2, 17, 7, ink);
      kite(tear, pi / 2, 10, 2.7, ivory);
      for (final side in [-1.0, 1.0]) {
        c.save();
        c.scale(side, 1);
        final lashes = Path()
          ..moveTo(77, 11)
          ..cubicTo(134, -3, 102, 52, 141 + 14 * crest, 63 + 20 * t);
        c.drawPath(lashes, stroke(ink, 3.8, .91));
        flare(Offset(141 + 14 * crest, 63 + 20 * t), 9, turn);
        c.restore();
      }
    case 'stella':
      // The four main rays split into a rotating secondary star.
      c.rotate(.22 + t * .35);
      for (int i = 0; i < 8; i++) {
        final a = i * pi / 4;
        final len = (i.isEven ? 75.0 : 44.0) * (.26 + .74 * open);
        final p = at(a, rim + 12);
        kite(p, a, len, 19 - t * 10, ink);
        kite(p, a, len * .89, 6, ivory);
        if (q > 0) flare(at(a + .33, 118 + 51 * t), 9 + 6 * crest, -turn);
      }
    case 'lunare':
      c.rotate(.15 - t * .7);
      final r = rim + 21;
      final moon = Path()
        ..moveTo(0, -r)
        ..arcTo(
          Rect.fromCircle(center: Offset.zero, radius: r),
          -pi / 2,
          -pi,
          false,
        )
        ..cubicTo(-119 * open, r * .61, -119 * open, -r * .61, 0, -r)
        ..close();
      c.drawPath(moon, fill(ink, .72));
      c.drawPath(moon, stroke(pearl, 4.5));
      final n = 3 + q;
      for (int i = -n; i <= n; i++) {
        final a = i * 1.31 / n;
        final p = at(a, 146 + 14 * sin(i + turn));
        c.drawCircle(p, 12, stroke(ink, 3.2));
        c.drawOval(
          Rect.fromCenter(center: p, width: 21 * cos(a).abs(), height: 21),
          fill(pearl),
        );
      }
    case 'solare':
      ring(rim, 0, tau, ink, 10);
      ring(rim - 4, 0, tau, ivory, 3);
      final n = 10 + 4 * q;
      for (int i = 0; i < n; i++) {
        c.save();
        c.rotate(i * tau / n + .32 * t);
        final tongue = (48 + 23 * sin(i * 2.35 + t * 6)) * open;
        final flame = Path()
          ..moveTo(rim, -16)
          ..cubicTo(rim + 29, -18, rim + 21, 12, rim + tongue, 19)
          ..quadraticBezierTo(rim + 20, 33, rim, 10)
          ..close();
        c.drawPath(flame, fill(ink, .89));
        kite(Offset(rim + 9, 0), .22, tongue * .44, 6, pearl);
        c.restore();
      }
    case 'tempo':
      final radius = rim + 22;
      ring(radius, -pi / 2, tau * (.12 + open * .88), ink, 4);
      final n = q == 0 ? 12 : 60;
      for (int i = 0; i < n; i++) {
        final a = tau * i / n;
        final big = i % (n ~/ 12) == 0;
        c.drawLine(
          at(a, radius + 3),
          at(a, radius + (big ? 23 : 8)),
          stroke(big ? pearl : ink, big ? 5 : 2.5),
        );
      }
      for (final a in [-pi / 2 + tau * (1 - wind * wind), -2.3 - turn * .35]) {
        c.drawLine(at(a, 41), at(a, radius - 7), stroke(ink, 6));
        kite(at(a, radius - 20), a, 17, 6, ivory);
      }
      flare(Offset.zero, 13, turn);
    case 'spazio':
      // A twisted tunnel unfolds through successively offset gates.
      final n = 3 + q;
      for (int i = 0; i < n; i++) {
        final depth = (i / n + t * .72) % 1;
        final a = .62 + depth * 1.1 + t * .4;
        final p = at(a + pi, 21 * (1 - depth));
        final r = 99 + depth * 104;
        final opacity = sin(pi * depth);
        c.drawPath(polygon(p, r, 4, spin: a), stroke(ink, 6, opacity));
        for (int j = 0; j < 4; j++) {
          final d = a + j * pi / 2;
          c.drawLine(
            p + at(d, r),
            p + at(d - .12, r - 24),
            stroke(pearl, 4, opacity),
          );
        }
      }
    case 'caos':
      final n = 6 + 2 * q;
      for (int i = 0; i < n; i++) {
        final a = tau * i / n + .22 * sin(i * 14 + 5 * t);
        final x = at(a, 88), y = at(a + .31, 123 + 35 * crest);
        final z = at(a + .02, rim + 9);
        final w = at(a + .23, 153 + 51 * sin(i * 8 + turn));
        final slash = Path()
          ..moveTo(x.dx, x.dy)
          ..lineTo(y.dx, y.dy)
          ..lineTo(z.dx, z.dy)
          ..lineTo(w.dx, w.dy);
        c.drawPath(slash, stroke(i.isEven ? ink : coral, 9, .8));
        c.drawPath(slash, stroke(pearl, 3));
        if (q > 0) kite(w, a + turn, 12, 4, ivory);
      }
    case 'psichico':
      for (final side in [-1.0, 1.0]) {
        c.save();
        c.scale(side, 1);
        for (int i = 0; i < 2 + q; i++) {
          final f = (t * 1.12 + i / (2 + q)) % 1;
          final x = 89 + f * 79;
          final ripple = Path()
            ..moveTo(x - 15, -90)
            ..cubicTo(x + 62, -45, x - 33, -29, x + 13, 0)
            ..cubicTo(x - 33, 29, x + 62, 45, x - 15, 90);
          c.drawPath(
            ripple,
            stroke(i.isEven ? ink : pearl, 7 - 3 * f, sin(pi * f)),
          );
        }
        c.restore();
      }
    case 'magia':
      c.rotate(turn * .38);
      for (int i = 0; i < 2; i++) {
        c.drawPath(
          polygon(Offset.zero, rim + 36, 3, spin: -pi / 2 + i * pi),
          stroke(ink, 4.5, .87),
        );
      }
      ring(rim + 5, 0, tau, pearl, 3);
      for (int i = 0; i < 6; i++) {
        final a = i * pi / 3;
        ring(rim + 50, a - .31, .62 * open, ink);
        final p = at(a, rim + 27);
        c.drawPath(polygon(p, 13, 4, spin: -turn), stroke(pearl));
        if (q > 0) flare(at(a + pi / 6, rim + 40), 12, t);
      }
    case 'energia':
      for (int i = 0; i < 2 + q; i++) {
        c.save();
        c.rotate(turn + pi * i / (2 + q));
        final head = i * 2.4 + t * tau;
        final r = rim + 55;
        final orbit = Rect.fromCenter(
          center: Offset.zero,
          width: r * 2,
          height: 126,
        );
        c.drawOval(orbit, stroke(ink, 3.5, .57));
        c.drawArc(orbit, head - 1.25, 1.25, false, stroke(pearl, 6));
        flare(Offset(r * cos(head), 63 * sin(head)), 17, turn);
        c.restore();
      }
    case 'spirituale':
      // Primary feathers unfold from the shoulder. The inner row follows
      // slightly later and catches light on the leading edge.
      for (final side in [-1.0, 1.0]) {
        c.save();
        c.scale(side, 1);
        c.translate(85, 9);
        final n = 5 + 2 * q;
        for (int i = 0; i < n; i++) {
          final f = i / (n - 1);
          final rise = open * (.78 + .22 * sin(t * tau - f));
          final angle = .76 - f * (.95 + .86 * rise);
          final length = (49 + 75 * f) * (.5 + .5 * rise);
          final root = Offset(f * 9, 13 - 43 * f);
          c.save();
          c.translate(root.dx, root.dy);
          c.rotate(angle);
          final feather = Path()
            ..moveTo(-4, 0)
            ..cubicTo(13, -17, length * .53, 7, length, -9)
            ..quadraticBezierTo(length * .72, 10, length * .38, 12)
            ..quadraticBezierTo(12, 14, -4, 0)
            ..close();
          c.drawPath(feather, fill(Color.lerp(ink, pearl, .35 * f)!, .89));
          c.drawPath(feather, stroke(pearl, 2.6));
          if (q > 0) {
            final quill = Path()
              ..moveTo(0, 1)
              ..quadraticBezierTo(length * .47, 7, length * .85, -3);
            c.drawPath(quill, stroke(night, 2, .42));
          }
          c.restore();
        }
        final mantle = Path()
          ..moveTo(-2, 9)
          ..quadraticBezierTo(8, -39, 43, -45)
          ..quadraticBezierTo(34, 3, -2, 9)
          ..close();
        c.drawPath(mantle, fill(ink, .82));
        c.drawPath(mantle, stroke(pearl, 3));
        if (q > 0) flare(Offset(31, -25 - 21 * t), 10, turn);
        c.restore();
      }
      final crown = Offset(0, -112 - 31 * t);
      final halo = Rect.fromCenter(center: crown, width: 134, height: 29);
      c.drawOval(halo, stroke(ink, 10, .45));
      c.drawOval(halo, stroke(pearl, 4));
      flare(crown + Offset(67 * cos(turn), 14.5 * sin(turn)), 12, turn);
    case 'vero':
      // Four facets lock into place. A split blade leaves the face exposed.
      for (int i = 0; i < 4; i++) {
        final angle = pi / 4 + i * pi / 2 + wind * wind * .49;
        c.save();
        c.rotate(angle);
        final end = 155 - open * 41;
        final facet = Path()
          ..moveTo(end - 26, -32)
          ..lineTo(end + 10, 0)
          ..lineTo(end - 26, 32)
          ..lineTo(end - 6, 0)
          ..close();
        c.drawPath(facet, fill(ink, .8));
        c.drawPath(facet, stroke(pearl, 3));
        kite(Offset(end + 28, 0), 0, 26, 5, pearl);
        c.restore();
      }
      for (final side in [-1.0, 1.0]) {
        final offset = (144 - 37 * open + 8 * sin(t * tau)) * side;
        kite(Offset(offset, -15), -pi / 2, 132, 8, ink, .8);
        kite(Offset(offset, -15), -pi / 2, 115, 3, ivory);
        flare(Offset(offset, -83 + 136 * t), 13, turn);
      }
      final edge = Offset(0, -135 + open * 37);
      kite(edge, pi / 2, 51, 9, ivory);
      kite(edge, 0, 66, 4, pearl);
      if (q > 0) ring(99, -pi * .86, pi * .72, pearl, 3, .7);
    case 'sconosciuto':
      // Incomplete seals orbit a hand-drawn question mark.
      c.rotate(-.32 + t * .53);
      for (int i = 0; i < 3 + q; i++) {
        final a = i * tau / (3 + q) + turn;
        ring(rim + 29, a, .79 * open, ink, 5);
        kite(at(a, rim + 45), a + turn, 12, 7, pearl);
      }
      c.translate(0, -94 - 33 * crest);
      final mark = Path()
        ..moveTo(-28, -12)
        ..cubicTo(-34, -56, 46, -56, 27, -9)
        ..cubicTo(21, 5, 0, 2, 0, 21);
      c.drawPath(mark, stroke(night, 14));
      c.drawPath(mark, stroke(pearl, 8));
      flare(const Offset(0, 42), 11, turn);
  }
  c.restore();
}
