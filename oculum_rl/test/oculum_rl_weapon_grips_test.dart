import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

class _RecordingCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

typedef _PhaseImage = ({
  ui.Image image,
  Rect source,
  Rect destination,
  Matrix4 transform,
  int phaseLayers,
});

Iterable<_PhaseImage> _phaseImages(_RecordingCanvas canvas) sync* {
  var transform = Matrix4.identity();
  var phaseLayers = 0;
  final stack = <(Matrix4, int)>[];
  for (final record in canvas.invocations) {
    final call = record.invocation;
    final args = call.positionalArguments;
    switch (call.memberName) {
      case #save || #saveLayer:
        stack.add((transform.clone(), phaseLayers));
        if (call.memberName == #saveLayer &&
            ((args[1] as Paint).color.a - .90).abs() < .001) {
          phaseLayers++;
        }
      case #restore:
        (transform, phaseLayers) = stack.removeLast();
      case #translate:
        transform.translateByDouble(args[0] as double, args[1] as double, 0, 1);
      case #scale:
        final x = args[0] as double;
        final y = args.length > 1 ? args[1] as double? : null;
        transform.scaleByDouble(x, y ?? x, 1, 1);
      case #rotate:
        transform.rotateZ(args[0] as double);
      case #skew:
        transform.multiply(
          Matrix4.identity()
            ..setEntry(0, 1, args[0] as double)
            ..setEntry(1, 0, args[1] as double),
        );
      case #transform:
        transform.multiply(Matrix4.fromList(args.single as List<double>));
      case #drawImageRect:
        if (phaseLayers > 0) {
          yield (
            image: args[0] as ui.Image,
            source: args[1] as Rect,
            destination: args[2] as Rect,
            transform: transform.clone(),
            phaseLayers: phaseLayers,
          );
        }
    }
  }
}

void _checkPhaseContacts(_RecordingCanvas canvas, ui.Image gauntlets) {
  final layers = _phaseImages(canvas).toList();
  final body = layers.singleWhere(
    (draw) => draw.image.width == 672 &&
        draw.source == const Rect.fromLTWH(336, 336, 336, 336),
  );
  final worn = layers.where((draw) => gauntlets.isCloneOf(draw.image)).toList();
  expect(worn, hasLength(2));
  expect([body.phaseLayers, ...worn.map((draw) => draw.phaseLayers)], [1, 1, 1]);
  final left = MatrixUtils.transformPoint(body.transform, body.destination.topLeft);
  final right = MatrixUtils.transformPoint(body.transform, body.destination.topRight);
  expect(right.dx, lessThan(left.dx), reason: 'phase travels left while aiming right');
  for (final (index, wrist, pivot) in const [
    (0, Offset(101, 154), Offset(132, 115)),
    (1, Offset(200, 302), Offset(59, 108)),
  ]) {
    final wristOnCanvas = MatrixUtils.transformPoint(
      body.transform,
      body.destination.topLeft + Offset(
        wrist.dx / 336 * body.destination.width,
        wrist.dy / 336 * body.destination.height,
      ),
    );
    final pivotOnCanvas = MatrixUtils.transformPoint(worn[index].transform, pivot);
    expect((wristOnCanvas - pivotOnCanvas).distance, lessThan(.01));
  }
}

