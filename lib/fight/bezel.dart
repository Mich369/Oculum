import 'dart:math' show max;
import 'package:flutter/material.dart';
import 'field_ink.dart';

/// Point-up hexagon. The bore matches the portrait's existing radial inset.
/// All metalwork stays in the annulus, including the highlights at the tips.
class TokenBezel extends CustomPainter {
  const TokenBezel(this.team, {this.ink});

  final InkRamp? ink;

  final Color team;

  static const _corners = <Offset>[
    Offset(0, -1),
    Offset(.8660254037844386, -.5),
    Offset(.8660254037844386, .5),
    Offset(0, 1),
    Offset(-.8660254037844386, .5),
    Offset(-.8660254037844386, -.5),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide * .5;
    if (r <= 2) return;
    final center = size.center(Offset.zero);
    final width = max(2.0, r * (ink == null ? .07 : .098));
    final brush = Paint();
    final black = Colors.black.withValues(alpha: team.a);
    final white = Colors.white.withValues(alpha: team.a);
    Color shade(double value) => Color.lerp(team, black, value)!;
    Color light(double value) => Color.lerp(team, white, value)!;
    void paint(Path shape, Color color) {
      canvas.drawPath(shape, brush..color = color);
    }

    List<Offset> edge(double depth) => [
      for (final v in _corners) center + v * (r - depth * width),
    ];
    Path band(double outer, double inner) => Path()
      ..fillType = PathFillType.evenOdd
      ..addPolygon(edge(outer), true)
      ..addPolygon(edge(inner), true);

    // Keep an unmodified team-colour stripe even on 12-pixel turn icons.
    final small = r < 23;
    paint(band(0, 1), shade(.83));
    final stripe = band(small ? .17 : .14, small ? .94 : .88);
    if (ink == null) {
      paint(stripe, team);
    } else {
      canvas.drawPath(
        stripe,
        Paint()
          ..shader = ink!.gradient(edge: true).createShader(Offset.zero & size),
      );
    }
    if (r < 10) return;

    final cuts = Path(), glints = Path(), bevel = Path(), inlay = Path();
    final lights = Path(), sockets = Path();
    for (var i = 0; i < 6; i++) {
      final a = _corners[i], b = _corners[(i + 1) % 6];
      // Depth runs radially inwards, along runs clockwise along the edge.
      Offset point(double along, double depth) =>
          center + (a + (b - a) * along) * (r - width * depth);
      final lit = i == 0 || i >= 4;
      if (small) {
        if (lit) {
          glints.addPolygon([
            point(.04, .18),
            point(.83, .18),
            point(.55, .46),
            point(.1, .53),
          ], true);
        }
        continue;
      }

      // Each facet is cut at a different point. The dark return on the
      // lower half catches light on the inner bevel rather than the lip.
      final split = const [.65, .34, .57, .41, .68, .47][i];
      bevel.addPolygon([
        point(0, lit ? .16 : .86),
        point(1, lit ? .16 : .86),
        point(split, lit ? .41 : .57),
      ], true);
      cuts.addPolygon([
        point(0, lit ? .87 : .14),
        point(1, lit ? .87 : .14),
        point(1, lit ? .62 : .32),
        point(split, lit ? .73 : .44),
      ], true);
      final d = lit ? .19 : .79;
      final step = lit ? .17 : -.16;
      for (final segment in [(.09, split - .07), (split + .03, .92)]) {
        glints.addPolygon([
          point(segment.$1, d),
          point(segment.$2, d),
          point(segment.$2 - .08, d + step),
        ], true);
      }
      if (r < 43) continue;

      // A tiny chased lozenge with short opposing cuts on each side.
      inlay.addPolygon([
        point(.416, .51),
        point(.50, .26),
        point(.584, .51),
        point(.50, .76),
      ], true);
      lights.addPolygon([
        point(.461, .51),
        point(.50, .40),
        point(.539, .51),
        point(.50, .62),
      ], true);
      if (r >= 68) {
        for (final side in [-1.0, 1.0]) {
          inlay.addPolygon([
            point(.5 + side * .11, .45),
            point(.5 + side * .32, .51),
            point(.5 + side * .13, .59),
          ], true);
        }
      }

      final radial = a * width, tangent = Offset(-a.dy, a.dx) * width;
      final jewel = point(0, .51);
      sockets.addPolygon([
        jewel + radial * .44,
        jewel + tangent * .60,
        jewel - radial * .44,
        jewel - tangent * .60,
      ], true);
      lights.addPolygon([
        jewel + radial * .33,
        jewel + tangent * .38,
        jewel - radial * .33,
        jewel - tangent * .38,
      ], true);
    }
    if (!small) {
      paint(
        cuts,
        ink == null ? shade(.44) : Colors.black.withValues(alpha: .39),
      );
      paint(bevel, ink == null ? light(.35) : const Color(0x5cffffff));
    }
    paint(glints, light(.81));
    if (r >= 43) {
      paint(inlay, shade(.71));
      paint(sockets, shade(.87));
      paint(lights, light(.9));
    }
  }

  @override
  bool shouldRepaint(TokenBezel oldDelegate) =>
      oldDelegate.team != team || oldDelegate.ink != ink;
}
