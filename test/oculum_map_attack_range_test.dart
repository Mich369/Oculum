import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/widgets/oculum_attack_planner.dart';

void main() {
  test('Map attack thresholds include the edge and reject excess', () {
    expect(OculumMapRange.values.map((e) => e.metres), [4, 16, 40, 60]);
    for (final band in OculumMapRange.values) {
      final metres = band.metres.toDouble();
      expect(band.reaches(metres), isTrue);
      expect(band.reaches(metres + .001), isFalse);
      expect(OculumMapRange.forDistance(metres), band);
    }
  });
  testWidgets(
    'Only mapped targets use ranges, custom Skill wins and changes update immediately',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final revision = ValueNotifier(0);
      addTearDown(revision.dispose);
      double? distance;
      Future<void> open({String? skill}) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: OculumAttackPlanner(
                targets: const {'a': 'Bersaglio'},
                choices: const [OculumAttackChoice('vc', 'VC', 1)],
                chance: (_, _) => null,
                mapRevision: revision,
                mapDistances: (tags) => {'a': ?distance},
                skillRange: skill,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      final choice = find.byKey(const ValueKey('attack-range-4'));
      bool canRoll() =>
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Dichiara e tira'),
              )
              .onPressed !=
          null;
      await open();
      expect(choice, findsNothing);
      expect(canRoll(), isTrue);
      distance = 4;
      revision.value++;
      await tester.pump();
      expect(choice, findsOneWidget);
      await tester.tap(choice);
      await tester.pumpAndSettle();
      distance = 16;
      revision.value++;
      await tester.pump();
      expect(find.textContaining('mancano 12.0 m'), findsOneWidget);
      expect(canRoll(), isFalse);
      await tester.tap(find.byKey(const ValueKey('attack-range-16')));
      await tester.pumpAndSettle();
      expect(canRoll(), isTrue);
      distance = 61;
      revision.value++;
      await tester.pump();
      expect(canRoll(), isFalse);
      await open(skill: 'Tecnica speciale 80 m');
      expect(choice, findsNothing);
      expect(find.text('Tecnica speciale 80 m'), findsOneWidget);
      expect(canRoll(), isTrue);
    },
  );
}
