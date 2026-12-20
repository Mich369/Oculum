import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/widgets/oculum_attack_planner.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  testWidgets(
    'Token tap preselects the exact target and rejects a stale heal',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final tokens = state.masterInitiativeTokens as List;
      state.masterInitiativeActiveIndex = 0;
      for (final t in tokens) {
        t['fightInstanceId'] = 'f1';
      }
      state.updateOculumHomeUi(() {
        state.datiCaricati = true;
        state.linguaInglese = false;
      });
      final navigation = state.vaiAllaFunzione(page: 10) as Future<void>;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      await navigation;
      final marker = <String, dynamic>{
        'id': 'map-target',
        'sheetTag': 'OTHER',
        'name': 'Altro nemico',
        'x': .42,
        'y': .5,
        'size': 64,
        'shape': 'hex',
        'visible': true,
        'movementMaxMeters': 30,
      };
      state.updateOculumHomeUi(() {
        state.vttTool = OculumVttTool.select;
        state.localMapTokens.add(<String, dynamic>{
          ...marker,
          'id': 'source',
          'sheetTag': p.ownerTag(),
          'name': 'Eroe',
          'x': .1,
          'elevationMeters': 65,
        });
        state.localMapTokens.add(marker);
      });
      await tester.pump();
      final token = find.byKey(const ValueKey('vtt_local_token_map-target'));
      final scroll = find
          .descendant(
            of: find.byKey(state.sheetScrollKey('map') as Key),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(token, 150, scrollable: scroll);
      await tester.pump();
      await Scrollable.ensureVisible(tester.element(token), alignment: .5);
      await tester.pump();
      Future<void> tap(Finder f) async {
        await tester.tap(f);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
      }

      final attack = find.byKey(const ValueKey('vtt_target_attack'));
      final heal = find.byKey(const ValueKey('vtt_target_heal'));
      await tap(token);
      expect(attack, findsOneWidget);
      await tap(attack);
      expect(
        tester
            .widget<OculumAttackPlanner>(find.byType(OculumAttackPlanner))
            .initialTarget,
        'OTHER',
      );
      expect(find.textContaining('Fuori gittata'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Dichiara e tira'),
            )
            .onPressed,
        isNull,
      );
      state.localMapTokens.first['elevationMeters'] = 0;
      state.vttCanvasRevision.value++;
      await tester.pump();
      expect(find.textContaining('Fuori gittata'), findsNothing);
      Navigator.of(tester.element(find.byType(OculumAttackPlanner))).pop();
      await tester.pumpAndSettle();
      state.localMapTokens.removeAt(0);
      marker['sheetTag'] = p.ownerTag();
      marker['name'] = 'Eroe';
      state.currentHpController.text = '5';
      await tap(token);
      expect(attack, findsNothing);
      await tap(heal);
      await tester.enterText(find.byType(TextField).last, '2');
      tokens.first['fightInstanceId'] = 'f2';
      await tap(find.text('Conferma cura'));
      expect(state.currentHpController.text, '5');
      await tap(token);
      await tap(heal);
      await tester.enterText(find.byType(TextField).last, '2');
      await tap(find.text('Conferma cura'));
      await tester.pumpAndSettle();
      expect(
        state.currentHpController.text,
        '7',
        reason: '${state.logEventi.take(6)} ${state.activeStructuredEffects}',
      );
      await closeFixture(tester, p);
    },
  );
}
