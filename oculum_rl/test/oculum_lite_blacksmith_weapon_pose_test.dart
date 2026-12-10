import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

class _PoseCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

void main() {
  testWidgets('Fabbro changes atlas with the active quick-slot weapon', (
    tester,
  ) async {
    const hammer = LiteWeapon.martelloForgia;
    const fists = LiteWeapon.guanti;
    const bow = LiteWeapon.arco;
    final bowGear = OculumLiteArena.weaponArt(bow)!;
    const bowAtlas = OculumLiteArena.smithBow;
    const hammerAtlas = OculumLiteArena.smithCombat;
    const fistsAtlas = OculumLiteArena.smithFists;
    const idle = Rect.fromLTWH(0, 0, 256, 256);
    final run = LiteRun(seed: 251, hero: LiteHero.fabbro, weapon: hammer)
      ..position = const Point(14, 11)
      ..enemies.clear()
      ..fauna.clear()
      ..obstacles.clear()
      ..loot.clear()
      ..ownedWeapons.addAll([fists, bow]);
    expect(hammer.moveset, fists);
    expect(run.assignQuickWeapon(1, fists), isTrue);
    expect(run.assignQuickWeapon(2, bow), isTrue);
    expect(run.weapon, hammer);

    final view = ValueNotifier(0);
    addTearDown(view.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            Expanded(
              child: OculumLiteArena(run: run, view: view),
            ),
            SizedBox(
              width: 220,
              child: ValueListenableBuilder<int>(
                valueListenable: view,
                builder: (_, _, _) =>
                    OculumLiteHeroPreview(hero: run.hero, weapon: run.weapon),
              ),
            ),
          ],
        ),
      ),
    );

    final arena = find.byType(OculumLiteArena);
    final preview = find.byType(OculumLiteHeroPreview);
    final context = tester.element(arena);
    final images = <AssetImage, ImageInfo>{};
    final listeners = <(ImageStream, ImageStreamListener)>[];
    addTearDown(() {
      for (final (stream, listener) in listeners) {
        stream.removeListener(listener);
      }
      for (final image in images.values) {
        image.dispose();
      }
    });
    await tester.runAsync(() async {
      await Future.wait([
        precacheImage(OculumLiteArena.groundArt, context),
        precacheImage(
          const AssetImage('assets/oculum/lite/terreno-campo-tile-ink.webp'),
          context,
        ),
        for (final asset in [hammerAtlas, fistsAtlas, bowAtlas, bowGear])
          () {
            final ready = Completer<void>();
            final stream = asset.resolve(
              createLocalImageConfiguration(context),
            );
            final listener = ImageStreamListener((info, _) {
              images[asset]?.dispose();
              images[asset] = info;
              if (!ready.isCompleted) ready.complete();
            }, onError: (error, stack) => ready.completeError(error, stack));
            listeners.add((stream, listener));
            stream.addListener(listener);
            return ready.future;
          }(),
      ]);
    });
    await tester.pumpAndSettle();
    const atlases = [hammerAtlas, fistsAtlas, bowAtlas];
    expect(images.keys, unorderedEquals([...atlases, bowGear]));
    for (final atlas in atlases) {
      final image = images[atlas]!.image;
      expect(
        (image.width, image.height),
        (atlas == bowAtlas ? 768 : 2048, 256),
      );
    }

    Iterable<Invocation> imageDraws(Finder subject) {
      final canvas = _PoseCanvas();
      final paint = find
          .descendant(
            of: subject,
            matching: find.byWidgetPredicate(
              (widget) => widget is CustomPaint && widget.painter != null,
            ),
          )
          .first;
      tester
          .widget<CustomPaint>(paint)
          .painter!
          .paint(canvas, tester.getSize(paint));
      return canvas.invocations
          .map((record) => record.invocation)
          .where((call) => call.memberName == #drawImageRect);
    }

    void expectAtlas(
      Finder subject,
      AssetImage active, {
      List<int> cells = const [0],
      bool? carriesBow = false,
    }) {
      final draws = imageDraws(subject);
      bool drawsAsset(Invocation call, AssetImage asset) => images[asset]!.image
          .isCloneOf(call.positionalArguments[0] as ui.Image);
      final actor = draws
          .where((call) => atlases.any((atlas) => drawsAsset(call, atlas)))
          .single;
      expect(drawsAsset(actor, active), isTrue);
      expect(
        actor.positionalArguments[1],
        isIn(cells.map((cell) => idle.shift(Offset(cell * 256.0, 0)))),
      );
      final separateBow = draws.where((call) => drawsAsset(call, bowGear));
      if (carriesBow != null) {
        expect(separateBow, hasLength(carriesBow ? 1 : 0));
      }
    }

    expectAtlas(arena, hammerAtlas);
    expectAtlas(preview, hammerAtlas);

    expect(run.switchCombatWeapon(1), isTrue);
    expect(run.weapon, fists);
    view.value++;
    await tester.pumpAndSettle();
    expectAtlas(arena, fistsAtlas);
    expectAtlas(preview, fistsAtlas);

    expect(run.attack(run.position + const Point(3, 0)), isTrue);
    expect(run.preparingAttack, isTrue);
    view.value++;
    await tester.pumpAndSettle();
    expectAtlas(arena, fistsAtlas, cells: const [6]);

    for (var frame = 0; frame < 36; frame++) {
      run.step(.01);
    }
    expect(run.preparingAttack, isFalse);
    expect(run.weaponReleaseAge(run.time), isNotNull);
    view.value++;
    await tester.pumpAndSettle();
    expectAtlas(arena, fistsAtlas, cells: const [7]);

    for (var frame = 0; frame < 60; frame++) {
      run.step(.01);
    }
    run
      ..restHub = true
      ..obser = 500;
    expect(run.fuseWeapons(fists, bow), isTrue);
    expect(run.fusedWeapon(), bow);
    run.restHub = false;

    view.value++;
    await tester.pumpAndSettle();
    expectAtlas(arena, fistsAtlas, carriesBow: null);

    final fusionArrows = run.arrows;
    expect(run.attack(run.position + const Point(3, 0)), isTrue);
    expect(run.preparingAttack, isTrue);
    expect(run.arrows, fusionArrows);
    view.value++;
    await tester.pumpAndSettle();
    expectAtlas(arena, fistsAtlas, cells: const [6], carriesBow: null);

    for (var frame = 0; frame < 36; frame++) {
      run.step(.01);
    }
    expect(run.preparingAttack, isFalse);
    expect(run.arrows, fusionArrows - 1);
    expect(
      run.combatImpacts
          .where((impact) => impact.target == LiteImpactTarget.fusionStrike)
          .single
          .fusionWeapon,
      bow,
    );
    view.value++;
    await tester.pumpAndSettle();
    expectAtlas(arena, fistsAtlas, cells: const [7], carriesBow: null);

    for (var frame = 0; frame < 60; frame++) {
      run.step(.01);
    }
    expect(run.switchCombatWeapon(1), isTrue);
    expect(run.weapon, bow);
    expect(run.fusedWeapon(), isNull);
    expect(run.weaponFusion()?.secondary, bow);
    view.value++;
    await tester.pumpAndSettle();
    expectAtlas(arena, bowAtlas);
    expectAtlas(preview, bowAtlas, cells: const [1]);

    for (var frame = 0; frame < 16; frame++) {
      run.step(.01, move: const Point(1, 0));
    }
    expect(run.isMoving, isTrue);
    view.value++;
    await tester.pumpAndSettle();
    expectAtlas(arena, fistsAtlas, cells: const [1, 2, 3, 4], carriesBow: true);

    final arrows = run.arrows;
    final target = run.position + const Point(3, 0);
    expect(run.attack(target), isTrue);
    expect(run.arrows, arrows - 1);
    view.value++;
    await tester.pumpAndSettle();
    expectAtlas(arena, bowAtlas, cells: const [2]);

    for (var frame = 0; frame < 66; frame++) {
      run.step(.01);
    }
    expect(run.switchCombatWeapon(1), isTrue);
    expect(run.weapon, hammer);
    view.value++;
    await tester.pumpAndSettle();
    expectAtlas(arena, hammerAtlas);
    expectAtlas(preview, hammerAtlas);
    const account = 'ospite-fabbro';
    final authority =
        LiteRun(
            seed: 251,
            hero: LiteHero.evasore,
            weapon: LiteWeapon.boomerang,
            playerCount: 2,
            explorationRoutes: false,
          )
          ..position = const Point(14, 11)
          ..enemies.clear()
          ..fauna.clear()
          ..obstacles.clear()
          ..loot.clear()
          ..restHub = true
          ..stageClear = true;
    expect(
      authority.addCoopFighter(account, 'Fabbro', LiteHero.fabbro, hammer),
      isTrue,
    );
    final guest = authority.coopFighter(account)!
      ..position = const Point(17, 12)
      ..obser = 500
      ..ownedWeapons.addAll([fists, bow]);
    expect(authority.fuseWeapons(fists, bow, guest), isTrue);
    authority
      ..restHub = false
      ..stageClear = false;

    final client = OculumLiteCoop(
      runId: 'fabbro-fusione',
      localAccount: account,
      send: (_) async => true,
    );
    addTearDown(client.dispose);
    var frame = 0;
    Future<void> expectCoopFrame(List<int> cells) async {
      final packet = jsonDecode(
        jsonEncode({
          'kind': 'playState',
          'runId': client.runId,
          'frame': ++frame,
          'world': authority.toJson(includeEffects: true),
        }),
      ) as Map<String, dynamic>;
      client.receive(
        packet,
        account: 'master',
        sessionId: 'authority',
        verifiedMaster: true,
      );
      final replica = client.run!;
      expect(replica.fusedWeapon(client.localFighter), bow);
      expect(client.localFighter!.arrows, guest.arrows);
      for (final (world, camera) in [(authority, null), (replica, account)]) {
        await tester.pumpWidget(
          MaterialApp(
            home: OculumLiteArena(run: world, focusAccount: camera),
          ),
        );
        await tester.pumpAndSettle();
        expectAtlas(arena, fistsAtlas, cells: cells, carriesBow: null);
      }
    }

    void advanceGuestTo(bool Function() reached, String phase) {
      // Advance simulation time in fixed steps, independently of widget pumps.
      for (var frame = 0; frame < 60 && !reached(); frame++) {
        authority.step(1 / 120);
      }
      expect(reached(), isTrue, reason: 'guest reaches $phase in 0.5 seconds');
    }

    await expectCoopFrame(const [0]);
    final guestArrows = guest.arrows;
    expect(
      authority.setCoopControls(
        account,
        const Point(0, 0),
        guest.position + const Point(3, 0),
        attack: true,
      ),
      isTrue,
    );
    advanceGuestTo(() => guest.preparingAttack, 'windup');
    expect(guest.arrows, guestArrows);
    await expectCoopFrame(const [6]);

    advanceGuestTo(() => !guest.preparingAttack, 'release');
    expect(guest.arrows, guestArrows - 1);
    await expectCoopFrame(const [7]);
    expect(
      client.run!.combatImpacts
          .where((impact) => impact.target == LiteImpactTarget.fusionStrike)
          .map((impact) => (impact.subjectId, impact.fusionWeapon)),
      [(guest.id, bow)],
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
