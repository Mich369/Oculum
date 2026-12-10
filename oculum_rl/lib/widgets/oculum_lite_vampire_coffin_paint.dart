part of 'oculum_lite_arena.dart';

void _paintVampireCoffin(
  Canvas canvas,
  Offset at,
  double time, {
  required bool opened,
  required bool ready,
}) {
  final sealed = !opened;
  const ink = Color(0xff1a111a);
  const oak = Color(0xff573543);
  const iron = Color(0xff634e55);
  const rimLight = Color(0xff9b7a79);
  final copper = sealed ? const Color(0xffbe885d) : const Color(0xff8c6a5a);
  const shell = [
    Offset(-.34, -1.15),
    Offset(.34, -1.15),
    Offset(.66, -.70),
    Offset(.33, .71),
    Offset(-.33, .71),
    Offset(-.66, -.70),
  ];
  const cavity = [
    Offset(-.24, -1.02),
    Offset(.24, -1.02),
    Offset(.50, -.67),
    Offset(.23, .56),
    Offset(-.23, .56),
    Offset(-.50, -.67),
  ];

  _shadow(canvas, at + const Offset(.08, .18), .99, .66, alpha: .68);
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.rotate(-.27);
  _poly(
    canvas,
    [for (final corner in shell) corner + const Offset(.038, .24)],
    const Color(0xff2e202a),
    stroke: ink,
    width: .093,
  );
  _poly(canvas, shell, iron, stroke: ink, width: .092);
  _lines(
    canvas,
    const [
      Offset(-.58, -.72),
      Offset(-.30, -1.10),
      Offset(.30, -1.10),
      Offset(.57, -.72),
    ],
    rimLight,
    .040,
  );
  _poly(canvas, cavity, const Color(0xff261823), stroke: ink, width: .067);
  _poly(canvas, const [
    Offset(-.18, -.82),
    Offset(.26, -.86),
    Offset(.43, -.60),
    Offset(.21, .53),
    Offset(-.21, .53),
    Offset(-.41, -.59),
  ], const Color(0xff552338));
  _poly(canvas, const [
    Offset(-.11, -.85),
    Offset(.22, -.82),
    Offset(.325, -.65),
    Offset(.18, .40),
    Offset(.135, -.19),
    Offset(-.073, -.37),
    Offset(-.20, -.19),
    Offset(-.32, -.53),
  ], const Color(0xff75364c));
  _lines(
    canvas,
    const [Offset(-.39, -.48), Offset(-.24, -.31), Offset(-.235, -.03)],
    const Color(0xff9b5365),
    .031,
  );
  _lines(
    canvas,
    const [
      Offset(.35, -.48),
      Offset(.26, -.30),
      Offset(.22, .10),
      Offset(.16, .37),
    ],
    const Color(0xff3d1a2c),
    .053,
  );

  if (opened) {
    // The hinges remain on the casket. The detached lid rests alongside it.
    for (final anchor in const [Offset(.49, -.48), Offset(.34, .18)]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: anchor, width: .19, height: .095),
          const Radius.circular(.022),
        ),
        Paint()..color = ink,
      );
      canvas.drawCircle(anchor, .027, Paint()..color = copper);
    }
    _shadow(canvas, const Offset(1.28, .34), .72, .46, alpha: .65);
    canvas.translate(1.29, .26);
    canvas.rotate(.16);
    canvas.scale(.93, .91);
  }

  _poly(
    canvas,
    [for (final corner in shell) corner + const Offset(.025, .08)],
    const Color(0xff372431),
    stroke: ink,
    width: .072,
  );
  _poly(canvas, shell, oak, stroke: ink, width: .081);
  _poly(canvas, const [
    Offset(-.31, -1.096),
    Offset(.28, -1.096),
    Offset(.59, -.69),
    Offset(.37, -.75),
    Offset(.13, -.985),
    Offset(-.30, -.977),
    Offset(-.50, -.67),
  ], const Color(0xff8a5960));
  _lines(
    canvas,
    const [Offset(.60, -.62), Offset(.29, .64), Offset(-.28, .64)],
    const Color(0xff34232f),
    .062,
  );
  _lines(
    canvas,
    const [Offset(-.38, -.91), Offset(-.53, -.68), Offset(-.29, .54)],
    rimLight,
    .037,
  );
  _lines(
    canvas,
    const [
      Offset(-.26, -.92),
      Offset(-.32, -.63),
      Offset(-.20, -.43),
      Offset(-.19, -.13),
      Offset(-.13, .34),
    ],
    const Color(0xff432837),
    .033,
  );
  _lines(
    canvas,
    const [
      Offset(.23, -.91),
      Offset(.27, -.74),
      Offset(.34, -.60),
      Offset(.24, -.24),
      Offset(.17, .08),
      Offset(.12, .46),
    ],
    const Color(0xff754b55),
    .039,
  );

  for (final (y, span) in [(-.60, .51), (.36, .35)]) {
    final anchors = [Offset(-span, y + .02), Offset(span, y)];
    _lines(canvas, anchors, ink, .14);
    _lines(canvas, anchors, iron, .086);
    for (final anchor in anchors) {
      canvas.drawCircle(anchor, .051, Paint()..color = ink);
      canvas.drawCircle(
        anchor + const Offset(-.009, -.012),
        .028,
        Paint()..color = copper,
      );
    }
  }

  const badge = [
    Offset(0, -.50),
    Offset(.20, -.25),
    Offset(.12, -.11),
    Offset(0, .12),
    Offset(-.12, -.11),
    Offset(-.20, -.25),
  ];
  _poly(canvas, badge, copper, stroke: ink, width: .057);
  final glint = sealed && ready ? .72 + .24 * math.sin(time * 4.2) : .0;
  _poly(canvas, const [
    Offset(0, -.403),
    Offset(.109, -.24),
    Offset(0, -.045),
    Offset(-.109, -.24),
  ], Color.lerp(const Color(0xff662c43), const Color(0xffef9c87), glint)!);
  _lines(
    canvas,
    const [Offset(-.06, -.22), Offset(0, -.34), Offset(.045, -.25)],
    sealed ? const Color(0xffaf6a63) : const Color(0xff71505b),
    .024,
  );

  canvas.restore();
}
