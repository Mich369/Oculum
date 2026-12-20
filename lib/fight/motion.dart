import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flame/game.dart' show Game, GameWidget;
import 'package:flutter/material.dart';
import 'resolution.dart';
import 'kinetics.dart';
export 'kinetics.dart';
import '../widgets/oculum_element_theme_registry.dart';
import 'element_sound.dart';
part 'element_effects.dart';
part 'pigments.dart';
part 'brushwork.dart';
part 'corona.dart';
part 'flight_ink.dart';
part 'response_ink.dart';
part 'element_storm.dart';
part 'element_life.dart';
part 'element_steel.dart';
part 'element_cosmos.dart';

const gold = Color(0xfff1cf84),
    ivory = Color(0xfffff2da),
    cyan = Color(0xff52ceff),
    purple = Color(0xffbf89ff),
    mint = Color(0xff62efd7),
    coral = Color(0xffff896b);

enum Detail { light, balanced, full }

double unit(double x) => x.clamp(0, 1);
double seed(int i) =>
    (sin(i * 342.137 + 56.44) * 42370.152).remainder(1) / 2 + .5;
Color alpha(Color c, double a) => c.withValues(alpha: unit(a));
Path polygon(Offset p, double r, int n, {double spin = -pi / 2}) => Path()
  ..addPolygon([
    for (int j = 0; j < n; j++)
      p + Offset.fromDirection(spin + 2 * pi * j / n, r),
  ], true);

/// Both backends draw from the same clock. A GameWidget only exists during
/// a visible effect, and never handles input, dice, or changes to initiative.
class FlightLayer extends StatefulWidget {
  const FlightLayer({super.key, required this.data, required this.flame});
  final CustomPainter data;
  final bool flame;
  @override
  State<FlightLayer> createState() => _LayerState();
}

class _LayerState extends State<FlightLayer> {
  late final _FlightGame game = _FlightGame(widget.data);
  @override
  Widget build(BuildContext context) {
    game.painter = widget.data;
    return IgnorePointer(
      child: RepaintBoundary(
        child: widget.flame
            ? GameWidget(
                game: game,
                autofocus: false,
                loadingBuilder: (_) => CustomPaint(painter: widget.data),
              )
            : CustomPaint(painter: widget.data),
      ),
    );
  }
}

class _FlightGame extends Game {
  _FlightGame(this.painter);
  CustomPainter painter;
  @override
  Color backgroundColor() => Colors.transparent;
  @override
  void update(double dt) {}
  @override
  void render(Canvas canvas) =>
      painter.paint(canvas, Size(canvasSize.x, canvasSize.y));
}

/// One game and one compositing surface even for a multi-target attack.
class FlightBatch extends CustomPainter {
  FlightBatch(this.effects) : super(repaint: Listenable.merge(effects));
  final List<FlightPainter> effects;

  @override
  void paint(Canvas canvas, Size size) {
    for (final effect in effects) {
      effect.paint(canvas, size);
    }
  }

  @override
  bool shouldRepaint(FlightBatch oldDelegate) => true;
}

class FlightPainter extends CustomPainter {
  FlightPainter(
    this.clock,
    this.beat,
    this.geo,
    this.detail,
    this.tint, {
    this.start = 0,
    this.finishingCut = false,
    this.pose,
    this.showLaunch = true,
    this.speed = 1,
    this.pendingEmbers = false,
  }) : super(repaint: clock);
  final Animation<double> clock;
  final FightBeat beat;
  final ImpactGeometry geo;
  final Detail detail;
  final Color tint;
  final int start;
  final bool finishingCut, showLaunch, pendingEmbers;
  final double speed;
  static const fireExtra = Duration(milliseconds: 150);
  final TokenPose Function(String actor)? pose;
  int get density => [6, 18, 34][detail.index];
  late final String signature = fightElement(beat);
  late final Color ink = elementInk(signature, tint);

  // Only the caster's last brush lift is longer. Up to the start of
  // fade (.62 in paintFightCorona) preserve every original frame. Speed
  // converts the extra wall time to the local visual clock, never to dice.
  double _sourcePhase(double f) {
    final t = f / 24;
    const fade = .62, span = (1 - fade) * 800;
    if (t <= fade || beat.pending || signature != 'fuoco') return t;
    return fade + (t - fade) * span / (span + fireExtra.inMilliseconds * speed);
  }

