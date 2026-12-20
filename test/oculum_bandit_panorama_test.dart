import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/catalog/monsters/monster_book.dart';
import 'package:oculum/widgets/oculum_monster_theme.dart';
import 'package:oculum/widgets/oculum_theme_sheet_art.dart';

const _ids = {
  'scostubandito_miniera',
  'scostubandito_postea',
  'scostubandito_dune',
  'scostubandito_azzurro',
  'scostubandito_rosa',
  'scostubandito_infernale',
  'scostubandito_caramella',
  'scostubandito_pirata',
  'scostubandito_nuvole',
  'scostubandito_oblio',
  'scostubandito_ferro_lunare',
  'scostubandito_cisterne',
  'scostubandito_isole',
  'scostubandito_ghiacci',
  'scostubandito_traghetto',
  'scostubandito_coro',
  'scostubandito_shadow_hell',
  'scostubandito_soglia',
  'granscostumato_elite',
};

String _asset(String id) =>
    'assets/oculum/home_art_authored/theme_${id}_ink_20261220.webp';

void main() {
  test('Each scout panorama is a decodable landscape image', () async {
    for (final id in _ids) {
      final image = File(_asset(id));
      expect(image.existsSync(), isTrue, reason: id);
      final codec = await ui.instantiateImageCodec(await image.readAsBytes());
      try {
        final frame = await codec.getNextFrame();
        expect(frame.image.width, greaterThanOrEqualTo(1200), reason: id);
        expect(frame.image.height, greaterThanOrEqualTo(720), reason: id);
        expect(frame.image.width, greaterThan(frame.image.height), reason: id);
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
    }
  });

  test(
    'Every lookout resolves one panorama, without inventing phone art or a relic',
    () {
      final prior = {...oculumMonsterThemeUnlocks.value};
      final paths = <String>{};
      for (final id in _ids) {
        final entry = monsterBookEntryById(id)!;
        final theme = oculumCreatureRecognitionTheme(entry);
        expect(theme.monster.id, id);
        expect(theme.illustration, _asset(id));
        expect(paths.add(theme.illustration!), isTrue);
        expect(theme.hasCenteredPanorama, isTrue);
        expect(theme.desktopSubjectFocus, const Offset(.5, .5));
        expect(theme.illustrationMobile, isNull);
        expect(theme.relicIllustration, isNull);
        expect(theme.hasPairedScene, isFalse);
        for (final color in oculumMonsterColors(entry)) {
          final saved = OculumMonsterTheme(entry, color);
          expect(
            oculumMonsterThemeById(saved.id, grade: 2)?.illustration,
            _asset(id),
          );
        }
      }
      expect(paths, hasLength(19));
      expect(oculumMonsterThemeUnlocks.value, prior);
      expect(
        OculumMonsterTheme.desktopIllustrationForId('scostubandito_unknown'),
        isNull,
      );
      expect(
        OculumMonsterTheme.desktopIllustrationForId('scostubanditi'),
        endsWith('/theme_scostubanditi_canon_20261118_ink_b1.webp'),
      );
      expect(
        OculumMonsterTheme.desktopIllustrationForId('granscostumato'),
        endsWith('/theme_granscostumato_canon_20261118_v3.webp'),
      );
      final opalus = oculumCreatureRecognitionTheme(
        monsterBookEntryById('opalus')!,
      );
      expect(opalus.hasPairedScene, isTrue);
      expect(opalus.hasCenteredPanorama, isFalse);
    },
  );

  test(
    'A wolf can reuse only its Postea panorama, without a new species ID',
    () {
      final art = _asset('scostubandito_postea');
      expect(
        OculumMonsterTheme.summonIllustration(kind: 'lupo_meccanico_postea'),
        art,
      );
      expect(OculumMonsterTheme.summonIllustration(published: art), art);
      expect(OculumMonsterTheme.summonIllustration(kind: 'doppione'), isNull);
      expect(
        OculumMonsterTheme.summonIllustration(
          published: _asset('scostubandito_rosa'),
        ),
        isNull,
      );
      expect(OculumMonsterTheme.summonIllustration(published: ''), isNull);
      expect(
        OculumMonsterTheme.desktopIllustrationForId('lupo_meccanico_postea'),
        isNull,
      );
    },
  );

  testWidgets('A turn of the phone keeps the same centered, bounded source', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    const id = 'scostubandito_postea';
    final theme = oculumCreatureRecognitionTheme(monsterBookEntryById(id)!);
    for (final size in [
      const Size(320, 680),
      const Size(680, 320),
      const Size(1440, 900),
    ]) {
      t.view.physicalSize = size;
      await t.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: size, devicePixelRatio: 2),
          child: OculumPairedMonsterScene(theme: theme),
        ),
      );
      final widget = t.widget<Image>(find.byType(Image));
      final provider = widget.image as ResizeImage;
      expect((provider.imageProvider as AssetImage).assetName, _asset(id));
      expect(provider.width, inInclusiveRange(1280, 1672));
      expect(widget.fit, BoxFit.cover);
      expect(widget.alignment, Alignment.center);
      expect(t.takeException(), isNull);
    }
    await t.pumpWidget(const SizedBox.shrink());
  });
}
