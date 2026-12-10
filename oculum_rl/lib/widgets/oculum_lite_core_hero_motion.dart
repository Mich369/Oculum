part of 'oculum_lite_arena.dart';

enum _CoreHeroMotion {
  evasore(
    LiteHero.evasore,
    'evasore-arco-pose-v2-ink.webp',
    LiteWeapon.arco,
    2.11,
    227,
  ),
  duplicatore(
    LiteHero.duplicatore,
    'duplicatore-spada-pose-ink.webp',
    LiteWeapon.spadaScudo,
    2.35,
    205,
  ),
  curatore(
    LiteHero.curatorePeste,
    'curatore-peste-pose-ink.webp',
    LiteWeapon.scettro,
    2.46,
    175,
  ),
  corvino(
    LiteHero.curatorePeste,
    'curatore-corvino-pose-ink.webp',
    null,
    3.26,
    196,
  ),
  cavaliere(
    LiteHero.cavaliereLunare,
    'cavaliere-lunare-pose-ink.webp',
    LiteWeapon.spadaScudo,
    2.58,
    194,
  ),
  reGoblin(
    LiteHero.reGoblin,
    're-goblin-pose-ink.webp',
    LiteWeapon.spadaScudo,
    2.22,
    212,
  ),
  slimeBlu(LiteHero.slimeBlu, 'slime-blu-pose-ink.webp', null, .88, 98),
  pollo(LiteHero.pollo, 'pollo-pose-ink.webp', null, 1.64, 175),
  raganella(LiteHero.raganella, 'raganella-pose-ink.webp', null, 1.23, 132),
  pipistrello(
    LiteHero.pipistrello,
    'pipistrello-pose-ink.webp',
    null,
    1.65,
    182,
  ),
  polloMeccanico(
    LiteHero.polloMeccanico,
    'pollo-meccanico-pose-ink.webp',
    null,
    1.89,
    182,
  ),
  polloMeccanicoCremisi(
    LiteHero.polloMeccanico,
    'pollo-meccanico-cremisi-pose-ink.webp',
    null,
    1.89,
    182,
  ),
  polloMeccanicoPatina(
    LiteHero.polloMeccanico,
    'pollo-meccanico-patina-pose-ink.webp',
    null,
    1.89,
    188,
  );

  const _CoreHeroMotion(
    this.hero,
    this.file,
    this.weapon,
    this.standingHeight,
    this.standingPixels,
  );

  final LiteHero hero;
  final String file;
  final LiteWeapon? weapon;
  final double standingHeight, standingPixels;

  AssetImage get art => AssetImage('assets/oculum/lite/$file');

  static _CoreHeroMotion? forHero(
    LiteHero hero,
    LiteWeapon equipment,
    OculumLiteAppearance appearance,
    double corvineGrowth, {
    LiteNightVisual? night,
  }) {
    final motion = switch (hero) {
      LiteHero.evasore => evasore,
      LiteHero.duplicatore => duplicatore,
      LiteHero.curatorePeste when corvineGrowth >= .96 => corvino,
      LiteHero.curatorePeste when corvineGrowth <= .025 => curatore,
      LiteHero.cavaliereLunare => cavaliere,
      LiteHero.reGoblin => reGoblin,
      LiteHero.slimeBlu when (night?.veil ?? 0) <= 0 => slimeBlu,
      LiteHero.pollo => pollo,
      LiteHero.raganella => raganella,
      LiteHero.pipistrello => pipistrello,
      LiteHero.vampiro when (night?.bat ?? 0) > 0 => pipistrello,
      LiteHero.polloMeccanico => switch (appearance.inkFinish) {
        LiteInkFinish.cremisi => polloMeccanicoCremisi,
        LiteInkFinish.patina => polloMeccanicoPatina,
        _ => polloMeccanico,
      },
      _ => null,
    };
    // These atlases permanently include the illustrated weapon.
    if (motion == null ||
        motion.weapon != null && motion.weapon != equipment ||
        (hero == LiteHero.evasore || hero == LiteHero.duplicatore) &&
            !_hasDefaultAppearance(appearance, hero)) {
      return null;
    }
    return motion;
  }
}

