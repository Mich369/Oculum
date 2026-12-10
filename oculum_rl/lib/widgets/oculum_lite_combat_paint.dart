part of 'oculum_lite_arena.dart';

void _paintInkFinish(
  Canvas canvas,
  Offset feet,
  LiteInkFinish finish,
  double motion,
) {
  if (finish == LiteInkFinish.canonica) return;
  final tone = finish.color;
  final center = feet + const Offset(0, .13);
  final extension = motion.clamp(0.0, 1.0) * .39;
  _inkSlash(
    canvas,
    center - Offset(.43 + extension, .04),
    center - const Offset(.19, .01),
    tone.withValues(alpha: .43),
    .065,
  );
  _inkSlash(
    canvas,
    center + const Offset(.18, .015),
    center + Offset(.43 + extension, -.01),
    tone.withValues(alpha: .57),
    .065,
  );
  _poly(
    canvas,
    [
      center - const Offset(0, .095),
      center + const Offset(.112, 0),
      center + const Offset(0, .095),
      center - const Offset(.112, 0),
    ],
    tone.withValues(alpha: .72),
    stroke: _ink,
    width: .030,
  );
}

double _guardCompression(LiteGuardVisual? guard) => guard == null
    ? 1
    : 1 - (guard.resistance > 0 ? .09 : 0) - .08 * guard.impact;

void _paintBlockGuard(
  Canvas canvas,
  Offset feet,
  LiteGuardVisual guard, {
  double scale = 1,
}) {
  canvas.save();
  canvas.translate(feet.dx, feet.dy);
  canvas.scale(scale, scale);
  const at = Offset(0, -.62);
  const blue = Color(0xffb7e0e8);
  const amber = Color(0xffffc481);
  final outline = Rect.fromCenter(center: at, width: 1.50, height: 1.44);
  if (guard.resistance > 0) {
    canvas.drawOval(outline, Paint()..color = blue.withValues(alpha: .07));
    final start = -.77 * math.pi;
    final sweep = 1.54 * math.pi * guard.resistance;
    for (final (color, width) in [(const Color(0xd52b2635), .114), (blue, .047)]) {
      canvas.drawArc(
        outline, start, sweep, false,
        Paint()
          ..color = color
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke,
      );
    }
  }
  if (guard.impact > 0) {
    final burst = 1 - guard.impact;
    final broken = guard.broken > 0;
    for (var i = 0; i < (broken ? 8 : 5); i++) {
      final angle = i * (broken ? 2.40 : 1.36) + .49;
      final axis = Offset(math.cos(angle), math.sin(angle));
      final inner = at + axis * (.70 + burst * (broken ? .50 : .26));
      final outer = inner + axis * (.11 + (i % 3) * .045);
      _inkSlash(canvas, inner, outer, (broken ? amber : blue)
          .withValues(alpha: guard.impact), broken ? .075 : .045);
    }
  }
  if (guard.broken > 0) {
    final fade = guard.broken;
    final stagger = (1 - fade) * .35;
    final mark = at - Offset(0, .73 + stagger);
    final color = amber.withValues(alpha: fade);
    _inkSlash(canvas, mark - const Offset(.25, .02), mark, color, .064);
    _inkSlash(canvas, mark + const Offset(.04, .02),
        mark + const Offset(.21, -.09), color, .070);
    _inkSlash(canvas, mark + const Offset(.26, .04),
        mark + const Offset(.39, .03), color, .050);
  }
  canvas.restore();
}

void _paintOpenPulse(
  Canvas canvas,
  Offset feet,
  LiteHero hero,
  double cooldown,
  int grade,
) {
  final age = LiteRun.openRecoveryFor(grade) - cooldown;
  if (age < 0 || age >= .62) return;
  final phase = age / .62;
  if (hero == LiteHero.curatorePeste) {
    _paintCorvineFeathers(canvas, feet, age);
    return;
  }
  final color = switch (hero) {
    LiteHero.evasore => const Color(0xff76dfc8),
    LiteHero.duplicatore => _violet,
    LiteHero.ashley => _ember,
    LiteHero.scostubandito => _sand,
    LiteHero.granScostumato || LiteHero.sentinella => _sand,
    LiteHero.dronePostea || LiteHero.polloMeccanico => const Color(0xff7dddf2),
    LiteHero.babyForestDemon ||
    LiteHero.curatorePeste ||
    LiteHero.lithra => _active,
    LiteHero.pyrel || LiteHero.vampiro || LiteHero.reGoblin => _ember,
    LiteHero.cavaliereLunare => const Color(0xffc0b5f0),
    LiteHero.slimeBlu => const Color(0xff8dd4fb),
    LiteHero.luce ||
    LiteHero.guardiaSolare ||
    LiteHero.eliteSolare ||
    LiteHero.guardianoSolare ||
    LiteHero.aberrazioneSolare => const Color(0xffffdda6),
    LiteHero.pollo ||
    LiteHero.demoneMinore ||
    LiteHero.demoneIntermedio ||
    LiteHero.demoneMaggiore ||
    LiteHero.diavolo => _ember,
    LiteHero.raganella => _active,
    LiteHero.pipistrello => _violet,
    LiteHero.ombra || LiteHero.veyrth || LiteHero.doppelganger => _violet,
    LiteHero.vesanybel => const Color(0xffdca66c),
    LiteHero.aerovyr => const Color(0xffa6d8ff),
    LiteHero.vedettaEiva || LiteHero.pysciwarden => const Color(0xff90d8c6),
    LiteHero.ragnoSaldatore => const Color(0xff75d9e0),
    LiteHero.rasvyr => const Color(0xffe1a788),
    LiteHero.lupoDiVaitern => const Color(0xffbbc8ee),
    LiteHero.lusierTre || LiteHero.fabbro => const Color(0xfff8cb85),
    LiteHero.gablyn => const Color(0xffe7b17b),
    LiteHero.funerys => const Color(0xffdbb5e8),
    LiteHero.solrel => const Color(0xffecc77f),
    LiteHero.moscaCampana => const Color(0xffffcf84),
    LiteHero.armadilloCorazzato => const Color(0xffdda477),
    LiteHero.pustryth => const Color(0xffcdd393),
    LiteHero.brigantePet => const Color(0xff9182ea),
    LiteHero.hires => _hiresLight,
    LiteHero.scostubanditoErrato ||
    LiteHero.scostubanditoVeteranoErrato => const Color(0xffb78ed9),
    LiteHero.assassino => const Color(0xffb5d4cc),
  };
  _paintOpenBrush(canvas, feet, hero, color, phase);
  _oval(
    canvas,
    feet,
    .68 + phase * 1.9,
    .32 + phase * .65,
    color.withValues(alpha: (1 - phase) * .13),
    stroke: color.withValues(alpha: (1 - phase) * .88),
    strokeWidth: .067,
  );
}

// Open gestures stay close to the silhouette. Combat telegraphs and damage
// areas belong to the actual abilities elsewhere in the arena.
void _paintOpenBrush(
  Canvas canvas,
  Offset feet,
  LiteHero hero,
  Color color,
  double phase,
) {
  final (count, spread, rise, turn) = switch (hero) {
    LiteHero.pyrel => (5, .92, 1.21, .51),
    LiteHero.luce || LiteHero.eliteSolare => (5, .84, 1.46, .08),
    LiteHero.lithra || LiteHero.sentinella => (5, 1.01, .47, .20),
    LiteHero.ombra || LiteHero.doppelganger => (3, .76, .92, -.66),
    LiteHero.cavaliereLunare || LiteHero.guardiaSolare => (4, .92, 1.04, -.19),
    LiteHero.reGoblin || LiteHero.granScostumato => (4, 1.14, .66, .34),
    LiteHero.vesanybel ||
    LiteHero.vedettaEiva ||
    LiteHero.aerovyr => (5, .98, 1.05, .42),
    _ => (0, 0.0, 0.0, 0.0),
  };
  final fade = (1 - phase) * (1 - phase);
  final gain = _inkEase((phase * 1.5).clamp(0.0, 1.0));
  for (var i = 0; i < count; i++) {
    final side = (i / (count - 1) - .5) * 2;
    final length = rise * (.55 + .45 * (1 - side.abs()));
    final base = feet + Offset(side * spread * (.52 + gain * .47), -.13);
    final tip = base + Offset(side * turn + .42 * turn, -length * (.44 + gain));
    final elbow = Offset.lerp(base, tip, .46)! + Offset(turn * .28, .07);
    _poly(
      canvas,
      [
        base + const Offset(-.06, .05),
        elbow + const Offset(-.08, .08),
        tip,
        elbow + const Offset(.053, -.035),
        base + const Offset(.034, .12),
      ],
      color.withValues(alpha: .83 * fade),
      stroke: _ink.withValues(alpha: .80 * fade),
      width: .038,
    );
    _inkSlash(
      canvas,
      elbow,
      tip + const Offset(-.08, .18),
      color.withValues(alpha: .85 * fade),
      .029,
    );
  }
}

