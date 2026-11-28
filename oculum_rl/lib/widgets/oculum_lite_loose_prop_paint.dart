part of 'oculum_lite_arena.dart';

void _paintLooseProp(
  Canvas canvas,
  Offset at,
  LiteLoosePropKind kind, {
  double? flight,
}) {
  const ink = Color(0xff211720);
  final lifted = flight != null;
  if (!lifted) {
    _oval(
      canvas,
      at + const Offset(.035, .09),
      .63,
      .24,
      const Color(0x75150d14),
    );
  }
  canvas.save();
  canvas.translate(at.dx, at.dy - (lifted ? 0 : .12));
  if (flight != null) canvas.rotate(flight);
  if (kind == LiteLoosePropKind.candy) {
    _paintLooseCandy(canvas, ink, lifted);
  } else {
    final (middle, highlight, dark, outline) = switch (kind) {
      LiteLoosePropKind.desertShard => (
        const Color(0xff74afc4),
        const Color(0xffbbf0e9),
        const Color(0xff2f536e),
        const [
          Offset(-.28, .09),
          Offset(.17, -.29),
          Offset(.28, -.03),
          Offset(.09, .15),
        ],
      ),
      LiteLoosePropKind.forestThorn => (
        const Color(0xff8c783b),
        const Color(0xffc8aa6d),
        const Color(0xff454831),
        const [
          Offset(-.32, .16),
          Offset(.24, -.32),
          Offset(.30, -.20),
          Offset(.21, .04),
          Offset(-.12, .21),
        ],
      ),
      LiteLoosePropKind.runeInsulator => (
        const Color(0xff5e787d),
        const Color(0xffd3c18d),
        const Color(0xff3c404e),
        const [
          Offset(-.34, .05),
          Offset(-.16, -.20),
          Offset(.27, -.15),
          Offset(.32, .09),
          Offset(.12, .18),
          Offset(-.26, .16),
        ],
      ),
      LiteLoosePropKind.oreaStem => (
        const Color(0xff9f608f),
        const Color(0xffedac6e),
        const Color(0xff51416c),
        const [
          Offset(-.34, .12),
          Offset(.03, -.12),
          Offset(.13, -.28),
          Offset(.36, -.24),
          Offset(.27, -.01),
          Offset(-.24, .19),
        ],
      ),
      _ => (
        const Color(0xff7b6b69),
        const Color(0xffb09a83),
        const Color(0xff4f4149),
        const [
          Offset(-.30, .06),
          Offset(-.19, -.13),
          Offset(.08, -.19),
          Offset(.29, -.064),
          Offset(.23, .12),
          Offset(-.10, .16),
        ],
      ),
    };
    _poly(canvas, outline, middle, stroke: ink, width: .064);
    final ridge = kind == LiteLoosePropKind.desertShard
        ? const Offset(.13, -.065)
        : const Offset(.014, .023);
    _poly(canvas, [outline[0], outline[1], outline[2], ridge], highlight);
    _poly(canvas, [outline.last, ridge, outline[outline.length - 2]], dark);
    _paintLoosePropGrain(canvas, kind, middle, highlight, dark);
  }
  canvas.restore();
}

void _paintLooseCandy(Canvas canvas, Color ink, bool lifted) {
  final cane = Path()
    ..moveTo(-.37, .14)
    ..lineTo(lifted ? .33 : .24, lifted ? -.08 : -.25);
  if (!lifted) {
    cane
      ..cubicTo(.39, -.34, .54, -.31, .56, -.18)
      ..quadraticBezierTo(.59, -.07, .43, -.014);
  }
  final pencil = Paint()
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke
    ..strokeWidth = .265
    ..color = ink;
  canvas.drawPath(cane, pencil);
  pencil
    ..strokeWidth = .198
    ..color = const Color(0xfff4e5cc);
  canvas.drawPath(cane, pencil);
  final curve = cane.computeMetrics().first;
  pencil.color = const Color(0xffb92f43);
  for (var distance = .080; distance < curve.length; distance += .246) {
    canvas.drawPath(
      curve.extractPath(distance, math.min(curve.length, distance + .069)),
      pencil,
    );
  }
  canvas.drawPath(
    cane.shift(const Offset(-.014, -.050)),
    pencil
      ..strokeWidth = .033
      ..color = const Color(0xbbffeed3),
  );
  _lines(
    canvas,
    const [Offset(-.40, .158), Offset(-.35, .113), Offset(-.30, .153)],
    const Color(0xffa96462),
    .024,
  );
}

void _paintLoosePropGrain(
  Canvas canvas,
  LiteLoosePropKind kind,
  Color middle,
  Color light,
  Color dark,
) {
  switch (kind) {
    case LiteLoosePropKind.rock:
      _lines(
        canvas,
        const [
          Offset(-.22, .002),
          Offset(-.082, -.058),
          Offset(-.019, -.016),
          Offset(.12, -.082),
        ],
        dark,
        .027,
      );
      _lines(
        canvas,
        const [Offset(.04, .100), Offset(.16, .065)],
        middle,
        .029,
      );
    case LiteLoosePropKind.desertShard:
      _lines(
        canvas,
        const [Offset(-.16, .048), Offset(.13, -.065), Offset(.173, -.244)],
        const Color(0xffdef5eb),
        .030,
      );
      _lines(canvas, const [Offset(.11, .10), Offset(.21, -.045)], dark, .035);
    case LiteLoosePropKind.forestThorn:
      _poly(canvas, const [
        Offset(-.118, .046),
        Offset(-.12, -.20),
        Offset(.056, -.042),
        Offset(-.039, .037),
      ], dark);
      _lines(
        canvas,
        const [Offset(-.205, .105), Offset(.17, -.184)],
        dark,
        .033,
      );
      _lines(
        canvas,
        const [Offset(.00, .02), Offset(.21, -.109)],
        middle,
        .021,
      );
    case LiteLoosePropKind.runeInsulator:
      _lines(
        canvas,
        const [Offset(-.25, .038), Offset(-.13, -.093), Offset(.20, -.065)],
        dark,
        .044,
      );
      _lines(
        canvas,
        const [Offset(-.12, -.064), Offset(.037, .051), Offset(.162, -.083)],
        const Color(0xffb5f3de),
        .042,
      );
      _lines(
        canvas,
        const [Offset(.21, .066), Offset(.262, .012)],
        middle,
        .030,
      );
    case LiteLoosePropKind.oreaStem:
      _poly(canvas, const [
        Offset(-.035, .067),
        Offset(-.12, -.051),
        Offset(-.22, -.059),
        Offset(-.19, .058),
      ], dark);
      _poly(canvas, const [
        Offset(.106, -.094),
        Offset(.16, -.238),
        Offset(.317, -.201),
        Offset(.25, -.103),
      ], light);
      _lines(canvas, const [Offset(-.22, .11), Offset(.15, -.101)], dark, .032);
    case LiteLoosePropKind.candy:
      return;
  }
}
