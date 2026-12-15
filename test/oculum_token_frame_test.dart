import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/widgets/oculum_monster_theme.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  test('Public team colors use an unambiguous participant tag', () {
    final pawn = <String, dynamic>{
      'id': 'map',
      'sheetTag': 'FOE',
      'side': 'ally',
    };
    final rival = {
      'id': 'FOE',
      'fightTeamId': 'team:x',
      'fightTeamColorArgb': 0xffae72dc,
    };
    Color team(List roster) =>
        oculumMapTeamColor(pawn, roster, fallback: Colors.black);
    expect(team([rival]), const Color(0xffae72dc));
    expect(team([rival, rival]), Colors.greenAccent);
    expect(
      team([
        {...rival, 'mapTokenId': 'different'},
      ]),
      Colors.greenAccent,
    );
    expect(
      team([
        {...rival, 'sheetTag': 'different'},
      ]),
      Colors.greenAccent,
    );
  });

  testWidgets(
    'Only a revealed Fight creature shares its selected illustration',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final sheet = state.schedePersonaggio.first as Map<String, dynamic>;
      const variant = 'monster/orea_gambio/ink_gelso_ambra';
      sheet['monsterBookSourceId'] = 'orea_gambio';
      sheet['monsterAppearance'] = {'themeId': variant};
      final pawn = <String, dynamic>{
        'id': p.ownerTag(),
        'sheetTag': p.ownerTag(),
        'side': 'enemy',
        'type': 'Mostro',
        'name': 'Gambio',
        'nameRevealed': true,
      };
      Map shared(Map<String, dynamic> token) =>
          (p.publicEncounter({
                        'id': 'test',
                        'tokens': [token],
                      })['tokens']
                      as List)
                  .single
              as Map;
      final public = shared(pawn);
      expect(
        public['spriteAssetPath'],
        oculumMonsterThemeById(variant)!.illustration,
      );
      expect(public, isNot(contains('monsterAppearance')));
      expect(public, isNot(contains('grade')));
      expect(shared({...pawn, 'nameRevealed': false})['spriteAssetPath'], '');
      expect(
        shared({...pawn, 'forgottenByBalena': true})['spriteAssetPath'],
        '',
      );
      expect(
        shared({...pawn, 'imageBase64': 'portrait'})['imageBase64'],
        'portrait',
      );
      await closeFixture(tester, p);
    },
  );

  testWidgets('A local nickname cannot reveal a hidden Fight illustration', (
    tester,
  ) async {
    final (state, p) = await mountFight(tester);
    state.modalitaMaster = false;
    state.encounterPlayerIdentities['ENEMY'] = <String, dynamic>{
      'name': 'Sconosciuto',
    };
    final pawn = <String, dynamic>{
      'id': 'ENEMY',
      'side': 'enemy',
      'name': '???',
      'monsterBookId': 'orea_gambio',
    };
    final navigator = Navigator.of(tester.element(find.byType(OculumHomePage)));
    unawaited(
      navigator.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(body: p.playerEncounterStage([pawn])),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final avatar = find.byKey(const ValueKey('encounter-avatar-ENEMY'));
    expect(avatar, findsOneWidget);
    expect(
      find.descendant(of: avatar, matching: find.byType(Image)),
      findsNothing,
    );
    expect(pawn['name'], '???');
    navigator.pop();
    await tester.pumpAndSettle();
    await closeFixture(tester, p);
  });

  test('A pasted portrait cannot dye an enemy or override a Fight team', () {
    final token = <String, dynamic>{
      'id': 'map',
      'side': 'enemy',
      'colorArgb': 0xff55eeee,
    };
    expect(
      oculumMapTeamColor(token, [], fallback: Colors.black),
      Colors.redAccent,
    );
    expect(
      oculumMapTeamColor(token, [
        {'mapTokenId': 'map', 'fightTeamColorArgb': 0xffa877ef},
      ], fallback: Colors.black),
      const Color(0xffa877ef),
    );
    expect(token['colorArgb'], 0xff55eeee);
  });

  testWidgets(
    'A Master sees the correct creature in the Fight strip without a portrait',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final enemy = state.masterInitiativeTokens[1] as Map<String, dynamic>;
      enemy.addAll({
        'monsterBookId': 'orea_gambio',
        'grade': 2,
        'name': 'Gambio',
      });
      final navigator = Navigator.of(
        tester.element(find.byType(OculumHomePage)),
      );
      unawaited(
        navigator.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(body: p.masterEncounterStage()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final avatar = find.byKey(const ValueKey('encounter-avatar-ENEMY'));
      final image = tester.widget<Image>(
        find.descendant(of: avatar, matching: find.byType(Image)),
      );
      expect(image.fit, BoxFit.cover);
      final provider = image.image as ResizeImage;
      expect(
        (provider.imageProvider as AssetImage).assetName,
        OculumMonsterTheme.desktopIllustrationForId('orea_gambio', grade: 2),
      );
      expect(provider.height, isNull);
      expect(
        find.descendant(of: avatar, matching: find.byType(ClipOval)),
        findsNothing,
      );
      await tester.tap(avatar);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('encounter-portrait-ENEMY')));
      await tester.pumpAndSettle();
      final full = tester.widget<Image>(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byKey(const ValueKey('turn_art_ENEMY')),
        ),
      );
      expect(full.fit, BoxFit.contain);
      expect((full.image as ResizeImage).imageProvider, provider.imageProvider);
      expect(state.masterInitiativeActiveIndex, 0);
      navigator.pop();
      await tester.pumpAndSettle();
      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Map and turn share a centered portrait and honor hidden identities',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final data = await rootBundle.load(
        OculumMonsterTheme.desktopIllustrationForId('orea_gambio', grade: 2)!,
      );
      final raw = base64Encode(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      (state.decodedImageBase64Cache as OculumDecodedImageCache).decode(raw);
      final foe = <String, dynamic>{
        'id': 'test',
        'name': 'Gambio',
        'side': 'enemy',
        'monsterBookSourceId': 'orea_gambio',
        'imageBase64': raw,
      };
      final before = Map.of(foe);
      final portraits = <Widget>[
        p.mapAvatar(foe),
        p.turnAvatar(foe),
        p.turnAvatar({...foe, 'forgottenByBalena': true}),
        p.mapAvatar({...foe, 'forgottenByBalena': true}),
      ];
      final navigator = Navigator.of(
        tester.element(find.byType(OculumHomePage)),
      );
      unawaited(
        navigator.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(body: Row(children: portraits)),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      for (final avatar in portraits.skip(2)) {
        expect(
          find.descendant(
            of: find.byWidget(avatar),
            matching: find.byType(Image),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byWidget(avatar),
            matching: find.byType(OculumAsyncPortrait),
          ),
          findsNothing,
        );
      }
      for (final avatar in portraits.take(2)) {
        final image = tester.widget<Image>(
          find
              .descendant(
                of: find.byWidget(avatar),
                matching: find.byType(Image),
              )
              .first,
        );
        expect(image.fit, BoxFit.cover);
        expect(image.alignment, Alignment.center);
        final provider = image.image as ResizeImage;
        expect(provider.policy, ResizeImagePolicy.fit);
        expect(provider.imageProvider, isA<MemoryImage>());
      }
      expect(foe, before);
      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'A linked creature keeps its chosen form on the map and in turns',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final sheet = state.schedePersonaggio.first as Map<String, dynamic>;
      const id = 'monster/orea_gambio/ink_gelso_ambra';
      sheet['monsterBookSourceId'] = 'orea_gambio';
      sheet['monsterAppearance'] = {'themeId': id};
      state.masterInitiativeTokens.first['fightTeamColorArgb'] = 0xffae72dc;
      final pawn = {
        'id': 'creature',
        'sheetTag': p.ownerTag(),
        'name': 'Gambio',
        'side': 'enemy',
        'fightTeamColorArgb': 0xffae72dc,
        'spriteAssetPath': OculumMonsterTheme.desktopIllustrationForId(
          'orea_gambio',
        ),
      };
      final hero = <String, dynamic>{'id': 'player', 'side': 'ally'};
      final portraits = [
        p.mapAvatar(pawn, size: 212),
        p.turnAvatar(pawn, size: 212),
        p.mapAvatar({
          'id': 'book',
          'monsterBookId': 'goblin_king',
          'side': 'enemy',
        }, size: 212),
        p.mapAvatar({
          'id': 'grade2',
          'monsterBookId': 'orea_gambio',
          'grade': 2,
          'side': 'enemy',
        }, size: 212),
        p.mapAvatar({
          ...hero,
          'spriteAssetPath':
              'assets/oculum/home_art_webp/character_haniel_v4.webp',
        }, size: 212),
      ];
      final navigator = Navigator.of(
        tester.element(find.byType(OculumHomePage)),
      );
      unawaited(
        navigator.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              body: Center(
                child: RepaintBoundary(
                  key: const ValueKey('token-row'),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: portraits,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final row = find.byKey(const ValueKey('token-row'));
      final frames = tester
          .widgetList<OculumTokenFrame>(
            find.descendant(of: row, matching: find.byType(OculumTokenFrame)),
          )
          .toList();
      expect(frames.map((e) => e.color), [
        const Color(0xffae72dc),
        const Color(0xffae72dc),
        Colors.redAccent,
        Colors.redAccent,
        Colors.greenAccent,
      ]);
      final images = tester
          .widgetList<Image>(
            find.descendant(of: row, matching: find.byType(Image)),
          )
          .toList();
      final paths = images
          .map(
            (e) => ((e.image as ResizeImage).imageProvider as AssetImage)
                .assetName,
          )
          .toList();
      expect(paths, [
        oculumMonsterThemeById(id)!.illustration,
        oculumMonsterThemeById(id)!.illustration,
        OculumMonsterTheme.desktopIllustrationForId('goblin_king'),
        OculumMonsterTheme.desktopIllustrationForId('orea_gambio', grade: 2),
        'assets/oculum/home_art_webp/character_haniel_v4.webp',
      ]);
      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await closeFixture(tester, p);
    },
  );
}
