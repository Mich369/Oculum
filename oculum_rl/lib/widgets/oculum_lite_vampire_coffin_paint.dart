part of 'oculum_lite_arena.dart';

void _paintVampireCoffin(
  Canvas canvas,
  Offset at,
  double time, {
  required bool opened,
  required bool ready,
}) {
  const ink = Color(0xff1b111a);
  const iron = Color(0xff624649);
  const gilt = Color(0xffc28958);
  const outline = [
    Offset(-.40, -1.07),
    Offset(.40, -1.07),
    Offset(.68, -.72),
    Offset(.32, .61),
    Offset(-.32, .61),
    Offset(-.68, -.72),
  ];
  _shadow(canvas, at + const Offset(.14, .12), .95, .61, alpha: .64);
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.rotate(-.27);
  if (ready) {
    final glow = .23 + .08 * math.sin(time * 4.2);
    canvas.drawOval(
      const Rect.fromLTWH(-.86, -.88, 1.72, 1.71),
      Paint()
        ..color = const Color(0xffd46259).withValues(alpha: glow)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, .19),
    );
  }

  for (final layer in const [Offset(0, .21), Offset(0, .10)]) {
    _poly(
      canvas,
      [for (final vertex in outline) vertex + layer],
      const Color(0xff392531),
      stroke: ink,
      width: .081,
    );
  }
  _poly(canvas, outline, iron, stroke: ink, width: .078);
  canvas.save();
  canvas.scale(.81, .88);
  _poly(canvas, outline, const Color(0xff261827), stroke: ink, width: .058);
  _poly(canvas, const [
    Offset(-.51, -.65),
    Offset(-.30, -.94),
    Offset(.31, -.94),
    Offset(.51, -.66),
    Offset(.26, .43),
    Offset(-.23, .43),
  ], const Color(0xff552438));
  _poly(canvas, const [
    Offset(-.25, -.85),
    Offset(.36, -.72),
    Offset(.18, .35),
    Offset(.08, -.25),
    Offset(-.18, -.61),
  ], const Color(0xff763648));
  canvas.restore();

  // Lift the lid sideways after the release so the empty lining stays visible.
  canvas.save();
  if (opened) {
    canvas.translate(1.03, .15);
    canvas.rotate(.20);
  }
  canvas.scale(.95, .96);
  _poly(canvas, outline, const Color(0xff53303c), stroke: ink, width: .092);
  _poly(canvas, const [
    Offset(-.40, -1.00),
    Offset(.35, -1.00),
    Offset(.52, -.77),
    Offset(-.10, -.80),
    Offset(-.47, -.59),
    Offset(-.56, -.70),
  ], const Color(0xff855058));
  _lines(
    canvas,
    const [
      Offset(.36, -.97),
      Offset(.58, -.70),
      Offset(.29, .54),
      Offset(-.29, .54),
    ],
    const Color(0xff2c1b2a),
    .075,
  );
  _dryBrush(
    canvas,
    const Offset(-.28, -.94),
    const Offset(.10, .018),
    const Offset(.13, .27),
    const Color(0x888a6260),
    5,
    width: .033,
  );
  _lines(
    canvas,
    const [
      Offset(-.49, -.56),
      Offset(-.37, -.60),
      Offset(.29, -.58),
      Offset(.46, -.53),
    ],
    ink,
    .145,
  );
  _lines(
    canvas,
    const [
      Offset(-.49, -.56),
      Offset(-.37, -.60),
      Offset(.29, -.58),
      Offset(.46, -.53),
    ],
    iron,
    .091,
  );
  _lines(
    canvas,
    const [Offset(-.30, .31), Offset(-.07, .28), Offset(.29, .31)],
    iron,
    .085,
  );
  _poly(
    canvas,
    const [
      Offset(0, -.49),
      Offset(.23, -.24),
      Offset(0, .10),
      Offset(-.23, -.24),
    ],
    opened ? iron : gilt,
    stroke: ink,
    width: .055,
  );
  _poly(canvas, const [
    Offset(0, -.40),
    Offset(.13, -.23),
    Offset(0, -.04),
    Offset(-.13, -.23),
  ], ready ? const Color(0xffffa488) : const Color(0xff7e3248));
  canvas.restore();
  canvas.restore();
}
