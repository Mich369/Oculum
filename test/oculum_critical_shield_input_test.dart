import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart' show oculumLunarCrystalIds;
import 'package:oculum/widgets/oculum_quick_edit_eye.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  testWidgets(
    'A 320 px il campo critico rispetta i cristalli e lascia liberi gli altri scudi',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final current = <String, dynamic>{
        ...p.snapshot(),
        'monsterBookSourceId': 'mostro_lunare',
        'planarRuntime': {
          'lunarCrystals': {
            for (final (i, id) in oculumLunarCrystalIds.indexed)
              id: i < 2 ? 3 : 0,
          },
        },
        'scudoCritico': 0,
        'scudo': '28',
        'scudoOculum': '33',
        'scudoOculumMax': '70',
      };
      state.schedePersonaggio[0] = current;
      p.load(current);
      tester.view.physicalSize = const Size(320, 680);
      state.updateOculumHomeUi(() {
        state.datiCaricati = true;
      });
      await tester.pump();
      expect(find.byType(OculumQuickEditEyeButton), findsOneWidget);
      await tester.ensureVisible(find.byType(OculumQuickEditEyeButton));
      await tester.tap(find.byType(OculumQuickEditEyeButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final dialog = find.byType(Dialog);
      expect(dialog, findsOneWidget);
      final list = find.descendant(of: dialog, matching: find.byType(ListView));
      Finder field(TextEditingController c) => find.descendant(
        of: dialog,
        matching: find.byWidgetPredicate(
          (w) => w is TextField && w.controller == c,
        ),
      );
      final critical = field(state.scudoCriticoController);
      for (
        var n = 0;
        n < 15 && critical.hitTestable().evaluate().isEmpty;
        n++
      ) {
        await tester.drag(list, const Offset(0, -176));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(critical.hitTestable(), findsOneWidget);
      await tester.enterText(critical, '99');
      await tester.pump();
      expect(state.scudoCriticoController.text, '1');
      expect(p.criticalShieldTotal(), 3);
      expect(p.snapshot()['scudoCritico'], '1');
      await tester.enterText(critical, '');
      await tester.enterText(critical, '2');
      await tester.pump();
      expect(state.scudoCriticoController.text, '1');
      expect(p.criticalShieldTotal(), 3);
      await tester.enterText(field(state.scudoController), '121');
      await tester.enterText(field(state.scudoOculumController), '63');
      await tester.pump();
      expect(state.scudoController.text, '121');
      expect(state.scudoOculumController.text, '63');
      expect(state.scudoOculumMaxController.text, '70');
      expect(p.criticalShieldTotal(), 3);
      Finder linked(int n) => find.descendant(
        of: critical,
        matching: find.textContaining(n == 1 ? '1 collegato' : '$n collegati'),
      );
      expect(linked(2), findsOneWidget);
      final tag = p.ownerTag();
      Future<void> updateCrystals(int count, {String? ordinary}) async {
        expect(
          p.receiveStaffSheet({
            'senderRole': 'sheetEdit',
            'authenticatedRole': 'master',
            'sheetId': tag,
            'ownerTag': tag,
            'targetTags': [tag],
            'sheet': {
              'scudo': ?ordinary,
              'planarRuntime': {
                'lunarCrystals': {
                  for (final (i, id) in oculumLunarCrystalIds.indexed)
                    id: i < count ? 3 : 0,
                },
              },
            },
          }),
          isTrue,
        );
        await tester.pump();
      }

      // The crystal patch must not revert either unrelated edit.
      await updateCrystals(4);
      expect(p.criticalShieldTotal(), 3);
      expect(state.scudoCriticoController.text, '0');
      expect(linked(3), findsOneWidget);
      expect(state.scudoController.text, '121');
      expect(state.scudoOculumController.text, '63');
      expect(state.scudoOculumMaxController.text, '70');

      // Personal value unchanged. The open label must still refresh.
      await updateCrystals(1);
      expect(linked(1), findsOneWidget);
      expect(p.criticalShieldTotal(), 1);
      expect(state.scudoCriticoController.text, '0');

      // Keep a newly entered personal shield, but accept an explicit
      // staff edit of the ordinary shield even if it matches the old value.
      await tester.enterText(critical, '1');
      await tester.enterText(field(state.scudoController), '167');
      await updateCrystals(2, ordinary: '121');
      expect(linked(2), findsOneWidget);
      expect(state.scudoController.text, '121');
      expect(state.scudoOculumController.text, '63');
      expect(state.scudoCriticoController.text, '1');
      expect(p.criticalShieldTotal(), 3);
      await tester.tap(find.text('Conferma modifiche'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(dialog, findsNothing);
      expect(tester.takeException(), isNull);
      await closeFixture(tester, p);
    },
  );
}
