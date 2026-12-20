import 'dart:math';
import 'package:flutter/material.dart';
import 'motion.dart';
import 'resolution.dart';

enum FinishKind {
  cut('finish_cut'),
  crush('finish_crush'),
  frost('finish_frost'),
  pierce('finish_pierce'),
  ash('finish_ash'),
  lightning('finish_lightning'),
  veil('finish_fade');

  const FinishKind(this.cue);
  final String cue;
}

/// A generic attack can be classified as Strike.blade internally. That
/// fallback alone is never evidence that the final wound was a cut.
FinishKind finishKind(FightBeat? beat) {
  if (beat == null) return FinishKind.veil;
  return switch (fightElement(beat)) {
    'taglio' => FinishKind.cut,
    'gelo' || 'cristallo' => FinishKind.frost,
    'fulmine' || 'plasma' => FinishKind.lightning,
    'contundente' || 'roccia' || 'terra' || 'esplosivo' => FinishKind.crush,
    'perforante' || 'proiettile' || 'laser' => FinishKind.pierce,
    'lava' || 'fuoco' || 'cenere' || 'solare' => FinishKind.ash,
    _ => switch (beat.kind) {
      Strike.force => FinishKind.crush,
      Strike.bolt || Strike.volley => FinishKind.pierce,
      _ => FinishKind.veil,
    },
  };
}

class FinishRun {
  FinishRun(this.clock, this.delay, this.kind, this.event);
  static const span = 1450;
  final AnimationController clock;
  final int delay;
  final FinishKind kind;
  final FightBeat? event;
  double get progress => ((delay + span) * clock.value - delay) / span;
}

