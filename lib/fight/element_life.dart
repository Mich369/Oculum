part of 'motion.dart';

/// Local impact space. The caller handles blend, opacity and token scale.
/// No asset work, animation controllers, random streams or offscreen passes.
void lifeFx(Canvas c, String id, double t, Color ink, int quality) {
  const tau = pi * 2;
  const white = Color(0xfffaffed), dark = Color(0xff1a0b22);
  final q = quality.clamp(0, 2);
  final burst = 1 - (1 - t) * (1 - t) * (1 - t);
  final pulse = sin(pi * t);
  final bright = Color.lerp(ink, white, .7)!;
  final shade = Color.lerp(dark, ink, .18)!;
  final fill = Paint();
  final pen = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  double phase(double start, [double span = .5]) => unit((t - start) / span);
  Offset at(double a, double r) => Offset.fromDirection(a, r);
  Paint stroke(Color color, [double width = 4]) => pen
    ..color = color
    ..strokeWidth = width;
  void dot(Offset p, double r, Color color) {
    if (r > .01) c.drawCircle(p, r, fill..color = color);
  }

  void mark(Path path, Color color, [Color? rim, double width = 3]) {
    c.drawPath(path, fill..color = color);
    if (rim != null) c.drawPath(path, stroke(rim, width));
  }

  // An asymmetric ink stroke with a curved midrib, from stem to tip.
  void leaf(
    Offset stem,
    double angle,
    double length,
    double width,
    Color color, {
    Color? vein,
  }) {
    if (length < 1) return;
    final tip = stem + at(angle, length);
    final mid = stem + at(angle, length * .53);
    final bend = at(angle + pi / 2, width);
    final a = mid + bend, b = mid - bend * .62;
    mark(
      Path()
        ..moveTo(stem.dx, stem.dy)
        ..quadraticBezierTo(a.dx, a.dy, tip.dx, tip.dy)
        ..quadraticBezierTo(b.dx, b.dy, stem.dx, stem.dy)
        ..close(),
      color,
    );
    if (vein != null && q > 0) {
      final end = Offset.lerp(stem, tip, .8)!;
      final center = mid + bend * .25;
      c.drawPath(
        Path()
          ..moveTo(stem.dx, stem.dy)
          ..quadraticBezierTo(center.dx, center.dy, end.dx, end.dy),
        stroke(vein, 2),
      );
    }
  }

  void glint(Offset p, double r, Color color) {
    if (r < 1) return;
    mark(
      Path()
        ..moveTo(p.dx, p.dy - r)
        ..quadraticBezierTo(p.dx, p.dy, p.dx + r * .7, p.dy)
        ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy + r)
        ..quadraticBezierTo(p.dx, p.dy, p.dx - r * .7, p.dy)
        ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy - r),
      color,
    );
  }

  void bubble(Offset p, double r, Color color) {
    if (r < 1) return;
    dot(p, r, alpha(color, .44));
    c.drawCircle(p, r, stroke(color, 3));
    dot(p + Offset(-r * .33, -r * .39), r * .22, white);
  }

  c.save();
  switch (id) {
    case 'cura':
      const green = Color(0xff32ff78), lime = Color(0xffcdff83);
      const fern = Color(0xff087641);
      // The laurels climb either flank. Keep the centre clear until the
      // main cross rises, and give the smaller crosses separate lanes.
      for (final side in [-1.0, 1.0]) {
        c.save();
        c.scale(side, 1);
        final radius = 105 + pulse * 8;
        final arc = Rect.fromCircle(center: Offset.zero, radius: radius);
        final climb = .63 - 1.85 * burst;
        c.drawArc(arc, .63, climb - .63, false, stroke(fern, 7));
        c.drawArc(arc, .63, climb - .63, false, stroke(green, 3));
        glint(at(climb, radius), pulse * 18, white);
        for (int i = 0; i < 4 + q; i++) {
          final a = .55 - i * .31;
          final growth = unit((a - climb) * 3);
          final stem = at(a, radius);
          final dir = a - .78 - .16 * sin(7 * t + i);
          leaf(stem, dir, 44 * growth, 28 * growth, fern);
          leaf(
            stem,
            dir - .07,
            42 * growth,
            21 * growth,
            i.isEven ? green : lime,
            vein: white,
          );
          if (q > 0) leaf(stem, a - 2, 28 * growth, 11 * growth, green);
        }
        for (int i = 0; i < 2 + q; i++) {
          final u = phase(i * .055, .85);
          final p = Offset(
            124 + 42 * sin(u * pi + i * .57),
            47 - 137 * u - i * 19,
          );
          leaf(p, -2 + i + t * 5, 16, 11, i.isEven ? lime : white);
          if (q == 2) glint(p + const Offset(-19, -10), 8 * sin(u * pi), lime);
        }
        c.restore();
      }
      for (int i = 0; i < (q == 2 ? 5 : 3); i++) {
        final central = i == 0, outer = i > 2;
        final u = phase(central ? 0 : (outer ? .17 : .04) + .05 * (i % 2), .73);
        if (u == 0) continue;
        final x = central
            ? 0.0
            : (i.isEven ? 1 : -1) * ((outer ? 155 : 87) + 10 * sin(pi * u));
        final p = Offset(
          x,
          central ? -48 - 90 * u : (outer ? 12 : 54) - 108 * u,
        );
        final r =
            (central
                ? 27.0
                : outer
                ? 11.0
                : 15.0) *
            (1 + sin(u * pi) * .23) *
            unit(u * 7);
        final cross = Path()
          ..moveTo(p.dx - r, p.dy)
          ..lineTo(p.dx + r, p.dy)
          ..moveTo(p.dx, p.dy - r)
          ..lineTo(p.dx, p.dy + r);
        if (q > 0) c.drawPath(cross, stroke(alpha(green, .21), r * 1.24));
        c.drawPath(cross, stroke(fern, r * .86));
        c.drawPath(cross, stroke(green, r * .68));
        c.drawPath(cross, stroke(white, r * .29));
        if (central) {
          for (int k = 0; k < 4; k++) {
            final a = pi * (.25 + .5 * k);
            leaf(p + at(a, r * .73), a, r * .76, r * .29, lime);
          }
          glint(p + Offset(r * .83, -r * .34), r * .68, white);
        }
      }
    case 'natura':
      // Vines lash out in a spiral. Five notched petals unfold from each
      // bud before the wind carries individual petals away.
      final n = 3 + q;
      const jade = Color(0xff178654), rose = Color(0xffee527c);
      final petal = Path()
        ..moveTo(0, 0)
        ..cubicTo(-24, -15, -13, -40, 0, -29)
        ..cubicTo(16, -43, 19, -11, 0, 0)
        ..close();
      for (int i = 0; i < n; i++) {
        final a = tau * i / n - 2.45 + .8 * burst;
        final bud = at(
          a,
          85 + (i.isEven ? 54 : 39) * burst + 7 * sin(i + t * 5),
        );
        final base = at(a - 1.16, 98);
        final elbow = at(a - .52, 155);
        final vine = Path()
          ..moveTo(base.dx, base.dy)
          ..quadraticBezierTo(elbow.dx, elbow.dy, bud.dx, bud.dy);
        c.drawPath(vine, stroke(jade, 9));
        c.drawPath(vine, stroke(ink, 3));
        final knot = (base + elbow * 2 + bud) * .25;
        leaf(knot, a - .32, 54 * burst, 27, jade, vein: bright);
        leaf(knot, a - .08, 42 * burst, 18, ink, vein: bright);
        leaf(bud, a + 1.4, 55, 24, ink, vein: bright);
        final open = phase(i.isEven ? 0 : .15, .3);
        if (open == 0) continue;
        c.save();
        c.translate(bud.dx, bud.dy);
        c.rotate(a + .5 * open);
        c.scale(open * (i.isEven ? 1 : .75));
        for (int j = 0; j < 5; j++) {
          c.rotate(tau / 5);
          mark(
            petal,
            j.isEven ? const Color(0xffffb1c7) : const Color(0xffffd6bc),
            rose,
            2,
          );
          leaf(Offset.zero, -pi / 2, 23, 8, rose);
        }
        dot(Offset.zero, 8, gold);
        glint(Offset.zero, 13, white);
        c.restore();
        for (int j = 0; j < q; j++) {
          final u = phase(.22 + j * .16, .6);
          final p = at(a + u * .72, 131 + 44 * u);
          leaf(p, a + u * 6, 21 * u, 17 * u, j.isEven ? rose : white);
          glint(p + at(a, 13), 12 * sin(u * pi), gold);
        }
      }
    case 'pianta':
      // Pitcher jaws snap shut, then flare back open on thorny stems.
      for (final side in [-1.0, 1.0]) {
        c.save();
        c.scale(side, 1);
        c.translate(104 + 24 * sin(t * pi * 2), 0);
        c.drawPath(
          Path()
            ..moveTo(-78, 140)
            ..cubicTo(69, 150, 67, 20, 0, 0),
          stroke(ink, 9),
        );
        for (int i = 0; i < 2 + q; i++) {
          leaf(
            Offset(25 + 9 * sin(i.toDouble()), 42.0 + i * 20),
            i.isEven ? -.7 : 2.6,
            48 * burst,
            25,
            ink,
            vein: bright,
          );
        }
        for (final jaw in [-1.0, 1.0]) {
          c.save();
          c.scale(1, jaw);
          c.rotate(.15 + .85 * (1 - phase(.15, .26) + .5 * phase(.47, .4)));
          mark(
            Path()
              ..moveTo(13, 0)
              ..quadraticBezierTo(-5, 65, -62, 18)
              ..quadraticBezierTo(-28, 22, 13, 0)
              ..close(),
            ink,
            bright,
          );
          for (int i = 0; i < 3; i++) {
            leaf(Offset(-12.0 - i * 14, 11.0 + i * 4), -2, 14, 9, white);
          }
          c.restore();
        }
        c.restore();
      }
    case 'radice':
      final count = 4 + q * 2;
      for (int i = 0; i < count; i++) {
        final a = tau * i / count + .33;
        var p = at(a, 72);
        for (int j = 0; j < 6; j++) {
          final u = phase(j * .085 + seed(i) * .13, .18);
          if (u == 0) break;
          final dir = a + (j.isEven ? 1 : -1) * (.33 + .47 * seed(i * 6 + j));
          final next = p + at(dir, 23 * u);
          c.drawLine(p, next, stroke(shade, 19 - 2.8 * j));
          c.drawLine(p, next, stroke(ink, 10 - 1.5 * j));
          if (j.isOdd) leaf(p, dir + 1.47, 32 * u, 11, bright);
          p = next;
        }
      }
    case 'veleno':
      for (int i = 0; i < 4 + 4 * q; i++) {
        final u = phase(seed(i) * .26, .85);
        final p = Offset(
          (i.isEven ? 1 : -1) * (88 + 24 * sin(7 * u + i)),
          113 - u * (166 + 81 * seed(i + 10)),
        );
        bubble(p, (8 + 14 * seed(i)) * sin(pi * u), ink);
      }
      c.translate(0, -61 - 64 * burst);
      c.rotate(.17 * sin(t * 7));
      mark(
        Path()
          ..moveTo(-18, 30)
          ..lineTo(-18, 14)
          ..cubicTo(-52, 5, -38, -41, 0, -39)
          ..cubicTo(38, -41, 52, 5, 18, 14)
          ..lineTo(18, 30)
          ..close(),
        ink,
        bright,
        4,
      );
      for (final side in [-1.0, 1.0]) {
        dot(Offset(side * 14, -6), 10, shade);
        leaf(Offset(side * 3, -9), side > 0 ? -.57 : pi + .57, 27, 11, shade);
        dot(Offset(side * 14, -5), 4 * pulse, bright);
        c.drawLine(Offset(side * 6, 21), Offset(side * 6, 30), stroke(shade));
      }
      mark(polygon(const Offset(0, 9), 6, 3), shade);
    case 'acido':
      final count = 7 + q * 3;
      for (int i = 0; i < count; i++) {
        final a = tau * i / count;
        final p = at(a, 89 + pulse * 27);
        final fall = (18 + 57 * seed(i)) * phase(.13, .84);
        final end = p + Offset(8 * sin(5 * t + i), fall);
        c.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: p.distance),
          a - .04,
          tau / count * .86,
          false,
          stroke(ink, 9),
        );
        leaf(p, (end - p).direction, (end - p).distance, 15, bright);
        dot(end, 7 + 4 * pulse, ink);
        if (q > 0) bubble(at(a + .22, 103 + burst * 78), 9 * pulse, bright);
      }
    case 'sangue':
      final count = 7 + q * 5;
      for (int i = 0; i < count; i++) {
        final a = tau * i / count + seed(i) * .26;
        final p =
            at(a, 64 + burst * (55 + 57 * seed(i))) + Offset(0, 25 * t * t);
        final base = at(a - .18, 61 + t * 36);
        final mid = at(a - .26, 127);
        mark(
          Path()
            ..moveTo(base.dx, base.dy)
            ..quadraticBezierTo(mid.dx, mid.dy, p.dx, p.dy)
            ..quadraticBezierTo(mid.dx + 15, mid.dy - 17, base.dx, base.dy),
          i.isEven ? ink : const Color(0xffae0930),
        );
        dot(p, 5 + 6 * seed(i + 2), ink);
        if (q > 0) dot(p + at(a + .4, 14), 3, bright);
      }
    case 'osso':
      final count = 6 + q * 2;
      for (int i = 0; i < count; i++) {
        c.save();
        c.rotate(i * tau / count + .54 * (1 - burst));
        c.translate(0, 76 + 28 * burst);
        final length = (42 + 40 * seed(i)) * phase(i.isEven ? 0 : .12, .36);
        if (length > 2) {
          mark(
            Path()
              ..moveTo(-11, 0)
              ..lineTo(-6, length * .7)
              ..lineTo(0, length)
              ..lineTo(10, length * .6)
              ..lineTo(13, 0)
              ..close(),
            bright,
            shade,
          );
          for (final side in [-1.0, 1.0]) {
            dot(Offset(9 * side, 0), 12, shade);
            dot(Offset(9 * side, 0), 9, bright);
          }
          leaf(const Offset(5, 8), pi / 2, length * .6, 7, ink);
        }
        c.restore();
      }
    case 'corrotto':
      final count = 4 + q * 2;
      for (int i = 0; i < count; i++) {
        c.save();
        c.rotate(i * tau / count - .46 * t);
        final bend = 44 * sin(i * 3 + 8 * t);
        final reach = 97 + 90 * burst;
        mark(
          Path()
            ..moveTo(-33, 75)
            ..cubicTo(48, 96, bend - 69, 147, bend, reach)
            ..cubicTo(bend - 30, 123, 86, 87, -33, 75),
          shade,
          ink,
          4,
        );
        final blink = 1 - pow(sin(i + 5 * t), 12).toDouble();
        leaf(const Offset(-15, 103), 0, 37, 25 * blink, bright);
        dot(const Offset(4, 104), 7 * blink, dark);
        c.restore();
      }
    case 'nonmorto':
      final count = 3 + q;
      for (int i = 0; i < count; i++) {
        c.save();
        final angle = tau * i / count + .6 * burst;
        final p = at(angle, 105 + 24 * pulse);
        c.translate(p.dx, p.dy + 24 - 68 * t);
        c.rotate(sin(angle + t * 5) * .37);
        final wave = 27 * sin(t * 8 + i);
        mark(
          Path()
            ..moveTo(-21, 0)
            ..cubicTo(-26, -45, 29, -41, 21, 0)
            ..quadraticBezierTo(12, 31, wave, 57)
            ..lineTo(0, 32)
            ..lineTo(-22, 50)
            ..close(),
          alpha(ink, .68),
          bright,
        );
        for (final side in [-1.0, 1.0]) {
          leaf(Offset(8 * side, -12), pi / 2, 17, 10, dark);
        }
        leaf(const Offset(0, 7), pi / 2, 17 + 10 * pulse, 13, shade);
        if (q > 0) leaf(const Offset(-17, -8), -1.13, 23, 7, bright);
        c.restore();
      }
    case 'necrotico':
      for (int i = 0; i < 3; i++) {
        c.save();
        c.rotate(i * tau / 3 - 1.94 * burst);
        final r = 138 - 44 * burst;
        mark(
          Path()
            ..moveTo(-108, r - 54)
            ..quadraticBezierTo(0, r + 83, 133, r - 72)
            ..quadraticBezierTo(-13, r + 4, -108, r - 54),
          shade,
          ink,
          4,
        );
        for (int j = 0; j < 4 + q * 3; j++) {
          final a = seed(i * 10 + j) - .55;
          final p = at(a + pi / 2, 188 - 117 * burst + j * 2);
          mark(
            polygon(p, 10 - 7 * t, 3, spin: a + t * 6),
            j.isEven ? bright : ink,
          );
        }
        c.restore();
      }
    case 'benedizione':
      c.drawOval(
        Rect.fromCenter(
          center: Offset(0, -102 - 27 * burst),
          width: 118,
          height: 24 + 14 * pulse,
        ),
        stroke(bright, 6),
      );
      for (final side in [-1.0, 1.0]) {
        for (int i = 0; i < 5 + q; i++) {
          final a = -.2 - burst * .72 + .24 * i;
          final p = Offset(side * 73, 11 + i * 6.0);
          leaf(
            p,
            side > 0 ? a : pi - a,
            111 - i * 9.0,
            24,
            i.isEven ? bright : ink,
            vein: white,
          );
        }
      }
      glint(Offset(0, -158 + 98 * burst), 47 + 14 * pulse, white);
    case 'maledizione':
      final count = 10 + q * 4;
      for (int i = 0; i < count; i++) {
        c.save();
        c.rotate(i * tau / count + .69 * burst);
        c.translate(0, 154 - 58 * burst);
        final link = Rect.fromCenter(
          center: Offset.zero,
          width: 94 - 12.0 * q,
          height: i.isEven ? 22 : 11,
        );
        c.drawOval(link, stroke(dark, 10));
        c.drawOval(link, stroke(ink, 4));
        c.restore();
      }
      final sigil = Path();
      for (int j = 0; j < 5; j++) {
        final p = at(pi / 2 + 2 * tau * j / 5, 88 + 34 * (1 - burst));
        if (j == 0) {
          sigil.moveTo(p.dx, p.dy);
        } else {
          sigil.lineTo(p.dx, p.dy);
        }
      }
      sigil.close();
      c.drawPath(sigil, stroke(alpha(shade, .85), 8));
      c.drawPath(sigil, stroke(bright, 3));
    case 'bestiale':
      c.rotate(-.8);
      for (int i = -1; i <= 1; i++) {
        final u = phase((i + 1) * .085, .35);
        if (u <= 0) continue;
        c.save();
        c.translate(0, i * 38.0);
        final x = -148 + 308 * u;
        final start = -151 + 169 * phase(.53, .47);
        final slash = Path()
          ..moveTo(start, 0)
          ..quadraticBezierTo((x + start) / 2, -46, x, 12)
          ..quadraticBezierTo((x + start) / 2, -8, start, 0)
          ..close();
        mark(slash, shade, ink, 5);
        leaf(Offset(start, 0), -.06, x - start, -18, bright);
        glint(Offset(x, 12), 21 * sin(u * pi), white);
        for (int k = 0; k < q * 2; k++) {
          final a = seed(k + i) * 2 - 1;
          leaf(Offset(x - 9, 7), a, 34 * pulse, 7, ink);
        }
        c.restore();
      }
    case 'slime':
      final count = 5 + q * 2;
      for (int i = 0; i < count; i++) {
        c.save();
        c.rotate(i * tau / count + .15 * sin(6 * t));
        final wobble = sin(13 * t + i) * (1 - t);
        final stretch = 1 + .26 * wobble;
        c.translate(0, 82 + 43 * burst + 20 * wobble);
        c.scale(stretch, 1 / stretch);
        mark(
          Path()
            ..moveTo(-34, 3)
            ..cubicTo(-42, -26, 7, -47, 19, -20)
            ..cubicTo(29, -6, 60, 9, 19, 20)
            ..cubicTo(-1, 21, -32, 36, -34, 3),
          alpha(ink, .72),
          bright,
          4,
        );
        leaf(const Offset(-23, -8), -.67, 22, 12, white);
        if (q > 0) bubble(Offset(9, 35 + 8 * pulse), 9, bright);
        c.restore();
      }
  }
  c.restore();
}
