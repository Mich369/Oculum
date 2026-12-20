part of 'motion.dart';

const healingGreen = Color(0xff54ff84);
const _cosmic = {
  'gravita',
  'vuoto',
  'sogno',
  'oculum',
  'stella',
  'lunare',
  'solare',
  'tempo',
  'spazio',
  'caos',
  'psichico',
  'magia',
  'energia',
  'spirituale',
  'vero',
  'sconosciuto',
};
const _living = {
  'cura',
  'natura',
  'pianta',
  'radice',
  'veleno',
  'acido',
  'sangue',
  'osso',
  'corrotto',
  'nonmorto',
  'necrotico',
  'benedizione',
  'maledizione',
  'bestiale',
  'slime',
};
const _steel = {
  'fisico',
  'taglio',
  'perforante',
  'contundente',
  'metallo',
  'postea',
  'cristallo',
  'tecnologia',
  'laser',
  'proiettile',
  'esplosivo',
  'radiazione',
  'plasma',
  'sonoro',
  'vapium',
};
const _weather = {
  'acqua',
  'vento',
  'fuoco',
  'terra',
  'nuvola',
  'angelico',
  'roccia',
  'lava',
  'cenere',
  'fulmine',
  'sacro',
  'oscuro',
  'diabolico',
  'gelo',
  'demoniaco',
  'fango',
};
const fightElementIds = {..._cosmic, ..._living, ..._steel, ..._weather};

String fightElement(FightBeat b) {
  if (b.kind == Strike.heal) return 'cura';
  if (b.element.isEmpty) return '';
  final name = elementSound(b.element)?.substring(3) ?? 'sconosciuto';
  // Offensive techniques named "cura" cannot fabricate restoration.
  return name == 'cura' && b.healed <= 0 ? 'magia' : name;
}

Color elementInk(String id, Color fallback) =>
    fightPigments[id]?.body ?? fallback;

void _signature(
  Canvas c,
  Offset center,
  double r,
  String id,
  double t,
  Color ink,
  int quality,
  double bearing,
) {
  if (t <= 0 || t >= 1 || r < 1) return;
  c.save();
  c.translate(center.dx, center.dy);
  c.scale(r * .01);
  final fade = unit((1 - t) * 3.25);
  if (fade < 1) {
    c.saveLayer(
      const Rect.fromLTRB(-270, -270, 270, 270),
      Paint()..color = alpha(Colors.white, fade),
    );
  }
  if (_cosmic.contains(id)) {
    cosmos(c, id, t, ink, quality);
  } else if (_living.contains(id)) {
    lifeFx(c, id, t, ink, quality);
  } else if (_steel.contains(id)) {
    c.rotate(bearing);
    steelFx(c, id, t, ink, quality);
  } else {
    _stormFx(c, id, t, ink, quality);
  }
  if (fade < 1) c.restore();
  c.restore();
}

// Draw the moving front in local projectile coordinates. The terminal point
// stays on the shield surface, even when the target is to the left.
void _ribbon(
  Canvas c,
  String id,
  double l,
  double q,
  double r,
  Color color,
  int detail,
) {
  if (id.isEmpty || l < 1) return;
  final bright = Color.lerp(Colors.white, color, .3)!;
  final n = [4, 8, 14][detail];
  final pen = Paint()
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  final brush = Paint();
  final light = unit((1.36 - q) * 3);
  final phase = q * pi * 2;
  final adv = oculumElementThemeMotions[id];
  final sharp = const {
    'gelo',
    'roccia',
    'terra',
    'osso',
    'metallo',
    'cristallo',
    'taglio',
    'perforante',
    'fisico',
    'postea',
  };
  c.save();
  c.clipRect(Rect.fromLTRB(-r, -2 * r, l + 1, r * 2));
  for (int i = 0; i < n; i++) {
    final v = (i / n + q * .17) % 1;
    final s = seed(i + 11);
    final x = l * (1 - v);
    final y = r * (.22 + .33 * s) * sin(i * 2.39 + phase) * sin(pi * v);
    final p = Offset(x, y);
    final hand = alpha(i % 3 == 0 ? bright : color, light * (1 - v) * .96);
    pen.color = brush.color = hand;
    if (id == 'cura') {
      final h = r * (.045 + .085 * s);
      c.drawLine(
        p - Offset(h, 0),
        p + Offset(h, 0),
        pen..strokeWidth = h * .55,
      );
      c.drawLine(p - Offset(0, h), p + Offset(0, h), pen);
    } else if (sharp.contains(id)) {
      final a = p + Offset(.29 * r, 0);
      c.drawPath(
        Path()..addPolygon([
          a,
          p - Offset(.07 * r, .074 * r),
          p - Offset(.2 * r, 0),
          p + Offset(0, .068 * r),
        ], true),
        brush,
      );
    } else if (const {
      'sonoro',
      'vento',
      'nuvola',
      'acqua',
      'vapium',
      'slime',
      'acido',
      'veleno',
      'sangue',
      'fango',
    }.contains(id)) {
      c.drawOval(
        Rect.fromCenter(
          center: adv == 'sound' ? Offset(x, 0) : p,
          width: r * (adv == "sound" ? .32 : .18),
          height: r * (adv == 'sound' ? 1.7 * v + .3 : .19),
        ),
        pen,
      );
    } else if (const {
      'fuoco',
      'lava',
      'demoniaco',
      'diabolico',
      'esplosivo',
      'cenere',
      'solare',
    }.contains(id)) {
      final end = p + Offset(-r * .76, -s * r * .55);
      c.drawPath(
        Path()
          ..moveTo(p.dx, p.dy)
          ..quadraticBezierTo(x - .51 * r, y + .26 * r, end.dx, end.dy)
          ..quadraticBezierTo(x - .16 * r, y - .21 * r, p.dx, p.dy),
        brush,
      );
    } else if (_cosmic.contains(id)) {
      final radius = (.056 + s * .14) * r;
      c.drawPath(
        polygon(p, radius, id == 'magia' ? 6 : 4, spin: phase + i),
        pen,
      );
      if (i % 3 == 0) {
        c.drawLine(p - Offset(radius * 2, 0), p + Offset(radius * 2, 0), pen);
      }
    } else if (_living.contains(id)) {
      c.drawPath(
        Path()
          ..moveTo(x, y)
          ..relativeQuadraticBezierTo(-r * .16, -r * .22, -r * .39, y * .42)
          ..relativeQuadraticBezierTo(r * .26, r * .1, r * .39, -y * .42),
        brush,
      );
    } else {
      c.drawLine(p - Offset(.28 * r, 0), p, pen..strokeWidth = 2.4);
    }
  }
  c.restore();
}
