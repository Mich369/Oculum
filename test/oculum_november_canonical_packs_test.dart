import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:oculum/pages/oculum_dungeon/monster_book.dart';
import 'package:oculum/widgets/oculum_monster_theme.dart';

String _sha256(String path) => SHA256Digest()
    .process(File(path).readAsBytesSync())
    .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
    .join();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final files =
      ((jsonDecode(
                    File(
                      'design/approved-november-monster-packs-2026-11-01.json',
                    ).readAsStringSync(),
                  )
                  as Map)['files']
              as List)
          .cast<Map>();
  final ids = <String>[
    "cavaliere_non_ritorno",
    "deadly_sins",
    "pupazzo_artigliato",
    "pupazzo_robotico_postea",
    "thunder_bot",
    "observers_tear",
    "obser_sunshine",
    "scostubanditi_empatico",
    "granscostumato_empatico",
    "rascalume",
    "mirula",
    "rock_shield",
    "ciclo_riccio_pacifico",
    "colosso_prismarite",
    "costrutto_prismatico",
    "brumilio",
    "vendulo",
    "rock_cloud_golem",
    "ciclo_orso_aculei",
    "golem_runico",
    "goblin_kamikaze",
    "obliterated_devil",
    "zombie_acido",
  ];
  OculumMonsterTheme themeFor(String id) {
    final entry = monsterBookEntryById(id)!;
    return OculumMonsterTheme(entry, oculumMonsterColors(entry).first);
  }

  test('47 November 9 selected desktop PNGs stay exact after later votes', () {
    const revisedNovember15 = {
      'aberrazione_oro_marmo_intermedia_angelica',
      'aberrazione_oro_marmo_intermedia_solare',
      'aberrazione_oro_marmo_superiore_angelica',
      'agla_variante_corazzata',
      'ammasso_carne_ossa_errante_variante_rituale',
      'ammasso_pustoloso',
      'angelo_fustigatore_variante_rituale',
      'arcangelo_variante_errante',
      'arpia_base_variante_veterana',
    };
    const ritualDemon = 'baby_forest_demon_variante_rituale';
    const ritualDemonAsset =
        'assets/oculum/home_art_authored/theme_baby_forest_demon_variante_rituale_canon_20261118_ink_f.webp';
    expect(
      _sha256(ritualDemonAsset),
      'c91eec83811cd863eba84f9a881404c0efa389172c84a85a47c2d0f4d01b02e6',
    );
    final manifest =
        jsonDecode(
              File(
                'design/approved-monster-desktops-2026-11-09-votes7.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    final approved = (manifest['files'] as List).cast<Map<String, dynamic>>();
    expect(approved, hasLength(47));
    expect(approved.map((file) => file['id']).toSet(), hasLength(47));
    for (final file in approved) {
      final id = file['id'] as String;
      final theme = themeFor(id);
      expect(theme.preserveIllustrationFraming, isTrue, reason: id);
      expect(theme.illustration, switch (id) {
        ritualDemon => ritualDemonAsset,
        _ when revisedNovember15.contains(id) =>
          'assets/oculum/home_art_authored/theme_${id}_canon_20261115.webp',
        _ => oculumMonsterArtworkAsset(file['asset'] as String),
      }, reason: id);
      expect(
        _sha256(file['asset'] as String),
        file['nativeSha256'],
        reason: id,
      );
    }
  });

  test('23 approved packs keep all 69 originals and later desktop votes', () {
    const revisedKnight =
        'assets/oculum/home_art_authored/theme_cavaliere_non_ritorno_canon_20261212_d_70239712.webp';
    expect(
      _sha256(revisedKnight),
      '702397122da8e1ef7fbd193742451da8af0c30a42a4d5a188c4defe8a3392946',
    );
    const revisedDeadlySins =
        'assets/oculum/home_art_authored/theme_deadly_sins_canon_20261212_g_08eb31b9.webp';
    expect(
      _sha256(revisedDeadlySins),
      '08eb31b903f5d8e21f2ea86f3cf59321cd5cb8ae0bf2f07c59e94d61facc1150',
    );
    const revisedPuppet =
        'assets/oculum/home_art_authored/theme_pupazzo_artigliato_canon_20261212_g_f3b8b116.webp';
    expect(
      _sha256(revisedPuppet),
      'f3b8b1164927e8b570220b0557b80c6fa655e8358330d71778dccb3c95a5b698',
    );
    const revisedGranScostumato =
        'assets/oculum/home_art_authored/theme_granscostumato_empatico_canon_20261118_v3.webp';
    expect(
      _sha256(revisedGranScostumato),
      'cdc530417d59a036097041eba0e8e548538145366ea55e24b09da81d26a19536',
    );
    expect(files, hasLength(69));
    expect(files.map((f) => f['asset']).toSet(), hasLength(69));
    expect(files.map((f) => f['species']).toSet(), ids.toSet());
    for (final id in ids) {
      final theme = themeFor(id);
      expect(theme.preserveIllustrationFraming, isTrue);
      final pack = files.where((f) => f['species'] == id);
      expect(pack.map((f) => f['kind']).toSet(), {'desktop', 'phone', 'relic'});
      for (final file in pack) {
        expect(file['user_approved'], isTrue);
        expect(_sha256(file['asset'] as String), file['sha256']);
        final binding = switch (file['kind']) {
          'desktop' => theme.illustration,
          'phone' => theme.illustrationMobile,
          'relic' => theme.relicIllustration,
          _ => null,
        };
        expect(binding, switch ((id, file['kind'])) {
          ('granscostumato_empatico', 'desktop') => revisedGranScostumato,
          ('cavaliere_non_ritorno', 'desktop') => revisedKnight,
          ('deadly_sins', 'desktop') => revisedDeadlySins,
          ('pupazzo_artigliato', 'desktop') => revisedPuppet,
          _ => oculumMonsterArtworkAsset(file['asset'] as String),
        }, reason: "$id · ${file['kind']}");
      }
    }
  });

  test('relics have real alpha and visible margins on every edge', () async {
    for (final file in files.where((f) => f['kind'] == 'relic')) {
      final codec = await ui.instantiateImageCodec(
        File(file['asset'] as String).readAsBytesSync(),
      );
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      var visible = 0;
      var minX = image.width, minY = image.height, maxX = -1, maxY = -1;
      var edgeAlpha = 0;
      for (var y = 0; y < image.height; y++) {
        for (var x = 0; x < image.width; x++) {
          final alpha = data.getUint8((y * image.width + x) * 4 + 3);
          if (alpha > 8) {
            visible++;
            if (x < minX) minX = x;
            if (x > maxX) maxX = x;
            if (y < minY) minY = y;
            if (y > maxY) maxY = y;
          }
          if (x == 0 ||
              y == 0 ||
              x == image.width - 1 ||
              y == image.height - 1) {
            if (alpha > edgeAlpha) edgeAlpha = alpha;
          }
        }
      }
      expect(visible, greaterThan(100));
      expect(minX, greaterThanOrEqualTo(image.width * .12));
      expect(maxX, lessThanOrEqualTo(image.width * .88));
      expect(minY, greaterThanOrEqualTo(image.height * .12));
      expect(maxY, lessThanOrEqualTo(image.height * .88));
      // Native cutouts may retain invisible alpha1 pixels; visible margins
      // above use alpha>8, while fully opaque edge pixels remain forbidden.
      expect(edgeAlpha, lessThanOrEqualTo(1));
      image.dispose();
      codec.dispose();
    }
  });

  for (final id in ids) {
    for (final width in [320.0, 834.0, 1440.0]) {
      testWidgets('$id relic leaves controls clickable at $width px', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final theme = themeFor(id);
        var taps = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 240,
                  height: 280,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => taps++,
                          child: const SizedBox.expand(),
                        ),
                      ),
                      OculumMonsterRelic(theme: theme),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        final widget = tester.widget<Image>(find.byType(Image));
        expect(widget.fit, BoxFit.contain);
        expect((widget.image as AssetImage).assetName, theme.relicIllustration);
        await tester.runAsync(
          () => precacheImage(widget.image, tester.element(find.byType(Image))),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(tester.getRect(find.byType(Image)).width, lessThan(240));
        expect(tester.getRect(find.byType(Image)).height, lessThan(280));
        await tester.tapAt(tester.getCenter(find.byType(OculumMonsterRelic)));
        expect(taps, 1);
      });
    }
  }
}
