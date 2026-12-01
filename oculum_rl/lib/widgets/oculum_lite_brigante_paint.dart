part of 'oculum_lite_arena.dart';

const _briganteCivilArt = AssetImage('assets/oculum/lite/brigante-pet-ristoro-ink.webp');
const _briganteArmedArt = AssetImage('assets/oculum/lite/brigante-pet-spadone-ink.webp');
const _brigantePistolArt = AssetImage('assets/oculum/lite/brigante-pet-pistola-ink.webp');
const _briganteSpinArt = AssetImage('assets/oculum/lite/brigante-pet-giro-pistola-ink.webp');
const _briganteOrbitArt = AssetImage('assets/oculum/lite/brigante-pet-lama-in-orbita.webp');
const _briganteDaggerArt = AssetImage('assets/oculum/lite/brigante-pet-coltellino.webp');
const _briganteAirArt = AssetImage('assets/oculum/lite/brigante-pet-coltellino-lancio-ink.webp');

void _paintBriganteSword(Canvas canvas, Offset at, double angle, double age, ui.Image blade) {
  final rise = (age / .20).clamp(0.0, 1.0);
  final pivot = at - Offset(0, .82 + .29 * rise + .13 * math.sin(angle));
  final tangent = Offset(-math.sin(angle), math.cos(angle));
  final glint = const Color(0xff8170bc);
  _inkSlash(canvas, pivot - tangent * 1.18, pivot - tangent * .28,
    glint.withValues(alpha: .26 * rise), .064);
  _inkSlash(canvas, pivot - tangent * .78 + const Offset(0, .09), pivot,
    glint.withValues(alpha: .13 * rise), .045);
  canvas.save();
  canvas.translate(pivot.dx, pivot.dy);
  canvas.rotate(tangent.direction);
  const length = 2.05;
  final width = length * blade.height / blade.width;
  canvas.drawImageRect(blade, Rect.fromLTWH(0, 0, blade.width.toDouble(), blade.height.toDouble()),
    Rect.fromLTWH(-length * .49, -width / 2, length, width), _monsterSampler);
  canvas.restore();
}

void _paintBriganteGuardWave(Canvas canvas, LiteBriganteGuardWave wave) {
  if (wave.radius <= .1) return;
  final origin = _offset(wave.origin);
  final aim = _offset(wave.direction).direction;
  final front = wave.radius;
  final opacity = (1.18 - front / LiteBriganteGuardWave.range).clamp(.22, .94);
  const sides = 100 * math.pi / 180;
  const segments = 26;
  Offset radial(double fraction) {
    final angle = aim + (fraction * 2 - 1) * sides;
    return Offset(math.cos(angle), math.sin(angle));
  }
  const glow = Color(0xff9d8bdc);
  const highlight = Color(0xffded2ff);
  for (var i = 0; i < segments; i++) {
    final ray = radial(i / segments);
    final next = radial((i + 1) / segments);
    final edge = origin + ray * front;
    final end = origin + next * front;
    final weight = math.sin(math.pi * (i + .50) / segments);
    final trail = (.38 + .54 * weight) * (i.isEven ? 1 : .64);
    _poly(canvas, [edge, end, origin + next * math.max(0, front - trail),
      origin + ray * math.max(0, front - trail * .38)],
      const Color(0xff2b1d41).withValues(alpha: opacity * .45));
    _inkSlash(canvas, edge, end, glow.withValues(alpha: opacity * .48), .085);
    if (i % 3 != 0) {
      _inkSlash(canvas, edge - ray * .06, end - next * .06,
        highlight.withValues(alpha: opacity * weight), .043);
    }
  }
}

void _briganteCel(Canvas canvas, ui.Image atlas, int frame, double standingPixels) {
  const size = 256.0;
  final height = 2.43 * size / standingPixels;
  final width = height * _isometricY;
  canvas.drawImageRect(
    atlas,
    Rect.fromLTWH(frame % 4 * size, frame ~/ 4 * size, size, size),
    Rect.fromLTWH(-width / 2, -height * (240 / size), width, height),
    _monsterSampler,
  );
}

bool _paintBriganteActor(
  Canvas canvas,
  _HeroSprites sprites,
  ui.Image? preview,
  LiteStride? stride,
  double animationLead, {
  required bool fallen,
  required bool dashing,
  required bool preparingAttack,
  required bool preparingTalent,
  required bool inOpen,
  required double springRemaining,
  required double openAge,
  required double? releaseAge,
  required double? idleAge,
}) {
  final armed = sprites.briganteArmed ?? preview;
  if (armed == null) return false;
  final civil = sprites.briganteCivil;
  if (fallen && civil != null) {
    _briganteCel(canvas, civil, 7, _briganteCivilHeight);
    return true;
  }
  if (openAge >= 0 && openAge < .58) {
    _briganteCel(canvas, armed, 7, _briganteArmedHeight);
    return true;
  }
  if (sprites.brigantePistol case final pistol?) {
    if (preparingTalent && !inOpen) {
      final action = ((.72 - springRemaining) / .18).floor().clamp(0, 3);
      _briganteCel(canvas, pistol, action, _brigantePistolHeight);
      return true;
    }
  }
  if (sprites.briganteSpin case final spin?
      when idleAge != null && !dashing && !preparingAttack && !preparingTalent && !inOpen) {
    const flourish = [0, 0, 1, 2, 3, 4, 5, 6, 8, 9, 10, 11, 12, 13, 14, 15, 7, 7];
    final motion = flourish[(idleAge * 12).floor() % flourish.length];
    if (sprites.briganteAir case final air? when motion >= 8) {
      _briganteCel(canvas, air, motion - 8, _briganteAirHeight);
    } else {
      _briganteCel(canvas, spin, motion < 8 ? motion : 7, _briganteSpinHeight);
    }
    return true;
  }
  final speed = stride?.speed ?? 0;
  final distance = (stride?.distance ?? 0) + speed * animationLead;
  final step = (distance / (speed > 3.6 ? .68 : .44)).floor();
  final frame = switch ((dashing, preparingAttack, releaseAge)) {
    (true, _, _) => 4,
    (_, true, _) => 5,
    (_, _, final age?) when age < .18 => 6,
    _ when speed > 3.6 => step.isEven ? 3 : 2,
    _ when speed > .10 => 1 + step % 2,
    _ => 0,
  };
  _briganteCel(canvas, armed, frame, _briganteArmedHeight);
  return true;
}