Color _weaponInk(LiteWeapon weapon) => switch (weapon) {
  LiteWeapon.cheleRasvyr => const Color(0xffcf9a70),
  LiteWeapon.piccaVaitern => const Color(0xffb3d3ee),
  LiteWeapon.vergaCorvina => const Color(0xffb199b7),
  LiteWeapon.martelloForgia => const Color(0xfff0ac71),
  LiteWeapon.beccoCaverna => const Color(0xffbfa786),
  LiteWeapon.falceFunerys => const Color(0xffc7add9),
  LiteWeapon.bobinaPostea => const Color(0xff86d6de),
  LiteWeapon.armamentoNaturale => const Color(0xffb6cba8),
  LiteWeapon.spadoneBrigante => const Color(0xffa4a8f3),
  LiteWeapon.spadoneHires => const Color(0xfff0c687),
  LiteWeapon.stareyes => const Color(0xffd98fbc),
  LiteWeapon.orbita1 => const Color(0xff88c9dd),
  LiteWeapon.orbita2 => const Color(0xffacb7bd),
  LiteWeapon.orbita3 => const Color(0xffbedacd),
  LiteWeapon.orbita4 => const Color(0xffb8b4e2),
  LiteWeapon.orbita5 => const Color(0xffe6c187),
  _ => switch (weapon.relicFamily) {
    LiteRelicFamily.terramaul => const Color(0xffbca0a6),
    LiteRelicFamily.segugio => const Color(0xff79ded2),
    LiteRelicFamily.canna => const Color(0xff89cabe),
    LiteRelicFamily.spadaLusier => const Color(0xffebcc8c),
    LiteRelicFamily.mazzaGuardiano => const Color(0xffdfaa64),
    _ => _baseWeaponInk(weapon.moveset),
  },
};

Color _baseWeaponInk(LiteWeapon moveset) => switch (moveset) {
  LiteWeapon.arco => const Color(0xffe6bf81),
  LiteWeapon.spadaScudo => const Color(0xffe6d4b3),
  LiteWeapon.guanti => const Color(0xfff2a364),
  LiteWeapon.scettro => const Color(0xffc49aff),
  LiteWeapon.boomerang => const Color(0xffd3ae7a),
  LiteWeapon.chakram => const Color(0xffa0e7d3),
  LiteWeapon.falceRunica => const Color(0xff76dec5),
  LiteWeapon.doppieLame => const Color(0xffa9e3c8),
  LiteWeapon.carabinaImpulsi => const Color(0xff87deff),
  LiteWeapon.piccaOssidiana => const Color(0xffc4a2d5),
  LiteWeapon.balestraRunica => const Color(0xffa9e7ef),
  LiteWeapon.fucileScostubandito => const Color(0xffdfae68),
  LiteWeapon.pistolaRicognitore => const Color(0xffd9e1be),
  _ => _sand,
};

void _paintAttackInk(
  Canvas canvas,
  Offset feet,
  Offset aim,
  LiteWeapon weapon, {
  required double? releaseAge,
  required double windup,
  required double? springAge,
  bool guest = false,
  double? secondBladeAge,
  bool compact = false,
}) {
  if (releaseAge == null && windup <= 0 && springAge == null) return;
  final spring = springAge != null;
  if (aim.distanceSquared < .001) return;
  final forward = aim / aim.distance;
  final perpendicular = Offset(-forward.dy, forward.dx);
  final pigment = _weaponInk(spring ? LiteWeapon.guanti : weapon);
  final raised = feet - Offset(0, compact ? .99 : .81);
  final move = weapon.moveset;
  final chargeTime = weapon.chargeSeconds;
  if (windup > 0 && chargeTime > 0 && !spring && releaseAge == null) {
    final charged = (1 - windup / chargeTime).clamp(0.0, 1.0);
    final at = raised + forward * (.48 + charged * .32);
    final rim = Rect.fromCenter(
      center: at,
      width: .76 - charged * .45,
      height: .55 - charged * .32,
    );
    for (final side in [0.0, math.pi]) {
      canvas.drawArc(
        rim,
        side + charged * .65,
        .73 + charged * .43,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .02 + charged * .027
          ..color = pigment.withValues(alpha: .30 + charged * .53),
      );
    }
    for (var i = -1; i <= 1; i++) {
      final side = perpendicular * (i * (.30 - charged * .16));
      _inkSlash(
        canvas,
        at - forward * (.52 + charged * .23) + side,
        at + side * .35,
        pigment,
        .034 + charged * .028,
      );
    }
    if (move == LiteWeapon.piccaOssidiana ||
        move == LiteWeapon.balestraRunica ||
        move == LiteWeapon.carabinaImpulsi) {
      _poly(
        canvas,
        [
          at - forward * .23,
          at + perpendicular * (.06 + charged * .10),
          at + forward * (.17 + charged * .33),
          at - perpendicular * (.06 + charged * .10),
        ],
        pigment.withValues(alpha: .38 + charged * .54),
        stroke: _ink,
        width: .036,
      );
    } else {
      _oval(
        canvas,
        at,
        .12 + charged * .27,
        .08 + charged * .16,
        pigment.withValues(alpha: .38 + charged * .60),
        stroke: _ink,
        strokeWidth: .045,
      );
    }
    return;
  }

  final age = springAge ?? releaseAge;
  if (age == null) return;
  final effectScale = compact ? .76 : 1.0;
  final sweep = switch (move) {
    LiteWeapon.spadaScudo ||
    LiteWeapon.doppieLame ||
    LiteWeapon.falceRunica ||
    LiteWeapon.stareyes => true,
    _ => false,
  };
  if (sweep && !spring) {
    if (move == LiteWeapon.doppieLame) {
      _bladeRibbon(
        canvas,
        raised,
        forward,
        1.35 * effectScale,
        age,
        pigment,
        -1,
      );
      final returnAge = guest || compact ? age : secondBladeAge;
      if (returnAge != null) {
        _bladeRibbon(
          canvas,
          raised + forward * .20,
          forward,
          1.28 * effectScale,
          returnAge,
          pigment,
          1,
        );
      }
    } else {
      final reach = switch (weapon) {
        LiteWeapon.spadoneBrigante => 2.45,
        LiteWeapon.spadoneHires => 2.18,
        LiteWeapon.falceFunerys => 2.24,
        LiteWeapon.falceRunica => 2.06,
        LiteWeapon.stareyes => 1.96,
        _ => 1.76,
      };
      _bladeRibbon(
        canvas,
        raised,
        forward,
        reach * effectScale,
        age,
        pigment,
        1,
      );
    }
    return;
  }

  final phase = age / (spring ? .28 : .20);
  if (phase >= 1) return;
  final opacity = (1 - phase).clamp(0.0, 1.0);
  final leverage = switch (move) {
    LiteWeapon.carabinaImpulsi => 1.72,
    LiteWeapon.balestraRunica => 1.35,
    LiteWeapon.piccaOssidiana => 2.35,
    LiteWeapon.guanti => 1.33,
    LiteWeapon.boomerang => .98,
    LiteWeapon.fucileScostubandito => 1.53,
    LiteWeapon.pistolaRicognitore => 1.18,
    LiteWeapon.arco => .91,
    _ => 1.14,
  };
  final tip =
      raised +
      forward * (spring ? 1.50 + phase * 1.55 : leverage * effectScale);
  if (!spring) {
    switch (move) {
      case LiteWeapon.pistolaRicognitore:
        _paintMuzzleRelease(
          canvas,
          tip,
          forward,
          perpendicular,
          pigment,
          phase,
        );
        return;
      case LiteWeapon.carabinaImpulsi:
        _paintLaunchInk(
          canvas,
          tip,
          forward,
          perpendicular,
          pigment,
          phase,
          _LaunchInk.impulse,
        );
        return;
      case LiteWeapon.fucileScostubandito:
        // The same release pose covers gunfire and the short stock strike.
        // Ammo in flight owns the gunfire trail.
        _paintStockInk(canvas, tip, forward, perpendicular, pigment, phase);
        return;
      case LiteWeapon.scettro:
        if (weapon == LiteWeapon.vergaCorvina) {
          _paintCorvinaInk(canvas, tip, forward, perpendicular, pigment, phase);
        } else {
          _paintGlyphRelease(
            canvas,
            tip,
            forward,
            perpendicular,
            pigment,
            phase,
          );
        }
        return;
      case LiteWeapon.arco || LiteWeapon.balestraRunica:
        _paintLaunchInk(
          canvas,
          tip,
          forward,
          perpendicular,
          pigment,
          phase,
          move == LiteWeapon.arco ? _LaunchInk.arrow : _LaunchInk.bolt,
        );
        return;
      case LiteWeapon.boomerang || LiteWeapon.chakram:
        _paintThrowInk(
          canvas,
          tip,
          forward,
          perpendicular,
          pigment,
          phase,
          paired: move == LiteWeapon.chakram,
        );
        return;
      case LiteWeapon.piccaOssidiana:
        _paintThrustInk(
          canvas,
          tip,
          forward,
          perpendicular,
          pigment,
          phase,
          serrated: weapon == LiteWeapon.beccoCaverna,
        );
        return;
      case LiteWeapon.guanti:
        _paintBluntInk(
          canvas,
          tip,
          forward,
          perpendicular,
          pigment,
          phase,
          weapon,
        );
        return;
      default:
        return;
    }
  }
  for (var i = -1; i <= 1; i++) {
    final spread = perpendicular * (i * (.15 + phase * .14));
    final shard = tip + forward * (.37 + phase * .38) + spread;
    _inkSlash(
      canvas,
      tip - forward * (spring ? .63 : .20) + spread * .30,
      shard,
      pigment.withValues(alpha: opacity * .88),
      .057 * opacity,
    );
  }
  if (phase < .56) {
    _oval(
      canvas,
      tip,
      .24 + phase * .45,
      .19 + phase * .18,
      pigment.withValues(alpha: .58 * opacity),
      stroke: _ink,
      strokeWidth: .043,
    );
  }
}

