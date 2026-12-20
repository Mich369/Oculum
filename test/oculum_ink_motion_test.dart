import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/atlas.dart' hide main;
import 'package:oculum/fight/formation.dart';
import 'package:oculum/fight/motion.dart';
import 'package:oculum/fight/resolution.dart';
import 'package:oculum/fight/settings.dart';
import 'package:oculum/fight/stage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _actors = [
  Fighter(id: 'a', name: 'Fiamma', team: 'A', teamName: 'Ambra', color: coral),
  Fighter(id: 'b', name: 'Nube', team: 'B', teamName: 'Oceano', color: cyan),
  Fighter(id: 'c', name: 'Giada', team: 'B', teamName: 'Oceano', color: cyan),
  Fighter(id: 'd', name: 'Mora', team: 'C', teamName: 'Notte', color: purple),
];

FightBeat _strike(
  String target,
  Contact contact, {
  String group = 'g1',
  String element = 'fuoco',
  int loss = 0,
  List<Ward> wards = const [],
  String? id,
  Strike kind = Strike.magic,
}) => FightBeat(
  id: id ?? target,
  groupId: group,
  from: 'a',
  to: target,
  skill: 'Luce',
  element: element,
  kind: kind,
  contact: contact,
  hp: loss,
  wards: wards,
  attack: 21,
  natural: 14,
  defense: contact == Contact.pending
      ? null
      : contact == Contact.dodge
      ? 24
      : 12,
  defenseRoll: contact == Contact.pending
      ? null
      : contact == Contact.dodge
      ? 18
      : 6,
);

List<FightBeat> get _group => [
  _strike('b', Contact.hit, loss: 7),
  _strike(
    'c',
    Contact.absorbed,
    wards: [(purple: false, broken: true, amount: 8)],
  ),
  _strike('d', Contact.dodge),
];

