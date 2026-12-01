part of 'oculum_lite_arena.dart';

const _forestPosteaMotionArt = {
  LiteEnemyKind.babyForestDemon: AssetImage(
    'assets/oculum/lite/baby-forest-demon-pose-ink.webp',
  ),
  LiteEnemyKind.dronePostea: AssetImage(
    'assets/oculum/lite/drone-postea-pose-ink.webp',
  ),
};

void _paintForestPosteaMotion(
  Canvas canvas,
  ui.Image atlas,
  LiteEnemyKind kind,
  LiteStride? stride,
  double time,
  double lead, {
  required bool fallen,
  required bool dashing,
  required bool winding,
  required bool striking,
  bool hurt = false,
  bool opening = false,
  bool phantom = false,
}) {
  final drone = kind == LiteEnemyKind.dronePostea;
  final speed = stride?.speed ?? 0.0;
  final running = !(stride?.walking ?? (speed < kind.speed * .93));
  final travel = (stride?.distance ?? 0) + speed * lead;
  final alternate = (travel / (running ? .79 : .47)).floor().isOdd;
  final pose = switch (speed) {
    _ when fallen => 7,
    _ when opening => 8,
    _ when dashing => 5,
    _ when striking => 6,
    _ when hurt => 7,
    _ when winding || speed < .10 => 0,
    _ when running => alternate ? 4 : 3,
    _ => alternate ? 2 : 1,
  };
  const side = 288.0;
  final size = drone ? 2.64 : 2.80;
  final anchor = drone ? 150.0 : 265.0;
  final lift = drone && !fallen ? 1.28 + .047 * math.sin(time * 7.2) : 0.0;
  canvas.save();
  if (fallen) {
    canvas.rotate(drone ? -.48 : 1.05);
    canvas.scale(.85);
  } else if (winding && pose == 0) {
    canvas.rotate(drone ? -.045 : .028);
    canvas.translate(-.075, 0);
  }
  canvas.drawImageRect(
    atlas,
    Rect.fromLTWH((pose % 3) * side, (pose ~/ 3) * side, side, side),
    Rect.fromLTWH(-size * .5, -size * anchor / side - lift, size, size),
    phantom
        ? (Paint()
            ..filterQuality = FilterQuality.medium
            ..color = const Color(0xc0ffffff))
        : _monsterSampler,
  );
  canvas.restore();
}
