import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/widgets/oculum_personal_wallpaper.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LocalPaths extends PathProviderPlatform {
  _LocalPaths(this.path);
  final String path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    final directory = Directory.systemTemp.createTempSync('oculum-wallpaper-');
    final old = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _LocalPaths(directory.path);
    SharedPreferences.setMockInitialValues({});
    addTearDown(() async {
      PathProviderPlatform.instance = old;
      await directory.delete(recursive: true);
    });
  });
  test('large originals decode to visible physical pixels for each fit', () {
    const original = Size(12000, 8000);
    const screen = Size(1080, 1920);
    final bytes = Uint8List(0);
    expect(
      OculumWallpaper(
        bytes,
        original,
        BoxFit.cover,
        Alignment.center,
      ).decodeWidth(screen),
      2880,
    );
    expect(
      OculumWallpaper(
        bytes,
        original,
        BoxFit.contain,
        Alignment.center,
      ).decodeWidth(screen),
      1080,
    );
  });
  const asset = 'assets/oculum/vtt_maps/radura_elementale.webp';
  test(
    'phone rotation preserves its slot and desktop window keeps its own format',
    () {
      expect(
        wallpaperSlot(const Size(844, 390), TargetPlatform.android),
        OculumWallpaperSlot.phone,
      );
      expect(
        wallpaperSlot(const Size(768, 1024), TargetPlatform.iOS),
        OculumWallpaperSlot.tablet,
      );
      expect(
        wallpaperSlot(const Size(390, 844), TargetPlatform.windows),
        OculumWallpaperSlot.desktop,
      );
    },
  );
  test(
    'personal wallpaper preserves original bytes and restores each format separately',
    () async {
      final bytes = (await rootBundle.load(asset)).buffer.asUint8List();
      final art = await OculumWallpaper.inspect(
        bytes,
        fit: BoxFit.contain,
        alignment: Alignment.centerLeft,
      );
      expect(art.size, const Size(1586, 992));
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('oculum.wallpaper.v1.phone', '{');
      expect(await OculumWallpaper.read(OculumWallpaperSlot.phone), isNull);
      for (final slot in OculumWallpaperSlot.values) {
        await OculumWallpaper.save(slot, art);
        final restored = (await OculumWallpaper.read(slot))!;
        expect(restored.bytes, bytes);
        expect(restored.fit, BoxFit.contain);
        expect(restored.alignment, Alignment.centerLeft);
      }
      await OculumWallpaper.save(OculumWallpaperSlot.phone, null);
      expect(await OculumWallpaper.read(OculumWallpaperSlot.phone), isNull);
      expect(
        await OculumWallpaper.read(OculumWallpaperSlot.desktop),
        isNotNull,
      );
    },
  );
  for (final size in [
    const Size(390, 844),
    const Size(768, 1024),
    const Size(1440, 900),
  ]) {
    testWidgets('wallpaper preview and cancellation at $size', (tester) async {
      await tester.runAsync(() async {
        final fonts = FontLoader('OculumQA')
          ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'));
        await fonts.load();
      });
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final key = GlobalKey();
      final bytes = await tester.runAsync(
        () async => (await rootBundle.load(asset)).buffer.asUint8List(),
      );
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              fontFamily: 'OculumQA',
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xffdaae69),
                brightness: Brightness.dark,
              ),
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => OculumWallpaperDialog(
                      english: false,
                      pick: () async => bytes,
                    ),
                  ),
                  child: const Text('Apri'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Apri'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('theme-pick')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      expect(find.textContaining('1586 × 992'), findsOneWidget);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.byType(Slider), findsNothing);
      if (const bool.fromEnvironment('OCULUM_WALLPAPER_QA')) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 350));
        });
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          final image =
              await (key.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage();
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'build/vtt403/theme-${size.width.toInt()}.png',
          ).writeAsBytes(data!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.tap(find.text('Annulla'));
      await tester.pumpAndSettle();
      expect(find.byType(OculumWallpaperDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