void main() {
  test('each equipped item has a weapon technique label', () {
    for (final weapon in LiteWeapon.values) {
      expect(weapon.technique, isNotEmpty, reason: weapon.name);
    }
  });

  testWidgets('one actual arena draws exact grips for host and guest', (
    tester,
  ) async {
    const seed = 251;
    const guestId = 'ospite-armi';
    const size = Size(1280, 720);
    const captureFolder = String.fromEnvironment('OCULUM_WEAPON_CAPTURES');
    final run =
        LiteRun(
            seed: seed,
            hero: LiteHero.evasore,
            weapon: LiteWeapon.guanti,
            playerCount: 2,
          )
          ..position = const Point(14, 11)
          ..enemies.clear()
          ..fauna.clear()
          ..obstacles.clear();
    expect(
      run.addCoopFighter(
        guestId,
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.guanti,
      ),
      isTrue,
    );
    final guest = run.coopFighter(guestId)!..position = const Point(17, 12);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey();
    final view = ValueNotifier(0);
    addTearDown(view.dispose);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: key,
          child: OculumLiteArena(run: run, view: view),
        ),
      ),
    );
    final context = tester.element(find.byType(OculumLiteArena));
    final held = {
      LiteWeapon.guanti,
      LiteWeapon.martelloForgia,
      LiteWeapon.bobinaPostea,
      LiteWeapon.balestraRunica,
      LiteWeapon.piccaVaitern,
      LiteWeapon.orbita4,
      LiteWeapon.segugio3,
      LiteWeapon.spadaLusier2,
      LiteWeapon.mazzaGuardiano5,
      LiteWeapon.cheleRasvyr,
      LiteWeapon.pistolaRicognitore,
    };
    final imageInfo = <LiteWeapon, ImageInfo>{};
    final listeners = <(ImageStream, ImageStreamListener)>[];
    addTearDown(() {
      for (final (stream, listener) in listeners) {
        stream.removeListener(listener);
      }
      for (final info in imageInfo.values) {
        info.dispose();
      }
    });
    await tester.runAsync(() async {
      await Future.wait([
        precacheImage(
          const AssetImage('assets/oculum/lite/terreno-campo-tile-ink.webp'),
          context,
        ),
        for (final weapon in held)
          precacheImage(OculumLiteArena.weaponArt(weapon)!, context),
      ]);
      for (final weapon in held) {
        final stream = OculumLiteArena.weaponArt(weapon)!
            .resolve(createLocalImageConfiguration(context));
        final listener = ImageStreamListener((info, _) {
          imageInfo[weapon]?.dispose();
          imageInfo[weapon] = info;
        });
        stream.addListener(listener);
        listeners.add((stream, listener));
      }
    });
    await tester.pumpAndSettle();
    expect(imageInfo.keys.toSet(), held);

    _RecordingCanvas recordArena() {
      final canvas = _RecordingCanvas();
      final painter = tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byType(OculumLiteArena),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter!;
      painter.paint(canvas, size);
      return canvas;
    }

    Map<LiteWeapon, int> paint() {
      final calls = recordArena().invocations
          .where((call) => call.invocation.memberName == #drawImageRect)
          .map((call) => call.invocation.positionalArguments[0] as ui.Image)
          .toList();
      return {
        for (final weapon in held)
          weapon: calls.where(imageInfo[weapon]!.image.isCloneOf).length,
      };
    }

    Future<void> capture(String label) async {
      if (captureFolder.isEmpty) return;
      view.value++;
      await tester.pump();
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(key),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        try {
          final bytes = (await image.toByteData(
            format: ui.ImageByteFormat.png,
          ))!;
          final file = File('$captureFolder/$label.png');
          await file.create(recursive: true);
          await file.writeAsBytes(Uint8List.sublistView(bytes));
        } finally {
          image.dispose();
        }
      });
    }

    // Both actors use the gauntlet animation family but their equipped hammer
    // and claw textures must replace it, including on the support hand.
    final samples = [
      (LiteWeapon.martelloForgia, LiteWeapon.cheleRasvyr, 'martello-e-chele'),
      (LiteWeapon.bobinaPostea, LiteWeapon.balestraRunica, 'bobina-e-balestra'),
      (LiteWeapon.piccaVaitern, LiteWeapon.orbita4, 'picca-e-orbita'),
      (LiteWeapon.segugio3, LiteWeapon.spadaLusier2, 'segugio-e-lusier'),
      (
        LiteWeapon.mazzaGuardiano5,
        LiteWeapon.pistolaRicognitore,
        'mazza-e-pistola',
      ),
    ];
    for (final (host, remote, label) in samples) {
      run.weapon = host;
      guest.weapon = remote;
      final draws = paint();
      expect(draws[host], greaterThan(0), reason: 'host ${host.name}');
      expect(draws[remote], greaterThan(0), reason: 'guest ${remote.name}');
      expect(draws[LiteWeapon.guanti], 0);
      await capture(label);
    }

    const left = Point<double>(-1, 0);
    const right = Point<double>(2, 0);
    run.stageClear = true;
    run.weapon = LiteWeapon.guanti;
    guest.weapon = LiteWeapon.balestraRunica;
    run.step(.037, move: left);
    final hostStart = run.position;
    expect(run.special(run.position + right), isTrue);
    run.step(.037);
    run.step(.037);
    expect(run.burstTraceFor(0)!.pointCount, greaterThan(1));
    expect(run.position.x, lessThan(hostStart.x));
    expect(run.weaponAim.x, greaterThan(0));
    expect(paint()[LiteWeapon.guanti], 2);
    _checkPhaseContacts(recordArena(), imageInfo[LiteWeapon.guanti]!.image);
    await capture('guanti-in-schivata');

    for (var i = 0; i < 14; i++) {
      run.step(.037);
    }
    run.weapon = LiteWeapon.balestraRunica;
    guest.weapon = LiteWeapon.guanti;
    final guestStart = guest.position;
    expect(
      run.setCoopControls(guestId, left, guest.position + right, attack: false, dodge: true),
      isTrue,
    );
    run.step(.037);
    run.step(.037);
    expect(run.burstTraceFor(guest.id)!.pointCount, greaterThan(1));
    expect(guest.position.x, lessThan(guestStart.x));
    expect(guest.weaponAim.x, greaterThan(0));
    expect(paint()[LiteWeapon.guanti], 2);
    _checkPhaseContacts(recordArena(), imageInfo[LiteWeapon.guanti]!.image);
    await capture('guanti-in-schivata-ospite');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
