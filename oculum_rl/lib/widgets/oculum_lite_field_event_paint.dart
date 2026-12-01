part of 'oculum_lite_arena.dart';

const _fieldEventArt = AssetImage(
  'assets/oculum/lite/sfide-facoltative-ink.webp',
);

void _appendFieldActors(
  LiteFieldEvent event,
  ui.Image atlas,
  Rect visible,
  Canvas canvas,
  List<(double, VoidCallback)> jobs,
  bool Function(math.Point<double>) masked,
) {
  void place(math.Point<double> point, VoidCallback draw) {
    final at = _offset(point);
    if (visible.inflate(2).contains(at) && !masked(point)) {
      jobs.add((at.dy, draw));
    }
  }

  if (event.kind == LiteFieldEventKind.waxPinata) {
    place(event.position, () => _paintWaxPinata(canvas, atlas, event));
  } else if (event.phase == LiteFieldEventPhase.ready) {
    place(event.position, () {
      _fieldEchoBody(canvas, atlas, _offset(event.position), 3, true);
    });
  } else if (event.phase == LiteFieldEventPhase.active) {
    for (final echo in event.echoes) {
      place(echo.position, () {
        final phase = event.elapsed * 8.2 + echo.phase;
        _fieldEchoBody(
          canvas,
          atlas,
          _offset(echo.position),
          phase.floor().isEven ? 4 : 5,
          echo.real,
          heading: echo.heading,
        );
      });
    }
  }
}

void _fieldEventCel(
  Canvas canvas,
  ui.Image atlas,
  Offset at,
  int cel,
  double height,
  Paint pigment,
) {
  const side = 384.0;
  const anchor = 361.0 / side;
  final width = height * _isometricY;
  canvas.drawImageRect(
    atlas,
    Rect.fromLTWH(cel % 3 * side, cel ~/ 3 * side, side, side),
    Rect.fromLTWH(at.dx - width / 2, at.dy - height * anchor, width, height),
    pigment,
  );
}

void _paintWaxPinata(Canvas canvas, ui.Image atlas, LiteFieldEvent event) {
  final at = _offset(event.position);
  final active = event.phase == LiteFieldEventPhase.active;
  final opened = event.phase == LiteFieldEventPhase.won;
  _shadow(canvas, at + const Offset(-.27, 0), .77, .25, alpha: .48);
  final cel = opened
      ? 2
      : event.score >= 4
      ? 1
      : 0;
  _fieldEventCel(canvas, atlas, at, cel, 3.38, _monsterSampler);
  if (!active) return;
  final throb = event.rhythmLit;
  final ink = throb ? const Color(0xfff6ce77) : const Color(0xff694b44);
  _oval(
    canvas,
    at,
    .78,
    .35,
    const Color(0x00000000),
    stroke: ink.withValues(alpha: throb ? .95 : .46),
    strokeWidth: .038,
  );
  final iris = at - const Offset(0, 1.51);
  for (final side in [-1, 1]) {
    final s = side.toDouble();
    _inkSlash(
      canvas,
      iris + Offset(s * .26, .12),
      iris + Offset(s * .54, .24),
      ink,
      throb ? .076 : .037,
    );
  }
}

void _fieldEchoBody(
  Canvas canvas,
  ui.Image atlas,
  Offset at,
  int cel,
  bool real, {
  double? heading,
}) {
  _shadow(canvas, at, .67, .22, alpha: real ? .43 : .23);
  if (real && heading != null) {
    final facing = Offset(math.cos(heading), math.sin(heading) * _isometricY);
    for (var i = 1; i <= 3; i++) {
      final point = at - facing * (i * .32);
      final radius = .079 - i * .013;
      final amber = const Color(0xffecc377).withValues(alpha: .83 / i);
      _poly(canvas, [
        point + Offset(0, -radius),
        point + Offset(radius * 1.8, 0),
        point + Offset(0, radius),
        point + Offset(-radius * 1.8, 0),
      ], amber);
    }
  }
  final tint = real
      ? _monsterSampler
      : (Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = const ColorFilter.mode(
            Color(0xff9f8bb0),
            BlendMode.modulate,
          )
          ..color = const Color(0xbaffffff));
  canvas.save();
  if (heading != null && math.cos(heading) < 0) {
    canvas.translate(at.dx * 2, 0);
    canvas.scale(-1, 1);
  }
  _fieldEventCel(canvas, atlas, at, cel, 2.59, tint);
  canvas.restore();
}
