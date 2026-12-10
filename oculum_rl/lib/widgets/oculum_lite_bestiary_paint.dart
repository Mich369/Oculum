part of 'oculum_lite_arena.dart';

const _fayrekIdleInkArt = AssetImage(
  'assets/oculum/lite/fayrek-riposo-otto-direzioni-ink.webp',
);
const _fayrekGuardInkArt = AssetImage(
  'assets/oculum/lite/fayrek-guardia-ferina-otto-direzioni-ink.webp',
);

const _fayrekReleaseInkArt = {
  LiteFayrekAttack.trunk: AssetImage(
    'assets/oculum/lite/fayrek-schianto-impatto-otto-direzioni-ink.webp',
  ),
  LiteFayrekAttack.bite: AssetImage(
    'assets/oculum/lite/fayrek-morso-impatto-otto-direzioni-ink.webp',
  ),
};

void _paintBestiaryBody(
  Canvas canvas,
  ui.Image atlas,
  LiteEnemyKind kind,
  LiteStride? stride,
  double time,
  double lead, {
  required bool fallen,
  required bool dashing,
  required bool striking,
  bool quiet = false,
  bool watching = false,
}) {
  final speed = stride?.speed ?? 0;
  final travel = (stride?.distance ?? 0) + speed * lead;
  final rolled = kind.armoredArmadillo && (dashing || quiet && speed > 4.6);
  final running = speed > 3.45 && !quiet;
  final strideB = (travel * (running ? 3.2 : 2.2)).floor().isOdd;
  final index = fallen
      ? 7
      : rolled || dashing
      ? 5
      : striking
      ? 6
      : speed < .08
      ? 0
      : running
      ? 3 + (strideB ? 1 : 0)
      : 1 + (strideB ? 1 : 0);
  final size = switch (kind) {
    LiteEnemyKind.fayrek => 3.22,
    LiteEnemyKind.mudBoar => 2.37,
    LiteEnemyKind.bipedMudBoar => 2.83,
    _ => kind.bellFly ? 2.30 : 2.55,
  };
  final rise = !fallen && kind.bellFly
      ? .15 +
            .031 * math.sin(time * 10) +
            (watching ? .085 * (1 + math.sin(time * 4.4)) : 0)
      : 0.0;
  const side = 256.0;
  final region = Rect.fromLTWH(
    (index % 4) * side,
    (index ~/ 4) * side,
    side,
    side,
  );
  final target = Rect.fromLTWH(
    -size / 2,
    -size * (236 / side) - rise,
    size,
    size,
  );
  canvas.save();
  if (watching && kind.armoredArmadillo && speed < .08) {
    canvas.rotate(.024 * math.sin(time * 4.4));
  }
  if (rolled && !fallen) {
    final center = -size * .242;
    canvas.translate(0, center);
    canvas.rotate(travel * 3.8);
    canvas.translate(0, -center);
  }
  canvas.drawImageRect(
    atlas,
    region,
    target,
    Paint()..filterQuality = FilterQuality.medium,
  );
  canvas.restore();
}

// Golem G and Rondine F already have canonical poses in bestiaryBodies.
AssetImage? _canonicalMotionArt(
  LiteEnemyKind kind,
  LiteEnemyLivery? livery,
  int seed,
) => switch ((kind, livery)) {
  (LiteEnemyKind.golemCarne, LiteEnemyLivery.marmo) => const AssetImage(
    'assets/oculum/lite/golem-carne-i1-motion-ink.png',
  ),
  (LiteEnemyKind.golemCarne, LiteEnemyLivery.natura) => const AssetImage(
    'assets/oculum/lite/golem-carne-j1-motion-ink.png',
  ),
  (LiteEnemyKind.rondineGuglie, LiteEnemyLivery.ocra) => const AssetImage(
    'assets/oculum/lite/rondine-guglie-i-motion-ink.png',
  ),
  (LiteEnemyKind.rondineGuglie, LiteEnemyLivery.perlaMagenta) =>
    const AssetImage('assets/oculum/lite/rondine-guglie-j-motion-ink.png'),
  (LiteEnemyKind.gambio, LiteEnemyLivery.indacoSalvia) => const AssetImage(
    'assets/oculum/lite/gambio-i-motion-ink.png',
  ),
  (LiteEnemyKind.gambio, LiteEnemyLivery.gelsoAmbra) => const AssetImage(
    'assets/oculum/lite/gambio-j-motion-ink.png',
  ),
  (LiteEnemyKind.gambio, _) when seed.isEven => const AssetImage(
    'assets/oculum/lite/gambio-c-motion-ink.png',
  ),
  _ => null,
};

