part of 'oculum_lite_arena.dart';

const _suspendedVoid = Color(0xff070609);
const _trapInk = Color(0xffff694d);

const _flyingWingGroundArt = AssetImage(
  'assets/oculum/lite/terreno-ali-isole.webp',
);
const _drownedWingGroundArt = AssetImage(
  'assets/oculum/lite/terreno-ali-affogato.webp',
);

void _paintFloorWingMaterial(
  Canvas canvas,
  Rect at,
  LiteFloorWingTerrain theme,
  ui.Image? tile,
) {
  final pigment = theme == LiteFloorWingTerrain.flyingIslands
      ? const Color(0xff53506e)
      : const Color(0xff225350);
  final paint = Paint()..color = pigment;
  if (tile != null) {
    paint.shader = ui.ImageShader(
      tile,
      ui.TileMode.mirror,
      ui.TileMode.mirror,
      _floorTextureMatrix(tile, 9.0),
      filterQuality: FilterQuality.medium,
    );
  }
  canvas.drawRect(at, paint);
}



const _wingAccessoriesArt = AssetImage(
  'assets/oculum/lite/accessori-ali-canonici.webp',
);

void _paintWingProp(
  Canvas canvas,
  ui.Image atlas,
  int cell,
  Offset foot,
  double scale, {
  double opacity = 1,
}) {
  const source = 320.0;
  canvas.drawImageRect(
    atlas,
    Rect.fromLTWH((cell % 2) * source, (cell ~/ 2) * source, source, source),
    Rect.fromLTWH(foot.dx - scale / 2, foot.dy - scale * .93125, scale, scale),
    Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Colors.white.withValues(alpha: opacity),
  );
}

void _paintWingDecor(
  Canvas canvas,
  LiteRun run,
  List<LiteFloorPlatform> slabs,
  ui.Image props,
) {
  for (final slab in slabs) {
    if (slab.bridge) continue;
    final rect = _platformRect(slab);
    switch (run.floorWingTerrain(slab.sector)) {
      case LiteFloorWingTerrain.flyingIslands:
        _paintWingProp(canvas, props, 0,
          Offset(rect.right + 4.7, rect.top + 1.3), 3.8, opacity: .33);
        _paintWingProp(canvas, props, 0,
          Offset(rect.left + 6.3, rect.top + 2.35), 3.25);
        _paintWingProp(canvas, props, 1,
          Offset(rect.right - 4.0, rect.top + 2.35), 3.55);
      case LiteFloorWingTerrain.drownedRealm:
        _paintWingProp(canvas, props, 2,
          Offset(rect.center.dx + 3.0, rect.top + .22), 4.45);
        _paintWingProp(canvas, props, 3,
          Offset(rect.left + 4.0, rect.top + .28), 3.5);
        _paintWingProp(canvas, props, 3,
          Offset(rect.right - 3.25, rect.top + .15), 3.9, opacity: .87);
      case LiteFloorWingTerrain.local:
        break;
    }
  }
}