void _paintBriganteFlame(
  Canvas canvas, Offset at, Offset heading, LiteProjectile projectile,
) {
  final size = projectile.briganteFlame == 1 ? 1.0 : .65;
  final side = Offset(-heading.dy, heading.dx);
  final twist = math.sin(projectile.age * 23) * .12;
  _inkSlash(canvas, at - heading * (.28 * size),
    at - heading * (1.0 * size) + side * twist,
    const Color(0xff2a2352), .16 * size);
  _poly(canvas, [
    at + heading * (.24 * size),
    at + side * (.19 * size),
    at - heading * (.69 * size) + side * twist,
    at - side * (.18 * size),
  ], const Color(0xff211833), stroke: const Color(0xff7666d3), width: .045 * size);
  _inkSlash(canvas, at - heading * (.29 * size), at + heading * (.12 * size),
    const Color(0xffa895ed), .092 * size);
}

const _briganteCivilHeight = 221.0;
const _briganteArmedHeight = 152.0;
const _brigantePistolHeight = 207.0;
const _briganteSpinHeight = 222.0;
const _briganteAirHeight = 223.0;


void _paintPocketWatchStasis(Canvas canvas, Offset at, double size, double remaining) {
  final radius = .38 + size * .39;
  final cyan = const Color(0xff9fa7ce).withValues(alpha: .55);
  final ink = const Color(0xff25263c);
  _oval(canvas, at, radius * 2, radius * 1.15,
    ink.withValues(alpha: .37), stroke: cyan, strokeWidth: .045);
  for (var notch = 0; notch < 12; notch++) {
    final angle = notch * math.pi / 6;
    final direction = Offset(math.cos(angle), math.sin(angle) * .57);
    final outside = at + direction * radius;
    _inkSlash(canvas, outside - direction * .16, outside, cyan, .044);
  }
  final angle = -math.pi / 2 + (1 - remaining / 3) * 2 * math.pi;
  _inkSlash(canvas, at, at + Offset(math.cos(angle), math.sin(angle) * .57) * radius,
    const Color(0xffebd8ab).withValues(alpha: .68), .052);
}

void _paintBriganteDagger(Canvas canvas, ui.Image knife, LiteBriganteDagger state, double time) {
  final at = _offset(state.position);
  final spin = time * 12;
  final center = at - Offset(0, 1.06 + math.sin(time * 7) * .10);
  final dir = _offset(state.direction);
  _inkSlash(canvas, center - dir * .57, center, const Color(0x509887e0), .06);
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(dir.direction + spin);
  const length = .75;
  final height = length * knife.height / knife.width;
  canvas.drawImageRect(knife, Rect.fromLTWH(0, 0, knife.width.toDouble(), knife.height.toDouble()),
    Rect.fromLTWH(-length / 2, -height / 2, length, height), _monsterSampler);
  canvas.restore();
  if (state.feint > 0) {
    final flash = (1 - state.feint / .28).clamp(.15, .83);
    _inkSlash(canvas, center + const Offset(-.36, .16), center + const Offset(.29, -.23),
      const Color(0xffece0ff).withValues(alpha: flash), .048);
  }
}

void _paintBriganteTrapRescue(
  Canvas canvas, LiteBriganteTrapRescue rescue, Rect visible,
) {
  final brigante = _offset(rescue.brigantePosition);
  final ally = _offset(rescue.allyPosition);
  if (!visible.overlaps(Rect.fromPoints(brigante, ally).inflate(1.4))) return;
  final approach = rescue.pickupProgress;
  final tow = rescue.withdrawalProgress;
  final land = rescue.landingProgress;
  if (approach < .86) return;

  // A short ink hook marks the handoff, then stretches behind both heels.
  final grasp = ((approach - .86) / .14).clamp(0.0, 1.0) * (1 - land);
  final midpoint = Offset.lerp(brigante, ally, .5)!;
  final ink = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = .065
    ..color = const Color(0xffb497dc).withValues(alpha: .84 * grasp);
  final hook = Path()
    ..moveTo(brigante.dx, brigante.dy - .37)
    ..quadraticBezierTo(
      midpoint.dx, midpoint.dy - .61 + .19 * tow,
      ally.dx, ally.dy - .36,
    );
  canvas.drawPath(hook, ink);

  if (tow > 0 && tow < 1) {
    final wake = _offset(rescue.withdrawal) * (.34 * math.sin(math.pi * tow));
    for (final at in [brigante, ally]) {
      canvas.drawLine(at + const Offset(0, .08), at - wake, ink);
    }
  }
  if (tow >= 1) {
    ink
      ..strokeWidth = .032
      ..color = const Color(0xffe6c8f5).withValues(alpha: .60 * (1 - land));
    for (final at in [brigante, ally]) {
      canvas.drawOval(
        Rect.fromCenter(center: at, width: .55 + land * .54, height: .24 + land * .25),
        ink,
      );
    }
  }
}