class FallenToken extends StatelessWidget {
  const FallenToken({
    super.key,
    required this.run,
    required this.radius,
    required this.tint,
    required this.bearing,
    required this.detail,
    required this.child,
  });
  final FinishRun? run;
  final double radius, bearing;
  final Color tint;
  final Detail detail;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final marker = Center(
      child: CustomPaint(
        key: const ValueKey('eiva_memorial'),
        size: Size.square(radius * 1.26),
        painter: _Remnant(tint),
      ),
    );
    final anim = run;
    if (anim == null) return marker;
    final kind = anim.kind;
    final hue = switch (kind) {
      FinishKind.cut => const Color(0xffffb365),
      FinishKind.frost => cyan,
      FinishKind.ash => const Color(0xffff5b22),
      _ =>
        anim.event == null ? tint : elementInk(fightElement(anim.event!), tint),
    };
    final count = switch (kind) {
      FinishKind.cut => 2,
      FinishKind.crush || FinishKind.frost => detail == Detail.light ? 4 : 7,
      _ => 1,
    };
    return AnimatedBuilder(
      key: ValueKey('eiva_finish_${kind.name}'),
      animation: anim.clock,
      child: ExcludeSemantics(child: child),
      builder: (context, portrait) {
        final t = anim.progress;
        if (t <= 0) return portrait!;
        final separation = unit((t - .155) / .78);
        final travel = Curves.easeOutCubic.transform(separation);
        final opacity = 1 - Curves.easeInOut.transform(unit((t - .39) / .46));
        return Stack(
          alignment: Alignment.center,
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            if (detail != Detail.light)
              IgnorePointer(
                child: CustomPaint(
                  painter: _Afterlight(kind, t, radius, hue, bearing, detail),
                ),
              ),
            if (t > .68) Opacity(opacity: unit((t - .68) / .31), child: marker),
            if (opacity > 0)
              for (int i = 0; i < count; i++)
                Transform.translate(
                  offset: _drift(kind, i, count, radius, travel, separation),
                  child: Transform.rotate(
                    angle: kind == FinishKind.cut
                        ? (i == 0 ? .145 : -.17) * separation
                        : count > 1
                        ? (seed(i + 4) - .5) * 1.48 * separation
                        : 0,
                    child: Opacity(
                      opacity: opacity,
                      child: ClipPath(
                        clipper: _Piece(kind, i, count, t),
                        child: CustomPaint(
                          foregroundPainter: count > 2 && detail != Detail.light
                              ? _Facet(
                                  i,
                                  count,
                                  radius,
                                  kind == FinishKind.frost,
                                  t,
                                )
                              : null,
                          child: RepaintBoundary(child: portrait),
                        ),
                      ),
                    ),
                  ),
                ),
            IgnorePointer(
              child: CustomPaint(
                painter: _Burst(
                  kind,
                  t,
                  radius,
                  hue,
                  count,
                  detail,
                  travel,
                  separation,
                  bearing,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

Offset _drift(
  FinishKind kind,
  int i,
  int count,
  double r,
  double travel,
  double s,
) {
  if (kind == FinishKind.cut) {
    // Separate normal to the cut; the lower half then slips down the blade.
    return (i == 0
            ? Offset(.42 * travel, -.42 * travel + .14 * s * s)
            : Offset(-.35 * travel + .17 * s, .35 * travel + .38 * s * s)) *
        r;
  }
  if (count > 1) {
    final angle = (i + .5) * 2 * pi / count - .7;
    if (kind == FinishKind.frost) {
      final spin = angle + .41 * travel;
      return Offset.fromDirection(
            spin,
            r * travel * (.27 + .38 * seed(i + 8)),
          ) +
          Offset(0, r * (.62 * s * s - .29 * sin(s * pi)));
    }
    return Offset.fromDirection(angle, r * travel * (.28 + .42 * seed(i + 3))) +
        Offset(0, r * s * s * .98);
  }
  return Offset.zero;
}

Offset _rim(int i, int count, double r) =>
    Offset.fromDirection((i % count) * 2 * pi / count - .7, r * 1.95);
Offset _kink(int i, int count, double r) => Offset.fromDirection(
  (i % count) * 2 * pi / count - .7 + (seed(i % count + 7) - .5) * .49,
  r * .48,
);

double _ember(double x, double t, double r) =>
    r *
    (1.17 -
        2.65 * unit((t - .035) / .79) +
        .085 * sin(17 * x + 12 * t) +
        .058 * sin(31 * x - 13 * t));

// Burn away from the seam with a coherent irregular edge on each side.
Offset _edge(int j, int i, double t, double r) {
  final x = (j / 20 - 1) * 1.48;
  final amount = unit((t - .415) / .423);
  final depth = (i == 0 ? 1 : -1) * amount * (.74 + seed(j + i * 47) * .34);
  return Offset(x + depth, x - depth) * r;
}

class _Piece extends CustomClipper<Path> {
  const _Piece(this.kind, this.i, this.count, this.t);
  final FinishKind kind;
  final int i, count;
  final double t;
  @override
  Path getClip(Size size) {
    final c = size.center(Offset.zero), r = size.height * .5;
    final p = Path();
    if (kind == FinishKind.cut) {
      // Token boxes include horizontal name padding; use the actual centre
      // and the same distance on both axes to preserve a 45 degree incision.
      final d = r * 1.6;
      p.addPolygon([
        for (int j = 0; j <= 40; j++) _edge(j, i, t, r),
        i == 0 ? Offset(d * 2, -d * 2) : Offset(-d * 2, d * 2),
      ], true);
    } else if (count > 1) {
      p.addPolygon([
        Offset.zero,
        _kink(i, count, r),
        _rim(i, count, r),
        _rim(i + 1, count, r),
        _kink(i + 1, count, r),
      ], true);
    } else if (kind == FinishKind.ash) {
      p.moveTo(-r * 1.3, -r * 1.3);
      for (int j = 0; j <= 42; j++) {
        final x = (j / 21 - 1) * 1.3;
        p.lineTo(r * x, _ember(x, t, r));
      }
      p.lineTo(r * 1.3, -r * 1.3);
      p.close();
    } else {
      p.addRect(Rect.fromCircle(center: Offset.zero, radius: r * 1.5));
      if (kind == FinishKind.pierce || kind == FinishKind.lightning) {
        final h = unit((t - .1) / .65);
        p.fillType = PathFillType.evenOdd;
        p.addPolygon([
          for (int j = 0; j < 44; j++)
            Offset.fromDirection(
              2 * pi * j / 44,
              r * (.05 + h * h * 1.58) * (.75 + seed(j) * .4),
            ),
        ], true);
      }
    }
    return p.shift(c);
  }

  @override
  bool shouldReclip(_Piece old) =>
      i != old.i ||
      count != old.count ||
      kind != old.kind ||
      (count == 1 && old.t != t) ||
      (kind == FinishKind.cut && t > .415 && old.t != t);
}

class _Remnant extends CustomPainter {
  _Remnant(this.tint);
  final Color tint;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width * .5;
    final pen = Paint()
      ..strokeWidth = max(1, r * .043)
      ..style = PaintingStyle.stroke;
    final path = polygon(c, r, 6);
    final shade = RadialGradient(
      colors: [
        alpha(tint, .21),
        const Color(0xd4081822),
        const Color(0xf4030d13),
      ],
    ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawPath(path, Paint()..shader = shade);
    for (int i = 0; i < 6; i++) {
      final v = Offset.fromDirection(-pi / 2 + i * pi / 3, r);
      canvas.drawPath(
        polygon(c + v * .9, r * .055, 4, spin: v.direction),
        Paint()..color = alpha(i == 0 ? gold : tint, .8),
      );
    }
    canvas.drawPath(path, pen..color = alpha(tint, .56));
    canvas.drawPath(polygon(c, r * .8, 6), pen..color = alpha(tint, .23));
    final curve = Path()
      ..moveTo(c.dx - r * .54, c.dy - r * .09)
      ..quadraticBezierTo(c.dx, c.dy + r * .34, c.dx + r * .54, c.dy - r * .09);
    canvas.drawPath(curve, pen..color = alpha(ivory, .84));
    for (final j in [-1, 0, 1]) {
      canvas.drawLine(
        c + Offset(j * r * .25, r * .06),
        c + Offset(j * r * .34, r * .31),
        pen,
      );
    }
    canvas.drawPath(
      polygon(c - Offset(0, r * .26), r * .12, 4),
      Paint()..color = gold,
    );
  }

  @override
  bool shouldRepaint(_Remnant old) => old.tint != tint;
}

class _Burst extends CustomPainter {
  _Burst(
    this.kind,
    this.t,
    this.r,
    this.hue,
    this.count,
    this.detail,
    this.travel,
    this.s,
    this.bearing,
  );
  final FinishKind kind;
  final double t, r, travel, s, bearing;
  final Color hue;
  final int count;
  final Detail detail;
  @override
  void paint(Canvas c, Size size) {
    final center = size.center(Offset.zero);
    c.save();
    c.translate(center.dx, center.dy);
    final pen = Paint()..strokeCap = StrokeCap.round;
    void stroke(Offset a, Offset b, Color ink, double w) => c.drawLine(
      a,
      b,
      pen
        ..color = ink
        ..strokeWidth = max(.65, w * r),
    );
    void flash(Offset p, double d, double a) {
      if (a <= 0 || d <= 0) return;
      final rect = Rect.fromCircle(center: p, radius: r * d);
      c.drawOval(
        rect,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(
            colors: [alpha(ivory, a), alpha(hue, a * .68), alpha(hue, 0)],
            stops: const [0, .16, 1],
          ).createShader(rect),
      );
    }

    final spark = 1 - unit(t / .55);
    final light = detail == Detail.light;
    final fade = 1 - unit((t - .29) / .48);
    if (kind == FinishKind.cut) {
      const blade = Offset(.70710678, .70710678);
      const n = Offset(.70710678, -.70710678);
      final a = blade * (r * (-1.64 + 3.64 * unit((t - .16) / .27)));
      final b = blade * (r * (-1.64 + 3.64 * unit(t / .16)));
      if (t < .43) {
        if (!light) {
          final path = Path()..moveTo(a.dx, a.dy);
          final mid = (a + b) * .5;
          for (final side in [-1, 1]) {
            final control = mid + n * (r * side * .17 * spark);
            path.quadraticBezierTo(
              control.dx,
              control.dy,
              side == -1 ? b.dx : a.dx,
              side == -1 ? b.dy : a.dy,
            );
          }
          c.drawPath(path, Paint()..color = alpha(hue, .56 * spark));
          stroke(a, b, alpha(hue, .13 * spark), .26);
          final streak = Offset.fromDirection(-.04, r * .75 * spark);
          stroke(b - streak, b + streak, alpha(gold, spark * .74), .012);
        }
        stroke(a, b, alpha(hue, spark), .068);
        stroke(a, b, alpha(ivory, unit(spark * 1.7)), .028);
        flash(b, .65, spark);
        stroke(
          b - n * (r * .4 * spark),
          b + n * (r * .4 * spark),
          alpha(ivory, spark),
          .015,
        );
      }
      if (t > .15 && fade > 0) {
        for (int i = 0; i < 2; i++) {
          final p = _drift(kind, i, 2, r, travel, s);
          c.save();
          c.translate(p.dx, p.dy);
          c.rotate((i == 0 ? .145 : -.17) * s);
          for (int j = 11; j < 29; j++) {
            final v = _edge(j, i, t, r);
            final w = _edge(j + 1, i, t, r);
            if (v.distance > r * .928 || w.distance > r * .928) continue;
            stroke(v, w, alpha(hue, .38 * fade), .107);
            stroke(v, w, alpha(ivory, fade), .024);
            if (t > .416 && !light && j % 3 == 0) flash(v, .13, .5 * fade);
          }
          c.restore();
        }
      }
    } else if (count > 1) {
      for (int i = 0; i < count; i++) {
        final kink = _kink(i, count, r);
        final tip = _rim(i, count, r) * .54;
        stroke(Offset.zero, kink, alpha(ivory, spark), .037);
        stroke(kink, tip, alpha(hue, spark), .026);
      }
      flash(Offset.zero, 1.35, spark);
    } else if (kind == FinishKind.ash) {
      for (int j = 0; j < 30; j++) {
        final x = j / 15 - 1;
        final p = Offset(x * r, _ember(x, t, r));
        if (p.distance > r * .94) continue;
        final next = Offset((x + 1 / 15) * r, _ember(x + 1 / 15, t, r));
        if (!light && j.isEven) {
          final rise = r * (.13 + .44 * seed(j)) * (.8 + .2 * sin(t * 24 + j));
          final tip = p + Offset(sin(t * 16 + j) * rise * .28, -rise);
          final flame = Path()
            ..moveTo(p.dx - r * .071, p.dy)
            ..cubicTo(
              p.dx - rise * .3,
              p.dy - rise * .4,
              tip.dx + rise * .25,
              tip.dy + rise * .15,
              tip.dx,
              tip.dy,
            )
            ..quadraticBezierTo(
              p.dx + rise * .51,
              p.dy - rise * .22,
              p.dx + r * .068,
              p.dy,
            )
            ..close();
          c.drawPath(
            flame,
            Paint()
              ..blendMode = BlendMode.plus
              ..shader = LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  alpha(gold, fade),
                  alpha(hue, .82 * fade),
                  alpha(hue, 0),
                ],
              ).createShader(flame.getBounds()),
          );
        }
        stroke(p, next, alpha(hue, .7 * fade), .17);
        stroke(p, next, alpha(gold, fade), .051);
        if (!light && j.isEven) flash(p, .36, .53 * fade);
      }
    } else if (kind == FinishKind.veil) {
      for (final sign in [-1, 1]) {
        final h =
            r *
            (1.32 - 1.31 * Curves.easeInOut.transform(unit(t / .66))) *
            sign;
        c.drawPath(
          Path()
            ..moveTo(-r * .96, 0)
            ..quadraticBezierTo(0, h, r * .96, 0),
          Paint()
            ..style = PaintingStyle.stroke
            ..color = alpha(hue, fade)
            ..strokeWidth = r * .045,
        );
      }
      final iris = unit(1 - t / .59);
      if (iris > 0) {
        c.save();
        c.scale(1, iris);
        flash(Offset.zero, .62, fade);
        c.drawPath(
          polygon(Offset.zero, r * .32, 4),
          Paint()..color = alpha(const Color(0xff09061a), .87),
        );
        c.drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: r * .077,
            height: r * .41,
          ),
          Paint()..color = alpha(ivory, fade),
        );
        c.restore();
      }
    } else {
      final lightning = kind == FinishKind.lightning;
      if (lightning) {
        for (int j = 0; j < (light ? 2 : 4); j++) {
          Offset prev = Offset.zero;
          for (int q = 1; q <= 6; q++) {
            final next = Offset.fromDirection(
              j * pi * .5 + seed(q + 13 * j + (t * 12).floor()) * .41,
              r * q * .23,
            );
            stroke(prev, next, alpha(hue, spark * .32), .062);
            stroke(prev, next, alpha(ivory, spark), .018);
            prev = next;
          }
        }
      }
      c.drawCircle(
        Offset.zero,
        r * (.09 + 1.24 * travel),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .05
          ..color = alpha(hue, fade),
      );
      flash(Offset.zero, .9, spark);
      if (!lightning) {
        final d = Offset.fromDirection(bearing, r * (1.52 + spark * .36));
        stroke(-d, d, alpha(ivory, spark), .033 * spark);
        if (!light) {
          for (int j = 0; j < 14; j++) {
            final a = bearing + (seed(j + 16) - .5) * .81;
            final p = Offset.fromDirection(
              a,
              r * (.19 + 1.39 * travel + seed(j + 9) * .39),
            );
            stroke(
              p,
              p + Offset.fromDirection(a, r * spark * .38),
              alpha(hue, fade),
              .013,
            );
          }
        }
      }
    }
    final total = light
        ? 10
        : detail == Detail.full
        ? 53
        : 27;
    for (int j = 0; j < total; j++) {
      final u = unit(
        (t - .056 - .26 * seed(j + 7)) / (.32 + .34 * seed(j + 12)),
      );
      if (u <= 0 || u >= 1) continue;
      final a = seed(j + 3), b = seed(j + 87);
      final dir = Offset.fromDirection(a * 2 * pi);
      final cut = kind == FinishKind.cut;
      final up = kind == FinishKind.ash || kind == FinishKind.veil;
      final v = up
          ? Offset(.24 * sin(9 * a), -1.0 - b * .63)
          : cut
          ? Offset(j.isEven ? .85 : -.85, j.isEven ? -.85 : .85) + dir * .66
          : dir;
      final start = cut
          ? Offset(1, 1) * ((a - .5) * 1.25)
          : up
          ? Offset(a * 1.6 - .8, b * 1.25 - .64)
          : dir * (b * .64);
      final p =
          (start +
              v * ((.43 + .99 * b) * u) +
              Offset(0, up ? 0 : .46 * u * u)) *
          r;
      final colour = alpha(j % 4 == 0 ? ivory : hue, sin(pi * u));
      if (!light && j % 5 == 1) flash(p, .14, .5 * sin(pi * u));
      if (kind == FinishKind.frost && !light && j.isEven) {
        final axis = Offset.fromDirection(
          a * pi * 2 + 3 * u,
          r * (1 - u) * (.12 + .16 * b),
        );
        final wing = Offset(-axis.dy, axis.dx) * .22;
        c.drawPath(
          Path()..addPolygon([p - axis, p + wing, p + axis], true),
          pen..color = colour,
        );
        c.drawPath(
          Path()..addPolygon([p - axis, p - wing, p + axis], true),
          pen..color = alpha(ivory, sin(pi * u) * .85),
        );
      } else if (j % 3 == 0 || light) {
        stroke(p, p + v * (r * (1 - u) * .13), colour, .014 + .021 * b);
      } else {
        c.drawPath(
          polygon(p, r * (.022 + .063 * b) * (1 - u), 3, spin: j * 3.1 + u * 5),
          pen..color = colour,
        );
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_Burst old) => true;
}

/// Tinted faces are drawn in the coordinate system of each moving shard.
/// The portrait stays clipped to that shard, including the metallic bezel.
class _Facet extends CustomPainter {
  _Facet(this.index, this.count, this.r, this.frost, this.t);
  final int index, count;
  final double r, t;
  final bool frost;
  @override
  void paint(Canvas c, Size size) {
    final o = size.center(Offset.zero);
    final intensity = unit(t * 8) * unit((.88 - t) * 3);
    if (intensity <= 0) return;
    c.save();
    c.clipPath(polygon(o, r, 6));
    final dir = Offset.fromDirection((index + .5) * pi * 2 / count - .7);
    final p = o + dir * r;
    final sweep = .5 + .4 * cos(index * 3.1 + t * 10);
    final tone = frost ? const Color(0xff267fbd) : const Color(0xff452312);
    final tint = frost ? const Color(0xff9aecff) : const Color(0xffffb458);
    c.drawPaint(
      Paint()
        ..shader = LinearGradient(
          begin: Alignment(-dir.dx, -dir.dy),
          end: Alignment(dir.dx, dir.dy),
          colors: [
            alpha(tone, .76 * intensity),
            alpha(tint, .21 * intensity),
            alpha(frost ? ivory : tint, (frost ? .65 : .25) * intensity),
            alpha(tone, .43 * intensity),
          ],
          stops: [0, sweep * .87, sweep, 1],
        ).createShader(Rect.fromCircle(center: o, radius: r)),
    );
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * (frost ? .019 : .012)
      ..color = alpha(frost ? ivory : tint, .8 * intensity);
    for (final i in [index, index + 1]) {
      final kink = o + _kink(i, count, r), tip = o + _rim(i, count, r);
      c.drawPath(
        Path()
          ..moveTo(o.dx, o.dy)
          ..lineTo(kink.dx, kink.dy)
          ..lineTo(tip.dx, tip.dy),
        edge,
      );
      if (frost) {
        final splinter = Offset.lerp(kink, p, .48)!;
        c.drawLine(kink, splinter, edge..strokeWidth = r * .008);
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_Facet old) => true;
}

/// A local bounce of light on the field. No camera movement, fullscreen
/// flash, blur or texture allocation. Kept off in the lightweight profile.
class _Afterlight extends CustomPainter {
  _Afterlight(this.kind, this.t, this.r, this.color, this.angle, this.detail);
  final FinishKind kind;
  final double t, r, angle;
  final Color color;
  final Detail detail;
  @override
  void paint(Canvas c, Size size) {
    if (t <= 0 || t >= .95) return;
    final charge = unit(t * 12) * unit((.94 - t) * 1.46);
    final o = size.center(Offset.zero);
    final wave = 1 - pow(1 - unit(t / .87), 3).toDouble();
    final rect = Rect.fromCircle(center: o, radius: r * (1.9 + wave * 1.35));
    final ink = kind == FinishKind.veil;
    c.drawOval(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            alpha(const Color(0xff01060f), charge * .94),
            alpha(color, charge * (ink ? .17 : .32)),
            alpha(color, charge * .095),
            alpha(color, 0),
          ],
          stops: const [0, .38, .69, 1],
        ).createShader(rect),
    );
    if (detail != Detail.full) return;
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(kind == FinishKind.cut ? pi / 4 : angle);
    final pen = Paint()..blendMode = BlendMode.plus;
    for (int j = 0; j < 19; j++) {
      final a = seed(j + 41) * pi * 2 + t * .18;
      final v = Offset.fromDirection(a);
      final n = Offset(-v.dy, v.dx);
      final start = v * (r * (.57 + wave * .52));
      final end = v * (r * (1.25 + seed(j + 23) * 1.34));
      final span = n * (r * (.015 + .092 * seed(j + 82)));
      final triangle = Path()
        ..addPolygon([start, end + span, end - span], true);
      c.drawPath(
        triangle,
        pen
          ..shader =
              RadialGradient(
                colors: [alpha(color, charge * .21), alpha(color, 0)],
              ).createShader(
                Rect.fromCircle(
                  center: start,
                  radius: max(.1, (end - start).distance),
                ),
              ),
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_Afterlight old) => true;
}