void main() {
  test(
    'Every canonical material has a separate pigment and preserved spelling',
    () {
      expect(fightPigments.keys.toSet(), fightElementIds);
      expect(
        fightPigments.values.map((p) => p.body.toARGB32()).toSet(),
        hasLength(62),
      );
      expect(
        fightPigments.values.map((p) => p.brush).toSet().length,
        InkBrush.values.length,
      );
      expect(fightPigments['cura']!.body, healingGreen);
      expect(elementTitle('caos'), 'Chaos');
    },
  );

  test('Charges advance, peak before impact and settle with no drift', () {
    final g = ImpactGeometry(
      const Offset(200, 100),
      const Offset(620, 140),
      35,
      sourceRadius: 89,
      advance: 64,
      pullback: 7,
    );
    for (final kind in Strike.values) {
      final b = _strike('b', Contact.hit, kind: kind, loss: 5);
      final base = b.lead.toDouble();
      expect(g.launch(b, base + 300), TokenPose.still);
      expect(g.launch(b, base + 432).shift.dx, lessThan(0));
      expect(g.launch(b, base + 660).shift.dx, greaterThan(8));
      expect(g.launch(b, base + 1150), TokenPose.still);
      for (int n = 0; n < 1150; n += 7) {
        final pose = g.launch(b, base + n);
        expect(pose.label.distance, lessThanOrEqualTo(64.001));
        expect(pose.shift.dx.isFinite, isTrue);
        expect(g.launch(b, base + n, light: true).tilt, 0);
      }
    }
    expect(g.launch(_strike('b', Contact.pending), 432), TokenPose.still);
    final self = _strike('a', Contact.effect, kind: Strike.heal);
    expect(g.launch(self, 630), TokenPose.still);
  });

  test(
    'Ward impulse, real residual damage, parry and Riflessi have different timing',
    () {
      final g = ImpactGeometry(
        const Offset(20, 50),
        const Offset(240, 50),
        70,
        evade: const Offset(0, 42),
      );
      final past = _strike(
        'b',
        Contact.hit,
        loss: 4,
        wards: [
          (purple: true, broken: true, amount: 3),
          (purple: false, broken: true, amount: 2),
        ],
      );
      final absorbed = _group[1];
      final before = g.response(past, 846);
      expect(before.shift.dx, greaterThan(0));
      expect(g.response(past, 845).label, Offset.zero);
      expect(g.response(past, 1289).shift.dx, greaterThan(0));
      expect(g.response(past, 1630).shift, Offset.zero);
      expect(g.response(past, 1733).shift.dx, greaterThan(before.shift.dx));
      expect(g.response(absorbed, 1289), TokenPose.still);
      expect(g.response(_group.last, 820).shift.dy, 42);
      expect(
        g.response(_strike('b', Contact.parry), 852).shift.dy.abs(),
        lessThan(4),
      );
      for (final m in [
        Contact.pending,
        Contact.miss,
        Contact.resist,
        Contact.immune,
        Contact.stopped,
        Contact.effect,
      ]) {
        for (final time in [650.0, 815.0, 933.0]) {
          expect(g.response(_strike('b', m), time), TokenPose.still);
        }
      }
    },
  );

  test(
    'The flight path respects nearby allies, the HUD and the other seats',
    () {
      const field = Rect.fromLTWH(0, 90, 960, 330);
      final f = FightFormation(
        field: field,
        compact: false,
        groups: [
          ['a'],
          ['b'],
        ],
      );
      final saved = Map.of(f.centers);
      final p = f.centers['a']!, r = f.radii['a']!;
      final card = Rect.fromCenter(
        center: field.center,
        width: 170,
        height: 90,
      );
      final distance = f.runway('a', const Offset(1, 0), card);
      expect(distance, inInclusiveRange(42, 84));
      expect(p.dx + distance + 1.26 * r, lessThan(card.left));
      expect(f.centers, saved);
      final hurdle = Rect.fromLTWH(p.dx + 1.26 * r + 19, p.dy - 12, 11, 45);
      expect(f.runway('a', const Offset(1, 0), hurdle), closeTo(18, .01));
      expect(f.runway('a', Offset.zero, hurdle), 0);
      final maxY = f.runway('a', const Offset(0, 1), card);
      expect(p.dy + r * 1.65 + maxY, lessThanOrEqualTo(field.bottom + .01));
    },
  );

  testWidgets('No paint in the face or outside the active time of a wreath', (
    t,
  ) async {
    for (final detail in Detail.values) {
      final recorder = ui.PictureRecorder();
      final c = Canvas(recorder);
      final saved = c.getSaveCount();
      for (final p in fightPigments.values) {
        for (final v in [.0, .18, .48, .92, 1.0]) {
          paintFightCorona(c, const Offset(120, 120), 68, p, v, detail);
          expect(c.getSaveCount(), saved);
        }
      }
      final pic = recorder.endRecording();
      await t.runAsync(() async {
        final image = await pic.toImage(240, 240);
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        final bytes = data!.buffer.asUint8List();
        int filled = 0, inside = 0;
        for (int i = 0; i < 240 * 240; i++) {
          if (bytes[4 * i + 3] < 12) continue;
          filled++;
          if (Offset(i % 240 - 120.0, i ~/ 240 - 120.0).distance < 48) inside++;
        }
        expect(inside, 0);
        expect(filled, greaterThan(500));
        image.dispose();
        pic.dispose();
      });
    }
  });

  for (final flame in [true, false]) {
    testWidgets(
      'One launch fans out, three independent receipts, permissions and late replies $flame',
      (t) async {
        SharedPreferences.setMockInitialValues({});
        await fightSettings.load();
        fightSettings
          ..motion = true
          ..detail = Detail.full
          ..flame = flame;
        t.view.physicalSize = const Size(390, 844);
        t.view.devicePixelRatio = 1;
        final cues = <String>[], tapped = <String>[];
        Widget stage(
          List<FightBeat> beats, {
          bool hidden = false,
          bool ticker = true,
        }) => MaterialApp(
          home: TickerMode(
            enabled: ticker,
            child: EivaStage(
              actors: hidden ? _actors.take(3).toList() : _actors,
              active: 'a',
              events: beats,
              round: 1,
              onCue: cues.add,
              onTap: (a) => tapped.add(a.id),
            ),
          ),
        );
        await t.pumpWidget(stage([]));
        await t.pumpWidget(stage(_group));
        await t.pump();
        await t.pump(const Duration(milliseconds: 637));
        final layer =
            t.widget<FlightLayer>(find.byType(FlightLayer)).data as FlightBatch;
        expect(layer.effects.length, 3);
        expect(layer.effects.where((p) => p.showLaunch).length, 1);
        expect(cues.where((v) => v == 'el_fuoco'), hasLength(1));
        expect(cues.where((v) => v == 'magic'), hasLength(1));
        final origins = layer.effects.map((p) => p.pose!('a').shift).toSet();
        expect(origins, hasLength(1));
        expect(origins.first.distance, greaterThan(0));
        expect(find.byKey(const ValueKey(('outcome', 'b'))), findsNothing);
        final center = t.getCenter(
          find.byWidgetPredicate(
            (w) => w is Positioned && w.key == const ValueKey('a'),
          ),
        );
        await t.tapAt(center + origins.first);
        expect(tapped, ['a']);
        await t.pump(const Duration(milliseconds: 230));
        for (final target in ['b', 'c', 'd']) {
          expect(find.byKey(ValueKey(('outcome', target))), findsOneWidget);
        }
        expect(find.text('Riflessi'), findsOneWidget);
        expect(find.text('−7 PV'), findsOneWidget);
        expect(find.text('S −8'), findsOneWidget);
        await t.pump(const Duration(milliseconds: 220));
        expect(find.text('S −8 !'), findsOneWidget);
        await t.pump(const Duration(seconds: 2));
        await t.pumpWidget(stage(_group.reversed.toList()));
        expect(cues.where((v) => v == 'shatter'), hasLength(1));
        expect(cues.where((v) => v == 'dodge'), hasLength(1));
        expect(find.text('Rotto · 0 PV persi'), findsOneWidget);
        expect(find.text('FIAMMA   /   3 BERSAGLI'), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('eiva_group')));
        await t.pump();
        expect(find.byKey(const ValueKey('eiva_group_panel')), findsOneWidget);
        expect(find.textContaining('Scudo −8 · rotto'), findsOneWidget);
        expect(find.textContaining('Difesa 24'), findsOneWidget);
        await t.pumpWidget(stage(_group, hidden: true));
        expect(find.textContaining('Difesa 24'), findsNothing);
        expect(find.text('Mora'), findsNothing);
        expect(find.text('FIAMMA   /   2 BERSAGLI'), findsOneWidget);
        await t.pumpWidget(stage(_group, hidden: true, ticker: false));
        final before = cues.length;
        await t.pumpWidget(
          stage([
            _strike('b', Contact.hit, loss: 4, id: 'hidden'),
          ], ticker: false),
        );
        await t.pump(const Duration(milliseconds: 900));
        await t.pumpWidget(
          stage([_strike('b', Contact.hit, loss: 4, id: 'hidden')]),
        );
        await t.pump(const Duration(seconds: 2));
        expect(cues, hasLength(before));
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
