import 'package:oculum_rl/game/oculum_lite_run.dart';

double unionArea(List<LiteFloorPlatform> tiles) {
  final xs = tiles.expand((p) => [p.left, p.right]).toSet().toList()..sort();
  var area = 0.0;
  for (var i = 1; i < xs.length; i++) {
    final x = (xs[i - 1] + xs[i]) / 2;
    final spans = [
      for (final p in tiles)
        if (x >= p.left && x < p.right) (p.top, p.bottom),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    var length = 0.0, end = 0.0;
    for (final (top, bottom) in spans) {
      if (bottom > end) {
        length += bottom - (top > end ? top : end);
        end = bottom;
      }
    }
    area += (xs[i] - xs[i - 1]) * length;
  }
  return area;
}

void main() {
  for (final biome in LiteBiome.values) {
    final measured = <double>[];
    for (var seed = 186; seed < 210; seed++) {
      final run = LiteRun(
        seed: seed,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        biome: biome,
        explorationRoutes: true,
        suspendedRoutes: true,
      );
      measured.add(unionArea(run.suspendedPlatforms));
    }
    measured.sort();
    print(
      '${biome.name}: ${measured.first.toStringAsFixed(1)}–${measured.last.toStringAsFixed(1)} m²',
    );
  }
}
