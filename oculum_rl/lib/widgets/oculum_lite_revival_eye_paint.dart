part of 'oculum_lite_arena.dart';

void _paintRevivalEye(
  Canvas canvas,
  Offset at,
  double time, {
  required bool spent,
  required bool ready,
}) {
  _shadow(canvas, at + const Offset(.10, .12), 1.24, .62, alpha: .55);
  canvas.save();
  canvas.translate(at.dx, at.dy);
  const ink = Color(0xff1a1318);
  final metal = spent ? const Color(0xff655651) : const Color(0xff99754b);
  final light = spent
      ? const Color(0xff9b8272)
      : ready
      ? const Color(0xffffd896)
      : const Color(0xffc69a60);
  final pulse = ready ? (.74 + .26 * math.sin(time * 4.5)) : 0.0;
  const base = [
    Offset(-1.20, -.09),
    Offset(-.78, -.49),
    Offset(-.25, -.57),
    Offset(.67, -.51),
    Offset(1.15, -.21),
    Offset(1.16, .19),
    Offset(.70, .52),
    Offset(.09, .56),
    Offset(-.75, .47),
  ];
  _poly(
    canvas,
    [for (final stone in base) stone + const Offset(.045, .16)],
    const Color(0xff302427),
    stroke: ink,
    width: .065,
  );
  _poly(canvas, base, const Color(0xff554248), stroke: ink, width: .078);
  _poly(canvas, const [
    Offset(-1.14, -.09),
    Offset(-.73, -.44),
    Offset(-.25, -.52),
    Offset(.64, -.47),
    Offset(.96, -.26),
    Offset(.50, -.33),
    Offset(-.18, -.36),
    Offset(-.71, -.30),
  ], const Color(0xff74605b));
  _poly(canvas, const [
    Offset(-1.10, -.07),
    Offset(-.71, .38),
    Offset(.09, .49),
    Offset(.70, .44),
    Offset(1.11, .17),
    Offset(.68, .30),
    Offset(.10, .33),
    Offset(-.62, .27),
  ], const Color(0xff3a2e36));
  _lines(
    canvas,
    const [
      Offset(-.77, -.43),
      Offset(-.25, -.52),
      Offset(.66, -.47),
      Offset(1.08, -.23),
    ],
    const Color(0xffa18b76),
    .035,
  );
  _dryBrush(
    canvas,
    const Offset(-.88, .27),
    const Offset(.08, .029),
    const Offset(.18, -.07),
    const Color(0x668e7973),
    5,
    width: .025,
  );

  final eye = Path()
    ..moveTo(-.87, -.027)
    ..cubicTo(-.43, -.37, .48, -.37, .88, -.027)
    ..cubicTo(.43, .28, -.44, .32, -.87, -.027)
    ..close();
  if (!spent && ready) {
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, -.02), width: 1.98, height: .83),
      Paint()
        ..color = light.withValues(alpha: .48 * pulse)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, .22),
    );
  }
  canvas.drawPath(
    eye.shift(const Offset(0, .060)),
    Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = .14,
  );
  canvas.drawPath(
    eye,
    Paint()..color = ready ? const Color(0xff734a31) : const Color(0xff372a32),
  );
  canvas.drawPath(
    eye,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .066
      ..color = metal,
  );
  final upperLid = Path()
    ..moveTo(-.83, -.054)
    ..cubicTo(-.43, -.33, .46, -.33, .84, -.054);
  canvas.drawPath(
    upperLid,
    Paint()
      ..color = light
      ..style = PaintingStyle.stroke
      ..strokeWidth = ready ? .071 : .035
      ..strokeCap = StrokeCap.round,
  );
  if (spent) {
    _lines(
      canvas,
      const [
        Offset(-.81, -.02),
        Offset(-.43, .055),
        Offset(.06, .083),
        Offset(.41, .035),
        Offset(.81, -.027),
      ],
      metal,
      .064,
    );
    _lines(
      canvas,
      const [
        Offset(-.12, -.47),
        Offset(-.16, -.23),
        Offset(.025, -.08),
        Offset(-.04, .18),
        Offset(.09, .43),
      ],
      ink,
      .045,
    );
  } else {
    final iris = Rect.fromCenter(
      center: const Offset(0, -.036),
      width: .48,
      height: .34,
    );
    canvas.drawOval(iris, Paint()..color = metal);
    canvas.drawOval(
      iris.deflate(.038),
      Paint()..color = Color.lerp(metal, light, ready ? pulse : .25)!,
    );
    canvas.drawOval(
      Rect.fromCenter(center: iris.center, width: .133, height: .248),
      Paint()..color = ink,
    );
    canvas.drawCircle(const Offset(-.066, -.105), .025, Paint()..color = light);
  }
  if (ready) {
    for (final side in const [-1.0, 1.0]) {
      canvas.drawLine(
        Offset(side * .23, -.40),
        Offset(side * .34, -.54 - .05 * pulse),
        Paint()
          ..color = light.withValues(alpha: .4 + pulse * .4)
          ..strokeWidth = .040
          ..strokeCap = StrokeCap.round,
      );
      _poly(canvas, [
        Offset(side * 1.04, -.064),
        Offset(side * 1.10, -.18),
        Offset(side * 1.16, -.061),
        Offset(side * 1.10, .03),
      ], light.withValues(alpha: .45 + pulse * .50));
    }
  }
  canvas.restore();
}