void _paintStockInk(
  Canvas canvas,
  Offset tip,
  Offset forward,
  Offset side,
  Color pigment,
  double phase,
) {
  final fade = 1 - phase;
  _inkSlash(
    canvas,
    tip - forward * (.44 + phase * .25) - side * .25,
    tip + side * (.25 + phase * .15),
    pigment.withValues(alpha: .56 * fade),
    .075 * fade,
  );
}

enum _LaunchInk { arrow, bolt, impulse }

void _paintLaunchInk(
  Canvas canvas,
  Offset tip,
  Offset forward,
  Offset side,
  Color pigment,
  double phase,
  _LaunchInk type,
) {
  final fade = (1 - phase) * (1 - phase);
  final thickness = switch (type) {
    _LaunchInk.arrow => .026,
    _LaunchInk.bolt => .047,
    _LaunchInk.impulse => .074,
  };
  final trace = tip + forward * (.42 + phase * .56);
  _inkSlash(
    canvas,
    tip - forward * .29,
    trace,
    pigment.withValues(alpha: .88 * fade),
    thickness * fade,
  );
  if (type == _LaunchInk.impulse) {
    _inkSlash(
      canvas,
      tip - forward * .18,
      trace - forward * .10,
      const Color(0xffe6f4f4).withValues(alpha: .77 * fade),
      .022 * fade,
    );
  }
  for (final sign in const [-1.0, 1.0]) {
    final spread = type == _LaunchInk.impulse ? .30 : .17;
    final curl = tip - forward * (.30 + phase * .20) + side * sign * spread;
    _inkSlash(
      canvas,
      curl + side * sign * (.10 + phase * .20),
      tip - forward * (.05 + phase * .20) + side * sign * .04,
      pigment.withValues(alpha: fade * .65),
      .037,
    );
  }
}

void _paintCorvinaInk(
  Canvas canvas,
  Offset tip,
  Offset forward,
  Offset side,
  Color pigment,
  double phase,
) {
  final fade = (1 - phase) * (1 - phase);
  for (final (index, spread) in const [-.30, -.04, .20].indexed) {
    final feather = tip + side * spread * (1 + phase);
    final end = feather + forward * (.40 + phase * .67 - index * .07);
    _poly(
      canvas,
      [
        feather - forward * .19 - side * .06,
        end - forward * .16 - side * .08,
        end,
        end - forward * .26 + side * .14,
      ],
      pigment.withValues(alpha: .69 * fade),
      stroke: const Color(0xff271d35).withValues(alpha: .92 * fade),
      width: .037,
    );
  }
}

void _paintThrowInk(
  Canvas canvas,
  Offset tip,
  Offset forward,
  Offset side,
  Color pigment,
  double phase, {
  required bool paired,
}) {
  final fade = (1 - phase) * (1 - phase);
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..color = pigment.withValues(alpha: .88 * fade)
    ..strokeWidth = .037 + fade * .035;
  final heading = math.atan2(forward.dy, forward.dx);
  for (final hand in paired ? const [-1.0, 1.0] : const [1.0]) {
    final center = tip + forward * (.20 + phase * .43) + side * hand * .19;
    final arc = Rect.fromCenter(
      center: center,
      width: .66 + phase * .57,
      height: .44 + phase * .30,
    );
    canvas.drawArc(
      arc,
      heading + hand * (.32 + phase),
      hand * (paired ? 2.20 : 2.76),
      false,
      paint,
    );
    _inkSlash(
      canvas,
      center - forward * (.43 + phase * .36) + side * hand * .09,
      center + forward * .13 - side * hand * .16,
      pigment.withValues(alpha: .65 * fade),
      .042,
    );
  }
}

void _paintThrustInk(
  Canvas canvas,
  Offset tip,
  Offset forward,
  Offset side,
  Color pigment,
  double phase, {
  required bool serrated,
}) {
  final fade = (1 - phase) * (1 - phase);
  final outer = tip + forward * (.64 + phase * .47);
  _poly(
    canvas,
    [
      tip - forward * .93,
      tip + side * .12,
      if (serrated) tip + forward * .27 + side * .05,
      outer,
      tip + forward * .14 - side * .09,
    ],
    pigment.withValues(alpha: fade * .86),
    stroke: _ink.withValues(alpha: fade * .91),
    width: .035,
  );
  _inkSlash(
    canvas,
    tip - forward * .30,
    outer - forward * .08,
    const Color(0xffffe8d2).withValues(alpha: fade * .75),
    .023,
  );
}

void _paintBluntInk(
  Canvas canvas,
  Offset tip,
  Offset forward,
  Offset side,
  Color pigment,
  double phase,
  LiteWeapon weapon,
) {
  final fade = (1 - phase) * (1 - phase);
  final pinch = weapon == LiteWeapon.cheleRasvyr;
  final fragments = switch (weapon.relicFamily) {
    LiteRelicFamily.terramaul || LiteRelicFamily.mazzaGuardiano => 2,
    _ => 1,
  };
  for (var row = -fragments; row <= fragments; row++) {
    if (pinch && row == 0) continue;
    final skew = row * (.18 + phase * .28);
    final edge = tip + forward * (.48 + phase * .54) + side * skew;
    final point = pinch ? edge - side * (row * .09) : edge;
    _poly(
      canvas,
      [
        tip - forward * (.39 - row.abs() * .07) + side * skew * .63,
        edge - forward * .28 + side * .097,
        point,
        edge - forward * .10 - side * .13,
      ],
      pigment.withValues(alpha: fade * .78),
      stroke: _ink.withValues(alpha: fade * .86),
      width: .034,
    );
  }
}

void _paintFusionWeaponInk(Canvas canvas, LiteCombatImpact impact, double age) {
  final end = impact.end;
  final weapon = impact.fusionWeapon;
  if (end == null || weapon == null) {
    _paintFusionStrike(canvas, impact, age);
    return;
  }
  if (age < 0 || age > .26) return;
  final origin = _offset(impact.position);
  _paintAttackInk(
    canvas,
    origin,
    _offset(end) - origin,
    weapon,
    releaseAge: age * (.20 / .26),
    windup: 0,
    springAge: null,
    compact: true,
  );
}

