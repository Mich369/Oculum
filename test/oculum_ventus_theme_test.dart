import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/catalog/monsters/monster_book.dart';
import 'package:oculum/widgets/oculum_approved_theme_art.dart';
import 'package:oculum/widgets/oculum_monster_book_page.dart';
import 'package:oculum/widgets/oculum_monster_theme.dart';
import 'package:oculum/widgets/oculum_theme_presentation.dart';
import 'package:pointycastle/digests/sha256.dart';

const _asset =
    'assets/oculum/home_art_authored/theme_ventus_canon_20261212.webp';

String _sha256(Uint8List bytes) => SHA256Digest()
    .process(bytes)
    .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
    .join();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Ventus option 1 matches the approved full-resolution RGBA pixels',
    () async {
      final receipt =
          jsonDecode(
                File(
                  'docs/theme-art/approved-ventus-20261212.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final choice =
          (receipt['choices'] as List).single as Map<String, dynamic>;
      expect(choice['id'], 'ventus');
      expect(choice['slot'], '1');
      expect(choice['runtimeWebP'], _asset);
      final bytes = await File(_asset).readAsBytes();
      expect(ascii.decode(bytes.sublist(12, 16)), 'VP8L');
      expect(_sha256(bytes), choice['sha256']);
      final codec = await ui.instantiateImageCodec(bytes);
      addTearDown(codec.dispose);
      final image = (await codec.getNextFrame()).image;
      addTearDown(image.dispose);
      expect([image.width, image.height], [1536, 1024]);
      final rgba = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      expect(rgba.lengthInBytes, choice['rgbaBytesCompared']);
      expect(
        _sha256(
          rgba.buffer.asUint8List(rgba.offsetInBytes, rgba.lengthInBytes),
        ),
        choice['pixelSha256'],
      );
    },
  );

  test('Ventus uses the monster theme and respects a saved sheet override', () {
    final monster = monsterBookEntryById('ventus')!;
    final theme = oculumCreatureRecognitionTheme(monster);
    expect(oculumApprovedMonsterStoryAssets[monster.id], _asset);
    expect(oculumMonsterThemeById(theme.id)?.illustration, _asset);
    expect(oculumMonsterThemeById(theme.id, grade: 2)?.illustration, _asset);
    expect(theme.illustrationMobile, isNull);
    expect(
      oculumApprovedThemePhoneStoryAssets.containsKey(monster.id),
      isFalse,
    );
    expect(oculumApprovedThemeRelicAssets.containsKey(monster.id), isFalse);
    final themes = oculumSheetMonsterThemes.value;
    final overrides = oculumSheetRelicSelections.value;
    addTearDown(() {
      oculumSheetMonsterThemes.value = themes;
      oculumSheetRelicSelections.value = overrides;
    });
    const sheet = 'ventus-theme-test';
    oculumSheetRelicSelections.value = {};
    oculumSheetMonsterThemes.value = {sheet: theme.id};
    expect(oculumThemePresentationForSheet(sheet).artPackId, theme.id);
    oculumSheetRelicSelections.value = {sheet: 'classic_reliquary'};
    expect(
      oculumThemePresentationForSheet(sheet).artPackId,
      'classic_reliquary',
    );
    expect(oculumSheetMonsterThemes.value[sheet], theme.id);
  });

  testWidgets('Ventus appears only behind a purchased Book page', (
    tester,
  ) async {
    final monster = monsterBookEntryById('ventus')!;
    expect(monster.spriteAssetPath, isEmpty);
    expect(monster.imageBase64, isEmpty);
    Widget page(bool purchased) => MaterialApp(
      home: Scaffold(
        body: OculumMonsterBookPage(
          monster: monster,
          purchased: purchased,
          child: const Text('Ventus'),
        ),
      ),
    );
    final art = find.byKey(const ValueKey('monster-page-art-ventus'));
    await tester.pumpWidget(page(false));
    expect(art, findsNothing);
    expect(find.byType(Image), findsNothing);
    await tester.pumpWidget(page(true));
    expect(find.byType(Image), findsOneWidget);
    final image = tester.widget<Image>(art);
    expect((image.image as AssetImage).assetName, _asset);
    expect(image.fit, BoxFit.contain);
    expect(find.text('Ventus'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