void _paintWingAtmosphere(
  Canvas canvas,
  LiteRun run,
  Rect visibility,
  double time,
) {
  if (!run.hasFloorWings) return;
  for (final slab in run.visibleSuspendedPlatforms) {
    final theme = run.floorWingTerrain(slab.sector);
    if (slab.bridge || theme == LiteFloorWingTerrain.local) continue;
    final room = _platformRect(slab);
    if (!visibility.overlaps(room.inflate(1.5))) continue;
    if (theme == LiteFloorWingTerrain.flyingIslands) {
      canvas.save();
      canvas.clipRect(room.inflate(1.9));
      for (var band = 0; band < 3; band++) {
        final drift = math.sin(time * .47 + band * 1.45);
        final center = Offset(
          room.left + room.width * (.22 + band * .28) + drift * 1.4,
          room.top - .32 + band * .76,
        );
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.scale(room.width * .32, 1.65);
        canvas.drawCircle(Offset.zero, 1, Paint()
          ..shader = ui.Gradient.radial(
            Offset.zero, 1,
            [const Color(0x4a8783b1), const Color(0x008783b1)],
          ));
        canvas.restore();
      }
      canvas.restore();
      continue;
    }
    canvas.save();
    canvas.clipRect(room);
    canvas.drawRect(room, Paint()..shader = ui.Gradient.linear(
      room.topCenter, room.bottomCenter,
      [const Color(0x362d7878), const Color(0x17205267)],
    ));
    final flow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = .028;
    for (var i = 0; i < 8; i++) {
      final phase = ((time * .42 + i * .151) % 1 + 1) % 1;
      final start = Offset(
        room.left - 2 + (room.width + 4) * phase,
        room.top + 1.1 + (room.height - 1.7) * i / 8,
      );
      flow.color = const Color(0xff6ed5cc).withValues(
        alpha: math.sin(phase * math.pi) * (.065 + (i % 3) * .014),
      );
      canvas.drawPath(
        Path()
          ..moveTo(start.dx, start.dy)
          ..cubicTo(
            start.dx + .53, start.dy - .14,
            start.dx + 1.55, start.dy + .24,
            start.dx + 2.55, start.dy + .14,
          ),
        flow,
      );
    }
    canvas.restore();
  }
}

const _cloudCyan = Color(0xff79d3d9);

void _paintCloudWeatherTerrain(Canvas canvas, LiteRun run, Rect visible) {
  if (run.cloudWeatherPhase == LiteCloudWeatherPhase.storm &&
      run.usesSuspendedFloor) {
    _paintDistantCloudStorm(canvas, run, visible);
  }
}

void _paintCloudShelterSignal(Canvas canvas, LiteBush bush) {
  final at = _offset(bush.center);
  final footprint = Rect.fromCenter(
    center: at,
    width: bush.radiusX * 2,
    height: bush.radiusY * 2,
  );
  canvas.drawOval(
    footprint,
    Paint()
      ..color = _cloudCyan.withValues(alpha: .79)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .061,
  );
  final sign = at + Offset(0, bush.radiusY * .55);
  canvas.drawCircle(sign, .25, Paint()..color = const Color(0xe521343d));
  _lines(
    canvas,
    [
      sign + const Offset(-.13, .02),
      sign + const Offset(0, -.12),
      sign + const Offset(.13, .02),
    ],
    const Color(0xffc7eded),
    .049,
  );
  _lines(
    canvas,
    [
      sign + const Offset(-.080, .008),
      sign + const Offset(-.080, .108),
      sign + const Offset(.080, .108),
      sign + const Offset(.080, .008),
    ],
    const Color(0xffc7eded),
    .031,
  );
}

void _paintDistantCloudStorm(Canvas canvas, LiteRun run, Rect visible) {
  const horizontal = 10.0, vertical = 8.0;
  final world = Rect.fromLTWH(0, 0, run.width, run.height).deflate(1.0);
  final view = visible.intersect(world);
  if (view.isEmpty) return;
  final ledges = [
    for (final platform in run.visibleSuspendedPlatforms)
      _platformRect(platform).inflate(1.2),
  ];
  final flash = (run.cloudWeatherFlash * 3.8).clamp(0.0, 1.0);
  final shade = _cloudCyan.withValues(alpha: .16 + .10 * flash);
  for (var y = ((view.top - 4.5) / vertical).ceil() * vertical + 4.5;
      y < view.bottom;
      y += vertical) {
    for (var x = ((view.left - 3.2) / horizontal).ceil() * horizontal + 3.2;
        x < view.right;
        x += horizontal) {
      final at = Offset(x, y);
      final area = Rect.fromCenter(center: at, width: 1.5, height: 1.7);
      if (ledges.any((ledge) => ledge.overlaps(area))) continue;
      final hand = ((x / horizontal).floor() + (y / vertical).floor()).isEven
          ? 1.0
          : -1.0;
      final upper = at + Offset(-.34 * hand, -.68);
      final fork = at + Offset(.19 * hand, -.14);
      final step = at + Offset(-.04 * hand, .05);
      final tip = at + Offset(.39 * hand, .67);
      _lines(canvas, [upper, fork, step, tip], shade, .047);
      _lines(
        canvas,
        [fork, at + Offset(.45 * hand, .12), at + Offset(.62 * hand, .36)],
        shade.withValues(alpha: .12),
        .031,
      );
    }
  }
}