void _paintMuzzleRelease(
  Canvas canvas,
  Offset mouth,
  Offset forward,
  Offset side,
  Color pigment,
  double phase,
) {
  final fade = 1 - phase;
  if (phase < .46) {
    final flare = 1 - phase / .46;
    _poly(
      canvas,
      [
        mouth - forward * .17,
        mouth + forward * .17 + side * .20 * flare,
        mouth + forward * (.93 + flare * .21),
        mouth + forward * .22 - side * .20 * flare,
      ],
      pigment.withValues(alpha: .96 * flare),
      stroke: _ink.withValues(alpha: .86 * flare),
      width: .046,
    );
    _inkSlash(
      canvas,
      mouth,
      mouth + forward * (.48 + flare * .36),
      const Color(0xfffff0cf).withValues(alpha: flare),
      .043,
    );
  }
  for (var i = -1; i <= 1; i++) {
    final mote =
        mouth +
        forward * (.34 + phase * (1.18 - i.abs() * .24)) +
        side * (i * (.12 + phase * .34));
    _inkSlash(
      canvas,
      mote - forward * (.12 + phase * .27),
      mote,
      pigment.withValues(alpha: fade * .80),
      .038 * fade,
    );
  }
  _oval(
    canvas,
    mouth + forward * (phase * .29),
    .12 + phase * .53,
    .11 + phase * .28,
    const Color(0xffbfaaca).withValues(alpha: .20 * fade),
  );
}

void _paintGlyphRelease(
  Canvas canvas,
  Offset tip,
  Offset forward,
  Offset side,
  Color pigment,
  double phase,
) {
  final fade = (1 - phase) * (1 - phase);
  final radius = .19 + phase * .60;
  final center = tip + forward * (phase * .39);
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(math.atan2(forward.dy, forward.dx));
  final sigil = Rect.fromCenter(
    center: Offset.zero,
    width: radius,
    height: radius * 2.3,
  );
  for (final half in [0.0, math.pi]) {
    canvas.drawArc(
      sigil,
      half + phase * .72,
      1.83,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .047 * fade
        ..color = pigment.withValues(alpha: .92 * fade),
    );
  }
  canvas.restore();
  for (final row in [-1, 0, 1]) {
    final base = center + side * (row * radius);
    _inkSlash(
      canvas,
      base,
      base + forward * (.33 + phase * .47),
      pigment.withValues(alpha: fade),
      .037,
    );
  }
}

void _paintEnemyReleaseInk(
  Canvas canvas,
  LiteEnemy enemy,
  Offset feet,
  Offset target,
  double size,
) {
  if (enemy.strikePose <= 0 ||
      enemy.chamberWarning != null ||
      enemy.banditWarden ||
      enemy.mirror != null ||
      enemy.kind == LiteEnemyKind.veyrth ||
      enemy.kind == LiteEnemyKind.arconte ||
      enemy.kind == LiteEnemyKind.aerovyr ||
      enemy.kind == LiteEnemyKind.bunnys)
    return;
  final delta = target - feet;
  if (delta.distanceSquared < .003) return;
  final axis = delta / delta.distance;
  final side = Offset(-axis.dy, axis.dx);
  final age = (.24 - enemy.strikePose).clamp(0.0, .24);
  final raised = feet - Offset(0, size * .71);
  switch (enemy.kind) {
    case LiteEnemyKind.scostubandito ||
        LiteEnemyKind.granScostumato ||
        LiteEnemyKind.ragnoSaldatore ||
        LiteEnemyKind.dronePostea ||
        LiteEnemyKind.goblinFango ||
        LiteEnemyKind.goblinColla:
      final postea =
          enemy.kind == LiteEnemyKind.ragnoSaldatore ||
          enemy.kind == LiteEnemyKind.dronePostea;
      _paintMuzzleRelease(
        canvas,
        raised + axis * size * .79,
        axis,
        side,
        postea ? _plasma : _ember,
        age / .24,
      );
    case LiteEnemyKind.diavolo || LiteEnemyKind.moscaCampana:
      _paintGlyphRelease(
        canvas,
        raised + axis * size * .43,
        axis,
        side,
        enemy.kind == LiteEnemyKind.moscaCampana ? _sand : _ember,
        age / .24,
      );
    default:
      _bladeRibbon(canvas, raised, axis, size * .87, age, _ember, 1);
  }
}

void _bladeRibbon(
  Canvas canvas,
  Offset origin,
  Offset forward,
  double reach,
  double age,
  Color color,
  double sign,
) {
  final phase = age / .23;
  if (phase >= 1) return;
  final fade = (1 - phase) * (1 - phase);
  final direction = math.atan2(forward.dy, forward.dx);
  final turn = direction + sign * (phase * .57 - .21);
  final points = <Offset>[];
  for (var index = 0; index <= 8; index++) {
    final a = turn + sign * (-1.04 + index * .24);
    points.add(
      origin + Offset(math.cos(a), math.sin(a) * .73) * (reach + phase * .23),
    );
  }
  for (var index = 8; index >= 0; index--) {
    final a = turn + sign * (-1.04 + index * .24);
    final depth = math.sin(index * math.pi / 8) * (.31 - phase * .20);
    points.add(
      origin +
          Offset(math.cos(a), math.sin(a) * .73) *
              (reach + phase * .23 - depth),
    );
  }
  _poly(
    canvas,
    points,
    color.withValues(alpha: .83 * fade),
    stroke: _ink.withValues(alpha: .80 * fade),
    width: .065,
  );
  for (var index = 1; index < 8; index += 2) {
    _inkSlash(
      canvas,
      points[index],
      points[index + 1] + forward * (phase * .18),
      color.withValues(alpha: fade),
      .021,
    );
  }
}

void _inkSlash(
  Canvas canvas,
  Offset start,
  Offset tip,
  Color pigment,
  double width,
) {
  final delta = tip - start;
  final side = delta.distanceSquared > .0001
      ? Offset(-delta.dy, delta.dx) / delta.distance * width
      : Offset.zero;
  _poly(canvas, [
    start,
    start + delta * .33 + side,
    tip,
    start + delta * .66 - side * .57,
  ], pigment);
}

void _paintBurstTrace(
  Canvas canvas,
  LiteBurstTrace trace,
  double time,
  Rect visible,
) {
  final fade = (1 - (time - trace.fadeStart) / LiteBurstTrace.fadeDuration)
      .clamp(0.0, 1.0);
  if (fade <= 0 || trace.direction.magnitude < .01) return;
  final start = _offset(trace.origin);
  final end = _offset(trace.end);
  if (!visible.overlaps(Rect.fromPoints(start, end).inflate(2.0))) return;

  final axis = _offset(trace.direction);
  final normal = Offset(-axis.dy, axis.dx);
  final (pigment, light, width) = switch (trace.kind) {
    LiteBurstKind.dash => (
      const Color(0xffba895f),
      const Color(0xfff7dcb2),
      .12,
    ),
    LiteBurstKind.phase => (
      const Color(0xff8569aa),
      const Color(0xffe0c2fc),
      .18,
    ),
    LiteBurstKind.open => (
      const Color(0xff9355bf),
      const Color(0xffffda87),
      .25,
    ),
    LiteBurstKind.veil => (
      const Color(0xff3b8b90),
      const Color(0xffa0e5dc),
      .15,
    ),
    LiteBurstKind.clash => (
      const Color(0xffa95846),
      const Color(0xffffac85),
      .13,
    ),
  };

  // Build a tapered brush edge from the movement samples. Each side keeps
  // small irregularities rather than following a constant-width pen stroke.
  if (trace.pointCount > 1) {
    for (var lane = -1; lane <= 1; lane++) {
      final centers = <Offset>[];
      final edges = <Offset>[];
      for (var i = 0; i < trace.pointCount; i++) {
        final at = _offset(trace.pointAt(i));
        final along = i / (trace.pointCount - 1);
        final grain = (i * 7 + lane + 6) % 5 / 5 - .4;
        final spread = (.20 + along * .15) * lane;
        centers.add(
          at +
              normal * (spread + grain * .09) -
              Offset(0, .14 + (lane + 1) * (.14 + along * .07)),
        );
        final taper = math.sin(math.pi * along).abs();
        edges.add(
          normal * (width * (.05 + taper * .75) * (lane == 0 ? 1.4 : .74)) -
              Offset(0, width * taper * (.24 + grain * .35)),
        );
      }
      final body = Path()
        ..addPolygon([
          for (var i = 0; i < centers.length; i++) centers[i] + edges[i],
          for (var i = centers.length - 1; i >= 0; i--) centers[i] - edges[i],
        ], true);
      canvas.drawPath(
        body,
        Paint()..color = _ink.withValues(alpha: fade * .76),
      );
      final inner = Path()
        ..addPolygon([
          for (var i = 0; i < centers.length; i++) centers[i] + edges[i] * .58,
          for (var i = centers.length - 1; i >= 0; i--)
            centers[i] - edges[i] * .58,
        ], true);
      canvas.drawPath(
        inner,
        Paint()
          ..color = (lane == 0 ? pigment : light).withValues(alpha: fade * .83),
      );
    }
  }

  if (trace.kind == LiteBurstKind.phase || trace.kind == LiteBurstKind.open) {
    // Torn, translucent marks suggest the previous pose without reading as actors.
    for (var i = trace.pointCount - 4; i > 0; i -= 4) {
      final at = _offset(trace.pointAt(i)) - const Offset(0, .43);
      final ghost = Path()
        ..moveTo(at.dx - axis.dx * .37, at.dy - axis.dy * .37)
        ..lineTo(at.dx - .10, at.dy - .63)
        ..lineTo(at.dx + .13, at.dy - .73)
        ..lineTo(at.dx + axis.dx * .28, at.dy + axis.dy * .28 - .30)
        ..lineTo(at.dx + .10, at.dy + .14)
        ..close();
      canvas.drawPath(
        ghost,
        Paint()..color = pigment.withValues(alpha: .22 * fade),
      );
    }
  }

  // Short dry-brush cuts leave gaps around the moving figure and its weapon.
  for (var i = 1; i < trace.pointCount; i += 2) {
    final step = _offset(trace.pointAt(i) - trace.pointAt(i - 1));
    if (step.distanceSquared < .002) continue;
    final tangent = step / step.distance;
    final cross = Offset(-tangent.dy, tangent.dx);
    final side = i % 4 == 1 ? 1.0 : -1.0;
    final at =
        _offset(trace.pointAt(i)) - const Offset(0, .51) + cross * (.24 * side);
    final intensity = fade * (.34 + .52 * i / trace.pointCount);
    _inkSlash(
      canvas,
      at - tangent * (.16 + (i % 3) * .06),
      at + cross * (.08 * side),
      light.withValues(alpha: intensity),
      width * .50,
    );
  }

  _paintBurstFlare(canvas, start, axis, time - trace.startedAt, pigment, light);
  if (trace.finished && (end - start).distanceSquared >= .06) {
    _paintBurstFlare(
      canvas,
      end,
      -axis,
      time - trace.fadeStart,
      pigment,
      light,
    );
  }
}

