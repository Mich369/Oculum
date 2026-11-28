part of 'oculum_lite_arena.dart';

void _paintCoopGhost(
  Canvas canvas,
  _ArenaPaint arena,
  LiteGhostStatus ghost,
  Offset at,
  double time, {
  LiteCoopFighter? fighter,
}) {
  final run = arena.run;
  final hero = fighter?.hero ?? run.hero;
  final look = fighter == null
      ? arena.appearance
      : arena.guestAppearances[fighter.account] ??
            oculumLiteDefaultAppearance(hero);
  final stride = fighter?.stride ?? run.stride;
  final aim = _offset(fighter?.aim ?? run.aim);
  final direction = aim.distanceSquared > .001
      ? aim / aim.distance
      : const Offset(1, 0);
  final facing = direction.dx < 0 ? -1.0 : 1.0;
  final arm = Offset(direction.dx.abs(), direction.dy);
  final ghostInk = ghost.weakened
      ? const Color(0xff997ea8)
      : const Color(0xffa2e1e8);
  final clock = time * (ghost.weakened ? 3.4 : 5.1) + (fighter?.id ?? 0) * .71;
  final flicker = (math.sin(clock) + 1) * .5;
  final height = (ghost.weakened ? .14 : .24) + flicker * .07;
  final aid = ghost.talentPose.clamp(0.0, 1.0);
  final punch = ghost.punchPose.clamp(0.0, 1.0);
  final strikeAge = punch > 0 ? (1 - punch) * .24 : null;
  final foot = at - Offset(0, height);
  final bodyAlpha = ghost.weakened ? .56 + flicker * .12 : .74;

  _paintGhostSeal(canvas, at, ghostInk, ghost);
  _paintGhostEdges(
    canvas,
    foot,
    ghostInk,
    clock,
    ghost.weakened,
    direction * math.min(1.0, stride.speed / 3.2),
  );

  // Keep the authored character and the player's appearance. Applying the
  // glaze when compositing allows the floor to show through the entire sprite.
  final identityFrame = _hasDefaultAppearance(look, hero)
      ? fighter == null
            ? arena.heroFrames
            : hero == LiteHero.evasore
            ? arena._heroSprites.evasore
            : null
      : null;
  final pigment = Paint()
    ..color = Colors.white.withValues(alpha: bodyAlpha)
    ..colorFilter = ColorFilter.mode(
      ghostInk.withValues(alpha: ghost.weakened ? .47 : .35),
      BlendMode.srcATop,
    );
  _actor(canvas, foot, facing, 1, () {
    final livery = _heroLivery(hero, look.inkFinish);
    if (livery != null) {
      canvas.saveLayer(const Rect.fromLTRB(-4, -5, 4, 1), livery);
    }
    if (ghost.weakened) canvas.rotate(-.04);
    if (punch > 0) {
      final impulse = math.sin(punch * math.pi);
      canvas.translate(arm.dx * impulse * .12, arm.dy * impulse * .12);
      canvas.rotate(.04 * impulse);
    }
    _hero(
      canvas,
      look,
      LiteWeapon.guanti,
      time,
      hero: hero,
      sprites: arena._heroSprites,
      figureArt: identityFrame,
      poseArt: arena._poses(look),
      heads: arena._heads(look),
      gearArt: null,
      preparingTalent: aid > 0,
      springRemaining: aid * .18,
      aiming: arm,
      front: direction.dy >= -.25,
      moving: stride.speed > .03,
      stride: stride,
      animationLead: arena.animationLead,
      releaseAge: strikeAge,
      attackElapsed: strikeAge,
    );
    if (livery != null) canvas.restore();
  }, pigment: pigment);
  if (punch > 0) {
    _paintGhostPunch(canvas, foot, direction, ghostInk, 1 - punch);
  }
  if (aid > 0) {
    _paintGhostTalent(canvas, foot, direction, ghostInk, 1 - aid);
  }
}

void _paintGhostSeal(
  Canvas canvas,
  Offset at,
  Color color,
  LiteGhostStatus ghost,
) {
  final ring = Rect.fromCenter(center: at, width: 1.30, height: .51);
  canvas.drawOval(
    ring,
    Paint()..color = color.withValues(alpha: ghost.weakened ? .07 : .14),
  );
  final ink = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = .044
    ..strokeCap = StrokeCap.round;
  if (ghost.weakened) {
    // A broken rim marks the exhausted state even without its color.
    ink.color = color.withValues(alpha: .67);
    for (var piece = 0; piece < 6; piece++) {
      canvas.drawArc(ring, piece * math.pi / 3, .42, false, ink);
    }
    return;
  }
  ink.color = color.withValues(alpha: .26);
  canvas.drawOval(ring, ink);
  final damage = (ghost.damageTaken / 100).clamp(0.0, 1.0);
  if (damage > .005) {
    ink.color = const Color(0xffeadde9).withValues(alpha: .84);
    canvas.drawArc(ring, -math.pi / 2, math.pi * 2 * damage, false, ink);
  }
}

void _paintGhostEdges(
  Canvas canvas,
  Offset foot,
  Color color,
  double clock,
  bool weakened,
  Offset drift,
) {
  final sides = Path();
  for (final side in const [-1.0, 1.0]) {
    final sway = math.sin(clock * .76 + side) * .12;
    final tail = foot + Offset(side * (.56 + sway), .12) - drift * .20;
    sides.addPolygon([
      tail,
      foot + Offset(side * .68, -.17),
      foot + Offset(side * (.63 + sway), -.55),
      foot + Offset(side * (.86 + sway), -.93),
      foot + Offset(side * .71, -1.39),
      foot + Offset(side * .58, -1.19),
      foot + Offset(side * .74, -.94),
      foot + Offset(side * .50, -.52),
    ], true);
    _dryBrush(
      canvas,
      foot + Offset(side * .68, -.31) - drift * .1,
      Offset(side * .045, -.055),
      Offset(side * .19, -.14),
      color.withValues(alpha: .36),
      weakened ? 2 : 3,
      width: .018,
    );
  }
  canvas.drawPath(
    sides,
    Paint()..color = color.withValues(alpha: weakened ? .17 : .27),
  );
}

void _paintGhostPunch(
  Canvas canvas,
  Offset foot,
  Offset direction,
  Color color,
  double age,
) {
  final start = foot + Offset(0, -.95) + direction * (.24 + age * .20);
  final out = start + direction * (.42 + age * .38);
  final side = Offset(-direction.dy, direction.dx);
  final opacity = (1 - age) * .84;
  _poly(canvas, [
    start - side * .11,
    out,
    start + side * .10,
    start + direction * .12,
  ], color.withValues(alpha: opacity));
  _dryBrush(
    canvas,
    start + side * .14,
    side * .046,
    (out - start) * .66,
    color.withValues(alpha: opacity * .60),
    3,
    width: .031,
  );
}

void _paintGhostTalent(
  Canvas canvas,
  Offset foot,
  Offset direction,
  Color color,
  double age,
) {
  final centre = foot + Offset(0, -1.22) + direction * .25;
  final r = .26 + age * .44;
  final brush = Paint()..color = color.withValues(alpha: (1 - age) * .72);
  for (var i = 0; i < 4; i++) {
    final angle = i * math.pi / 2 + age * 1.2;
    final line = Offset(math.cos(angle), math.sin(angle));
    final p = centre + line * r;
    final s = Offset(-line.dy, line.dx);
    canvas.drawPath(
      Path()..addPolygon([p - s * .052, p + line * .16, p + s * .052], true),
      brush,
    );
  }
}
