import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/stage.dart';
import 'package:oculum/fight/field_ink.dart';
import 'package:oculum/fight/bezel.dart';
import 'package:oculum/fight/settings.dart';
import 'package:oculum/fight/motion.dart';

void main() {
  testWidgets(
    'A still portrait refreshes independently of HP, team and input',
    (tester) async {
      tester.view.physicalSize = const Size(960, 540);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final settings = FightSettings();
      addTearDown(settings.dispose);
      final tapped = <String>[];
      const first = AssetImage('assets/fight/eiva_1.webp');
      const next = AssetImage('assets/fight/eiva_3.webp');
      Widget scene({
        ImageProvider? pic = first,
        Color team = mint,
        int hp = 16,
        bool able = true,
        bool editing = false,
        double pixelRatio = 1,
      }) => MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(devicePixelRatio: pixelRatio),
              child: EivaStage(
                key: ValueKey(editing),
                backdrop: first,
                actors: [
                  Fighter(
                    id: 'x',
                    name: 'Arene',
                    team: 'A',
                    teamName: 'Alghe',
                    hp: hp,
                    maxHp: 20,
                    portrait: pic,
                    color: team,
                    canAct: able,
                  ),
                  const Fighter(
                    id: 'y',
                    name: 'Boreale',
                    team: 'B',
                    teamName: 'Coralli',
                    hp: 16,
                    maxHp: 20,
                    color: coral,
                  ),
                ],
                active: 'y',
                round: 2,
                events: const [],
                previewSettings: settings,
                openEditor: editing,
                demo: true,
                onTap: (f) => tapped.add(f.name),
              ),
            ),
          ),
        ),
      );
      final shots = find.descendant(
        of: find.byType(EivaStage),
        matching: find.byType(SnapshotWidget),
      );
      final vignette = find.byWidgetPredicate((w) {
        if (w is! DecoratedBox || w.decoration is! BoxDecoration) return false;
        final gradient = (w.decoration as BoxDecoration).gradient;
        return gradient is RadialGradient && gradient.radius == .85;
      });
      await tester.pumpWidget(scene(pic: null));
      expect(vignette, findsNothing);
      expect(shots, findsNothing);
      final context = tester.element(find.byType(EivaStage));
      await tester.runAsync(() async {
        await precacheImage(first, context);
        await precacheImage(next, context);
      });
      await tester.pumpWidget(scene());
      await tester.pumpAndSettle();
      expect(shots, findsOneWidget);
      final face = tester.element(shots);
      await tester.tap(shots);
      await tester.pump();
      expect(tapped, ['Arene']);
      await tester.pumpWidget(scene(hp: 11));
      expect(tester.element(shots), same(face));
      expect(find.text('11 PV'), findsWidgets);
      await tester.pumpWidget(scene(team: Colors.orange));
      expect(tester.element(shots), isNot(same(face)));
      final tinted = tester.element(shots);
      await tester.pumpWidget(scene(team: Colors.orange, pic: next));
      expect(tester.element(shots), isNot(same(tinted)));
      final second = tester.element(shots);
      await tester.pumpWidget(
        scene(team: Colors.orange, pic: next, able: false),
      );
      expect(tester.element(shots), isNot(same(second)));
      final down = tester.element(shots);
      await tester.pumpWidget(scene(pic: first, able: true));
      expect(tester.element(shots), isNot(same(down)));
      await tester.pumpWidget(scene(pixelRatio: 8));
      expect(shots, findsNothing);
      settings.motion = false;
      await tester.pumpWidget(scene());
      expect(shots, findsNothing);
      settings.motion = true;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(scene());
      expect(shots, findsNothing);
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      await tester.pumpWidget(scene());
      expect(shots, findsOneWidget);
      settings.detail = Detail.balanced;
      await tester.pumpWidget(scene());
      expect(shots, findsNothing);
      expect(vignette, findsOneWidget);
      settings.detail = Detail.full;
      await tester.pumpWidget(scene());
      await tester.pumpAndSettle();
      expect(shots, findsNothing);
      expect(vignette, findsOneWidget);
      settings.detail = Detail.light;
      const scheme = InkRamp(Color(0xff563010), Color(0xffe18581));
      settings.setLook(
        'guest',
        const FieldInk(base: scheme, teams: {'A': scheme}),
        inMemory: true,
      );
      await tester.pumpWidget(scene());
      expect(vignette, findsOneWidget);
      final painted = find.byWidgetPredicate(
        (w) =>
            w is CustomPaint &&
            w.foregroundPainter is TokenBezel &&
            (w.foregroundPainter as TokenBezel).ink == scheme,
      );
      expect(painted, findsOneWidget);
      expect(shots, findsOneWidget);
      await tester.pumpWidget(scene(editing: true));
      await tester.pumpAndSettle();
      expect(vignette, findsOneWidget);
      expect(painted, findsWidgets);
      expect(shots, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );
}