const _canonicalPoseCell = 256.0;

ui.Image? _canonicalPoseAtlas(ui.Image? atlas) =>
    atlas?.width == _canonicalPoseCell * 3 &&
        atlas?.height == _canonicalPoseCell * 2
    ? atlas
    : null;

void _settleSunkenBody(
  Canvas canvas, {
  required double center,
  required double rest,
  required double tilt,
  required double thickness,
}) {
  canvas.translate(0, -rest);
  canvas.rotate(tilt);
  canvas.scale(1, thickness);
  canvas.translate(0, center);
}

void _paintCanonicalCreature(
  Canvas canvas,
  ui.Image? atlas,
  LiteEnemyKind kind,
  LiteStride? stride,
  double time,
  double lead, {
  required bool fallen,
  required double windup,
  required double release,
  bool fleeing = false,
  LiteEnemyLivery? livery,
  ui.Image? motion,
  ui.Image? variants,
  double golemLifeLossRatio = 0,
}) {
  final golem = kind == LiteEnemyKind.golemCarne;
  final fish = kind == LiteEnemyKind.rondineGuglie;
  final speed = stride?.speed ?? 0;
  final travel = (stride?.distance ?? 0) + speed * lead;
  final moving = speed > .08 && !fallen;
  final winding = windup > lead && !fallen;
  final strike = fallen ? 0.0 : math.max(0.0, release - lead);
  final pace = golem
      ? 2.3
      : fish
      ? 3.1
      : 4.7;
  final gait = (travel * pace).floor() % 4;
  final step = const [1, 0, 2, 0][gait];
  final frame = switch (kind) {
    LiteEnemyKind.golemCarne when fallen => 5,
    LiteEnemyKind.golemCarne when winding => 3,
    LiteEnemyKind.golemCarne when strike > .24 => 4,
    LiteEnemyKind.golemCarne when strike > 0 => 5,
    LiteEnemyKind.rondineGuglie when winding => windup > .22 ? 3 : 4,
    LiteEnemyKind.rondineGuglie when strike > 0 => 5,
    LiteEnemyKind.gambio when strike > 0 && !fallen => 3,
    LiteEnemyKind.gambio when fleeing && moving => gait.isEven ? 3 : 2,
    LiteEnemyKind.gambio when !moving && !fallen => switch ((time * 4).floor() %
        14) {
      10 || 11 => 4,
      12 => 5,
      _ => 0,
    },
    _ => moving ? step : 0,
  };
  final row = livery == null ? -1 : kind.canonicalLiveries.indexOf(livery);
  final useVariants = motion == null && variants != null && row >= 0;
  final body = motion ?? (useVariants ? variants : atlas);
  if (body == null) return;
  final paletteFrame = switch (kind) {
    LiteEnemyKind.golemCarne =>
      winding
          ? 1
          : strike > 0 || fallen
          ? 2
          : 0,
    LiteEnemyKind.rondineGuglie =>
      winding
          ? 1
          : strike > 0
          ? 2
          : 0,
    _ =>
      fleeing && moving
          ? (gait.isEven ? 2 : 1)
          : moving && step != 0
          ? 1
          : 0,
  };
  final index = useVariants ? row * 3 + paletteFrame : frame;
  const side = _canonicalPoseCell;
  final size = golem
      ? 3.44
      : fish
      ? 2.78
      : 1.88;
  final bob = fallen
      ? 0.0
      : fish
      ? .09 * math.sin(time * 6.2) + (winding && windup < .22 ? .09 : 0)
      : moving
      ? .035 * (1 - math.cos(travel * pace * math.pi))
      : 0.0;

  if (fish && moving && !fallen) {
    _paintSwimWake(
      canvas,
      const Offset(-.77, -.93),
      0,
      _wakePigment(livery),
      (travel * .8) % 1,
      length: .49,
    );
  }

  final region = Rect.fromLTWH(
    (index % 3) * side,
    (index ~/ 3) * side,
    side,
    side,
  );
  canvas.save();
  if (fallen && fish) {
    _settleSunkenBody(
      canvas,
      center: size * .34,
      rest: size * .09,
      tilt: .24,
      thickness: .47,
    );
  } else if (fallen) {
    canvas.translate(0, .09);
    canvas.rotate(-.11);
  } else if (fish && !winding) {
    const bodyCenter = -.96;
    canvas.translate(0, bodyCenter);
    canvas.rotate(.065 * math.sin(time * 4.8));
    canvas.translate(0, -bodyCenter);
  } else if (useVariants && golem && moving && !winding && strike <= 0) {
    canvas.rotate(.038 * math.sin(travel * 7.3));
  }
  final target = Rect.fromLTWH(-size / 2, -size * 236 / side - bob, size, size);
  canvas.drawImageRect(
    body,
    region,
    target,
    fallen
        ? (Paint()
            ..color = const Color(0x9effffff)
            ..filterQuality = FilterQuality.medium)
        : _monsterSampler,
  );
  if (golem && winding && golemLifeLossRatio > 0) {
    _paintGolemVigor(canvas, target, livery, golemLifeLossRatio);
  }
  canvas.restore();
}

