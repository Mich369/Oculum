import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/oculum_lite_run.dart';

class OculumLiteFloorMap extends StatefulWidget {
  const OculumLiteFloorMap({
    super.key,
    required this.run,
    this.followedAccount,
    this.showSecretRadar = true,
    this.tiny = false,
    this.onOpen,
    this.onMark,
    this.view,
  });
  final LiteRun run;
  final String? followedAccount;
  final bool showSecretRadar;
  final bool tiny;
  final ValueChanged<bool>? onOpen;
  final VoidCallback? onMark;
  final Listenable? view;

  @override
  State<OculumLiteFloorMap> createState() => _OculumLiteFloorMapState();
}

class _OculumLiteFloorMapState extends State<OculumLiteFloorMap> {
  math.Point<double>? _localPin;
  String? _pinArena;
  DialogRoute<void>? _mapRoute;

  @override
  void dispose() {
    final route = _mapRoute;
    if (route != null) {
      // Removing the minimap can happen while the page is building a new
      // arena. Retire only its dialog, not a newer modal on the same stack.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
    super.dispose();
  }

  LiteFloorPlatform? _radarChamber() {
    if (!widget.showSecretRadar) return null;
    final account = widget.followedAccount;
    final actor = account == null ? null : widget.run.coopFighter(account);
    if (account != null && actor == null) return null;
    return widget.run.secretRadarChamber(fighter: actor);
  }

  math.Point<double>? get _pin => widget.onMark != null
      ? widget.run.mapWaypoint
      : _pinArena == widget.run.inputArena
      ? _localPin
      : null;

  math.Point<double>? get _trackedPosition {
    final account = widget.followedAccount;
    return account == null
        ? widget.run.position
        : widget.run.coopFighter(account)?.position;
  }

  void _mark(math.Point<double>? point, String arena) {
    if (widget.onMark case final onMark?) {
      widget.run.markMapPoint(point);
      onMark();
    } else {
      _pinArena = point == null ? null : arena;
      _localPin = point;
    }
  }

  Future<void> _show() async {
    if (_mapRoute != null) return;
    final arena = widget.run.inputArena;
    final onOpen = widget.onOpen;
    final navigator = Navigator.of(context, rootNavigator: true);
    bool current() => mounted && widget.run.inputArena == arena;
    final route = DialogRoute<void>(
      context: context,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) {
          if (!current()) return const SizedBox.shrink();
          return AlertDialog(
            title: const Text('Mappa del piano'),
            constraints: BoxConstraints(
              maxWidth: widget.run.hasFloorWings ? 850 : 560,
            ),
            content: SizedBox(
              width: widget.run.hasFloorWings ? 760 : 480,
              child: AspectRatio(
                aspectRatio: widget.run.width / widget.run.height,
                child: LayoutBuilder(
                  builder: (context, box) => GestureDetector(
                    key: const ValueKey('oculum-floor-map-surface'),
                    onTapUp: (tap) {
                      if (!current()) return;
                      final dx = box.maxWidth / widget.run.width;
                      final dy = box.maxHeight / widget.run.height;
                      if (_pin case final pin?) {
                        final center = Offset(pin.x * dx, pin.y * dy);
                        if ((tap.localPosition - center).distance <= 14) {
                          refresh(() => _mark(null, arena));
                          return;
                        }
                      }
                      final at = math.Point(
                        tap.localPosition.dx / dx,
                        tap.localPosition.dy / dy,
                      );
                      if (!_mappedWalkable(widget.run, at) ||
                          _radarChamber()?.contains(at) == true) {
                        return;
                      }
                      refresh(() => _mark(at, arena));
                    },
                    child: CustomPaint(painter: _painter(showLabels: true)),
                  ),
                ),
              ),
            ),
            actions: [
              if (widget.run.inputArena == arena && _pin != null)
                TextButton(
                  onPressed: () {
                    if (current()) {
                      refresh(() => _mark(null, arena));
                    }
                  },
                  child: const Text('Togli segno'),
                ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Chiudi'),
              ),
            ],
          );
        },
      ),
    );
    _mapRoute = route;
    onOpen?.call(true);
    try {
      await navigator.push(route);
    } finally {
      _mapRoute = null;
      if (mounted) setState(() {});
      onOpen?.call(false);
    }
  }

  _FloorMapPaint _painter({bool showLabels = false}) => _FloorMapPaint(
    widget.run,
    widget.followedAccount,
    _pin,
    showLabels,
    _radarChamber,
    repaint: widget.view,
  );

  Widget _waypointGuide(math.Point<double> pin) {
    Widget guide() {
      final position = _trackedPosition;
      if (position == null) return const SizedBox.shrink();
      final delta = pin - position;
      final distance = delta.magnitude;
      final arrived = distance <= 1;
      final bearing = math.atan2(delta.y, delta.x);
      const directions = [
        'est',
        'sud-est',
        'sud',
        'sud-ovest',
        'ovest',
        'nord-ovest',
        'nord',
        'nord-est',
      ];
      final direction = directions[(bearing / (math.pi / 4)).round() % 8];
      final meters = distance.ceil();
      const light = Color(0xfff8cf84);
      return Semantics(
        label: arrived ? 'Sei sul segno' : 'Segno a $direction, $meters metri',
        excludeSemantics: true,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Color(0xff705654))),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (arrived)
                  const Icon(Icons.adjust, size: 13, color: light)
                else
                  Transform.rotate(
                    angle: bearing + math.pi / 2,
                    child: const Icon(Icons.navigation, size: 13, color: light),
                  ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    arrived ? 'Sul segno' : '$meters m',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: light, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final view = widget.view;
    return view == null
        ? guide()
        : ListenableBuilder(listenable: view, builder: (context, _) => guide());
  }

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xf1211923),
    shape: const RoundedRectangleBorder(
      side: BorderSide(color: Color(0xff705654)),
      borderRadius: BorderRadius.all(Radius.circular(5)),
    ),
    clipBehavior: Clip.antiAlias,
    child: Tooltip(
      message: 'Apri mappa del piano',
      child: InkWell(
        onTap: _show,
        child: SizedBox(
          width: widget.tiny ? 98 : 128,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: widget.tiny ? 63 : 82,
                child: CustomPaint(painter: _painter()),
              ),
              if (_pin case final pin?) _waypointGuide(pin),
            ],
          ),
        ),
      ),
    ),
  );
}

