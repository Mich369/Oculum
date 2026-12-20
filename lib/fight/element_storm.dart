part of 'motion.dart';

// The stage supplies 100 local units per portrait radius. Keep the horizon
// upright for volcanoes, rain, wind and vertical light regardless of bearing.
void _stormFx(Canvas c, String id, double t, Color ink, int quality) {
  final n = [6, 12, 22][quality];
  final u = 1 - pow(1 - t, 3).toDouble();
  final flare = sin(pi * sqrt(t));
  const o = Offset.zero;
  final pen = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final brush = Paint();
  final pale = Color.lerp(ink, ivory, .74)!;
  void line(Offset a, Offset b, Color color, double width) => c.drawLine(
    a,
    b,
    pen
      ..color = color
      ..strokeWidth = width,
  );
  void arc(
    double angle,
    double width,
    double r,
    double dy,
    double squish, {
    Color? color,
    double weight = 4,
  }) => c.drawArc(
    Rect.fromCenter(
      center: Offset(0, dy),
      width: r * 2,
      height: squish * r * 2,
    ),
    angle,
    width,
    false,
    pen
      ..color = color ?? ink
      ..strokeWidth = weight,
  );
  void disk(Offset a, double r, Color color) =>
      c.drawCircle(a, r, brush..color = color);
  void path(Path p, Color col, double w) => c.drawPath(
    p,
    pen
      ..color = col
      ..strokeWidth = w,
  );
  void shard(
    Offset center,
    double length,
    double halfWidth,
    double angle,
    Color light,
    Color dark,
  ) {
    final d = Offset.fromDirection(angle, length),
        v = Offset.fromDirection(angle + pi / 2, halfWidth);
    for (final s in [-1, 1]) {
      final hull = Path()
        ..addPolygon([
          center + d,
          center + v * s.toDouble(),
          center - d * .45,
        ], true);
      c.drawPath(hull, brush..color = (s < 0 ? light : dark));
    }
  }

  void flame(Offset p, double h, double width, double drift, Color color) {
    final x = p.dx, y = p.dy;
    final body = Path()
      ..moveTo(x, y)
      ..cubicTo(
        x - width * 1.6,
        y - h * .33,
        x + drift - width * .6,
        y - h * .54,
        x + drift,
        y - h,
      )
      ..cubicTo(
        x + drift + width * .33,
        y - h * .56,
        x + width * 1.77,
        y - h * .35,
        x,
        y,
      )
      ..close();
    c.drawPath(body, brush..color = color);
  }

  switch (id) {
    case 'fuoco':
      // The ring itself is made from the same wet strokes as the charge.
      // Let the embers drift upward instead of placing a second flame icon
      // over the portrait.
      for (int i = 0; i < n; i++) {
        final a = i * 2.399 + t * .31;
        final rise = seed(i + 17);
        final stem = Offset.fromDirection(a, 91 + u * (34 + rise * 33));
        final base = stem + Offset(sin(i + t * 7) * 9, -rise * t * 69);
        final d = Offset(sin(a + t * 4) * 10, -6 - rise * 24);
        final tip = base + d * flare;
        final fleck = Path()
          ..moveTo(base.dx, base.dy)
          ..quadraticBezierTo(base.dx + 6, base.dy - 6, tip.dx, tip.dy)
          ..quadraticBezierTo(base.dx - 5, base.dy - 4, base.dx, base.dy);
        c.drawPath(
          fleck,
          brush..color = i % 3 == 0 ? pale : const Color(0xffff9a35),
        );
      }
      break;
    case 'gelo':
      for (int i = 0; i < 6; i++) {
        final dir = Offset.fromDirection(i * pi / 3 - pi / 2);
        final l = 75 + u * 100;
        final top = dir * l;
        shard(dir * (l * .62), l * .45, 14, dir.direction, pale, ink);
        for (final k in [-1, 1]) {
          for (int j = 1; j <= 2; j++) {
            final branch = top * (.42 + .18 * j);
            line(
              branch,
              branch +
                  Offset.fromDirection(dir.direction + .92 * k, 36 * flare),
              pale,
              5,
            );
          }
        }
      }
      c.drawPath(
        polygon(o, u * 93, 6, spin: pi * .5),
        pen
          ..color = ink
          ..strokeWidth = 4,
      );
      break;
    case 'fulmine':
      final tick = (t * 9).floor();
      for (int i = 0; i < (quality == 0 ? 2 : 5); i++) {
        final p = Path()..moveTo(0, 0);
        final a = i == 0 ? -pi / 2 : i * 1.257 + tick * .038;
        var v = o;
        for (int k = 1; k < 10; k++) {
          final q =
              Offset.fromDirection(
                a,
                k * (i == 0 ? 26 : 19) * unit(.33 + u * 2),
              ) +
              Offset.fromDirection(
                a + pi / 2,
                42 * (seed(k * 13 + i * 83 + tick) - .5),
              );
          if (k == 5 || k == 7) {
            final spur = Offset.fromDirection(a + .7, 42);
            line(v, v + spur, pale, 2);
          }
          p.lineTo(q.dx, q.dy);
          v = q;
        }
        final weight = i == 0 ? 1.0 : .63;
        if (quality > 0) path(p, alpha(ink, .15), 15 * weight);
        path(p, ink, 5 * weight);
        path(p, ivory, 2 * weight);
      }
      break;
    case 'acqua':
      for (int i = 0; i < 4; i++) {
        final v = (t + .24 * i) % 1;
        arc(
          v * 4 + i,
          pi * 1.63,
          60 + 102 * v,
          100 - 48 * v,
          .31,
          color: alpha(pale, 1 - v),
          weight: 6 - 4 * v,
        );
      }
      for (int i = 0; i < n; i++) {
        final v = seed(i), sign = i.isEven ? 1 : -1;
        final end = Offset(
          sign * (41 + 132 * u * v),
          69 - (55 + 170 * seed(i + 52)) * sin(pi * t),
        );
        final p = Path()
          ..moveTo(sign * 42, 72)
          ..quadraticBezierTo(sign * 93, 23, end.dx, end.dy);
        path(p, alpha(ink, .6), 3 + v * 6);
        disk(end, 3 + v * 7, pale);
        disk(end + const Offset(0, -14), 3, ink);
      }
      break;
    case 'vento':
      for (int i = 0; i < 7; i++) {
        final angle = t * pi * 2.8 + .76 * i;
        final radius = 55 + 15 * i + sin(angle) * 16;
        arc(
          angle,
          pi * 1.34,
          radius,
          94.0 - 32 * i,
          .28,
          weight: 7 - i * .59,
          color: i.isEven ? pale : ink,
        );
        line(
          Offset(cos(angle) * radius, 94 - 32 * i + sin(angle) * radius * .28),
          Offset(
            cos(angle) * radius + 27,
            90 - 32 * i + sin(angle) * radius * .28,
          ),
          ivory,
          2,
        );
      }
      break;
    case 'nuvola':
      for (int i = 0; i < n; i++) {
        final p = Offset(
          (seed(i) * 2 - 1) * 115 + t * 51,
          -74 - 52 * seed(i + 5) + sin(t * 5 + i) * 13,
        );
        disk(p, 18 + 24 * u, alpha(ink, .29));
        arc(i * 2.3, .85, 92 * flare, p.dy, .46, color: pale);
        final drop = Offset(p.dx, -61 + ((t + i / n) % 1) * 191);
        line(drop, drop + const Offset(-8, 24), pale, 3);
      }
      break;
    case 'terra':
      for (int i = -3; i <= 3; i++) {
        final x = i * 38.0;
        final k = unit(t * 4 - i.abs() * .35);
        final h = (66 + 87 * seed(i + 2)) * sin(pi * k * .76);
        final top = Offset(x, 104 - h + 65 * t * t);
        final end = Offset(x, 130 + 65 * t * t);
        final block = Path()
          ..addPolygon([
            end + const Offset(-18, 0),
            top + const Offset(-18, 3),
            top + const Offset(5, -18),
            top + const Offset(18, 4),
            end + const Offset(18, 0),
          ], true);
        c.drawPath(block, brush..color = const Color(0xff754122));
        path(block, ink, 3);
        line(top + const Offset(5, -18), end, pale, 3);
      }
      break;
    case 'roccia':
    case 'fango':
      for (int i = 0; i < n; i++) {
        final a = 2.399 * i, v = seed(i + 8);
        final p =
            Offset.fromDirection(a, 75 + 95 * u * v) + Offset(0, t * t * 117);
        final r = 6 + v * 22;
        if (id == 'fango') {
          disk(p, r * (1 - .5 * t), ink);
          disk(p + Offset(-r * .3, -r * .35), r * .24, pale);
          disk(p + Offset(-r * .52, r * 1.54), r * .38, ink);
        } else {
          final poly = polygon(p, r, 5, spin: t * 6 + i);
          c.drawPath(poly, brush..color = const Color(0xff51443c));
          path(poly, ink, 3);
          line(
            p + Offset(-r * .55, -r * .32),
            p + Offset(r * .32, -r * .7),
            pale,
            4,
          );
        }
      }
      break;
    case 'lava':
      for (int i = 0; i < 8; i++) {
        final p = Path()..moveTo(0, 0);
        for (int j = 1; j < 7; j++) {
          final v = Offset.fromDirection(
            i * pi / 4 + .34 * (seed(j + i * 32) - .5),
            j * 27 * u,
          );
          p.lineTo(v.dx, v.dy);
        }
        path(p, const Color(0xff621707), 17);
        path(p, ink, 9);
        path(p, const Color(0xffffdd71), 3);
      }
      for (int i = 0; i < n; i++) {
        final p = Offset(
          264 * (seed(i + 34) - .5) * u,
          83 - 170 * sin(pi * t) * seed(i + 45),
        );
        disk(p, 4 + seed(i) * 7, ink);
      }
      break;
    case 'cenere':
      for (int i = 0; i < 2 * n; i++) {
        final v = seed(i), drift = seed(i + 71);
        final p = Offset(
          190 * (v - .5) + sin(4 * t + i * .45) * 49,
          82 - 294 * ((t + drift) % 1),
        );
        if (i % 5 == 0) disk(p, 19 + 19 * t, alpha(ink, .15));
        shard(p, 9, 4, i + t * 9, i % 5 == 0 ? coral : pale, ink);
      }
      break;
    case 'demoniaco':
      for (int i = 0; i < 3; i++) {
        final spiral = Path();
        for (int j = 0; j <= 36; j++) {
          final q = j / 36, a = i * 2 * pi / 3 + q * 4.6 - t * 5;
          final v = Offset.fromDirection(a, (.4 + u * .6) * (28 + 135 * q));
          if (j == 0) {
            spiral.moveTo(v.dx, v.dy);
          } else {
            spiral.lineTo(v.dx, v.dy);
          }
        }
        path(spiral, const Color(0xff360719), 22);
        path(spiral, ink, 10);
        path(spiral, pale, 2);
      }
      break;
    case 'diabolico':
      for (final s in [-1.0, 1.0]) {
        final horn = Path()
          ..moveTo(s * 21, -38)
          ..quadraticBezierTo(s * 143, -61, s * 103, -183 * u)
          ..quadraticBezierTo(s * 76, -82, s * 39, -80)
          ..close();
        c.drawPath(horn, brush..color = const Color(0xff480819));
        path(horn, ink, 4);
        for (int i = 0; i < 4; i++) {
          flame(
            Offset(s * (41 + 19 * i), 80),
            flare * (77 + 19 * i),
            18,
            s * 24,
            ink,
          );
        }
      }
      c.drawPath(
        polygon(o, 111 * u, 3, spin: pi / 2),
        pen
          ..color = pale
          ..strokeWidth = 3,
      );
      break;
    case 'oscuro':
      for (int j = 0; j < 9; j++) {
        final v = j * pi * 2 / 9;
        final p = Offset.fromDirection(v, 144 - 105 * u);
        final q = Offset.fromDirection(v + .58, 184);
        final a = Offset.fromDirection(v - .73, 94);
        final wing = Path()
          ..moveTo(p.dx, p.dy)
          ..quadraticBezierTo(a.dx, a.dy, q.dx, q.dy)
          ..quadraticBezierTo(0, 0, p.dx, p.dy);
        c.drawPath(wing, brush..color = const Color(0xcc150c2f));
        path(wing, ink, 2.5);
      }
      break;
    case 'angelico':
      for (final s in [-1.0, 1.0]) {
        for (int j = 0; j < 9; j++) {
          final start = Offset(48 * s, (65 - 12 * j).toDouble());
          final tip = Offset(
            s * (128 + 57 * u - 6 * j),
            10 - 21 * j - 44 * flare,
          );
          final feather = Path()
            ..moveTo(start.dx, start.dy)
            ..quadraticBezierTo(tip.dx, tip.dy + 58, tip.dx, tip.dy)
            ..quadraticBezierTo(
              start.dx + 43 * s,
              start.dy - 53,
              start.dx,
              start.dy,
            );
          c.drawPath(feather, brush..color = alpha(ink, .67));
          path(feather, pale, 3);
        }
      }
      arc(0, pi * 2, 63, -112, .28, weight: 6, color: gold);
      break;
    case 'sacro':
      for (int j = 0; j < 12; j++) {
        final a = j * pi / 6;
        shard(
          Offset.fromDirection(a, 83),
          j % 3 == 0 ? 110 * u : 38 * u,
          j % 3 == 0 ? 14 : 7,
          a,
          pale,
          ink,
        );
      }
      arc(0, pi * 2, 122 * u, 0, 1);
      arc(pi * t, 5.6, 112 * u, 0, 1, color: ivory);
      line(const Offset(0, -214), const Offset(0, 90), alpha(ivory, flare), 4);
      break;
  }
}
