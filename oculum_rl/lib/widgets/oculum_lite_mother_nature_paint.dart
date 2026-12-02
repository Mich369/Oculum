part of 'oculum_lite_arena.dart';

final _natureHand = Path()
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

final _natureHandVeins = Path()
  ..moveTo(-.54, .51)
  ..quadraticBezierTo(-.36, -.12, -.22, -.3)
  ..moveTo(-.43, .55)
  ..quadraticBezierTo(-.15, .23, .24, .11)
  ..moveTo(-.12, .41)
  ..quadraticBezierTo(.18, .26, .49, -.07);

List<Offset> _seedNatureHandSparks() {
  final points = <Offset>[];
  final random = math.Random(90624);
  final bounds = _natureHand.getBounds();
  while (points.length < 115) {
    final at = Offset(
      bounds.left + random.nextDouble() * bounds.width,
      bounds.top + random.nextDouble() * bounds.height,
    );
    if (_natureHand.contains(at)) points.add(at);
  }
  return points;
}

final _natureHandSparks = _seedNatureHandSparks();

void _paintMotherNature(
  Canvas canvas,
  Iterable<LiteNatureCue> cues,
  Rect visible,
) {
  for (final cue in cues) {
    final at = _offset(cue.center);
    if (!visible.inflate(cue.radius * 2).contains(at)) continue;
    final progress = cue.progress.clamp(0.0, 1.0);
    final fade = cue.striking ? 1 - progress : .76 + .24 * progress;
    final gold = const Color(0xffffdc7c).withValues(alpha: fade);
    final green = const Color(0xff9cfa83).withValues(alpha: fade);
    final ground = Rect.fromCircle(center: Offset.zero, radius: cue.radius);
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.drawOval(
      ground,
      Paint()
        ..color = const Color(0xff457034)
            .withValues(alpha: fade * (.20 + progress * .25)),
    );
    canvas.drawOval(
      ground,
      Paint()
        ..color = const Color(0xff201a16).withValues(alpha: fade)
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
    final scale = cue.striking ? 1 + .21 * progress : .52 + .48 * progress;
    canvas.scale(scale);
    final silhouette = fade * (cue.striking ? 1 : .30 + .55 * progress);
    canvas.drawPath(
      _natureHand,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(-.57, .70),
          const Offset(.37, -.92),
          [
            green.withValues(alpha: .13 * silhouette),
            const Color(0xffd5ec83).withValues(alpha: .33 * silhouette),
            gold.withValues(alpha: .19 * silhouette),
          ],
          const [0, .54, 1],
        ),
    );
    canvas.drawPath(
      _natureHand,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .037
        ..strokeJoin = StrokeJoin.round
        ..color = green.withValues(alpha: .63 * silhouette),
    );
    canvas.drawPath(
      _natureHandVeins,
      Paint()
        ..color = gold.withValues(alpha: .60 * silhouette)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .037,
    );

    final greenLight = Paint()..color = green;
    final goldLight = Paint()..color = gold;
    final greenGlow = Paint()..color = green.withValues(alpha: .25 * fade);
    final goldGlow = Paint()..color = gold.withValues(alpha: .24 * fade);
    for (final (index, spark) in _natureHandSparks.indexed) {
      final phase = index * 2.39996323;
      final pulse = .65 + .35 * math.sin(progress * 14 + phase);
      final drift = cue.striking
          ? spark * (progress * (.23 + .66 * (index % 7) / 6))
          : Offset(math.cos(phase), math.sin(phase)) * (.19 * (1 - progress));
      final point = spark + drift;
      final size = .022 + (.018 + .01 * (index % 4)) * pulse;
      final warm = index % 5 < 2;
      canvas.drawCircle(point, size * 2.4, warm ? goldGlow : greenGlow);
      canvas.drawCircle(point, size, warm ? goldLight : greenLight);
    }
    if (cue.striking) {
      for (var i = 0; i < 21; i++) {
        final angle = i * 2.39996323;
        final heading = Offset(math.cos(angle), math.sin(angle));
        final point =
            heading * (cue.radius * (.47 + progress * (1.1 + (i % 5) * .09)));
        final color = i.isEven ? gold : green;
        canvas.drawLine(
          point - heading * (.11 + (i % 3) * .07),
          point,
          Paint()
            ..color = color.withValues(alpha: fade * .78)
            ..strokeCap = StrokeCap.round
            ..strokeWidth = .025 + (i % 4) * .012,
        );
      }
    }
    canvas.restore();
  }
}
