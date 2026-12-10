part of 'oculum_lite_arena.dart';

const _posteaIron = Color(0xff35343e);
const _posteaIronShade = Color(0xff191a24);
const _posteaRivet = Color(0xffa7856d);

void _paintPosteaHatch(Canvas canvas, Offset at) {
  _shadow(canvas, at, .76, .22);
  canvas.save();
  canvas.translate(at.dx, at.dy);
  const rim = [
    Offset(-.66, -.04),
    Offset(-.64, -1.10),
    Offset(-.47, -1.45),
    Offset(0, -1.74),
    Offset(.47, -1.45),
    Offset(.64, -1.10),
    Offset(.66, -.04),
  ];
  _poly(canvas, rim, _posteaIron);
  _lines(canvas, [...rim, rim.first], _ink, .085);
  const recess = [
    Offset(-.48, -.12),
    Offset(-.48, -1.08),
    Offset(-.34, -1.32),
    Offset(0, -1.52),
    Offset(.34, -1.32),
    Offset(.48, -1.08),
    Offset(.48, -.12),
  ];
  _poly(canvas, recess, _posteaIronShade);
  _lines(canvas, recess.take(5).toList(), _posteaRivet, .045);
  for (var i = 0; i < 8; i++) {
    final y = -.23 - i * .12;
    _inkSlash(
      canvas,
      Offset(-.43, y),
      Offset(-.18 + (i % 3) * .041, y - .15),
      const Color(0xff5e5056),
      .023,
    );
  }
  for (final x in [-.55, .55]) {
    for (final y in [-.22, -.68, -1.08]) {
      _oval(canvas, Offset(x, y), .041, .033, _posteaRivet);
    }
  }
  const sigil = Color(0xffae769e);
  _lines(
    canvas,
    const [
      Offset(-.12, -.81),
      Offset(0, -.99),
      Offset(.12, -.81),
      Offset(0, -.63),
      Offset(-.12, -.81),
    ],
    sigil,
    .035,
  );
  _inkSlash(
    canvas,
    const Offset(-.65, -.06),
    const Offset(.66, -.06),
    _posteaRivet,
    .043,
  );
  canvas.restore();
}

void _paintPosteaConsole(Canvas canvas, Offset at, LitePosteaTerminal console) {
  _shadow(canvas, at, .59, .20);
  canvas.save();
  canvas.translate(at.dx, at.dy);
  const plates = [
    Offset(-.42, -.06),
    Offset(-.29, -.34),
    Offset(-.34, -.83),
    Offset(-.16, -1.01),
    Offset(.26, -.97),
    Offset(.39, -.74),
    Offset(.31, -.33),
    Offset(.42, -.06),
  ];
  _poly(canvas, plates, _posteaIron);
  _lines(canvas, [...plates, plates.first], _ink, .069);
  _poly(canvas, const [
    Offset(-.25, -.38),
    Offset(.26, -.37),
    Offset(.17, -.10),
    Offset(-.16, -.12),
  ], _posteaIronShade);
  for (var i = 0; i < 5; i++) {
    final x = -.18 + .078 * i;
    _inkSlash(
      canvas,
      Offset(x, -.18),
      Offset(x + .045, -.31),
      _posteaRivet,
      .021,
    );
  }
  const panel = [
    Offset(-.26, -.79),
    Offset(-.12, -.92),
    Offset(.21, -.89),
    Offset(.29, -.73),
    Offset(.20, -.57),
    Offset(-.21, -.58),
  ];
  _poly(canvas, panel, _posteaIronShade);
  _lines(canvas, [...panel, panel.first], _posteaRivet, .030);
  final glow = console.active
      ? const Color(0xff83cbb5)
      : console.guarded
      ? const Color(0xffcb7b83)
      : const Color(0xffbe91b7);
  // State is readable by shape as well as colour.
  final glyph = console.active
      ? const [Offset(-.12, -.73), Offset(-.02, -.81), Offset(.14, -.66)]
      : console.guarded
      ? const [
          Offset(-.10, -.68),
          Offset(.12, -.68),
          Offset(.12, -.80),
          Offset(-.10, -.80),
          Offset(-.10, -.68),
        ]
      : const [
          Offset(-.12, -.74),
          Offset(.01, -.85),
          Offset(.14, -.74),
          Offset(.01, -.64),
          Offset(-.12, -.74),
        ];
  _lines(canvas, glyph, glow, .043);
  for (final x in [-.27, .26]) {
    _oval(canvas, Offset(x, -.48), .035, .029, _posteaRivet);
  }
  canvas.restore();
}
