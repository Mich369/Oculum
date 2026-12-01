part of 'oculum_lite_arena.dart';

const _solarGuardianMaceArt = AssetImage(
  'assets/oculum/lite/guardiano-solare-mazza-pose-ink.webp',
);

const _solarColossusArt = {
  LiteEnemyKind.guardianoSolare: AssetImage(
    'assets/oculum/lite/guardiano-solare-pose-ink.webp',
  ),
  LiteEnemyKind.aberrazioneSolare: AssetImage(
    'assets/oculum/lite/aberrazione-solare-pose-ink.webp',
  ),
};

LiteEnemyKind? _solarColossusForHero(LiteHero hero) => switch (hero) {
  LiteHero.guardianoSolare => LiteEnemyKind.guardianoSolare,
  LiteHero.aberrazioneSolare => LiteEnemyKind.aberrazioneSolare,
  _ => null,
};

void _paintSolarColossus(
  Canvas canvas,
  ui.Image atlas,
  LiteEnemyKind kind,
  LiteStride? stride,
  double lead, {
  required bool fallen,
  required bool dashing,
  required bool winding,
  required bool striking,
  required bool hurt,
  bool mantle = false,
  bool mace = false,
  ui.Image? maceAtlas,
  bool hero = false,
  bool phantom = false,
}) {
  final speed = stride?.speed ?? 0.0;
  final guardian = kind == LiteEnemyKind.guardianoSolare;
  final running =
      stride?.walking == false ||
      (stride?.walking == null && speed > (hero ? 3.9 : kind.speed * .94));
  final travel = (stride?.distance ?? 0) + speed * lead;
  final alternate = (travel / (running ? .80 : .49)).floor().isOdd;
  final activeMaceAtlas = mace ? maceAtlas : null;
  final pose = switch (speed) {
    _ when fallen => 7,
    _ when dashing && (!mace || activeMaceAtlas != null) => 5,
    _ when striking && (!mace || activeMaceAtlas != null) => 6,
    _ when hurt && (!mace || activeMaceAtlas != null) => 7,
    _ when mace && activeMaceAtlas == null => 8,
    _ when mace && winding => 8,
    _ when !guardian && (winding || mantle && speed < .10) => 8,
    _ when winding => 6,
    < .10 => 0,
    _ when running => alternate ? 4 : 3,
    _ => alternate ? 2 : 1,
  };
  const side = 288.0;
  final height = guardian ? (hero ? 3.12 : 3.36) : (hero ? 3.05 : 2.88);
  canvas.save();
  if (fallen) {
    canvas.rotate(-1.14);
    canvas.scale(.85);
  } else if (guardian && winding && !dashing && !striking && !mace) {
    canvas.translate(-.065, 0);
    canvas.rotate(-.058);
  } else if (mace && activeMaceAtlas == null && !striking) {
    _groundedMotion(canvas, stride, lead, strideMetres: 1.72);
  }
  canvas.drawImageRect(
    activeMaceAtlas ?? atlas,
    Rect.fromLTWH((pose % 3) * side, (pose ~/ 3) * side, side, side),
    Rect.fromLTWH(-height * .5, -height * (265 / side), height, height),
    phantom
        ? (Paint()
            ..filterQuality = FilterQuality.medium
            ..color = const Color(0xc0ffffff))
        : _monsterSampler,
  );
  canvas.restore();
}
