import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/widgets/oculum_theme_asset_packs.dart';
import 'package:oculum/widgets/oculum_theme_presentation.dart';
import 'package:oculum/widgets/oculum_goth_ornaments.dart';
import 'package:oculum/widgets/oculum_narrative_background.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'two explicit desktop B choices keep IDs and surface overrides',
    () async {
      final receipt =
          jsonDecode(
                File(
                  'docs/theme-art/approved-desktop-20261210-b.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final choices = receipt['choices'] as List;
      expect(choices.map((c) => c['catalogueId']), [
        'element_pack_caos',
        'storm_cathedral',
      ]);
      for (final choice in choices) {
        final id = choice['catalogueId'] as String;
        final pack = oculumThemeAssetPacks[id]!;
        expect(choice['slot'], 'B');
        expect(pack.storyScene, choice['runtimeWebP']);
        expect(pack.storySceneMobileAsset, choice['phoneSceneBefore']);
        expect(pack.relic, choice['relicBefore']);
        final bytes = await File(pack.storyScene).readAsBytes();
        expect(
          SHA256Digest()
              .process(bytes)
              .map((v) => v.toRadixString(16).padLeft(2, '0'))
              .join(),
          choice['sha256'],
        );
        final codec = await ui.instantiateImageCodec(bytes);
        final image = (await codec.getNextFrame()).image;
        expect([image.width, image.height], choice['dimensions']);
        image.dispose();
        codec.dispose();
        final custom = OculumThemeAssetPack(
          id,
          'Custom',
          'Custom',
          'Custom',
          storySceneAsset: 'custom-desktop.webp',
          storySceneMobileAsset: 'custom-phone.webp',
          relicAsset: 'custom-relic.webp',
        );
        expect(custom.storyScene, 'custom-desktop.webp');
        expect(custom.storySceneMobileAsset, 'custom-phone.webp');
        expect(custom.relic, 'custom-relic.webp');
      }
    },
  );
  final delegated =
      (jsonDecode(
                File(
                  'docs/theme-art/approved-delegated-art-20261130.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>)['choices']
          as List;
  test(
    'delegated relic and phone choices preserve desktop and source assets',
    () async {
      expect(delegated.where((c) => c['surface'] == 'relic'), hasLength(30));
      expect(delegated.where((c) => c['surface'] == 'phone'), hasLength(5));
      for (final choice in delegated) {
        final id = choice['catalogueId'] as String;
        final pack = oculumThemeAssetPacks[id]!;
        final actual = choice['surface'] == 'relic'
            ? pack.relic
            : pack.storySceneMobileAsset;
        expect(actual, choice['runtimeWebP'], reason: id);
        expect(pack.storyScene, choice['desktopAsset'], reason: id);
        for (final pair in [
          [choice['runtimeWebP'], choice['sha256']],
          [choice['originalAsset'], choice['originalSha256']],
          [choice['desktopAsset'], choice['desktopSha256']],
        ]) {
          final data = await rootBundle.load(pair[0] as String);
          final bytes = data.buffer.asUint8List(
            data.offsetInBytes,
            data.lengthInBytes,
          );
          expect(
            SHA256Digest()
                .process(bytes)
                .map((v) => v.toRadixString(16).padLeft(2, '0'))
                .join(),
            pair[1],
            reason: '$id ${pair[0]}',
          );
        }
        final codec = await ui.instantiateImageCodec(
          await File(actual!).readAsBytes(),
        );
        final picture = (await codec.getNextFrame()).image;
        expect(
          [picture.width, picture.height],
          choice['dimensions'],
          reason: id,
        );
        picture.dispose();
        codec.dispose();
      }
    },
  );
  testWidgets(
    'dedicated phone scenes switch on narrow and tablet portrait viewports',
    (tester) async {
      final previous = Map<String, String>.of(oculumSheetRelicSelections.value);
      final previousPresentation = oculumThemePresentation.value;
      addTearDown(() => oculumSheetRelicSelections.value = previous);
      addTearDown(() => oculumThemePresentation.value = previousPresentation);
      oculumThemePresentation.value = previousPresentation.copyWith(
        motion: OculumThemeMotion.disabled,
      );
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;
      for (final choice in delegated.where((c) => c['surface'] == 'phone')) {
        final id = choice['catalogueId'] as String;
        oculumSheetRelicSelections.value = {'delegated-phone-qa': id};
        for (final size in [
          const Size(320, 694),
          const Size(390, 844),
          const Size(834, 1194),
          const Size(1440, 1000),
        ]) {
          tester.view.physicalSize = size;
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData.dark().copyWith(
                extensions: const [
                  OculumGothOrnaments(
                    family: OculumGothFamily.crystal,
                    ink: Colors.white,
                    accent: Colors.blueGrey,
                    opacity: .3,
                    themeId: 'classic_reliquary',
                  ),
                ],
              ),
              home: const OculumNarrativeBackground(
                sheetId: 'delegated-phone-qa',
              ),
            ),
          );
          await tester.pumpAndSettle();
          final provider = tester.widget<Image>(find.byType(Image).first).image;
          final asset = provider is ResizeImage
              ? provider.imageProvider
              : provider;
          expect(
            (asset as AssetImage).assetName,
            size.height > size.width
                ? choice['runtimeWebP']
                : choice['desktopAsset'],
            reason: '$id $size',
          );
          expect(tester.takeException(), isNull, reason: '$id $size');
        }
      }
    },
  );
  for (final run in ['0812', '1617']) {
    test(
      'relics voted at $run load the exact WebP alongside their desktop art',
      () async {
        final decoded =
            jsonDecode(
                  File(
                    'docs/theme-art/approved-relics-20261129-$run.json',
                  ).readAsStringSync(),
                )
                as Map<String, dynamic>;
        final choices = (decoded['choices'] as List)
            .cast<Map<String, dynamic>>();
        expect(choices, hasLength(10));
        for (final choice in choices) {
          final id = choice['catalogueId'] as String;
          final asset = choice['runtimeWebP'] as String;
          final pack = oculumThemeAssetPacks[id]!;
          expect(pack.relic, asset, reason: id);
          expect(pack.storyScene, choice['desktopAsset'], reason: id);
          expect(pack.scene(mobile: false), endsWith('/decorations/scene.png'));
          expect(
            pack.scene(mobile: true),
            endsWith('/decorations/scene-mobile.png'),
          );
          expect(File(choice['originalAsset'] as String).existsSync(), isTrue);
          final data = await rootBundle.load(asset);
          final bytes = data.buffer.asUint8List(
            data.offsetInBytes,
            data.lengthInBytes,
          );
          final hash = SHA256Digest()
              .process(bytes)
              .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
              .join();
          expect(hash, choice['sha256'], reason: id);
        }
      },
    );
  }
  test(
    'the approved relics stay separate from scenes and sheet decorations',
    () {
      const approvedRelics = {
        'deep_forest_demon':
            'relic_deep_forest_demon_canon_20261129_c_8c921bd4',
        'restyle_natura': 'relic_restyle_natura_canon_20261129_e_f636f1d1',
      };
      for (final entry in approvedRelics.entries) {
        final pack = oculumThemeAssetPacks[entry.key]!;
        expect(
          pack.relic,
          'assets/oculum/home_art_authored/${entry.value}.webp',
        );
        expect(pack.storyScene, contains('${entry.key}_canon_20261128_'));
        expect(
          pack.scene(mobile: false),
          'assets/themes/${entry.key}/decorations/scene.png',
        );
        expect(
          pack.scene(mobile: true),
          'assets/themes/${entry.key}/decorations/scene-mobile.png',
        );
      }
    },
  );

  test('every theme frame has a fully transparent reading center', () async {
    for (final pack in oculumThemeAssetPacks.values) {
      for (final role in [
        'panel',
        'mobile',
        'portrait',
        'statistics',
        'separator',
      ]) {
        final codec = await ui.instantiateImageCodec(
          await File(pack.frame(role)).readAsBytes(),
          targetWidth: 64,
        );
        final image = (await codec.getNextFrame()).image;
        final pixels = await image.toByteData(
          format: ui.ImageByteFormat.rawStraightRgba,
        );
        final center =
            ((image.height ~/ 2) * image.width + image.width ~/ 2) * 4 + 3;
        expect(
          pixels!.getUint8(center),
          0,
          reason: '${pack.id}/$role reading center',
        );
        expect(pixels.buffer.asUint8List().where((v) => v > 0), isNotEmpty);
        image.dispose();
        codec.dispose();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
  test(
    'both art variants ship transparent PNGs for every theme role',
    () async {
      for (final pack in oculumThemeAssetPacks.values) {
        for (final variant in ['still', 'alive']) {
          for (final role in [
            'panel',
            'mobile',
            'portrait',
            'statistics',
            'separator',
          ]) {
            final file = File(pack.frame(role, variant: variant));
            expect(
              file.existsSync(),
              isTrue,
              reason: '${pack.id}/$role/$variant',
            );
            final codec = await ui.instantiateImageCodec(
              await file.readAsBytes(),
              targetWidth: 64,
            );
            final image = (await codec.getNextFrame()).image;
            final pixels = await image.toByteData(
              format: ui.ImageByteFormat.rawStraightRgba,
            );
            final center =
                ((image.height ~/ 2) * image.width + image.width ~/ 2) * 4 + 3;
            expect(
              pixels!.getUint8(center),
              0,
              reason: '${pack.id}/$role/$variant reading center',
            );
            image.dispose();
            codec.dispose();
          }
        }
      }
    },
  );
  test(
    'every registered theme relic is a real PNG or WebP with transparent pixels',
    () async {
      for (final pack in oculumThemeAssetPacks.values) {
        final bytes = await File(pack.relic).readAsBytes();
        expect(bytes.length, greaterThan(100), reason: pack.id);
        final isPng = listEquals(bytes.take(8).toList(), const [
          137,
          80,
          78,
          71,
          13,
          10,
          26,
          10,
        ]);
        final isWebP =
            String.fromCharCodes(bytes.take(4)) == 'RIFF' &&
            String.fromCharCodes(bytes.skip(8).take(4)) == 'WEBP';
        expect(
          isPng || isWebP,
          isTrue,
          reason: '${pack.id}: expected a real PNG or WebP container',
        );
        final codec = await ui.instantiateImageCodec(bytes, targetWidth: 64);
        final image = (await codec.getNextFrame()).image;
        final pixels = await image.toByteData(
          format: ui.ImageByteFormat.rawStraightRgba,
        );
        var transparent = 0;
        var visible = 0;
        for (var index = 3; index < pixels!.lengthInBytes; index += 4) {
          final alpha = pixels.getUint8(index);
          if (alpha < 5) transparent++;
          if (alpha > 100) visible++;
        }
        expect(transparent, greaterThan(10), reason: pack.id);
        expect(visible, greaterThan(10), reason: pack.id);
        image.dispose();
        codec.dispose();
      }
    },
  );

  test(
    'theme presentation survives reload and clamps decorative scale',
    () async {
      SharedPreferences.setMockInitialValues({});
      final original = oculumThemePresentation.value;
      addTearDown(() => oculumThemePresentation.value = original);
      await setOculumThemePresentation(
        const OculumThemePresentation().copyWith(
          motion: OculumThemeMotion.disabled,
          variant: OculumThemeVariant.alive,
          relicScale: 99,
          relicOpacity: -1,
          artPackId: 'vervain_gothic',
        ),
      );
      oculumThemePresentation.value = const OculumThemePresentation();
      await loadOculumThemePresentation();
      expect(oculumThemePresentation.value.motion, OculumThemeMotion.disabled);
      expect(oculumThemePresentation.value.variant, OculumThemeVariant.alive);
      expect(oculumThemePresentation.value.relicScale, 1.3);
      expect(oculumThemePresentation.value.relicOpacity, .25);
      expect(oculumThemePresentation.value.artPackId, 'vervain_gothic');
    },
  );

  test('relic artwork selections are isolated per sheet', () async {
    SharedPreferences.setMockInitialValues({});
    final before = Map<String, String>.of(oculumSheetRelicSelections.value);
    final globalPresentation = oculumThemePresentation.value;
    addTearDown(() {
      oculumSheetRelicSelections.value = before;
      oculumThemePresentation.value = globalPresentation;
    });

    await setOculumSheetRelic('sheet-a', 'abyssal_tide');
    await setOculumSheetRelic('sheet-b', 'ember_rite');

    expect(oculumSheetRelicSelections.value['sheet-a'], 'abyssal_tide');
    expect(oculumSheetRelicSelections.value['sheet-b'], 'ember_rite');
    expect(
      oculumThemePresentationForSheet('sheet-a').artPackId,
      'abyssal_tide',
    );
    expect(oculumThemePresentationForSheet('sheet-b').artPackId, 'ember_rite');
    expect(oculumThemePresentation.value, globalPresentation);

    await setOculumSheetRelic('sheet-a', '');
    expect(oculumSheetRelicSelections.value.containsKey('sheet-a'), isFalse);
    expect(oculumThemePresentationForSheet('sheet-a'), globalPresentation);
    expect(oculumSheetRelicSelections.value['sheet-b'], 'ember_rite');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('oculum.sheetRelicSelections'), contains('sheet-b'));
  });
}