final _golemMarbleVigor = (
  const Color(0xfff0e2d0),
  <Path>[
    Path()
      ..moveTo(77, 104)
      ..lineTo(88, 98)
      ..lineTo(98, 102),
    Path()
      ..moveTo(119, 111)
      ..lineTo(125, 123)
      ..lineTo(137, 130),
    Path()
      ..moveTo(189, 154)
      ..lineTo(193, 165)
      ..lineTo(203, 174),
  ],
);

final _golemRootsVigor = (
  const Color(0xffcad58d),
  <Path>[
    Path()
      ..moveTo(84, 111)
      ..quadraticBezierTo(94, 99, 104, 104),
    Path()
      ..moveTo(112, 113)
      ..quadraticBezierTo(123, 108, 132, 130),
    Path()
      ..moveTo(197, 183)
      ..quadraticBezierTo(206, 181, 209, 191)
      ..quadraticBezierTo(212, 199, 219, 199),
  ],
);

final _golemFleshVigor = (
  const Color(0xffed9a76),
  <Path>[
    Path()
      ..moveTo(76, 104)
      ..quadraticBezierTo(86, 95, 98, 99),
    Path()
      ..moveTo(115, 111)
      ..quadraticBezierTo(122, 123, 135, 128),
    Path()
      ..moveTo(190, 155)
      ..quadraticBezierTo(197, 160, 202, 174),
  ],
);

void _paintGolemVigor(
  Canvas canvas,
  Rect target,
  LiteEnemyLivery? livery,
  double lifeLossRatio,
) {
  final vigor = lifeLossRatio.clamp(0.0, 1.0).toDouble();
  final (pigment, marks) = switch (livery) {
    LiteEnemyLivery.marmo => _golemMarbleVigor,
    LiteEnemyLivery.natura => _golemRootsVigor,
    _ => _golemFleshVigor,
  };

  final brush = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final width = 2.3 + vigor * 1.6;
  canvas.save();
  canvas.translate(target.left, target.top);
  canvas.scale(target.width / _canonicalPoseCell);
  final markCount = vigor >= .55 ? 3 : 2;
  for (var index = 0; index < markCount; index++) {
    final mark = marks[index];
    brush
      ..color = const Color(0xff241c1b).withValues(alpha: .48)
      ..strokeWidth = width + 1.6;
    canvas.drawPath(mark, brush);
    brush
      ..color = pigment.withValues(alpha: .37 + vigor * .48)
      ..strokeWidth = width;
    canvas.drawPath(mark, brush);
  }
  canvas.restore();
}

