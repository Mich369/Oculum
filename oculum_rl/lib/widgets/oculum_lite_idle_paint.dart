part of 'oculum_lite_arena.dart';

void _paintAssassinBush(Canvas canvas, LiteBushKind kind, Offset at) {
  final bush = LiteBush(0, kind, math.Point(at.dx, at.dy - .20), .82, .66);
  _paintBush(canvas, bush);
  _paintBush(canvas, bush, foreground: true);
}

bool _paintIdleScene(
  Canvas canvas,
  ui.Image? atlas,
  LiteHero hero,
  LiteWeapon equipment,
  double? age,
  ui.Image? fauna,
) {
  if (age == null) return false;
  if (hero == LiteHero.vampiro && fauna != null) {
    canvas.save();
    canvas.translate(0, -.29 + .12 * math.sin(age * 10));
    _animalSprite(
      canvas,
      fauna,
      LiteAnimal.pipistrello,
      null,
      0,
      false,
      false,
      frameOverride: (age * 9.5).floor() % 2,
    );
    canvas.restore();
    return true;
  }
  if (atlas == null) return false;
  final row = switch (hero) {
    LiteHero.cavaliereLunare when equipment == LiteWeapon.spadaScudo => 0,
    LiteHero.guardiaSolare when equipment == LiteWeapon.piccaOssidiana => 1,
    LiteHero.eliteSolare when equipment == LiteWeapon.spadaScudo => 2,
    LiteHero.guardianoSolare when equipment == LiteWeapon.arco => 3,
    LiteHero.scostubandito ||
    LiteHero.scostubanditoErrato ||
    LiteHero.scostubanditoVeteranoErrato
        when equipment == LiteWeapon.fucileScostubandito =>
      4,
    LiteHero.granScostumato when equipment == LiteWeapon.carabinaImpulsi => 5,
    _ => -1,
  };
  if (row < 0) return false;
  if (row == 4 && age >= 2.20) return false;
  final frame = switch (row) {
    4 =>
      age < .24
          ? 0
          : age < 1.28
          ? 1
          : age < 1.59
          ? 2
          : 3,
    5 =>
      age < .28
          ? 0
          : age < .92
          ? 1
          : age < 1.16
          ? 2
          : 3,
    _ =>
      age < .20
          ? 0
          : age < .52
          ? 1
          : 2,
  };
  final w = atlas.width / 4;
  final h = atlas.height / 6;
  final size = row == 5
      ? 3.16
      : row == 4
      ? 2.33
      : 2.83;
  final height = size * h / w;
  canvas.drawImageRect(
    atlas,
    Rect.fromLTWH(frame * w, row * h, w, h),
    Rect.fromLTWH(-size / 2, -height, size, height),
    Paint()..filterQuality = FilterQuality.medium,
  );
  if (row == 4 && age >= 1.28 && age < 1.59) {
    final p = (age - 1.28) / .31;
    final mouth = Offset(.54, -height * .86);
    final hue = const Color(0xffffcca5).withValues(alpha: 1 - p);
    _dryBrush(
      canvas,
      mouth,
      const Offset(.09, -.73),
      const Offset(.50, .17),
      hue,
      7,
    );
  } else if (row == 5 && age >= 1.3) {
    final p = (age - 1.3) % 1.7 / 1.7;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .035
      ..color = const Color(0xffe0b6c8).withValues(alpha: .65 * (1 - p));
    final at = Offset(.40 + p * .18, -1.92 - p * .49);
    canvas.drawPath(
      Path()
        ..moveTo(at.dx, at.dy)
        ..relativeLineTo(.17, 0)
        ..relativeLineTo(-.17, .18)
        ..relativeLineTo(.19, 0),
      pen,
    );
  }
  return true;
}
