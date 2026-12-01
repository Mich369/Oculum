part of 'oculum_lite_arena.dart';

const _clownHammerArt = AssetImage('assets/oculum/lite/martello-clown.webp');

void _paintClownHammer(
  Canvas canvas,
  Offset at,
  double angle,
  double swing,
  ui.Image art,
) {
  final lift = .66 + math.sin(swing * math.pi) * .12;
  if (swing > 0) {
    final fade = math.sin(swing * math.pi);
    final arc = Rect.fromCenter(
      center: at - Offset(0, lift),
      width: .93,
      height: .71,
    );
    canvas.drawArc(
      arc,
      angle - .97,
      1.65,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = .035
        ..color = const Color(0xffe068a9).withValues(alpha: fade * .76),
    );
  }
  canvas
    ..save()
    ..translate(at.dx, at.dy - lift)
    ..rotate(angle)
    ..drawImageRect(
      art,
      Rect.fromLTWH(0, 0, art.width.toDouble(), art.height.toDouble()),
      Rect.fromCenter(center: Offset.zero, width: 1.45, height: 1.45),
      Paint()..filterQuality = FilterQuality.medium,
    )
    ..restore();
}