void _paintBurstFlare(
  Canvas canvas,
  Offset feet,
  Offset axis,
  double age,
  Color pigment,
  Color light,
) {
  if (age < 0 || age >= .18) return;
  final phase = age / .18;
  final fade = 1 - phase;
  final normal = Offset(-axis.dy, axis.dx);
  for (var i = -2; i <= 2; i++) {
    final root = feet - const Offset(0, .16) + normal * (i * .12);
    final outward = -axis * (.30 + (2 - i.abs()) * .10) + normal * (i * .22);
    final at = root + outward * (phase * .70);
    _inkSlash(
      canvas,
      at,
      at + outward * (.52 + fade * .62),
      pigment.withValues(alpha: fade * .88),
      .092 * fade,
    );
    _inkSlash(
      canvas,
      at,
      at + outward * .62,
      light.withValues(alpha: fade * .88),
      .039 * fade,
    );
  }
}

void _paintHitInk(
  Canvas canvas,
  Offset feet,
  LiteCombatImpact impact,
  double age,
) {
  final phase = (age / .39).clamp(0.0, 1.0);
  if (phase == 1) return;
  final fade = (1 - phase) * (1 - phase);
  final height = impact.enemyKind == null
      ? 1.16
      : _enemyHeight(impact.enemyKind!) * _enemyScale(impact.enemyKind!) * .64;
  final at = feet - Offset(0, height);
  if (impact.intangible) {
    _inkSlash(
      canvas,
      at + Offset(-.65 - phase * .59, .22),
      at + const Offset(-.14, -.04),
      const Color(0xffc19af4).withValues(alpha: fade),
      .063,
    );
    _inkSlash(
      canvas,
      at + Offset(.72 + phase * .65, -.27),
      at + const Offset(.11, .03),
      const Color(0xffc19af4).withValues(alpha: fade),
      .063,
    );
    return;
  }
  if (impact.life > 0) {
    for (var i = -1; i <= 1; i++) {
      final diagonal = i == 0 ? .65 : .38;
      final center = at + Offset(i * .18, i * .20);
      final travel = Offset(diagonal * (1 + phase * .48), -diagonal * .51);
      _inkSlash(
        canvas,
        center - travel,
        center + travel,
        const Color(0xff2c131a).withValues(alpha: .93 * fade),
        .093,
      );
      _inkSlash(
        canvas,
        center - travel * .83,
        center + travel * .91,
        const Color(0xffd55761).withValues(alpha: .91 * fade),
        .046,
      );
    }
    for (final sign in [-1.0, 1.0]) {
      final drift =
          at + Offset(sign * (.30 + phase * .77), .16 + phase * phase * .66);
      _inkSlash(
        canvas,
        drift,
        drift + Offset(sign * .12, .03 + phase * .20),
        const Color(0xffa73950).withValues(alpha: fade),
        .045,
      );
    }
  }
  if (impact.shield <= 0) return;
  for (var i = 0; i < 7; i++) {
    final a = i * math.pi * 2 / 7 + .14;
    final direction = Offset(math.cos(a), math.sin(a) * .76);
    final center = at + direction * (.44 + phase * (i.isEven ? 1.41 : 1.15));
    final side = Offset(-direction.dy, direction.dx) * (.08 + (i % 3) * .034);
    _poly(
      canvas,
      [
        center + direction * .24,
        center + side,
        center - direction * .17,
        center - side * .65,
      ],
      const Color(0xffa7dafa).withValues(alpha: fade * .93),
      stroke: const Color(0xff142d43).withValues(alpha: fade),
      width: .049,
    );
  }
}

int? _solarRow(LiteEnemyKind kind) => switch (kind) {
  LiteEnemyKind.guardiaSolare => 0,
  LiteEnemyKind.eliteSolare => 1,
  LiteEnemyKind.guardianoSolare => 2,
  LiteEnemyKind.aberrazioneSolare => 3,
  _ => null,
};

void _solarActor(
  Canvas canvas,
  ui.Image atlas,
  int row,
  double animationLead,
  LiteStride? stride,
  double windup,
  double strike,
  double hit, {
  bool hero = false,
  bool fallen = false,
  int columns = 4,
}) {
  final cell = atlas.width / columns;
  final size = hero ? 3.05 : (row == 2 ? 3.33 : 2.80);
  final anticipation = windup > 0 ? .17 + (1 - windup.clamp(0, 1)) * .05 : 0.0;
  final recoil = strike * .85;
  canvas.save();
  if (fallen) {
    canvas.rotate(-1.18);
  } else if (windup <= 0 && strike <= 0) {
    _groundedMotion(canvas, stride, animationLead, strideMetres: 1.72);
  }
  canvas.translate(recoil - anticipation, 0);
  canvas.rotate((anticipation - recoil) * .28);
  final dest = Rect.fromLTWH(-size / 2, -size, size, size);
  final ink = Paint()..filterQuality = FilterQuality.medium;
  if (hit > 0) {
    ink.colorFilter = const ColorFilter.mode(
      Color(0x47ffdc8d),
      BlendMode.srcATop,
    );
  }
  final attackRow = atlas.height >= cell * 2 && (windup > 0 || strike > 0);
  canvas.drawImageRect(
    atlas,
    Rect.fromLTWH(row * cell, attackRow ? cell : 0, cell, cell),
    dest,
    ink,
  );
  canvas.restore();
}

void _solarStairPaint(Canvas canvas, Offset at, double time) {
  final shaft = [
    at + const Offset(-1.05, -.65),
    at + const Offset(1.05, -.65),
    at + const Offset(.70, .84),
    at + const Offset(-.73, .84),
  ];
  _poly(
    canvas,
    shaft,
    const Color(0xff21181a),
    stroke: const Color(0xffa27742),
    width: .07,
  );
  for (var i = 0; i < 5; i++) {
    final width = 1.03 - i * .10;
    final center = at + Offset(0, -.64 + i * .30);
    _inkSlash(
      canvas,
      center - Offset(width, 0),
      center + Offset(width, 0),
      Color.lerp(const Color(0xfff0c16e), const Color(0xff785332), i / 5)!,
      .09,
    );
  }
  final glimmer = .38 + math.sin(time * 4.2) * .15;
  _inkSlash(
    canvas,
    shaft.first,
    shaft.last,
    const Color(0xfff7c779).withValues(alpha: glimmer),
    .07,
  );
}

