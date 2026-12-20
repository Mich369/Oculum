part of '../../main.dart';

// ignore_for_file: invalid_use_of_protected_member, unused_element

// The initial board stored low walls as a flag on a regular wall.
bool _vttWallIsLow(Map wall) =>
    wall['type'] == 'halfWall' ||
    ((wall['type'] ?? 'wall') == 'wall' && _oculumVttBool(wall['halfHeight']));

List<Offset> _oculumVttCanvasPoints(dynamic raw, Size size) {
  if (raw is! List) return const <Offset>[];
  return raw
      .take(512)
      .map(OculumVttPoint.fromJson)
      .map((point) => point.toOffset(size))
      .toList(growable: false);
}

Rect _oculumVttRectFromPoints(List<Offset> points) {
  if (points.isEmpty) return Rect.zero;
  var left = points.first.dx;
  var right = points.first.dx;
  var top = points.first.dy;
  var bottom = points.first.dy;
  for (final point in points.skip(1)) {
    left = min(left, point.dx);
    right = max(right, point.dx);
    top = min(top, point.dy);
    bottom = max(bottom, point.dy);
  }
  return Rect.fromLTRB(left, top, right, bottom);
}

double _oculumVttPointSegmentDistance(Offset point, Offset a, Offset b) {
  final delta = b - a;
  final lengthSquared = delta.dx * delta.dx + delta.dy * delta.dy;
  if (lengthSquared <= 0.0000001) return (point - a).distance;
  final t =
      (((point.dx - a.dx) * delta.dx + (point.dy - a.dy) * delta.dy) /
              lengthSquared)
          .clamp(0.0, 1.0)
          .toDouble();
  return (point - Offset(a.dx + delta.dx * t, a.dy + delta.dy * t)).distance;
}

Path _vttConePath(Offset start, Offset end) {
  final heading = atan2(end.dy - start.dy, end.dx - start.dx);
  return Path()
    ..moveTo(start.dx, start.dy)
    ..arcTo(
      Rect.fromCircle(center: start, radius: (end - start).distance),
      heading - pi / 6,
      pi / 3,
      false,
    )
    ..close();
}

class _OculumVttBasePainter extends CustomPainter {
  _OculumVttBasePainter({
    required this.scene,
    required this.accent,
    required this.master,
    required this.modules,
    required this.guides,
    required this.revision,
    required this.view,
  }) : super(repaint: view);

  final TransformationController? view;
  double get _scale => view?.value.getMaxScaleOnAxis() ?? 1;

  Rect _visible(Size size) {
    final controller = view;
    if (controller == null || scene.rotationDegrees != 0) {
      return Offset.zero & size;
    }
    return Rect.fromPoints(
      controller.toScene(Offset.zero),
      controller.toScene(size.bottomRight(Offset.zero)),
    ).intersect(Offset.zero & size);
  }

  final OculumVttScene scene;
  final Color accent;
  final bool master;
  final Map<String, bool> modules;
  final bool guides;
  final int revision;

  @override
  void paint(Canvas canvas, Size size) {
    if (guides && scene.gridVisible) _paintGrid(canvas, size);
    if (modules['lights'] ?? false) _paintLights(canvas, size);
    if (modules['annotations'] ?? false) _paintDrawings(canvas, size);
    if (guides && (modules['walls_doors'] ?? false)) _paintWalls(canvas, size);
    if (guides && master && (modules['triggers'] ?? false)) {
      _paintTriggers(canvas, size);
    }
  }

  void _paintGrid(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final cell = scene.gridCellSizeForViewport(size.width);
    if (!cell.isFinite || cell <= 0) return;
    final visible = _visible(size);
    if (visible.isEmpty) return;
    final paint = Paint()
      ..color = accent.withValues(alpha: 0.30)
      ..strokeWidth = 0.8 / _scale
      ..style = PaintingStyle.stroke;
    if (scene.gridType == 'square') {
      for (
        var x = (visible.left / cell).ceil() * cell;
        x <= visible.right;
        x += cell
      ) {
        canvas.drawLine(
          Offset(x, visible.top),
          Offset(x, visible.bottom),
          paint,
        );
      }
      for (
        var y = (visible.top / cell).ceil() * cell;
        y <= visible.bottom;
        y += cell
      ) {
        canvas.drawLine(
          Offset(visible.left, y),
          Offset(visible.right, y),
          paint,
        );
      }
      _paintSquareCoordinates(canvas, size, cell);
      return;
    }

    final radius = cell / 2;
    final hexWidth = sqrt(3) * radius;
    final vertical = radius * 1.5;
    final halfWidth = hexWidth / 2;
    final hexes = Path();
    final firstRow = (visible.top / vertical).floor() - 1;
    final firstColumn = (visible.left / hexWidth).floor() - 1;
    for (var row = firstRow; row <= visible.bottom / vertical + 1; row++) {
      final y = row * vertical;
      final shift = row.isOdd ? halfWidth : 0.0;
      for (
        double x = firstColumn * hexWidth;
        x <= visible.right + hexWidth;
        x += hexWidth
      ) {
        final centerX = x + shift;
        // Neighbours supply the other three edges. Avoid overdrawing shared lines.
        hexes
          ..moveTo(centerX - halfWidth, y - radius / 2)
          ..lineTo(centerX, y - radius)
          ..lineTo(centerX + halfWidth, y - radius / 2)
          ..lineTo(centerX + halfWidth, y + radius / 2);
      }
    }
    if (scene.bundledMap != null) {
      canvas.drawPath(
        hexes,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = min(1.55 / _scale, cell * .085)
          ..color = Colors.black.withValues(alpha: 0.38),
      );
      paint
        ..color = Colors.white.withValues(alpha: 0.25)
        ..strokeWidth = min(0.75 / _scale, cell * .035);
    }
    canvas.drawPath(hexes, paint);
    _paintHexCoordinates(canvas, size, radius, hexWidth, vertical);
  }

  bool get _showGridCoordinates =>
      scene.showCoordinates && (modules['advanced_measurement'] ?? false);

  void _paintSquareCoordinates(Canvas canvas, Size size, double cell) {
    if (!_showGridCoordinates || cell < 24) return;
    final columns = min(80, (size.width / cell).ceil());
    final rows = min(80, (size.height / cell).ceil());
    for (var column = 0; column < columns; column++) {
      _paintCoordinateLabel(
        canvas,
        '${column + 1}',
        Offset(column * cell + cell / 2, 3),
      );
    }
    for (var row = 0; row < rows; row++) {
      _paintCoordinateLabel(
        canvas,
        '${row + 1}',
        Offset(3, row * cell + cell / 2),
        centerX: false,
      );
    }
  }

  void _paintHexCoordinates(
    Canvas canvas,
    Size size,
    double radius,
    double hexWidth,
    double vertical,
  ) {
    if (!_showGridCoordinates || radius < 18) return;
    final rows = min(30, (size.height / vertical).ceil() + 1);
    final columns = min(30, (size.width / hexWidth).ceil() + 1);
    if (rows * columns > 240) return;
    for (var row = 0; row < rows; row++) {
      final shift = row.isOdd ? hexWidth / 2 : 0.0;
      for (var column = 0; column < columns; column++) {
        final center = Offset(column * hexWidth + shift, row * vertical);
        if (!size.contains(center)) continue;
        _paintCoordinateLabel(canvas, '$column,$row', center);
      }
    }
  }

  void _paintCoordinateLabel(
    Canvas canvas,
    String label,
    Offset anchor, {
    bool centerX = true,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.76),
          fontSize: 9,
          fontWeight: FontWeight.w700,
          shadows: const <Shadow>[Shadow(color: Colors.black, blurRadius: 3)],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    painter.paint(
      canvas,
      Offset(
        centerX ? anchor.dx - painter.width / 2 : anchor.dx,
        anchor.dy - painter.height / 2,
      ),
    );
  }

