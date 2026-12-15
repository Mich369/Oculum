import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  testWidgets('Rito changes element with Art and unlocks three stale slots', (
    tester,
  ) async {
    final (state, p) = await mountFight(tester);
    state.tutorialArtName = oculumStarterWaterArt().nome;
    p.creationDraft['element'] = 'acqua';
    p.creationDraft['skills'] = oculumStarterWaterArt().skills
        .take(3)
        .map((s) => s.nome)
        .toList();
    p.creationDraft['step'] = 5;
    p.showTutorial();
    await tester.pumpAndSettle();
    final art = find.byWidgetPredicate(
      (w) =>
          w is DropdownButtonFormField<String> &&
          w.initialValue == oculumStarterWaterArt().nome,
    );
    final fire = oculumStarterElementArt('fuoco').nome;
    tester.widget<DropdownButtonFormField<String>>(art).onChanged!(fire);
    await tester.pumpAndSettle();
    expect(p.creationDraft['element'], 'fuoco');
    expect(p.creationDraft['skills'], isEmpty);
    expect(
      p.creationPool().any((s) => s.nome == oculumElementalDart('fuoco').nome),
      isTrue,
    );
    final sheet = p.snapshot();
    state.tutorialArtName = oculumStarterRockArt().nome;
    p.load(sheet);
    expect(state.tutorialArtName, fire);
    Navigator.of(
      tester.element(find.byKey(const ValueKey('creation_completion'))),
    ).pop();
    await tester.pumpAndSettle();
    await closeFixture(tester, p);
  });
  testWidgets(
    'Rito ignores inaccessible selections without locking player out',
    (tester) async {
      final (state, p) = await mountFight(tester);
      p.creationDraft['skills'] = ['removed1', 'removed2', 'removed3'];
      p.creationDraft['step'] = 5;
      p.showTutorial();
      await tester.pumpAndSettle();
      expect(find.text('Scegli 3 Skill iniziali · 0/3'), findsOneWidget);
      expect(
        tester
            .widgetList<Checkbox>(find.byType(Checkbox))
            .where((c) => c.onChanged != null)
            .length,
        greaterThanOrEqualTo(3),
      );
      Navigator.of(
        tester.element(find.byKey(const ValueKey('creation_completion'))),
      ).pop();
      await tester.pumpAndSettle();
      await closeFixture(tester, p);
    },
  );
}
