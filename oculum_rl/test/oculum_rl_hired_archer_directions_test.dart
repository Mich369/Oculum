import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

class _AtlasCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

Map<String, dynamic> _hireState() {
  final run =
      LiteRun(
          seed: 251,
          hero: LiteHero.ashley,
          weapon: LiteWeapon.guanti,
          playerCount: 2,
        )
        ..position = const Point(15, 11)
        ..obstacles.clear()
        ..enemies.clear()
        ..fauna.clear();
  expect(
    run.addCoopFighter('guest', 'Ospite', LiteHero.ashley, LiteWeapon.guanti),
    isTrue,
  );
  final clone = LiteCoopFighter(
    'contratto-736',
    LiteBountyContract.evasore.label,
    LiteHero.evasore,
    const Point(18, 11),
    72,
    LiteWeapon.arco,
    id: 736,
    hiredUntilRoom: 4,
  );
  run.clones.add(clone);
  return run.toJson(includeEffects: true);
}

void main() {
  testWidgets('the hired Evasore draws all eight views in a guest frame', (
    tester,
  ) async {
    final initial = _hireState();
    final wire = (initial['clones'] as List).single as Map<String, dynamic>;
    final guest = OculumLiteCoop(
      runId: 'hired-eight-views',
      localAccount: 'guest',
      send: (_) async => true,
    );
    addTearDown(guest.dispose);

    final atlases = <AssetImage, ImageInfo>{};
    addTearDown(() {
      for (final info in atlases.values) {
        info.dispose();
      }
    });
    const idle = OculumLiteArena.evasorDirections;
    const a = OculumLiteArena.evasorStepA;
    const b = OculumLiteArena.evasorStepB;
    final arena = find.byType(OculumLiteArena);
    var sequence = 0;

    Future<void> sync(LiteActorFacing heading, double? distance) async {
      final actor = <String, dynamic>{
        ...wire,
        'aim': distance == null
            ? [heading.direction.x, heading.direction.y]
            : [0.0, 1.0],
        'stride': [
          distance ?? 0,
          distance == null ? 0 : 1,
          distance == null ? 0 : 1.7,
        ],
        'strideWalking': true,
        'strideFacing': distance == null ? null : heading.index,
      };
      guest.receive(
        {
          'kind': 'playState',
          'runId': guest.runId,
          'frame': ++sequence,
          'world': jsonDecode(
            jsonEncode({
              ...initial,
              'clones': [actor],
            }),
          ),
        },
        account: 'master',
        sessionId: 'master-session',
        verifiedMaster: true,
      );
      expect(guest.run, isNotNull);
      final resumed = guest.run!;
      expect(resumed.hiredAlly()?.playableFacing, heading);
      await tester.pumpWidget(MaterialApp(home: OculumLiteArena(run: resumed)));
      if (atlases.isEmpty) {
        await tester.runAsync(() async {
          final context = tester.element(arena);
          for (final art in [idle, a, b]) {
            await precacheImage(art, context);
            final stream = art.resolve(createLocalImageConfiguration(context));
            final listener = ImageStreamListener(
              (image, _) => atlases[art] = image,
            );
            stream.addListener(listener);
            stream.removeListener(listener);
          }
        });
      }
      await tester.pumpAndSettle();
    }

    for (final heading in LiteActorFacing.values) {
      for (final (art, distance) in [(idle, null), (a, .28), (b, .81)]) {
        await sync(heading, distance);
        final painter = tester
            .widget<CustomPaint>(
              find.descendant(of: arena, matching: find.byType(CustomPaint)),
            )
            .painter!;
        final canvas = _AtlasCanvas();
        painter.paint(canvas, const Size(800, 600));
        final draws = canvas.invocations
            .map((record) => record.invocation)
            .where(
              (record) =>
                  record.memberName == #drawImageRect &&
                  (record.positionalArguments.first as ui.Image).isCloneOf(
                    atlases[art]!.image,
                  ),
            );
        expect(
          draws,
          hasLength(1),
          reason: '${heading.name} · ${art.assetName}',
        );
        final args = draws.single.positionalArguments;
        expect(
          args[1],
          Rect.fromLTWH(
            heading.index % 4 * 256.0,
            heading.index ~/ 4 * 256.0,
            256,
            256,
          ),
        );
        final destination = args[2] as Rect;
        expect(destination.height, 2.28);
        expect(
          destination.top + destination.height * 249 / 256,
          closeTo(0, 1e-9),
        );
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
