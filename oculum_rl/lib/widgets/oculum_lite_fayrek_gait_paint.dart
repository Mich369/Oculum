part of 'oculum_lite_arena.dart';

const _fayrekWalkNorthArt = AssetImage(
  'assets/oculum/lite/fayrek-camminata-nord-ink.webp',
);
const _fayrekWalkSouthArt = AssetImage(
  'assets/oculum/lite/fayrek-camminata-sud-ink.webp',
);
const _fayrekWalkColumns = 6;
const _fayrekWalkCycleMetres = 1.62;
const _fayrekWalkGroundPixel = 238.0;

({AssetImage art, int cel})? _fayrekWalkFrame(LiteEnemy enemy, double lead) {
  final stride = enemy.stride;
  final speed = stride.speed;
  // Enemy stride frames do not yet carry a walk flag. Use the same speed
  // boundary as the existing bestiary gait until one is supplied.
  final walking = stride.walking ?? (speed <= 3.45);
  if (enemy.kind != LiteEnemyKind.fayrek ||
      enemy.hp <= 0 ||
      !walking ||
      speed <= .10 ||
      enemy.attacking ||
      enemy.strikePose > 0 ||
      enemy.chamberWarning != null ||
      enemy.fayrekGuarding ||
      enemy.blocking ||
      enemy.tacticallyDashing ||
      _enemyIsDashing(enemy) ||
      enemy.crossingOnPatrol ||
      enemy.hitFlash > 0 ||
      enemy.stunned > 0 ||
      enemy.conditions.frozen) {
    return null;
  }

  final art = switch (stride.movingFacing) {
    LiteActorFacing.north => _fayrekWalkNorthArt,
    LiteActorFacing.south => _fayrekWalkSouthArt,
    _ => null,
  };
  if (art == null) return null;
  final travel = stride.distance + speed * lead.clamp(0.0, .075);
  final cel =
      (travel / _fayrekWalkCycleMetres * _fayrekWalkColumns).floor() %
      _fayrekWalkColumns;
  return (art: art, cel: cel);
}

ui.Image? _fayrekWalkImage(ui.Image? atlas) =>
    atlas?.width == _inkAtlasCell * _fayrekWalkColumns &&
        atlas?.height == _inkAtlasCell
    ? atlas
    : null;

void _paintFayrekWalk(Canvas canvas, ui.Image atlas, int cel) {
  const size = 3.22;
  const scale = size / _inkAtlasCell;
  canvas.drawImageRect(
    atlas,
    Rect.fromLTWH(cel * _inkAtlasCell, 0, _inkAtlasCell, _inkAtlasCell),
    Rect.fromLTWH(
      -_inkAtlasFeet.dx * scale,
      -_fayrekWalkGroundPixel * scale,
      size,
      size,
    ),
    _inkGearSampler,
  );
}
