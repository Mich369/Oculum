import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/atelier.dart' show EivaAtelier;
import 'package:oculum/fight/stage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Due visuali di prova, un solo esito e nessun dato salvato', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1440, 810);
    addTearDown(t.view.reset);
    final sounds = <String>[];
    await t.pumpWidget(EivaAtelier(onCue: sounds.add));
    await t.pumpAndSettle();
    final finder = find.byType(EivaStage);
    EivaStage scene() => t.widget<EivaStage>(finder.first);
    Future<void> tap(Finder what) async {
      await t.ensureVisible(what);
      await t.pump();
      expect(what.hitTestable(), findsOneWidget);
      await t.tap(what);
      await t.pump();
      await t.pump(const Duration(milliseconds: 450));
      expect(t.takeException(), isNull);
    }

    Finder key(String k) => find.byKey(ValueKey(k));
    final prefs = scene().previewSettings!;
    final own = scene().inkScope;
    expect(scene().viewerTeam, 'A');
    await tap(key('ink_pair_Iris'));
    await tap(key('eiva_team_B'));
    await tap(key('ink_pair_Ambra'));
    await tap(key('ink_field'));
    await tap(key('ink_source_colour'));
    await tap(key('ink_pair_Abissi'));
    await tap(key('ink_apply'));
    final a = prefs.look(own);
    expect(a.teams['A']!.first.toARGB32(), 0xffdba8ff);
    expect(a.teams['B']!.first.toARGB32(), 0xffffe599);
    expect(a.base!.first.toARGB32(), 0xff076d7e);
    await tap(key('sample_view_B'));
    final other = scene().inkScope;
    expect(other, isNot(own));
    expect(prefs.look(other).base, isNull);
    await tap(key('eiva_team_B'));
    await tap(key('ink_pair_Aurora'));
    await tap(key('ink_apply'));
    expect(prefs.look(other).teams['B']!.first.toARGB32(), 0xffe6f681);
    expect(prefs.look(own), same(a));
    await tap(key('sample_view_both'));
    expect(finder, findsNWidgets(2));
    await tap(find.text('Tre + neutrali'));
    await tap(find.text('Prova un colpo'));
    await t.pump(const Duration(milliseconds: 450));
    final scenes = t.widgetList<EivaStage>(finder).toList();
    expect(scenes.map((s) => s.inkScope), [own, other]);
    expect(scenes.first.events, same(scenes.last.events));
    expect(scenes.first.events, hasLength(3));
    expect(
      scenes.first.actors.map((a) => a.id),
      scenes.last.actors.map((a) => a.id),
    );
    expect(scenes.first.actors.map((a) => a.team).toSet(), {
      'A',
      'B',
      'C',
      'N',
    });
    for (final board in scenes) {
      expect(board.actors.singleWhere((f) => f.id == '7').hp, 66);
      expect(board.actors.singleWhere((f) => f.id == '4').oculum, 15);
      expect(board.actors.singleWhere((f) => f.id == '5').hp, 67);
    }
    expect(sounds.where((n) => n == 'el_fuoco'), hasLength(1));
    expect(sounds.where((n) => n == 'dodge'), hasLength(1));
    // Test a resize in the middle of a volley. Only the presentation changes.
    for (final dim in [
      const Size(390, 844),
      const Size(844, 390),
      const Size(320, 568),
    ]) {
      t.view.physicalSize = dim;
      await t.pump();
      expect(finder, findsOneWidget);
      expect(key('sample_view_both'), findsNothing);
      expect(t.takeException(), isNull);
      await tap(key('sample_view_A'));
      expect(scene().inkScope, own);
      expect(prefs.look(own), same(a));
      expect(scene().actors.singleWhere((f) => f.id == '7').hp, 66);
      await tap(key('sample_view_B'));
      expect(scene().inkScope, other);
    }
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    // A view change and the team switch must never replenish a shield.
    int hp(int i) => scene().actors.singleWhere((f) => f.id == '$i').hp!;
    final play = key('sample_play');
    await tap(find.text('Due squadre'));
    expect(hp(7), 66);
    await tap(play);
    await t.pumpAndSettle();
    expect(hp(7), 58);
    expect(scene().actors.singleWhere((f) => f.id == '4').oculum, 0);
    expect(scene().actors.singleWhere((f) => f.id == '4').shield, 8);
    expect(hp(4), 78);
    expect(sounds.where((n) => n == 'break'), hasLength(1));
    await tap(play);
    await t.pump(const Duration(milliseconds: 450));
    expect(hp(7), 50);
    expect(scene().actors.singleWhere((f) => f.id == '4').shield, 0);
    expect(
      hp(4),
      78,
      reason: 'Lo scudo si rompe prima di applicare il residuo',
    );
    await t.pump(const Duration(milliseconds: 460));
    expect(hp(4), 74);
    expect(sounds.where((n) => n == 'shatter'), hasLength(1));
    await t.pumpAndSettle();
    await tap(find.text('Prova una cura'));
    await t.pumpAndSettle();
    expect(hp(7), 62);
    expect(hp(4), 78);
    expect(scene().actors.singleWhere((f) => f.id == '4').shield, 0);
    await tap(find.text('Ricomincia prova'));
    expect(hp(7), 74);
    expect(scene().actors.singleWhere((f) => f.id == '4').oculum, 27);
    expect(scene().events, isEmpty);
    expect(prefs.look(own), same(a));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
    expect(t.takeException(), isNull);
  });
}
