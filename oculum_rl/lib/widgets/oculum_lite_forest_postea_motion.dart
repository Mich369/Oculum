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

const _adultForestGaitArt = AssetImage(
  'assets/oculum/lite/forest-demon-adulto-est-camminata-corsa-v1.webp',
);

const _forestGaitColumns = 6;
const _forestGaitCellWidth = 320.0;
const _forestGaitCellHeight = 256.0;

int? _adultForestGaitFrame(LiteEnemy enemy, double lead) {
  final stride = enemy.stride;
  final speed = stride.speed;
  if (speed <= .10 ||
      stride.movingFacing != LiteActorFacing.east ||
      enemy.hp <= 0 ||
      enemy.attacking ||
      enemy.chamberWarning != null ||
      enemy.strikePose > 0 ||
      enemy.hitFlash > 0 ||
      enemy.blocking ||
      enemy.stunned > 0 ||
      enemy.conditions.frozen ||
      enemy.crossingOnPatrol ||
      enemy.tacticallyDashing ||
      _enemyIsDashing(enemy)) {
    return null;
  }

  // The adult moves at .73-.74 of base speed while patrolling or searching.
  final running = !(stride.walking ?? (speed < enemy.kind.speed * .90));
  final cycleLength = running ? 1.14 : .96;
  final travel = stride.distance + speed * lead;
  final column =
      (travel / cycleLength * _forestGaitColumns).floor() % _forestGaitColumns;
  return running ? _forestGaitColumns + column : column;
}

void _paintAdultForestGait(Canvas canvas, ui.Image atlas, int frame) {
  const height = 2.72;
  const width = height * _forestGaitCellWidth / _forestGaitCellHeight;
  const ground = 240.0;
  canvas.drawImageRect(
    atlas,
    Rect.fromLTWH(
      (frame % _forestGaitColumns) * _forestGaitCellWidth,
      (frame ~/ _forestGaitColumns) * _forestGaitCellHeight,
      _forestGaitCellWidth,
      _forestGaitCellHeight,
    ),
    const Rect.fromLTWH(
      -width / 2,
      -height * ground / _forestGaitCellHeight,
      width,
      height,
    ),
    _monsterSampler,
  );
}
