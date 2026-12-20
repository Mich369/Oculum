import 'dart:math';
import 'dart:ui';

import 'resolution.dart';

/// Position of the illustration relative to its seat. The name follows only
/// voluntary motion. Neither this object nor the painter writes to a Fighter.
class TokenPose {
  const TokenPose({
    this.shift = Offset.zero,
    this.label = Offset.zero,
    this.tilt = 0,
    this.squeeze = 0,
  });

  final Offset shift, label;
  final double tilt, squeeze;
  static const still = TokenPose();
}

double _ease(double t) {
  final x = t.clamp(0.0, 1.0);
  return x * x * (3 - 2 * x);
}

double _pulse(double time, double rise, double peak, double fall) =>
    _ease((time - rise) / (peak - rise)) *
    (1 - _ease((time - peak) / (fall - peak)));

/// All distances are logical screen pixels, independent of character speed,
/// weapon range, zoom, map scale and network latency. A null limit is used by
/// the isolated painter. In the stage all limits come from FightFormation.
class ImpactGeometry {
  ImpactGeometry(
    this.a,
    this.b,
    this.radius, {
    double? sourceRadius,
    this.evade,
    this.focus,
    this.advance,
    this.pullback,
    this.recoil,
  }) : sourceRadius = sourceRadius ?? radius;
  final Offset? evade, focus;
  final Offset a, b;
  final double radius, sourceRadius;
  final double? advance, pullback, recoil;
  late final double span = (b - a).distance;
  late final double bearing = (b - a).direction;
  late final Offset normal = span < .001 ? Offset.zero : (b - a) / span;
  late final Offset tangent = Offset(-normal.dy, normal.dx);
  Offset get surface => b - normal * min(span * .46, radius * 1.14);

  TokenPose launch(FightBeat beat, double ms, {bool light = false}) {
    final t = ms - beat.lead;
    if (t <= 0 ||
        t >= 1050 ||
        beat.pending ||
        span < 1 ||
        beat.from == beat.to) {
      return TokenPose.still;
    }
    final weight = switch (beat.kind) {
      Strike.blade || Strike.counter => 1.0,
      Strike.force => 1.08,
      Strike.bolt || Strike.volley => .64,
      Strike.heal || Strike.boon || Strike.rebirth => .23,
      Strike.summon || Strike.clone || Strike.shift => .32,
      Strike.open || Strike.eye => .84,
      _ => .71,
    };
    final heavy = beat.kind == Strike.force;
    final physical = weight >= 1;
    // The first 300 ms can be played while waiting for the defence. The
    // resolved shot may resume at 300, so anticipation starts at that seam.
    if (t <= 300) return TokenPose.still;
    final draw = _pulse(t, 300, heavy ? 504 : 440, heavy ? 605 : 558);
    final drive = _pulse(t, heavy ? 491 : 438, physical ? 686 : 619, 1050);
    final reach = min(
      advance ?? 84,
      min(84.0, min(span * .18, sourceRadius * .90)),
    );
    final lean = min(pullback ?? 15, min(15.0, sourceRadius * .17));
    final strength = (light ? .54 : 1.0) * weight;
    final distance = ((reach * drive - lean * draw) * strength).clamp(
      -lean,
      reach,
    );
    final heading = focus ?? normal;
    final label = heading * distance;
    if (light) return TokenPose(shift: label, label: label);
    final impulse = _pulse(t, 305, 428, 546) * strength;
    final flick =
        min(2.4, sourceRadius * .03) * impulse * sin((t - 310) * .076);
    return TokenPose(
      label: label,
      shift: label + Offset(-heading.dy, heading.dx) * flick,
      tilt: heading.dx * (.038 * drive - .057 * draw) * strength,
      squeeze: (.046 * draw - .018 * drive) * strength,
    );
  }

  /// Misses do not move the victim. A ward takes its own small impulse at
  /// interception. Only a later, confirmed loss gets a body recoil.
  TokenPose response(FightBeat beat, double ms, {bool light = false}) {
    if (beat.pending) return TokenPose.still;
    final t = ms - beat.impact;
    if (beat.contact == Contact.dodge) {
      if (t <= -236 || t >= 337 || evade == null) return TokenPose.still;
      final v = _pulse(t, -236, 20, 337);
      final slide = evade! * v;
      return TokenPose(
        shift: slide,
        label: slide,
        tilt: light ? 0 : v * -.094 * evade!.dx.sign,
      );
    }
    if (t < 0) return TokenPose.still;
    final layer = t ~/ 440;
    final ward = layer < beat.wards.length;
    final parry = beat.contact == Contact.parry;
    final elapsed = t - min(layer, beat.wards.length) * 440;
    if (!ward && !parry && beat.hp <= 0 && beat.temp <= 0) {
      return TokenPose.still;
    }
    final heavy = beat.kind == Strike.force || beat.kind == Strike.area;
    final duration = ward || parry
        ? 235.0
        : heavy
        ? 413.0
        : 338.0;
    if (elapsed <= 0 || elapsed >= duration) return TokenPose.still;
    final fraction = elapsed / duration;
    final intensity = ward
        ? (beat.wards[layer].broken ? .36 : .22)
        : parry
        ? .32
        : (beat.critical
              ? 1.15
              : heavy
              ? 1.0
              : .80);
    final weight = (light ? .52 : 1.0) * intensity;
    final force = min(recoil ?? 26, min(26.0, radius * .28));
    final kick = _pulse(fraction, 0, .185, .91);
    final ring = _ease(fraction * 12) * (1 - fraction) * (1 - fraction);
    final vibrate = light ? 0.0 : ring * min(6.6, radius * .093);
    final oscillation = elapsed * (heavy ? .068 : .088);
    final shift =
        normal * (force * kick + vibrate * sin(oscillation)) +
        tangent * (vibrate * sin(oscillation * .87 + .71));
    return TokenPose(
      shift: shift * min(weight, force / max(.001, shift.distance)),
      tilt: light
          ? 0
          : normal.dx * weight * (.049 * kick + .077 * ring * sin(oscillation)),
      squeeze: light ? 0 : .046 * weight * _pulse(fraction, 0, .12, .4),
    );
  }
}