  @override
  void paint(Canvas c, Size size) {
    if (size.isEmpty || (pendingEmbers && clock.value >= 1)) return;
    final extra = pendingEmbers ? fireExtra.inMilliseconds * speed : 0.0;
    final ms = start + (beat.length - start + extra) * clock.value;
    final f = (ms - beat.lead) * .03;
    if (f < 0) return;
    final r = geo.radius;
    final light = detail == Detail.light;
    final actor = pose?.call(beat.from) ?? geo.launch(beat, ms, light: light);
    final a = geo.a + actor.shift;
    final hit = ms - beat.impact;
    // A dodge draws a trail through the abandoned position. A hit follows
    // the actual portrait. Keep both shields anchored to that same centre.
    final avoid = beat.contact == Contact.dodge || beat.contact == Contact.miss;
    final targetPose =
        pose?.call(beat.to) ?? geo.response(beat, ms, light: light);
    final b = avoid ? geo.b : geo.b + targetPose.shift;
    final wards = beat.wards;
    c.save();
    c.clipRect(Offset.zero & size);
    final phase = showLaunch ? _sourcePhase(f) : 1.0;
    if (phase < 1) {
      final sourceRadius = geo.sourceRadius;
      final pigment = fightPigments[signature];
      if (pigment != null) {
        if (!light) {
          glow(c, a, sourceRadius * 1.65, ink, .235 * sin(phase * pi));
        }
        paintFightCorona(
          c,
          a,
          sourceRadius,
          pigment,
          phase,
          detail,
          compact: sourceRadius < 32,
        );
      } else {
        _windup(c, a, f, sourceRadius);
        glow(c, a, sourceRadius * 1.61, ink, .39 * sin(phase * pi));
      }
    }
    if (pendingEmbers) {
      c.restore();
      return;
    }
    final blocked = wards.isNotEmpty || beat.contact == Contact.parry;
    final end = blocked ? geo.surface + (b - geo.b) : b;
    if (geo.span > 1 &&
        f >= 9 &&
        hit < (blocked ? 225 : 155) &&
        (end - a).distance > 4) {
      final q = (f - 9) / 15;
      final target = beat.contact == Contact.miss
          ? b + Offset.fromDirection(geo.bearing + pi / 2, r * 1.52)
          : end;
      final aim = target - a;
      final focus = geo.focus;
      final axis =
          (focus == null ||
              focus.dx * geo.normal.dx + focus.dy * geo.normal.dy < .18)
          ? aim / max(1.0, aim.distance)
          : focus;
      final origin = a + axis * min(.32 * aim.distance, geo.sourceRadius * .86);
      if (detail != Detail.light &&
          signature.isNotEmpty &&
          (beat.kind == Strike.heal ||
              beat.kind == Strike.magic ||
              beat.kind == Strike.beam ||
              beat.kind == Strike.area ||
              beat.kind == Strike.eye ||
              beat.kind == Strike.open)) {
        _throwInk(c, origin, target, q, r);
      } else {
        trail(c, origin, target, q, r);
      }
    }
    if (hit >= -55 && !beat.pending) {
      for (int i = 0; i < wards.length; i++) {
        final t = (hit - 440 * i) / 520;
        if (t >= -.11 && t < 1) ward(c, b, r, t, wards[i]);
      }
      final elapsed = hit - 440 * wards.length;
      if (elapsed >= 0 &&
          elapsed < 840 &&
          (wards.isEmpty || beat.hp + beat.temp > 0)) {
        contact(c, b, r, elapsed / 840);
      }
    }
    c.restore();
  }

