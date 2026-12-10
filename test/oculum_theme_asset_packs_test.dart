import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture, listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart'
    show CachingAssetBundle, StandardMessageCodec, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/widgets/oculum_theme_asset_packs.dart';
import 'package:oculum/widgets/oculum_theme_presentation.dart';
import 'package:oculum/widgets/oculum_goth_ornaments.dart';
import 'package:oculum/widgets/oculum_narrative_background.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Read the four selected scene files without rebuilding or modifying the
// protected unit_test_assets bundle. All other assets retain normal loading.
class _SelectedPhoneQaBundle extends CachingAssetBundle {
  _SelectedPhoneQaBundle(Set<String> sceneAssets)
    : _sceneBytes = {
        for (final asset in sceneAssets)
          asset: ByteData.sublistView(File(asset).readAsBytesSync()),
      };

  final Map<String, ByteData> _sceneBytes;
  final Set<String> loadedScenes = {};

  @override
  Future<ByteData> load(String key) {
    if (key == 'AssetManifest.bin') {
      return SynchronousFuture(
        const StandardMessageCodec().encodeMessage(<String, Object?>{})!,
      );
    }
    final bytes = _sceneBytes[key];
    if (bytes != null) {
      loadedScenes.add(key);
      return SynchronousFuture(bytes);
    }
    return rootBundle.load(key);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final december10PhoneReceipt =
      jsonDecode(
            File(
              'docs/theme-art/approved-phone-20261210.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  final december10PhoneChoices = (december10PhoneReceipt['choices'] as List)
      .cast<Map<String, dynamic>>();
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
        final phoneChoice = december10PhoneChoices.singleWhere(
          (phone) => phone['catalogueId'] == id,
        );
        expect(phoneChoice['desktopAsset'], choice['runtimeWebP']);
        expect(pack.storySceneMobileAsset, phoneChoice['runtimeWebP']);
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
  test(
    'two delegated phone scenes retain desktop B and custom overrides',
    () async {
      expect(december10PhoneReceipt['isDelegatedSelection'], isTrue);
      expect(december10PhoneReceipt['compactViewportMaxAspectRatio'], 1.7);
      expect(
        december10PhoneChoices.map((choice) => choice['catalogueId']),
        unorderedEquals(['element_pack_caos', 'storm_cathedral']),
      );
      for (final choice in december10PhoneChoices) {
        final id = choice['catalogueId'] as String;
        final pack = oculumThemeAssetPacks[id]!;
        expect(choice['surface'], 'phone', reason: id);
        expect(choice['slot'], 'B', reason: id);
        expect(choice['dimensions'], [941, 1672], reason: id);
        expect(pack.storySceneMobileAsset, choice['runtimeWebP'], reason: id);
        expect(pack.storyScene, choice['desktopAsset'], reason: id);
        expect(pack.relic, choice['relicBefore'], reason: id);
        expect(pack.hasCanonicalCompactScenes, isTrue, reason: id);
        expect(
          pack.prefersPhoneSceneForCompactViewport(1.44),
          isTrue,
          reason: id,
        );
        expect(
          pack.prefersPhoneSceneForCompactViewport(1.69),
          isTrue,
          reason: id,
        );
        for (final aspect in [
          0.0,
          -1.0,
          1.7,
          16 / 9,
          double.nan,
          double.infinity,
          -double.infinity,
        ]) {
          expect(
            pack.prefersPhoneSceneForCompactViewport(aspect),
            isFalse,
            reason: '$id aspect $aspect',
          );
        }
        for (final pair in [
          [choice['runtimeWebP'], choice['sha256']],
          [choice['desktopAsset'], choice['desktopSha256']],
        ]) {
          final bytes = await File(pair[0] as String).readAsBytes();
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
          await File(choice['runtimeWebP'] as String).readAsBytes(),
        );
        final image = (await codec.getNextFrame()).image;
        try {
          expect([image.width, image.height], choice['dimensions'], reason: id);
          final pixels = (await image.toByteData(
            format: ui.ImageByteFormat.rawStraightRgba,
          ))!;
          var nonOpaquePixels = 0;
          for (var index = 3; index < pixels.lengthInBytes; index += 4) {
            if (pixels.getUint8(index) != 255) nonOpaquePixels++;
          }
          expect(nonOpaquePixels, 0, reason: '$id phone background is opaque');
        } finally {
          image.dispose();
          codec.dispose();
        }
        final custom = OculumThemeAssetPack(
          id,
          'Custom',
          'Custom',
          'Custom',
          storySceneAsset: 'custom-desktop.webp',
          storySceneMobileAsset: 'custom-phone.webp',
          relicAsset: 'custom-relic.webp',
        );
        expect(custom.storyScene, 'custom-desktop.webp', reason: id);
        expect(custom.storySceneMobileAsset, 'custom-phone.webp', reason: id);
        expect(custom.relic, 'custom-relic.webp', reason: id);
        for (final customized in [
          custom,
          OculumThemeAssetPack(
            id,
            'Custom desktop',
            'Custom',
            'Custom',
            storySceneAsset: 'custom-desktop.webp',
          ),
          OculumThemeAssetPack(
            id,
            'Custom phone',
            'Custom',
            'Custom',
            storySceneMobileAsset: 'custom-phone.webp',
          ),
        ]) {
          expect(
            customized.hasCanonicalCompactScenes,
            isFalse,
            reason: '$id ${customized.name}',
          );
          expect(
            customized.prefersPhoneSceneForCompactViewport(1.44),
            isFalse,
            reason: '$id ${customized.name}',
          );
        }
      }
      for (final pack in oculumThemeAssetPacks.values.where(
        (pack) => !['element_pack_caos', 'storm_cathedral'].contains(pack.id),
      )) {
        expect(pack.hasCanonicalCompactScenes, isFalse, reason: pack.id);
        expect(
          pack.prefersPhoneSceneForCompactViewport(1.44),
          isFalse,
          reason: '${pack.id} keeps its existing scene selection',
        );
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
  testWidgets(
    'phone crops retain the cup cube and bells in the real narrative widget',
    (tester) async {
      final previousSelections = oculumSheetRelicSelections.value;
      final previousPresentation = oculumThemePresentation.value;
      addTearDown(() {
        oculumSheetRelicSelections.value = previousSelections;
        oculumThemePresentation.value = previousPresentation;
      });
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;
      oculumThemePresentation.value = previousPresentation.copyWith(
        motion: OculumThemeMotion.disabled,
      );
      final scenes = {
        for (final choice in december10PhoneChoices) ...[
          choice['runtimeWebP'] as String,
          choice['desktopAsset'] as String,
        ],
      };
      final bundle = _SelectedPhoneQaBundle(scenes);
      final captureKey = GlobalKey();
      final results = <Map<String, dynamic>>[];
      const sheetId = 'december10-phone-crop-qa';
      final output = Directory(
        'build/artwork-heartbeat-20261210-1653/'
        'flutter-render-qa/after-scaffold-constraints',
      );
      final compactMaxAspectRatio =
          (december10PhoneReceipt['compactViewportMaxAspectRatio'] as num)
              .toDouble();
      for (final choice in december10PhoneChoices) {
        final id = choice['catalogueId'] as String;
        final landmarks = (choice['landmarks'] as Map).cast<String, List>();
        expect(landmarks.length, greaterThanOrEqualTo(2), reason: id);
        oculumSheetRelicSelections.value = {sheetId: id};
        for (final scenario in const [
          (viewport: Size(360, 800), body: Size(360, 800), scaffold: false),
          (viewport: Size(390, 844), body: Size(390, 844), scaffold: false),
          (viewport: Size(768, 1024), body: Size(768, 1024), scaffold: false),
          (viewport: Size(1440, 1000), body: Size(1440, 1000), scaffold: false),
          (viewport: Size(1920, 1080), body: Size(1920, 1080), scaffold: false),
          (viewport: Size(390, 844), body: Size(390, 676), scaffold: true),
          (viewport: Size(800, 480), body: Size(800, 312), scaffold: true),
          (viewport: Size(780, 460), body: Size(780, 292), scaffold: true),
          (viewport: Size(560, 320), body: Size(560, 152), scaffold: true),
        ]) {
          final size = scenario.viewport;
          final compactPhone = size.shortestSide < 600;
          const backgroundWidget = OculumNarrativeBackground(sheetId: sheetId);
          // Production Scaffold geometry: main.dart toolbar48/secondary44,
          // plus the compact OculumBottomNav height76, with zero test insets.
          final content = scenario.scaffold
              ? Scaffold(
                  appBar: AppBar(
                    automaticallyImplyLeading: false,
                    toolbarHeight: compactPhone ? 48 : null,
                    bottom: size.width < 1100
                        ? const PreferredSize(
                            preferredSize: Size.fromHeight(44),
                            child: SizedBox(height: 44),
                          )
                        : null,
                  ),
                  bottomNavigationBar: compactPhone
                      ? const SizedBox(height: 76)
                      : null,
                  body: const Stack(
                    fit: StackFit.expand,
                    children: [Positioned.fill(child: backgroundWidget)],
                  ),
                )
              : backgroundWidget;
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
              home: DefaultAssetBundle(
                bundle: bundle,
                child: RepaintBoundary(key: captureKey, child: content),
              ),
            ),
          );
          final background = find.byKey(ValueKey('narrative-background-$id'));
          expect(background, findsOneWidget);
          expect(
            tester.getSize(background),
            scenario.body,
            reason: '$id $size',
          );
          final imageWidget = tester.widget<Image>(background);
          final provider = imageWidget.image;
          final asset = provider is ResizeImage
              ? provider.imageProvider
              : provider;
          final usesPhoneScene =
              scenario.body.aspectRatio < compactMaxAspectRatio;
          final expectedAsset =
              choice[usesPhoneScene ? 'runtimeWebP' : 'desktopAsset'];
          expect(
            (asset as AssetImage).assetName,
            expectedAsset,
            reason: '$id $size',
          );
          await tester.runAsync(
            () => precacheImage(provider, tester.element(background)),
          );
          await tester.pumpAndSettle();
          final rendered = tester.renderObject<RenderImage>(
            find.descendant(of: background, matching: find.byType(RawImage)),
          );
          expect(rendered.image, isNotNull, reason: '$id $size decoded image');
          expect(rendered.fit, BoxFit.cover, reason: '$id $size');
          expect(
            rendered.size,
            scenario.body,
            reason: '$id $size covers its actual Scaffold body',
          );
          final source = Size(
            rendered.image!.width.toDouble(),
            rendered.image!.height.toDouble(),
          );
          final fitted = applyBoxFit(
            rendered.fit!,
            source / rendered.scale,
            rendered.size,
          );
          final crop = rendered.alignment
              .resolve(TextDirection.ltr)
              .inscribe(fitted.source * rendered.scale, Offset.zero & source);
          if (usesPhoneScene) {
            for (final landmark in landmarks.entries) {
              final box = landmark.value.cast<num>();
              expect(box, hasLength(4), reason: '$id ${landmark.key}');
              expect(box.every((v) => v >= 0 && v <= 1), isTrue);
              expect(box[2], greaterThan(box[0]));
              expect(box[3], greaterThan(box[1]));
              final rect = Rect.fromLTRB(
                box[0] * source.width,
                box[1] * source.height,
                box[2] * source.width,
                box[3] * source.height,
              );
              expect(
                crop.intersect(rect),
                rect,
                reason: '$id $size must retain the entire ${landmark.key}',
              );
            }
          }
          expect(tester.takeException(), isNull, reason: '$id $size');
          final name =
              '$id-${size.width.toInt()}x${size.height.toInt()}'
              '${scenario.scaffold ? '-scaffold' : ''}.png';
          await tester.runAsync(() async {
            output.createSync(recursive: true);
            final capture =
                await (captureKey.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary)
                    .toImage(pixelRatio: 1);
            try {
              final bytes = (await capture.toByteData(
                format: ui.ImageByteFormat.png,
              ))!;
              File('${output.path}/$name').writeAsBytesSync(
                bytes.buffer.asUint8List(
                  bytes.offsetInBytes,
                  bytes.lengthInBytes,
                ),
              );
            } finally {
              capture.dispose();
            }
          });
          results.add({
            'catalogueId': id,
            'viewport': [size.width.toInt(), size.height.toInt()],
            'body': [scenario.body.width.toInt(), scenario.body.height.toInt()],
            'scaffoldEquivalent': scenario.scaffold,
            'asset': expectedAsset,
            'sceneSurface': usesPhoneScene ? 'phone' : 'desktop',
            'decodedDimensions': [source.width.toInt(), source.height.toInt()],
            'normalizedSourceCrop': [
              crop.left / source.width,
              crop.top / source.height,
              crop.right / source.width,
              crop.bottom / source.height,
            ],
            'phoneLandmarksChecked': usesPhoneScene
                ? landmarks.keys.toList()
                : [],
            'capture': '${output.path}/$name',
          });
          await tester.pumpWidget(const SizedBox.shrink());
        }
      }
      expect(bundle.loadedScenes, unorderedEquals(scenes));
      File('${output.path}/RENDER-CROP-RESULTS.json').writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert({
          'widget': 'OculumNarrativeBackground',
          'verifiedAtUtc': DateTime.now().toUtc().toIso8601String(),
          'sourceFilesReadDirectly': true,
          'compactViewportMaxAspectRatio': compactMaxAspectRatio,
          'installedAppOrRealPhoneVerified': false,
          'entries': results,
        }),
      );
    },
  );
}