void _astralWarning(Canvas canvas, LiteEnemy enemy) {
  final solar = _solarRow(enemy.kind) != null;
  final lunar =
      enemy.kind == LiteEnemyKind.custodeLunare ||
      enemy.kind == LiteEnemyKind.eliteLunare;
  if (!solar && !lunar) return;
  final start = _offset(enemy.position);
  final delta = _offset(enemy.attackTarget!) - start;
  if (delta.distance < .01) return;
  final direction = delta / delta.distance;
  final side = Offset(-direction.dy, direction.dx);
  final pigment = enemy.solarRayBurns
      ? const Color(0xffff845b)
      : solar
      ? const Color(0xffefb45d)
      : const Color(0xffad95ed);
  final phase = (1 - enemy.windup / (solar ? 1.10 : .86)).clamp(0.0, 1.0);
  final slam =
      enemy.kind == LiteEnemyKind.custodeLunare ||
      enemy.kind == LiteEnemyKind.guardianoSolare && enemy.combatCycle % 3 == 2;
  if (slam) {
    final at = start + direction * (solar ? 1.1 : .9);
    final r = solar ? 2.9 : 2.7;
    _oval(
      canvas,
      at,
      r * 2,
      r * 2,
      pigment.withValues(alpha: .07 + phase * .08),
    );
    final rect = Rect.fromCircle(center: at, radius: r);
    for (var i = 0; i < 8; i++) {
      canvas.drawArc(
        rect,
        i * math.pi / 4 + .03,
        .48,
        false,
        Paint()
          ..color = pigment.withValues(alpha: .39 + phase * .59)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .08,
      );
    }
    return;
  }
  final ranged =
      enemy.kind == LiteEnemyKind.guardianoSolare ||
      enemy.kind == LiteEnemyKind.eliteSolare;
  final span = ranged
      ? (enemy.kind == LiteEnemyKind.guardianoSolare &&
                enemy.combatCycle % 3 == 0
            ? 13.0
            : 16.0)
      : 2.3;
  final both =
      enemy.kind == LiteEnemyKind.guardianoSolare && enemy.combatCycle % 3 == 0;
  final half = both ? span * .116 : (ranged ? .23 : .53);
  final end = start + direction * span;
  if (enemy.solarRayBurns) {
    _inkSlash(
      canvas,
      start,
      end,
      pigment.withValues(alpha: .28 + phase * .51),
      .045,
    );
  }
  _poly(canvas, [
    start - side * .09,
    start + side * .09,
    end + side * half,
    end - side * half,
  ], pigment.withValues(alpha: .055 + phase * .08));
  for (final sign in [-1.0, 1.0]) {
    final from = start + side * (sign * .09);
    final to = end + side * (sign * half);
    for (var i = 0; i < 7; i++) {
      _inkSlash(
        canvas,
        Offset.lerp(from, to, i / 7)!,
        Offset.lerp(from, to, (i + .68) / 7)!,
        pigment.withValues(alpha: .36 + .52 * phase),
        .045 + .032 * phase,
      );
    }
  }
}

int? _infernalRow(LiteEnemyKind kind) => switch (kind) {
  LiteEnemyKind.demoneMinore => 0,
  LiteEnemyKind.demoneIntermedio => 1,
  LiteEnemyKind.demoneMaggiore => 2,
  LiteEnemyKind.diavolo => 3,
  LiteEnemyKind.divoramitu || LiteEnemyKind.cuccioloDivoramitu => 4,
  LiteEnemyKind.divoramituBoss => 5,
  _ => null,
};

void _burrowWarning(Canvas canvas, LiteEnemy enemy, LiteBurrow track) {
  const pigment = Color(0xffe7b582);
  if (track.exposed) {
    final at = _offset(enemy.position);
    final axis = _offset(enemy.hitboxAxis);
    final half = enemy.hitboxHalfLength;
    final radius = enemy.hitboxRadius;
    final contact = RRect.fromRectAndRadius(
      Rect.fromLTRB(-half - radius, -radius, half + radius, radius),
      Radius.circular(radius),
    );
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(math.atan2(axis.dy, axis.dx));
    canvas.drawRRect(contact, Paint()..color = const Color(0x39b85236));
    canvas.drawRRect(
      contact,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .062
        ..color = const Color(0xffc98155),
    );
    for (final side in [-1.0, 1.0]) {
      _inkSlash(
        canvas,
        Offset(side * half - .17, -radius),
        Offset(side * half + .17, radius),
        const Color(0x92edbd86),
        .065,
      );
    }
    canvas.restore();
    return;
  }
  if (track.warning <= 0) return;
  _paintPetDivoramituTrail(
    canvas,
    _offset(enemy.position),
    _offset(track.start),
    track.warning,
  );
  final axis = _offset(enemy.hitboxAxis);
  final extent = enemy.hitboxHalfLength + enemy.hitboxRadius;
  final start = _offset(track.start) - axis * extent;
  final end = _offset(track.end) + axis * extent;
  final line = end - start;
  if (line.distance < .001) return;
  final f = line / line.distance;
  final side = Offset(-f.dy, f.dx);
  final heat = (1 - track.warning / .82).clamp(0.0, 1.0);
  for (var sign in [-1.0, 1.0]) {
    final edge = side * (enemy.hitboxRadius * sign);
    _inkSlash(
      canvas,
      start + edge,
      end + edge,
      pigment.withValues(alpha: .23 + .45 * heat),
      .055,
    );
  }
  for (var i = 1; i < 10; i++) {
    final center = start + line * (i / 10);
    final jog = side * (i % 2 == 0 ? .31 : -.29);
    _inkSlash(
      canvas,
      center - f * .28 + jog,
      center + f * .27 - jog,
      pigment.withValues(alpha: .31 + .46 * heat),
      .092,
    );
  }
  _oval(
    canvas,
    end,
    .62 + heat * .31,
    .38,
    pigment.withValues(alpha: .15 + heat * .27),
    stroke: pigment,
    strokeWidth: .064,
  );
}

void _paintPetDivoramituTrail(
  Canvas canvas,
  Offset at,
  Offset target,
  double time,
) {
  final bend = target - at;
  if (bend.distance < .01) return;
  final direction = bend / bend.distance;
  final flank = Offset(-direction.dy, direction.dx);
  _oval(canvas, at, .46, .27, const Color(0x71492e40));
  for (var i = 0; i < 6; i++) {
    final along = math.min(bend.distance, .12 + i * .19);
    final drift = flank * math.sin(time * 17 + i * 1.7) * (.13 + i * .035);
    final crest = at + direction * along + drift;
    _inkSlash(
      canvas,
      crest - direction * (.24 + i * .03),
      crest + flank * .08,
      const Color(0xc7be9b78),
      .085,
    );
  }
}

void _paintDivoramituField(
  Canvas canvas,
  LiteDivoramituField field,
  double time,
) {
  final center = _offset(field.center);
  final fade = (field.remaining / .45).clamp(0.0, 1.0);
  const outer = LiteDivoramituField.radius;
  const core = LiteDivoramituField.coreRadius;
  canvas.drawCircle(
    center,
    outer,
    Paint()..color = Color.fromRGBO(63, 45, 65, .40 * fade),
  );
  canvas.drawCircle(
    center,
    core,
    Paint()..color = Color.fromRGBO(154, 69, 44, .48 * fade),
  );
  final shimmer = .76 + .24 * math.sin(time * 9);
  for (var i = 0; i < 17; i++) {
    final angle = i * math.pi * 2 / 17;
    final spoke = Offset(math.cos(angle), math.sin(angle));
    final tangent = Offset(-spoke.dy, spoke.dx);
    final rim = center + spoke * outer;
    final cracked = center + spoke * (core * (.85 + (i % 3) * .08));
    _inkSlash(
      canvas,
      rim - tangent * .23,
      rim + tangent * .28 - spoke * .19,
      const Color(0xffb99bc3).withValues(alpha: .63 * fade),
      .075,
    );
    _inkSlash(
      canvas,
      cracked,
      center + spoke * (outer * (.71 + i % 4 * .07)) + tangent * .25,
      const Color(0xffe9af78).withValues(alpha: .49 * fade * shimmer),
      .064,
    );
  }
  canvas.drawCircle(
    center,
    core,
    Paint()
      ..color = const Color(0xfff4b982).withValues(alpha: .68 * fade * shimmer)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .052,
  );
}

