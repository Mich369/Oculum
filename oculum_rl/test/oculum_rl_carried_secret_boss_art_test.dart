import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const _queen = 'habitat_affogato_regina_degli_abissi_respirabili';
const _queenArt = AssetImage(
  'assets/oculum/lite/secret/regina-abissi-respirabili.webp',
);

class _QueenBundle extends CachingAssetBundle {
  _QueenBundle({this.offlineArchon = false});

  final bool offlineArchon;
  final requested = Completer<void>();
  int queenRequests = 0;

  @override
  Future<ByteData> load(String key) {
    if (offlineArchon && key == OculumLiteArena.archonArt.assetName) {
      return Future.error(StateError('Arconte asset unavailable in this test'));
    }
    if (key == _queenArt.assetName && queenRequests++ == 0) {
      requested.complete();
    }
    return rootBundle.load(key);
  }
}

class _ArenaCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

LiteRun _atQueensFloor() {
  final initial = LiteRun(
    seed: 251,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.guanti,
    playerCount: 2,
    difficulty: LiteDifficulty.difficile,
  );
  expect(
    initial.addCoopFighter(
      'guest',
      'Ospite',
      LiteHero.evasore,
      LiteWeapon.guanti,
    ),
    isTrue,
  );
  final run = LiteRun.fromJson({
    ...initial.toJson(),
    'stage': LiteRun.finalStage,
    'thirdRoom': LiteThirdAct.rooms.length,
    'thirdRoute': 2,
    'stageClear': true,
    'victorious': true,
    'achievements': ['campagna-completata', 'atto-iii-completato'],
  });
  expect(run.enterSecretAct(), isTrue);
  while (run.secretDepth < 9) {
    for (final _ in run.secretFloor!.waves) {
      for (final enemy in run.enemies) {
        enemy.hp = 0;
      }
      run.step(1 / 60);
    }
    expect(run.stageClear, isTrue, reason: 'setup plane ${run.secretDepth}');
    run.position = run.portalPosition;
    expect(run.advance(), isTrue);
  }
  return run;
}

LiteRun _possessQueen(LiteRun floor) {
  final run = LiteRun.fromJson({
    ...floor.toJson(),
    'hp': 0,
    'ghosts': [
      [0, 0, 0, 0, 0, 0, 0, false, 7],
    ],
  });
  final queen = run.enemies.single;
  expect(run.secretEnemyId(queen), _queen);
  run.restoreProfileGhostVictories([
    '$_queen:${run.threatRankFor(queen).name}',
  ]);
  queen
    ..hp = queen.maxHp * .20
    ..cooldown = 30
    ..stunned = 30;
  run.position = queen.position;
  expect(run.tapGhostPossession(), isTrue);
  for (var tap = 1; tap < LiteGhostPossession.requiredTapCount; tap++) {
    for (var step = 0; step < 12; step++) {
      run.step(.03);
    }
    expect(run.tapGhostPossession(), isTrue);
  }
  expect(run.ghostPossessionStatus()?.controlling, isTrue);
  expect(run.isGhostPossessedBody(queen), isTrue);
  return run;
}

Future<void> _mount(WidgetTester tester, LiteRun run, _QueenBundle bundle) =>
    tester.pumpWidget(
      DefaultAssetBundle(
        bundle: bundle,
        child: MaterialApp(home: OculumLiteArena(run: run)),
      ),
    );

Future<ImageInfo> _resolvedArenaAtlas(
  WidgetTester tester,
  _QueenBundle bundle,
) async {
  final config = createLocalImageConfiguration(
    tester.element(find.byType(OculumLiteArena)),
  );
  // Wait for the arena itself to request the atlas before observing the image.
  // The test's listener must not populate the cache on the arena's behalf.
  for (
    var attempt = 0;
    attempt < 50 && !bundle.requested.isCompleted;
    attempt++
  ) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(bundle.queenRequests, 1);
  final image = await tester.runAsync(() async {
    final stream = _queenArt.resolve(config);
    final delivered = Completer<ImageInfo>();
    final listener = ImageStreamListener(
      (frame, _) => delivered.complete(frame),
      onError: (error, stack) => delivered.completeError(error, stack),
    );
    stream.addListener(listener);
    try {
      return await delivered.future.timeout(const Duration(seconds: 5));
    } finally {
      stream.removeListener(listener);
    }
  });
  await tester.pumpAndSettle();
  return image!;
}

void _expectQueenPainted(WidgetTester tester, ImageInfo atlas) {
  final painter = tester
      .widget<CustomPaint>(
        find.descendant(
          of: find.byType(OculumLiteArena),
          matching: find.byType(CustomPaint),
        ),
      )
      .painter!;
  final canvas = _ArenaCanvas();
  painter.paint(canvas, const Size(800, 600));
  expect(
    canvas.invocations.any((call) {
      final invocation = call.invocation;
      if (invocation.memberName != #drawImageRect) return false;
      final args = invocation.positionalArguments;
      return (args[0] as ui.Image).isCloneOf(atlas.image) &&
          (args[1] as Rect).size == const Size(256, 256);
    }),
    isTrue,
    reason: 'the possessed Queen must paint a cell from her own atlas',
  );
}

void main() {
  testWidgets(
    'a possessed secret boss keeps its atlas across floors and reload',
    (tester) async {
      final run = _possessQueen(_atQueensFloor());
      final initialBundle = _QueenBundle();
      await _mount(tester, run, initialBundle);
      final initialAtlas = await _resolvedArenaAtlas(tester, initialBundle);
      addTearDown(initialAtlas.dispose);
      _expectQueenPainted(tester, initialAtlas);

      run.step(1 / 60);
      expect(run.stageClear, isTrue);
      run.position = run.portalPosition;
      expect(run.advance(), isTrue);
      run.step(1 / 60);
      expect(run.secretDepth, 10);
      expect(
        run.secretFloor!.waves.expand((wave) => wave),
        isNot(contains(_queen)),
      );
      final carried = run.visibleFightBodies.singleWhere(
        run.isGhostPossessedBody,
      );
      expect(run.secretEnemyId(carried), _queen);
      await _mount(tester, run, initialBundle);
      await tester.pumpAndSettle();
      _expectQueenPainted(tester, initialAtlas);
      expect(initialBundle.queenRequests, 1);

      await tester.pumpWidget(const SizedBox());
      final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
      expect(restored.ghostPossessionStatus()?.controlling, isTrue);
      expect(restored.secretDepth, 10);
      final freshBundle = _QueenBundle(offlineArchon: true);
      await _mount(tester, restored, freshBundle);
      final freshAtlas = await _resolvedArenaAtlas(tester, freshBundle);
      addTearDown(freshAtlas.dispose);
      _expectQueenPainted(tester, freshAtlas);
      expect(find.text('Immagine dell’Arconte non disponibile.'), findsNothing);
    },
  );
}
