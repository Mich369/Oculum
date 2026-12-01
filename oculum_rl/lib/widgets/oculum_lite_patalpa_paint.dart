part of 'oculum_lite_arena.dart';

void _patalpaFigure(Canvas canvas, double step, double shovelTilt) {
  const skin = Color(0xffa45d49);
  const light = Color(0xffce8d68);
  const leaf = Color(0xff8f9c61);
  const wood = Color(0xff775138);
  const metal = Color(0xffa2a3a0);

  for (final side in [-1, 1]) {
    final at = Offset(side * .22, -.15 + side * step);
    _lines(canvas, [at - const Offset(0, .35), at], _ink, .20);
    _oval(canvas, at, .30, .17, skin, stroke: _ink, strokeWidth: .035);
    _lines(
      canvas,
      [at + const Offset(.045, .023), at + const Offset(.15, .043)],
      _sand,
      .031,
    );
  }
  _oval(
    canvas,
    const Offset(-.10, -.79),
    1.04,
    1.17,
    skin,
    stroke: _ink,
    strokeWidth: .055,
  );
  _dryBrush(
    canvas,
    const Offset(-.35, -1.02),
    const Offset(.072, .046),
    const Offset(.071, -.047),
    light,
    5,
    width: .025,
  );
  _poly(
    canvas,
    const [
      Offset(.01, -1.30),
      Offset(.33, -1.33),
      Offset(.64, -1.05),
      Offset(.39, -.86),
      Offset(.18, -.95),
    ],
    light,
    stroke: _ink,
    width: .043,
  );
  _oval(canvas, const Offset(.57, -1.04), .19, .13, _ink);
  _oval(canvas, const Offset(.29, -1.14), .070, .075, _ink);
  _lines(
    canvas,
    const [Offset(-.13, -1.30), Offset(-.17, -1.49), Offset(-.30, -1.59)],
    leaf,
    .050,
  );
  _poly(
    canvas,
    const [
      Offset(-.19, -1.51),
      Offset(-.15, -1.67),
      Offset(.05, -1.61),
      Offset(-.09, -1.50),
    ],
    leaf,
    stroke: _ink,
    width: .026,
  );

  canvas.save();
  canvas.translate(.30, -.71);
  canvas.rotate(shovelTilt);
  _lines(canvas, const [Offset(-.28, .22), Offset(.52, -.29)], _ink, .107);
  _lines(canvas, const [Offset(-.26, .21), Offset(.52, -.29)], wood, .053);
  _poly(
    canvas,
    const [
      Offset(.41, -.27),
      Offset(.51, -.51),
      Offset(.73, -.43),
      Offset(.76, -.29),
      Offset(.54, -.17),
    ],
    metal,
    stroke: _ink,
    width: .045,
  );
  _oval(canvas, Offset.zero, .23, .17, skin, stroke: _ink, strokeWidth: .040);
  canvas.restore();
}

const _patalpaAtlasArt = AssetImage('assets/oculum/lite/patalpa-12-pose.png');

void _paintPatalpaAtlas(
  Canvas canvas,
  ui.Image atlas,
  LiteEnemy enemy,
  double lead,
) {
  final frame = switch (enemy.patalpaPose) {
    LitePatalpaPose.scava => 8,
    LitePatalpaPose.emerge => 9,
    LitePatalpaPose.pasto => enemy.patalpaMealRemaining > .56 ? 10 : 11,
    LitePatalpaPose.bipede when enemy.attacking => enemy.windup > .18 ? 4 : 5,
    LitePatalpaPose.bipede when enemy.strikePose > 0 =>
      enemy.strikePose > .12 ? 6 : 7,
    LitePatalpaPose.bipede when enemy.stride.speed > .20 => const [
      1,
      2,
      3,
      2,
    ][(_stridePhase(enemy.stride, 1.12, lead) / (math.pi / 2)).floor() % 4],
    LitePatalpaPose.bipede => 0,
  };
  final crop = atlas.width / 4;
  final side = 2.08;
  final source = Rect.fromLTWH(
    (frame % 4) * crop,
    (frame ~/ 4) * crop,
    crop,
    crop,
  );
  canvas.save();
  if (enemy.hp <= 0) {
    canvas.translate(-.10, -.04);
    canvas.rotate(1.11);
  }
  canvas.drawImageRect(
    atlas,
    source,
    Rect.fromLTWH(-side * .42, -side * .91, side, side),
    _monsterSampler,
  );
  canvas.restore();
}
