import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/pages/oculum_dungeon/monster_book.dart';
import 'package:oculum/widgets/oculum_monster_theme.dart';
import 'package:pointycastle/digests/sha256.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'both new creatures have their exact theme and no imposed Book portrait',
    () async {
      final receipt =
          jsonDecode(
                File(
                  'docs/theme-art/approved-fayrek-and-mud-boar-20261129.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final choices = (receipt['choices'] as List).cast<Map<String, dynamic>>();
      expect(choices.map((choice) => choice['id']), [
        'fayrek',
        oculumBipedMudBoarId,
      ]);
      for (final choice in choices) {
        final entry = monsterBookEntryById(choice['id'] as String)!;
        final asset = choice['runtimeWebP'] as String;
        expect(entry.spriteAssetPath, isEmpty);
        expect(oculumCreatureRecognitionTheme(entry).illustration, asset);
        final data = await rootBundle.load(asset);
        final bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        final hash = SHA256Digest()
            .process(bytes)
            .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
            .join();
        expect(hash, choice['sha256']);
      }
    },
  );

  test('approved monster art loads and cosmetic choices weigh zero', () async {
    final choices =
        (jsonDecode(
                  File(
                    'docs/theme-art/approved-monsters-20261129.json',
                  ).readAsStringSync(),
                )['choices']
                as List)
            .cast<Map<String, dynamic>>();
    expect(choices, hasLength(37));
    for (final choice in choices) {
      final id = choice['id'] as String;
      final path = choice['runtimeWebP'] as String;
      final entry = monsterBookEntryById(id)!;
      if (choice['role'] == 'variant') {
        final color = oculumMonsterColors(
          entry,
        ).singleWhere((color) => color.id == choice['visualVariantId']);
        expect(color.weight, 0);
        expect(OculumMonsterTheme(entry, color).illustration, path);
      } else {
        final grade = (choice['minimumGrade'] as int?) ?? 0;
        expect(
          OculumMonsterTheme.desktopIllustrationForId(id, grade: grade),
          path,
        );
      }
      final bundle = await rootBundle.load(path);
      final bytes = bundle.buffer.asUint8List(
        bundle.offsetInBytes,
        bundle.lengthInBytes,
      );
      final hash = SHA256Digest()
          .process(bytes)
          .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
          .join();
      expect(hash, choice['sha256']);
    }
  });

  test(
    'Gambio uses the approved C rendering through Grade I and H from Grade II',
    () {
      final gambio = monsterBookEntryById('orea_gambio')!;
      final color = oculumMonsterColors(gambio).first;
      for (final grade in [0, 1, 2, 3]) {
        final suffix = grade < 2
            ? 'c_render_f_a8598980.webp'
            : 'h_12051427.webp';
        final theme = OculumMonsterTheme(gambio, color, grade: grade);
        expect(theme.illustration, endsWith(suffix));
        expect(
          oculumMonsterThemeById(theme.id, grade: grade)?.illustration,
          theme.illustration,
        );
        expect(
          oculumCreatureRecognitionTheme(gambio, grade: grade).illustration,
          theme.illustration,
        );
      }
    },
  );

  test(
    'all selected desktop art belongs to the exact catalogue entry',
    () async {
      const ids = [
        'armadillo_corazzato_variante_placche_scolpite',
        'armadillo_corazzato_variante_scaglie_larghe',
        'costrutto_minore',
        'costrutto_minore_variante_trapezoidale',
        'costrutto_minore_variante_rapido',
        'mosca_campana',
        'mosca_campana_variante_oculum_ametista',
        'ciclo_cinghiale_fango',
        'ciclo_cinghiale_fango_variante_chikar',
        'ciclo_uomo_cactus',
        'ciclo_uomo_cactus_variante_aberion_blu',
        'ciclo_uomo_cactus_variante_aberion',
        'ciclo_airone_guado_quieto',
        'ciclo_airone_guado_quieto_variante_colorato',
        'ciclo_airone_guado_quieto_variante_lunare',
        'ciclo_tartaruga_pioggia_chiara',
        'ciclo_tartaruga_pioggia_chiara_variante_solida',
        'ciclo_tartaruga_pioggia_chiara_variante_incantatrice',
        'weak_horror_larva',
        'weak_horror_larva_variante_potenziata',
        'weak_horror_larva_variante_velenosa',
        'ferrynox',
        'ferrynox_variante_dune_vetro',
        'ferrynox_variante_foresta_scoria',
        'anfravyre',
        'anfravyre_variante_gallerie_indaco',
        'anfravyre_variante_pietra_nera',
      ];
      for (final id in ids) {
        final creature = monsterBookEntryById(id);
        expect(creature?.id, id);
        expect(creature?.spriteAssetPath, isEmpty);
        final path = OculumMonsterTheme.desktopIllustrationForId(id);
        expect(
          path,
          'assets/oculum/home_art_authored/theme_${id}_ink_20261128.webp',
        );
        final art = await rootBundle.load(path!);
        expect(art.lengthInBytes, greaterThan(1024));
        expect(
          String.fromCharCodes(
            art.buffer.asUint8List(art.offsetInBytes + 8, 4),
          ),
          'WEBP',
        );
      }
    },
  );
}