  void _paintLights(Canvas canvas, Size size) {
    final visible = _visible(size);
    for (final light in scene.lights) {
      if (!_oculumVttBool(light['enabled'], true)) continue;
      final point = OculumVttPoint.fromJson(light['point']).toOffset(size);
      final radiusMeters = max(0.1, _oculumVttDouble(light['radius'], 6));
      final radius = radiusMeters / max(1.0, scene.widthMeters) * size.width;
      final colorValue = _oculumVttInt(light['colorArgb'], 0xFFFFD27A);
      final color = Color(colorValue);
      if (!visible.overlaps(Rect.fromCircle(center: point, radius: radius))) {
        continue;
      }
      final intensity = _oculumVttDouble(
        light['intensity'],
        0.7,
      ).clamp(0.05, 1.0).toDouble();
      final paint = Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            color.withValues(alpha: intensity * 0.34),
            color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: point, radius: radius))
        ..blendMode = BlendMode.screen;
      canvas.drawCircle(point, radius, paint);
      if (master && guides) {
        canvas.drawCircle(
          point,
          radius,
          Paint()
            ..color = color.withValues(alpha: 0.34)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1 / _scale,
        );
      }
    }
  }

  void _paintDrawings(Canvas canvas, Size size) {
    final now = DateTime.now();
    for (final drawing in scene.drawings) {
      final expiresAt = DateTime.tryParse('${drawing['expiresAt'] ?? ''}');
      if (expiresAt != null && expiresAt.isBefore(now)) continue;
      if (!master && !_oculumVttBool(drawing['visibleToPlayers'], true)) {
        continue;
      }
      final points = _oculumVttCanvasPoints(drawing['points'], size);
      if (points.isEmpty) continue;
      final type = '${drawing['type'] ?? 'line'}';
      final color = Color(
        _oculumVttInt(drawing['colorArgb'], accent.toARGB32()),
      );
      final width = _oculumVttDouble(drawing['width'], 3).clamp(1.0, 24.0);
      final paint = Paint()
        ..color = color.withValues(alpha: 0.88)
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final halo = Paint()
        ..color = color.computeLuminance() < .28
            ? const Color(0xDBFFF4D8)
            : const Color(0xD0000000)
        ..strokeWidth = width + 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      if (type == 'rectangle' || type == 'circle') {
        final rect = _oculumVttRectFromPoints(points);
        final shape = type == 'circle'
            ? (Path()..addOval(rect))
            : (Path()..addRect(rect));
        if (_oculumVttBool(drawing['filled'])) {
          canvas.drawPath(
            shape,
            Paint()..color = color.withValues(alpha: 0.18),
          );
        }
        canvas.drawPath(shape, halo);
        canvas.drawPath(shape, paint);
      } else if (type == 'cone' && points.length >= 2) {
        final path = _vttConePath(points.first, points.last);
        canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.20));
        canvas.drawPath(path, halo);
        canvas.drawPath(path, paint);
      } else if (type == 'note') {
        final point = points.first;
        canvas.drawCircle(
          point,
          12,
          Paint()..color = color.withValues(alpha: 0.92),
        );
        final label = '${drawing['label'] ?? ''}';
        final painter = TextPainter(
          text: TextSpan(
            text: label.isEmpty ? 'i' : label,
            style: const TextStyle(
              color: Colors.white,
              fontFamily: 'Roboto',
              backgroundColor: Color(0xD9101017),
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
          ellipsis: '...',
        )..layout(maxWidth: 160);
        painter.paint(
          canvas,
          Offset(
            (point.dx + 16 + painter.width > size.width
                    ? point.dx - 16 - painter.width
                    : point.dx + 16)
                .clamp(0.0, max(0.0, size.width - painter.width)),
            (point.dy - painter.height / 2).clamp(
              0.0,
              max(0.0, size.height - painter.height),
            ),
          ),
        );
      } else if (type == 'ping') {
        final point = points.first;
        final age = expiresAt == null
            ? 0.0
            : (expiresAt.difference(now).inMilliseconds / 4000)
                  .clamp(0.0, 1.0)
                  .toDouble();
        final radius = 14 + 22 * (1 - age);
        canvas.drawCircle(
          point,
          radius,
          Paint()
            ..color = color.withValues(alpha: 0.35 + age * 0.45)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4,
        );
        canvas.drawCircle(point, 4, Paint()..color = color);
      } else {
        final path = Path()..moveTo(points.first.dx, points.first.dy);
        for (final point in points.skip(1)) {
          path.lineTo(point.dx, point.dy);
        }
        canvas.drawPath(path, halo);
        canvas.drawPath(path, paint);
      }
    }
  }

  void _paintWalls(Canvas canvas, Size size) {
    final visible = _visible(size).inflate(8);
    for (final wall in scene.walls) {
      final a = OculumVttPoint.fromJson(wall['a']).toOffset(size);
      final b = OculumVttPoint.fromJson(wall['b']).toOffset(size);
      if (!visible.overlaps(Rect.fromPoints(a, b).inflate(2))) continue;
      final type = '${wall['type'] ?? 'wall'}';
      final open = _oculumVttBool(wall['open']);
      final secret = _oculumVttBool(wall['secret']);
      if (!master && secret) continue;
      final half = _vttWallIsLow(wall);
      final color = half
          ? Colors.cyanAccent
          : type == 'door'
          ? (open ? Colors.greenAccent : Colors.amberAccent)
          : Colors.redAccent;
      final paint = Paint()
        ..color = color.withValues(alpha: master ? 0.92 : 0.58)
        ..strokeWidth = (type == 'door' ? 4 : 3) / _scale
        ..strokeCap = StrokeCap.round;
      if (half) {
        // Keep a continuous dark base and readable dashes at every zoom.
        canvas.drawLine(
          a,
          b,
          Paint()
            ..color = Colors.black87
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 5 / _scale,
        );
        final count = ((b - a).distance * _scale / 13).round().clamp(1, 512);
        final stride = (b - a) / count.toDouble();
        for (var i = 0; i < count; i++) {
          final from = a + stride * i.toDouble();
          canvas.drawLine(from, from + stride * .60, paint);
        }
      } else if (type == 'door' && open) {
        final middle = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
        canvas.drawLine(a, Offset.lerp(a, middle, 0.62)!, paint);
        canvas.drawLine(Offset.lerp(middle, b, 0.38)!, b, paint);
      } else {
        canvas.drawLine(a, b, paint);
      }
      if (secret && master) {
        final middle = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
        final text = TextPainter(
          text: const TextSpan(
            text: 'S',
            style: TextStyle(color: Colors.white, fontSize: 10),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        text.paint(canvas, middle - const Offset(3, 6));
        text.dispose();
      }
    }
  }

  void _paintTriggers(Canvas canvas, Size size) {
    for (final trigger in scene.triggers) {
      final points = _oculumVttCanvasPoints(trigger['points'], size);
      if (points.isEmpty) continue;
      final rect = _oculumVttRectFromPoints(points).inflate(2);
      canvas.drawRect(
        rect,
        Paint()
          ..color = Colors.cyanAccent.withValues(alpha: 0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OculumVttBasePainter oldDelegate) {
    return oldDelegate.view != view ||
        oldDelegate.guides != guides ||
        oldDelegate.revision != revision ||
        oldDelegate.scene.revision != scene.revision ||
        oldDelegate.accent != accent ||
        oldDelegate.master != master;
  }
}

class _OculumVttFogPainter extends CustomPainter {
  const _OculumVttFogPainter({
    required this.scene,
    required this.tokens,
    required this.master,
    required this.modules,
    required this.audience,
    required this.revision,
  });

  final OculumVttScene scene;
  final List<Map<String, dynamic>> tokens;
  final bool master;
  final Map<String, bool> modules;
  final String audience;
  final int revision;

  @override
  void paint(Canvas canvas, Size size) {
    if (!scene.fogEnabled || !(modules['fog'] ?? false)) return;
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Colors.black.withValues(alpha: master ? 0.55 : 1),
    );
    final operations = <Map<String, dynamic>>[
      ...?scene.fogLayers['party'],
      if (audience != 'party') ...?scene.fogLayers[audience],
    ];
    for (final operation in operations) {
      _paintFogOperation(canvas, size, operation);
    }
    if (modules['dynamic_vision'] ?? false) {
      for (final token in tokens) {
        if (!oculumMapTokenPublic(token)) continue;
        final radiusMeters = _oculumVttDouble(token['visionMeters']);
        if (radiusMeters <= 0) continue;
        final point = OculumVttPoint.fromJson(<String, dynamic>{
          'x': token['x'],
          'y': token['y'],
        }).toOffset(size);
        final radius = radiusMeters / max(1.0, scene.widthMeters) * size.width;
        canvas.drawCircle(
          point,
          radius,
          Paint()
            ..blendMode = BlendMode.clear
            ..color = Colors.transparent,
        );
      }
    }
    canvas.restore();
  }

  void _paintFogOperation(
    Canvas canvas,
    Size size,
    Map<String, dynamic> operation,
  ) {
    final points = _oculumVttCanvasPoints(operation['points'], size);
    if (points.isEmpty) return;
    final reveal = '${operation['mode'] ?? 'reveal'}' == 'reveal';
    final paint = Paint()
      ..blendMode = reveal ? BlendMode.clear : BlendMode.srcOver
      ..color = reveal
          ? Colors.transparent
          : Colors.black.withValues(alpha: master ? 0.96 : 1)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final shape = '${operation['shape'] ?? 'brush'}';
    if (shape == 'circle' || shape == 'rectangle') {
      final rect = _oculumVttRectFromPoints(points);
      if (shape == 'circle') {
        canvas.drawOval(rect, paint);
      } else {
        canvas.drawRect(rect, paint);
      }
      return;
    }
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = _oculumVttDouble(
        operation['width'],
        60,
      ).clamp(8.0, 240.0);
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    if (points.length == 1) {
      canvas.drawCircle(
        points.first,
        paint.strokeWidth / 2,
        paint..style = PaintingStyle.fill,
      );
    } else {
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _OculumVttFogPainter oldDelegate) {
    return oldDelegate.revision != revision ||
        oldDelegate.scene.revision != scene.revision ||
        oldDelegate.master != master ||
        oldDelegate.audience != audience;
  }
}

class _OculumVttInteractionPainter extends CustomPainter {
  const _OculumVttInteractionPainter({
    required this.scene,
    required this.draft,
    required this.tool,
    required this.measurements,
    required this.color,
    required this.revision,
  });

  final OculumVttScene scene;
  final List<Offset> draft;
  final OculumVttTool tool;
  final List<Offset> measurements;
  final Color color;
  final int revision;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    if (draft.isNotEmpty) {
      final area = draft.length < 2
          ? null
          : switch (tool) {
              OculumVttTool.circle =>
                Path()..addOval(_oculumVttRectFromPoints(draft)),
              OculumVttTool.rectangle || OculumVttTool.trigger =>
                Path()..addRect(_oculumVttRectFromPoints(draft)),
              OculumVttTool.cone => _vttConePath(draft.first, draft.last),
              _ => null,
            };
      if (area != null) {
        canvas.drawPath(area, Paint()..color = color.withValues(alpha: .18));
      }
      canvas.drawPath(area ?? (Path()..addPolygon(draft, false)), paint);
    }
    if (measurements.isEmpty) return;
    // The first point needs visible feedback even before the next tap.
    final dot = Paint()..color = color;
    final border = Paint()..color = Colors.black87;
    for (final point in measurements) {
      canvas.drawCircle(point, 5, border);
      canvas.drawCircle(point, 3.5, dot);
    }
    final cell = scene.gridCellSizeForViewport(size.width);
    for (var i = 1; i < measurements.length; i++) {
      final a = measurements[i - 1];
      final b = measurements[i];
      canvas.drawLine(a, b, paint);
      final distance = oculumVttDistance(
        a,
        b,
        gridType: scene.gridType,
        cellSize: cell,
        distancePerCell: scene.distancePerCell,
        diagonalRule: scene.diagonalRule,
      );
      final label = scene.distanceUnit == 'cells'
          ? '${oculumVttDistanceCells(a, b, gridType: scene.gridType, cellSize: cell, diagonalRule: scene.diagonalRule).toStringAsFixed(1)} celle'
          : '${distance.toStringAsFixed(distance < 10 ? 1 : 0)} ${scene.distanceUnit}';
      final text = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            color: Colors.white,
            backgroundColor: Color(0xCC000000),
            fontFamily: 'Roboto',
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final middle = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
      text.paint(
        canvas,
        Offset(
          (middle.dx - text.width / 2).clamp(
            0.0,
            max(0.0, size.width - text.width),
          ),
          (middle.dy - text.height - 4).clamp(
            0.0,
            max(0.0, size.height - text.height),
          ),
        ),
      );
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant _OculumVttInteractionPainter oldDelegate) {
    return oldDelegate.revision != revision ||
        oldDelegate.tool != tool ||
        oldDelegate.draft != draft ||
        oldDelegate.measurements != measurements;
  }
}

extension _OculumVttCanvasUi on _OculumHomePageState {
  bool get _vttTapTool =>
      vttTool == OculumVttTool.select || vttTool == OculumVttTool.pan;

  // Resolve only within the controlled sheet's current encounter. An owner
  // can have multiple summons, so ownerTag and display names aren't IDs.
  ({
    String actor,
    String target,
    String fight,
    String encounter,
    int turn,
    String scene,
    bool online,
    bool attack,
    bool heal,
  })?
  _vttCombatAction(Map<String, dynamic> token) {
    if (!_vttTapTool ||
        schedaCorrente < 0 ||
        schedaCorrente >= schedePersonaggio.length ||
        _sharedTurnReconnecting ||
        !currentCombatIsActive() ||
        outsideFight ||
        !_fxVisible(token)) {
      return null;
    }
    final actor = sheetTagAt(schedaCorrente);
    if (!controlsOnlineCombatSheet(actor)) return null;
    final scene = vttSceneForDisplay();
    final id = '${token['id'] ?? ''}';
    if (id.isEmpty) return null;
    final live = (vttShowingRemoteScene ? scene.tokens : localMapTokens)
        .where((t) => t['id'] == id)
        .singleOrNull;
    if (live == null || !_fxVisible(live)) return null;
    final board = referenceTurnEncounter();
    final roster = onlineCombatTokens();
    final i = readIntValue(board['activeIndex'], fallback: -1);
    if (i < 0 || i >= roster.length) return null;
    final source = roster[i];
    if (!combatTokenMatchesSheet(source, actor) ||
        !masterInitiativeTokenCanAct(source) ||
        source['outsideFight'] == true) {
      return null;
    }
    final sheet = '${live['sheetTag'] ?? ''}';
    final candidate = roster
        .where(
          (t) =>
              t['mapTokenId'] == id ||
              (sheet.isNotEmpty && combatTokenMatchesSheet(t, sheet)),
        )
        .singleOrNull;
    if (candidate == null ||
        (sheet.isNotEmpty && !combatTokenMatchesSheet(candidate, sheet)) ||
        candidate['outsideFight'] == true ||
        const {'dead', 'expired', 'fled'}.contains(candidate['status'])) {
      return null;
    }
    final fight = '${source['fightInstanceId'] ?? ''}';
    final otherFight = '${candidate['fightInstanceId'] ?? ''}';
    if (fight.isNotEmpty && otherFight.isNotEmpty && fight != otherFight) {
      return null;
    }
    final target = onlineCombatTokenTag(candidate);
    if (target.isEmpty ||
        roster.where((t) => onlineCombatTokenTag(t) == target).length != 1) {
      return null;
    }
    final online = realtimeService?.isConnected == true;
    final index = localSheetIndexForOculumTag(target);
    final heal =
        online ||
        (index >= 0 && schedePersonaggio[index]['realtimeSharedSheet'] != true);
    final attack = onlineAttackTokens().any(
      (t) => onlineCombatTokenTag(t) == target,
    );
    if (!heal && !attack) return null;
    return (
      actor: actor,
      target: target,
      encounter: onlineCombatEncounterId,
      fight: '$fight/$otherFight',
      turn: readIntValue(board['round']),
      scene: scene.id,
      online: online,
      attack: attack,
      heal: heal,
    );
  }

  Future<void> _vttTapTarget(
    Map<String, dynamic> token,
    Offset point, {
    bool selectable = false,
  }) async {
    final campaign = _campaignTransitionToken;
    final action = _vttCombatAction(token);
    if (action == null || (selectable && vttSelectedTokenIds.isNotEmpty)) {
      if (selectable) toggleLocalMapTokenSelection(token);
      return;
    }
    final name = localMapTokenDisplayName(token);
    final teamColor = localMapTokenColor(token);
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final choice = await showMenu<String>(
      context: context,
      color: const Color(0xff15151d),
      surfaceTintColor: Colors.transparent,
      constraints: const BoxConstraints(minWidth: 210, maxWidth: 296),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: teamColor.withValues(alpha: .64)),
      ),
      position: RelativeRect.fromRect(
        overlay.globalToLocal(point) & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem<String>(
          enabled: false,
          child: Row(
            children: [
              Icon(Icons.hexagon_rounded, color: teamColor, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        for (final (id, icon, color, label) in [
          if (action.attack)
            (
              'attack',
              Icons.gps_fixed,
              Colors.redAccent,
              t('Attacca', 'Attack'),
            ),
          if (action.heal)
            ('heal', Icons.healing, Colors.greenAccent, t('Cura', 'Heal')),
          if (selectable)
            (
              'select',
              Icons.select_all,
              primaryColor,
              t('Seleziona', 'Select'),
            ),
        ])
          PopupMenuItem<String>(
            key: ValueKey('vtt_target_$id'),
            value: id,
            child: Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(color: Color(0xfff6ebdd)),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
    if (!mounted ||
        choice == null ||
        campaign != _campaignTransitionToken ||
        _vttCombatAction(token) != action) {
      return;
    }
    if (choice == 'attack') {
      await planOnlineAttack(targetId: action.target);
    } else if (choice == 'heal') {
      await manualPartyHealing(
        targetTag: action.target,
        targetName: name,
        stillValid: () =>
            campaign == _campaignTransitionToken && _vttCombatAction(token) == action,
      );
    } else if (selectable && canManageLocalMapToken(token)) {
      toggleLocalMapTokenSelection(token);
    }
  }

  bool get vttShowingRemoteScene =>
      !vttUsesLocalMasterRoomState && realtimeVisibleVttSnapshot['scene'] is Map;

  OculumVttScene vttSceneForDisplay() {
    final cached = realtimeVisibleVttScene;
    if (!vttUsesLocalMasterRoomState && cached != null) return cached;
    final remote = realtimeVisibleVttSnapshot['scene'];
    if (!vttUsesLocalMasterRoomState && remote is Map) {
      final parsed = OculumVttScene.fromJson(remote);
      realtimeVisibleVttScene = parsed;
      return parsed;
    }
    return activeVttScene;
  }

  Map<String, bool> vttModulesForDisplay() {
    if (!vttShowingRemoteScene) return vttState.modules;
    final modules = OculumVttState.defaultModules();
    final remote = realtimeVisibleVttSnapshot['modules'];
    if (remote is Map) {
      for (final entry in remote.entries) {
        modules['${entry.key}'] = _oculumVttBool(entry.value);
      }
    }
    return modules;
  }

  IconData vttToolIcon(OculumVttTool tool) {
    return switch (tool) {
      OculumVttTool.pan => Icons.pan_tool_alt,
      OculumVttTool.select => Icons.near_me,
      OculumVttTool.ruler => Icons.straighten,
      OculumVttTool.line => Icons.show_chart,
      OculumVttTool.rectangle => Icons.crop_square,
      OculumVttTool.circle => Icons.circle_outlined,
      OculumVttTool.cone => Icons.change_history,
      OculumVttTool.fogReveal => Icons.visibility,
      OculumVttTool.fogHide => Icons.visibility_off,
      OculumVttTool.wall => Icons.horizontal_rule,
      OculumVttTool.halfWall => Icons.more_horiz,
      OculumVttTool.door => Icons.door_front_door,
      OculumVttTool.light => Icons.lightbulb_outline,
      OculumVttTool.note => Icons.note_add_outlined,
      OculumVttTool.ping => Icons.gps_fixed,
      OculumVttTool.trigger => Icons.bolt,
      OculumVttTool.erase => Icons.auto_fix_off,
    };
  }

  String vttToolLabel(OculumVttTool tool) {
    return switch (tool) {
      OculumVttTool.pan => t('Sposta', 'Pan'),
      OculumVttTool.select => t('Seleziona', 'Select'),
      OculumVttTool.ruler => t('Righello', 'Ruler'),
      OculumVttTool.line => t('Linea', 'Line'),
      OculumVttTool.rectangle => t('Rettangolo', 'Rectangle'),
      OculumVttTool.circle => t('Cerchio', 'Circle'),
      OculumVttTool.cone => t('Cono', 'Cone'),
      OculumVttTool.fogReveal => t('Scopri', 'Reveal'),
      OculumVttTool.fogHide => t('Nascondi', 'Hide'),
      OculumVttTool.wall => t('Muro', 'Wall'),
      OculumVttTool.halfWall => t('Mezzo muro', 'Half wall'),
      OculumVttTool.door => t('Porta', 'Door'),
      OculumVttTool.light => t('Luce', 'Light'),
      OculumVttTool.note => t('Nota', 'Note'),
      OculumVttTool.ping => 'Ping',
      OculumVttTool.trigger => 'Trigger',
      OculumVttTool.erase => t('Cancella', 'Erase'),
    };
  }

  bool _vttToolUsesDrag(OculumVttTool tool) {
    return const <OculumVttTool>{
      OculumVttTool.line,
      OculumVttTool.rectangle,
      OculumVttTool.circle,
      OculumVttTool.cone,
      OculumVttTool.fogReveal,
      OculumVttTool.fogHide,
      OculumVttTool.wall,
      OculumVttTool.halfWall,
      OculumVttTool.door,
      OculumVttTool.trigger,
    }.contains(tool);
  }

  Offset _vttMaybeSnap(Offset point, OculumVttScene scene, double width) {
    if (!scene.snapToGrid || scene.gridType == 'none') return point;
    return oculumVttSnapPoint(
      point,
      gridType: scene.gridType,
      cellSize: scene.gridCellSizeForViewport(width),
    );
  }

  Widget vttMapCanvas({
    required double width,
    required double height,
    ImageProvider? imageProvider,
    OculumVttScene? sceneOverride,
    bool readOnly = false,
  }) {
    return ValueListenableBuilder<int>(
      valueListenable: vttCanvasRevision,
      builder: (context, revision, child) {
        if (!vttHasPermission('view')) {
          return Center(
            child: Text(t('Mappa riservata', 'Map access restricted')),
          );
        }
        if (readOnly && !vttShowingRemoteScene) return const SizedBox.shrink();
        // A live snapshot can replace its scene while the outer widget stays
        // mounted. Never use a stale scene, even for an in-progress drag.
        final scene = vttShowingRemoteScene
            ? vttSceneForDisplay()
            : sceneOverride ?? activeVttScene;
        final bundled = scene.bundledMap;
        final territory =
            bundled?.isTerritory == true && height >= 200 && width >= 200;
        final guides = !territory || vttDetailOverrides.contains(scene.id);
        final board = scene.boardSizeForViewport(
          Size(width, territory ? height - 48 : height),
        );
        final resolvedImage = bundled == null
            ? imageProvider
            : AssetImage(bundled.assetPath);
        final boardWidth = board.width;
        final boardHeight = board.height;
        final remote = readOnly || vttShowingRemoteScene;
        if (!remote &&
            sceneOverride == null &&
            board.isFinite &&
            !board.isEmpty) {
          scene.lastLocalBoardSize = board;
        }
        final modules = remote ? vttModulesForDisplay() : vttState.modules;
        final tokens = remote ? scene.tokens : localMapTokens;
        final canDraw =
            !remote &&
            vttCanManageMap &&
            _vttToolUsesDrag(vttTool) &&
            vttAvailableTools.contains(vttTool);
        final canTap =
            vttCanSelectTool(vttTool) &&
            const <OculumVttTool>{
              OculumVttTool.ruler,
              OculumVttTool.light,
              OculumVttTool.note,
              OculumVttTool.ping,
              OculumVttTool.erase,
            }.contains(vttTool) &&
            (!remote ||
                vttTool == OculumVttTool.ping ||
                vttTool == OculumVttTool.ruler);
        Offset? focus;
        final canFocus =
            scene.rotationDegrees == 0 &&
            (vttTool == OculumVttTool.pan || vttTool == OculumVttTool.select);
        final canvas = SizedBox(
          key: const ValueKey('vtt-board-canvas'),
          width: boardWidth,
          height: boardHeight,
          child: RepaintBoundary(
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                if (resolvedImage != null)
                  RepaintBoundary(
                    child: Image(
                      image: resolvedImage,
                      filterQuality:
                          modalitaLeggera ||
                              modalitaVeloce ||
                              vttState.graphicsQuality == 'low'
                          ? FilterQuality.low
                          : bundled == null
                          ? FilterQuality.medium
                          : FilterQuality.high,
                      fit: BoxFit.contain,
                      gaplessPlayback: !remote,
                      errorBuilder: (context, error, stackTrace) {
                        if (bundled != null && imageProvider != null) {
                          return Image(
                            image: imageProvider,
                            fit: BoxFit.contain,
                          );
                        }
                        return mapEmptyState(
                          t('Immagine non leggibile.', 'Unreadable image.'),
                        );
                      },
                    ),
                  )
                else
                  ColoredBox(
                    color: const Color(0xFF090B10),
                    child: Center(
                      child: Icon(
                        Icons.grid_4x4,
                        size: 52,
                        color: primaryColor.withValues(alpha: 0.28),
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _OculumVttBasePainter(
                        view: bundled == null
                            ? null
                            : mapTransformationController,
                        guides: guides,
                        scene: scene,
                        accent: primaryColor,
                        master: vttUsesLocalMasterRoomState,
                        modules: modules,
                        revision: revision,
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    dragStartBehavior: DragStartBehavior.down,
                    onDoubleTapDown: canFocus
                        ? (d) => focus = d.localPosition
                        : null,
                    onDoubleTap: canFocus
                        ? () {
                            if (focus == null) return;
                            final controller = mapTransformationController;
                            final current = controller.value
                                .getMaxScaleOnAxis();
                            final limit = territory ? 32.0 : 10.0;
                            final next = current >= limit - .01
                                ? 1.0
                                : min(
                                    limit,
                                    max(territory ? 7.0 : 2.0, current * 2),
                                  );
                            controller.value = oculumVttFocusAt(
                              board,
                              focus!,
                              next,
                            );
                          }
                        : null,
                    onPanStart: canDraw
                        ? (details) => _vttCanvasPanStart(
                            details.localPosition,
                            scene,
                            boardWidth,
                          )
                        : null,
                    onPanUpdate: canDraw
                        ? (details) => _vttCanvasPanUpdate(
                            details.localPosition,
                            scene,
                            boardWidth,
                          )
                        : null,
                    onPanEnd: canDraw
                        ? (_) => _vttCanvasPanEnd(board, scene)
                        : null,
                    onPanCancel: canDraw
                        ? () {
                            vttDraftPoints.clear();
                            vttPointerStart = null;
                            vttCanvasRevision.value++;
                          }
                        : null,
                    onTapUp: canTap
                        ? (details) =>
                              _vttCanvasTap(details.localPosition, board, scene)
                        : null,
                    onSecondaryTapDown: (details) => showVttCanvasContextMenu(
                      details.globalPosition,
                      details.localPosition,
                      board,
                    ),
                    onLongPressStart: (details) => showVttCanvasContextMenu(
                      details.globalPosition,
                      details.localPosition,
                      board,
                    ),
                  ),
                ),
                if (remote)
                  for (final token in tokens)
                    vttReadOnlyTokenWidget(
                      token,
                      boardWidth,
                      boardHeight,
                      scene,
                    )
                else
                  for (final token in localMapTokens)
                    localMapTokenWidget(token, boardWidth, boardHeight),
                // The ruler must reach points covered by opaque token widgets.
                if (canTap && vttTool == OculumVttTool.ruler)
                  Positioned.fill(
                    child: GestureDetector(
                      key: const ValueKey('vtt-ruler-surface'),
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (details) =>
                          _vttCanvasTap(details.localPosition, board, scene),
                    ),
                  ),
                ..._monsterFxLayers(scene, tokens, boardWidth, boardHeight),
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _OculumVttFogPainter(
                        scene: scene,
                        tokens: tokens,
                        master: vttUsesLocalMasterRoomState,
                        modules: modules,
                        audience: vttFogAudience,
                        revision: revision,
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _OculumVttInteractionPainter(
                        scene: scene,
                        draft: List<Offset>.from(vttDraftPoints),
                        tool: vttTool,
                        measurements: [
                          for (final point in vttMeasurePoints)
                            Offset(
                              point.dx * boardWidth,
                              point.dy * boardHeight,
                            ),
                        ],
                        color: tertiaryColor,
                        revision: revision,
                      ),
                    ),
                  ),
                ),
                if (remote &&
                    realtimeVisibleVttAssetId.isNotEmpty &&
                    realtimeVttAssetProgress < 1)
                  Align(
                    alignment: Alignment.topCenter,
                    child: LinearProgressIndicator(
                      value: realtimeVttAssetProgress <= 0
                          ? null
                          : realtimeVttAssetProgress,
                      minHeight: 4,
                      color: tertiaryColor,
                      backgroundColor: Colors.black54,
                    ),
                  ),
              ],
            ),
          ),
        );
        final viewer = InteractiveViewer(
          transformationController: mapTransformationController,
          minScale: 0.35,
          maxScale: territory ? 32 : 10,
          panEnabled:
              remote ||
              vttTool == OculumVttTool.pan ||
              vttTool == OculumVttTool.select,
          scaleEnabled: true,
          boundaryMargin: const EdgeInsets.all(120),
          child: scene.rotationDegrees == 0
              ? canvas
              : Transform.rotate(
                  angle: scene.rotationDegrees * pi / 180,
                  child: canvas,
                ),
        );
        if (height < 185 || width < 200) {
          return bundled == null ? viewer : Center(child: viewer);
        }
        // Keep the most frequent operations within reach when the full
        // toolbar is scrolled off screen. Zoom is local, never part of a save.
        void zoom(double factor) {
          final current = mapTransformationController.value;
          final scale = current.getMaxScaleOnAxis();
          final next = (scale * factor).clamp(0.35, territory ? 32.0 : 10.0);
          final ratio = next / scale;
          mapTransformationController.value = Matrix4.identity()
            ..translateByDouble(
              boardWidth * (1 - ratio) / 2,
              boardHeight * (1 - ratio) / 2,
              0,
              1,
            )
            ..scaleByDouble(ratio, ratio, 1, 1)
            ..multiply(current);
        }

        if (territory) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              vttSectorControls(scene, board, guides, zoom),
              SizedBox.fromSize(size: board, child: viewer),
            ],
          );
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            Center(child: viewer),
            if (width >= 246 && height >= 220 && !remote)
              Positioned(
                left: 6,
                top: 6,
                child: Material(
                  color: const Color(0xef15151d),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: Color(0x887f653b)),
                  ),
                  child: PopupMenuButton<OculumVttTool>(
                    key: const ValueKey('board-tools'),
                    tooltip: t('Strumenti della mappa', 'Map tools'),
                    onSelected: (tool) {
                      if (vttShowingRemoteScene ||
                          !vttAvailableTools.contains(tool) ||
                          !vttCanSelectTool(tool)) {
                        return;
                      }
                      setState(() {
                        vttTool = tool;
                        vttDraftPoints.clear();
                        vttPointerStart = null;
                      });
                      vttCanvasRevision.value++;
                    },
                    itemBuilder: (context) => [
                      for (final tool in vttAvailableTools)
                        if (vttCanSelectTool(tool))
                          PopupMenuItem(
                            value: tool,
                            child: Row(
                              children: [
                                Icon(vttToolIcon(tool), size: 19),
                                const SizedBox(width: 12),
                                Expanded(child: Text(vttToolLabel(tool))),
                                if (vttTool == tool)
                                  const Icon(Icons.check, size: 18),
                              ],
                            ),
                          ),
                    ],
                    child: Container(
                      constraints: BoxConstraints(
                        maxWidth: min(width - 76, 222),
                        minHeight: 44,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            vttToolIcon(vttTool),
                            color: const Color(0xffffcc78),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              vttToolLabel(vttTool),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.expand_more,
                            color: Color(0xffecd4ab),
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              top: 4,
              right: 4,
              child: Material(
                color: const Color(0xe5101017),
                borderRadius: BorderRadius.circular(14),
                child: IconTheme(
                  data: const IconThemeData(color: Colors.white, size: 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: const ValueKey('board-zoom-in'),
                        tooltip: t('Avvicina', 'Zoom in'),
                        onPressed: () => zoom(1.6),
                        icon: const Icon(Icons.add),
                      ),
                      IconButton(
                        key: const ValueKey('board-fit'),
                        tooltip: t('Inquadra arena', 'Fit arena'),
                        onPressed: () => mapTransformationController.value =
                            Matrix4.identity(),
                        icon: const Icon(Icons.fit_screen),
                      ),
                      IconButton(
                        key: const ValueKey('board-zoom-out'),
                        tooltip: t('Allontana', 'Zoom out'),
                        onPressed: () => zoom(1 / 1.6),
                        icon: const Icon(Icons.remove),
                      ),
                      if (height >= 370 && vttMeasurePoints.isNotEmpty)
                        _vttClearMeasurementButton(),
                      if (height >= 320)
                        for (final tool in [
                          OculumVttTool.select,
                          OculumVttTool.ruler,
                          if (vttModuleEnabled('ping')) OculumVttTool.ping,
                        ])
                          if (vttCanSelectTool(tool))
                            IconButton(
                              tooltip: vttToolLabel(tool),
                              color: vttTool == tool
                                  ? const Color(0xffffcc78)
                                  : Colors.white,
                              onPressed: () {
                                setState(() => vttTool = tool);
                                vttCanvasRevision.value++;
                              },
                              icon: Icon(vttToolIcon(tool)),
                            ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget vttReadOnlyTokenWidget(
    Map<String, dynamic> token,
    double width,
    double height,
    OculumVttScene scene,
  ) {
    final compact = scene.bundledMap != null;
    final size = scene.tokenDiameterForViewport(token, width);
    final x = _oculumVttDouble(token['x'], 0.5).clamp(0.0, 1.0);
    final y = _oculumVttDouble(token['y'], 0.5).clamp(0.0, 1.0);
    final name = '${token['name'] ?? t('Token', 'Token')}';
    final hitSize = scene.tokenHitSize(token, size, width);
    final boxWidth = compact ? hitSize : max(size + 40, 92).toDouble();
    const infoHeight = 45.0;
    final boxHeight = compact ? hitSize : size + infoHeight + 3;
    final color = localMapTokenColor(token);
    final canDrag =
        _vttRemoteMoveTag(token).isNotEmpty &&
        (vttTool == OculumVttTool.select || vttTool == OculumVttTool.pan);
    return Positioned(
      left: (x * width - boxWidth / 2).clamp(0.0, max(0, width - boxWidth)),
      top: (y * height - (compact ? hitSize : size) / 2).clamp(
        0.0,
        max(0, height - boxHeight),
      ),
      width: boxWidth,
      height: boxHeight,
      child: MouseRegion(
        cursor: canDrag ? SystemMouseCursors.move : MouseCursor.defer,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: _vttTapTool && vttShowingRemoteScene
              ? (details) => _vttTapTarget(token, details.globalPosition)
              : null,
          onPanStart: canDrag ? (_) => vttDragOrigins[token] = null : null,
          onPanCancel: canDrag
              ? () {
                  final origin = vttDragOrigins[token];
                  vttDragOrigins[token] = null;
                  if (origin == null) return;
                  token['x'] = origin.dx;
                  token['y'] = origin.dy;
                  vttCanvasRevision.value++;
                }
              : null,
          onPanUpdate: canDrag
              ? (details) {
                  final start = Offset(
                    localMapTokenAxis(token, 'x'),
                    localMapTokenAxis(token, 'y'),
                  );
                  final end = Offset(
                    (start.dx + details.delta.dx / max(1.0, width)).clamp(
                      0.0,
                      1.0,
                    ),
                    (start.dy + details.delta.dy / max(1.0, height)).clamp(
                      0.0,
                      1.0,
                    ),
                  );
                  if (vttModuleEnabled('walls_doors') &&
                      oculumVttMovementBlocked(
                        start,
                        end,
                        scene.walls,
                        token: token,
                      )) {
                    return;
                  }
                  if (start == end) return;
                  vttDragOrigins[token] ??= start;
                  token['x'] = end.dx;
                  token['y'] = end.dy;
                  vttCanvasRevision.value++;
                }
              : null,
          onPanEnd: canDrag
              ? (_) {
                  final origin = vttDragOrigins[token];
                  vttDragOrigins[token] = null;
                  if (origin == null) return;
                  final drop = oculumVttRemoteDrop(
                    origin: origin,
                    end: Offset(
                      localMapTokenAxis(token, 'x'),
                      localMapTokenAxis(token, 'y'),
                    ),
                    board: Size(width, height),
                    scene: scene,
                    wallsEnabled: vttModuleEnabled('walls_doors'),
                    token: token,
                  );
                  token['x'] = drop.dx;
                  token['y'] = drop.dy;
                  vttCanvasRevision.value++;
                  if (origin == drop) return;
                  unawaited(sendRealtimeVttTokenPosition(token));
                }
              : null,
          child: Tooltip(
            message: canDrag
                ? t('$name\nTrascina la tua pedina.', '$name\nDrag your token.')
                : name,
            child: compact
                ? Center(child: localMapTokenStateAvatar(token, size))
                : Column(
                    children: <Widget>[
                      localMapTokenStateAvatar(token, size),
                      const SizedBox(height: 3),
                      Container(
                        width: boxWidth,
                        height: infoHeight,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.74),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: color.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                shadows: <Shadow>[Shadow(blurRadius: 4)],
                              ),
                            ),
                            localMapTokenVitals(
                              token,
                              boxWidth - 8,
                              color,
                              publicToken: true,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  void _vttCanvasPanStart(Offset point, OculumVttScene scene, double width) {
    vttPointerStart = _vttMaybeSnap(point, scene, width);
    vttDraftPoints
      ..clear()
      ..add(vttPointerStart!);
    vttCanvasRevision.value++;
  }

  void _vttCanvasPanUpdate(Offset point, OculumVttScene scene, double width) {
    if (vttDraftPoints.isEmpty || !identical(scene, activeVttScene)) return;
    final next = _vttMaybeSnap(point, scene, width);
    if (vttTool == OculumVttTool.fogReveal ||
        vttTool == OculumVttTool.fogHide) {
      if (vttDraftPoints.isEmpty || (vttDraftPoints.last - next).distance > 4) {
        vttDraftPoints.add(next);
      }
    } else if (vttDraftPoints.length == 1) {
      vttDraftPoints.add(next);
    } else {
      vttDraftPoints[vttDraftPoints.length - 1] = next;
    }
    vttCanvasRevision.value++;
  }

  void _vttCanvasPanEnd(Size size, OculumVttScene scene) {
    final points = List<Offset>.from(vttDraftPoints);
    vttDraftPoints.clear();
    vttPointerStart = null;
    vttCanvasRevision.value++;
    if (points.isEmpty ||
        !identical(scene, activeVttScene) ||
        !vttCanManageMap ||
        !vttAvailableTools.contains(vttTool) ||
        !_vttToolUsesDrag(vttTool)) {
      return;
    }
    final normalized = points
        .map((point) => OculumVttPoint.fromOffset(point, size).toJson())
        .toList(growable: false);
    if (const {
          OculumVttTool.wall,
          OculumVttTool.halfWall,
          OculumVttTool.door,
        }.contains(vttTool) &&
        (!vttModuleEnabled('walls_doors') ||
            listEquals(normalized.first, normalized.last))) {
      return;
    }
    if (vttTool == OculumVttTool.trigger) {
      unawaited(showVttTriggerEditor(normalized));
      return;
    }
    mutateActiveVttScene((active) {
      switch (vttTool) {
        case OculumVttTool.fogReveal:
        case OculumVttTool.fogHide:
          final layer = active.fogLayers.putIfAbsent(
            vttFogAudience,
            () => <Map<String, dynamic>>[],
          );
          layer.add(<String, dynamic>{
            'id': oculumVttGenerateId('fog'),
            'mode': vttTool == OculumVttTool.fogReveal ? 'reveal' : 'hide',
            'shape': points.length > 2 ? 'brush' : 'circle',
            'points': normalized,
            'width': 72,
            'updatedAt': DateTime.now().toIso8601String(),
          });
          if (layer.length > oculumVttMaxFogOperations) {
            layer.removeRange(0, layer.length - oculumVttMaxFogOperations);
          }
          active.fogEnabled = true;
          break;
        case OculumVttTool.wall:
        case OculumVttTool.halfWall:
        case OculumVttTool.door:
          final low = vttTool == OculumVttTool.halfWall;
          active.walls.add(<String, dynamic>{
            'id': oculumVttGenerateId('wall'),
            'type': vttTool.name,
            'a': normalized.first,
            'b': normalized.last,
            'open': false,
            'secret': false,
            'blocksMovement': true,
            'blocksVision': !low,
            if (low) 'blocksShots': false,
            if (low) 'halfHeight': true,
          });
          break;
        default:
          active.drawings.add(<String, dynamic>{
            'id': oculumVttGenerateId('draw'),
            'type': switch (vttTool) {
              OculumVttTool.rectangle => 'rectangle',
              OculumVttTool.circle => 'circle',
              OculumVttTool.cone => 'cone',
              _ => 'line',
            },
            'points': normalized,
            'colorArgb': tertiaryColor.toARGB32(),
            'width': 3,
            'filled': vttTool == OculumVttTool.cone,
            'visibleToPlayers': true,
          });
      }
    });
  }

  void _vttCanvasTap(Offset point, Size size, OculumVttScene scene) {
    if (size.isEmpty ||
        !vttCanSelectTool(vttTool) ||
        !vttAvailableTools.contains(vttTool)) {
      return;
    }
    final snapped = _vttMaybeSnap(point, scene, size.width);
    switch (vttTool) {
      case OculumVttTool.ruler:
        // Store normalized coordinates to retain anchors after device rotation.
        final anchor = OculumVttPoint.fromOffset(snapped, size);
        vttMeasurePoints.add(Offset(anchor.x, anchor.y));
        if (vttMeasurePoints.length > 24) vttMeasurePoints.removeAt(0);
        vttCanvasRevision.value++;
        break;
      case OculumVttTool.note:
        unawaited(showVttNoteEditor(OculumVttPoint.fromOffset(snapped, size)));
        break;
      case OculumVttTool.ping:
        addVttPing(OculumVttPoint.fromOffset(snapped, size));
        break;
      case OculumVttTool.light:
        addVttLight(OculumVttPoint.fromOffset(snapped, size));
        break;
      case OculumVttTool.erase:
        eraseVttElementAt(OculumVttPoint.fromOffset(snapped, size));
        break;
      default:
        break;
    }
  }

  void addVttPing(OculumVttPoint point) {
    if (!vttCanPing) return;
    final scene = vttShowingRemoteScene
        ? realtimeVisibleVttScene
        : activeVttScene;
    if (scene == null) return;
    final drawing = <String, dynamic>{
      'id': oculumVttGenerateId('ping'),
      'type': 'ping',
      'points': <List<double>>[point.toJson()],
      'colorArgb': tertiaryColor.toARGB32(),
      'visibleToPlayers': true,
      'expiresAt': DateTime.now()
          .add(const Duration(seconds: 4))
          .toIso8601String(),
    };
    insertVttPingDrawing(scene, drawing);
    if (realtimeService?.isConnected == true &&
        (vttUsesLocalMasterRoomState || vttShowingRemoteScene)) {
      unawaited(
        sendRealtimeVttPing(
          scene: scene,
          drawing: drawing,
          authoritative: vttUsesLocalMasterRoomState,
        ),
      );
    }
  }

  Map<String, dynamic> createVttPingDrawingFromPayload(
    Map<String, dynamic> payload,
  ) {
    return <String, dynamic>{
      'id': '${payload['pingId'] ?? oculumVttGenerateId('ping')}',
      'type': 'ping',
      'points': <List<double>>[
        <double>[
          _oculumVttDouble(payload['x'], 0.5).clamp(0.0, 1.0),
          _oculumVttDouble(payload['y'], 0.5).clamp(0.0, 1.0),
        ],
      ],
      'colorArgb': _oculumVttInt(
        payload['colorArgb'],
        tertiaryColor.toARGB32(),
      ),
      'visibleToPlayers': true,
      'expiresAt': DateTime.now()
          .add(const Duration(seconds: 4))
          .toIso8601String(),
    };
  }

  void insertVttPingDrawing(
    OculumVttScene scene,
    Map<String, dynamic> drawing,
  ) {
    final id = '${drawing['id'] ?? ''}';
    if (id.isNotEmpty &&
        scene.drawings.any((item) => '${item['id'] ?? ''}' == id)) {
      return;
    }
    scene.drawings.add(drawing);
    vttCanvasRevision.value++;
    vttPingCleanupTimer?.cancel();
    vttPingCleanupTimer = Timer(const Duration(seconds: 5), () {
      final now = DateTime.now();
      for (final target in <OculumVttScene?>[
        activeVttScene,
        realtimeVisibleVttScene,
      ]) {
        target?.drawings.removeWhere((item) {
          final expiry = DateTime.tryParse('${item['expiresAt'] ?? ''}');
          return expiry != null && expiry.isBefore(now);
        });
      }
      vttCanvasRevision.value++;
    });
  }

  void addVttLight(OculumVttPoint point) {
    mutateActiveVttScene((scene) {
      scene.lights.add(<String, dynamic>{
        'id': oculumVttGenerateId('light'),
        'point': point.toJson(),
        'radius': 6,
        'colorArgb': const Color(0xFFFFD27A).toARGB32(),
        'intensity': 0.72,
        'enabled': true,
      });
    });
  }

  Future<void> showVttNoteEditor(OculumVttPoint point) async {
    final source = activeVttScene;
    var noteText = '';
    final text = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t('Nota sulla mappa', 'Map note')),
        content: TextField(
          onChanged: (value) => noteText = value,
          autofocus: true,
          maxLength: 500,
          maxLines: 4,
          decoration: fieldDecoration(t('Testo', 'Text')),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(t('Annulla', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, noteText.trim()),
            child: Text(t('Salva', 'Save')),
          ),
        ],
      ),
    );
    if (!mounted ||
        text == null ||
        text.isEmpty ||
        !identical(source, activeVttScene)) {
      return;
    }
    mutateActiveVttScene((scene) {
      scene.drawings.add(<String, dynamic>{
        'id': oculumVttGenerateId('note'),
        'type': 'note',
        'points': <List<double>>[point.toJson()],
        'label': text,
        'colorArgb': tertiaryColor.toARGB32(),
        'visibleToPlayers': true,
      });
    });
  }

  Future<void> showVttTriggerEditor(List<List<double>> points) async {
    final source = activeVttScene;
    var action = 'message';
    var once = true;
    var triggerText = '';
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(t('Zona interattiva', 'Interactive zone')),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                DropdownButtonFormField<String>(
                  initialValue: action,
                  decoration: fieldDecoration(t('Azione', 'Action')),
                  items: <DropdownMenuItem<String>>[
                    for (final entry in <String, String>{
                      'message': t('Mostra testo', 'Show text'),
                      'scene': t('Cambia scena', 'Change scene'),
                      'teleport': t('Teletrasporta', 'Teleport'),
                      'status': t('Applica stato', 'Apply status'),
                      'initiative': t('Avvia iniziativa', 'Start initiative'),
                      'reveal': t('Rivela zona', 'Reveal area'),
                    }.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                  ],
                  onChanged: (value) =>
                      setDialogState(() => action = value ?? action),
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (value) => triggerText = value,
                  maxLines: 3,
                  decoration: fieldDecoration(
                    t('Testo, stato o ID scena', 'Text, status or scene ID'),
                  ),
                ),
                SwitchListTile.adaptive(
                  value: once,
                  onChanged: (value) => setDialogState(() => once = value),
                  title: Text(t('Una sola volta', 'Once only')),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(t('Annulla', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, <String, dynamic>{
                'action': action,
                'payload': triggerText.trim(),
                'once': once,
              }),
              child: Text(t('Crea', 'Create')),
            ),
          ],
        ),
      ),
    );
    if (!mounted || result == null || !identical(source, activeVttScene)) {
      return;
    }
    mutateActiveVttScene((scene) {
      scene.triggers.add(<String, dynamic>{
        'id': oculumVttGenerateId('trigger'),
        'points': points,
        ...result,
        'enabled': true,
        'firedFor': <String>[],
      });
    });
  }

  void eraseVttElementAt(OculumVttPoint point) {
    final target = Offset(point.x, point.y);
    mutateActiveVttScene((scene) {
      bool removeNearest(List<Map<String, dynamic>> items) {
        for (var i = items.length - 1; i >= 0; i--) {
          final rawPoints = items[i]['points'];
          final points = rawPoints is List
              ? rawPoints
                    .map(OculumVttPoint.fromJson)
                    .map((p) => Offset(p.x, p.y))
                    .toList()
              : <Offset>[];
          if (points.isEmpty && items[i]['point'] != null) {
            final p = OculumVttPoint.fromJson(items[i]['point']);
            points.add(Offset(p.x, p.y));
          }
          if (points.any((p) => (p - target).distance < 0.055) ||
              (points.length >= 2 &&
                  _oculumVttPointSegmentDistance(
                        target,
                        points.first,
                        points.last,
                      ) <
                      0.035)) {
            items.removeAt(i);
            return true;
          }
        }
        return false;
      }

      if (removeNearest(scene.drawings)) return;
      if (removeNearest(scene.lights)) return;
      if (removeNearest(scene.triggers)) return;
      for (var i = scene.walls.length - 1; i >= 0; i--) {
        final a = OculumVttPoint.fromJson(scene.walls[i]['a']);
        final b = OculumVttPoint.fromJson(scene.walls[i]['b']);
        if (_oculumVttPointSegmentDistance(
              target,
              Offset(a.x, a.y),
              Offset(b.x, b.y),
            ) <
            0.035) {
          scene.walls.removeAt(i);
          return;
        }
      }
      final layer = scene.fogLayers[vttFogAudience];
      if (layer != null && layer.isNotEmpty) layer.removeLast();
    });
  }

  Future<void> showVttCanvasContextMenu(
    Offset globalPosition,
    Offset localPosition,
    Size size,
  ) async {
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlay == null) return;
    final point = OculumVttPoint.fromOffset(localPosition, size);
    final contextScene = vttSceneForDisplay();
    final normalizedTarget = Offset(point.x, point.y);
    final hitRadius = max(0.012, 18 / max(1.0, min(size.width, size.height)));
    Map<String, dynamic>? nearbyWall;
    var nearbyWallDistance = double.infinity;
    final walls = vttModuleEnabled('walls_doors')
        ? contextScene.walls
        : const <Map<String, dynamic>>[];
    for (final wall in walls) {
      final a = OculumVttPoint.fromJson(wall['a']);
      final b = OculumVttPoint.fromJson(wall['b']);
      final distance = _oculumVttPointSegmentDistance(
        normalizedTarget,
        Offset(a.x, a.y),
        Offset(b.x, b.y),
      );
      if (distance <= hitRadius && distance < nearbyWallDistance) {
        nearbyWall = wall;
        nearbyWallDistance = distance;
      }
    }
    final nearbyIsDoor =
        vttModuleEnabled('walls_doors') &&
        '${nearbyWall?['type'] ?? 'wall'}' == 'door';
    final nearbyIsLow = nearbyWall != null && _vttWallIsLow(nearbyWall);
    final nearbyDoorOpen = _oculumVttBool(nearbyWall?['open']);
    final nearbyDoorSecret = _oculumVttBool(nearbyWall?['secret']);
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromPoints(globalPosition, globalPosition),
        Offset.zero & overlay.size,
      ),
      items: <PopupMenuEntry<String>>[
        if (vttCanPing)
          PopupMenuItem(
            value: 'ping',
            child: ListTile(
              leading: const Icon(Icons.gps_fixed),
              title: const Text('Ping'),
            ),
          ),
        if (vttCanManageMap) ...<PopupMenuEntry<String>>[
          PopupMenuItem(
            value: 'note',
            child: ListTile(
              leading: const Icon(Icons.note_add_outlined),
              title: Text(t('Aggiungi nota', 'Add note')),
            ),
          ),
          PopupMenuItem(
            value: 'light',
            child: ListTile(
              leading: const Icon(Icons.lightbulb_outline),
              title: Text(t('Aggiungi luce', 'Add light')),
            ),
          ),
          PopupMenuItem(
            value: 'reveal',
            child: ListTile(
              leading: const Icon(Icons.visibility),
              title: Text(t('Rivela qui', 'Reveal here')),
            ),
          ),
          PopupMenuItem(
            value: 'hide',
            child: ListTile(
              leading: const Icon(Icons.visibility_off),
              title: Text(t('Nascondi qui', 'Hide here')),
            ),
          ),
          if (nearbyIsDoor) ...<PopupMenuEntry<String>>[
            const PopupMenuDivider(),
            PopupMenuItem(
              value: 'toggle_door',
              child: ListTile(
                leading: Icon(
                  nearbyDoorOpen ? Icons.door_front_door : Icons.sensor_door,
                ),
                title: Text(
                  nearbyDoorOpen
                      ? t('Chiudi porta', 'Close door')
                      : t('Apri porta', 'Open door'),
                ),
              ),
            ),
            PopupMenuItem(
              value: 'toggle_secret',
              child: ListTile(
                leading: Icon(
                  nearbyDoorSecret ? Icons.visibility : Icons.visibility_off,
                ),
                title: Text(
                  nearbyDoorSecret
                      ? t('Rendi porta visibile', 'Reveal door')
                      : t('Rendi porta segreta', 'Make door secret'),
                ),
              ),
            ),
          ],
          if (nearbyIsLow ||
              (nearbyWall?['type'] == 'wall' &&
                  _oculumVttBool(nearbyWall?['blocksMovement'], true) &&
                  _oculumVttBool(nearbyWall?['blocksVision'], true)))
            PopupMenuItem(
              value: 'toggle_wall_height',
              child: ListTile(
                leading: Icon(
                  nearbyIsLow ? Icons.horizontal_rule : Icons.more_horiz,
                ),
                title: Text(
                  nearbyIsLow
                      ? t('Alza a muro intero', 'Raise to full wall')
                      : t('Abbassa a mezzo muro', 'Lower to half wall'),
                ),
              ),
            ),
          if (nearbyWall != null)
            PopupMenuItem(
              value: 'remove_wall',
              child: ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(
                  nearbyIsDoor
                      ? t('Rimuovi porta', 'Remove door')
                      : nearbyIsLow
                      ? t('Rimuovi mezzo muro', 'Remove half wall')
                      : t('Rimuovi parete', 'Remove wall'),
                ),
              ),
            ),
          PopupMenuItem(
            value: 'paste_token',
            child: ListTile(
              leading: const Icon(Icons.content_paste),
              title: Text(t('Incolla token', 'Paste token')),
            ),
          ),
          const PopupMenuDivider(),
          PopupMenuItem(
            value: 'undo',
            enabled: vttUndoHistory.isNotEmpty,
            child: ListTile(
              leading: const Icon(Icons.undo),
              title: Text(t('Annulla', 'Undo')),
            ),
          ),
          PopupMenuItem(
            value: 'redo',
            enabled: vttRedoHistory.isNotEmpty,
            child: ListTile(
              leading: const Icon(Icons.redo),
              title: Text(t('Ripristina', 'Redo')),
            ),
          ),
        ],
        if (!vttCanManageMap &&
            vttCanOpenDoors &&
            nearbyIsDoor &&
            !nearbyDoorSecret)
          PopupMenuItem(
            value: 'toggle_door',
            child: ListTile(
              leading: Icon(
                nearbyDoorOpen ? Icons.door_front_door : Icons.sensor_door,
              ),
              title: Text(
                nearbyDoorOpen
                    ? t('Chiudi porta', 'Close door')
                    : t('Apri porta', 'Open door'),
              ),
            ),
          ),
        PopupMenuItem(
          value: 'reset_view',
          child: ListTile(
            leading: const Icon(Icons.center_focus_strong),
            title: Text(t('Centra vista', 'Center view')),
          ),
        ),
      ],
    );
    if (!mounted ||
        choice == null ||
        !identical(contextScene, vttSceneForDisplay())) {
      return;
    }
    if (!vttCanManageMap &&
        choice != 'reset_view' &&
        choice != 'ping' &&
        choice != 'toggle_door') {
      return;
    }
    if (const {
          'toggle_door',
          'toggle_secret',
          'toggle_wall_height',
          'remove_wall',
        }.contains(choice) &&
        (!vttModuleEnabled('walls_doors') ||
            !contextScene.walls.contains(nearbyWall))) {
      return;
    }
    void mutateNearbyWall(void Function(Map<String, dynamic> wall) update) {
      final wallId = '${nearbyWall?['id'] ?? ''}';
      if (wallId.isEmpty) return;
      void apply(OculumVttScene scene) {
        final index = scene.walls.indexWhere(
          (wall) => '${wall['id'] ?? ''}' == wallId,
        );
        if (index >= 0) update(scene.walls[index]);
      }

      if (vttCanManageMap) {
        mutateActiveVttScene(apply);
      } else if (vttCanOpenDoors && vttShowingRemoteScene) {
        final scene = realtimeVisibleVttScene;
        if (scene == null) return;
        apply(scene);
        vttCanvasRevision.value++;
        final door = scene.walls.where(
          (wall) => '${wall['id'] ?? ''}' == wallId,
        );
        if (door.isNotEmpty) {
          unawaited(
            sendRealtimeVttDoorState(
              door.first,
              _oculumVttBool(door.first['open']),
            ),
          );
        }
      } else if (vttCanOpenDoors) {
        apply(activeVttScene);
        activeVttScene.touch();
        vttCanvasRevision.value++;
        programmaSalvataggio(invalidateCaches: false);
      }
    }

    switch (choice) {
      case 'ping':
        addVttPing(point);
        break;
      case 'note':
        await showVttNoteEditor(point);
        break;
      case 'light':
        addVttLight(point);
        break;
      case 'reveal':
        mutateActiveVttScene((scene) {
          scene.fogEnabled = true;
          scene.fogLayers
              .putIfAbsent(vttFogAudience, () => <Map<String, dynamic>>[])
              .add(<String, dynamic>{
                'id': oculumVttGenerateId('fog'),
                'mode': 'reveal',
                'shape': 'circle',
                'points': <List<double>>[
                  <double>[max(0, point.x - 0.06), max(0, point.y - 0.06)],
                  <double>[min(1, point.x + 0.06), min(1, point.y + 0.06)],
                ],
              });
        });
        break;
      case 'hide':
        mutateActiveVttScene((scene) {
          scene.fogEnabled = true;
          scene.fogLayers
              .putIfAbsent(vttFogAudience, () => <Map<String, dynamic>>[])
              .add(<String, dynamic>{
                'id': oculumVttGenerateId('fog'),
                'mode': 'hide',
                'shape': 'circle',
                'points': <List<double>>[
                  <double>[max(0, point.x - 0.06), max(0, point.y - 0.06)],
                  <double>[min(1, point.x + 0.06), min(1, point.y + 0.06)],
                ],
              });
        });
        break;
      case 'toggle_door':
        mutateNearbyWall((wall) => wall['open'] = !nearbyDoorOpen);
        break;
      case 'toggle_secret':
        mutateNearbyWall((wall) => wall['secret'] = !nearbyDoorSecret);
        break;
      case 'toggle_wall_height':
        if (!vttCanManageMap || vttShowingRemoteScene) return;
        mutateNearbyWall((wall) {
          wall['type'] = nearbyIsLow ? 'wall' : 'halfWall';
          wall['blocksVision'] = nearbyIsLow;
          wall['blocksMovement'] = true;
          if (nearbyIsLow) {
            wall.remove('blocksShots');
            wall.remove('halfHeight');
          } else {
            wall['blocksShots'] = false;
            wall['halfHeight'] = true;
          }
        });
        break;
      case 'remove_wall':
        final wallId = '${nearbyWall?['id'] ?? ''}';
        if (wallId.isNotEmpty) {
          mutateActiveVttScene((scene) {
            scene.walls.removeWhere((wall) => '${wall['id'] ?? ''}' == wallId);
          });
        }
        break;
      case 'paste_token':
        await incollaTokenImmagineMappa();
        break;
      case 'undo':
        undoVttChange();
        break;
      case 'redo':
        redoVttChange();
        break;
      case 'reset_view':
        resetMapView();
        break;
    }
  }

  Offset vttConstrainTokenDelta(
    Map<String, dynamic> token,
    Offset requested,
    double width,
    double height,
  ) {
    if (!vttModuleEnabled('walls_doors') ||
        (vttUsesLocalMasterRoomState && vttState.masterBypassCollisions)) {
      return requested;
    }
    final start = Offset(
      localMapTokenAxis(token, 'x'),
      localMapTokenAxis(token, 'y'),
    );
    final end = Offset(
      (start.dx + requested.dx / max(1.0, width)).clamp(0.0, 1.0),
      (start.dy + requested.dy / max(1.0, height)).clamp(0.0, 1.0),
    );
    return oculumVttMovementBlocked(
          start,
          end,
          activeVttScene.walls,
          token: token,
        )
        ? Offset.zero
        : requested;
  }

  void evaluateVttTriggersForToken(Map<String, dynamic> token) {
    if (!vttModuleEnabled('triggers') || activeVttScene.triggers.isEmpty) {
      return;
    }
    final position = Offset(
      localMapTokenAxis(token, 'x'),
      localMapTokenAxis(token, 'y'),
    );
    final tokenId = '${token['id'] ?? token['sheetTag'] ?? 'token'}';
    String? sceneToActivate;
    var changed = false;
    for (final trigger in activeVttScene.triggers) {
      if (!_oculumVttBool(trigger['enabled'], true)) continue;
      final points = trigger['points'] is List
          ? (trigger['points'] as List)
                .map(OculumVttPoint.fromJson)
                .map((point) => Offset(point.x, point.y))
                .toList(growable: false)
          : const <Offset>[];
      if (points.isEmpty ||
          !_oculumVttRectFromPoints(points).contains(position)) {
        continue;
      }
      final firedFor = trigger['firedFor'] is List
          ? (trigger['firedFor'] as List).map((value) => '$value').toList()
          : <String>[];
      if (_oculumVttBool(trigger['once']) && firedFor.contains(tokenId)) {
        continue;
      }
      final action = '${trigger['action'] ?? 'message'}';
      final payload = '${trigger['payload'] ?? ''}'.trim();
      switch (action) {
        case 'scene':
          final target = vttState.scenes.firstWhere(
            (scene) =>
                scene.id == payload ||
                scene.name.toLowerCase() == payload.toLowerCase(),
            orElse: () => activeVttScene,
          );
          if (target.id != activeVttScene.id) sceneToActivate = target.id;
          break;
        case 'teleport':
          final coordinates = payload
              .split(RegExp(r'[,; ]+'))
              .map((value) => double.tryParse(value.replaceAll(',', '.')))
              .whereType<double>()
              .toList();
          if (coordinates.length >= 2) {
            token['x'] = coordinates[0].clamp(0.0, 1.0).toDouble();
            token['y'] = coordinates[1].clamp(0.0, 1.0).toDouble();
          }
          break;
        case 'status':
          final conditions = token['conditions'] is List
              ? (token['conditions'] as List).map((value) => '$value').toList()
              : <String>[];
          if (payload.isNotEmpty && !conditions.contains(payload)) {
            conditions.add(payload);
            token['conditions'] = conditions;
          }
          break;
        case 'initiative':
          if (canSendLocalMapTokenToInitiative(token)) {
            sendLocalMapTokenToInitiative(token);
          }
          break;
        case 'reveal':
          activeVttScene.fogEnabled = true;
          activeVttScene.fogLayers
              .putIfAbsent(vttFogAudience, () => <Map<String, dynamic>>[])
              .add(<String, dynamic>{
                'id': oculumVttGenerateId('fog'),
                'mode': 'reveal',
                'shape': 'circle',
                'points': <List<double>>[
                  <double>[
                    max(0, position.dx - 0.05),
                    max(0, position.dy - 0.05),
                  ],
                  <double>[
                    min(1, position.dx + 0.05),
                    min(1, position.dy + 0.05),
                  ],
                ],
              });
          break;
        default:
          if (payload.isNotEmpty) {
            risultato = payload;
            aggiungiLog(payload);
          }
      }
      if (_oculumVttBool(trigger['once'])) {
        firedFor.add(tokenId);
        trigger['firedFor'] = firedFor;
      }
      changed = true;
    }
    if (!changed) return;
    activeVttScene.tokens = localMapTokens
        .map((item) => _oculumVttDeepMap(item))
        .toList(growable: true);
    activeVttScene.touch();
    notifyVttCanvasChanged(save: true, publish: true);
    if (sceneToActivate != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) activateVttScene(sceneToActivate!);
      });
    }
  }
}