void _paintWeaponArtPulse(
  Canvas canvas,
  Offset at,
  Offset direction,
  LiteWeapon weapon,
  double cooldown, {
  int rank = 0,
}) {
  if (weapon.isMilestone) return;
  final time = LiteWeaponArt.weaponArtRecovery - cooldown;
  if (time < 0 || time >= .27 || direction.distance < .01) return;
  final phase = time / .27;
  final pigment = _weaponInk(weapon);
  final heading = math.atan2(direction.dy, direction.dx);
  if (weapon == LiteWeapon.spadaScudo && rank == 12) {
    final radius = 2.6 + phase * 3.6;
    final circle = Rect.fromCircle(center: at, radius: radius);
    final ink = Paint()
      ..color = pigment.withValues(alpha: 1 - phase)
      ..strokeWidth = .28 * (1 - phase) + .035
      ..style = PaintingStyle.stroke;
    canvas.drawArc(circle, heading - math.pi / 2, math.pi, false, ink);
    canvas.drawArc(
      circle.deflate(.25),
      heading - 1.45,
      2.90,
      false,
      ink..strokeWidth *= .24,
    );
    return;
  }
  final forward = direction / direction.distance;
  final side = Offset(-forward.dy, forward.dx);
  final raised = at - const Offset(0, .80);
  if (weapon == LiteWeapon.spadoneBrigante) {
    _bladeRibbon(canvas, raised, forward, 2.9 + rank * .065, time, pigment, 1);
    return;
  }
  if (weapon.moveset == LiteWeapon.piccaOssidiana) {
    _paintThrustInk(
      canvas,
      raised + forward * (2.65 + rank * .091),
      forward,
      side,
      pigment,
      phase,
      serrated: weapon == LiteWeapon.beccoCaverna,
    );
    return;
  }
  if (weapon.moveset == LiteWeapon.guanti &&
      !weapon.frontierWeapon &&
      weapon != LiteWeapon.martelloForgia) {
    final reach = (1 + phase * 2.15) * (1 + rank / 12);
    final ground = Rect.fromCenter(
      center: at,
      width: reach * 2,
      height: reach * 1.53,
    );
    final ink = Paint()
      ..color = pigment.withValues(alpha: .82 * (1 - phase))
      ..strokeWidth = .067 + .16 * (1 - phase)
      ..style = PaintingStyle.stroke;
    for (final (index, span) in const [.75, 1.7, 1.16].indexed) {
      canvas.drawArc(ground, heading + index * 2.1, span, false, ink);
    }
    return;
  }
  final radius = (.63 + phase * 1.15) * (1 + rank * .036);
  final fan = Rect.fromCircle(
    center: at - const Offset(0, .12),
    radius: radius,
  );
  for (var i = -1; i <= 1; i++) {
    final start = heading + i * .57 - .28;
    canvas.drawArc(
      fan,
      start,
      .49,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .09 - phase * .055
        ..color = pigment.withValues(alpha: (1 - phase) * .9),
    );
  }
}

void _paintEmberSentinel(Canvas canvas, Offset at, double time) {
  final tip = at - Offset(0, .83 + .085 * math.sin(time * 8));
  final drift = .10 * math.sin(time * 11);
  _oval(canvas, at, .54, .22, const Color(0x52ea621f));
  _poly(
    canvas,
    [
      tip + Offset(-.21, .12),
      tip + Offset(-.14, -.13),
      tip + Offset(drift, -.44),
      tip + Offset(.22, -.08),
      tip + Offset(.16, .19),
      tip + Offset(-.045, .25),
    ],
    const Color(0xffd85a20),
    stroke: const Color(0xff352128),
  );
  _poly(canvas, [
    tip + Offset(-.08, .14),
    tip + Offset(drift * .4, -.17),
    tip + Offset(.11, .02),
    tip + Offset(.07, .16),
  ], const Color(0xffffdfa4));
}

void _paintEmberRebirth(Canvas canvas, Offset from, Offset into, double age) {
  if (age < .19) {
    final progress = (age / .19).clamp(0.0, 1.0);
    final ember = Offset.lerp(from, into, progress)!;
    _paintEmberSentinel(canvas, ember, age);
    _inkSlash(
      canvas,
      ember - const Offset(0, .8),
      from - const Offset(0, .8),
      const Color(0xffefa56d),
      .09,
    );
    return;
  }
  final progress = ((age - .19) / .60).clamp(0.0, 1.0);
  final radius = .65 + 4.0 * progress;
  final ring = Rect.fromCenter(
    center: into,
    width: radius * 2,
    height: radius * 1.03,
  );
  for (var shard = 0; shard < 12; shard++) {
    final angle = shard * math.pi / 6;
    final paint = Paint()
      ..color = const Color(0xfff78b48).withValues(alpha: 1 - progress)
      ..strokeWidth = .26 * (1 - progress) + .035
      ..style = PaintingStyle.stroke;
    canvas.drawArc(ring, angle, .39, false, paint);
    final spark =
        into + Offset(math.cos(angle) * radius, math.sin(angle) * radius * .5);
    _inkSlash(
      canvas,
      spark,
      spark - Offset(math.sin(angle) * .20, .38 * (1 - progress)),
      const Color(0xffffc887).withValues(alpha: 1 - progress),
      .078,
    );
  }
}

Color _chamberTone(LiteEnemyKind? kind, bool awakened) => switch (kind) {
  LiteEnemyKind.luce => const Color(0xffedc780),
  LiteEnemyKind.ombra => const Color(0xffa485cc),
  _ when awakened => const Color(0xffe78067),
  _ => const Color(0xffc89868),
};

void _sweptInk(
  Canvas canvas,
  Offset a,
  Offset b,
  double width,
  Color tone,
  Paint brush,
) {
  final travel = b - a;
  if (travel.distanceSquared < .0001) return;
  final side = Offset(-travel.dy, travel.dx) / travel.distance * width;
  final ridge = a + travel * .53;
  final shoulder = a + travel * .16;
  final path = Path()
    ..moveTo((a - side * .26).dx, (a - side * .26).dy)
    ..quadraticBezierTo(
      (shoulder + side).dx,
      (shoulder + side).dy,
      (ridge + side * .72).dx,
      (ridge + side * .72).dy,
    )
    ..quadraticBezierTo(
      (b - travel * .13 + side * .42).dx,
      (b - travel * .13 + side * .42).dy,
      b.dx,
      b.dy,
    )
    ..quadraticBezierTo(
      (ridge - side * .61).dx,
      (ridge - side * .61).dy,
      (shoulder - side * .76).dx,
      (shoulder - side * .76).dy,
    )
    ..close();
  canvas.drawPath(path, brush..color = tone);
}

void _paintChamberWarning(
  Canvas canvas,
  LiteRun run,
  LiteEnemy enemy,
  LiteChamberWarning cue,
) {
  final tone = _chamberTone(enemy.kind, enemy.exalted);
  final charge = (1 - cue.remaining / 1.10).clamp(0.0, 1.0);
  final fill = charge * charge;
  final brush = Paint();
  if (cue.pattern == LiteChamberPattern.ventaglio) {
    final at = _offset(cue.origin);
    for (final angle in cue.angles) {
      final line = Offset(math.cos(angle), math.sin(angle)) * 10;
      final normal = Offset(-line.dy, line.dx) / 10;
      _sweptInk(canvas, at, at + line, .25, const Color(0xa21a1019), brush);
      _sweptInk(
        canvas,
        at - normal * .08,
        at + line * (.13 + .87 * charge),
        .092,
        tone,
        brush,
      );
      _sweptInk(
        canvas,
        at + normal * .08 + line * .13,
        at + line * .94 + normal * .08,
        .035,
        tone.withValues(alpha: .43),
        brush,
      );
    }
    return;
  }

  final origin = _offset(cue.origin);
  final trajectory = _offset(cue.target) - origin;
  final heading = math.atan2(trajectory.dy, trajectory.dx);
  const radius = LiteChamberWarning.hitRadius;
  _paintChamberTrace(canvas, run, cue, tone, charge, brush);
  for (final (index, mark) in cue.marks.indexed) {
    if (!run.canChamberStrike(mark)) continue;
    final at = _offset(mark);
    final direction = Offset(math.cos(heading), math.sin(heading));
    final normal = Offset(-direction.dy, direction.dx);
    // A soft, continuous footprint preserves the real hit radius. The dry
    // ink strokes and growing fissure above it supply charge and texture.
    canvas.drawCircle(at, radius, brush..color = const Color(0x78220e18));
    canvas.drawCircle(
      at,
      radius * (.54 + .46 * fill),
      brush..color = tone.withValues(alpha: .11 + .16 * fill),
    );
    for (var stroke = 0; stroke < 4; stroke++) {
      final drift = (stroke - 1.5) * .21;
      final start = at - direction * (.81 - stroke * .04) + normal * drift;
      final end =
          at + direction * (.52 + .09 * stroke) + normal * (drift + .14);
      _sweptInk(
        canvas,
        start,
        end,
        .08 + .013 * (stroke % 2),
        (stroke == 1 ? tone : const Color(0xff1a1016)).withValues(
          alpha: stroke == 1 ? .37 + .51 * fill : .54,
        ),
        brush,
      );
    }
    final phase = heading + (index % 3) * .34;
    final rim = Rect.fromCircle(center: at, radius: radius - .017);
    final edges = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .025 + .022 * fill
      ..strokeCap = StrokeCap.round
      ..color = tone.withValues(alpha: .63 + .24 * fill);
    canvas.drawArc(rim, phase + .15, 2.14, false, edges);
    canvas.drawArc(rim, phase + 2.62, 2.67, false, edges);
    if (fill > .36) {
      final heat = at + normal * .10 + direction * (.24 + .5 * fill);
      _sweptInk(
        canvas,
        at - direction * .5,
        heat,
        .055,
        Color.lerp(tone, const Color(0xffffe0a8), fill)!,
        brush,
      );
    }
  }
}