Color _wakePigment(LiteEnemyLivery? livery) => switch (livery) {
  LiteEnemyLivery.ocra => const Color(0xffdac28b),
  LiteEnemyLivery.perlaMagenta => const Color(0xffefb3d9),
  _ => const Color(0xffa9e2e3),
};

void _paintSwimWake(
  Canvas canvas,
  Offset at,
  double angle,
  Color tint,
  double t, {
  required double length,
}) {
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.rotate(angle);
  final brush = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = .035
    ..color = tint.withValues(alpha: (1 - t) * .77);
  for (var streak = -1; streak <= 1; streak++) {
    final y = streak * (.18 + t * .10);
    final x = -.12 - t * .22;
    final path = Path()
      ..moveTo(x - length, y * 1.4)
      ..quadraticBezierTo(x - length * .46, y * .44, x, y);
    canvas.drawPath(path, brush);
  }
  canvas.restore();
}

void _paintGolemImpact(
  Canvas canvas,
  Offset at,
  double reach,
  LiteBestiaryCue cue,
  double t,
) {
  final rooted = cue == LiteBestiaryCue.golemRoots;
  final tint = switch (cue) {
    LiteBestiaryCue.golemMarble => const Color(0xffe2d4c6),
    LiteBestiaryCue.golemRoots => const Color(0xffa8b365),
    LiteBestiaryCue.fayrekTrunk => const Color(0xffdea476),
    LiteBestiaryCue.fayrekBite => const Color(0xfff29380),
    LiteBestiaryCue.fayrekCrash => const Color(0xffddaa75),
    LiteBestiaryCue.boarMud => const Color(0xffb67961),
    LiteBestiaryCue.boarEarth => const Color(0xffdba16f),
    LiteBestiaryCue.boarStone => const Color(0xffd6b9a2),
    _ => const Color(0xffc6856f),
  };
  final fade = 1 - t;
  final ink = const Color(0xff25181d).withValues(alpha: fade * .89);
  for (var chip = 0; chip < 9; chip++) {
    final angle = chip * 2.39996;
    final ray = Offset(math.cos(angle), math.sin(angle));
    final side = Offset(-ray.dy, ray.dx);
    final growth = .14 + math.sqrt(t) * (.54 + chip % 3 * .13);
    final point = at + ray * (reach * growth);
    final lift = math.sin(math.pi * t) * (.07 + chip % 3 * .12);
    final edge = point - Offset(0, lift);
    if (rooted) {
      final line = [
        at + ray * .17,
        at + ray * (reach * growth * .48) + side * .10,
        point - side * .08,
        point + side * .10,
      ];
      _lines(canvas, line, ink, .105 * fade + .022);
      _lines(canvas, line, tint.withValues(alpha: fade * .76), .032);
    }
    _poly(canvas, [
      edge - ray * .11,
      edge + side * .09,
      edge + ray * .15,
      edge - side * .05,
    ], ink);
    _lines(
      canvas,
      [edge + side * .09, edge + ray * .15],
      tint.withValues(alpha: fade),
      .038,
    );
    _oval(
      canvas,
      point,
      .20 + t * .26,
      .08 + t * .16,
      tint.withValues(alpha: fade * .20),
    );
  }
}

const _turrisLight = Color(0xffe6f4a8);
const _turrisBlue = Color(0xff47b8da);
const _furcaFoam = Color(0xff74e5da);

