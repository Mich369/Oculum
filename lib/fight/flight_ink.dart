part of 'motion.dart';

/// Strokes and ribbons live in projectile coordinates. The final segment
/// always reaches the resolved contact point, including an off-axis miss.
extension _InkFlight on FlightPainter {
  void _windup(Canvas c, Offset a, double f, double r) {
    if (detail == Detail.light || f <= 0 || f > 21) return;
    final x = unit(f / 21), u = 1 - pow(1 - x, 3).toDouble();
    final ring = (1.68 - .71 * u) * r;
    final bright = Color.lerp(ink, ivory, .54)!;
    final power = unit(x * 5) * unit((1 - x) * 2.1);
    final turn = geo.bearing + (signature == 'cura' ? -1 : 1) * u * 1.14;
    c.save();
    c.translate(a.dx, a.dy);
    c.rotate(turn);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final n = signature == 'cura'
        ? 4
        : _cosmic.contains(signature)
        ? 8
        : _living.contains(signature)
        ? 5
        : 6;
    for (int j = 0; j < n; j++) {
      c.rotate(2 * pi / n);
      c.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: ring),
        .08,
        pi * 1.41 / n,
        false,
        pen
          ..color = alpha(ink, power)
          ..strokeWidth = r * .038,
      );
      final p = Offset(ring, 0);
      final path = Path()
        ..moveTo(p.dx + r * .24, 0)
        ..lineTo(p.dx, -.054 * r)
        ..lineTo(p.dx - r * .13, 0)
        ..lineTo(p.dx, .054 * r)
        ..close();
      c.drawPath(path, Paint()..color = alpha(bright, power));
      if (detail == Detail.full) {
        c.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: ring + r * .09),
          .17,
          pi * .96 / n,
          false,
          pen
            ..color = alpha(bright, power * .71)
            ..strokeWidth = 1.2,
        );
      }
    }
    c.restore();
  }

  void _throwInk(Canvas c, Offset a, Offset b, double raw, double r) {
    final d = b - a, span = d.distance;
    if (span < 4 || raw <= 0) return;
    final id = signature;
    final lightning = id == 'fulmine',
        water =
            id == 'acqua' || id == 'vento' || id == 'vapium' || id == 'nuvola';
    final flame = const {
      'fuoco',
      'lava',
      'solare',
      'demoniaco',
      'diabolico',
      'esplosivo',
    }.contains(id);
    final heal = id == 'cura';
    final pierce = const {
      'laser',
      'plasma',
      'energia',
      'tecnologia',
      'postea',
    }.contains(id);
    final moon = const {
      'oscuro',
      'lunare',
      'gravita',
      'vuoto',
      'oculum',
      'spazio',
    }.contains(id);
    final shot = beat.kind;
    final beam =
        shot == Strike.beam ||
        shot == Strike.open ||
        shot == Strike.eye ||
        pierce ||
        lightning;
    final speed = unit(raw);
    final head = lightning
        ? unit(speed * 1.26)
        : beam
        ? 1 - pow(1 - speed, 1.36).toDouble()
        : speed * (.65 + .35 * speed);
    final tail = beam ? 0.0 : max(0.0, head - (flame ? 0.53 : .82));
    final fade = unit((1.30 - raw) / .30);
    final drift = sin(pi * head);
    final width = min(r, span * .16);
    final lift = width * (d.dx < 0 ? 1 : -1);
    final l = head * span;
    final pieces = detail == Detail.light
        ? 12
        : detail == Detail.balanced
        ? 22
        : 34;
    final layers = detail == Detail.light
        ? 1
        : detail == Detail.balanced
        ? 2
        : 3;
    final glowColor = Color.lerp(ink, ivory, flame ? 0.42 : .65)!;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final brush = Paint();
    c.save();
    c.translate(a.dx, a.dy);
    c.rotate(d.direction);
    double bend(double z, int j) {
      final arc = sin(z * pi);
      final v = raw * 8;
      if (lightning) {
        final tick = (raw * 9).floor();
        return arc *
            width *
            ((seed((z * 48).round() + j * 79 + tick * 31) - .5) * .84 +
                sin(z * 15 + j) * .31);
      }
      if (heal) {
        return arc *
            (lift * 1.21 + width * .28 * sin(z * 9 - v + j * pi * .72));
      }
      if (water) return arc * width * sin(z * 9 - v + j * .77) * .65;
      if (flame) return arc * (lift * .63 + width * .17 * sin(z * 11 + v + j));
      if (beam) return arc * width * .16 * sin(29 * z - v + j * 2);
      if (moon) return arc * lift * (j == 2 ? -.82 : .72 + .18 * j);
      if (_steel.contains(id)) return arc * width * (j == 0 ? -.3 : j * .13);
      return arc * width * (.42 + .4 * j) * sin(6 * z + v * .45 + j * 2.39);
    }

    // The head is a meeting point, not just the end of a displaced sine wave.
    final tip = Offset(l, bend(head, 0));
    Offset at(double z, int j) {
      final mix = unit((head - z) * 8);
      return Offset(z * span, bend(z, 0) * (1 - mix) + bend(z, j) * mix);
    }

    final startX = span * tail;
    for (int j = layers - 1; j >= 0; j--) {
      final path = Path();
      for (int i = 0; i <= pieces; i++) {
        final z = tail + (head - tail) * i / pieces;
        final p = at(z, j);
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      if (j == 0) {
        stroke.shader = LinearGradient(
          colors: [
            alpha(ink, 0),
            alpha(ink, fade * .18),
            alpha(ink, fade * .58),
          ],
        ).createShader(Rect.fromLTRB(startX, 0, l, 1));
        c.drawPath(path, stroke..strokeWidth = width * (beam ? 0.37 : .25));
        stroke.shader = null;
      }
      final bounds = Rect.fromLTRB(startX, 0, l, 1);
      stroke.shader = LinearGradient(
        colors: [
          alpha(ink, 0),
          alpha(ink, fade * .82),
          alpha(j == 0 ? ivory : glowColor, fade),
        ],
      ).createShader(bounds);
      c.drawPath(
        path,
        stroke
          ..strokeWidth = max(
            1.0,
            width * (j == 0 ? (beam ? 0.086 : .064) : .029),
          ),
      );
      stroke.shader = null;
    }
    if (lightning) {
      for (int j = 0; j < layers * 4; j++) {
        final v = seed(j + 83) * head;
        final p = at(v, 0);
        final dir = Offset.fromDirection(
          (j.isEven ? 1 : -1) * (.5 + seed(j + 4)),
          width * (.3 + seed(j + 31)),
        );
        final mid = p + dir * .58 + Offset(-width * .12, 0);
        final end = p + dir;
        if (end.dx < l) {
          line(c, p, mid, alpha(ink, fade * .94), 2.1);
          line(c, mid, end, alpha(glowColor, fade), 1.25);
        }
      }
    }
    final instances = detail == Detail.full
        ? 24
        : detail == Detail.balanced
        ? 13
        : 5;
    for (int j = 0; j < instances; j++) {
      final v = (j / instances + 1 - raw * .78) % 1,
          z = head - (head - tail) * v;
      final n = seed(j + 5);
      final p = at(z, j % layers);
      final fall = width * sin(v * pi) * sin(j * 3.71 + raw * 4);
      final origin = p + Offset(0, fall * .55);
      final opacity = (1 - v) * fade;
      final warm = alpha(j % 4 == 0 ? ivory : ink, opacity);
      brush.color = warm;
      if (flame) {
        final end =
            origin + Offset(-width * (.24 + n * .83), lift * (.29 + v * .22));
        final ember = Path()
          ..moveTo(origin.dx, origin.dy)
          ..quadraticBezierTo(
            origin.dx - width * .41,
            origin.dy + sin(j) * width * .36,
            end.dx,
            end.dy,
          )
          ..quadraticBezierTo(
            origin.dx - width * .43,
            origin.dy + sin(j) * width * .16,
            origin.dx,
            origin.dy,
          );
        c.drawPath(ember, brush);
        c.drawCircle(end, width * (.018 + n * .033), brush);
      } else if (heal) {
        final size = width * (.04 + n * .068);
        line(
          c,
          origin - Offset(size, 0),
          origin + Offset(size, 0),
          warm,
          size * .53,
        );
        line(
          c,
          origin - Offset(0, size),
          origin + Offset(0, size),
          warm,
          size * .53,
        );
      } else if (water || id == 'sonoro' || id == 'slime' || id == 'acido') {
        final wave = id == 'sonoro' || beam && j % 6 == 0;
        c.drawOval(
          Rect.fromCenter(
            center: wave ? p : origin,
            width: width * (wave ? 0.32 : .12),
            height: width * (wave ? 1.44 : .12),
          ),
          stroke
            ..color = warm
            ..strokeWidth = 1.6,
        );
      } else if (_cosmic.contains(id)) {
        c.drawPath(
          polygon(origin, width * (.035 + .074 * n), 4, spin: raw * 4 + j),
          brush,
        );
      } else {
        line(
          c,
          origin,
          origin - Offset(width * (.12 + n * .25), fall * .09),
          warm,
          1.7,
        );
      }
    }
    glow(c, tip, r * (.66 + .48 * drift), ink, fade * .84);
    // A legible leading shape at the actual travel angle.
    c.translate(tip.dx, tip.dy);
    final dir = tip - at(max(0, head - .07), 0);
    c.rotate(dir.direction);
    final pigment = fightPigments[id];
    if (flame && pigment != null) {
      // Splay the paint away from the contact. No point of the hot
      // silhouette travels past the impact plane.
      for (int side = 0; side < (detail == Detail.full ? 3 : 2); side++) {
        final flick = sin(9 * raw + side * 2.4);
        final arc = (side == 0
            ? .0
            : side == 1
            ? -.39
            : .32);
        final scale = side == 0 ? .33 : .20;
        Offset at(double x, double y) => Offset(
          -width * max(.0, x * (1.39 + .38 * flick) + side * .074),
          width *
              (y * scale + x * arc + .17 * x * sin(3.7 * x - raw * 9 + side)),
        );
        final w = _Wash(
          c,
          at,
          brush,
          pigment,
          fade,
          side == 0 ? detail : Detail.balanced,
        );
        if (side == 0) {
          w.flame(.38 * flick, true);
        } else {
          w.tongue(.44 * flick, side.isEven);
        }
      }
    } else if (pigment != null && !beam && !moon) {
      final widthScale = water ? .26 : .21;
      Offset at(double x, double y) => Offset(
        -width * max(.0, x * .96),
        width * (y * widthScale + .19 * x * sin(raw * 7 + 3.1 * x)),
      );
      _Wash(c, at, brush, pigment, fade, detail).run(.21 * sin(raw * 6), true);
    } else if (moon) {
      c.drawCircle(
        Offset.zero,
        width * .28,
        brush..color = alpha(const Color(0xff14052d), fade),
      );
      c.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: width * .31),
        raw * 6,
        5.18,
        false,
        stroke
          ..color = alpha(ink, fade)
          ..strokeWidth = 3,
      );
    } else if (heal || water || _living.contains(id)) {
      for (int i = 0; i < 2; i++) {
        c.drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: width * (.48 + i * .16),
            height: width * (.22 + i * .1),
          ),
          stroke
            ..color = alpha(glowColor, fade)
            ..strokeWidth = 1.7,
        );
        c.rotate(pi / 2);
      }
    } else if (!beam) {
      c.drawPath(
        polygon(Offset.zero, width * .23, 4, spin: raw * 6),
        stroke
          ..color = alpha(glowColor, fade)
          ..strokeWidth = 2,
      );
    }
    c.drawCircle(
      Offset.zero,
      width * (moon ? 0.052 : .109),
      brush..color = alpha(ivory, fade),
    );
    c.restore();
  }

  void _guardFiligree(
    Canvas c,
    Offset b,
    double radius,
    double phase,
    Ward w,
    double power,
  ) {
    if (detail == Detail.light || phase <= 0 || phase >= 1) return;
    final color = w.purple ? purple : cyan;
    final fade = unit((1 - phase) * 1.6) * unit(phase * 12);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    if (!w.broken || phase < .44) {
      c.save();
      c.translate(b.dx, b.dy);
      c.rotate(geo.bearing + pi);
      c.clipPath(
        Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: radius)),
      );
      if (w.purple) {
        for (int k = 0; k < 2; k++) {
          final a = phase * (k == 0 ? 1 : -1) * .86;
          final d = radius * (.86 + k * .1);
          c.drawPath(
            polygon(Offset.zero, d, 8, spin: a),
            p..color = alpha(color, fade * .97),
          );
          for (int i = 0; i < 8; i++) {
            final point = Offset.fromDirection(a + i * pi / 4, d);
            c.drawPath(
              polygon(point, radius * .048, 4, spin: a),
              Paint()..color = alpha(ivory, fade),
            );
          }
        }
      } else {
        final cell = radius * .267;
        for (int row = -3; row <= 3; row++) {
          for (int col = 0; col < 3; col++) {
            final v = Offset(
              radius - col * cell * 1.5,
              (row + (col % 2) * .5) * cell * sqrt(3),
            );
            final x = unit(
              1.0 -
                  (phase * 2.8 - (v - Offset(radius, 0)).distance / radius)
                      .abs(),
            );
            if (x > 0) {
              c.drawPath(
                polygon(v, cell, 6, spin: 0),
                p..color = alpha(ivory, x * fade * .87),
              );
            }
          }
        }
      }
      c.restore();
    }
    final crest = geo.surface + (b - geo.b);
    final tangent = Offset(-geo.normal.dy, geo.normal.dx);
    final length = radius * (.52 + power * .77) * sin(pi * unit(phase * 1.6));
    for (final dir in [-1, 1]) {
      final end = crest + tangent * (length * dir);
      line(c, crest, end, alpha(color, fade * .44), 5);
      line(c, crest, end, alpha(ivory, fade), 1.6);
    }
    if (!w.broken && phase > .2) {
      for (final i in [-1, 1]) {
        final s = unit((phase - .2) * 1.25);
        final a = geo.bearing + pi;
        final d = radius * (1 + .58 * s);
        c.drawArc(
          Rect.fromCircle(center: b, radius: d),
          a + i * s * .7,
          i * (.36 + .56 * s),
          false,
          p
            ..color = alpha(color, (1 - s) * .95)
            ..strokeWidth = 2.3,
        );
      }
    }
  }
}