  void glow(Canvas c, Offset p, double r, Color color, double strength) {
    if (r <= 0 || strength <= 0) return;
    final rect = Rect.fromCircle(center: p, radius: r);
    c.drawOval(
      rect,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            for (final v in const [1.0, .48, .14, 0.0])
              alpha(color, v * strength),
          ],
          stops: const [0, .24, .6, 1],
        ).createShader(rect),
    );
  }

  void line(Canvas c, Offset a, Offset b, Color color, double width) {
    c.drawLine(
      a,
      b,
      Paint()
        ..color = color
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
  }

  void trail(Canvas c, Offset a, Offset b, double q, double r) {
    final delta = b - a;
    final l = delta.distance * unit(q);
    if (l < 1) return;
    final opacity = unit(1.0 - max(0.0, q - 1) * 2.5);
    c.save();
    c.translate(a.dx, a.dy);
    c.rotate(delta.direction);
    final tip = Offset(l, 0);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    final family = beat.kind;
    final count = detail == Detail.light
        ? 1
        : detail == Detail.balanced
        ? 3
        : 5;
    final beam =
        family == Strike.beam || family == Strike.open || family == Strike.eye;
    final bolt = family == Strike.bolt || family == Strike.volley;
    final heavy = family == Strike.force;
    final wave = min(r * .69, delta.distance * .088);
    if (beam) {
      for (final width in [r * .37, r * .15, r * .052]) {
        line(
          c,
          Offset.zero,
          tip,
          width < r * .1
              ? alpha(ivory, opacity)
              : alpha(ink, opacity * (width > r * .2 ? .22 : .78)),
          width,
        );
      }
    }
    for (int k = 0; k < count; k++) {
      final u = pi * k * 2 / count + q * 7;
      final path = Path()..moveTo(0, 0);
      if (bolt) {
        final dy = family == Strike.volley ? (k - count ~/ 2) * r * .15 : 0.0;
        path.moveTo(max(0, l - r * 2), dy);
        path.lineTo(l, dy);
        line(
          c,
          Offset(l - r * .34, dy - r * .09),
          Offset(l, dy),
          alpha(ivory, opacity),
          2,
        );
        line(
          c,
          Offset(l - r * .34, dy + r * .09),
          Offset(l, dy),
          alpha(ivory, opacity),
          2,
        );
      } else if (heavy || family == Strike.blade || family == Strike.counter) {
        final h =
            (heavy ? .41 : 1.0) *
            wave *
            (1 + k * .34) *
            (family == Strike.counter ? -1 : 1);
        path.quadraticBezierTo(l * .7, -h, l, 0);
      } else {
        for (int j = 1; j <= 32; j++) {
          final v = j / 32;
          final bend = beam ? sin(24 * v + u) * .31 : sin(v * 6 + u) - .42;
          final kink = signature == 'fulmine'
              ? cos(j * 11 + q * 3) * r * .19
              : 0.0;
          path.lineTo(l * v, (kink + bend * wave) * sin(v * pi));
        }
      }
      pen
        ..shader =
            LinearGradient(
              colors: [
                alpha(ink, 0),
                alpha(ink, opacity * .48),
                alpha(ink, opacity),
                alpha(k == 0 ? ivory : ink, opacity),
              ],
            ).createShader(
              Rect.fromLTWH(
                bolt ? max(0, l - r * 2) : 0,
                0,
                bolt ? min(l, r * 2) : l,
                1,
              ),
            )
        ..strokeWidth = k == 0 ? (heavy ? 8 : 4.2) : 1.6;
      c.drawPath(path, pen);
      if (bolt && family != Strike.volley) break;
    }
    pen.shader = null;
    _ribbon(c, signature, l, q, r, ink, detail.index);
    if (heavy || beam) {
      for (int j = 0; j < 3; j++) {
        final radius = r * (.22 + .16 * j);
        c.drawOval(
          Rect.fromCenter(
            center: Offset(l * (1 - j * .22), 0),
            width: radius * .89,
            height: radius * 2,
          ),
          pen
            ..color = alpha(ink, opacity * .83)
            ..strokeWidth = 1.8,
        );
      }
    }
    glow(c, tip, r * (beat.critical ? 1.77 : 1.19), ink, opacity);
    c.drawCircle(
      tip,
      heavy ? r * .16 : 3,
      Paint()..color = alpha(ivory, opacity),
    );
    for (int j = 0; j < min(density, 20); j++) {
      final t = seed(j + 88), v = (q * 2 + 2 * t) % 1;
      final x = l * (1 - v * .77), y = sin(j * 3.86 + q * 6) * v * wave * 1.5;
      line(
        c,
        Offset(x, y),
        Offset(x - (.11 + .36 * t) * r, y * (1 + .1 * t)),
        alpha(j % 3 == 0 ? ivory : ink, opacity),
        1 + t,
      );
    }
    c.restore();
  }

  void ward(Canvas c, Offset b, double r, double t, Ward w) {
    final color = w.purple ? purple : cyan;
    final power = unit(sqrt(w.amount) / 6);
    final strength = unit((t + .11) * 10) * unit((1 - t) * 2.1);
    final radius = (geo.surface - geo.b).distance;
    if (radius < 1) return;
    final n = geo.normal;
    final point = geo.surface + (b - geo.b);
    final arc = Rect.fromCircle(center: b, radius: radius);
    final pen = Paint()..style = PaintingStyle.stroke;
    if (!w.broken || t < .44) {
      c.drawCircle(
        b,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              alpha(color, 0),
              alpha(color, .1 * strength),
              alpha(color, .62 * strength),
            ],
            stops: const [0, .76, 1],
          ).createShader(arc),
      );
      c.drawCircle(
        b,
        radius,
        pen
          ..color = alpha(color, strength)
          ..strokeWidth = 2,
      );
      c.drawArc(
        arc,
        geo.bearing + pi - 1.09,
        2.18,
        false,
        pen
          ..color = alpha(ivory, strength)
          ..strokeWidth = 2 + power * 2,
      );
      c.save();
      c.clipPath(Path()..addOval(arc));
      for (int k = 0; k < 3; k++) {
        final u = unit((t - k * .125) * 1.45);
        if (u > 0) {
          c.drawCircle(
            point,
            r * 2 * u,
            pen
              ..color = alpha(color, strength * (1 - u))
              ..strokeWidth = 2.6,
          );
        }
      }
      if (w.broken) {
        for (int k = -2; k <= 2; k++) {
          var pos = point;
          for (int j = 0; j < 5; j++) {
            final next =
                pos +
                Offset.fromDirection(
                  geo.bearing + k * .47 + sin(j * 51 + k) * .5,
                  r * unit(t * 4) * .26,
                );
            line(c, pos, next, alpha(ivory, strength), 1.6);
            pos = next;
          }
        }
      }
      c.restore();
    }
    glow(c, point, r * (1.12 + power), color, unit(1 - t) * strength);
    if (t < 0) return;
    _guardFiligree(c, b, radius, t, w, power);
    for (int j = 0; j < density; j++) {
      final v = seed(j);
      final dir = Offset.fromDirection(geo.bearing + pi + (v - .5) * pi);
      final pos =
          point + dir * (r * (.3 + seed(j + 5) * 1.4) * t * (1 + power));
      line(
        c,
        pos,
        pos + dir * (r * .12),
        alpha(j % 4 == 0 ? ivory : color, strength),
        1.4,
      );
    }
    if (w.broken && t >= .44) {
      final u = (t - .44) / .56;
      for (int i = 0; i < 14; i++) {
        final dir = Offset.fromDirection(i * pi / 7);
        final pos =
            b +
            dir * (radius * (1 + u * seed(i))) +
            n * (r * u * .67) +
            Offset(0, r * u * u * .63);
        final shard = polygon(
          pos,
          r * (.07 + .16 * seed(i + 4)),
          3,
          spin: i + u * 3,
        );
        c.drawPath(shard, Paint()..color = alpha(color, strength * .76));
        c.drawPath(
          shard,
          pen
            ..color = alpha(ivory, strength)
            ..strokeWidth = 1,
        );
      }
    }
  }

  void contact(Canvas c, Offset b, double r, double t) {
    final kind = beat.kind, mode = beat.contact;
    final dodge = mode == Contact.dodge, defended = mode == Contact.parry;
    if (mode == Contact.miss) return;
    final heal = kind == Strike.heal, revive = kind == Strike.rebirth;
    final color = defended || dodge
        ? cyan
        : heal
        ? healingGreen
        : revive
        ? gold
        : ink;
    final u = 1 - pow(1 - t, 2).toDouble();
    final brightness = unit(1 - t * 1.9);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..color = alpha(color, brightness)
      ..strokeWidth = 2;
    // A fatal cut has one direction. Leave the incision to the moving
    // portrait halves instead of crossing it with the regular two strokes.
    if (finishingCut && signature == 'taglio') {
      glow(c, b, r * 1.35, gold, unit(1 - t * 5) * .8);
      return;
    }
    if (!dodge) glow(c, b, r * (beat.critical ? 3 : 2), color, brightness * .8);
    if (signature.isNotEmpty &&
        (heal || mode == Contact.hit || mode == Contact.reduced)) {
      final pigment = fightPigments[signature];
      // The collision result controls this branch. No elemental burn,
      // leaves or sparks on a fully absorbed blow or an avoided swing.
      if (pigment != null && !finishingCut) {
        final fire = signature == 'fuoco';
        if (fire || !const {'cura', 'natura', 'pianta'}.contains(signature)) {
          paintFightCorona(
            c,
            b,
            r,
            pigment,
            t,
            fire ? detail : (detail == Detail.full ? Detail.balanced : detail),
            release: true,
            pressure: fire ? 1 : .58,
            angle: fire ? -.12 : geo.bearing * .34,
            compact: r < 32,
          );
        }
      }
      _signature(c, b, r, signature, t, ink, detail.index, geo.bearing);
      if (kind == Strike.area || beat.critical) {
        c.drawCircle(b, r * (.83 + u * 1.52), pen..color = alpha(ink, 1 - t));
      }
      return;
    }
    if (dodge) {
      _sidestep(c, b, r, t);
      return;
    } else if (defended ||
        mode == Contact.resist ||
        mode == Contact.immune ||
        mode == Contact.stopped) {
      for (int i = 0; i < 3; i++) {
        final d = r * (.93 + i * .09 + u * .36);
        if (defended) {
          c.drawPath(polygon(b, d, 6), pen);
        } else {
          c.drawArc(
            Rect.fromCircle(center: b, radius: d),
            -pi / 2 + u * pi,
            pi * 1.67,
            false,
            pen,
          );
        }
      }
    } else if (heal ||
        revive ||
        kind == Strike.summon ||
        kind == Strike.clone ||
        kind == Strike.boon ||
        kind == Strike.curse ||
        kind == Strike.shift) {
      if (kind == Strike.clone) _mirror(c, b, r, t);
      if (revive) _aurora(c, b, r, t);
      for (int i = 0; i < 3; i++) {
        final next = kind == Strike.curse ? 1 - u : u;
        final p = b + Offset(0, r * (.9 - 2 * next + i * .27));
        c.drawOval(
          Rect.fromCenter(center: p, width: r * (2 - .5 * i), height: r * .48),
          pen,
        );
        if (revive) {
          line(
            c,
            p + Offset(0, r),
            p - Offset(0, 2 * r),
            alpha(ivory, brightness),
            4,
          );
        }
      }
    } else {
      c.save();
      c.translate(b.dx, b.dy);
      c.rotate(geo.bearing + .52);
      for (int i = 0; i < (beat.critical ? 5 : 3); i++) {
        c.rotate(pi / 3);
        final d = r * 1.97 * (1 - u);
        c.drawPath(
          Path()
            ..moveTo(-4, -d)
            ..lineTo(7, -12)
            ..lineTo(3, d)
            ..lineTo(-5, 9)
            ..close(),
          Paint()..color = alpha(i == 0 ? ivory : color, brightness),
        );
      }
      c.restore();
    }
    if (kind == Strike.area || kind == Strike.force || revive) {
      for (int j = 0; j < 3; j++) {
        c.drawCircle(
          b,
          r * (.53 + u * (2.6 - j * .45)),
          pen..color = alpha(color, 1 - t),
        );
      }
    }
    for (int j = 0; j < density * (beat.critical ? 2 : 1); j++) {
      final dir = Offset.fromDirection(j * 2.399 + t * .54 + geo.bearing);
      final p =
          b +
          dir * (r * (.48 + u * (.68 + seed(j) * 1.55))) +
          Offset(0, (heal || revive ? -1 : .43) * r * t * t);
      pen
        ..color = alpha(j % 4 == 0 ? ivory : color, 1 - t)
        ..strokeWidth = 1.4;
      if (heal) {
        for (final v in [const Offset(0, 3), const Offset(3, 0)]) {
          line(c, p - v, p + v, pen.color, 1.6);
        }
      } else if (j % 3 == 0) {
        c.drawCircle(p, seed(j + 3) * 3 + 1, pen);
      } else {
        line(c, p, p - dir * (r * .24 * (1 - t)), pen.color, 1.6);
      }
    }
  }

  @override
  bool shouldRepaint(FlightPainter old) =>
      old.finishingCut != finishingCut ||
      old.showLaunch != showLaunch ||
      old.pose != pose ||
      old.start != start ||
      old.clock != clock ||
      old.beat != beat ||
      old.geo != geo ||
      old.detail != detail ||
      old.tint != tint;
}