void _paintTurrisSparkWarning(
  Canvas canvas, Offset fish, LiteTurrisSpark spark, double windup,
) {
  final origin = _offset(spark.origin);
  final end = _offset(spark.end);
  final approach = origin - fish;
  final phase = (1 - windup / .69).clamp(0.0, 1.0);
  final tint = _turrisBlue.withValues(alpha: .45 + phase * .43);
  if (approach.distance > .18) {
    for (var t = .16; t < .94; t += .18) {
      _inkSlash(canvas, fish + approach * t,
          fish + approach * (t + .060), tint, .063);
    }
  }
  final axis = _offset(spark.direction);
  final side = Offset(-axis.dy, axis.dx);
  final radius = spark.halfWidth;
  final length = (end - origin).distance;
  canvas.drawLine(origin, end, Paint()
    ..color = _turrisBlue.withValues(alpha: .12 + phase * .12)
    ..strokeCap = StrokeCap.round
    ..strokeWidth = radius * 2);
  _oval(canvas, origin, .21, .21, _ink, stroke: tint, strokeWidth: .034);
  if (length <= .03) return;
  for (final edge in [-1.0, 1.0]) {
    _inkSlash(canvas, origin + side * (edge * radius),
        end + side * (edge * radius), tint.withValues(alpha: .58), .035);
  }
  _lines(canvas, [end - axis * .14 + side * .17, end,
      end - axis * .14 - side * .17], tint, .052);
}

void _paintTurrisSpark(Canvas canvas, Offset origin, Offset axis, double reach, double age) {
  if (age >= .22 || axis.distance < .01) return;
  final phase = age / .22;
  final fade = 1 - phase;
  final side = Offset(-axis.dy, axis.dx);
  final beak = origin - const Offset(0, .66) + axis * .36;
  final tip = origin - const Offset(0, .51) + axis * math.max(.37, reach);
  final forward = tip - beak;
  final bolt = [beak,
    beak + forward * .29 + side * .13,
    beak + forward * .45 - side * .10,
    beak + forward * .72 + side * .08,
    tip,
  ];
  _lines(canvas, bolt, _ink.withValues(alpha: fade * .93), .146);
  _lines(canvas, bolt, _turrisBlue.withValues(alpha: fade), .099);
  _lines(canvas, bolt, _turrisLight.withValues(alpha: fade), .038);
  for (final edge in [-1.0, 1.0]) {
    final fork = bolt[edge == -1 ? 1 : 3];
    _inkSlash(canvas, fork, fork + forward * .16 + side * (edge * .24),
        _turrisBlue.withValues(alpha: fade * .85), .050);
    final drop = beak + side * (edge * (.16 + phase * .31));
    _inkSlash(canvas, drop, drop - axis * .125, _turrisLight.withValues(alpha: fade), .046);
  }
  _oval(canvas, beak, .16 + phase * .10, .16 + phase * .10,
      _turrisLight.withValues(alpha: fade * .85));
}

void _paintFurcaSwift(Canvas canvas, Offset origin, Offset axis, double duration, double age) {
  if (duration <= 0 || age >= duration || axis.distance < .01) return;
  final t = age / duration;
  final side = Offset(-axis.dy, axis.dx);
  final tint = _furcaFoam.withValues(alpha: (1 - t) * .86);
  for (final edge in [-1.0, 1.0]) {
    for (var fin = 0; fin < 3; fin++) {
      final spread = .24 + fin * .115 + t * .18;
      final shift = .05 * math.sin(age * 88 + fin);
      final root = origin - const Offset(0, .58) - axis * (.12 + fin * .15);
      final tip = root + side * (edge * (spread + shift)) - axis * (.28 + t * .28);
      _lines(canvas, [root, root + side * edge * spread * .64, tip],
          _ink.withValues(alpha: (1 - t) * .72), .101);
      _lines(canvas, [root, root + side * edge * spread * .64, tip], tint, .048);
    }
  }
}

