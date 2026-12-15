import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  test(
    'Public VTT removes hidden tokens, private source IDs and local paths',
    () {
      final scene = OculumVttScene.empty();
      scene.tokens.addAll([
        {'id': 'hidden', 'hidden': true},
        {'id': 'off', 'visible': false},
        {
          'id': 'public',
          'monsterBookSourceId': 'secret',
          'fallenEyeTokenId': 'private',
          'spriteAssetPath': r'C:\private.png',
        },
        {
          'id': 'sprite',
          'spriteAssetPath': 'assets/oculum/home_art/monster.webp',
        },
      ]);
      final shared = scene.toJson(includePrivate: false)['tokens'] as List;
      expect(shared.map((t) => t['id']), ['public', 'sprite']);
      expect(shared.first, {'id': 'public'});
      expect(
        shared.last['spriteAssetPath'],
        'assets/oculum/home_art/monster.webp',
      );
      expect(scene.tokens.length, 4);
      expect(scene.tokens[2]['monsterBookSourceId'], 'secret');
    },
  );

  testWidgets(
    'Only Master toggles enemies. Selection preserves party, initiative and movement.',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final roster = state.masterInitiativeTokens as List;
      final hero = <String, dynamic>{
        'id': 'hero',
        'sheetTag': p.ownerTag(),
        'name': 'Hero',
        'side': 'ally',
        'x': .2,
        'y': .35,
        'size': 48,
        'movementUsedMeters': 7.0,
      };
      final enemies = [
        for (final tag in ['ENEMY', 'OTHER'])
          <String, dynamic>{
            'id': 'enemy-$tag',
            'sheetTag': tag,
            'name': 'Gambio',
            'side': 'enemy',
            'type': 'Mostro',
            'monsterBookSourceId': 'orea_gambio',
            'x': tag == 'ENEMY' ? .45 : .74,
            'y': .55,
            'size': 64,
            'visible': true,
          },
      ];
      state.updateOculumHomeUi(() {
        state.datiCaricati = true;
        state.localMapTokens.addAll([hero, ...enemies]);
      });
      final navigation = state.vaiAllaFunzione(page: 10) as Future<void>;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      await navigation;
      await tester.pump();
      Finder keyed(String id) => find.byKey(ValueKey(id));
      final panel = keyed('vtt_enemy_panel');
      final scroll = find
          .descendant(
            of: find.byKey(state.sheetScrollKey('map') as Key),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(panel, 150, scrollable: scroll);
      await tester.pump();
      await Scrollable.ensureVisible(tester.element(panel), alignment: .5);
      await tester.pump();
      expect(keyed('vtt_art_enemy-ENEMY'), findsOneWidget);
      expect(p.sheetMovement(0), greaterThan(6));
      Future<void> tap(String id) async {
        await tester.tap(keyed(id));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
      }

      await tap('vtt_enemy_select_all');
      // A context-menu selection only invalidates the canvas.
      state.vttSelectedTokenIds.clear();
      state.vttCanvasRevision.value++;
      await tester.pump();
      expect(
        tester.widget<Checkbox>(keyed('vtt_enemy_select_all')).value,
        isFalse,
      );
      expect(
        tester.widget<IconButton>(keyed('vtt_enemy_hide')).onPressed,
        isNull,
      );
      await tap('vtt_enemy_select_all');
      await tap('vtt_enemy_hide');
      expect(enemies.every((t) => t['hidden'] == true), isTrue);
      expect(oculumMapTokenPublic(hero), isTrue);
      final scene = (state.vttState as OculumVttState).activeScene;
      expect(
        (scene.toJson(includePrivate: false)['tokens'] as List).single['id'],
        'hero',
      );
      expect(roster.length, 3);
      expect(hero['movementUsedMeters'], 7);
      await tap('vtt_enemy_check_enemy-OTHER');
      await tap('vtt_enemy_show');
      expect(oculumMapTokenPublic(enemies.first), isTrue);
      expect(oculumMapTokenPublic(enemies.last), isFalse);
      state.masterInitiativeActiveIndex = 2;
      roster.first['status'] = 'ready';
      roster.last['status'] = 'active';
      p.turn();
      await tester.pump();
      expect(hero['movementUsedMeters'], 0);
      expect(scene.tokens.first['movementUsedMeters'], 0);
      state.updateOculumHomeUi(() => state.modalitaMaster = false);
      await tester.pump();
      expect(panel, findsNothing);
      expect(keyed('vtt_local_token_enemy-OTHER'), findsNothing);
      await closeFixture(tester, p);
    },
  );
}
