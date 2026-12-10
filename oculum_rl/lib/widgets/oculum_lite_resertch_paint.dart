part of 'oculum_lite_arena.dart';

void _paintResertchWorkshop(Canvas canvas, Offset at, double time) {
  const brass = Color(0xff99735d);
  const brassLight = Color(0xffd0a589);
  const enamel = Color(0xff494953);
  const circuit = Color(0xff6ab5ba);
  const insulator = Color(0xff242832);

  _shadow(canvas, at + const Offset(.12, .13), 1.21, .37, alpha: .68);
  canvas.save();
  canvas.translate(at.dx, at.dy);

  // The foot, the side panel, and the face share the arena's three-quarter view.
  _poly(
    canvas,
    const [
      Offset(-1.06, -.15),
      Offset(-.80, -.36),
      Offset(.68, -.31),
      Offset(1.09, -.12),
      Offset(.82, .17),
      Offset(-.78, .17),
    ],
    _posteaIronShade,
    stroke: _ink,
    width: .075,
  );
  _poly(canvas, const [
    Offset(-1.06, -.15),
    Offset(-.76, -.04),
    Offset(.84, -.04),
    Offset(1.09, -.12),
    Offset(.82, .05),
    Offset(-.78, .05),
  ], enamel);
  _poly(
    canvas,
    const [
      Offset(.75, -1.40),
      Offset(1.02, -1.15),
      Offset(1.02, -.35),
      Offset(.81, -.12),
      Offset(.63, -.25),
      Offset(.65, -1.23),
    ],
    _posteaIronShade,
    stroke: _ink,
    width: .073,
  );
  _poly(
    canvas,
    const [
      Offset(-.95, -.25),
      Offset(-.91, -1.16),
      Offset(-.56, -1.52),
      Offset(-.37, -1.55),
      Offset(-.08, -1.80),
      Offset(.27, -1.55),
      Offset(.75, -1.40),
      Offset(.82, -.24),
      Offset(.54, -.13),
      Offset(-.61, -.13),
    ],
    enamel,
    stroke: _ink,
    width: .079,
  );
  _lines(
    canvas,
    const [
      Offset(-.89, -.84),
      Offset(-.86, -1.13),
      Offset(-.53, -1.46),
      Offset(-.36, -1.48),
      Offset(-.08, -1.71),
      Offset(.25, -1.47),
      Offset(.69, -1.35),
    ],
    brass,
    .047,
  );
  _inkSlash(
    canvas,
    const Offset(.81, -1.37),
    const Offset(.97, -1.16),
    brass,
    .035,
  );
  _inkSlash(
    canvas,
    const Offset(-.72, -.20),
    const Offset(.58, -.20),
    brass,
    .042,
  );

  // Recessed plate, etched copper routes, and ceramic sockets.
  _poly(
    canvas,
    const [
      Offset(-.63, -.39),
      Offset(-.62, -1.08),
      Offset(-.39, -1.27),
      Offset(.41, -1.27),
      Offset(.62, -1.08),
      Offset(.62, -.39),
      Offset(.47, -.27),
      Offset(-.49, -.27),
    ],
    insulator,
    stroke: _ink,
    width: .052,
  );
  for (final trace in const [
    [
      Offset(-.54, -.97),
      Offset(-.44, -.97),
      Offset(-.32, -.84),
      Offset(-.30, -.66),
    ],
    [
      Offset(-.53, -.53),
      Offset(-.40, -.53),
      Offset(-.28, -.41),
      Offset(-.11, -.41),
    ],
    [
      Offset(.34, -.66),
      Offset(.37, -.85),
      Offset(.48, -.97),
      Offset(.57, -.97),
    ],
    [
      Offset(.14, -.41),
      Offset(.30, -.41),
      Offset(.44, -.54),
      Offset(.56, -.54),
    ],
  ]) {
    _lines(canvas, trace, brass, .055);
    _lines(canvas, trace, circuit, .018);
    _oval(canvas, trace.first, .045, .032, brassLight);
    _oval(canvas, trace.last, .045, .032, circuit);
  }
  _dryBrush(
    canvas,
    const Offset(-.75, -.42),
    const Offset(0, -.09),
    const Offset(.10, -.10),
    const Color(0xff74666a),
    5,
    width: .018,
  );
  _dryBrush(
    canvas,
    const Offset(.84, -.44),
    const Offset(0, -.10),
    const Offset(.09, -.08),
    const Color(0xff5d555a),
    5,
    width: .014,
  );

  _paintResertchCoil(canvas, const Offset(-.72, -1.03), brass, brassLight);
  _paintResertchCoil(canvas, const Offset(.73, -1.02), brass, brassLight);

  final frame = Path()
    ..addPolygon(const [
      Offset(-.31, -.72),
      Offset(-.30, -1.16),
      Offset(-.08, -1.40),
      Offset(.20, -1.24),
      Offset(.32, -1.04),
      Offset(.30, -.72),
      Offset(.17, -.61),
      Offset(-.19, -.61),
    ], true);
  canvas.drawPath(frame, Paint()..color = _ink);
  final glass = Path()
    ..addPolygon(const [
      Offset(-.23, -.76),
      Offset(-.22, -1.13),
      Offset(-.08, -1.30),
      Offset(.12, -1.19),
      Offset(.23, -1.01),
      Offset(.22, -.76),
      Offset(.13, -.69),
      Offset(-.15, -.69),
    ], true);
  const glassBounds = Rect.fromLTRB(-.24, -1.30, .24, -.69);
  canvas.drawPath(
    glass,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff599195), Color(0xff31535e), Color(0xff172c38)],
      ).createShader(glassBounds),
  );
  _lines(
    canvas,
    const [Offset(-.20, -.98), Offset(-.18, -1.13), Offset(-.08, -1.25)],
    const Color(0xff9dd5c4),
    .032,
  );
  final signal = .83 + .13 * math.sin(time * 3);
  _lines(
    canvas,
    const [
      Offset(-.14, -.92),
      Offset(-.068, -.92),
      Offset(-.02, -1.04),
      Offset(.052, -.86),
      Offset(.10, -.95),
      Offset(.17, -.95),
    ],
    const Color(0xffb7ead3).withValues(alpha: signal),
    .034,
  );
  for (final x in const [-.70, .69]) {
    _oval(canvas, Offset(x, -.29), .049, .037, brassLight);
  }
  canvas.restore();
}

void _paintResertchCoil(Canvas canvas, Offset at, Color brass, Color light) {
  _lines(
    canvas,
    [at + const Offset(0, -.37), at + const Offset(0, .22)],
    _ink,
    .20,
  );
  _oval(canvas, at + const Offset(0, .20), .14, .061, _posteaIronShade);
  _oval(canvas, at + const Offset(0, -.34), .13, .057, _posteaIronShade);
  for (var turn = 0; turn < 4; turn++) {
    final contact = at + Offset(0, -.24 + .105 * turn);
    _oval(canvas, contact, .108, .033, brass);
    _inkSlash(
      canvas,
      contact - const Offset(.078, .013),
      contact + const Offset(.026, -.018),
      light,
      .023,
    );
  }
  _oval(canvas, at + const Offset(0, -.37), .055, .043, light);
}
