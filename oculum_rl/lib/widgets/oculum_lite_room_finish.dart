part of 'oculum_lite_arena.dart';

const _restBasinArt = AssetImage('assets/oculum/lite/vasca-ristoro-ink.webp');

const _desertMineralInk = ColorFilter.matrix([
  .24,
  .38,
  .16,
  0,
  2,
  .26,
  .47,
  .21,
  0,
  3,
  .28,
  .52,
  .28,
  0,
  8,
  0,
  0,
  0,
  1,
  0,
]);

void _restShrine(
  Canvas canvas,
  Offset at,
  bool active,
  double time, {
  ui.Image? art,
}) {
  _shadow(canvas, at, .79, .31, alpha: .52);
  if (art != null) {
    const width = 1.91;
    final height = width * art.height / (art.width * _isometricY);
    final paint = Paint()..filterQuality = FilterQuality.medium;
    if (!active) {
      paint.colorFilter = const ColorFilter.mode(
        Color(0xffa09aac),
        BlendMode.modulate,
      );
    }
    canvas.drawImageRect(
      art,
      Rect.fromLTWH(0, 0, art.width.toDouble(), art.height.toDouble()),
      Rect.fromLTWH(at.dx - width / 2, at.dy - height + .06, width, height),
      paint,
    );
  } else {
    _oval(
      canvas,
      at - const Offset(0, .20),
      1.59,
      .57,
      const Color(0xff524c56),
      stroke: _ink,
      strokeWidth: .079,
    );
    _oval(
      canvas,
      at - const Offset(0, .28),
      1.32,
      .42,
      const Color(0xff283a49),
      stroke: const Color(0xff988487),
      strokeWidth: .046,
    );
  }
  if (!active) return;
  final phase = (time * .78) % 1;
  final water = at - Offset(0, art != null ? .68 : .28);
  final ripple = Rect.fromCenter(
    center: water,
    width: .42 + phase * .58,
    height: .11 + phase * .13,
  );
  final thin = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = .028
    ..strokeCap = StrokeCap.round
    ..color = const Color(0xffb5e5dc)
        .withValues(alpha: .77 * (1 - phase) + .10);
  canvas.drawArc(ripple, .15, 2.43, false, thin);
  canvas.drawArc(ripple, 3.27, 2.14, false, thin);
}

void _paintDrownedRoomCurrents(
  Canvas canvas,
  LiteRun run,
  Rect visible,
  double time,
) {
  final pools = run.drownedPools;
  if (pools.isEmpty) return;
  final ripples = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = .035;
  for (final (left, top, right, bottom) in pools) {
    final pool = Rect.fromLTRB(left, top, right, bottom);
    if (!visible.overlaps(pool)) continue;
    canvas.save();
    canvas.clipRect(pool);
    // An anisotropic gradient keeps the physical banks legible while preserving
    // the illustrated terrain under the translucent Eiva.
    canvas.save();
    canvas.translate(pool.center.dx, pool.center.dy);
    canvas.scale(pool.width * .60, pool.height * .61);
    canvas.drawCircle(
      Offset.zero,
      1.0,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          1.0,
          [
            const Color(0x5e326b70),
            const Color(0x48477578),
            const Color(0x0030636b),
          ],
          [0, .43, 1],
        ),
    );
    canvas.restore();

    for (var i = 0; i < 8; i++) {
      final age = (time * .36 + i * .137 + left * .036) % 1;
      final span = 1.35 + (i % 4) * .42;
      final x = left - span + (pool.width + span) * age;
      final y =
          top +
          pool.height * (.15 + .71 * i / 7) +
          .12 * math.sin(time * .7 + i);
      ripples.color = const Color(0xff8abcaf)
          .withValues(alpha: (.14 + (i % 3) * .037) * math.sin(age * math.pi));
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..cubicTo(
            x + span * .28,
            y - .19,
            x + span * .69,
            y + .18,
            x + span,
            y,
          ),
        ripples,
      );
    }
    canvas.restore();
  }
}
