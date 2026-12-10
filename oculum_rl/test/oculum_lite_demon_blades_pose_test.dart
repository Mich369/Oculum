import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

class _PoseCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

void main() {
  testWidgets('Demone Maggiore uses the blades only in playable weapon poses', (
    tester,
  ) async {
    const hero = LiteHero.demoneMaggiore;
    const blades = LiteWeapon.doppieLame;
    const staff = LiteWeapon.scettro;
    const armed = OculumLiteArena.demonBlades;
    const bare = OculumLiteArena.demonGait;
    const arrow = Point<double>(1, 0);
    const tick = 1 / 120;
    const seed = 251;
    const start = Point<double>(14, 11);
    const focusAccount = 'demone';
    const previewKey = ValueKey('demon-preview');

    final run =
        LiteRun(
            seed: seed,
            hero: hero,
            weapon: blades,
            explorationRoutes: false,
          )
          ..position = start
          ..enemies.clear()
          ..fauna.clear()
          ..obstacles.clear()
          ..loot.clear()
          ..ownedWeapons.add(staff);
    expect(run.weapon, blades);
    expect(run.assignQuickWeapon(1, staff), isTrue);
    final view = ValueNotifier(0);
    addTearDown(view.dispose);
    Future<void> mount(
      LiteRun world, {
      LiteWeapon previewWeapon = blades,
      String? account,
    }) => tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            Expanded(
              child: OculumLiteArena(
                run: world,
                view: view,
                focusAccount: account,
              ),
            ),
            SizedBox(
              height: 128,
              child: OculumLiteHeroPreview(
                key: previewKey,
                hero: hero,
                weapon: previewWeapon,
              ),
            ),
          ],
        ),
      ),
    );
    await mount(run);

    final arena = find.byType(OculumLiteArena);
    final preview = find.byKey(previewKey);
    final context = tester.element(arena);
    final references = <AssetImage, ImageInfo>{};
    final subscriptions = <(ImageStream, ImageStreamListener)>[];
    addTearDown(() {
      for (final (stream, listener) in subscriptions) {
        stream.removeListener(listener);
      }
      for (final info in references.values) {
        info.dispose();
      }
    });
    await tester.runAsync(() async {
      await Future.wait([
        precacheImage(OculumLiteArena.groundArt, context),
        for (final asset in const [armed, bare])
          () {
            final loaded = Completer<void>();
            final stream = asset.resolve(
              createLocalImageConfiguration(context),
            );
            final listener = ImageStreamListener((info, _) {
              references[asset]?.dispose();
              references[asset] = info;
              if (!loaded.isCompleted) loaded.complete();
            }, onError: (error, stack) => loaded.completeError(error, stack));
            subscriptions.add((stream, listener));
            stream.addListener(listener);
            return loaded.future;
          }(),
      ]);
    });
    await tester.pumpAndSettle();
    expect(references[armed]!.image.width, 2048);
    expect(references[armed]!.image.height, 256);

    List<int> poses(Finder subject, AssetImage asset) {
      final surface = find
          .descendant(
            of: subject,
            matching: find.byWidgetPredicate(
              (widget) => widget is CustomPaint && widget.painter != null,
            ),
          )
          .first;
      final canvas = _PoseCanvas();
      tester
          .widget<CustomPaint>(surface)
          .painter!
          .paint(canvas, tester.getSize(surface));
      final image = references[asset]!.image;
      return [
        for (final record in canvas.invocations)
          if (record.invocation.memberName == #drawImageRect &&
              image.isCloneOf(
                record.invocation.positionalArguments[0] as ui.Image,
              ))
            ((record.invocation.positionalArguments[1] as Rect).left / 256)
                .round(),
      ];
    }

    Future<void> repaint() async {
      view.value++;
      await tester.pumpAndSettle();
    }

    expect(poses(preview, armed), [0]);
    expect(poses(arena, armed), [0]);
    for (final walk in [true, false]) {
      for (var frame = 0; frame < 12; frame++) {
        run.step(tick, move: arrow, walk: walk);
      }
      await repaint();
      expect(poses(arena, armed).single, isIn(walk ? [1, 2] : [3, 4]));
    }

    expect(run.dash(run.position - arrow * 3), isTrue);
    await repaint();
    expect(poses(arena, armed), [5]);
    for (var frame = 0; frame < 90; frame++) {
      run.step(tick);
    }

    expect(run.attack(run.position - arrow * 4), isTrue);
    await repaint();
    expect(poses(arena, armed), [7]);
    for (var frame = 0; frame < 7; frame++) {
      run.step(tick);
    }
    expect(run.preparingAttack, isTrue);
    await repaint();
    expect(poses(arena, armed), [6]);
    for (var frame = 0; frame < 40 && run.preparingAttack; frame++) {
      run.step(tick);
    }
    expect(run.preparingAttack, isFalse);
    await repaint();
    expect(poses(arena, armed), [7]);

    expect(run.special(run.position + arrow * 4), isTrue);
    await repaint();
    expect(poses(arena, armed), isEmpty);
    expect(poses(arena, bare), [7]);
    for (var frame = 0; frame < 90; frame++) {
      run.step(tick);
    }
    run.oculum = run.maxOculum;
    expect(run.useOpen(run.position + arrow * 4), isTrue);
    await repaint();
    expect(poses(arena, armed), isEmpty);
    expect(poses(arena, bare), [7]);

    for (var frame = 0; frame < 160; frame++) {
      run.step(tick);
    }
    expect(run.switchCombatWeapon(1), isTrue);
    await mount(run, previewWeapon: staff);
    await repaint();
    expect(poses(preview, armed), isEmpty);
    expect(poses(preview, bare), [0]);
    expect(poses(arena, armed), isEmpty);
    expect(poses(arena, bare), [0]);

    final party =
        LiteRun(
            seed: seed,
            hero: LiteHero.evasore,
            weapon: LiteWeapon.arco,
            explorationRoutes: false,
            playerCount: 2,
          )
          ..position = start
          ..enemies.clear()
          ..fauna.clear()
          ..obstacles.clear()
          ..loot.clear();
    expect(
      party.addCoopFighter(focusAccount, 'Maggiore', hero, blades),
      isTrue,
    );
    party.coopFighter(focusAccount)!.position = start + const Point(2, 0);
    party.enemies.add(
      LiteEnemy(501, LiteEnemyKind.demoneMaggiore, start - arrow * 2, 500)
        ..stunned = 20,
    );
    final replicate = LiteRun.fromJson(party.toJson(includeEffects: true));
    await mount(replicate, account: focusAccount);
    await repaint();
    expect(poses(arena, armed), [0]);
    expect(poses(arena, bare), [0]);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
