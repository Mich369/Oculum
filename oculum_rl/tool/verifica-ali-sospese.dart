import 'dart:math';

import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'misura-superficie.dart' show unionArea;

const fork = Point<double>(44.65, 27);
const atriumRoute = [
  Point<double>(31.25, 21.9),
  Point<double>(38, 21.9),
  Point<double>(38, 21.48),
  Point<double>(42.1, 21.48),
  fork,
];

LiteRun openRun(
  int seed, [
  LiteBiome biome = LiteBiome.dungeon,
  int players = 1,
]) => LiteRun(
  seed: seed,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.arco,
  biome: biome,
  explorationRoutes: true,
  suspendedRoutes: true,
  playerCount: players,
)..shield = 100000;

Point<double> endOf(LiteRun run, LiteMapSector sector) => run
    .explorationLandmarks
    .where((site) => run.floorSectorAt(site.position) == sector)
    .single
    .position;

void ensure(bool predicate, Object error) {
  if (!predicate) throw StateError(error.toString());
}

void march(
  LiteRun run,
  List<Point<double>> points, {
  LiteCoopFighter? guest,
  bool avoidCombat = false,
}) {
  final account = guest?.account;
  for (final target in points) {
    var tries = 0;
    for (; tries < 500; tries++) {
      final at = guest?.position ?? run.position;
      final delta = target - at;
      if (delta.magnitude < .105) break;
      if (avoidCombat) {
        for (final enemy in run.enemies) enemy.stunned = 200;
      }
      if (guest == null) {
        run.step(.02, move: delta, walk: true);
      } else {
        ensure(
          run.setCoopControls(
            account!,
            delta * (1 / delta.magnitude),
            target,
            attack: false,
            slow: true,
          ),
          'ospite respinto',
        );
        run.step(.02);
      }
    }
    ensure(
      tries < 500,
      'seme ${run.seed}: impossibile raggiungere $target da ${guest?.position ?? run.position}',
    );
  }
}

List<Point<double>> upperRoute(LiteRun run) {
  final changed = ((run.seed ^ (run.seed >> 4) ^ (run.stage * 139)) & 3) >= 2;
  final y = changed ? 12.03 : 9.75;
  final x = changed ? 94.9 : 93.25;
  return [
    const Point(47.66, 19.8),
    const Point(47.66, 12.4),
    const Point(61.5, 12.4),
    endOf(run, LiteMapSector.alaAlta),
    Point(77.8, y),
    Point(x, y),
    Point(x, 20.25),
    endOf(run, LiteMapSector.corteEst),
  ];
}

List<Point<double>> lowerRoute(LiteRun run) {
  final changed = ((run.seed ^ (run.seed >> 4) ^ (run.stage * 139)) & 3) >= 2;
  final y = changed ? 44.78 : 46.72;
  final x = changed ? 96.58 : 96.0;
  return [
    const Point(47.66, 33.8),
    const Point(47.66, 42.15),
    const Point(61.7, 42.15),
    endOf(run, LiteMapSector.alaBassa),
    Point(79.3, y),
    Point(x, y),
    Point(x, 33.62),
    endOf(run, LiteMapSector.corteEst),
  ];
}

