import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

class _PosteaRecordingCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

const _start = [
  Point<double>(31.25, 21.9),
  Point<double>(38, 21.9),
  Point<double>(38, 21.48),
  Point<double>(42.1, 21.48),
  Point<double>(44.65, 27),
];

LiteRun _scene({
  int seed = 72241,
  bool coop = false,
  bool unlocked = true,
  LiteBiome biome = LiteBiome.postea,
  LiteWeapon weapon = LiteWeapon.arco,
}) {
  final run =
      LiteRun(
          seed: seed,
          biome: biome,
          hero: LiteHero.evasore,
          weapon: weapon,
          explorationRoutes: true,
          suspendedRoutes: true,
          playerCount: coop ? 2 : 1,
        )
        ..shield = 100000
        ..stageClear = true
        ..enemies.clear()
        ..projectiles.clear();
  if (unlocked) {
    run.achievements.add(LitePosteaOrganization.megaPolloDefeatKey);
  }
  if (coop) {
    expect(
      run.addCoopFighter('ospite', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    run.coopFighters.single.shield = 100000;
  }
  return run;
}

LiteRun _reload(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

Point<double> _wing(LiteRun run, LiteMapSector sector) => run
    .explorationLandmarks
    .firstWhere((item) => run.floorSectorAt(item.position) == sector)
    .position;

List<Point<double>> _court(LiteRun run, {bool south = false}) {
  final variant = (run.seed ^ (run.seed >> 4) ^ (run.stage * 139)) & 3;
  final changed = variant >= 2;
  final x = south ? (changed ? 96.58 : 96.0) : (changed ? 94.9 : 93.25);
  final y = south ? (changed ? 44.78 : 46.72) : (changed ? 12.03 : 9.75);
  return [
    ..._start,
    if (south) ...[
      const Point(47.66, 33.8),
      const Point(47.66, 42.15),
      const Point(61.7, 42.15),
      _wing(run, LiteMapSector.alaBassa),
      Point(79.3, y),
      Point(x, y),
      Point(x, 33.62),
    ] else ...[
      const Point(47.66, 19.8),
      const Point(47.66, 12.4),
      const Point(61.5, 12.4),
      _wing(run, LiteMapSector.alaAlta),
      Point(77.8, y),
      Point(x, y),
      Point(x, 20.25),
    ],
    _wing(run, LiteMapSector.corteEst),
    run.posteaOrganizationEntrance!,
  ];
}

void _walk(
  LiteRun run,
  Iterable<Point<double>> points, {
  LiteCoopFighter? guest,
}) {
  for (final target in points) {
    for (
      var tick = 0;
      tick < 650 && (guest?.position ?? run.position).distanceTo(target) > .105;
      tick++
    ) {
      for (final enemy in run.enemies) {
        enemy.stunned = 100;
      }
      final move = target - (guest?.position ?? run.position);
      if (guest != null) {
        expect(
          run.setCoopControls(
            guest.account,
            move * (1 / move.magnitude),
            target,
            attack: false,
            slow: true,
          ),
          isTrue,
        );
        run.step(.022);
      } else {
        run.step(.022, move: move, walk: true);
      }
    }
    expect(
      (guest?.position ?? run.position).distanceTo(target),
      lessThanOrEqualTo(.105),
      reason:
          'Seed ${run.seed}, punto $target, da ${guest?.position ?? run.position}',
    );
  }
}

void _guestIdle(LiteRun run, LiteCoopFighter guest) {
  expect(
    run.setCoopControls(
      guest.account,
      const Point(0, 0),
      guest.position,
      attack: false,
    ),
    isTrue,
  );
}

LitePosteaTerminal _terminal(
  LiteRun run,
  LitePosteaOrganizationAction action,
) => run.posteaOrganizationTerminals.singleWhere(
  (term) => term.action == action,
);

void _retireGuardFixture(LiteRun run, LiteEnemyKind kind) {
  for (final enemy in run.enemies.where((enemy) => enemy.kind == kind)) {
    enemy.hp = 0;
  }
}

bool _supported(LiteRun run, Point<double> at) =>
    run.floorSectorAt(at) != null &&
    Iterable.generate(8, (index) => index * pi / 4).every(
      (angle) =>
          run.floorSectorAt(at + Point(cos(angle), sin(angle)) * .42) != null,
    );

void main() {
  testWidgets('Postea props draw a hatch and distinguish all terminal states', (
    tester,
  ) async {
    final run = _scene();
    run.position = run.posteaOrganizationEntrance!;
    expect(run.interactPosteaOrganization(), isTrue);
    final archive = run.posteaOrganizationTerminals.first;
    expect(run.posteaOrganizationDoorMarkers, isNotEmpty);

    Future<Set<int>> colors() async {
      await tester.pumpWidget(MaterialApp(home: OculumLiteArena(run: run, wholeArena: true)));
      await tester.runAsync(() => precacheImage(
        OculumLiteArena.posteaMonsters,
        tester.element(find.byType(OculumLiteArena)),
      ));
      await tester.pump();
      final painter = tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byType(OculumLiteArena),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter!;
      final canvas = _PosteaRecordingCanvas();
      painter.paint(canvas, const Size(1280, 720));
      return {
        for (final call in canvas.invocations)
            if (call.invocation.memberName == #drawPath ||
                call.invocation.memberName == #drawRRect)
              (call.invocation.positionalArguments[1] as Paint).color.toARGB32(),
      };
    }

    run.position = archive.position;
    expect(archive.guarded, isTrue);
    expect(
      await colors(),
      containsAll([0xffa7856d, 0xffcb7b83]),
    );
    _retireGuardFixture(run, LiteEnemyKind.guardiaMinorePostea);
    expect(await colors(), contains(0xffbe91b7));
    expect(run.interactPosteaOrganization(), isTrue);
    expect(await colors(), contains(0xff83cbb5));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final (kind, gap, cue, shotsExpected) in [
    (LiteEnemyKind.guardiaMinorePostea, 1.6, 'Raffica', 6),
    (LiteEnemyKind.guardiaElitePostea, 1.6, 'Calcio del fucile', 0),
    (LiteEnemyKind.guardiaElitePostea, 2.3, 'Ventaglio', 5),
  ]) {
    test('Postea Clash only cancels matching melee attacks ($cue)', () {
      final run = _scene(weapon: LiteWeapon.spadaScudo);
      run.position = run.posteaOrganizationEntrance!;
      expect(run.interactPosteaOrganization(), isTrue);
      final elite = kind == LiteEnemyKind.guardiaElitePostea;
      final guard = run.enemies.firstWhere((foe) => foe.kind == kind);
      run.enemies.retainWhere((foe) => foe == guard);
      guard
        ..position = elite ? const Point(170, 38.2) : const Point(157.85, 15.45)
        ..cooldown = 0;
      run.position = guard.position - Point(gap, 0);
      for (
        var frame = 0;
        frame < 200 && (guard.windup > .095 || guard.windup == 0);
        frame++
      ) {
        run.advanceFrame(1 / 120);
      }
      expect(guard.windup, inExclusiveRange(0, .096));
      expect(run.posteaGuardWarning(guard)?.label, cue);
      expect(run.attack(guard.position), isTrue);
      expect(
        guard.clashRemaining,
        shotsExpected == 0 ? LiteRun.clashDashDuration : 0,
      );

      final resumed = _reload(run);
      final restored = resumed.enemies.singleWhere((foe) => foe.id == guard.id);
      for (final (world, enemy) in [(run, guard), (resumed, restored)]) {
        var shots = 0;
        var kicks = 0;
        for (var frame = 0; frame < 80; frame++) {
          world.advanceFrame(1 / 120);
          shots += world.projectiles
              .where((shot) => shot.fromEnemy && shot.sourceCloneId == enemy.id)
              .length;
          world.projectiles.clear();
          if (world.posteaGuardKicking(enemy) && enemy.strikePose > 0) kicks++;
        }
        expect(enemy.clashRemaining, 0);
        expect(kicks, 0);
        expect(shots, shotsExpected);
      }
    });
  }

  const archive = LitePosteaOrganizationAction.archive;
  const pressure = LitePosteaOrganizationAction.pressure;

  test('entrance belongs to unlocked and cleared Postea floors', () {
    final locked = _scene(unlocked: false);
    expect(locked.posteaOrganizationEntrance, isNull);
    expect(locked.posteaOrganizationTerminals, isEmpty);
    expect(locked.width, 132);
    expect(locked.floorSectorAt(const Point(150.2, 27)), isNull);
    final wrongBiome = _scene(biome: LiteBiome.campo);
    expect(wrongBiome.posteaOrganizationEntrance, isNull);
    final eligible = _scene();
    final entrance = eligible.posteaOrganizationEntrance!;
    expect(_supported(eligible, entrance), isTrue);
    eligible
      ..position = entrance
      ..stageClear = false;
    expect(eligible.interactPosteaOrganization(), isFalse);
    eligible.stageClear = true;
    expect(eligible.interact(), isTrue);
    expect(eligible.inPosteaOrganization(), isTrue);
    expect(eligible.width, 201);
  });

  test('a blocked return uses a second safe court landing', () {
    final run = _scene();
    run.position = run.posteaOrganizationEntrance!;
    expect(run.interactPosteaOrganization(), isTrue);
    _walk(run, const [Point(147.6, 27)]);
    final newCover = LiteObstacle(106.4, 27.9, 4.8, 3.8, fixedMap: true);
    run.obstacles.add(newCover);
    expect(run.interactPosteaOrganization(), isTrue);
    expect(run.position, const Point(105.0, 29.8));
    expect(_supported(run, run.position), isTrue);
    expect(run.inPosteaOrganization(), isFalse);
  });

  test('seed 72241 walks both laboratories and opens the actual gate', () {
    var run = _scene();
    _walk(run, _court(run));
    final outerStage = run.stage;
    final wallet = run.obser;
    expect(run.interact(), isTrue);
    expect(run.inPosteaOrganization(), isTrue);
    expect(run.posteaOrganizationGateOpen, isFalse);
    expect(run.posteaOrganizationBossSite, isNull);
    expect(run.floorSectorAt(const Point(137, 27)), isNull);
    final north = _terminal(run, archive);
    final south = _terminal(run, pressure);
    expect(_supported(run, north.position), isTrue);
    expect(_supported(run, south.position), isTrue);

    _walk(run, [
      const Point(160.55, 27),
      const Point(160.55, 17.6),
      north.position,
    ]);
    expect(run.interactPosteaOrganization(), isFalse);
    expect(_terminal(run, archive).guarded, isTrue);
    _retireGuardFixture(run, LiteEnemyKind.guardiaMinorePostea);
    expect(run.interactPosteaOrganization(), isTrue);
    expect(run.interactPosteaOrganization(), isFalse);
    run = _reload(run);
    expect(run.inPosteaOrganization(), isTrue);
    expect(_terminal(run, archive).active, isTrue);
    expect(_terminal(run, pressure).active, isFalse);
    expect(run.posteaOrganizationGateOpen, isFalse);

    _walk(run, [
      const Point(160.55, 17.6),
      const Point(160.55, 27),
      const Point(179.4, 27),
    ]);
    for (var i = 0; i < 80; i++) {
      run.step(.02, move: const Point(1, 0));
    }
    expect(run.position.x, lessThan(180.5));
    expect(run.dash(const Point(190, 27)), isTrue);
    for (var i = 0; i < 35; i++) {
      run.step(.02);
    }
    expect(run.position.x, lessThan(180.5));
    expect(run.floorSectorAt(const Point(181.3, 24.7)), isNull);
    expect(run.floorSectorAt(const Point(181.3, 29.1)), isNull);

    _walk(run, [
      const Point(170.2, 27),
      const Point(170.2, 36),
      south.position,
    ]);
    expect(run.interactPosteaOrganization(), isFalse);
    _retireGuardFixture(run, LiteEnemyKind.guardiaElitePostea);
    expect(run.interactPosteaOrganization(), isTrue);
    expect(run.posteaOrganizationGateOpen, isTrue);
    final boss = run.posteaOrganizationBossSite!;
    expect(_supported(run, boss), isTrue);
    run = _reload(run);
    _walk(run, [
      const Point(170.2, 36),
      const Point(170.2, 27),
      const Point(187, 27),
      boss,
      const Point(196, 30.75),
    ]);
    expect(run.interactPosteaOrganization(), isTrue);
    expect(run.inPosteaOrganization(), isFalse);
    expect(run.floorSectorAt(run.position), LiteMapSector.corteEst);
    expect(run.stage, outerStage);
    expect(run.obser, wallet);
  });

  test(
    'seed 72242 guest enters alone, uses pressure first, leaves and returns',
    () {
      var run = _scene(seed: 72242, coop: true);
      final host = run.position;
      var guest = run.coopFighters.single;
      run.clones.add(
        LiteClone(
          guest.position,
          80,
          LiteWeapon.guanti,
          ownerId: guest.id,
          companion: LiteCompanion.armadilloCompagno,
          id: 7001,
        ),
      );
      _walk(run, _court(run, south: true), guest: guest);
      _guestIdle(run, guest);
      expect(run.interactPosteaOrganization(guest), isTrue);
      expect(run.position, host);
      expect(run.inPosteaOrganization(guest), isTrue);
      expect(run.inPosteaOrganization(), isFalse);
      expect(run.clones.single.position.x, greaterThan(144));
      final south = _terminal(run, pressure);
      expect(south.position.x, 169.85);
      _walk(run, [
        const Point(170.2, 27),
        const Point(170.2, 36),
        south.position,
      ], guest: guest);
      _retireGuardFixture(run, LiteEnemyKind.guardiaElitePostea);
      _guestIdle(run, guest);
      expect(run.interactPosteaOrganization(guest), isTrue);
      expect(run.posteaOrganizationGateOpen, isFalse);
      _walk(run, [
        const Point(170.2, 36),
        const Point(170.2, 27),
        const Point(147.6, 27),
      ], guest: guest);
      _guestIdle(run, guest);
      expect(run.interactPosteaOrganization(guest), isTrue);
      expect(run.inPosteaOrganization(guest), isFalse);
      run = _reload(run);
      guest = run.coopFighters.single;
      _walk(run, [run.posteaOrganizationEntrance!], guest: guest);
      _guestIdle(run, guest);
      expect(run.interactPosteaOrganization(guest), isTrue);
      expect(_terminal(run, pressure).active, isTrue);
      expect(_terminal(run, archive).active, isFalse);
      _walk(run, [
        const Point(160.55, 27),
        const Point(160.55, 17.6),
        _terminal(run, archive).position,
      ], guest: guest);
      _retireGuardFixture(run, LiteEnemyKind.guardiaMinorePostea);
      _guestIdle(run, guest);
      expect(run.interactPosteaOrganization(guest), isTrue);
      expect(run.posteaOrganizationGateOpen, isTrue);
      expect(run.position, host);
    },
  );
}