bool _mappedWalkable(LiteRun run, math.Point<double> point) {
  if (run.usesSuspendedFloor) {
    return run.visibleSuspendedPlatforms.any(
      (deck) =>
          run.hasMapped(deck.sector) &&
          point.x >= deck.left &&
          point.x <= deck.right &&
          point.y >= deck.top &&
          point.y <= deck.bottom,
    );
  }
  return run.floorRooms.any(
    (room) => run.hasMapped(room.sector) && room.contains(point),
  );
}

class _FloorMapPaint extends CustomPainter {
  _FloorMapPaint(
    this.run,
    this.followedAccount,
    this.pin,
    this.labels,
    this.radarChamber, {
    super.repaint,
  });
  final LiteRun run;
  final String? followedAccount;
  final math.Point<double>? pin;
  final bool labels;
  final LiteFloorPlatform? Function() radarChamber;
  (List<LiteFloorPlatform>, double, double, int)? _coastKey;
  Path? _coast;

  void _paintSuspendedMap(Canvas canvas, double dx, double dy) {
    final plates = run.visibleSuspendedPlatforms;
    final seed67 = run.usesSeed67Map;
    var discovered = 0;
    if (!seed67) {
      for (final sector in LiteMapSector.values) {
        if (run.hasMapped(sector)) discovered |= 1 << sector.index;
      }
    }
    final key = (plates, dx, dy, discovered);
    final rebuildCoast = _coastKey != key;
    if (rebuildCoast) {
      _coastKey = key;
      _coast = null;
    }
    final labelsFor = labels && !seed67 ? <LiteMapSector, Rect>{} : null;
    for (final plate in plates) {
      if (!seed67 && !run.hasMapped(plate.sector)) continue;
      final rect = Rect.fromLTRB(
        plate.left * dx,
        plate.top * dy,
        plate.right * dx,
        plate.bottom * dy,
      );
      if (rebuildCoast && (!seed67 || !plate.bridge)) {
        final border = Path()..addRect(rect);
        final priorCoast = _coast;
        _coast = priorCoast == null
            ? border
            : Path.combine(PathOperation.union, priorCoast, border);
      }
      final tone = seed67 && plate.bridge
          ? const Color(0xff39303b)
          : plate.bridge
          ? const Color(0xff745e55)
          : switch (plate.sector) {
              LiteMapSector.ingresso => const Color(0xff5a465d),
              LiteMapSector.fianco => const Color(0xff4d5557),
              LiteMapSector.cuore => const Color(0xff594d54),
              LiteMapSector.retro => const Color(0xff485164),
              LiteMapSector.uscita => const Color(0xff624c60),
              LiteMapSector.tesoro => const Color(0xff614b41),
              LiteMapSector.parkour => const Color(0xff435468),
              LiteMapSector.deviazione => const Color(0xff6b514c),
              LiteMapSector.varco => const Color(0xff504264),
              LiteMapSector.galleria => const Color(0xff53605b),
              LiteMapSector.alaAlta => const Color(0xff625370),
              LiteMapSector.alaBassa => const Color(0xff55614f),
              LiteMapSector.corteEst => const Color(0xff66504b),
              LiteMapSector.annessoEst => const Color(0xff655842),
            };
      canvas.drawRect(rect, Paint()..color = tone);
      if (labelsFor != null && !plate.bridge) {
        final prior = labelsFor[plate.sector];
        final isArena = plate.sector == LiteMapSector.uscita;
        final arena = Offset(
          run.chamberCenter.x * dx,
          run.chamberCenter.y * dy,
        );
        if (prior == null ||
            (isArena && rect.contains(arena) && !prior.contains(arena)) ||
            ((!isArena || rect.contains(arena) == prior.contains(arena)) &&
                rect.width * rect.height > prior.width * prior.height)) {
          labelsFor[plate.sector] = rect;
        }
      }
    }
    if (_coast case final coast?) {
      canvas.drawPath(
        coast,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = labels ? 1.0 : .6
          ..color = const Color(0xff94767d),
      );
    }
    if (labelsFor == null) return;
    for (final room in run.floorRooms) {
      final rect = labelsFor[room.sector];
      final gallery = room.sector == LiteMapSector.galleria;
      if (rect == null || (rect.width < 37 && !gallery)) continue;
      final label =
          TextPainter(
            text: TextSpan(
              text: room.label,
              style: const TextStyle(
                color: Color(0xffead2bb),
                fontSize: 8.5,
                fontFamily: 'Poppins',
                shadows: [Shadow(color: Color(0xff09070e), blurRadius: 2)],
              ),
            ),
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            maxLines: 2,
            ellipsis: '…',
          )..layout(
            maxWidth: gallery ? math.max(60.0, rect.width - 8) : rect.width - 8,
          );
      label.paint(
        canvas,
        Offset(
          rect.center.dx - label.width / 2,
          gallery ? rect.top - label.height - 2 : rect.top + 4,
        ),
      );
      label.dispose();
    }
  }

