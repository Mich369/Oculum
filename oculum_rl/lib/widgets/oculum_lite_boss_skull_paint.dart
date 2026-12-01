part of 'oculum_lite_arena.dart';

Path _skullFace() => Path()
  ..fillType = PathFillType.evenOdd
  ..moveTo(-1.28, .23)
  ..cubicTo(-1.71, -.13, -1.75, -.80, -1.19, -1.25)
  ..cubicTo(-.93, -1.55, -.24, -1.73, .21, -1.62)
  ..cubicTo(.91, -1.52, 1.52, -1.19, 1.59, -.60)
  ..quadraticBezierTo(1.71, -.04, 1.28, .26)
  ..lineTo(.89, .37)
  ..lineTo(.74, .83)
  ..lineTo(.56, 1.24)
  ..lineTo(.29, 1.37)
  ..lineTo(-.18, 1.38)
  ..lineTo(-.56, 1.21)
  ..lineTo(-.72, .87)
  ..lineTo(-.91, .40)
  ..close()
  ..moveTo(-1.12, -.42)
  ..quadraticBezierTo(-.77, -.63, -.32, -.28)
  ..lineTo(-.47, .12)
  ..quadraticBezierTo(-.98, .24, -1.12, -.42)
  ..close()
  ..moveTo(.30, -.27)
  ..quadraticBezierTo(.65, -.63, 1.14, -.48)
  ..quadraticBezierTo(1.02, .10, .49, .15)
  ..close()
  ..moveTo(-.03, .17)
  ..lineTo(.21, .68)
  ..lineTo(-.18, .64)
  ..close();

final _bossSkullFace = _skullFace();
final _bossSkullEngraving = Path()
  ..moveTo(-.96, -.95)
  ..quadraticBezierTo(-.64, -1.24, -.20, -1.34)
  ..moveTo(-1.23, -.82)
  ..quadraticBezierTo(-1.42, -.52, -1.34, -.22)
  ..moveTo(.8, -1.15)
  ..quadraticBezierTo(1.28, -.93, 1.37, -.62)
  ..moveTo(-.57, .81)
  ..lineTo(-.41, 1.10)
  ..moveTo(-.31, .87)
  ..lineTo(-.20, 1.19)
  ..moveTo(-.04, .91)
  ..lineTo(-.02, 1.25)
  ..moveTo(.19, .88)
  ..lineTo(.17, 1.24)
  ..moveTo(.44, .85)
  ..lineTo(.35, 1.12);

const _skullGrid = [
  [
    Offset(-1.9, -1.9),
    Offset(-.62, -1.9),
    Offset(.58, -1.9),
    Offset(1.9, -1.9),
  ],
  [
    Offset(-1.9, -.47),
    Offset(-.54, -.67),
    Offset(.41, -.52),
    Offset(1.9, -.58),
  ],
  [Offset(-1.9, .53), Offset(-.37, .49), Offset(.57, .68), Offset(1.9, .44)],
  [
    Offset(-1.9, 1.59),
    Offset(-.18, 1.59),
    Offset(.46, 1.59),
    Offset(1.9, 1.59),
  ],
];

final _skullPieces = [
  for (var y = 0; y < 3; y++)
    for (var x = 0; x < 3; x++)
      Path()..addPolygon([
        _skullGrid[y][x],
        _skullGrid[y][x + 1],
        _skullGrid[y + 1][x + 1],
        _skullGrid[y + 1][x],
      ], true),
];

final _skullSeams = [
  for (final seam in [
    for (var i = 1; i < 3; i++) _skullGrid[i],
    for (var i = 1; i < 3; i++) [for (final row in _skullGrid) row[i]],
  ])
    (Path()..addPolygon(seam, false)).computeMetrics().first,
];

void _drawSkullInk(Canvas canvas, Paint ink, double opacity) {
  canvas.drawPath(
    _bossSkullFace,
    ink
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = .064
      ..color = const Color(0xff98807a).withValues(alpha: .60 * opacity),
  );
  canvas.drawPath(
    _bossSkullFace,
    ink
      ..style = PaintingStyle.fill
      ..color = const Color(0xff120e12).withValues(alpha: .95 * opacity),
  );
  canvas.save();
  canvas.clipPath(_bossSkullFace);
  canvas.drawPath(
    _bossSkullEngraving,
    ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = .037
      ..color = const Color(0xffa28475).withValues(alpha: .45 * opacity),
  );
  canvas.restore();
}

void _paintBossFloorSkull(
  Canvas canvas,
  Offset at,
  double? age,
  bool reducedMotion,
) {
  if ((age ?? 0) >= LiteBossFloorSkull.breakupDuration) return;
  final ink = Paint();
  canvas.save();
  canvas.translate(at.dx, at.dy);
  if (age == null || age < .56 || reducedMotion) {
    if (age != null && !reducedMotion) {
      canvas.translate(.042 * math.sin(age * 101) * (1 - age / .56), 0);
    }
    _drawSkullInk(
      canvas,
      ink,
      reducedMotion && age != null ? (1 - age / 1.65) : 1,
    );
    if (age != null && !reducedMotion) {
      canvas.save();
      canvas.clipPath(_bossSkullFace);
      for (final (index, seam) in _skullSeams.indexed) {
        final reveal = ((age - .12 - .052 * index) / .24).clamp(0.0, 1.0);
        canvas.drawPath(
          seam.extractPath(0, seam.length * reveal),
          ink
            ..color = const Color(0xffc7a69a)
                .withValues(alpha: .18 + .62 * reveal),
        );
      }
      canvas.restore();
    }
  } else {
    for (final (index, piece) in _skullPieces.indexed) {
      final elapsed = ((age - .56 - (index % 4) * .026) / (.80 + index * .018))
          .clamp(0.0, 1.0);
      if (elapsed == 1) continue;
      final pivot = piece.getBounds().center;
      final fall = elapsed * elapsed;
      canvas.save();
      canvas.translate(
        pivot.dx * (.52 * elapsed),
        pivot.dy * (.28 * elapsed) + 2.85 * fall,
      );
      canvas.translate(pivot.dx, pivot.dy);
      canvas.rotate((index.isEven ? 1 : -1) * (.19 + index * .028) * elapsed);
      canvas.scale(1 - .55 * fall);
      canvas.translate(-pivot.dx, -pivot.dy);
      canvas.clipPath(piece);
      _drawSkullInk(canvas, ink, 1 - fall);
      canvas.restore();
    }
  }
  canvas.restore();
}
