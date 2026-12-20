import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/catalog/monsters/monster_book.dart';
import 'package:oculum/widgets/oculum_monster_theme.dart';
import 'package:oculum/widgets/oculum_theme_sheet_art.dart';

const _ids = {
  'giullare_ossa_filo',
  'opalus',
  'inspired_falena_sepolcro',
  'inspired_pipistrello_iride',
  'lumaca_pelosa_seta',
  'pozzanghera_draconica',
  'inspired_occhio_vapore',
  'inspired_vespa_rovinata',
  'weak_horror_moscerino',
};

const _root = 'assets/oculum/home_art_authored/';
OculumMonsterTheme _theme(String id) =>
    oculumCreatureRecognitionTheme(monsterBookEntryById(id)!);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Book art keeps the saved color, access and exact creature identity',
    () {
      final prior = {...oculumMonsterThemeUnlocks.value};
      for (final id in _ids) {
        final theme = _theme(id);
        expect(theme.monster.id, id);
        expect(theme.hasPairedScene, isTrue);
        expect(oculumMonsterThemeById(theme.id)?.color.id, theme.color.id);
        expect(theme.illustration, '${_root}theme_${id}_ink_20261220.webp');
        expect(
          theme.illustrationMobile,
          '${_root}mobile_${id}_ink_20261220.webp',
        );
        expect(
          theme.relicIllustration,
          '${_root}relic_${id}_ink_20261220.webp',
        );
        for (final variant in oculumMonsterColors(theme.monster)) {
          final saved = OculumMonsterTheme(theme.monster, variant);
          expect(oculumMonsterThemeById(saved.id)?.id, saved.id);
        }
      }
      expect(oculumMonsterThemeUnlocks.value, prior);
      final king = _theme('goblin_king');
      expect(
        king.illustration,
        '${_root}theme_goblin_king_canon_20261114_v2.webp',
      );
      expect(king.hasPairedScene, isFalse);
    },
  );

  test('All 27 packaged WebPs decode and the relics are transparent', () async {
    final used = <String>{};
    var bytes = 0;
    for (final id in _ids) {
      final theme = _theme(id);
      for (final source in [
        theme.illustration!,
        theme.illustrationMobile!,
        theme.relicIllustration!,
      ]) {
        expect(used.add(source), isTrue);
        final data = await rootBundle.load(source);
        bytes += data.lengthInBytes;
        final codec = await ui.instantiateImageCodec(
          Uint8List.sublistView(data),
        );
        try {
          expect(codec.frameCount, 1, reason: source);
          final frame = await codec.getNextFrame();
          final image = frame.image;
          try {
            if (source == theme.relicIllustration) {
              expect((image.width, image.height), (512, 512));
              final rgba = (await image.toByteData())!;
              var visible = 0;
              var nearTransparent = 0;
              var transparent = 0;
              for (var i = 3; i < rgba.lengthInBytes; i += 4) {
                final a = rgba.getUint8(i);
                // Feathered ink may keep a faint alpha value on the border.
                if (a == 0) transparent++;
                if (a <= 8) nearTransparent++;
                if (a > 220) visible++;
              }
              final area = image.width * image.height;
              expect(visible, greaterThan(area ~/ 8), reason: source);
              expect(nearTransparent, greaterThan(area ~/ 5), reason: source);
              expect(transparent, isPositive, reason: source);
            } else if (source == theme.illustration) {
              expect(image.width, inInclusiveRange(1600, 1700));
              expect(image.width / image.height, closeTo(16 / 9, 0.02));
            } else {
              expect(image.height, inInclusiveRange(1500, 1800));
              expect(image.width / image.height, inInclusiveRange(0.48, 0.65));
            }
          } finally {
            image.dispose();
          }
        } finally {
          codec.dispose();
        }
      }
    }
    expect(used, hasLength(27));
    expect(bytes, lessThan(4 * 1024 * 1024));
  });

  test('Only the matching painting can request a token crop', () {
    for (final id in _ids) {
      final theme = _theme(id);
      for (final path in [
        'custom/portrait.webp',
        theme.illustrationMobile!,
        theme.relicIllustration!,
        _theme(_ids.firstWhere((other) => id != other)).illustration!,
      ]) {
        expect(OculumMonsterTheme.tokenFraming(id, path), isNull);
      }
      for (final density in [1.0, 2.0, 2.5, 3.0]) {
        final frame = OculumMonsterTheme.tokenFraming(
          id,
          theme.illustration!,
          devicePixelRatio: density,
        )!;
        expect(frame.anchor.x.abs(), lessThanOrEqualTo(1));
        expect(frame.anchor.y.abs(), lessThanOrEqualTo(1));
        expect(frame.zoom, inInclusiveRange(1.0, 2.5));
        final detailed =
            id == 'inspired_falena_sepolcro' ||
            id == 'inspired_pipistrello_iride';
        expect(
          frame.cacheSize,
          id == 'lumaca_pelosa_seta'
              ? 256
              : density >= 2.5 && detailed
              ? 512
              : 384,
        );
      }
    }
  });

  testWidgets('Rotation selects the right asset and bounds decoding', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    for (final id in _ids) {
      final theme = _theme(id);
      for (final size in [const Size(390, 844), const Size(1440, 1000)]) {
        t.view.physicalSize = size;
        await t.pumpWidget(
          MediaQuery(
            data: MediaQueryData(size: size, devicePixelRatio: 3),
            child: OculumPairedMonsterScene(theme: theme),
          ),
        );
        final widget = t.widget<Image>(find.byType(Image));
        final image = widget.image as ResizeImage;
        final mobile = size.height > size.width;
        expect(
          (image.imageProvider as AssetImage).assetName,
          mobile ? theme.illustrationMobile : theme.illustration,
        );
        expect(image.width, mobile ? 960 : 1672);
        expect(widget.excludeFromSemantics, isTrue);
        expect(widget.fit, BoxFit.cover);
        expect(t.takeException(), isNull);
      }
    }
    await t.pumpWidget(const SizedBox.shrink());
  });
}
