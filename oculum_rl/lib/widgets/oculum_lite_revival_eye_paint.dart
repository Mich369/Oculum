part of 'oculum_lite_arena.dart';

void _paintRevivalEye(
  Canvas canvas,
  Offset at,
  double time, {
  required bool spent,
  required bool ready,
}) {
  final active = ready && !spent;
  final pulse = active ? .72 + .28 * math.sin(time * 4.5) : 0.0;
  const ink = Color(0xff171319);
  const slate = Color(0xff514655);
  const edgeLight = Color(0xff86737d);
  final copper = spent ? const Color(0xff725e5a) : const Color(0xffae8051);
  final gold = active ? const Color(0xffffd6a0) : const Color(0xffd5a56c);
  const outline = [
    Offset(-1.19, -.10),
    Offset(-.77, -.47),
    Offset(-.25, -.59),
    Offset(.68, -.52),
    Offset(1.15, -.23),
    Offset(1.14, .22),
    Offset(.66, .52),
    Offset(-.64, .50),
    Offset(-1.12, .23),
  ];
  const bezel = [
    Offset(-1.01, -.09),
    Offset(-.64, -.35),
    Offset(-.20, -.46),
    Offset(.59, -.41),
    Offset(.98, -.17),
    Offset(.97, .15),
    Offset(.59, .38),
    Offset(-.59, .38),
    Offset(-.95, .15),
  ];

  _shadow(canvas, at + const Offset(.07, .23), 1.28, .53, alpha: .68);
  canvas.save();
  canvas.translate(at.dx, at.dy);
  _poly(
    canvas,
    [for (final corner in outline) corner + const Offset(.045, .15)],
    const Color(0xff251d26),
    stroke: ink,
    width: .094,
  );
  _poly(canvas, outline, slate, stroke: ink, width: .077);
  _poly(canvas, const [
    Offset(-1.13, -.09),
    Offset(-.75, -.44),
    Offset(-.24, -.55),
    Offset(.68, -.48),
    Offset(1.08, -.22),
    Offset(.59, -.42),
    Offset(-.20, -.45),
    Offset(-.63, -.32),
  ], const Color(0xff736473));
  _poly(canvas, const [
    Offset(-1.08, .20),
    Offset(-.62, .46),
    Offset(.64, .48),
    Offset(1.10, .20),
    Offset(.60, .33),
    Offset(-.58, .34),
  ], const Color(0xff362937));
  _lines(
    canvas,
    const [Offset(-.69, -.444), Offset(-.24, -.552), Offset(.32, -.51)],
    edgeLight,
    .038,
  );
  _poly(canvas, bezel, const Color(0xff302732), stroke: ink, width: .075);
  _lines(
    canvas,
    const [
      Offset(-.97, -.11),
      Offset(-.62, -.343),
      Offset(-.20, -.438),
      Offset(.56, -.391),
      Offset(.90, -.202),
    ],
    copper,
    .037,
  );

  for (final (x, y, angle) in [
    (-.79, .19, -.32),
    (.78, .18, .32),
    (-.54, -.40, -.18),
    (.56, -.42, .16),
  ]) {
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(angle);
    const stamp = [Offset(-.12, .02), Offset(0, -.048), Offset(.11, .018)];
    _lines(canvas, stamp, ink, .065);
    _lines(
      canvas,
      [for (final point in stamp) point + const Offset(0, -.014)],
      edgeLight,
      .025,
    );
    canvas.restore();
  }

  final socket = Path()
    ..moveTo(-.78, -.009)
    ..cubicTo(-.42, -.35, .39, -.36, .80, -.02)
    ..cubicTo(.43, .29, -.39, .29, -.78, -.009)
    ..close();
  canvas.drawPath(
    socket.shift(const Offset(.015, .048)),
    Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = .12,
  );
  canvas.drawPath(socket, Paint()..color = const Color(0xff1e1724));
  canvas.drawPath(
    socket,
    Paint()
      ..color = copper
      ..style = PaintingStyle.stroke
      ..strokeWidth = .064,
  );

  if (spent) {
    final shutLid = Path()
      ..moveTo(-.75, -.002)
      ..quadraticBezierTo(0, .145, .77, -.012);
    canvas.drawPath(
      shutLid,
      Paint()
        ..color = copper
        ..style = PaintingStyle.stroke
        ..strokeWidth = .060,
    );
    const fissure = [
      Offset(.16, -.56),
      Offset(.08, -.28),
      Offset(.19, -.09),
      Offset(-.035, .12),
      Offset(.018, .34),
      Offset(-.12, .50),
    ];
    _lines(canvas, fissure, ink, .082);
    _lines(
      canvas,
      [for (final point in fissure) point + const Offset(.042, -.006)],
      const Color(0xff725d67),
      .026,
    );
  } else {
    const center = Offset(0, -.027);
    if (active) {
      canvas.save();
      canvas.clipPath(socket);
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 1.17, height: .46),
        Paint()
          ..color = gold.withValues(alpha: .39 * pulse)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, .12),
      );
      canvas.restore();
    }
    final iris = Rect.fromCenter(center: center, width: .47, height: .35);
    canvas.drawOval(iris, Paint()..color = copper);
    canvas.drawOval(
      iris.deflate(.037),
      Paint()..color = Color.lerp(copper, gold, active ? pulse : .49)!,
    );
    canvas.drawOval(
      Rect.fromCenter(center: center, width: .102, height: .25),
      Paint()..color = ink,
    );
    _lines(
      canvas,
      const [Offset(-.11, -.129), Offset(-.16, -.096), Offset(-.164, -.044)],
      gold,
      .031,
    );
  }
  canvas.restore();
}