void _paintBestiaryCue(Canvas canvas, LiteCombatImpact impact, double age) {
  if (age < 0 || age >= .50) return;
  final at = _offset(impact.position);
  final facing = _offset(impact.end ?? impact.position) - at;
  final t = age / .50;
  final fade = 1 - t;
  final cueIndex = impact.life.toInt() - 1;
  final cue = cueIndex < 0
      ? null
      : LiteBestiaryCue.values.elementAtOrNull(cueIndex);
  switch (cue) {
    case LiteBestiaryCue.turrisSpark:
      _paintTurrisSpark(canvas, at, facing, impact.shield, age);
      return;
    case LiteBestiaryCue.furcaSwift:
      _paintFurcaSwift(canvas, at, facing, impact.shield, age);
      return;
    case LiteBestiaryCue.gambioShove:
      if (age >= .22) return;
      final side = Offset(-facing.dy, facing.dx);
      for (final edge in [-.11, 0.0, .11]) {
        final origin = at - const Offset(0, .38) + facing * (.32 + age) + side * edge;
        _inkSlash(canvas, origin, origin + facing * (.18 + impact.shield * .24),
            const Color(0xfff0cc9d).withValues(alpha: 1 - age / .22), .052);
      }
      return;
    case LiteBestiaryCue.fayrekSweep:
      final forward = facing.distance > .01 ? facing / facing.distance : const Offset(1, 0);
      final flank = Offset(-forward.dy, forward.dx);
      for (final band in [-1, 0, 1]) {
        final center = at + flank * (band * .15) + forward * t * .45;
        _inkSlash(canvas, center - flank * (.2 + t * .65),
            center + flank * (.35 + t * .60) + forward * .22,
            const Color(0xfff0ac70).withValues(alpha: fade * .88), .07);
      }
      return;
    case LiteBestiaryCue.golemImpact ||
        LiteBestiaryCue.golemMarble ||
        LiteBestiaryCue.golemRoots ||
        LiteBestiaryCue.fayrekTrunk ||
        LiteBestiaryCue.fayrekBite ||
        LiteBestiaryCue.fayrekCrash ||
        LiteBestiaryCue.boarMud ||
        LiteBestiaryCue.boarEarth ||
        LiteBestiaryCue.boarStone:
      _paintGolemImpact(canvas, at, impact.shield, cue!, t);
      return;
    case LiteBestiaryCue.waterWake ||
        LiteBestiaryCue.ochreWake ||
        LiteBestiaryCue.pearlWake:
      final livery = switch (cue) {
        LiteBestiaryCue.ochreWake => LiteEnemyLivery.ocra,
        LiteBestiaryCue.pearlWake => LiteEnemyLivery.perlaMagenta,
        _ => null,
      };
      _paintSwimWake(
        canvas,
        at,
        facing.direction,
        _wakePigment(livery),
        t,
        length: .64 + impact.shield * .50,
      );
      return;
    default:
      break;
  }
  if (impact.life == LiteBestiaryCue.gold.index + 1) {
    _paintSolrelSeal(canvas, at, t);
    return;
  }
  if (impact.life == LiteBestiaryCue.miasma.index + 1) {
    _paintMiasmaCast(canvas, at, facing, t);
    return;
  }
  if (impact.life == 1) {
    final cone = facing.distance.clamp(.15, math.pi);
    final direction = facing.direction;
    for (var band = 0; band < 3; band++) {
      final phase = (t - band * .12).clamp(0.0, 1.0);
      if (phase <= 0) continue;
      final reach = impact.shield * (.18 + .82 * phase);
      final circle = Rect.fromCircle(center: at, radius: reach);
      for (var brush = 0; brush < 6; brush++) {
        final step = cone * 2 / 6;
        final start = direction - cone + brush * step;
        final off = math.sin(brush * 4.15 + band) * .05;
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (.11 + off) * fade + .012
          ..color = const Color(0xff382024).withValues(alpha: fade * .77);
        canvas.drawArc(circle, start, step * .91, false, paint);
        paint
          ..strokeWidth = .036 + .027 * fade
          ..color = const Color(0xffdaa064).withValues(alpha: fade * .86);
        canvas.drawArc(circle, start + step * .03, step * .78, false, paint);
        final middle = start + step * .44;
        final ray = Offset(math.cos(middle), math.sin(middle));
        final glyph = at + ray * (reach + .13 * fade);
        _lines(
          canvas,
          [glyph - ray * .05, glyph + ray * (.17 + band * .035)],
          const Color(0xffffe5ad).withValues(alpha: fade * .68),
          .036,
        );
      }
    }
    return;
  }
  if (facing.distance < .01) return;
  final angle = facing.direction;
  for (var stroke = 0; stroke < 7; stroke++) {
    final skew = (stroke - 3) * .22;
    final ray = Offset(math.cos(angle + skew), math.sin(angle + skew));
    final across = Offset(-ray.dy, ray.dx);
    final chip = at + ray * impact.shield * (.25 + t * .7);
    final taper = .25 + (stroke % 3) * .095;
    _poly(canvas, [
      chip - ray * .16,
      chip + across * .11,
      chip + ray * taper,
      chip - across * .08,
    ], const Color(0xff492e29).withValues(alpha: fade * .85));
    _lines(
      canvas,
      [chip + across * .11, chip + ray * taper],
      const Color(0xffd6a479).withValues(alpha: fade),
      .039,
    );
  }
}

