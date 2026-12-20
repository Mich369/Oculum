import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/stage.dart';
import 'package:oculum/fight/bezel.dart';
import 'package:oculum/fight/field_ink.dart';
import 'package:oculum/fight/settings.dart';
import 'package:oculum/fight/motion.dart';

class _Frames extends ImageStreamCompleter {
  void add(ui.Image image) => setImage(ImageInfo(image: image));
  void fail() =>
      reportError(exception: StateError('lost synthetic image'), silent: true);
}

class _Provider extends ImageProvider<_Provider> {
  final frames = _Frames();
  @override
  Future<_Provider> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);
  @override
  ImageStreamCompleter loadImage(_Provider key, ImageDecoderCallback decode) =>
      frames;
}

void main() {
  testWidgets(
    'No blank snapshot before load, no frozen second frame or error',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(960, 540);
      addTearDown(tester.view.reset);
      final prefs = FightSettings();
      addTearDown(prefs.dispose);
      final avatar = _Provider(), replacement = _Provider();
      Widget scene(_Provider p) => MaterialApp(
        home: Scaffold(
          body: EivaStage(
            previewSettings: prefs,
            active: 'one',
            round: 2,
            events: const [],
            onTap: (_) {},
            actors: [
              Fighter(
                id: 'one',
                name: 'Fenice',
                team: 'A',
                teamName: 'Alghe',
                portrait: p,
                color: mint,
              ),
              const Fighter(
                id: 'two',
                name: 'Porto',
                team: 'B',
                teamName: 'Corallo',
                color: coral,
              ),
            ],
          ),
        ),
      );
      final photos = find.descendant(
        of: find.byType(EivaStage),
        matching: find.byType(SnapshotWidget),
      );
      await tester.pumpWidget(scene(avatar));
      expect(photos, findsNothing);
      final first = await tester.runAsync(
        () => createTestImage(width: 10, height: 10, cache: false),
      );
      final second = await tester.runAsync(
        () => createTestImage(width: 12, height: 8, cache: false),
      );
      avatar.frames.add(first!);
      await tester.pump();
      expect(photos, findsOneWidget);
      avatar.frames.add(second!);
      await tester.pump();
      expect(photos, findsNothing);
      expect(
        find.byWidgetPredicate((w) => w is RawImage && w.image?.width == 12),
        findsWidgets,
      );
      await tester.pumpWidget(scene(replacement));
      expect(photos, findsNothing);
      replacement.frames.fail();
      await tester.pump();
      expect(photos, findsNothing);
      expect(find.text('F'), findsWidgets);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );
  test(
    'Il colore di squadra mantiene ritaglio, scala e vecchio parametro crop',
    () {
      const team = InkRamp(Colors.green, Colors.pink);
      const old = Fighter(
        id: 'one',
        name: 'F',
        team: 'A',
        teamName: 'A',
        color: mint,
        crop: Alignment.centerLeft,
      );
      expect(old.dressed(team).portraitAlignment, Alignment.centerLeft);
      expect(old.portraitScale, 1);
      const focused = Fighter(
        id: 'one',
        name: 'F',
        team: 'A',
        teamName: 'A',
        color: mint,
        crop: Alignment.centerLeft,
        portraitAlignment: Alignment.topRight,
        portraitScale: 2,
      );
      final dressed = focused.dressed(team);
      expect(dressed.portraitAlignment, Alignment.topRight);
      expect(dressed.crop, Alignment.topRight);
      expect(dressed.portraitScale, 2);
      expect(dressed.ink, team);
    },
  );

  testWidgets(
    'Il ritaglio aggiorna la cache ma non cambia cornice, tocco e iniziali',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(960, 540);
      addTearDown(tester.view.reset);
      final prefs = FightSettings();
      addTearDown(prefs.dispose);
      final pic = _Provider(), next = _Provider();
      final selected = <String>[];
      const anchor = Alignment(-.5, -.5);
      Widget scene({
        ImageProvider? portrait,
        Alignment alignment = anchor,
        double scale = 2,
        int hp = 8,
      }) => MaterialApp(
        home: Scaffold(
          body: EivaStage(
            previewSettings: prefs,
            active: 'two',
            round: 2,
            events: const [],
            onTap: (f) => selected.add(f.id),
            actors: [
              Fighter(
                id: 'one',
                name: 'Falena',
                team: 'A',
                teamName: 'Alghe',
                hp: hp,
                maxHp: 10,
                color: mint,
                portrait: portrait,
                portraitAlignment: alignment,
                portraitScale: scale,
              ),
              const Fighter(
                id: 'two',
                name: 'Porto',
                team: 'B',
                teamName: 'Corallo',
                color: coral,
              ),
            ],
          ),
        ),
      );
      final shots = find.descendant(
        of: find.byType(EivaStage),
        matching: find.byType(SnapshotWidget),
      );
      final border = find.byWidgetPredicate(
        (w) =>
            w is CustomPaint &&
            w.foregroundPainter is TokenBezel &&
            (w.foregroundPainter as TokenBezel).team == mint,
      );
      Finder inside(Type type) =>
          find.descendant(of: border, matching: find.byType(type));
      await tester.pumpWidget(scene());
      final size = tester.getSize(border);
      expect(inside(Transform), findsNothing);
      expect(find.text('F'), findsWidgets);
      await tester.pumpWidget(scene(portrait: pic));
      expect(shots, findsNothing);
      expect(inside(Transform), findsNothing);
      final first = await tester.runAsync(
        () => createTestImage(width: 20, height: 10, cache: false),
      );
      pic.frames.add(first!);
      await tester.pump();
      expect(shots, findsOneWidget);
      final initial = tester.element(shots);
      final raw = tester.widget<RawImage>(inside(RawImage));
      expect(raw.fit, BoxFit.cover);
      expect(raw.alignment, anchor);
      final zoom = tester.widget<Transform>(inside(Transform));
      expect(zoom.alignment, anchor);
      expect(zoom.transform.entry(0, 0), 2);
      expect(tester.getSize(shots), size);
      await tester.tap(shots);
      await tester.pump();
      expect(selected, ['one']);
      await tester.pumpWidget(scene(portrait: pic, hp: 5));
      expect(tester.element(shots), same(initial));
      await tester.pumpWidget(scene(portrait: pic, hp: 5, scale: 1.5));
      final scaled = tester.element(shots);
      expect(scaled, isNot(same(initial)));
      expect(tester.getSize(shots), size);
      await tester.pumpWidget(
        scene(portrait: pic, hp: 5, scale: 1.5, alignment: Alignment.topRight),
      );
      expect(tester.element(shots), isNot(same(scaled)));
      expect(
        tester.widget<Transform>(inside(Transform)).alignment,
        Alignment.topRight,
      );

      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await tester.pumpWidget(scene(portrait: pic));
      expect(shots, findsNothing);
      expect(inside(Transform), findsOneWidget);
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      await tester.pumpWidget(scene(portrait: pic));
      expect(shots, findsOneWidget);

      prefs.detail = Detail.balanced;
      await tester.pumpWidget(scene(portrait: pic));
      expect(shots, findsNothing);
      expect(inside(Transform), findsOneWidget);
      expect(tester.getSize(border), size);
      await tester.pumpWidget(scene(portrait: pic, scale: 1));
      expect(inside(Transform), findsNothing);
      await tester.pumpWidget(scene(portrait: pic, scale: double.nan));
      expect(inside(Transform), findsNothing);

      prefs.detail = Detail.light;
      await tester.pumpWidget(scene(portrait: pic));
      expect(shots, findsOneWidget);
      await tester.pumpWidget(scene(portrait: next));
      expect(shots, findsNothing);
      expect(inside(Transform), findsNothing);
      expect(tester.widget<RawImage>(inside(RawImage)).image, isNull);
      next.frames.fail();
      await tester.pump();
      expect(inside(Transform), findsNothing);
      expect(find.text('F'), findsWidgets);
      await tester.pumpWidget(scene());
      expect(inside(RawImage), findsNothing);
      expect(tester.getSize(border), size);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );
}
