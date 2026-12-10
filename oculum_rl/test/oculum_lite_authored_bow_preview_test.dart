import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';
import 'package:oculum_rl/widgets/oculum_lite_appearance.dart';

const _bowAtlas = AssetImage(
  'assets/oculum/lite/evasore-arco-pose-v2-ink.webp',
);

class _Canvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

void main() {
  testWidgets(
    'Evasore uses one authored bow pose across the available ink finishes',
    (tester) async {
      Future<void> show(LiteWeapon weapon, OculumLiteAppearance appearance) =>
          tester.pumpWidget(
            MaterialApp(
              home: Center(
                child: SizedBox(
                  width: 358,
                  height: 260,
                  child: OculumLiteHeroPreview(
                    hero: LiteHero.evasore,
                    weapon: weapon,
                    appearance: appearance,
                  ),
                ),
              ),
            ),
          );
      final standard = oculumLiteDefaultAppearance(LiteHero.evasore);
      await show(LiteWeapon.arco, standard);
      final preview = find.byType(OculumLiteHeroPreview);
      final context = tester.element(preview);
      final gear = OculumLiteArena.weaponArt(LiteWeapon.arco)!;
      final figures = [_bowAtlas, gear, OculumLiteArena.evasorFrames];
      final images = <AssetImage, ImageInfo>{};
      final streams = <(ImageStream, ImageStreamListener)>[];
      await tester.runAsync(() async {
        for (final asset in figures) {
          await precacheImage(asset, context);
          final stream = asset.resolve(createLocalImageConfiguration(context));
          final listener = ImageStreamListener((info, _) {
            images[asset]?.dispose();
            images[asset] = info;
          });
          stream.addListener(listener);
          streams.add((stream, listener));
        }
      });
      addTearDown(() {
        for (final (stream, listener) in streams) {
          stream.removeListener(listener);
        }
        for (final info in images.values) {
          info.dispose();
        }
      });
      await tester.pumpAndSettle();
      expect(images.keys, unorderedEquals(figures));

      List<Invocation> paintPreview() {
        final painter = tester
            .widget<CustomPaint>(
              find
                  .descendant(of: preview, matching: find.byType(CustomPaint))
                  .first,
            )
            .painter!;
        final canvas = _Canvas();
        painter.paint(canvas, const Size(358, 260));
        return canvas.invocations.map((call) => call.invocation).toList();
      }

      List<Invocation> drawsFrom(ui.Image image) => paintPreview()
          .where(
            (call) =>
                call.memberName == #drawImageRect &&
                image.isCloneOf(call.positionalArguments[0] as ui.Image),
          )
          .toList();

      for (final finish in [
        LiteInkFinish.canonica,
        LiteInkFinish.cremisi,
        LiteInkFinish.patina,
      ]) {
        await show(LiteWeapon.arco, standard.copyWith(inkFinish: finish));
        await tester.pumpAndSettle();
        final drawn = drawsFrom(images[_bowAtlas]!.image);
        expect(drawn, hasLength(1), reason: finish.label);
        expect(
          drawn.single.positionalArguments[1],
          const Rect.fromLTWH(0, 576, 288, 288),
        );
        expect(drawsFrom(images[gear]!.image), isEmpty, reason: 'One bow only');
        final calls = paintPreview();
        final clip = calls.indexWhere(
          (call) =>
              call.memberName == #clipPath &&
              (call.positionalArguments.first as ui.Path).getBounds() ==
                  const Rect.fromLTWH(0, 0, 288, 288),
        );
        expect(clip, greaterThan(1));
        final cord = calls
            .take(clip)
            .where(
              (call) =>
                  call.memberName == #drawPath &&
                  (call.positionalArguments.first as ui.Path).getBounds() ==
                      const Rect.fromLTRB(124, 46.5, 195.5, 158),
            );
        expect(cord, hasLength(2));
      }

      await show(
        LiteWeapon.arco,
        standard.copyWith(cloth: const Color(0xff478865)),
      );
      await tester.pumpAndSettle();
      expect(drawsFrom(images[_bowAtlas]!.image), isEmpty);
      expect(
        drawsFrom(images[OculumLiteArena.evasorFrames]!.image),
        isNotEmpty,
      );

      await show(LiteWeapon.boomerang, standard);
      await tester.pumpAndSettle();
      expect(drawsFrom(images[_bowAtlas]!.image), isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