void _paintCoreHeroMotion(
  Canvas canvas,
  _CoreHeroMotion motion,
  ui.Image atlas,
  LiteStride? stride,
  double animationLead, {
  required bool fallen,
  required bool dashing,
  required bool winding,
  required bool striking,
  required bool hurt,
  required bool opening,
  required bool phantom,
  required bool clone,
  double releaseAge = 0,
  bool hovering = false,
  double time = 0,
}) {
  final speed = stride?.speed ?? 0;
  final walking = stride?.walking ?? speed < 3.55;
  final metres = (stride?.distance ?? 0) + speed * animationLead;
  final otherFoot = (metres / (walking ? .48 : .78)).floor().isOdd;
  final drawnBow =
      motion == _CoreHeroMotion.evasore &&
      winding &&
      !fallen &&
      !opening &&
      !dashing &&
      !striking &&
      !hurt;
  final pose = switch (speed) {
    _ when fallen => 7,
    _ when opening => 8,
    _ when dashing => 5,
    _ when striking =>
      motion == _CoreHeroMotion.evasore && releaseAge >= .095 ? 8 : 6,
    _ when hurt => 7,
    _ when drawnBow => 6,
    _ when winding => 8,
    < .10 when hovering => (time * 9.5).floor().isOdd ? 2 : 1,
    < .10 => 0,
    _ when walking => otherFoot ? 2 : 1,
    _ => otherFoot ? 4 : 3,
  };

  const side = 288.0;
  const anchor = 265.0;
  final height = motion.standingHeight * side / motion.standingPixels;
  final width =
      height *
      (motion.index < _CoreHeroMotion.slimeBlu.index ? _isometricY : 1.0);
  canvas.save();
  if (hovering && !fallen) {
    canvas.translate(0, -.29 + .12 * math.sin(time * 10));
  }
  if (fallen) {
    canvas.rotate(1.1);
    canvas.scale(.83);
  }
  final pigment = clone
      ? (Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = const ColorFilter.mode(
            Color(0xff9474ba),
            BlendMode.modulate,
          )
          ..color = const Color(0xd8ffffff))
      : phantom
      ? (Paint()
          ..filterQuality = FilterQuality.medium
          ..color = const Color(0xc0ffffff))
      : _monsterSampler;
  final source = Rect.fromLTWH(
    (pose % 3) * side,
    (pose ~/ 3) * side,
    side,
    side,
  );
  final bounds = Rect.fromLTWH(
    -width / 2,
    -height * anchor / side,
    width,
    height,
  );
  if (drawnBow) {
    _paintEvasoreDrawnBow(canvas, atlas, source, bounds, pigment);
  } else {
    canvas.drawImageRect(atlas, source, bounds, pigment);
  }
  canvas.restore();
}

// Cel six contains the released string. Mask its two exposed spans to reuse
// the connected hand and bow pose for the draw, with the cord behind the hand.
final _evasoreDrawnCelClip = Path()
  ..fillType = PathFillType.evenOdd
  ..addRect(const Rect.fromLTWH(0, 0, 288, 288))
  ..addPolygon(const [
    Offset(182.9, 47.8),
    Offset(186.9, 47.8),
    Offset(206.1, 94.0),
    Offset(201.8, 94.0),
  ], true)
  ..addPolygon(const [
    Offset(205.2, 109.0),
    Offset(208.6, 109.0),
    Offset(197.4, 158.4),
    Offset(194.1, 158.4),
  ], true);

void _paintEvasoreDrawnBow(
  Canvas canvas,
  ui.Image atlas,
  Rect source,
  Rect bounds,
  Paint pigment,
) {
  const cel = 288.0;
  const cord = [Offset(184.5, 46.5), Offset(124, 94), Offset(195.5, 158)];
  canvas.save();
  canvas.translate(bounds.left, bounds.top);
  canvas.scale(bounds.width / cel, bounds.height / cel);
  _lines(canvas, cord, const Color(0xff352220), 2.25);
  _lines(canvas, cord, const Color(0xffbc9b72), 1.22);
  const shaft = [Offset(124, 94), Offset(240, 101)];
  _lines(canvas, shaft, const Color(0xff352220), 2.65);
  _lines(canvas, shaft, const Color(0xffc49b71), 1.35);
  _poly(
    canvas,
    const [Offset(236, 97), Offset(246, 101.5), Offset(235.5, 104.5)],
    const Color(0xffdfd1af),
    stroke: const Color(0xff352220),
    width: 1.15,
  );
  canvas.clipPath(_evasoreDrawnCelClip);
  canvas.drawImageRect(
    atlas,
    source,
    const Rect.fromLTWH(0, 0, cel, cel),
    pigment,
  );
  canvas.restore();
}