void _paintMiruscyrus(
  Canvas canvas,
  ui.Image atlas,
  LiteStride? stride,
  double lead, {
  required bool fallen,
  required double fallProgress,
  required bool dashing,
  required bool winding,
  required double release,
  double hurt = 0,
}) {
  const slowSteps = [1, 0, 2, 0];
  const fastSteps = [3, 4, 11, 4];
  final speed = stride?.speed ?? 0;
  final fast =
      speed >= LiteEnemyKind.miruscyrus.speed * .87 && stride?.walking != true;
  final travel = (stride?.distance ?? 0) + speed * lead;
  final step = (travel * (fast ? 4.5 : 3.8)).floor() % 4;
  final strike = math.max(0.0, release - lead);
  final frame = switch ((fallen, dashing, winding, strike)) {
    (true, _, _, _) => fallProgress < .62 ? 9 : 7,
    (_, _, _, > .115) => 6,
    (_, _, _, > 0) => 10,
    (_, true, _, _) => 8,
    (_, _, true, _) => 5,
    _ when hurt > lead => 9,
    _ when speed < .08 => 0,
    _ => (fast ? fastSteps : slowSteps)[step],
  };

  const cell = 256.0;
  const size = 3.45;
  final source = Rect.fromLTWH(
    (frame % 4) * cell,
    (frame ~/ 4) * cell,
    cell,
    cell,
  );
  const destination = Rect.fromLTWH(-size / 2, -size * 235 / cell, size, size);
  canvas.drawImageRect(atlas, source, destination, _monsterSampler);
  if (!fallen && frame == 6) {
    _paintMantisEdge(
      canvas,
      const Rect.fromLTRB(-1.47, -2.05, 1.47, -.12),
      (strike / .24).clamp(0, 1),
    );
  }
}

void _paintCostruttoMinore(
  Canvas canvas,
  ui.Image atlas,
  LiteStride? stride,
  double lead, {
  required bool fallen,
  required double fallProgress,
  required bool winding,
  required double release,
  required bool dashing,
  double hurt = 0,
}) {
  const walking = [1, 0, 2, 0];
  const running = [1, 3, 2, 3];
  final speed = stride?.speed ?? 0;
  final hurrying =
      speed >= LiteEnemyKind.costrutto.speed * .9 && stride?.walking != true;
  final travel = (stride?.distance ?? 0) + speed * lead;
  final step = (travel * (hurrying ? 3.8 : 3.1)).floor() % 4;
  final frame = switch (speed) {
    _ when fallen => fallProgress < .57 ? 6 : 7,
    _ when release > lead => 5,
    _ when winding => 4,
    _ when hurt > lead => 6,
    _ when dashing => 3,
    _ when speed < .065 => 0,
    _ => (hurrying ? running : walking)[step],
  };
  const cell = 256.0;
  const size = 2.68;
  final source = Rect.fromLTWH(
    (frame % 4) * cell,
    (frame ~/ 4) * cell,
    cell,
    cell,
  );
  const destination = Rect.fromLTWH(-size / 2, -size * 235 / cell, size, size);
  canvas.drawImageRect(atlas, source, destination, _monsterSampler);
}

