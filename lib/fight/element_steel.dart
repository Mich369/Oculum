part of 'motion.dart';

/// Vector impacts in token coordinates. +X is the incoming strike direction.
/// Each shape is derived from the animation clock, including secondary sparks.
/// No independent tickers, image caches, filters or offscreen layers.
void steelFx(Canvas c, String id, double t, Color ink, int quality) {
  final q = quality.clamp(0, 2);
  final hot = ivory.withValues(alpha: ink.a);
  final bright = Color.lerp(ink, hot, .63)!;
  final soot = const Color(0xff17121f).withValues(alpha: ink.a);
  final copper = Color.lerp(ink, gold.withValues(alpha: ink.a), .7)!;
  final outline = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;
  final solid = Paint();
  Color shade(Color color, double opacity) =>
      color.withValues(alpha: color.a * unit(opacity));
  Paint pen(Color color, double width, [double opacity = 1]) => outline
    ..strokeWidth = width
    ..color = shade(color, opacity);
  void fill(Path path, Color color, [double opacity = 1]) =>
      c.drawPath(path, solid..color = shade(color, opacity));
  Offset at(double a, double r) => Offset.fromDirection(a, r);
  double phase(double start, double span) => unit((t - start) / span);
  double release(double x) => 1 - (1 - x) * (1 - x) * (1 - x);
  final burst = release(t);
  final strike = release(phase(0, .54));
  final recoil = sin(pi * phase(0, .45));
  final tail = 1 - t;
  const origin = Offset.zero;
  void sector(
    double r,
    double angle,
    double span,
    Color color,
    double width, [
    double opacity = 1,
  ]) {
    c.drawArc(
      Rect.fromCircle(center: origin, radius: r),
      angle,
      span,
      false,
      pen(color, width, opacity),
    );
  }

  // One soft brush per impact, shared by every spark and moving highlight.
  // Light quality keeps just the hard ink silhouettes.
  late final light = Paint()
    ..blendMode = BlendMode.plus
    ..shader = RadialGradient(
      colors: [
        shade(hot, .94),
        shade(ink, .52),
        shade(ink, .16),
        shade(ink, 0),
      ],
      stops: const [0, .16, .51, 1],
    ).createShader(const Rect.fromLTRB(-1, -1, 1, 1));
  void spot(Offset p, double rx, double ry, [double angle = 0]) {
    if (q == 0 || rx < 1 || ry < 1) return;
    c.save();
    c.translate(p.dx, p.dy);
    if (angle != 0) c.rotate(angle);
    c.scale(rx, ry);
    c.drawCircle(origin, 1, light);
    c.restore();
  }

  // An asymmetric ink nib. Splitting the face keeps the cutting edge visible
  // on both a pale character portrait and dark team backgrounds.
  void point(
    Offset base,
    Offset tip,
    double halfWidth,
    Color color, {
    double opacity = 1,
    bool bevel = false,
  }) {
    final delta = tip - base;
    if (delta.distanceSquared < 1 || halfWidth < .2) return;
    final n = Offset(-delta.dy, delta.dx) * (halfWidth / delta.distance);
    final ridge = base + delta * .28;
    fill(
      Path()..addPolygon([base, ridge + n, tip, ridge - n], true),
      color,
      opacity,
    );
    if (bevel) {
      fill(
        Path()..addPolygon([base, ridge - n, tip], true),
        hot,
        opacity * .83,
      );
    }
  }

  // Ballistic flecks spread in an adjustable cone, with staggered starts.
  void sparks(
    double direction,
    double spread,
    int amount, {
    double gravity = 0,
    double base = 26,
    Color? color,
  }) {
    for (var i = 0; i < amount; i++) {
      final life = phase(seed(i + 9) * .15, .84);
      if (life <= 0 || life >= 1) continue;
      final a = direction + spread * (seed(i + 43) - .5);
      final radius =
          base + (177 - base) * (.44 + .56 * seed(i + 6)) * release(life);
      final p = at(a, radius) + Offset(0, gravity * life * life);
      final streak = at(a, (8 + 32 * seed(i + 3)) * (1 - life));
      if (q == 2 && i % 4 == 0) spot(p, 24 * (1 - life), 9 * (1 - life), a);
      point(
        p - streak,
        p,
        (1 - life) * 3.2,
        i % 3 == 0 ? hot : color ?? bright,
      );
    }
  }

  void fracture(double a, double length, int index, double growth) {
    final path = Path();
    final turn = seed(index + 21) > .5 ? 1.0 : -1.0;
    for (var i = 0; i <= 5; i++) {
      final d = min(i / 5, growth);
      final v =
          at(a, length * d) +
          at(a + pi / 2, turn * length * .077 * sin(d * 14) * min(1.0, d * 4));
      if (i == 0) {
        path.moveTo(v.dx, v.dy);
      } else {
        path.lineTo(v.dx, v.dy);
      }
      if (d >= growth) break;
    }
    if (q > 0) c.drawPath(path, pen(soot, 8, .74));
    c.drawPath(path, pen(ink, 4.4));
    if (q == 2) c.drawPath(path, pen(hot, 1.6));
  }

  switch (id) {
    case 'fisico':
      // Compressed contact, followed by an uneven crown of dry brush marks.
      for (var i = 0; i < 7 + q * 2; i++) {
        final a = i * 2.39996 + .3;
        final r = 78 + strike * (40 + 85 * seed(i + 24));
        final d = 14 + burst * 87;
        point(
          at(a - .12, d),
          at(a, r),
          (6 + seed(i) * 13) * (1 - t * .76),
          i.isEven ? ink : bright,
          bevel: q > 0 && i.isEven,
        );
        if (q > 0) {
          spot(at(a, d + 7), 25 * tail, 13 * tail, a);
          point(at(a - .21, d - 4), at(a - .09, r - 14), 3.7 * tail, bright);
        }
        if (q == 2) sector(d + 7, a, .31, hot, 3);
      }
      for (final sign in [-1, 1]) {
        sector(72 + burst * 90, sign * 1.38 - .63, 1.23, ink, 5 + 5 * recoil);
      }
      sparks(0, 2 * pi, 4 + q * 5);
    case 'taglio':
      // Swept blade and delayed returning cut, with different curvature.
      for (var i = 0; i < 2; i++) {
        final v = phase(i * .185, .74);
        if (v == 0 || v >= 1) continue;
        final head = release(unit(v * 2.25));
        final root = unit((v - .12) / .88);
        final length = head - root;
        final x0 = -166 + 332 * root, x1 = -166 + 332 * head;
        double edge(double x) => x * x * .0025 - 30;
        final y0 = edge(x0), y1 = edge(x1);
        final mid = (x0 + x1) / 2;
        final bend = x0 * x1 * .0025 - 30;
        c.save();
        c.rotate(i == 0 ? -.79 : .92);
        final cut = Path()
          ..moveTo(x0, y0)
          ..quadraticBezierTo(mid, bend - 5 * length, x1, y1)
          ..quadraticBezierTo(mid, bend + 43 * length, x0, y0)
          ..close();
        if (q > 0) {
          c.drawPath(cut, pen(ink, 16 * length, .24));
          spot(Offset(x1, y1), 79 * length, 24 * length, x1 * .005);
        }
        fill(cut, ink);
        c.drawPath(
          Path()
            ..moveTo(x0, y0)
            ..quadraticBezierTo(mid, bend, x1, y1),
          pen(hot, 4.8 * length + 1),
        );
        if (q > 0) {
          c.drawPath(
            Path()
              ..moveTo(x0 + 6, y0 + 12)
              ..quadraticBezierTo(mid, bend + 62 * length, x1 - 10, y1),
            pen(bright, 2.4, .74),
          );
        }
        c.restore();
      }
      sparks(-.8, 1.3, 4 + q * 5, base: 87);
    case 'perforante':
      // Piercing pressure cones detach from the needle in sequence.
      for (var i = 0; i < 2 + q; i++) {
        final v = phase(.11 * i, .65);
        if (v <= 0 || v >= 1) continue;
        final center = Offset(-54 + 190 * release(v), 0);
        final ellipse = Rect.fromCenter(
          center: center,
          width: 21 + v * 45,
          height: 44 + 204 * v,
        );
        c.drawArc(
          ellipse,
          .38,
          pi * 1.75,
          false,
          pen(i.isEven ? ink : bright, 6 - 3 * v, 1 - v),
        );
      }
      final x = -150 + 344 * burst;
      final head = Offset(30 + 167 * strike, 0);
      spot(head - Offset(35 * tail, 0), 94 * tail, 38 * tail);
      spot(origin, 151 * tail, 15 * tail);
      point(Offset(x, 0), head, 15 * tail, ink, bevel: true);
      for (final side in [-1, 1]) {
        final p = head + Offset(-63 * tail, side * 27 * tail);
        c.drawLine(p, head, pen(hot, 4 * tail + 1));
      }
      sparks(0, .82, 4 + q * 4);
    case 'contundente':
      // Broad descending weight, buckled floor, debris falling back down.
      const ground = Offset(0, 47);
      final oval = Rect.fromCenter(
        center: ground,
        width: 72 + 305 * burst,
        height: 23 + 90 * burst,
      );
      spot(ground, 170 * tail, 48 * tail);
      c.drawOval(oval, pen(ink, 8 - 4 * t));
      if (q > 0) c.drawArc(oval.inflate(10), .35, 2.28, false, pen(bright, 3));
      c.save();
      c.translate(0, 47);
      for (var i = 0; i < 5; i++) {
        fracture(i * .68 + .2, 100 + 46 * seed(i), i, strike);
      }
      c.restore();
      for (var i = 0; i < 5 + q * 3; i++) {
        final side = i.isEven ? 1 : -1;
        final pos = Offset(
          side * (35 + 125 * seed(i + 17) * burst),
          42 - (62 + 97 * seed(i)) * sin(pi * t),
        );
        final angle = i + t * 5 * side;
        final scale = 8 + 13 * seed(i + 8);
        final front = pos + at(angle, scale);
        final base = pos - at(angle, scale * .76);
        final chip = Path()
          ..addPolygon([
            front,
            pos + at(angle + 1.35, scale * .81),
            base,
            pos + at(angle - 1.6, scale * .49),
            pos + at(angle - .61, scale * .84),
          ], true);
        fill(chip, soot);
        fill(
          Path()..addPolygon([
            front,
            pos + at(angle + 1.35, scale * .81),
            base,
          ], true),
          ink,
        );
        c.drawPath(chip, pen(bright, 1.8));
        if (q > 0) {
          point(
            pos,
            pos + Offset(-side * 13.0, 41 * tail),
            3,
            ink,
            opacity: .66,
          );
        }
      }
      if (t < .32) {
        final h = 1 - phase(0, .32);
        point(
          Offset(0, -153 * h),
          ground,
          54 * h,
          bright,
          opacity: h * .65,
          bevel: true,
        );
      }
    case 'metallo':
      // Two forged jaws close on the rim, vent sparks, then recoil.
      final clamp = release(phase(0, .24)) - phase(.28, .72) * .82;
      for (var i = 0; i < 2; i++) {
        c.save();
        c.rotate(-.43 + i * pi);
        c.translate(0, -133 + 57 * clamp);
        final steel = Path()
          ..moveTo(-100, 0)
          ..lineTo(-72, -29)
          ..lineTo(69, -29)
          ..lineTo(102, 0)
          ..lineTo(59, 12)
          ..lineTo(-52, 12)
          ..close();
        fill(steel, soot, .91);
        c.drawPath(steel, pen(ink, 5));
        if (q > 0) {
          for (var j = -2; j <= 2; j++) {
            final dx = j * 16.0;
            c.drawLine(
              Offset(dx - 4, -19),
              Offset(dx + 4, -10),
              pen(copper, 3),
            );
          }
          spot(Offset(106 * clamp - 54, 5), 76, 20);
        }
        point(const Offset(-93, 3), const Offset(94, 3), 9, ink, bevel: true);
        for (final x in [-59.0, 59.0]) {
          c.drawCircle(Offset(x, -15), 4, solid..color = bright);
        }
        c.restore();
        sparks(
          i * pi - .43,
          .91,
          4 + q * 4,
          base: 68,
          gravity: 25,
          color: copper,
        );
      }
    case 'postea':
      // Counter-rotating toothed metal seal and copper discharge runes.
      final radius = 125 - 29 * recoil + 41 * t;
      final turn = burst * 1.55 - t * .45;
      final rim = Path();
      for (var i = 0; i < 12; i++) {
        for (var k = 0; k < 4; k++) {
          final p = at(
            turn + (i + k * .25) * pi / 6,
            radius + (k == 1 || k == 2 ? 13 : 0),
          );
          if (i == 0 && k == 0) {
            rim.moveTo(p.dx, p.dy);
          } else {
            rim.lineTo(p.dx, p.dy);
          }
        }
      }
      c.drawPath(rim..close(), pen(ink, 6));
      for (var i = 0; i < 6; i++) {
        final a = i * pi / 3 - turn;
        sector(radius - 15, a, .79, copper, 4.5);
        final pos = at(a, radius + 28);
        final glyph = polygon(pos, 10, 4, spin: a);
        fill(glyph, soot);
        c.drawPath(glyph, pen(hot, 3));
        if (q > 0) {
          spot(pos, 24, 24);
          sector(radius + 3, a - .26, .21, hot, 2.4);
          if (i.isEven) fracture(a, radius - 17, i, phase(.04, .31));
        }
      }
      if (q == 2) sparks(0, 2 * pi, 10, base: 124, color: copper);
    case 'cristallo':
      // Multi-faceted spears grow outwards, cleave and turn independently.
      final count = 6 + q * 3;
      for (var i = 0; i < count; i++) {
        final v = phase(.11 * seed(i), .87);
        final a = i * 2 * pi / count + .23 + v * v * (seed(i) - .5) * .8;
        final r = 57 + release(v) * 143;
        final len = (34 + 61 * seed(i + 14)) * sin(pi * sqrt(v));
        final tip = at(a, r);
        final foot = at(a, r - len);
        final n = at(a + pi / 2, len * .21);
        final shoulder = foot + at(a, len * .35);
        if (len < 1) continue;
        final gem = Path()
          ..addPolygon([foot, shoulder + n, tip, shoulder - n], true);
        spot(shoulder, .8 * len, .42 * len, a);
        fill(gem, ink, .83);
        fill(Path()..addPolygon([tip, shoulder + n, foot], true), bright, .87);
        c.drawPath(gem, pen(hot, 2.3));
        if (q > 0) {
          c.drawLine(shoulder - n, shoulder + n, pen(hot, 2, .75));
          final shine = 1 - unit((v - .12 - .42 * seed(i + 8)).abs() * 6);
          if (shine > 0) {
            final center = shoulder + n;
            spot(center, 28 * shine, 25 * shine);
            for (final direction in [.2, pi / 2 + .2]) {
              final axis = at(direction, 23 * shine);
              point(center - axis, center + axis, 3 * shine, hot);
            }
          }
        }
      }
      if (q == 2) sparks(0, 2 * pi, 14, base: 104);
    case 'tecnologia':
      // Perpendicular circuit traces power up their end nodes in sequence.
      final count = 4 + 2 * q;
      for (var i = 0; i < count; i++) {
        final v = phase(i % 3 * .052, .61);
        final start = 47 + 53 * phase(.45, .55);
        c.save();
        c.rotate(i * 2 * pi / count + pi / 8);
        final path = Path()..moveTo(start, 0);
        var end = Offset(start + (105 - start) * unit(v * 3), 0);
        path.lineTo(end.dx, end.dy);
        if (v > 1 / 3) {
          end = Offset(105, 0) + const Offset(31, 31) * unit(v * 3 - 1);
          path.lineTo(end.dx, end.dy);
        }
        if (v > 2 / 3) {
          end = Offset(136 + 49 * unit(v * 3 - 2), 31);
          path.lineTo(end.dx, end.dy);
        }
        c.drawPath(path, pen(ink, 5));
        spot(end, 23, 23);
        c.drawCircle(end, 6, solid..color = hot);
        if (v > .66) c.drawCircle(end, 13 * unit(v * 3 - 2), pen(bright, 3));
        if (q > 0) {
          c.drawLine(
            const Offset(89, -12),
            Offset(89 + 72 * burst, -12),
            pen(bright, 2),
          );
        }
        c.restore();
      }
      c.drawPath(
        polygon(origin, 62 + burst * 40, 4, spin: pi / 4),
        pen(bright, 3, .7),
      );
    case 'laser':
      // Collapsing optics followed by a thin, highly directional flare.
      final aperture = 150 - 89 * strike + 47 * t;
      for (var i = 0; i < 4; i++) {
        final a = i * pi / 2 + .63 * burst;
        sector(aperture, a - .44, .88, ink, 5.5);
        c.drawLine(at(a, aperture - 17), at(a, aperture + 11), pen(hot, 3));
        if (q > 0) sector(aperture + 16, a - .26, .52, bright, 2);
      }
      spot(origin, 189 * tail, 30 * tail);
      spot(origin, 32 * tail, 133 * tail);
      for (final side in [-1.0, 1.0]) {
        point(
          origin,
          Offset(side * (200 - 96 * t * t), 0),
          8 * tail,
          ink,
          bevel: true,
        );
        point(origin, Offset(0, side * (36 + 101 * recoil)), 5 * tail, hot);
        for (var i = 0; i < q + 1; i++) {
          final p = Offset(side * (47 + 48 * i + 26 * t), 0);
          c.drawCircle(p, 6 + 9 * recoil, pen(bright, 2.3, .8));
        }
      }
    case 'proiettile':
      // Spall exits downrange, a small back-spray rebounds from the entry.
      final impact = Offset(11 * burst, 0);
      final hole = polygon(impact, 15 + 9 * recoil, 7, spin: .34);
      spot(impact, 91 * tail, 82 * tail);
      fill(hole, soot);
      c.drawPath(hole, pen(copper, 4));
      for (var i = 0; i < 5; i++) {
        final a = 2 * pi * i / 5 + .3;
        point(
          at(a, 11),
          at(a + .12, 30 + seed(i + 10) * 50 * strike),
          6 * tail,
          bright,
        );
      }
      sparks(0, 1.86, 8 + q * 8, gravity: 29, color: copper);
      sparks(pi, 2.46, 3 + q * 3, base: 4, gravity: 19);
      if (q > 0) {
        final p = at(-.52, 191 * burst);
        final end = p - at(-.52, 74 * tail);
        c.drawLine(impact, end, pen(copper, 3, .44));
        spot(p, 44 * tail, 17 * tail, -.52);
        point(end, p, 7, hot, bevel: true);
      }
    case 'esplosivo':
      // Expanding pressure front and rolling ink clouds behind the flash.
      final count = 8 + 4 * q;
      for (var i = 0; i < count; i++) {
        final a = (i + seed(i) * .45) * 2 * pi / count;
        final d = 27 + (97 + 39 * seed(i + 3)) * burst;
        final size = (16 + 26 * seed(i)) * sin(pi * sqrt(t));
        final p = at(a, d);
        c.drawCircle(p, size, solid..color = shade(soot, .72));
        if (q > 0) {
          spot(p - at(a, size * .35), size * 1.72, size * 1.35, a);
          c.drawArc(
            Rect.fromCircle(center: p, radius: size * .92),
            a - 1.33,
            2.56,
            false,
            pen(copper, 4.7, .76),
          );
          c.drawArc(
            Rect.fromCircle(center: p, radius: size * .72),
            a - .88,
            1.18,
            false,
            pen(hot, 3, .85),
          );
        }
        if (size > 0) {
          c.drawArc(
            Rect.fromCircle(center: p, radius: size),
            a + 1.84,
            2.61,
            false,
            pen(i.isEven ? ink : copper, 6),
          );
        }
        point(
          at(a + .13, d * .58),
          at(a + .05, min(205.0, d + 60)),
          12 * tail,
          ink,
          bevel: i.isEven,
        );
      }
      sector(46 + 154 * strike, 0, 2 * pi, hot, 6, 1 - strike);
      sparks(0, 2 * pi, 7 + q * 6, base: 78);
    case 'radiazione':
      // Three separated, rotating lobes emit progressively thinner fronts.
      final inner = 40 + 60 * burst;
      for (var i = 0; i < 3; i++) {
        final a = -pi / 2 + i * 2 * pi / 3 + burst * .87;
        final outer = inner + 42 + 21 * recoil;
        final band = Path()
          ..arcTo(
            Rect.fromCircle(center: origin, radius: outer),
            a - .5,
            1,
            true,
          )
          ..arcTo(
            Rect.fromCircle(center: origin, radius: inner),
            a + .5,
            -1,
            false,
          )
          ..close();
        spot(at(a, inner + 18), 46, 74, a);
        fill(band, ink, .38);
        c.drawPath(band, pen(ink, 4));
        for (var j = 0; j <= q; j++) {
          final v = phase(.13 * j, .65);
          sector(outer + 42 * v, a - .46, .92, hot, 3.5, 1 - v);
        }
      }
      spot(origin, inner * .59, inner * .59);
      c.drawCircle(origin, inner * .45, pen(bright, 5));
      if (q > 0) sparks(0, 2 * pi, 6 * q, base: 103);
    case 'plasma':
      // Braided, phase-shifted filaments twist into a turbulent torus.
      final steps = 34 + q * 18;
      final plasma = Color.lerp(ink, purple.withValues(alpha: ink.a), .62)!;
      for (var k = 0; k < 2 + q; k++) {
        final path = Path();
        for (var i = 0; i <= steps; i++) {
          final a = 2 * pi * i / steps;
          final phase = a * 4 - 10 * t + k * pi * .69;
          final r =
              57 +
              85 * burst +
              26 * sin(phase) +
              13 * sin(3 * a + 9 * t) +
              9 * cos(9 * a + phase);
          final p = at(a + .76 * t, r);
          if (q == 2 && k == 0 && i % 10 == 3) spot(p, 31, 37, a);
          if (i == 0) {
            path.moveTo(p.dx, p.dy);
          } else {
            path.lineTo(p.dx, p.dy);
          }
        }
        final color = k.isEven ? ink : plasma;
        if (q > 0) c.drawPath(path, pen(color, 13, .29));
        c.drawPath(path, pen(color, 5.4));
        c.drawPath(path, pen(hot, 1.7, .76));
      }
    case 'sonoro':
      // A plucked waveform crosses the portrait as pressure ripples spread.
      for (var i = 0; i < 2 + q; i++) {
        final v = phase(.12 * i, .64);
        if (v <= 0 || v >= 1) continue;
        final r = 55 + 142 * release(v);
        for (final side in [0.0, pi]) {
          sector(
            r,
            side - .92,
            1.84,
            i.isEven ? ink : bright,
            6 - 3 * v,
            1 - v,
          );
        }
      }
      final wave = Path()..moveTo(-157, 0);
      final steps = 44 + q * 16;
      for (var i = 1; i <= steps; i++) {
        final u = i / steps;
        final amp = (58 * tail + 11) * sin(pi * u);
        final y =
            amp * sin(13 * pi * u - 13 * t) * (.52 + .48 * cos(24 * u - 9 * t));
        final x = 314 * u - 157;
        wave.lineTo(x, y);
        if (q > 0 && i % 4 == 0) {
          final height =
              (1 - t) * sin(pi * u) * (49 + 29 * sin(34 * u + 17 * t));
          c.drawLine(Offset(x, -height), Offset(x, height), pen(ink, 3, .37));
        }
      }
      spot(origin, 179, 38);
      c.drawPath(wave, pen(ink, 8));
      c.drawPath(wave, pen(hot, 2.8));
    case 'vapium':
      // Brass pressure vents blow unfurling curls of compressed vapour.
      final vents = 3 + q;
      for (var i = 0; i < vents; i++) {
        final v = phase(.07 * (i % 3), .82);
        if (v <= 0) continue;
        c.save();
        c.rotate(2 * pi * i / vents - .6);
        final valve = Offset(74 + 28 * burst, 0);
        c.drawCircle(valve, 15, solid..color = soot);
        c.drawCircle(valve, 15, pen(copper, 5));
        c.drawLine(valve + at(v * 3, 10), valve - at(v * 3, 10), pen(hot, 3));
        final p = Path()..moveTo(valve.dx + 14, 0);
        final curl = release(v);
        for (var j = 1; j <= 16 + 4 * q; j++) {
          final u = j / (16 + 4 * q) * curl;
          final a = pi + u * (2.18 + .8 * seed(i + 7)) * pi;
          final r = 41 * (1 - u) + 6;
          final drift = sin(9 * u + 7 * v + i) * u * 11;
          final px = valve.dx + 58 + cos(a) * r + drift;
          final py = sin(a) * r + 33 * u + drift;
          p.lineTo(px, py);
          if (q > 0 && j % 3 == 0) {
            final puff = 8 + 19 * u;
            final center = Offset(px, py);
            c.drawCircle(
              center,
              puff,
              solid..color = shade(ink, .16 * (1 - .5 * v)),
            );
            if (q == 2 && j % 2 == 0) spot(center, puff * 1.35, puff * 1.3);
          }
        }
        c.drawPath(p, pen(ink, 9 + 12 * v, .33));
        c.drawPath(p, pen(bright, 3.2, .83));
        spot(valve + const Offset(15, 0), 26, 18);
        if (q > 0) {
          c.drawCircle(
            Offset(119 + 49 * v, -32 - 32 * v),
            4 + 9 * v,
            pen(bright, 2.6, 1 - v),
          );
        }
        c.restore();
      }
  }
}
