part of 'oculum_lite_arena.dart';

void _paintMotherNature(
  Canvas canvas,
  Iterable<LiteNatureCue> cues,
  Rect visible,
) {
  for (final cue in cues) {
    final at = _offset(cue.center);
    if (!visible.inflate(cue.radius * 2).contains(at)) continue;
    final progress = cue.progress.clamp(0.0, 1.0);
    final reveal = cue.striking ? 1.0 : .5 + progress * .5;
    final fade = cue.striking ? 1 - progress : .76 + .24 * progress;
    final gold = Color.lerp(Colors.transparent, const Color(0xffefd28a), fade)!;
    final green = Color.lerp(
      Colors.transparent,
      const Color(0xff87bc65),
      fade,
    )!;
    final ink = Color.lerp(Colors.transparent, const Color(0xff201a16), fade)!;
    final radius = cue.radius;
    canvas.save();
    canvas.translate(at.dx, at.dy);
    final ground = Rect.fromCenter(
      center: Offset.zero,
      width: radius * 2,
      height: radius * 2,
    );
    canvas.drawOval(
      ground,
      Paint()
        ..color = Color.lerp(
          Colors.transparent,
          const Color(0x775c8b41),
          fade * (.48 + progress * .52),
        )!,
    );
    canvas.drawOval(
      ground,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = .095,
    );
    canvas.drawArc(
      ground,
      -math.pi / 2,
      (cue.striking ? 1 : .12 + .88 * progress) * math.pi * 2,
      false,
      Paint()
        ..color = gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = .047,
    );
    canvas.scale(reveal);
    final hand = Path()
      ..moveTo(-.69, .49)
      ..quadraticBezierTo(-.60, .13, -.75, -.08)
      ..lineTo(-.94, -.36)
      ..lineTo(-.80, -.45)
      ..lineTo(-.48, -.27)
      ..lineTo(-.49, -.94)
      ..lineTo(-.34, -1.06)
      ..lineTo(-.20, -.95)
      ..lineTo(-.12, -.55)
      ..lineTo(-.10, -1.10)
      ..lineTo(.08, -1.18)
      ..lineTo(.21, -1.05)
      ..lineTo(.23, -.56)
      ..lineTo(.32, -.96)
      ..lineTo(.48, -1.01)
      ..lineTo(.59, -.87)
      ..lineTo(.50, -.36)
      ..lineTo(.62, -.66)
      ..lineTo(.77, -.64)
      ..lineTo(.79, -.50)
      ..lineTo(.66, .06)
      ..quadraticBezierTo(.52, .43, .27, .49)
      ..lineTo(.14, .81)
      ..lineTo(-.56, .83)
      ..close();
    canvas.drawPath(
      hand,
      Paint()..color = Color.lerp(ink, green, cue.striking ? .57 : .31)!,
    );
    canvas.drawPath(
      hand,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .065
        ..strokeJoin = StrokeJoin.round
        ..color = ink,
    );
    canvas.drawPath(
      Path()
        ..moveTo(-.54, .51)
        ..quadraticBezierTo(-.36, -.12, -.22, -.3)
        ..moveTo(-.43, .55)
        ..quadraticBezierTo(-.15, .23, .24, .11)
        ..moveTo(-.12, .41)
        ..quadraticBezierTo(.18, .26, .49, -.07),
      Paint()
        ..color = gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = .037,
    );
    if (cue.striking) {
      for (var i = 0; i < 11; i++) {
        final angle = i * math.pi * 2 / 11;
        final radial = Offset(math.cos(angle), math.sin(angle));
        final start = radial * (radius * (.37 + .37 * progress));
        final across = Offset(-radial.dy, radial.dx) * (.039 + .014 * (i % 3));
        canvas.drawPath(
          Path()
            ..moveTo(start.dx + across.dx, start.dy + across.dy)
            ..lineTo(start.dx - across.dx, start.dy - across.dy)
            ..lineTo((start + radial * .33).dx, (start + radial * .33).dy)
            ..close(),
          Paint()..color = i.isEven ? gold : green,
        );
      }
    }
    canvas.restore();
  }
}