void _paintSolrel(
  Canvas canvas,
  ui.Image atlas,
  LiteStride? stride,
  double time,
  double lead, {
  required bool fallen,
  required bool dashing,
  required bool winding,
  required double release,
  double hurt = 0,
}) {
  const slowWings = [2, 0, 3, 0];
  const fastWings = [4, 5, 4, 3];
  final speed = stride?.speed ?? 0;
  final travel = (stride?.distance ?? 0) + speed * lead;
  final running = speed >= 2.6 && stride?.walking != true;
  final phase = (travel * (running ? 4.8 : 3.1)).floor() % 4;
  final index = switch ((fallen, dashing, winding, release - lead)) {
    (true, _, _, _) => 11,
    (_, _, _, > 0) => 9,
    (_, _, true, _) => 8,
    (_, true, _, _) => 6 + (phase ~/ 2),
    _ when hurt > lead => 10,
    _ when speed < .08 => (time * 2.4).floor() % 2,
    _ => (running ? fastWings : slowWings)[phase],
  };
  final rise = fallen ? 0.0 : .14 + math.sin(time * 4.3) * .035;
  const size = 2.75;
  const cell = 256.0;
  canvas.drawImageRect(
    atlas,
    Rect.fromLTWH((index % 4) * cell, (index ~/ 4) * cell, cell, cell),
    Rect.fromLTWH(-size / 2, -size * 220 / cell - rise, size, size),
    _monsterSampler,
  );
}

void _paintSolrelDisc(Canvas canvas, Offset at, Offset heading, double age) {
  final left = Offset(-heading.dy, heading.dx);
  final rim = Path()
    ..moveTo((at - heading * .34).dx, (at - heading * .34).dy)
    ..quadraticBezierTo(
      (at + left * .26).dx,
      (at + left * .26).dy,
      (at + heading * .23).dx,
      (at + heading * .23).dy,
    )
    ..quadraticBezierTo(
      (at - left * .23).dx,
      (at - left * .23).dy,
      (at - heading * .34).dx,
      (at - heading * .34).dy,
    )
    ..close();
  canvas.drawPath(rim, Paint()..color = const Color(0xff37211d));
  canvas.drawPath(
    rim,
    Paint()
      ..color = const Color(0xffe69b55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .055,
  );
  _oval(canvas, at, .090, .073, const Color(0xffffe5a1));
  for (var i = 0; i < 3; i++) {
    final start = at - heading * (.36 + i * .12) + left * ((i - 1) * .064);
    final lift = math.sin(age * 13 + i * 1.19) * .037;
    _lines(
      canvas,
      [start, start - heading * (.22 - i * .022) + left * lift],
      const Color(0xffb76c3c).withValues(alpha: .88 - i * .20),
      .029 - i * .004,
    );
  }
}

void _paintSolrelSeal(Canvas canvas, Offset at, double age) {
  final fade = 1 - age;
  final ring = Rect.fromCircle(center: at, radius: .41 + age * .77);
  final brush = Paint()..style = PaintingStyle.stroke;
  for (var i = 0; i < 9; i++) {
    final angle = i * 2 * math.pi / 9 + age * .27;
    brush
      ..strokeWidth = .11 * fade + .024
      ..color = const Color(0xff3d2720).withValues(alpha: fade * .84);
    canvas.drawArc(ring, angle, .55, false, brush);
    brush
      ..strokeWidth = .045 * fade + .012
      ..color = const Color(0xffffca70).withValues(alpha: fade);
    canvas.drawArc(ring, angle + .05, .44, false, brush);
    final outward = Offset(math.cos(angle), math.sin(angle));
    final dot = at + outward * (ring.width / 2 + age * .24);
    _lines(
      canvas,
      [dot, dot + outward * (.15 + (i % 2) * .10)],
      const Color(0xffffe2a5).withValues(alpha: fade * .90),
      .035,
    );
  }
}