  static const allies = [
    Color(0xffa8d9fa),
    Color(0xffffd486),
    Color(0xffe09bd6),
    Color(0xffa8aaff),
    Color(0xfffba68f),
    Color(0xffeee7dc),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final dx = size.width / run.width, dy = size.height / run.height;
    Offset p(math.Point<double> at) => Offset(at.x * dx, at.y * dy);
    final rooms = run.usesSuspendedFloor
        ? const <LiteFloorRoom>[]
        : run.floorRooms;
    const outline = Color(0xff53434e);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = run.usesSuspendedFloor
            ? const Color(0xff08070c)
            : const Color(0xff18131c),
    );
    if (run.usesSuspendedFloor) {
      _paintSuspendedMap(canvas, dx, dy);
    } else {
      for (final room in rooms) {
        if (!run.hasMapped(room.sector)) continue;
        final rect = Rect.fromLTRB(
          room.left * dx,
          room.top * dy,
          room.right * dx,
          room.bottom * dy,
        ).deflate(labels ? 2.6 : 1.15);
        final shade = switch (room.sector) {
          LiteMapSector.ingresso => const Color(0xff413246),
          LiteMapSector.fianco => const Color(0xff3e4549),
          LiteMapSector.cuore => const Color(0xff514047),
          LiteMapSector.retro => const Color(0xff343d4d),
          LiteMapSector.uscita => const Color(0xff423a4d),
          LiteMapSector.tesoro => const Color(0xff51423d),
          LiteMapSector.parkour => const Color(0xff3a4655),
          LiteMapSector.deviazione => const Color(0xff503e3b),
          LiteMapSector.varco => const Color(0xff493952),
          LiteMapSector.galleria => const Color(0xff3e4c43),
          LiteMapSector.alaAlta => const Color(0xff4a3d55),
          LiteMapSector.alaBassa => const Color(0xff414e3b),
          LiteMapSector.corteEst => const Color(0xff4e3e38),
          LiteMapSector.annessoEst => const Color(0xff51472f),
        };
        canvas.drawRect(rect, Paint()..color = shade);
        canvas.drawRect(
          rect,
          Paint()
            ..color = outline
            ..strokeWidth = 1.0
            ..style = PaintingStyle.stroke,
        );
      }
    }
    for (final wall in run.obstacles) {
      if (wall.secretGate || !_mappedWalkable(run, wall.center)) continue;
      final rect = Rect.fromLTWH(
        wall.left * dx,
        wall.top * dy,
        wall.width * dx,
        wall.height * dy,
      );
      canvas.drawRect(
        rect,
        Paint()
          ..color = wall.mapShortcut
              ? const Color(0xffc2825e)
              : const Color(0xff24202a),
      );
    }
    if (labels && !run.usesSuspendedFloor) {
      for (final room in rooms) {
        if (!run.hasMapped(room.sector)) continue;
        final left = room.left * dx;
        final right = room.right * dx;
        final top = room.top * dy;
        final bottom = room.bottom * dy;
        if (right - left < 36) continue;
        final label = TextPainter(
          text: TextSpan(
            text: room.label,
            style: const TextStyle(
              color: Color(0xffecd0b4),
              fontFamily: 'Poppins',
              fontSize: 10,
              shadows: [Shadow(color: Color(0xff100c15), blurRadius: 2)],
            ),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          maxLines: 2,
        )..layout(maxWidth: right - left - 8);
        final y = run.usesExplorableFloor
            ? room.sector == LiteMapSector.ingresso
                  ? bottom - label.height - 7
                  : top + 9
            : (top + bottom - label.height) / 2;
        label.paint(canvas, Offset((left + right - label.width) / 2, y));
        label.dispose();
      }
    }
    if (run.hasMapped(LiteMapSector.uscita)) {
      if (run.hasChamber) {
        final at = p(run.chamberCenter);
        final r = labels ? 6.0 : 3.4;
        final diamond = Path()
          ..moveTo(at.dx, at.dy - r)
          ..lineTo(at.dx + r, at.dy)
          ..lineTo(at.dx, at.dy + r)
          ..lineTo(at.dx - r, at.dy)
          ..close();
        canvas.drawPath(
          diamond,
          Paint()
            ..color = run.stageClear
                ? const Color(0xff94a99b)
                : const Color(0xffdd886e),
        );
      }
      final q = p(run.portalPosition);
      canvas.drawCircle(
        q,
        labels ? 5 : 2.1,
        Paint()..color = const Color(0xffb69cdd),
      );
    }
    if (!run.usesSubArena &&
        (run.usesExplorableFloor
            ? run.stageClear && run.hasMapped(LiteMapSector.fianco)
            : run.hasMapped(LiteMapSector.ingresso))) {
      final q = p(run.shopPosition);
      canvas.drawRect(
        Rect.fromCenter(
          center: q,
          width: labels ? 7 : 3,
          height: labels ? 7 : 3,
        ),
        Paint()..color = const Color(0xffdcac6f),
      );
    }
    if (run.usesExplorableFloor) {
      for (final landmark in run.explorationLandmarks) {
        final color = switch (landmark.site) {
          LiteFloorSite.art => const Color(0xffbd9ae0),
          LiteFloorSite.merchant => const Color(0xffdcac6f),
          LiteFloorSite.encounter => const Color(0xffb7ba9a),
          _ => null,
        };
        if (color == null || !_mappedWalkable(run, landmark.position)) continue;
        final at = p(landmark.position);
        final radius = labels ? 4.0 : 2.0;
        canvas.drawCircle(
          at,
          radius + 1,
          Paint()..color = const Color(0xff120d17),
        );
        canvas.drawCircle(at, radius, Paint()..color = color);
        if (!labels ||
            run.usesSeed67Map ||
            landmark.site == LiteFloorSite.encounter) {
          continue;
        }
        final name = TextPainter(
          text: TextSpan(
            text: landmark.label,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 8.5,
              color: color,
            ),
          ),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          maxLines: 2,
        )..layout(maxWidth: 69);
        name.paint(canvas, at - Offset(name.width / 2, name.height + 5));
        name.dispose();
      }
    }
    if (run.usesSuspendedFloor) {
      final marker = Paint();
      for (final trap in run.floorTraps) {
        if (!_mappedWalkable(run, trap.position)) continue;
        final where = p(trap.position);
        final span = labels ? 3.4 : 1.65;
        marker.color = const Color(0xffd46e59);
        canvas.drawPath(
          Path()
            ..moveTo(where.dx, where.dy - span)
            ..lineTo(where.dx + span, where.dy + span)
            ..lineTo(where.dx - span, where.dy + span)
            ..close(),
          marker,
        );
      }
      for (final chest in run.floorChests) {
        if (!_mappedWalkable(run, chest.position) ||
            chest.state == LiteFloorChestState.awakened)
          continue;
        final where = p(chest.position);
        marker.color = chest.state == LiteFloorChestState.closed
            ? const Color(0xffedbe75)
            : const Color(0xff726358);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: where,
              width: labels ? 8 : 4,
              height: labels ? 6 : 3,
            ),
            const Radius.circular(1.0),
          ),
          marker,
        );
      }
    }
    if (run.vampireCoffinPosition case final at?
        when _mappedWalkable(run, at)) {
      final q = p(at);
      final size = labels ? 6.0 : 3.3;
      final color = run.vampireCoffinOpened
          ? const Color(0xff8e777d)
          : const Color(0xffdf8b9c);
      final coffin = Path()
        ..moveTo(q.dx - size * .43, q.dy - size)
        ..lineTo(q.dx + size * .43, q.dy - size)
        ..lineTo(q.dx + size * .75, q.dy - size * .42)
        ..lineTo(q.dx + size * .35, q.dy + size * .79)
        ..lineTo(q.dx - size * .35, q.dy + size * .79)
        ..lineTo(q.dx - size * .75, q.dy - size * .42)
        ..close();
      canvas.drawPath(coffin, Paint()..color = const Color(0xff321e2c));
      canvas.drawPath(
        coffin,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = labels ? 1.2 : .75,
      );
      if (!run.vampireCoffinOpened) {
        canvas.drawCircle(q, size * .25, Paint()..color = color);
      }
      if (labels) {
        final name = TextPainter(
          text: TextSpan(
            text: 'Bara del Vampiro',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 8.5,
              color: color,
            ),
          ),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          maxLines: 2,
        )..layout(maxWidth: 77);
        name.paint(canvas, q - Offset(name.width / 2, name.height + size + 2));
        name.dispose();
      }
    }
    if (run.revivalEyePosition case final at? when _mappedWalkable(run, at)) {
      final q = p(at);
      final span = labels ? 5.1 : 2.85;
      final rise = span * .55;
      final spent = run.revivalEyeSpent || run.revivalEyeCharges <= 0;
      final color = spent
          ? const Color(0xff897972)
          : run.revivalEyeCanAct
          ? const Color(0xffffdfa1)
          : const Color(0xffbc945e);
      final rim = Path()
        ..moveTo(q.dx - span, q.dy)
        ..quadraticBezierTo(q.dx, q.dy - rise * 2, q.dx + span, q.dy)
        ..quadraticBezierTo(q.dx, q.dy + rise * 2, q.dx - span, q.dy)
        ..close();
      canvas.drawPath(rim, Paint()..color = const Color(0xff291c23));
      canvas.drawPath(
        rim,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = labels ? 1.1 : .75,
      );
      if (spent) {
        canvas.drawLine(
          q - Offset(span * .62, 0),
          q + Offset(span * .62, 0),
          Paint()
            ..color = color
            ..strokeWidth = labels ? 1.1 : .65,
        );
      } else {
        canvas.drawCircle(q, labels ? 1.60 : .91, Paint()..color = color);
      }
    }
    if (run.secretRoomRevealed) {
      canvas.drawCircle(
        p(run.secretCachePosition),
        labels ? 5 : 2.25,
        Paint()..color = const Color(0xffcba2e4),
      );
    } else if (radarChamber() case final room?) {
      final rect = Rect.fromLTRB(
        room.left * dx,
        room.top * dy,
        room.right * dx,
        room.bottom * dy,
      );
      canvas.drawRect(rect, Paint()..color = Colors.black);
      canvas.drawRect(
        rect,
        Paint()
          ..color = const Color(0xff76607b)
          ..style = PaintingStyle.stroke
          ..strokeWidth = labels ? 1.35 : 1.0,
      );
    }
    if (pin case final dest?) {
      final q = p(dest);
      final r = labels ? 6.0 : 3.0;
      final pen = Paint()
        ..color = const Color(0xfff8cf84)
        ..strokeWidth = 1.1;
      canvas.drawLine(q - Offset(r, 0), q + Offset(r, 0), pen);
      canvas.drawLine(q - Offset(0, r), q + Offset(0, r), pen);
    }
    void token(math.Point<double> at, int index, bool local) {
      final center = p(at);
      final radius = labels ? 5.0 : 2.9;
      if (local)
        canvas.drawCircle(
          center,
          radius + 1.3,
          Paint()..color = Colors.white70,
        );
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = allies[index % allies.length],
      );
    }

    token(run.position, 0, followedAccount == null);
    for (final fighter in run.coopFighters) {
      token(
        fighter.position,
        run.coopPlayerSeat(fighter),
        followedAccount == fighter.account,
      );
    }
  }

  @override
  bool shouldRepaint(_FloorMapPaint oldDelegate) => true;
}
