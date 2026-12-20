part of 'motion.dart';

/// A wet stroke defined along a curved brush axis. Coordinates are fractions
/// of its length and half-width, so the very same pigments can be swept along
/// a missile, a wrist movement or an arc. No bitmap is rotated over the face.
typedef _BrushAxis = Offset Function(double x, double y);

class _Wash {
  _Wash(this.c, this.at, this.paint, this.p, this.opacity, this.detail);

  final Canvas c;
  final _BrushAxis at;
  final Paint paint;
  final Pigment p;
  final double opacity;
  final Detail detail;
  final _path = Path();

  void start(double x, double y) {
    final a = at(x, y);
    _path
      ..reset()
      ..moveTo(a.dx, a.dy);
  }

  void end(double x, double y) {
    final a = at(x, y);
    _path.lineTo(a.dx, a.dy);
  }

  void bend(double x, double y, double s, double t, double u, double v) {
    final a = at(x, y), b = at(s, t), z = at(u, v);
    _path.cubicTo(a.dx, a.dy, b.dx, b.dy, z.dx, z.dy);
  }

  void lay(Color color, [double opacityScale = 1]) {
    _path.close();
    paint
      ..shader = null
      ..color = alpha(color, opacity * opacityScale);
    c.drawPath(_path, paint);
  }

  void load() {
    _path.close();
    if (detail == Detail.light) {
      lay(p.body);
      return;
    }
    paint
      ..color = Colors.white
      ..shader = ui.Gradient.linear(
        at(.43, -1.05),
        at(.43, .88),
        [
          alpha(p.light, opacity),
          alpha(p.body, opacity),
          alpha(p.shade, opacity),
        ],
        const [0, .56, 1],
      );
    c.drawPath(_path, paint);
    paint.shader = null;
  }

  // Broken ridges of paint dragged by a nearly dry brush.
  void hair(
    double x,
    double y,
    double length,
    double lift,
    double width,
    Color color,
    double strength,
  ) {
    start(x, y);
    bend(
      x + length * .22,
      y - width,
      x + length * .64,
      y + lift - width * .52,
      x + length,
      y + lift,
    );
    bend(x + length * .62, y + lift, x + length * .18, y + width, x, y);
    lay(color, strength);
  }

  void flame(double curl, bool high) {
    // Uneven lobes, one torn outer edge and a longer, thin inner return.
    start(-.02, -.52);
    bend(.06, -.25, .02, .42, .20, .75);
    bend(.30, 1.10, .45, .98, .51, .67);
    bend(.58, .46, .71, .51, .85, .22 + curl * .51);
    bend(.98, .02 + curl, 1.01, .36 + curl, 1.09, .29 + curl);
    bend(1.02, .08 + curl, .94, -.44 + curl, .78, -.31);
    bend(.65, -.17, .62, -.69, .51, -.66);
    bend(.36, -.57, .41, -1.07, .27, -.88);
    bend(.17, -.76, .23, -.66, .09, -.72);
    bend(.06, -.76, .02, -.71, -.02, -.52);
    load();
    if (detail == Detail.light) return;
    start(.08, -.28);
    bend(.17, .61, .35, .68, .48, .35);
    bend(.58, .12, .68, .45, .87, .10 + curl * .64);
    bend(.70, .17, .72, -.09, .60, -.11);
    bend(.31, -.33, .25, .19, .08, -.28);
    lay(p.body, .74);
    start(.03, -.57);
    bend(.18, -.82, .20, .14, .40, -.27);
    bend(.51, -.52, .62, -.21, .77, -.32 + curl * .11);
    bend(.58, -.32, .62, -.65, .52, -.65);
    bend(.35, -.61, .39, -1, .27, -.82);
    bend(.16, -.63, .19, -.68, .03, -.57);
    lay(p.light, .72);
    // Detached flame tongue, alternately curling in or out.
    if (high) {
      start(.16, .53);
      bend(.27, 1.42, .51, 1.23, .67, 1.35 + curl * .75);
      bend(.53, .71 + curl * .12, .40, 1.03, .29, .45);
      lay(p.body, .94);
      hair(.22, .86, .37, .40 + curl * .29, .13, p.light, .49);
    } else {
      start(.43, -.50);
      bend(.53, -.42, .6, -1.07, .75, -.79 + curl * .26);
      bend(.63, -1.40, .56, -.88, .43, -.72);
      lay(p.light, .88);
    }
    if (detail != Detail.full) return;
    start(.014, -.57);
    bend(.12, -.67, .17, -.46, .24, -.56);
    bend(.34, -.75, .39, -.49, .46, -.54);
    bend(.33, -.66, .35, -.85, .25, -.73);
    bend(.11, -.52, .08, -.83, .014, -.57);
    lay(p.paper, .82);
    hair(.11, .23, .49, .28, .22, p.light, .26);
    hair(.19, .62, .48, -.38, .13, p.shade, .25);
    hair(.34, -.21, .47, .23 + curl * .55, .08, p.paper, .23);
    hair(.47, -.28, .47, .12 + curl * .67, .23, p.light, .45);
    hair(.11, -.57, .14, .01, .14, p.paper, .92);
  }