void _paintCloudWeatherStrikes(
  Canvas canvas,
  LiteRun run,
  Rect visible, {
  required bool reducedMotion,
}) {
  final flash = run.cloudWeatherFlash;
  if (flash <= 0) return;
  final opacity = reducedMotion ? .72 : (flash * 4.2).clamp(0.0, 1.0);
  final ink = _cloudCyan.withValues(alpha: opacity);
  final rim = Paint()
    ..color = ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = .065;
  final core = const Color(0xffe6f4ff).withValues(alpha: opacity);
  for (final strike in run.cloudWeatherStrikes) {
    final at = _offset(strike);
    if (!visible.inflate(2.4).contains(at)) continue;
    canvas.drawOval(Rect.fromCenter(center: at, width: .86, height: .50), rim);
    if (reducedMotion) continue;
    final path = [
      at + const Offset(-.68, -2.55),
      at + const Offset(.21, -1.86),
      at + const Offset(-.05, -1.30),
      at + const Offset(.44, -.72),
      at,
    ];
    _lines(canvas, path, ink.withValues(alpha: opacity * .44), .22);
    _lines(canvas, path, core, .064);
  }
}

void _paintCloudWeatherBanner(
  Canvas canvas,
  Size size,
  LiteRun run,
  math.Point<double> local,
) {
  final phase = run.cloudWeatherPhase;
  if (phase == LiteCloudWeatherPhase.quiet || size.width < 120) return;
  final copy = run.isCloudWeatherSheltered(local)
      ? 'Al riparo'
      : phase == LiteCloudWeatherPhase.warning
      ? 'Tempesta in arrivo. Cerca un riparo.'
      : 'Tempesta. Entra in un riparo.';
  final color = const Color(0xffb7e9ed);
  final label = TextPainter(
    text: TextSpan(
      text: copy,
      style: TextStyle(
        color: color,
        fontFamily: 'Poppins',
        fontSize: size.width < 400 ? 12 : 14,
        fontWeight: FontWeight.w600,
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: size.width - 44);
  final plate = Rect.fromCenter(
    center: Offset(size.width / 2, 28 + label.height / 2),
    width: label.width + 22,
    height: label.height + 13,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(plate, const Radius.circular(6)),
    Paint()..color = const Color(0xeb17292f),
  );
  label.paint(canvas, plate.center - Offset(label.width / 2, label.height / 2));
  label.dispose();
}

Rect _platformRect(LiteFloorPlatform platform) =>
    Rect.fromLTRB(platform.left, platform.top, platform.right, platform.bottom);

/// Render from the same surface rectangles the engine uses for movement.
void _paintSuspendedTerrain(
  Canvas canvas,
  LiteRun run,
  VoidCallback ground, {
  ui.Image? flyingWing,
  ui.Image? drownedWing,
  ui.Image? wingProps,
}) {
  final world = Rect.fromLTWH(0, 0, run.width, run.height);
  canvas.drawRect(world, Paint()..color = _suspendedVoid);
  final finish = _groundFinish(run);
  final rng = math.Random(run.seed ^ (run.stage * 3079) ^ (run.actRoom * 41));
  final slabs = run.visibleSuspendedPlatforms;
  if (slabs.isEmpty) return;
  var outline = Path()..addRect(_platformRect(slabs.first));
  for (final slab in slabs.skip(1)) {
    outline = Path.combine(
      PathOperation.union,
      outline,
      Path()..addRect(_platformRect(slab)),
    );
  }

  // Leave the gaps almost black. A few broken silhouettes sit far below the
  // playable ledges and share none of the unbroken highlights of solid ground.
  final stone = Color.lerp(_suspendedVoid, finish.shade, .36)!;
  for (var i = 0; i < 85; i++) {
    final at = Offset(
      rng.nextDouble() * world.width,
      rng.nextDouble() * world.height,
    );
    if (outline.contains(at)) continue;
    final span = .07 + rng.nextDouble() * .28;
    _poly(canvas, [
      at + Offset(-span, 0),
      at + Offset(-span * .23, -span * .38),
      at + Offset(span * .48, -span * .25),
      at + Offset(span, span * .16),
      at + Offset(span * .18, span * .47),
    ], stone);
  }

  // The silhouette recedes downward from the real collision edge. Side
  // facets are painted only where there is exposed air beside the land.
  const fall = Offset(.26, 1.32);
  final side = Color.lerp(finish.shade, _suspendedVoid, .49)!;
  canvas.drawPath(
    outline.shift(fall * 1.32),
    Paint()..color = const Color(0xff0d0a10),
  );
  canvas.drawPath(outline.shift(fall), Paint()..color = side);
  for (final contour in outline.computeMetrics()) {
    for (
      var depth = .20;
      depth < contour.length;
      depth += .50 + rng.nextDouble() * .33
    ) {
      final tangent = contour.getTangentForOffset(depth);
      if (tangent == null) continue;
      final at = tangent.position;
      final axis = tangent.vector;
      var outside = Offset(-axis.dy, axis.dx);
      if (outline.contains(at + outside * .10)) outside = -outside;
      if ((outside.dx * fall.dx + outside.dy * fall.dy) < .05) continue;
      final width = .18 + rng.nextDouble() * .31;
      final reach = .48 + rng.nextDouble() * .50;
      final shade = Color.lerp(
        finish.shade,
        finish.pigment,
        .06 + rng.nextDouble() * .14,
      )!.withValues(alpha: .47);
      _poly(canvas, [
        at - axis * width * .75,
        at + axis * width + fall * .06,
        at + axis * width * .78 + fall * reach,
        at - axis * width * .16 + fall * (reach * .89),
        at - axis * width * .60 + fall * (reach * .45),
      ], shade);
    }
  }

  canvas.save();
  canvas.clipPath(outline);
  ground();
  if (run.hasFloorWings) {
    for (final slab in slabs) {
      final theme = run.floorWingTerrain(slab.sector);
      if (theme == LiteFloorWingTerrain.local) continue;
      _paintFloorWingMaterial(
        canvas, _platformRect(slab), theme,
        theme == LiteFloorWingTerrain.flyingIslands ? flyingWing : drownedWing,
      );
    }
  }
  for (final slab in slabs) {
    if (slab.bridge) _paintSuspendedBridge(canvas, _platformRect(slab), finish);
  }
  canvas.restore();
  if (run.hasFloorWings && wingProps != null) {
    _paintWingDecor(canvas, run, slabs, wingProps);
  }
  canvas.drawPath(
    outline,
    Paint()
      ..style = PaintingStyle.stroke
      ..color = _suspendedVoid
      ..strokeWidth = .12,
  );
  canvas.drawPath(
    outline.shift(const Offset(.0, -.018)),
    Paint()
      ..style = PaintingStyle.stroke
      ..color = finish.pigment.withValues(alpha: .72)
      ..strokeWidth = .037,
  );
}

class _HiddenSupportReveal {
  (int, String, int, LiteFloorPlatform)? _last;
  double _entered = 0;

  void paint(
    Canvas canvas,
    LiteRun run,
    int actorId,
    double time, {
    required bool reducedMotion,
  }) {
    final plate = run.hiddenTreasureSupportUnder(actorId);
    if (plate == null) {
      _last = null;
      return;
    }
    final key = (run.seed, run.inputArena, actorId, plate);
    if (_last != key || time < _entered) {
      _last = key;
      _entered = time;
    }
    final age = math.max(0.0, time - _entered);
    final reveal = reducedMotion ? 1.0 : (.14 + age / .30).clamp(0.0, 1.0);
    final rect = _platformRect(plate);
    final finish = _groundFinish(run);
    final shale = Color.lerp(_suspendedVoid, finish.shade, .76)!;
    final chalk = Color.lerp(finish.pigment, const Color(0xffdbc2ac), .42)!;

    canvas.drawRect(
      rect.shift(Offset(.09, .40 * reveal)),
      Paint()..color = _suspendedVoid.withValues(alpha: .90 * reveal),
    );
    canvas.drawRect(
      rect.shift(Offset(.04, .23 * reveal)),
      Paint()..color = shale.withValues(alpha: .76 * reveal),
    );
    canvas.drawRect(
      rect,
      Paint()..color = shale.withValues(alpha: .98 * reveal),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .045
        ..color = chalk.withValues(alpha: .27 + .49 * reveal),
    );

    canvas.save();
    canvas.clipRect(rect.deflate(.04));
    final hatch = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = .031
      ..color = chalk.withValues(alpha: .26 * reveal);
    for (var y = rect.top + .13; y < rect.bottom; y += .19) {
      final margin = .12 + .14 * math.sin(y * 4.2).abs();
      final length = (.34 + .29 * math.sin(y * 7).abs()) * reveal;
      final left = Offset(rect.left + margin, y);
      final right = Offset(rect.right - margin, y);
      canvas.drawLine(left, left + Offset(length, -.26), hatch);
      canvas.drawLine(right, right - Offset(length, .26), hatch);
    }
    if (!reducedMotion && age < .48) {
      final fade = 1 - age / .48;
      for (var i = 0; i < 10; i++) {
        final phase = (i * .618) % 1;
        final rise = age * (.5 + phase);
        final y = rect.top + (rect.height - .32) * phase + .2;
        final x = i.isEven ? rect.left : rect.right;
        final drift = (i.isEven ? 1 : -1) * (.10 + rise);
        canvas.drawCircle(
          Offset(x + drift, y - rise),
          .025 + .028 * phase,
          Paint()..color = chalk.withValues(alpha: fade * (.46 + .25 * phase)),
        );
      }
    }
    canvas.restore();
  }
}

void _paintSuspendedBridge(Canvas canvas, Rect deck, _GroundFinish finish) {
  final alongX = deck.width > deck.height;
  final length = alongX ? deck.width : deck.height;
  final width = alongX ? deck.height : deck.width;
  if (length < 1.2 || width < .50) return;
  final origin = alongX ? deck.centerLeft : deck.topCenter;
  final axis = alongX ? const Offset(1, 0) : const Offset(0, 1);
  final side = alongX ? const Offset(0, 1) : const Offset(1, 0);
  final plank = Paint()..color = finish.shade.withValues(alpha: .32);
  final seam = Paint()
    ..color = _suspendedVoid.withValues(alpha: .63)
    ..strokeWidth = .038;
  final iron = Paint()..color = finish.pigment.withValues(alpha: .56);
  canvas.drawRect(deck.deflate(.085), plank);
  final gap = finish.grain == _GroundGrain.brass ? .81 : .53;
  for (var offset = gap; offset < length - .19; offset += gap) {
    final edge = origin + axis * offset;
    final inset = side * (width * .5 - .14);
    canvas.drawLine(edge - inset, edge + inset, seam);
    canvas.drawCircle(edge - inset + axis * .07, .039, iron);
    canvas.drawCircle(edge + inset + axis * .07, .039, iron);
  }
}

void _paintSuspendedTrap(Canvas canvas, LiteFloorTrap trap, double time) {
  final at = _offset(trap.position);
  final rise = trap.eruption;
  const outline = Color(0xff21191d);
  const stone = Color(0xff745a5d);
  const edge = Color(0xffbb8f76);
  for (var part = 0; part < 5; part++) {
    final angle = part * 2.4 + trap.position.x;
    final base = at + Offset(math.cos(angle) * .39, math.sin(angle) * .25);
    final tip = base + Offset((part.isEven ? -.11 : .10), -.18);
    _poly(
      canvas,
      [base + const Offset(-.10, .04), tip, base + const Offset(.12, .03)],
      stone,
      stroke: outline,
      width: .043,
    );
    canvas.drawLine(
      tip,
      base,
      Paint()
        ..color = edge
        ..strokeWidth = .023,
    );
  }
  if (!trap.active || rise <= 0) return;

  final area = Rect.fromCircle(center: at, radius: trap.radius);
  final fracture = Paint()
    ..color = outline.withValues(alpha: .75 * rise)
    ..strokeWidth = .05;
  for (var branch = 0; branch < 6; branch++) {
    final angle = branch * math.pi / 3 + trap.position.y;
    final ray = Offset(math.cos(angle), math.sin(angle));
    final near = at + ray * (trap.radius * .34);
    final bend = near + Offset(-ray.dy, ray.dx) * .14;
    canvas.drawLine(near, bend, fracture);
    canvas.drawLine(bend, at + ray * (trap.radius * .9), fracture);
  }
  canvas.drawOval(
    area,
    Paint()
      ..color = _trapInk.withValues(alpha: rise * .30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .04,
  );
  final tip = at + Offset(-.28 * rise, -1.62 * rise);
  final leftFoot = at + Offset(-.38 * rise, .06);
  final rightFoot = at + Offset(.43 * rise, .08);
  final ridge = at + Offset(.07 * rise, -.47 * rise);
  _poly(
    canvas,
    [leftFoot, tip, ridge, rightFoot, at + const Offset(.13, .21)],
    const Color(0xff57807e),
    stroke: outline,
    width: .069,
  );
  _poly(canvas, [leftFoot, tip, ridge], const Color(0xffa1bbb0));
  _lines(
    canvas,
    [tip, tip + (ridge - tip) * .69],
    const Color(0xffd7d2ad),
    .047,
  );
  for (var part = 0; part < 8; part++) {
    final angle = part * 2.4 + trap.position.y;
    final flicker = (1 + math.sin(time * 14 + part * 1.3)) / 2;
    final dust =
        at +
        Offset(math.cos(angle), math.sin(angle)) *
            (trap.radius * (.26 + .57 * rise)) -
        Offset(0, .36 * rise * flicker);
    canvas.drawCircle(
      dust,
      .027 + .032 * flicker,
      Paint()..color = edge.withValues(alpha: rise * .85),
    );
  }
}

void _drawChestCell(
  Canvas canvas,
  ui.Image? atlas,
  int frame, {
  double alpha = 1,
}) {
  const size = 1.90;
  final art = atlas;
  if (art != null) {
    final tile = art.width / 4;
    canvas.drawImageRect(
      art,
      Rect.fromLTWH(tile * frame, 0, tile, art.height.toDouble()),
      const Rect.fromLTWH(-size / 2, -size + .1, size, size),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Colors.white.withValues(alpha: alpha),
    );
    return;
  }
  // Keep the chest recognizable while its raster is still decoding.
  final wood = const Color(0xff7a503b).withValues(alpha: alpha);
  final metal = const Color(0xffc9a673).withValues(alpha: alpha);
  _poly(
    canvas,
    const [
      Offset(-.68, -.65),
      Offset(-.52, -.94),
      Offset(.49, -.94),
      Offset(.69, -.65),
      Offset(.62, -.08),
      Offset(-.60, -.08),
    ],
    wood,
    stroke: _suspendedVoid,
    width: .07,
  );
  _lines(canvas, const [Offset(-.61, -.61), Offset(.65, -.61)], metal, .084);
  if (frame > 1) {
    _poly(
      canvas,
      const [
        Offset(-.53, -.58),
        Offset(-.32, -.39),
        Offset(-.15, -.52),
        Offset(.10, -.40),
        Offset(.30, -.54),
        Offset(.51, -.59),
        Offset(.51, -.30),
        Offset(-.48, -.31),
      ],
      const Color(0xff341a26),
      stroke: metal,
      width: .036,
    );
  }
}

void _paintSuspendedChest(
  Canvas canvas,
  Offset at,
  LiteFloorChest chest,
  ui.Image? art, {
  required bool stone,
}) {
  final spent = chest.state != LiteFloorChestState.closed;
  _shadow(canvas, at, .78, .28, alpha: .73);
  canvas.save();
  canvas.translate(at.dx, at.dy);
  if (stone) {
    _paintCloudStoneChest(canvas, spent);
  } else {
    _drawChestCell(canvas, art, spent ? 1 : 0, alpha: spent ? .74 : 1);
  }
  canvas.restore();
}

void _paintCloudStoneChest(Canvas canvas, bool open) {
  const edge = Color(0xff211d28);
  const front = Color(0xff575262);
  const light = Color(0xffaca0b0);
  const slate = Color(0xff837b8d);

  if (open) {
    _poly(
      canvas,
      const [
        Offset(-.60, -.59),
        Offset(-.51, -1.11),
        Offset(-.38, -1.24),
        Offset(.39, -1.20),
        Offset(.59, -1.06),
        Offset(.62, -.60),
      ],
      front,
      stroke: edge,
      width: .067,
    );
    _lines(
      canvas,
      const [Offset(-.43, -1.11), Offset(.32, -1.10), Offset(.48, -1.01)],
      slate,
      .052,
    );
  }
  _poly(
    canvas,
    const [
      Offset(-.74, -.51),
      Offset(-.55, -.77),
      Offset(.49, -.77),
      Offset(.75, -.52),
      Offset(.67, -.17),
      Offset(.48, -.04),
      Offset(-.58, -.05),
      Offset(-.71, -.16),
    ],
    front,
    stroke: edge,
    width: .062,
  );
  _poly(
    canvas,
    const [Offset(.45, -.48), Offset(.75, -.52), Offset(.67, -.17),
      Offset(.48, -.04)],
    const Color(0xff3d3847),
  );
  _poly(
    canvas,
    const [
      Offset(-.64, -.52),
      Offset(-.48, -.69),
      Offset(.46, -.69),
      Offset(.64, -.51),
      Offset(.43, -.41),
      Offset(-.50, -.41),
    ],
    open ? const Color(0xff262330) : slate,
    stroke: open ? slate : edge,
    width: .052,
  );
  if (!open) {
    _poly(
      canvas,
      const [
        Offset(-.74, -.50),
        Offset(-.65, -.68),
        Offset(-.48, -.91),
        Offset(-.12, -.98),
        Offset(.45, -.93),
        Offset(.63, -.81),
        Offset(.74, -.52),
        Offset(.47, -.46),
        Offset(-.53, -.46),
      ],
      slate,
      stroke: edge,
      width: .061,
    );
    _lines(
      canvas,
      const [Offset(-.62, -.65), Offset(-.44, -.87), Offset(-.12, -.94),
        Offset(.39, -.90)],
      light,
      .035,
    );
  }
  // Tool marks and the staggered face suggest heavy, layered slate.
  _lines(
    canvas,
    const [
      Offset(-.61, -.24),
      Offset(-.43, -.29),
      Offset(-.11, -.26),
      Offset(.13, -.31),
      Offset(.42, -.27),
    ],
    edge,
    .034,
  );
  _lines(
    canvas,
    const [Offset(-.54, -.17), Offset(-.29, -.14), Offset(.04, -.17)],
    light.withValues(alpha: .44),
    .022,
  );
  if (!open) {
    _poly(
      canvas,
      const [Offset(0, -.54), Offset(.105, -.44), Offset(0, -.335),
        Offset(-.105, -.44)],
      const Color(0xffaaa4b9),
      stroke: edge,
      width: .035,
    );
  }
}

void _paintSuspendedMimic(
  Canvas canvas,
  Offset at,
  LiteEnemy enemy,
  ui.Image? atlas,
  Offset? aim,
  double time,
  double flight,
) {
  final preparing = enemy.attacking && enemy.hp > 0;
  final snapping = enemy.strikePose > 0 && enemy.hp > 0;
  final walking = enemy.stride.strength > .08 && enemy.hp > 0;
  final toss = flight * (1 - flight) * 1.8;
  final bounce = walking ? math.sin(time * 15).abs() * .14 : 0.0;
  final facing = (aim?.dx ?? at.dx) < at.dx ? -1.0 : 1.0;
  _shadow(canvas, at, .75, .27, alpha: .62 - toss * .24);
  canvas.save();
  canvas.translate(
    at.dx + (snapping ? facing * .14 : 0),
    at.dy - toss - bounce,
  );
  if (enemy.hp <= 0) {
    canvas.rotate(facing * .22);
  } else if (preparing) {
    canvas.rotate(facing * (.05 + math.sin(time * 38) * .025));
  } else if (walking) {
    canvas.rotate(math.sin(time * 15) * .061);
  }
  canvas.scale(
    facing *
        (preparing
            ? .90
            : snapping
            ? 1.06
            : 1),
    preparing
        ? 1.07
        : snapping
        ? .99
        : 1,
  );
  _drawChestCell(
    canvas,
    atlas,
    enemy.hp <= 0
        ? 3
        : preparing
        ? 2
        : 3,
    alpha: enemy.hp <= 0 ? .78 : 1,
  );
  canvas.restore();
  if (enemy.hp > 0) {
    _health(
      canvas,
      at - const Offset(0, 1.65),
      enemy.hp / enemy.maxHp,
      1,
      _LifeBarRole.enemy,
    );
  }
  if (snapping) {
    final start = at + Offset(facing * .42, -.69);
    final end = at + Offset(facing * .89, -.50);
    _sweptInk(canvas, start, end, .054, const Color(0xfff7b68a), Paint());
  }
}

void _paintHiddenTreasurePlate(Canvas canvas, LiteHiddenTreasurePlate plate) {
  final at = _offset(plate.position);
  canvas.save();
  canvas.translate(at.dx, at.dy);
  _oval(canvas, const Offset(.025, .06), .52, .26, const Color(0x7b080708));
  final slate = plate.pressed
      ? const Color(0xff615d60)
      : const Color(0xff38343c);
  _poly(
    canvas,
    const [
      Offset(-.41, -.09),
      Offset(-.26, -.24),
      Offset(.20, -.28),
      Offset(.42, -.13),
      Offset(.36, .12),
      Offset(.28, .20),
      Offset(-.19, .23),
      Offset(-.39, .12),
    ],
    slate,
    stroke: const Color(0xff110e15),
    width: .055,
  );
  _lines(
    canvas,
    const [
      Offset(-.32, .10),
      Offset(-.22, .12),
      Offset(-.12, .165),
      Offset(.09, .135),
      Offset(.21, .172),
      Offset(.34, .065),
    ],
    const Color(0xff171319),
    .022,
  );
  final incision = plate.pressed
      ? const Color(0xfff2cc85)
      : const Color(0xffb79262);
  for (var i = 0; i < plate.order; i++) {
    final edge = (i - (plate.order - 1) / 2) * .108;
    _lines(
      canvas,
      [
        Offset(edge - .019, .071),
        Offset(edge + .015, .002),
        Offset(edge + .027, -.114),
      ],
      incision,
      .031,
    );
  }
  canvas.restore();
}
