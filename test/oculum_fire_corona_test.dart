import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/atelier.dart' show EivaAtelier;
import 'package:oculum/fight/motion.dart';
import 'package:oculum/fight/resolution.dart';
import 'package:oculum/fight/settings.dart';
import 'package:oculum/fight/stage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _actors = [
  Fighter(id: 'a', name: 'Sole', team: 'A', teamName: 'Alba', color: mint),
  Fighter(id: 'b', name: 'Notte', team: 'B', teamName: 'Vespro', color: coral),
];
const _hit = FightBeat(
  id: '1',
  from: 'a',
  to: 'b',
  kind: Strike.magic,
  element: 'fuoco',
  contact: Contact.hit,
  hp: 8,
  attack: 21,
  defense: 16,
);
const _pending = FightBeat(
  id: '1',
  from: 'a',
  to: 'b',
  kind: Strike.magic,
  element: 'fiamma',
  contact: Contact.pending,
);
Widget _stage(
  List<FightBeat> events, {
  List<String>? cues,
  List<String>? taps,
  bool hide = false,
  bool reduced = false,
  ValueNotifier<bool>? graphics,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduced),
    child: EivaStage(
      actors: hide ? _actors.take(1).toList() : _actors,
      round: 1,
      active: 'a',
      events: events,
      graphics: graphics,
      onCue: (cue) => cues?.add(cue),
      onTap: (actor) => taps?.add(actor.id),
      setBackdrop: () {},
    ),
  ),
);
FlightBatch _layer(WidgetTester t) =>
    t.widget<FlightLayer>(find.byType(FlightLayer)).data as FlightBatch;

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await fightSettings.load();
    final s = fightSettings;
    final before = (s.motion, s.speed, s.detail, s.flame);
    addTearDown(() {
      s
        ..motion = before.$1
        ..speed = before.$2
        ..detail = before.$3
        ..flame = before.$4;
    });
    fightSettings
      ..motion = true
      ..speed = 1
      ..detail = Detail.light
      ..flame = false;
  });

  for (final speed in [1.0, 1.5, 2.0, 3.0]) {
    testWidgets(
      'Attesa +150 ms reali, nessuna attesa in più per i comandi a ${speed}x',
      (t) async {
        final phone = speed >= 2;
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = phone
            ? const Size(390, 844)
            : const Size(1152, 648);
        addTearDown(t.view.reset);
        fightSettings
          ..flame = phone
          ..detail = phone ? Detail.light : Detail.full
          ..speed = speed;
        final cues = <String>[], taps = <String>[];
        await t.pumpWidget(_stage([]));
        await t.pumpWidget(_stage([_pending], cues: cues, taps: taps));
        await t.pump();
        // AnimationController reports completion strictly after its duration.
        await t.pump(
          Duration(milliseconds: (300 / speed).round(), microseconds: 1),
        );
        expect(find.byTooltip('Salta effetti'), findsNothing);
        expect(find.byTooltip('Sfondo del Master'), findsOneWidget);
        await t.pump(const Duration(microseconds: 149998));
        final p = _layer(t).effects.single;
        expect(p.pendingEmbers, isTrue);
        await t.tapAt(t.getTopLeft(find.byType(FlightLayer)) + p.geo.a);
        expect(taps, ['a']);
        await t.pump(const Duration(microseconds: 2));
        expect(find.byType(FlightLayer), findsNothing);
        expect(cues, ['magic', 'el_fuoco']);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('Risposta senza doppio lancio, nessuna coda sul bersaglio', (
    t,
  ) async {
    final cues = <String>[];
    await t.pumpWidget(_stage([]));
    await t.pumpWidget(_stage([_pending], cues: cues));
    await t.pump();
    await t.pump(const Duration(milliseconds: 380));
    expect(_layer(t).effects.single.pendingEmbers, isTrue);
    await t.pumpWidget(_stage([_hit], cues: cues));
    await t.pumpWidget(_stage([_hit], cues: cues));
    final effect = _layer(t).effects.single;
    expect(effect.pendingEmbers, isFalse);
    expect(effect.start, 300);
    await t.pump(const Duration(milliseconds: 499));
    expect(cues, ['magic', 'el_fuoco']);
    await t.pump(const Duration(milliseconds: 1));
    expect(cues, ['magic', 'el_fuoco', 'hit']);
    await t.pump(const Duration(milliseconds: 850, microseconds: 1));
    expect(find.byType(FlightLayer), findsNothing);
  });

  testWidgets('Una corona in attesa scompare alla revoca della visibilità', (
    t,
  ) async {
    await t.pumpWidget(_stage([]));
    await t.pumpWidget(_stage([_pending]));
    await t.pump();
    await t.pump(const Duration(milliseconds: 340));
    expect(_layer(t).effects.single.pendingEmbers, isTrue);
    await t.pumpWidget(_stage([_pending], hide: true));
    expect(find.byType(FlightLayer), findsNothing);
    await t.pumpWidget(_stage([_pending]));
    expect(find.byType(FlightLayer), findsNothing);
  });

  testWidgets(
    'Originale fino alla sfumatura, poi 150 ms in più solo sul lanciatore di Fuoco',
    (t) async {
      const center = Offset(120, 120), size = Size(240, 240);
      const r = 66.0;
      final geo = ImpactGeometry(center, center, r);
      Future<List<int>> raster(void Function(Canvas) draw) async {
        final recorder = ui.PictureRecorder();
        draw(Canvas(recorder));
        final picture = recorder.endRecording();
        return (await t.runAsync(() async {
          final image = await picture.toImage(240, 240);
          final data = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          final result = data!.buffer.asUint8List();
          image.dispose();
          picture.dispose();
          return result;
        }))!;
      }

      for (final detail in Detail.values) {
        FlightPainter paint(
          double at, {
          double speed = 1,
          String element = 'fuoco',
        }) {
          final beat = FightBeat(
            id: 'isolated',
            from: 'a',
            to: 'b',
            kind: Strike.magic,
            element: element,
            contact: Contact.miss,
          );
          return FlightPainter(
            AlwaysStoppedAnimation(at / beat.length),
            beat,
            geo,
            detail,
            coral,
            speed: speed,
            pose: (_) => TokenPose.still,
          );
        }

        for (final at in [120.0, 300.0, 496.0]) {
          final p = paint(at);
          final phase = at * .03 / 24;
          final expected = await raster((canvas) {
            if (detail != Detail.light) {
              p.glow(canvas, center, r * 1.65, p.ink, .235 * sin(phase * pi));
            }
            paintFightCorona(
              canvas,
              center,
              r,
              fightPigments['fuoco']!,
              phase,
              detail,
            );
          });
          expect(
            await raster((c) => p.paint(c, size)),
            orderedEquals(expected),
          );
        }
        expect(
          await raster((c) => paint(801, element: 'lava').paint(c, size)),
          everyElement(0),
        );
        for (final speed in [1.0, 1.5, 2.0, 3.0]) {
          final end = 800 + speed * 150;
          final late = await raster(
            (c) => paint(end - 20 * speed, speed: speed).paint(c, size),
          );
          expect(late.any((n) => n > 0), isTrue);
          expect(
            await raster((c) => paint(end, speed: speed).paint(c, size)),
            everyElement(0),
          );
        }
      }
    },
  );
  testWidgets('Modalità rapida, motion off, accessibilità e Salta effetti', (
    t,
  ) async {
    fightSettings.speed = 3;
    final graphics = ValueNotifier(true);
    addTearDown(graphics.dispose);
    int id = 0;
    Widget strike({bool reduced = false}) => _stage(
      [
        FightBeat(
          id: '${++id}',
          from: 'a',
          to: 'b',
          kind: Strike.magic,
          element: 'fuoco',
          contact: Contact.pending,
        ),
      ],
      graphics: graphics,
      reduced: reduced,
    );
    await t.pumpWidget(_stage([]));
    await t.pumpWidget(strike());
    await t.pump();

    await t.tap(find.byTooltip('Salta effetti'));
    await t.pump();
    expect(find.byType(FlightLayer), findsNothing);
    await t.pumpWidget(strike());
    graphics.value = false;
    await t.pump();
    expect(find.byType(FlightLayer), findsNothing);
    graphics.value = true;
    fightSettings.motion = false;
    await t.pumpWidget(strike());
    expect(find.byType(FlightLayer), findsNothing);
    fightSettings.motion = true;
    await t.pumpWidget(strike(reduced: true));
    expect(find.byType(FlightLayer), findsNothing);
  });

  testWidgets(
    'Nella prova il lancio è unico, il colpo non brucia chi schiva o assorbe',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1152, 720);
      addTearDown(t.view.reset);
      final sounds = <String>[];
      await t.pumpWidget(EivaAtelier(onCue: sounds.add));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('ink_apply')));
      await t.pumpAndSettle();
      final play = find.byKey(const ValueKey('sample_play'));
      await t.tap(play);
      await t.pump();
      await t.pump(const Duration(milliseconds: 890));
      final layer = _layer(t);
      expect(layer.effects.singleWhere((p) => p.showLaunch).beat.from, '0');
      expect(layer.effects.where((p) => p.pendingEmbers), isEmpty);
      final actors = t.widget<EivaStage>(find.byType(EivaStage)).actors;
      expect(actors.singleWhere((a) => a.id == '7').hp, 66);
      expect(actors.singleWhere((a) => a.id == '4').oculum, 15);
      expect(sounds.where((s) => s == 'el_fuoco'), hasLength(1));
      expect(play.hitTestable(), findsOneWidget);
      await t.tap(play);
      await t.pump();
      expect(_layer(t).effects.where((p) => p.pendingEmbers), isEmpty);
      expect(_layer(t).effects.last.beat.element, 'fulmine');
      await t.pumpAndSettle();
    },
  );
}