  // A second, much less regular stroke for the long flanks of the fire.
  // Its root is folded underneath, a small spur splits off in mid-flight.
  void tongue(double curl, bool rising) {
    final gust = (rising ? 1 : -1) * curl;
    start(.01, -.21);
    bend(.06, -.22, .13, .06, .25, -.01);
    bend(.33, -.09, .34, -.53, .48, -.41);
    bend(.56, -.39, .60, -.12, .66, -.16);
    bend(.79, -.26, .87, -.25, 1.05, -.36 + gust);
    bend(.86, -.18, .92, .54, .73, .60);
    bend(.51, .65, .59, 1.32, .37, .86 + gust * .45);
    bend(.27, .64, .20, 1.12, .12, .87);
    bend(.03, .61, .09, .13, .01, -.21);
    load();
    if (detail == Detail.light) return;
    start(-.03, .11);
    bend(.05, .46, .12, -.33, .23, -.22);
    bend(.39, -.06, .39, -1.16, .52, -.72);
    bend(.58, -.52, .62, -.72, .72, -.76 + gust * .43);
    bend(.65, -.6, .69, -.22, .58, -.22);
    bend(.42, -.22, .45, .47, .29, .26);
    bend(.18, .13, .05, .79, -.03, .11);
    lay(p.light, .91);
    start(.15, .55);
    bend(.27, .36, .25, -.2, .36, -.24);
    bend(.48, -.25, .44, .03, .56, -.11);
    bend(.42, -.07, .39, .78, .15, .55);
    lay(p.body, .57);
    start(.21, .56);
    bend(.35, 1.44, .50, .29, .68, .30);
    bend(.83, .37, .99, -.75, 1.08, -.32 + gust);
    bend(.86, -.31, .84, .83, .68, .66);
    bend(.45, .44, .50, 1.32, .21, .56);
    lay(p.body, .76);
    if (detail != Detail.full) return;
    start(.04, .04);
    bend(.04, -.35, .17, -.87, .31, -.77 + gust * .22);
    bend(.21, -.78, .17, -.42, .09, -.19);
    bend(.07, -.12, .09, .09, .04, .04);
    lay(p.body, .95);
    start(.14, .28);
    bend(.24, -.58, .27, .25, .38, -.50);
    bend(.32, .33, .23, -.22, .14, .28);
    lay(p.paper, .97);
    hair(.33, .51, .28, -.48, .41, p.light, .49);
    hair(.34, .62, .48, -.53, .10, p.light, .53);
    hair(.07, .53, .23, -.25, .31, p.shade, .24);
    hair(.53, -.01, .50, -.31 + gust, .18, p.light, .71);
    hair(.66, .62, .27, -.68, .22, p.shade, .24);
  }