// Link marks only when their actual damage circles overlap. Each pattern
// retains its own direction, including the clear corridor in the Morsa.
void _paintChamberTrace(
  Canvas canvas,
  LiteRun run,
  LiteChamberWarning cue,
  Color tint,
  double charge,
  Paint brush,
) {
  final marks = cue.marks;
  if (marks.isEmpty) return;
  final ink = const Color(0xff21141d).withValues(alpha: .73);
  final light = tint.withValues(alpha: .25 + charge * .44);
  void join(int a, int b, double width, {bool jagged = false}) {
    if (!run.canChamberStrike(marks[a]) || !run.canChamberStrike(marks[b]))
      return;
    final from = _offset(marks[a]);
    final to = _offset(marks[b]);
    final delta = to - from;
    if (delta.distance >= 2 * LiteChamberWarning.hitRadius) return;
    final knot =
        Offset.lerp(from, to, .54)! +
        (jagged ? Offset(-delta.dy, delta.dx) * .16 : Offset.zero);
    _sweptInk(canvas, from, knot, width, ink, brush);
    _sweptInk(canvas, knot, to, width, ink, brush);
    final head = Offset.lerp(from, knot, .38 + .62 * charge)!;
    _sweptInk(canvas, head, to, width * .38, light, brush);
  }

  switch (cue.pattern) {
    case LiteChamberPattern.ventaglio:
      break;
    case LiteChamberPattern.croce:
      for (var arm = 1; arm < marks.length; arm++) {
        join(0, arm, .19);
      }
    case LiteChamberPattern.fenditura:
      for (var p = 0; p < marks.length - 1; p++) {
        join(p, p + 1, .19 + charge * .09, jagged: true);
      }
    case LiteChamberPattern.corona:
      for (var p = 0; p < marks.length; p++) {
        join(p, (p + 1) % marks.length, .13);
      }
    case LiteChamberPattern.morsa:
      for (var outer = 0; outer < 2; outer++) {
        join(outer, outer + 2, .18);
        join(outer + 2, outer + 4, .18);
      }
  }
}

void _paintChamberStrike(
  Canvas canvas,
  Offset at,
  LiteCombatImpact hit,
  double age,
) {
  final index = hit.life.toInt();
  if (index < 0 || index >= LiteChamberPattern.values.length) return;
  final shape = LiteChamberPattern.values[index];
  final (duration, scatter, vertical, count) = switch (shape) {
    LiteChamberPattern.ventaglio => (.39, 1.24, .63, 5),
    LiteChamberPattern.croce => (.48, .84, 1.22, 4),
    LiteChamberPattern.fenditura => (.61, 1.30, .83, 6),
    LiteChamberPattern.corona => (.69, .72, 1.36, 7),
    LiteChamberPattern.morsa => (.55, 1.11, .76, 6),
  };
  if (age > duration || age < 0) return;
  final raised = hit.shield > 0;
  final tone = _chamberTone(hit.enemyKind, raised);
  final paint = Paint();
  final axis = hit.end == null ? const Offset(1, 0) : _offset(hit.end!) - at;
  final heading = math.atan2(axis.dy, axis.dx) + (hit.life.toInt() % 4) * .26;
  final progress = (age / duration).clamp(0.0, 1.0);
  final opacity = 1 - progress;
  final flash = (1 - age / .16).clamp(0.0, 1.0);
  final bloom = 1 - opacity * opacity;
  final hue = Color.lerp(tone, const Color(0xfffce6bd), flash * .68)!;
  final ink = const Color(0xff24101a).withValues(alpha: opacity * .86);
  final radius = LiteChamberWarning.hitRadius;
  canvas.drawCircle(
    at,
    radius,
    paint..color = ink.withValues(alpha: opacity * .26),
  );
  final chips = count + (raised ? 2 : 0);
  for (var i = 0; i < chips; i++) {
    final phase = i * 2 * math.pi / chips;
    final theta =
        heading +
        phase +
        (shape == LiteChamberPattern.corona ? progress * .42 : 0);
    final direction = Offset(math.cos(theta), math.sin(theta));
    final skew = Offset(-direction.dy, direction.dx);
    final drift = ((hit.subjectId + i * 13) % 9) / 8;
    final offset = (.36 + .24 * drift) + bloom * (.58 + .34 * drift) * scatter;
    final root = at + direction * (.12 + .16 * drift);
    final point = at + direction * offset;
    final elbow = Offset.lerp(root, point, .53)! + skew * (.15 + drift * .08);
    _sweptInk(canvas, root, elbow, .058, ink, paint);
    _sweptInk(canvas, elbow, point, .045, ink, paint);
    if (i.isEven) {
      _sweptInk(
        canvas,
        elbow + skew * .024,
        point + skew * .036,
        .036,
        tone.withValues(alpha: opacity * .75),
        paint,
      );
    }
    final lift = math.sin(progress * math.pi) * (.32 + drift * .63) * vertical;
    final chip = point - Offset(0, lift);
    _sweptInk(
      canvas,
      chip - direction * (.16 + drift * .10),
      chip + direction * .075 - const Offset(0, .04),
      .051 + drift * .033,
      hue.withValues(alpha: opacity * .87),
      paint,
    );
  }
  if (flash > 0) {
    final top =
        at +
        Offset(math.cos(heading) * .34, -(.49 + flash * (raised ? 1.13 : .76)));
    _sweptInk(
      canvas,
      at + const Offset(-.28, .17),
      top,
      .32 * flash,
      ink,
      paint,
    );
    _sweptInk(
      canvas,
      at + const Offset(-.10, .04),
      top + const Offset(.052, .09),
      .12 * flash,
      hue.withValues(alpha: flash),
      paint,
    );
  }
}

(double, double, double) _lootMotion(LiteLoot loot, double time) {
  final local = time + loot.position.x * .17 + loot.position.y * .13;
  final (height, bob, pace, turn, pulse) = switch (loot.kind) {
    LiteLootKind.obser => (.125, .035, 3.5, .048, .0),
    LiteLootKind.lunarSymbol => (.24, .055, 2.65, .095, .0),
    LiteLootKind.scroll => (.23, .055, 3.1, .135, .022),
    LiteLootKind.healing => (.14, .042, 2.9, .047, .030),
    LiteLootKind.greenStone => (.16, .042, 3.8, .060, .0),
    LiteLootKind.refinedGreenGem => (.31, .066, 2.5, .095, .035),
    LiteLootKind.weapon => (.21, .050, 2.2, .176, .0),
  };
  final wave = math.sin(local * pace);
  return (
    height + bob * wave,
    turn * math.sin(local * pace + .58),
    1 + pulse * wave,
  );
}

void _paintDashSeal(
  Canvas canvas,
  Offset at,
  double facing,
  double active,
  double time,
) {
  final brush = Paint();
  final pale = Color.lerp(
    const Color(0xff785b70),
    const Color(0xffebce98),
    active,
  )!;
  final chevron = at + Offset(.06 * facing, -.026);
  _sweptInk(
    canvas,
    chevron + Offset(-.32 * facing, -.18),
    chevron + Offset(.28 * facing, .018),
    .063,
    pale,
    brush,
  );
  _sweptInk(
    canvas,
    chevron + Offset(-.32 * facing, .15),
    chevron + Offset(.28 * facing, .018),
    .063,
    pale,
    brush,
  );
  if (active <= 0) return;
  for (var spark = 0; spark < 3; spark++) {
    final phase = (time * 1.7 + spark / 3) % 1;
    final side = spark.isEven ? 1 : -1;
    final tip =
        at + Offset((.12 + phase * .78) * facing, side * (.13 + phase * .08));
    _sweptInk(
      canvas,
      tip - Offset(.27 * facing, -.03),
      tip,
      .044,
      pale.withValues(alpha: active * math.sin(math.pi * phase)),
      brush,
    );
  }
}
