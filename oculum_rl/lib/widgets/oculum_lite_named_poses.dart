part of 'oculum_lite_arena.dart';

const _namedHeroMotion = {
  LiteHero.ashley: AssetImage('assets/oculum/lite/ashley-pose-ink.webp'),
  LiteHero.scostubandito: AssetImage(
    'assets/oculum/lite/scostubandito-pose-ink.webp',
  ),
  LiteHero.granScostumato: AssetImage(
    'assets/oculum/lite/gran-scostumato-pose-ink.webp',
  ),
};

bool _paintNamedHeroMotion(
  Canvas canvas,
  LiteHero hero,
  ui.Image atlas,
  LiteWeapon weapon,
  LiteStride? stride,
  double animationLead, {
  required bool fallen,
  required bool dashing,
  required bool winding,
  required bool talent,
  required double springRemaining,
  double? releaseAge,
}) {
  final speed = stride?.speed ?? 0;
  final distance = (stride?.distance ?? 0) + speed * animationLead;
  final step = (distance / (speed >= 3.55 ? .71 : .49)).floor();
  final walking = stride?.walking ?? speed < 3.55;
  final elapsedSinceRelease = releaseAge ?? double.infinity;
  final fired = elapsedSinceRelease < .21;
  final frame = switch (hero) {
    LiteHero.ashley when weapon == LiteWeapon.guanti => switch ((
      fallen,
      talent,
      dashing,
    )) {
      (true, _, _) => 7,
      (_, true, _) => springRemaining > .064 ? 5 : 4,
      (_, _, true) => 3,
      _ when fired => elapsedSinceRelease < .105 ? 5 : 6,
      _ when winding => 4,
      _ when speed > .10 && !walking => 1 + step % 2,
      _ when speed <= .10 => 0,
      _ => null,
    },
    LiteHero.scostubandito when weapon == LiteWeapon.fucileScostubandito =>
      switch ((fallen, dashing, winding)) {
        (true, _, _) => 7,
        (_, true, _) => 1 + (distance / .42).floor() % 3,
        (_, _, true) => 4,
        _ when fired => elapsedSinceRelease < .115 ? 5 : 6,
        _ when speed <= .10 => 0,
        _ => null,
      },
    LiteHero.granScostumato when weapon == LiteWeapon.carabinaImpulsi =>
      switch ((fallen, dashing, winding || talent)) {
        (true, _, _) => 7,
        (_, true, _) => 4,
        (_, _, true) => 5,
        _ when fired => 6,
        _ when speed <= .10 => 0,
        _ when walking => 1 + step % 2,
        _ => step.isEven ? 3 : 2,
      },
    _ => null,
  };
  if (frame == null) return false;

  const cell = 256.0;
  final (height, standingPixels) = switch (hero) {
    LiteHero.ashley => (2.48, 176.0),
    LiteHero.scostubandito => (
      _enemyHeight(LiteEnemyKind.scostubandito),
      217.0,
    ),
    LiteHero.granScostumato => (
      _enemyHeight(LiteEnemyKind.granScostumato),
      195.0,
    ),
    _ => throw StateError('Pose assenti per ${hero.name}'),
  };
  final worldHeight = height * cell / standingPixels;
  final worldWidth = worldHeight * _isometricY;
  canvas.drawImageRect(
    atlas,
    Rect.fromLTWH(frame % 4 * cell, frame ~/ 4 * cell, cell, cell),
    Rect.fromLTWH(
      -worldWidth / 2,
      -worldHeight * 240 / cell,
      worldWidth,
      worldHeight,
    ),
    _monsterSampler,
  );
  return true;
}
