import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/atlas.dart' hide main;
import 'package:oculum/fight/motion.dart';
import 'package:oculum/fight/resolution.dart';
import 'package:oculum/fight/stage.dart';
import 'package:oculum/widgets/oculum_element_theme_registry.dart';

void main() {
  test(
    'All catalog elements plus Fango are playable with an aligned sound',
    () {
      final names = {...oculumElementThemePackIds.keys, 'fango'};
      expect(fightElementIds, names);
      expect(elementalOrder.toSet(), names);
      for (final b in atlasScript()) {
        expect(fightElement(b), b.element);
        expect(soundCues(b), contains((at: 250, file: 'el_${b.element}')));
      }
      expect(
        fightElement(
          const FightBeat(
            id: 'x',
            from: 'a',
            to: 'b',
            kind: Strike.heal,
            contact: Contact.effect,
            element: 'sangue',
            healed: 7,
          ),
        ),
        'cura',
      );
      expect(
        fightElement(
          const FightBeat(
            id: 'x',
            from: 'a',
            to: 'b',
            kind: Strike.magic,
            contact: Contact.hit,
            element: 'cura',
            hp: 1,
          ),
        ),
        isNot('cura'),
      );
    },
  );
  testWidgets(
    'Every element has a distinct animated impact, even ignoring RGB',
    (tester) async {
      const size = Size(184, 184);
      final geo = ImpactGeometry(const Offset(2, 92), const Offset(92, 92), 34);
      final masks = <String, String>{};
      for (final beat in atlasScript().take(62)) {
        final frames = <String>[];
        for (final phase in [.22, .56]) {
          final rec = ui.PictureRecorder();
          final c = Canvas(rec);
          final clock = AlwaysStoppedAnimation(
            (beat.impact + 840 * phase) / beat.length,
          );
          final painter = FlightPainter(clock, beat, geo, Detail.full, coral);
          painter.paint(c, size);
          final picture = rec.endRecording();
          final data = await tester.runAsync(() async {
            final img = await picture.toImage(184, 184);
            try {
              return await img.toByteData(format: ui.ImageByteFormat.rawRgba);
            } finally {
              img.dispose();
              picture.dispose();
            }
          });
          final rgba = data!.buffer.asUint8List();
          int green = 0, painted = 0;
          final alpha = <int>[];
          for (int i = 0; i < rgba.length; i += 4) {
            if (rgba[i + 3] > 64) {
              painted++;
              if (rgba[i + 1] > rgba[i] * 1.3 &&
                  rgba[i + 1] > rgba[i + 2] * 1.2) {
                green++;
              }
            }
            if (i % 16 == 0) alpha.add(rgba[i + 3] >> 4);
          }
          if (beat.element == 'cura') expect(green, greaterThan(200));
          expect(painted, greaterThan(50), reason: beat.element);
          frames.add(String.fromCharCodes(alpha));
        }
        expect(frames.first, isNot(frames.last), reason: beat.element);
        final key = frames.join();
        expect(masks[key], isNull, reason: '${beat.element} / ${masks[key]}');
        masks[key] = beat.element;
      }
      expect(masks.length, 62);
    },
  );
  test(
    'Reduced and balanced modes draw each case with balanced canvas saves',
    () {
      for (final beat in atlasScript()) {
        for (final q in Detail.values) {
          for (final v in [.22, .48, .62, .85, .98]) {
            final r = ui.PictureRecorder();
            final c = Canvas(r);
            FlightPainter(
              AlwaysStoppedAnimation(v),
              beat,
              ImpactGeometry(const Offset(10, 55), const Offset(80, 100), 22),
              q,
              coral,
            ).paint(c, const Size(150, 160));
            expect(c.getSaveCount(), 1, reason: '${beat.element} $q $v');
            r.endRecording().dispose();
          }
        }
      }
    },
  );
}