void main() {
  final ratios = <double>[];
  final varied = <String>{};
  var quietNorthern = 0;
  for (final biome in LiteBiome.values) {
    for (var seed = 186; seed < 210; seed++) {
      final run = openRun(seed, biome);
      final before = LiteRun.fromJson(run.toJson()..remove('floorWings'));
      final rough =
          unionArea(run.suspendedPlatforms) /
          unionArea(before.suspendedPlatforms);
      ratios.add(rough);
      ensure(rough >= 1.95 && rough < 2.28, '$biome/$seed ratio $rough');
      ensure(run.width == 132 && before.width == 84, 'larghezza replay');
      ensure(run.portalPosition == before.portalPosition, 'portale mosso');
      ensure(
        run.position == before.position &&
            run.inExplorationAtrium(run.position),
        'spawn mosso',
      );
      ensure(
        run.enemies.every((e) => !run.isFloorWingEnemy(e)),
        'spawn sull’atrio',
      );
      // The attached secret chamber can occupy (105, 5) on seed 200.
      ensure(
        run.floorSectorAt(const Point(105, 1)) == null,
        '$biome/$seed: il vuoto è calpestabile',
      );
      if (seed < 190) {
        march(run, [...atriumRoute, ...upperRoute(run)], avoidCombat: true);
        ensure(
          run.hasMapped(LiteMapSector.alaAlta) &&
              run.hasMapped(LiteMapSector.corteEst),
          'scoperta nord e corte su $biome',
        );
        final fresh = openRun(seed, biome);
        march(fresh, [...atriumRoute, ...lowerRoute(fresh)], avoidCombat: true);
        ensure(
          fresh.hasMapped(LiteMapSector.alaBassa) &&
              fresh.hasMapped(LiteMapSector.corteEst),
          'scoperta sud e corte su $biome',
        );
      }
      if (biome == LiteBiome.foresta) {
        run.position = endOf(run, LiteMapSector.alaAlta);
        run.step(.02);
        final residents =
            run.enemies
                .where(
                  (e) =>
                      run.isFloorWingEnemy(e) &&
                      e.position.distanceTo(run.position) < 6,
                )
                .map((e) => run.secretEnemyId(e) ?? e.kind.name)
                .toList()
              ..sort();
        if (residents.isEmpty) quietNorthern++;
        varied.add(residents.join(','));
      }
    }
  }
  final pair = openRun(251, LiteBiome.postea, 2);
  ensure(
    pair.addCoopFighter('guest', 'Ospite', LiteHero.ashley, LiteWeapon.guanti),
    'impossibile aggiungere ospite',
  );
  final guest = pair.coopFighter('guest')!;
  final hostPoint = pair.position;
  march(
    pair,
    [...atriumRoute, ...upperRoute(pair)],
    guest: guest,
    avoidCombat: true,
  );
  final localResidents = pair.enemies
      .where(pair.isFloorWingEnemy)
      .map((m) => m.id)
      .toSet();
  ensure(localResidents.isNotEmpty, 'visita ospite non ha attivato la corte');
  ensure(
    pair.inExplorationAtrium(hostPoint) && pair.position == hostPoint,
    'la visita ospite ha spostato l’host',
  );
  final other = LiteRun.fromJson(pair.toJson(includeEffects: true));
  final originalGeometry = pair.suspendedPlatforms;
  final restoredGeometry = other.suspendedPlatforms;
  ensure(
    originalGeometry.length == restoredGeometry.length &&
        originalGeometry.indexed.every((entry) {
          final (index, before) = entry;
          final after = restoredGeometry[index];
          return before.sector == after.sector &&
              before.left == after.left &&
              before.top == after.top &&
              before.right == after.right &&
              before.bottom == after.bottom &&
              before.bridge == after.bridge;
        }),
    'geometria diversa al ripristino',
  );
  ensure(
    other.coopFighter('guest')?.position == guest.position,
    'ospite spostato al restore',
  );
  ensure(other.hasMapped(LiteMapSector.corteEst), 'mappa ospite non condivisa');
  final repResidents = other.enemies
      .where(other.isFloorWingEnemy)
      .map((m) => m.id)
      .toSet();
  ensure(
    repResidents.length == localResidents.length &&
        repResidents.containsAll(localResidents),
    'ID incontri divergenti al checkpoint',
  );
  other.enemies.removeWhere(other.isFloorWingEnemy);
  for (var i = 0; i < 5; i++) other.step(.03);
  ensure(
    other.enemies.where(other.isFloorWingEnemy).isEmpty,
    'un incontro sconfitto è stato rigenerato',
  );
  ensure(
    quietNorthern > 0 && varied.length >= 3,
    'incontri fissi $varied, quiete $quietNorthern',
  );
  ratios.sort();
  print(
    '144 coppie geometria nuova/precedente, area ${ratios.first.toStringAsFixed(3)}–${ratios.last.toStringAsFixed(3)}× e ${ratios[72].toStringAsFixed(3)}× mediana',
  );
  print(
    '48 camminate integrate su due bivi, 6 biomi × 4 seed/copertura varianti',
  );
  print(
    'Quiete della foresta: $quietNorthern/24 ala alta; ${varied.length} combinazioni campionate.',
  );
  print(
    'Host conserva l’atrio, ospite attiva la corte; posizioni, IDs e mappa condivisi in checkpoint.',
  );
}