  void wave(double curl, bool high) {
    final mist = p.brush == InkBrush.vapor;
    final amp = (high ? 1.0 : .54) + curl * .31;
    start(0, -.17);
    bend(.19, -.31, .24, .70, .41, .76);
    bend(.6, .81, .61, 1.44 * amp, .8, .96 * amp);
    bend(.91, .70 * amp, .85, .20, .79, .17);
    bend(.88, .47, 1, .23, 1.04, -.16 + curl);
    bend(.88, .06, .80, -.41, .63, -.50);
    bend(.39, -.57, .26, -.95, .11, -.35);
    load();
    if (detail == Detail.light) return;
    start(.07, -.24);
    bend(.19, .1, .24, .83, .44, .49);
    bend(.63, .12, .56, 1.06 * amp, .71, 1.08 * amp);
    bend(.79, 1.09 * amp, .9, .43, .78, .26);
    bend(.77, .55, .69, .55, .70, .21);
    bend(.64, -.10, .44, .13, .33, -.29);
    lay(p.light, mist ? .42 : .91);
    start(.20, -.11);
    bend(.45, .16, .51, -.98, .89, -.12 + curl * .2);
    bend(.62, -.72, .44, -.58, .20, -.11);
    lay(p.light, .66);
    if (detail != Detail.full) return;
    hair(.37, .45, .34, .61 * amp, .25, p.paper, .85);
    hair(.16, -.3, .55, .01, .18, p.paper, .5);
    hair(.28, -.48, .33, -.03, .14, p.shade, .61);
    for (int j = 0; j < 4; j++) {
      final center = at(
        .64 + j * .084,
        amp * (1.16 + .30 * sin(j * 4 + curl * 2)) + .17,
      );
      final radius = (at(.4, .1) - at(.4, 0)).distance * (.45 + .65 * seed(j));
      c.drawCircle(
        center,
        radius,
        paint..color = alpha(j.isEven ? p.paper : p.light, opacity * .88),
      );
    }
  }

  void leaf(double curl, bool high) {
    final frond = p.brush == InkBrush.feather;
    start(.01, -.43);
    bend(.24, -.42, .46, 1.38, .77, .78 + curl);
    bend(.88, .65 + curl, .93, .69 + curl, 1.09, .80 + curl);
    bend(.88, .30 + curl, .81, -.65, .53, -.64);
    bend(.28, -.66, .23, -.5, .01, -.43);
    load();
    if (detail == Detail.light) return;
    start(.075, -.45);
    bend(.37, -.40, .48, -.10, 1.04, .74 + curl);
    bend(.60, -.32, .65, -1.13, .075, -.45);
    lay(p.light, .73);
    hair(.02, -.47, .96, 1.07 + curl, .125, p.paper, .86);
    if (detail != Detail.full) return;
    final n = frond ? 6 : 3;
    for (int i = 0; i < n; i++) {
      final x = .16 + i * .51 / n;
      hair(
        x,
        -.34 + x * x,
        .24,
        .72 + curl * .4,
        frond ? .19 : .096,
        p.paper,
        .48,
      );
    }
    if (high) {
      start(.11, -.47);
      bend(.22, -.12, .33, 1.13, .52, 1.26 + curl);
      bend(.34, 1.12, .26, .88, .11, -.47);
      lay(p.light, .9);
    }
  }

  void shard(double curl, bool high) {
    final jag = p.brush == InkBrush.fork;
    start(-.02, -.13);
    end(.21, .62);
    end(.41, high ? 1 : .73);
    end(.37, .25);
    end(.74, .52 + curl);
    end(.68, .16 + curl);
    end(1.05, -.27 + curl);
    end(.55, -.49);
    end(.58, -.13);
    end(.23, -.49);
    end(.32, .08);
    load();
    if (detail == Detail.light) return;
    start(0, -.15);
    end(.36, .34);
    end(.34, .05);
    end(.75, .36 + curl);
    end(.57, -.03);
    end(.90, -.23 + curl);
    end(.54, -.27);
    end(jag ? .57 : .42, .0);
    end(.23, -.28);
    lay(jag ? p.paper : p.light, .95);
    start(.23, .61);
    end(.42, .93);
    end(.50, .37);
    end(.68, .79 + curl);
    end(.36, .35);
    lay(p.body, .80);
    if (detail != Detail.full) return;
    hair(.01, -.08, .39, .42, .12, p.paper, .88);
    hair(.65, .12, .46, -.5 + curl, .12, p.paper, .87);
    if (jag) {
      start(.42, .14);
      end(.54, 1.32);
      end(.58, 1.12);
      end(.78, 1.76 + curl);
      end(.57, .84);
      end(.54, 1.06);
      end(.46, .20);
      lay(p.light);
    } else {
      start(.34, .71);
      end(.52, -.28);
      end(.32, .04);
      lay(p.paper, .56);
      start(.55, .45);
      end(.68, .19);
      end(.48, -.07);
      lay(p.shade, .72);
    }
  }

  void sweep(double curl, bool high) {
    final fang = p.brush == InkBrush.fang;
    final steel = p.brush == InkBrush.edge;
    start(-.07, -.35);
    bend(.3, .28, .53, 1.04, .81, .39 + curl);
    if (fang) {
      end(.7, .73);
      end(.98, -.19 + curl);
    } else {
      bend(.98, .1 + curl, 1, .05 + curl, 1.13, -.83 + curl);
    }
    bend(.76, .38 + curl, .50, -1.2, -.07, -.35);
    load();
    if (detail == Detail.light) return;
    start(.01, -.29);
    bend(.39, -.45, .64, .68, 1.09, -.74 + curl);
    bend(.76, .40 + curl, .40, -1.02, .01, -.29);
    lay(p.light, .9);
    hair(.12, -.37, .78, .08 + curl, .13, p.paper, .82);
    if (detail != Detail.full) return;
    hair(.05, .46, .64, .38 + curl, .26, p.body, .8);
    hair(.32, .67, .59, -.34 + curl, .087, p.light, .94);
    if (steel || fang || high) {
      hair(.20, -.88, .78, .52 + curl, steel ? .12 : .23, p.light, .76);
      hair(.59, -.55, .47, .04 + curl, .12, p.paper, .9);
    }
  }

  void run(double curl, bool high, {bool long = false}) {
    switch (p.brush) {
      case InkBrush.fire:
        if (long) {
          tongue(curl, high);
        } else {
          flame(curl, high);
        }
      case InkBrush.swell || InkBrush.vapor || InkBrush.vein:
        wave(curl, high);
      case InkBrush.facet || InkBrush.fork:
        shard(curl, high);
      case InkBrush.leaf || InkBrush.feather:
        leaf(curl, high);
      default:
        sweep(curl, high);
    }
  }
}

// One 96 × 96 greyscale paper tile for close-ups. The noise is stationary
// inside the brush rather than regenerated every frame. Never touches an
// image from the campaign, and never allocates a layer the size of the stage.
ui.ImageShader _tooth() {
  const size = 96;
  final record = ui.PictureRecorder();
  final canvas = Canvas(record);
  final brush = Paint()..strokeWidth = 1;
  for (int k = 0; k < 8; k++) {
    final big = k >= 6;
    final n = big ? 126 : 1200;
    final points = Float32List(n * 2);
    for (int j = 0; j < n; j++) {
      final id = (k * 1203 + j) * 2;
      points[2 * j] = seed(id) * size;
      points[2 * j + 1] = seed(id + 1) * size;
    }
    brush
      ..color = alpha(
        k.isEven ? const Color(0xff621d0b) : const Color(0xfffff1cf),
        big ? .023 : .045,
      )
      ..strokeWidth = big ? 3.5 : 1.04;
    canvas.drawRawPoints(ui.PointMode.points, points, brush);
  }
  final picture = record.endRecording();
  final image = picture.toImageSync(size, size);
  picture.dispose();
  final shader = ui.ImageShader(
    image,
    TileMode.repeated,
    TileMode.repeated,
    Matrix4.diagonal3Values(.007, .007, 1).storage,
    filterQuality: FilterQuality.low,
  );
  image.dispose();
  return shader;
}

final ui.ImageShader _grain = _tooth();
