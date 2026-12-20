import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../catalog/monsters/monster_book.dart';
import 'oculum_approved_theme_art.dart';
import 'oculum_optimized_monster_art_assets.dart';

part 'oculum_monster_ink_20261129.dart';
part 'oculum_monster_ink_20261220.dart';

/// Maps a canonical stock artwork key to its bundled lossless derivative.
/// The original key remains valid in saved sheets, themes and campaigns.
String? oculumMonsterArtworkAsset(String? source) {
  if (source == null) return null;
  const sourceDirectory = 'assets/oculum/home_art/';
  // Most artwork paths are already in asset format. Avoid normalizing paths
  // outside the legacy directory unless they actually contain separators.
  final normalized = source.contains(r'\')
      ? source.replaceAll(r'\', '/')
      : source;
  if (!normalized.startsWith(sourceDirectory)) {
    return source;
  }
  final filename = normalized.substring(sourceDirectory.length);
  if (!oculumOptimizedMonsterArtFilenames.contains(filename)) return source;
  final stem = filename.substring(0, filename.length - '.png'.length);
  return 'assets/oculum/home_art_webp/$stem.webp';
}

/// Cosmetic data only: these weights never change a creature's statistics.
@immutable
class OculumCreatureColor {
  const OculumCreatureColor(this.id, this.name, this.color, this.weight);
  final String id, name;
  final Color color;
  final int weight;
}

int oculumMonsterArtSeed(String value) =>
    value.codeUnits.fold(17, (seed, unit) => (seed * 31 + unit) & 0x7fffffff);

/// Pending variant art may use its labelled base form without changing stats.
OculumMonsterTheme oculumCreatureRecognitionTheme(
  MonsterBookEntry entry, {
  int grade = 0,
}) {
  final exact = OculumMonsterTheme(
    entry,
    oculumMonsterColors(entry).first,
    grade: grade,
  );
  if (exact.illustration != null) return exact;
  final baseId = entry.id.replaceFirst(RegExp(r'_variante_[a-z]+$'), '');
  final base = baseId == entry.id ? null : monsterBookEntryById(baseId);
  if (base == null) return exact;
  final fallback = OculumMonsterTheme(
    base,
    oculumMonsterColors(base).first,
    grade: grade,
  );
  return fallback.illustration == null ? exact : fallback;
}

List<OculumCreatureColor> oculumMonsterColors(MonsterBookEntry monster) {
  if (monster.encounterRules['lunarGuardFamily'] == true) {
    return [
      OculumCreatureColor(
        'canonico',
        'Argento annerito · ${monster.encounterRules['infernalIk'] == true ? 'Rosa infernale' : 'Viola lunare'}',
        monster.encounterRules['infernalIk'] == true
            ? const Color(0xff8f1b5b)
            : const Color(0xff6a4cb0),
        100,
      ),
    ];
  }
  const violet = Color(0xffab91cf);
  const gold = Color(0xffc4a365);
  final id = monster.id;
  if (id == 'bramble') {
    return const [
      OculumCreatureColor('muschio', 'Muschio', Color(0xffa8b86a), 65),
      OculumCreatureColor('sottobosco', 'Sottobosco', Color(0xff7e9a7b), 25),
      OculumCreatureColor(
        'corteccia',
        'Corteccia ambrata',
        Color(0xffb9a177),
        10,
      ),
    ];
  }
  if (id == 'ombra_ignota') {
    return const [OculumCreatureColor('ossidiana', 'Ossidiana', violet, 100)];
  }
  if (id.contains('maschera')) {
    final (name, color) = id.endsWith('verde')
        ? ('Giada', const Color(0xff70a68a))
        : id.endsWith('rossa')
        ? ('Cinabro', const Color(0xffce7d73))
        : id.endsWith('blu')
        ? ('Zaffiro', const Color(0xff80a8cb))
        : id.endsWith('viola')
        ? ('Ametista', violet)
        : id.contains('solare') || id.contains('angelica')
        ? ('Oro pallido', gold)
        : ('Avorio', const Color(0xffbfb9a7));
    return [OculumCreatureColor('canonico', name, color, 100)];
  }
  if (id == 'nuvi') {
    return const [
      OculumCreatureColor('avorio', 'Avorio', Color(0xffd2c3a4), 32),
      OculumCreatureColor('lavanda', 'Lavanda', Color(0xffb6a1d0), 22),
      OculumCreatureColor('pesca', 'Pesca', Color(0xffdba58b), 18),
      OculumCreatureColor('celeste', 'Celeste', Color(0xff93bed0), 16),
      OculumCreatureColor('menta', 'Menta', Color(0xff92b9a1), 12),
    ];
  }
  if (id.contains('pupazzo')) {
    return const [
      OculumCreatureColor('ardesia', 'Ardesia', Color(0xff91a2ae), 40),
      OculumCreatureColor('prugna', 'Prugna', Color(0xffb28aa6), 25),
      OculumCreatureColor('muschio', 'Muschio', Color(0xff9eaa7c), 20),
      OculumCreatureColor('blu_notte', 'Blu notte', Color(0xff8297b3), 15),
    ];
  }
  if (id.contains('sunshine')) {
    return const [OculumCreatureColor('oro', 'Oro', gold, 100)];
  }
  if (id.contains('observer') || id.contains('denero')) {
    return const [OculumCreatureColor('viola', 'Viola Oculum', violet, 100)];
  }
  final element = monster.elementId;
  if (monster.planeIds.contains('postea') ||
      id.contains('meccan') ||
      id.contains('bot') ||
      id.contains('runic')) {
    return const [
      OculumCreatureColor('rame', 'Rame ossidato', Color(0xff9eb6a7), 45),
      OculumCreatureColor('acciaio', 'Acciaio brunito', Color(0xff9ba9bb), 35),
      OculumCreatureColor('ottone', 'Ottone', gold, 20),
    ];
  }
  final (name, color) = switch (_bookPaintings[id]) {
    final art? => (art.pigment, art.accent),
    null => switch (element) {
      'fuoco' => ('Brace', const Color(0xffe89770)),
      'lava' => ('Lava', const Color(0xffedaa60)),
      'demoniaco' => ('Cinabro', const Color(0xffdf8077)),
      'diabolico' => ('Rubino lunare', const Color(0xffcd849f)),
      'solare' => ('Oro solare', const Color(0xffdfb85e)),
      'luce' => ('Champagne', const Color(0xffddd1a0)),
      'angelico' => ('Avorio dorato', const Color(0xffd8d7b1)),
      'acqua' => ('Azzurro profondo', const Color(0xff79b7d3)),
      'gelo' || 'ghiaccio' => ('Cristallo di brina', const Color(0xffacd8e5)),
      'fulmine' => ('Ambra elettrica', const Color(0xffddc46e)),
      'energia' => ('Ciano', const Color(0xff87d2de)),
      'buio' => ('Viola notte', const Color(0xffaa9ac9)),
      'oblio' || 'vuoto' => ('Ametista scura', const Color(0xffbc94ce)),
      'psichico' => ('Orchidea', const Color(0xffce96c9)),
      'sogno' => ('Lavanda', const Color(0xffb5b5e4)),
      'oculum' => ('Viola Oculum', violet),
      'vento' => ('Verde aria', const Color(0xff98cbb9)),
      'nuvola' => ('Perla azzurra', const Color(0xffbecae3)),
      'veleno' => ('Chartreuse', const Color(0xffb2c771)),
      'natura' => ('Muschio', const Color(0xff97bb82)),
      'terra' => ('Ocra', const Color(0xffc2a074)),
      'roccia' => ('Ardesia', const Color(0xffaeb2ad)),
      _ => ('Bruno', const Color(0xffb7a38a)),
    },
  };
  return [
    OculumCreatureColor('naturale', name, color, 65),
    OculumCreatureColor(
      'scuro',
      '$name scuro',
      Color.lerp(color, const Color(0xff5b5861), .30)!,
      25,
    ),
    OculumCreatureColor(
      'pallido',
      '$name pallido',
      Color.lerp(color, const Color(0xffdfd6c4), .35)!,
      10,
    ),
    if (id == 'velario_uncinato' || id == 'occhio_quadrilama')
      const OculumCreatureColor(
        'ink_verderame',
        'Verderame',
        Color(0xff8aab9c),
        0,
      ),
    if (id == 'occhio_quadrilama')
      const OculumCreatureColor(
        'ink_perla',
        'Nervo di perla',
        Color(0xffbda5c7),
        0,
      ),
    ...?_november29MonsterArt[id]?.variants.values.map(
      (variant) => variant.color,
    ),
  ];
}

OculumCreatureColor oculumRollMonsterColor(
  MonsterBookEntry monster, {
  math.Random? random,
}) {
  final colors = oculumMonsterColors(monster);
  var roll = (random ?? math.Random.secure()).nextInt(
    colors.fold(0, (n, c) => n + c.weight),
  );
  for (final color in colors) {
    roll -= color.weight;
    if (roll < 0) return color;
  }
  return colors.last;
}

const _november9ApprovedDesktopIds = {
  'aberrazione_oro_marmo_intermedia_angelica',
  'aberrazione_oro_marmo_intermedia_solare',
  'aberrazione_oro_marmo_maggiore_angelica',
  'aberrazione_oro_marmo_maggiore_solare',
  'aberrazione_oro_marmo_minore_angelica',
  'aberrazione_oro_marmo_minore_solare',
  'aberrazione_oro_marmo_superiore_angelica',
  'aberrazione_oro_marmo_superiore_solare',
  'agla_variante_corazzata',
  'ammasso_carne_ossa_errante_variante_rituale',
  'ammasso_pustoloso',
  'angelo_fustigatore_variante_rituale',
  'angelo_palpebra_sporca_variante_veterana',
  'araldo_raggio_angelico_variante_errante',
  'arcangelo',
  'arcangelo_variante_errante',
  'arpia_base_variante_veterana',
  'baby_forest_demon_variante_rituale',
  'base_affogato_01',
  'bestia_invisibile_del_vantaggio',
  'habitat_affogato_anguilla_delle_campane_sommerse_variante_rituale',
  'habitat_angelico_araldo_della_scala_luminosa',
  'habitat_angelico_araldo_della_scala_luminosa_variante_veterana',
  'habitat_angelico_ariete_delle_porte_celesti',
  'habitat_angelico_ariete_delle_porte_celesti_variante_corazzata',
  'habitat_demoniaco_araldo_delle_cicatrici_ardenti',
  'habitat_demoniaco_araldo_delle_cicatrici_ardenti_variante_rituale',
  'habitat_diabolico_araldo_delle_corone_fuse',
  'habitat_diabolico_araldo_delle_corone_fuse_variante_errante',
  'habitat_foresta_elementale_antico_dei_venti_elementi_variante_errante',
  'habitat_isole_airone_delle_correnti_inverse',
  'habitat_isole_airone_delle_correnti_inverse_variante_rituale',
  'habitat_morti_araldo_delle_tombe_aperte',
  'habitat_morti_bambola_di_ceneri',
  'habitat_morti_bambola_di_ceneri_variante_corazzata',
  'habitat_morti_becchino_dalle_mani_lunghe_variante_errante',
  'habitat_oblio_araldo_del_silenzio_assoluto',
  'habitat_oblio_araldo_del_silenzio_assoluto_variante_errante',
  'habitat_postea_anguilla_del_trasformatore_variante_errante',
  'habitat_postea_archivista_della_citt_errante_variante_corazzata',
  'habitat_postea_automate_infermiere_guasto',
  'habitat_sacro_aberrazione_del_coro_diviso_variante_errante',
  'habitat_sacro_araldo_del_sole_ferito',
  'habitat_sacro_araldo_del_sole_ferito_variante_errante',
  'habitat_shadow_hell_araldo_della_fenditura_nera',
  'habitat_shadow_hell_araldo_della_fenditura_nera_variante_veterana',
  'habitat_vero_inferno_araldo_della_cenere_eterna_variante_rituale',
};

const _november5ApprovedDesktopIds = {
  'minotauro_base',
  'minotauro_base_variante_errante',
  'mimic_base',
  'mimic_base_variante_corazzata',
  'troll_base_variante_veterana',
  'costrutto_dei_tre_crani',
  'scheletro_delle_lame_di_brina',
  'cacciatore_della_cresta_glaciale',
  'arciere_del_gelo_cavo',
  'gigante_della_clava_polarnotte',
  'ice_shield',
  'idrax',
};

const _november6ApprovedDesktopIds = {
  'basilisco_base',
  'capitano_della_ruggine',
  'coniglio_plasma',
  'araldo_bozzoli',
  'base_ghiaccio_02',
  'lumaca_assassina',
  'base_postea_07',
  'habitat_morti_becchino_dalle_mani_lunghe',
  'bandito_base',
  'base_nuvole_07',
  'arpia_base',
  'habitat_vero_inferno_araldo_della_cenere_eterna',
  'weak_horror_ciste',
  'ciclo_custode_nastri_sospesi',
  'habitat_affogato_anguilla_delle_campane_sommerse',
  'ciclo_cavaliere_filo_oro',
  'quadribrachio_ambra',
  'topo_con_mani',
  'marshmallow',
  'serafino_angelico',
  'habitat_ghiaccio_falena_della_neve_nera',
  'gigante_comune',
  'gigante_comune_variante_massiccia',
  'inspired_pipistrello_cavernicolo',
  'snorlo',
  'weak_horror_portalanterna',
  'weak_horror_cucitore',
  'ciclo_melma_null',
  'serafino_solare',
  'ciclo_golem_brina_profonda',
  'ciclo_araldo_sei_albe',
  'ciclo_porcello_fango_grasso',
  'ciclo_solare_siccita',
  'araldo_raggio_angelico',
  'angelo_palpebra_sporca',
  'black_dragon_shield',
};

const _caproneApprovedDesktopIds = {
  'caprone_d_ossa',
  'caprone_scheletrico_nero',
  'habitat_diabolico_caprone_della_fossa_di_vetro',
  'habitat_diabolico_caprone_della_fossa_di_vetro_variante_errante',
  'habitat_foresta_elementale_caprone_della_brace_empia',
  'habitat_foresta_elementale_caprone_della_brace_empia_variante_rituale',
  'habitat_vero_inferno_caprone_dei_troni_bruciati',
  'habitat_vero_inferno_caprone_dei_troni_bruciati_variante_corazzata',
};

const _lotTwoApprovedDesktopIds = {
  'bestia_invisibile_del_vantaggio_variante_errante',
  'bringi_variante_veterana',
  'bunnys_variante_veterana',
  'cane_di_cenere_variante_errante',
  'habitat_morti_campanaro_delle_anime_ferme',
  'habitat_morti_campanaro_delle_anime_ferme_variante_errante',
  'hero_path_capo_cervelli',
  'hero_path_capo_cervelli_variante_corazzata',
  'inspired_bruto_sorriso_cavo_variante_corazzata',
};

const _november7ApprovedDesktopIds = {
  'ciclope_non_morto',
  'costrutto_rinsecchito',
  'cuore_lava',
  'elementale_ombra_minore',
  'elementale_sangue_minore',
  'forest_rune_golem',
  'golem_di_pietra_base',
  'golem_lava',
  'habitat_mezzano_bandito_della_maschera_di_corteccia',
  'inspired_bruto_sorriso_cavo',
  'inspired_rospaccio_rosso',
  'inspired_sentinella_spirale',
  'inspired_teschio_brina',
  'inspired_troll_delle_caverne',
  'king_slime',
  'lich_minore_base',
  'mother_slime',
  'scheletro_base',
};

const _november6SecondApprovedDesktopAssets = <String, String>{
  'angelo_protettore_variante_corazzata':
      'assets/oculum/home_art/theme_angelo_protettore_variante_corazzata_canon_20261106_votes2.png',
  'armaiolo_della_fila_lunga':
      'assets/oculum/home_art/theme_armaiolo_della_fila_lunga_canon_20261106_votes2.png',
  'armaiolo_della_fila_lunga_variante_rituale':
      'assets/oculum/home_art/theme_armaiolo_della_fila_lunga_variante_rituale_canon_20261106_votes2.png',
  'baby_forest_demon':
      'assets/oculum/home_art/theme_baby_forest_demon_canon_20261106_votes2.png',
  'baby_rock_rhino':
      'assets/oculum/home_art/theme_baby_rock_rhino_canon_20261106_votes2.png',
  'baby_rock_rhino_variante_veterana':
      'assets/oculum/home_art/theme_baby_rock_rhino_variante_veterana_canon_20261106_votes2.png',
  'bambola_vapium_variante_veterana':
      'assets/oculum/home_art/theme_bambola_vapium_variante_veterana_canon_20261106_votes2.png',
  'bandito_base_variante_veterana':
      'assets/oculum/home_art/theme_bandito_base_variante_veterana_canon_20261106_votes2.png',
  'base_foresta_01':
      'assets/oculum/home_art/theme_base_foresta_01_canon_20261106_votes2.png',
  'base_ghiaccio_04':
      'assets/oculum/home_art/theme_base_ghiaccio_04_canon_20261106_votes2.png',
  'base_ghiaccio_10':
      'assets/oculum/home_art/theme_base_ghiaccio_10_canon_20261106_votes2.png',
  'base_mezzano_01':
      'assets/oculum/home_art/theme_base_mezzano_01_canon_20261106_votes2.png',
  'base_mezzano_08':
      'assets/oculum/home_art/theme_base_mezzano_08_canon_20261106_votes2.png',
  'basilisco_base_variante_veterana':
      'assets/oculum/home_art/theme_basilisco_base_variante_veterana_canon_20261106_votes2.png',
  'cane_di_cenere':
      'assets/oculum/home_art/theme_cane_di_cenere_canon_20261106_votes2.png',
  'capitano_della_ruggine_variante_errante':
      'assets/oculum/home_art/theme_capitano_della_ruggine_variante_errante_canon_20261106_votes2.png',
  'ciclo_cervo_radure_miti':
      'assets/oculum/home_art/theme_ciclo_cervo_radure_miti_canon_20261106_votes2.png',
  'ciclo_gigante_goblin':
      'assets/oculum/home_art/theme_ciclo_gigante_goblin_canon_20261106_votes2.png',
  'ciclo_guardiano_dodici_rintocchi':
      'assets/oculum/home_art/theme_ciclo_guardiano_dodici_rintocchi_canon_20261106_votes2.png',
  'ciclo_gufo_stelle_alleate':
      'assets/oculum/home_art/theme_ciclo_gufo_stelle_alleate_canon_20261106_votes2.png',
  'ciclo_la_follia':
      'assets/oculum/home_art/theme_ciclo_la_follia_canon_20261106_votes2.png',
  'ciclo_larva_nome_vuoto':
      'assets/oculum/home_art/theme_ciclo_larva_nome_vuoto_canon_20261106_votes2.png',
  'ciclo_lepre_guscio_quieto':
      'assets/oculum/home_art/theme_ciclo_lepre_guscio_quieto_canon_20261106_votes2.png',
  'ciclo_lupo_lunare':
      'assets/oculum/home_art/theme_ciclo_lupo_lunare_canon_20261106_votes2.png',
  'ciclo_rospo_gronde_marce':
      'assets/oculum/home_art/theme_ciclo_rospo_gronde_marce_canon_20261106_votes2.png',
  'ciclo_scarabeo_sigillo_ardente':
      'assets/oculum/home_art/theme_ciclo_scarabeo_sigillo_ardente_canon_20261106_votes2.png',
  'ciclo_scorpione_cisterne_secche':
      'assets/oculum/home_art/theme_ciclo_scorpione_cisterne_secche_canon_20261106_votes2.png',
  'ciclo_volpe_lanterne_spente':
      'assets/oculum/home_art/theme_ciclo_volpe_lanterne_spente_canon_20261106_votes2.png',
  'ciclope_del_fato':
      'assets/oculum/home_art/theme_ciclope_del_fato_canon_20261106_votes2.png',
  'cloud_beast_variante_corazzata':
      'assets/oculum/home_art/theme_cloud_beast_variante_corazzata_canon_20261106_votes2.png',
  'coboldo_di_brina':
      'assets/oculum/home_art/theme_coboldo_di_brina_canon_20261106_votes2.png',
  'coboldo_minatore':
      'assets/oculum/home_art/theme_coboldo_minatore_canon_20261106_votes2.png',
  'coboldo_runico_postea':
      'assets/oculum/home_art/theme_coboldo_runico_postea_canon_20261106_votes2.png',
  'cultist_of_purple_eyes':
      'assets/oculum/home_art/theme_cultist_of_purple_eyes_canon_20261106_votes2.png',
  'demone_glaciale_intermedio':
      'assets/oculum/home_art/theme_demone_glaciale_intermedio_canon_20261106_votes2.png',
  'demone_glaciale_maggiore':
      'assets/oculum/home_art/theme_demone_glaciale_maggiore_canon_20261106_votes2.png',
  'demone_glaciale_minore':
      'assets/oculum/home_art/theme_demone_glaciale_minore_canon_20261106_votes2.png',
  'demone_intermedio':
      'assets/oculum/home_art/theme_demone_intermedio_canon_20261106_votes2.png',
  'demone_maggiore':
      'assets/oculum/home_art/theme_demone_maggiore_canon_20261106_votes2.png',
  'demone_minore':
      'assets/oculum/home_art/theme_demone_minore_canon_20261106_votes2.png',
  'duellante_senza_palpebre':
      'assets/oculum/home_art/theme_duellante_senza_palpebre_canon_20261106_votes2.png',
  'gatto_ciotola':
      'assets/oculum/home_art/theme_gatto_ciotola_canon_20261106_votes2.png',
  'gigante_scheletro':
      'assets/oculum/home_art/theme_gigante_scheletro_canon_20261106_votes2.png',
  'gnoll_diabolico':
      'assets/oculum/home_art/theme_gnoll_diabolico_canon_20261106_votes2.png',
  'guardia_del_pozzo':
      'assets/oculum/home_art/theme_guardia_del_pozzo_canon_20261106_votes2.png',
  'habitat_foresta_elementale_antico_dei_venti_elementi':
      'assets/oculum/home_art/theme_habitat_foresta_elementale_antico_dei_venti_elementi_canon_20261106_votes2.png',
  'habitat_mezzano_bandito_della_maschera_di_corteccia_variante_errante':
      'assets/oculum/home_art/theme_habitat_mezzano_bandito_della_maschera_di_corteccia_variante_errante_canon_20261106_votes2.png',
  'habitat_nuvole_rocciose_cinghiale_delle_creste_volanti':
      'assets/oculum/home_art/theme_habitat_nuvole_rocciose_cinghiale_delle_creste_volanti_canon_20261106_votes2.png',
  'habitat_postea_archivista_della_citt_errante':
      'assets/oculum/home_art/theme_habitat_postea_archivista_della_citt_errante_canon_20261106_votes2.png',
  'inspired_basilisco_delle_rovine':
      'assets/oculum/home_art/theme_inspired_basilisco_delle_rovine_canon_20261106_votes2.png',
  'inspired_basilisco_delle_rovine_variante_corazzata':
      'assets/oculum/home_art/theme_inspired_basilisco_delle_rovine_variante_corazzata_canon_20261106_votes2.png',
  'kobold_base':
      'assets/oculum/home_art/theme_kobold_base_canon_20261106_votes2.png',
  'lupo_runico_postea':
      'assets/oculum/home_art/theme_lupo_runico_postea_canon_20261106_votes2.png',
  'weak_horror_affamato':
      'assets/oculum/home_art/theme_weak_horror_affamato_canon_20261106_votes2.png',
  'weak_horror_lacrimante':
      'assets/oculum/home_art/theme_weak_horror_lacrimante_canon_20261106_votes2.png',
};

const _november15ApprovedDesktopIds = {
  'aberrazione_oro_marmo_intermedia_angelica',
  'aberrazione_oro_marmo_intermedia_solare',
  'aberrazione_oro_marmo_superiore_angelica',
  'aculotide',
  'acuagoblin_variante_curioso',
  'acuagoblin_variante_predatore',
  'acuagoblin_variante_territoriale',
  'agla_variante_corazzata',
  'air_navigator',
  'ammasso_carne_ossa_errante_variante_rituale',
  'ammasso_pustoloso',
  'angelo_fustigatore_variante_rituale',
  'arcangelo_variante_errante',
  'armadillo_cristallo',
  'armadillo_legno',
  'armadillo_sabbia',
  'armaiolo_della_fila_lunga_variante_rituale',
  'arpia_base_variante_veterana',
  'baby_forest_demon',
  'baby_forest_demon_variante_rituale',
  'baby_rock_rhino',
  'baby_rock_rhino_variante_intermedia',
  'baby_rock_rhino_variante_veterana',
  'bambola_vapium_variante_veterana',
  'bandito_base_variante_veterana',
  'base_ghiaccio_05',
  'bunnys',
  'bunnys_variante_veterana',
  'ciclo_forest_demon_blu',
  'ciclope_del_fato',
  'corvo_della_morte_evoluto',
  'crostaceo_corazzato',
  'cuore_lava_variante_corazzata',
  'custode_campana_cieca',
  'cynervail',
  'demone_glaciale_minore',
  'distruttor_caramella',
  'divoramitu',
  'divoramitu_elite',
  'durafur',
  'errante_della_forza',
  'errante_della_resistenza',
  'fata_cacciatrice',
  'ferrugryp',
  'forest_demon',
  'forest_demon_errato',
  'golem_runico_variante_veterana',
  'grofix',
  'guardia_solare',
  'guardia_solare_elite',
  'guardiano_solare',
  'habitat_demoniaco_regina_delle_gole_vulcaniche',
  'habitat_foresta_elementale_ragno_della_linfa_acida',
  'habitat_nuvole_rocciose_cinghiale_delle_creste_volanti_variante_errante',
  'idra_base',
  'larva_del_vespro',
  'larva_del_vespro_variante_errante',
  'larva_lava_variante_corazzata',
  'lignobark',
  'lupo_delle_nevi',
  'lupo_infernale_del_ghiaccio',
  'mammuth_in_decomposizione',
  'marionettista_boss',
  'meccanio_ammaccato_variante_errante',
  'oblyvuard',
  'ombra_ignota',
  'osycleiv',
  'pawn_guardiano',
  'pinepine',
  'sanguifang',
  'scheletro_bombarolo',
  'sciamano_malizioso',
  'sensimoss',
  'snorlo',
  'snorlo_variante_corazzata',
  'sonoreye',
  'sposa_marea_nera',
  'topo_mutante',
  'troll_base_variante_veterana',
};

const _forestDemonErratoDesktopIds = {
  'baby_forest_demon_errato',
  'forest_demon_errato',
};

@immutable
class OculumMonsterTheme {
  const OculumMonsterTheme(this.monster, this.color, {this.grade = 0});
  final int grade;
  // BEGIN APPROVED-GALLERY-1205-DESKTOPS-20261118
  static const _november18ApprovedDesktopIds = <String>{
    'habitat_caramella_rospo_di_crema_variante_veterana',
    'habitat_oblio_divoratore_degli_ultimi_nomi_variante_errante',
    'mantide_sanguescatto',
    'teschio_quattro_lame',
    'habitat_caramella_falena_di_zucchero_filato_variante_errante',
    'habitat_isole_razza_del_cielo_basso_variante_corazzata',
    'base_postea_02',
    'weak_horror_mastino',
    'pellegrino_senza_volto_variante_errante',
    'manichino_spada',
  };
  // END APPROVED-GALLERY-1205-DESKTOPS-20261118
  static const _november17ApprovedDesktopIds = {
    'habitat_oblio_ragno_delle_ombre_cancellate_variante_veterana',
    'habitat_morti_regina_delle_cripte_sommerse_variante_corazzata',
    'habitat_diabolico_re_dei_patti_consumati',
    'habitat_vero_inferno_custode_del_cancello_senza_ritorno_variante_rituale',
    'gabli_caverne',
    'habitat_sotterraneo_talpa_dei_cristalli_ciechi',
    'habitat_nuvole_rocciose_serpente_del_cumulonembo_variante_corazzata',
    'habitat_shadow_hell_regina_dello_specchio_dell_oblio_variante_veterana',
    'habitat_isole_vipera_dei_parafulmini_variante_rituale',
    'habitat_postea_serpente_di_cavi_variante_veterana',
    'mosca_campana_variante_veterana',
    'habitat_diabolico_re_dei_patti_consumati_variante_errante',
    'habitat_foresta_elementale_rospo_delle_spore_sonore_variante_veterana',
    'base_mezzano_04',
    'habitat_vero_inferno_segugio_delle_nove_fornaci',
    'uomo_maschera_rossa',
    'hero_path_diverso_lancia_variante_errante',
    'affogato_palmatore_dei_nastri_variante_veleno',
    'habitat_nuvole_rocciose_riccio_delle_saette_corte_variante_corazzata',
    'base_caramella_05',
    'habitat_ghiaccio_drago_della_notte_polare_variante_veterana',
    'habitat_caramella_volpe_di_gelatina_variante_veterana',
    'habitat_nuvole_rocciose_rospo_della_pioggia_obliqua',
    'gatto_ciotola_variante_corazzata',
    'eiva_serracapo_mosaici_variante_fulmine',
    'habitat_nuvole_rocciose_medusa_dei_fulmini_lenti',
    'affogato_granchio_delle_cappelle_variante_ghiaccio',
    'ragno_putrido_variante_corazzata',
    'base_foresta_05',
    'base_postea_03',
    'base_postea_04',
    'costrutto_dei_tre_crani',
    'habitat_caramella_vespa_di_miele_scuro',
    'hero_path_brace',
    'affogato_faldavela_variante_ghiaccio',
    'affogato_razziatore_delle_fronde_variante_veleno',
    'affogato_sentinella_di_basalto_variante_fulmine',
    'base_affogato_03',
    'base_sotterraneo_05',
    'base_sotterraneo_07',
    'eiva_razza_cisterne_variante_roccia',
    'eiva_spugna_salmastra_variante_acqua',
    'forest_rune_golem_variante_veterana',
    'habitat_angelico_falena_del_canto_d_argento',
    'habitat_diabolico_segugio_del_patto_di_ferro',
    'habitat_foresta_elementale_antico_dei_venti_elementi',
    'habitat_foresta_elementale_ragno_della_linfa_acida_variante_errante',
    'habitat_foresta_elementale_salamandra_delle_felci_ardenti',
    'habitat_foresta_elementale_serpente_del_muschio_psichico',
    'habitat_ghiaccio_falena_della_neve_nera_variante_errante',
    'habitat_isole_granchio_delle_navi_aeree_variante_corazzata',
    'habitat_morti_segugio_del_camposanto',
    'habitat_nuvole_rocciose_masticatore_degli_archi_celesti_variante_errante',
    'habitat_nuvole_rocciose_rospo_della_pioggia_obliqua_variante_corazzata',
    'habitat_postea_mantide_a_pistoni_variante_rituale',
    'habitat_postea_ragno_saldatore',
    'habitat_postea_segugio_dei_circuiti_runici_variante_veterana',
    'habitat_sacro_giudice_dalle_sette_aureole',
    'habitat_sotterraneo_maggiore_talpa_del_diamante_nero',
    'habitat_sotterraneo_salamandra_della_ghiaia',
    'habitat_vero_inferno_sovrano_della_fiamma_originaria_variante_rituale',
    'ice_shield',
    'tappo_con_zampe',
    'terrore_sotterranei_variante_rituale',
    'uomo_maschera',
    'affogato_granchio_delle_cappelle_variante_roccia',
    'generated_normal_002_variante_errante',
    'pesce_mutato_variante_corazzata',
    'base_sotterraneo_06',
    'habitat_diabolico_segugio_del_patto_di_ferro_variante_errante',
    'habitat_ghiaccio_golem_del_ghiacciaio_cavo_variante_rituale',
    'habitat_morti_vedova_delle_ossa_cucite_variante_corazzata',
    'inspired_rospaccio_rosso_variante_corazzata',
    'lanterniere_osso_variante_errante',
    'larva_del_grimorio_variante_corazzata',
    'lightning_skull_variante_rituale',
    'lumaca_assassina_variante_errante',
    'mammut_corazzato_variante_corazzata',
    'santo_vuoto_piccolo_variante_corazzata',
  };
  static const _november16ApprovedDesktopIds = {
    'gigante_sabbia',
    'habitat_diabolico_scarabeo_dei_contratti_ardenti',
    'habitat_morti_falena_del_sudario_variante_veterana',
    'habitat_sotterraneo_regina_delle_miniere_mute_variante_rituale',
    'lumin_gommoso_variante_corazzata',
    'mostricciattolo_di_carta_variante_rituale',
    'strana_presenza',
  };
  final MonsterBookEntry monster;
  final OculumCreatureColor color;
  String get id => 'monster/${monster.id}/${color.id}';
  String get name => '${monster.nameIt} · ${color.name}';
  int get seed => oculumMonsterArtSeed(monster.id);
  Color get accent => color.color;
  Color get surface => Color.lerp(const Color(0xff0d1013), accent, .055)!;

  // Wide compositions from the 69-creature gallery. The two Serpe paintings
  // place the head on opposite sides of the first coil.
  Offset? get desktopSubjectFocus => switch (monster.id) {
    'base_nuvole_02' when color.id == 'ink_crema_terracotta' => const Offset(
      .38,
      .20,
    ),
    'base_nuvole_02' => const Offset(.11, .55),
    'base_nuvole_05' => const Offset(.55, .46),
    'cavaliere_non_ritorno' => const Offset(.30, .30),
    'deadly_sins' => const Offset(.73, .31),
    'pupazzo_artigliato' => const Offset(.47, .36),
    _ when hasCenteredPanorama => const Offset(.5, .5),
    _ => _bookPaintings[monster.id]?.focus,
  };

  /// Always compare the source, so a custom portrait or a future replacement
  /// can never inherit a crop intended for a different picture.
  static ({Alignment anchor, double zoom, int cacheSize})? tokenFraming(
    String monsterId,
    String source, {
    double devicePixelRatio = 1,
  }) {
    final art = _bookPaintings[monsterId];
    if (art == null || _bookIllustration(monsterId, 'theme') != source) {
      return null;
    }
    return (
      anchor: art.anchor,
      zoom: art.zoom,
      cacheSize: switch (monsterId) {
        'lumaca_pelosa_seta' => 256,
        'inspired_falena_sepolcro' ||
        'inspired_pipistrello_iride' when devicePixelRatio >= 2.5 => 512,
        _ => 384,
      },
    );
  }

  // These approved compositions include a full lateral subject. Contain the
  // whole painting on tall phones instead of cropping away that subject.
  bool get preserveIllustrationFraming =>
      const {
        'base_nuvole_02',
        'base_nuvole_05',
        'divoramitu',
        'divoramitu_elite',
        'distruttor_caramella',
        'goblin_king',
        'granscostumato',
        'scostubanditi',
        'scostubandito_errato',
        'scostubandito_veterano_errato',
        'soul_fighter',
        'soul_fighter_variante_elite',
        'terramound',
      }.contains(monster.id) ||
      _november18ApprovedDesktopIds.contains(monster.id) ||
      _november17ApprovedDesktopIds.contains(monster.id) ||
      _november16ApprovedDesktopIds.contains(monster.id) ||
      _november15ApprovedDesktopIds.contains(monster.id) ||
      _forestDemonErratoDesktopIds.contains(monster.id) ||
      _november9ApprovedDesktopIds.contains(monster.id) ||
      oculumNovember8VotedMonsterIds.contains(monster.id) ||
      _caproneApprovedDesktopIds.contains(monster.id) ||
      _lotTwoApprovedDesktopIds.contains(monster.id) ||
      _november7ApprovedDesktopIds.contains(monster.id) ||
      _november6SecondApprovedDesktopAssets.containsKey(monster.id) ||
      const {
        ..._november6ApprovedDesktopIds,
        ..._november5ApprovedDesktopIds,
        'cavaliere_non_ritorno',
        'deadly_sins',
        'pupazzo_artigliato',
        'pupazzo_robotico_postea',
        'thunder_bot',
        'observers_tear',
        'obser_sunshine',
        'scostubanditi_empatico',
        'granscostumato_empatico',
        'rascalume',
        'mirula',
        'rock_shield',
        'ciclo_riccio_pacifico',
        'colosso_prismarite',
        'costrutto_prismatico',
        'brumilio',
        'vendulo',
        'rock_cloud_golem',
        'ciclo_orso_aculei',
        'golem_runico',
        'goblin_kamikaze',
        'obliterated_devil',
        'zombie_acido',
        'fire_shield',
        'meccanio',
        'meccanio_ammaccato',
        'meccanio_primordiale',
        'specchio_mangiavoce',
        'teschio_mostruoso',
        'torretta_oculum',
        'adoratore_bestia',
        'cavaliere_morto',
        'scheletro_bombarolo',
      }.contains(monster.id);

  // Preserve the dedicated full-bleed compositions on phones.
  bool get preserveMobileIllustrationFraming =>
      !const {
        'gigante_sabbia',
        'grofix',
        'mammuth_in_decomposizione',
        'pawn_guardiano',
        'pinepine',
      }.contains(monster.id) &&
      preserveIllustrationFraming;

  String? get relicIllustration => oculumMonsterArtworkAsset(
    _relicIllustration ?? _bookIllustration(monster.id, 'relic'),
  );

  String? get _relicIllustration => switch (monster.id) {
    'distruttor_caramella' =>
      'assets/oculum/home_art_authored/relic_distruttor_caramella_canon_20261117.webp',
    'divoramitu' =>
      'assets/oculum/home_art_authored/relic_divoramitu_canon_20261117.webp',
    'divoramitu_elite' =>
      'assets/oculum/home_art_authored/relic_divoramitu_elite_canon_20261117.webp',
    'cavaliere_non_ritorno' =>
      'assets/oculum/home_art/relic_cavaliere_non_ritorno_canon_20261101.png',
    'deadly_sins' =>
      'assets/oculum/home_art/relic_deadly_sins_canon_20261101.png',
    'pupazzo_artigliato' =>
      'assets/oculum/home_art/relic_pupazzo_artigliato_canon_20261101.png',
    'pupazzo_robotico_postea' =>
      'assets/oculum/home_art/relic_pupazzo_robotico_postea_canon_20261101.png',
    'thunder_bot' =>
      'assets/oculum/home_art/relic_thunder_bot_canon_20261101.png',
    'observers_tear' =>
      'assets/oculum/home_art/relic_observers_tear_canon_20261101.png',
    'obser_sunshine' =>
      'assets/oculum/home_art/relic_obser_sunshine_canon_20261101.png',
    'scostubanditi_empatico' =>
      'assets/oculum/home_art/relic_scostubanditi_empatico_canon_20261101.png',
    'granscostumato_empatico' =>
      'assets/oculum/home_art/relic_granscostumato_empatico_canon_20261101.png',
    'rascalume' => 'assets/oculum/home_art/relic_rascalume_canon_20261101.png',
    'mirula' => 'assets/oculum/home_art/relic_mirula_canon_20261101.png',
    'rock_shield' =>
      'assets/oculum/home_art/relic_rock_shield_canon_20261101.png',
    'ciclo_riccio_pacifico' =>
      'assets/oculum/home_art/relic_ciclo_riccio_pacifico_canon_20261101.png',
    'colosso_prismarite' =>
      'assets/oculum/home_art/relic_colosso_prismarite_canon_20261101.png',
    'costrutto_prismatico' =>
      'assets/oculum/home_art/relic_costrutto_prismatico_canon_20261101.png',
    'brumilio' => 'assets/oculum/home_art/relic_brumilio_canon_20261101.png',
    'vendulo' => 'assets/oculum/home_art/relic_vendulo_canon_20261101.png',
    'rock_cloud_golem' =>
      'assets/oculum/home_art/relic_rock_cloud_golem_canon_20261101.png',
    'ciclo_orso_aculei' =>
      'assets/oculum/home_art/relic_ciclo_orso_aculei_canon_20261101.png',
    'golem_runico' =>
      'assets/oculum/home_art/relic_golem_runico_canon_20261101.png',
    'goblin_kamikaze' =>
      'assets/oculum/home_art/relic_goblin_kamikaze_canon_20261101.png',
    'obliterated_devil' =>
      'assets/oculum/home_art/relic_obliterated_devil_canon_20261101.png',
    'zombie_acido' =>
      'assets/oculum/home_art/relic_zombie_acido_canon_20261101.png',
    'fire_shield' =>
      'assets/oculum/home_art/relic_fire_shield_canon_20261101.png',
    'meccanio' => 'assets/oculum/home_art/relic_meccanio_canon_20261101.png',
    'meccanio_ammaccato' =>
      'assets/oculum/home_art/relic_meccanio_ammaccato_canon_20261101.png',
    'meccanio_primordiale' =>
      'assets/oculum/home_art/relic_meccanio_primordiale_canon_20261101.png',
    'specchio_mangiavoce' =>
      'assets/oculum/home_art/relic_specchio_mangiavoce_canon_20261031.png',
    'teschio_mostruoso' =>
      'assets/oculum/home_art/relic_teschio_mostruoso_canon_20261031.png',
    'torretta_oculum' =>
      'assets/oculum/home_art/relic_torretta_oculum_canon_20261031.png',
    'adoratore_bestia' =>
      'assets/oculum/home_art/relic_adoratore_bestia_canon_20261031.png',
    'cavaliere_morto' =>
      'assets/oculum/home_art/relic_cavaliere_morto_canon_20261031.png',
    'scheletro_bombarolo' =>
      'assets/oculum/home_art/relic_scheletro_bombarolo_canon_20261031.png',
    'armadillo_corazzato' =>
      'assets/oculum/home_art/relic_armadillo_corazzato_v1.png',
    'custode_campana_cieca' =>
      'assets/oculum/home_art/relic_custode_campana_cieca_v1.png',
    'mammuth_in_decomposizione' =>
      'assets/oculum/home_art/relic_mammuth_decomposizione_v1.png',
    'mosca_campana' => 'assets/oculum/home_art/relic_mosca_campana_v1.png',
    'scostubandito_errato' =>
      'assets/oculum/home_art/relic_scostubandito_errato_v1.png',
    'scostubandito_veterano_errato' =>
      'assets/oculum/home_art/relic_scostubandito_veterano_errato_v1.png',
    'sharp' => 'assets/oculum/home_art/relic_sharp_v1.png',
    'topino_avventuroso' =>
      'assets/oculum/home_art/relic_topino_avventuroso_v1.png',
    'sciamano_malizioso' =>
      'assets/oculum/home_art/relic_sciamano_malizioso_v1.png',
    'mezzo_demone_massiccio' =>
      'assets/oculum/home_art/relic_mezzo_demone_massiccio_v1.png',
    'weak_horror_mastino' =>
      'assets/oculum/home_art/relic_mastino_cripta_v1.png',
    'forest_demon' => 'assets/oculum/home_art/relic_forest_demon_v1.png',
    'ciclo_forest_demon_blu' =>
      'assets/oculum/home_art/relic_forest_demon_blu_v1.png',
    'mezzo_demone_cosciente' =>
      'assets/oculum/home_art/relic_mezzo_demone_cosciente_v1.png',
    'nuvola_in_bottiglia' =>
      'assets/oculum/home_art/relic_nuvola_in_bottiglia_v1.png',
    'il_doppione' => 'assets/oculum/home_art/relic_il_doppione_v1.png',
    'aberrazione_metallica_angelica' =>
      'assets/oculum/home_art/relic_aberrazione_metallica_angelica_v1.png',
    'aberrazione_metallica_solare' =>
      'assets/oculum/home_art/relic_aberrazione_metallica_solare_v1.png',
    'funghetto_cappuccio_rosso' =>
      'assets/oculum/home_art/relic_funghetto_cappuccio_rosso_v1.png',
    'costrutto_minore' =>
      'assets/oculum/home_art/relic_costrutto_minore_v1.png',
    'shadow_devil' => 'assets/oculum/home_art/relic_shadow_devil_v1.png',
    'mostro_sabbia' => 'assets/oculum/home_art/relic_mostro_sabbia_v1.png',
    'gigante_sabbia' => 'assets/oculum/home_art/relic_gigante_sabbia_v1.png',
    'bramble' => 'assets/oculum/home_art/relic_bramble_v3.png',
    'pawn_guardiano' => 'assets/oculum/home_art/relic_pawn_v1.png',
    'ogle' => 'assets/oculum/home_art/relic_ogle_v1.png',
    'guardia_lunare' => 'assets/oculum/home_art/relic_guardia_lunare_v1.png',
    'guardia_lunare_elite' =>
      'assets/oculum/home_art/relic_guardia_lunare_elite_v1.png',
    'guardiano_lunare' =>
      'assets/oculum/home_art/relic_guardiano_lunare_v1.png',
    'guardian_devil_moon' =>
      'assets/oculum/home_art/relic_guardian_devil_moon_v1.png',
    'guardia_infernale_ik' =>
      'assets/oculum/home_art/relic_guardia_infernale_ik_v1.png',
    'guardia_infernale_ik_elite' =>
      'assets/oculum/home_art/relic_guardia_infernale_ik_elite_v1.png',
    'pinepine' => 'assets/oculum/home_art/relic_pinepine_v1.png',
    'guardia_solare' => 'assets/oculum/home_art/relic_guardia_solare_v1.png',
    'guardia_solare_elite' =>
      'assets/oculum/home_art/relic_guardia_solare_elite_v1.png',
    'guardiano_solare' =>
      'assets/oculum/home_art/relic_guardiano_solare_v2.png',
    _ => null,
  };
  static const _selectedInkAlternativeAssets = <(String, String), String>{
    (
      'velario_uncinato',
      'ink_verderame',
    ): 'assets/oculum/home_art_authored/theme_velario_uncinato_alt_verderame_ink_20261128.webp',
    (
      'occhio_quadrilama',
      'ink_verderame',
    ): 'assets/oculum/home_art_authored/theme_occhio_quadrilama_alt_verderame_ink_20261128.webp',
    (
      'occhio_quadrilama',
      'ink_perla',
    ): 'assets/oculum/home_art_authored/theme_occhio_quadrilama_alt_perla_ink_20261128.webp',
  };

  String? get illustration => oculumMonsterArtworkAsset(
    _november29MonsterArt[monster.id]?.variants[color.id]?.asset ??
        _selectedInkAlternativeAssets[(monster.id, color.id)] ??
        desktopIllustrationForId(monster.id, grade: grade),
  );

  static const _selectedInkDesktopIds = {
    'il_doppione',
    'mezzo_demone_cosciente',
    'mostro_lunare_demoniaco',
    'velario_uncinato',
    'occhio_quadrilama',
    'habitat_oblio_maschera_della_memoria_spenta',
    'lavastrello',
    'thunderbird',
    'nuvola_in_bottiglia',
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
  };

  // These entries have one wide painting each. They do not have a
  // separate portrait, painted relic or a second set of unlocks.
  static const _banditPanoramas = {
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

  bool get hasCenteredPanorama => _banditPanoramas.contains(monster.id);

  // The wolves share their summoner's composition, not its Book identity.
  // A guest can only reuse the specific sprite published by the Master.
  static String? summonIllustration({Object? kind, Object? published}) {
    final wolf = kind == 'lupo_meccanico_postea';
    if (!wolf && published == null) return null;
    final painting = desktopIllustrationForId('scostubandito_postea');
    return wolf || published == painting ? painting : null;
  }

  static String? desktopIllustrationForId(
    String monsterId, {
    int grade = 0,
  }) => switch (_november29MonsterArt[monsterId]) {
    final art? when grade >= 2 => art.gradeTwoBase ?? art.base,
    final art? => art.base,
    null =>
      oculumApprovedMonsterStoryAssets[monsterId] ??
          _legacyDesktopIllustrationForId(monsterId) ??
          _bookIllustration(monsterId, 'theme') ??
          (_banditPanoramas.contains(monsterId)
              ? 'assets/oculum/home_art_authored/theme_${monsterId}_ink_20261220.webp'
              : null),
  };

  static String? _legacyDesktopIllustrationForId(
    String monsterId,
  ) => switch (monsterId) {
    final id when _selectedInkDesktopIds.contains(id) =>
      'assets/oculum/home_art_authored/theme_${id}_ink_20261128.webp',
    'fayrek' =>
      'assets/oculum/home_art_authored/theme_fayrek_canon_20261129_a_d1ff4573.webp',
    oculumBipedMudBoarId =>
      'assets/oculum/home_art_authored/theme_ciclo_cinghiale_fango_variante_bipede_canon_20261129_a_baa6a58b.webp',
    'baby_forest_demon_variante_rituale' =>
      'assets/oculum/home_art_authored/theme_baby_forest_demon_variante_rituale_canon_20261118_ink_f.webp',
    'granscostumato_empatico' =>
      'assets/oculum/home_art_authored/theme_granscostumato_empatico_canon_20261118_v3.webp',
    final id when _november18ApprovedDesktopIds.contains(id) =>
      id == 'manichino_spada'
          ? 'assets/oculum/home_art_authored/theme_manichino_spada_canon_20261118_v2.webp'
          : 'assets/oculum/home_art_authored/theme_${id}_canon_20261118.webp',
    'corrotti_di_sabbia' || 'resilium' || 'material' =>
      'assets/oculum/home_art_authored/theme_${monsterId}_20261117_v2.webp',
    'volenterosi' =>
      'assets/oculum/home_art_authored/theme_${monsterId}_20261117.webp',
    'habitat_foresta_elementale_salamandra_delle_felci_ardenti' ||
    'habitat_isole_granchio_delle_navi_aeree_variante_corazzata' ||
    'habitat_caramella_vespa_di_miele_scuro' =>
      'assets/oculum/home_art_authored/theme_${monsterId}_canon_20261117_ink_c.webp',
    'habitat_nuvole_rocciose_riccio_delle_saette_corte_variante_corazzata' =>
      'assets/oculum/home_art_authored/theme_${monsterId}_canon_20261119_ink_e1.webp',
    'habitat_ghiaccio_drago_della_notte_polare_variante_veterana' ||
    'habitat_nuvole_rocciose_rospo_della_pioggia_obliqua' =>
      'assets/oculum/home_art_authored/theme_${monsterId}_canon_20261117_ink_e.webp',
    final id when _november17ApprovedDesktopIds.contains(id) =>
      'assets/oculum/home_art_authored/theme_${id}_canon_20261117.webp',
    'hero_path_diverso_ascia_variante_corazzata' ||
    'lumin_gommoso_variante_corazzata' =>
      'assets/oculum/home_art_authored/theme_${monsterId}_canon_20261117_ink_b.webp',
    'eiva_tassello_cupole' || 'ragno_putrido' =>
      'assets/oculum/home_art_authored/theme_${monsterId}_canon_20261117_ink_c.webp',
    'goblin_king' =>
      'assets/oculum/home_art_authored/theme_goblin_king_canon_20261114_v2.webp',
    'soul_fighter' =>
      'assets/oculum/home_art_authored/theme_soul_fighter_canon_20261114_v2.webp',
    'soul_fighter_variante_elite' ||
    'terramound' ||
    'frutibush' ||
    'oculiath' ||
    'oculiath_minore' ||
    'oculiath_maggiore' =>
      'assets/oculum/home_art_authored/theme_${monsterId}_canon_20261114.webp',
    'solgaze' || 'solgaze_variante_muschiosa' =>
      'assets/oculum/home_art_authored/theme_${monsterId}_canon_20261114.webp',
    'affogato_faldavela' ||
    'armadillo_sabbia' ||
    'balena_dai_mille_occhi' ||
    'base_ghiaccio_05' ||
    'habitat_nuvole_rocciose_cinghiale_delle_creste_volanti_variante_errante' ||
    'habitat_nuvole_rocciose_golem_delle_ghiaie_orbitanti' ||
    'idra_base' ||
    'piovra_succhiasangue' =>
      'assets/oculum/home_art_authored/theme_${monsterId}_canon_20261116_riallineamento.webp',
    'affogato_custode_della_chiusa' ||
    'affogato_palmatore_dei_nastri' ||
    'affogato_predone_delle_nasse' ||
    'affogato_sentinella_di_basalto' ||
    'affogato_tessitore_della_corrente' ||
    'affogato_vedetta_dei_canali' ||
    'affogato_vortice_delle_arcate' ||
    'base_affogato_08' ||
    'ciclo_cervo_radure_miti' ||
    'ciclo_falena_delirio' ||
    'ciclo_mantide_vampa' ||
    'ciclo_rospo_gronde_marce' ||
    'ciclo_scarabeo_sigillo_ardente' ||
    'eiva_serracapo_mosaici' ||
    'graga_rana_azzurra_variante_corazzata' ||
    'habitat_caramella_medusa_di_confettura' ||
    'habitat_foresta_elementale_lince_di_brina_verde_variante_corazzata' ||
    'pesce_mutato' ||
    'piranha_mortale' ||
    'sempre_verde' =>
      'assets/oculum/home_art_authored/theme_${monsterId}_canon_20261116.webp',
    final id when _november16ApprovedDesktopIds.contains(id) =>
      'assets/oculum/home_art_authored/theme_${id}_canon_20261116.webp',
    final id when _november15ApprovedDesktopIds.contains(id) =>
      'assets/oculum/home_art_authored/theme_${id}_canon_20261115.webp',
    final id when _forestDemonErratoDesktopIds.contains(id) =>
      'assets/oculum/home_art_authored/theme_${id}_20261115.webp',
    'hero_path_rosso' || 'hero_path_rosso_variante_veterana' =>
      'assets/oculum/home_art/theme_${monsterId}_canon_20261108_votes6_red_eyes.png',
    final id when _november9ApprovedDesktopIds.contains(id) =>
      'assets/oculum/home_art/theme_${id}_canon_20261109_votes7.png',
    final id when oculumNovember8VotedMonsterIds.contains(id) =>
      'assets/oculum/home_art/theme_${id}_canon_20261108_votes6.png',
    final id when _caproneApprovedDesktopIds.contains(id) =>
      'assets/oculum/home_art/theme_${id}_canon_20261108_votes5.png',
    final id when _lotTwoApprovedDesktopIds.contains(id) =>
      'assets/oculum/home_art/theme_${id}_canon_20261107_votes4.png',
    final id when _november7ApprovedDesktopIds.contains(id) =>
      'assets/oculum/home_art/theme_${id}_canon_20261107_votes3.png',
    final id when _november6SecondApprovedDesktopAssets.containsKey(id) =>
      _november6SecondApprovedDesktopAssets[id],
    final id when _november6ApprovedDesktopIds.contains(id) =>
      'assets/oculum/home_art/theme_${id}_canon_20261106.png',
    final id when _november5ApprovedDesktopIds.contains(id) =>
      'assets/oculum/home_art/theme_${id}_canon_20261105.png',
    'cavaliere_non_ritorno' =>
      'assets/oculum/home_art/theme_cavaliere_non_ritorno_canon_20261101.png',
    'deadly_sins' =>
      'assets/oculum/home_art/theme_deadly_sins_canon_20261101.png',
    'pupazzo_artigliato' =>
      'assets/oculum/home_art/theme_pupazzo_artigliato_canon_20261101.png',
    'pupazzo_robotico_postea' =>
      'assets/oculum/home_art/theme_pupazzo_robotico_postea_canon_20261101.png',
    'thunder_bot' =>
      'assets/oculum/home_art/theme_thunder_bot_canon_20261101.png',
    'observers_tear' =>
      'assets/oculum/home_art/theme_observers_tear_canon_20261101.png',
    'obser_sunshine' =>
      'assets/oculum/home_art/theme_obser_sunshine_canon_20261101.png',
    'scostubanditi_empatico' =>
      'assets/oculum/home_art/theme_scostubanditi_empatico_canon_20261101.png',
    'rascalume' => 'assets/oculum/home_art/theme_rascalume_canon_20261101.png',
    'mirula' => 'assets/oculum/home_art/theme_mirula_canon_20261101.png',
    'rock_shield' =>
      'assets/oculum/home_art/theme_rock_shield_canon_20261101.png',
    'ciclo_riccio_pacifico' =>
      'assets/oculum/home_art/theme_ciclo_riccio_pacifico_canon_20261101.png',
    'colosso_prismarite' =>
      'assets/oculum/home_art/theme_colosso_prismarite_canon_20261101.png',
    'costrutto_prismatico' =>
      'assets/oculum/home_art/theme_costrutto_prismatico_canon_20261101.png',
    'brumilio' => 'assets/oculum/home_art/theme_brumilio_canon_20261101.png',
    'vendulo' => 'assets/oculum/home_art/theme_vendulo_canon_20261101.png',
    'rock_cloud_golem' =>
      'assets/oculum/home_art/theme_rock_cloud_golem_canon_20261101.png',
    'ciclo_orso_aculei' =>
      'assets/oculum/home_art/theme_ciclo_orso_aculei_canon_20261101.png',
    'golem_runico' =>
      'assets/oculum/home_art/theme_golem_runico_canon_20261101.png',
    'goblin_kamikaze' =>
      'assets/oculum/home_art/theme_goblin_kamikaze_canon_20261101.png',
    'obliterated_devil' =>
      'assets/oculum/home_art/theme_obliterated_devil_canon_20261101.png',
    'zombie_acido' =>
      'assets/oculum/home_art/theme_zombie_acido_canon_20261101.png',
    'fire_shield' =>
      'assets/oculum/home_art/theme_fire_shield_canon_20261101.png',
    'meccanio' => 'assets/oculum/home_art/theme_meccanio_canon_20261101.png',
    'meccanio_ammaccato' =>
      'assets/oculum/home_art/theme_meccanio_ammaccato_canon_20261101.png',
    'meccanio_primordiale' =>
      'assets/oculum/home_art/theme_meccanio_primordiale_canon_20261101.png',
    'specchio_mangiavoce' =>
      'assets/oculum/home_art/theme_specchio_mangiavoce_canon_20261031.png',
    'teschio_mostruoso' =>
      'assets/oculum/home_art/theme_teschio_mostruoso_canon_20261031.png',
    'torretta_oculum' =>
      'assets/oculum/home_art/theme_torretta_oculum_canon_20261031.png',
    'adoratore_bestia' =>
      'assets/oculum/home_art/theme_adoratore_bestia_canon_20261031.png',
    'cavaliere_morto' =>
      'assets/oculum/home_art/theme_cavaliere_morto_canon_20261031.png',
    'scheletro_bombarolo' =>
      'assets/oculum/home_art/theme_scheletro_bombarolo_canon_20261031.png',
    'famelico_oblio' =>
      'assets/oculum/home_art/theme_famelico_oblio_canon_20261031.png',
    'saltalungo_maculato' =>
      'assets/oculum/home_art/theme_saltalungo_maculato_canon_20261031.png',
    'cloud_beast' =>
      'assets/oculum/home_art/theme_cloud_beast_canon_20261031.png',
    'armadillo_cristallo' =>
      'assets/oculum/home_art/theme_armadillo_cristallo_canon_20261031.png',
    'feralis' => 'assets/oculum/home_art/theme_feralis_canon_20261031.png',
    'laer' => 'assets/oculum/home_art/theme_laer_canon_20261031.png',
    'mostro_solare' =>
      'assets/oculum/home_art/theme_mostro_solare_canon_20261031.png',
    'air_navigator' =>
      'assets/oculum/home_art/theme_air_navigator_canon_20261031.png',
    'ogor' => 'assets/oculum/home_art/theme_ogor_canon_20261031.png',
    'sciamano_malizioso_minore' =>
      'assets/oculum/home_art/theme_sciamano_malizioso_minore_canon_20261031.png',
    'teirak' => 'assets/oculum/home_art/theme_teirak_canon_20261031.png',
    'teschio_monaco' =>
      'assets/oculum/home_art/theme_teschio_monaco_canon_20261031.png',
    'teschio_quattro_lame' =>
      'assets/oculum/home_art/theme_teschio_quattro_lame_canon_20261031.png',
    'lupo_infernale_del_ghiaccio' =>
      'assets/oculum/home_art/theme_lupo_infernale_del_ghiaccio_canon_20261031.png',
    'manichino_spada' =>
      'assets/oculum/home_art/theme_manichino_spada_canon_20261031.png',
    'manichino_baghest' =>
      'assets/oculum/home_art/theme_manichino_baghest_canon_20261031.png',
    'sciamano_malizioso' =>
      'assets/oculum/home_art/theme_sciamano_malizioso_v1.png',
    'mammuth_in_decomposizione' =>
      'assets/oculum/home_art/theme_mammuth_decomposizione_v1.png',
    'armadillo_corazzato' =>
      'assets/oculum/home_art/theme_armadillo_corazzato_v1.png',
    'weak_horror_mastino' =>
      'assets/oculum/home_art/theme_mastino_cripta_v1.png',
    'ciclo_forest_demon_blu' =>
      'assets/oculum/home_art/theme_forest_demon_blu_v1.png',
    'mezzo_demone_massiccio' =>
      'assets/oculum/home_art/theme_mezzo_demone_massiccio_v1.png',
    'mezzo_demone_cosciente' =>
      'assets/oculum/home_art/theme_mezzo_demone_cosciente_v1.png',
    'nuvola_in_bottiglia' =>
      'assets/oculum/home_art/theme_nuvola_in_bottiglia_v1.png',
    'il_doppione' => 'assets/oculum/home_art/theme_il_doppione_v1.png',
    'aberrazione_metallica_angelica' =>
      'assets/oculum/home_art/theme_aberrazione_metallica_angelica_v1.png',
    'aberrazione_metallica_solare' =>
      'assets/oculum/home_art/theme_aberrazione_metallica_solare_v1.png',
    'funghetto_cappuccio_rosso' =>
      'assets/oculum/home_art/theme_funghetto_cappuccio_rosso_v1.png',
    'costrutto_minore' =>
      'assets/oculum/home_art/theme_costrutto_minore_v1.png',
    'shadow_devil' => 'assets/oculum/home_art/theme_shadow_devil_v1.png',
    'mostro_sabbia' => 'assets/oculum/home_art/theme_mostro_sabbia_v1.png',
    'sharp' => 'assets/oculum/home_art/theme_sharp_v1.png',
    'topino_avventuroso' =>
      'assets/oculum/home_art/theme_topino_avventuroso_v1.png',
    'mosca_campana' => 'assets/oculum/home_art/theme_mosca_campana_v1.png',
    'pawn_guardiano' => 'assets/oculum/home_art/theme_pawn_v1.png',
    'ogle' => 'assets/oculum/home_art/theme_ogle_v1.png',
    'guardia_lunare' => 'assets/oculum/home_art/theme_guardia_lunare_v1.png',
    'guardia_lunare_elite' =>
      'assets/oculum/home_art/theme_guardia_lunare_elite_v1.png',
    'guardiano_lunare' =>
      'assets/oculum/home_art/theme_guardiano_lunare_v1.png',
    'guardian_devil_moon' =>
      'assets/oculum/home_art/theme_guardian_devil_moon_v1.png',
    'guardia_infernale_ik' =>
      'assets/oculum/home_art/theme_guardia_infernale_ik_v1.png',
    'guardia_infernale_ik_elite' =>
      'assets/oculum/home_art/theme_guardia_infernale_ik_elite_v1.png',
    'pinepine' => 'assets/oculum/home_art/theme_pinepine_v2.png',
    'mostro_lunare' => 'assets/oculum/home_art/creature_mostro_lunare_v1.png',
    'mostro_lunare_demoniaco' =>
      'assets/oculum/home_art/creature_mostro_lunare_demoniaco_v1.png',
    'scostubandito_errato' =>
      'assets/oculum/home_art_authored/theme_scostubandito_errato_canon_20261118_ink_i1.webp',
    'scostubandito_veterano_errato' =>
      'assets/oculum/home_art_authored/theme_scostubandito_veterano_errato_canon_20261118_ink_i1.webp',
    'fuocherelli' =>
      'assets/oculum/theme_stories/webp/creature_fuocherelli.webp',
    'feralis_ancestrale' =>
      'assets/oculum/theme_stories/webp/creature_feralis.webp',
    'granscostumato' =>
      'assets/oculum/home_art_authored/theme_granscostumato_canon_20261118_v3.webp',
    'lavastrello' =>
      'assets/oculum/theme_stories/webp/creature_lavastrello.webp',
    'thunderbird' =>
      'assets/oculum/theme_stories/webp/creature_thunderbird.webp',
    'scostubanditi' =>
      'assets/oculum/home_art_authored/theme_scostubanditi_canon_20261118_ink_b1.webp',
    'bramble' => 'assets/oculum/home_art/theme_bramble_v3.png',
    'uomo_maschera_solare' => 'assets/oculum/home_art/creature_solare_v2.png',
    'uomo_maschera_angelica' => 'assets/oculum/home_art/creature_angelico.png',
    'uomo_maschera_viola' => 'assets/oculum/home_art/creature_viola.png',
    'nuvi' => 'assets/oculum/home_art/creature_nuvi.png',
    _ => null,
  };
  String? get illustrationMobile => oculumMonsterArtworkAsset(
    _illustrationMobile ?? _bookIllustration(monster.id, 'mobile'),
  );

  /// New paired paintings have different compositions, so the wide image
  /// needs a focal point while the portrait is already centered for a phone.
  bool get hasPairedScene =>
      _bookPaintings.containsKey(monster.id) &&
      illustration == _bookIllustration(monster.id, 'theme');

  String? get _illustrationMobile => switch (monster.id) {
    'distruttor_caramella' =>
      'assets/oculum/home_art_authored/mobile_distruttor_caramella_canon_20261117.webp',
    'divoramitu' =>
      'assets/oculum/home_art_authored/mobile_divoramitu_canon_20261117.webp',
    'divoramitu_elite' =>
      'assets/oculum/home_art_authored/mobile_divoramitu_elite_canon_20261117.webp',
    'cavaliere_non_ritorno' =>
      'assets/oculum/home_art/theme_cavaliere_non_ritorno_mobile_canon_20261101.png',
    'deadly_sins' =>
      'assets/oculum/home_art/theme_deadly_sins_mobile_canon_20261101.png',
    'pupazzo_artigliato' =>
      'assets/oculum/home_art/theme_pupazzo_artigliato_mobile_canon_20261101.png',
    'pupazzo_robotico_postea' =>
      'assets/oculum/home_art/theme_pupazzo_robotico_postea_mobile_canon_20261101.png',
    'thunder_bot' =>
      'assets/oculum/home_art/theme_thunder_bot_mobile_canon_20261101.png',
    'observers_tear' =>
      'assets/oculum/home_art/theme_observers_tear_mobile_canon_20261101.png',
    'obser_sunshine' =>
      'assets/oculum/home_art/theme_obser_sunshine_mobile_canon_20261101.png',
    'scostubanditi_empatico' =>
      'assets/oculum/home_art/theme_scostubanditi_empatico_mobile_canon_20261101.png',
    'granscostumato_empatico' =>
      'assets/oculum/home_art/theme_granscostumato_empatico_mobile_canon_20261101.png',
    'rascalume' =>
      'assets/oculum/home_art/theme_rascalume_mobile_canon_20261101.png',
    'mirula' => 'assets/oculum/home_art/theme_mirula_mobile_canon_20261101.png',
    'rock_shield' =>
      'assets/oculum/home_art/theme_rock_shield_mobile_canon_20261101.png',
    'ciclo_riccio_pacifico' =>
      'assets/oculum/home_art/theme_ciclo_riccio_pacifico_mobile_canon_20261101.png',
    'colosso_prismarite' =>
      'assets/oculum/home_art/theme_colosso_prismarite_mobile_canon_20261101.png',
    'costrutto_prismatico' =>
      'assets/oculum/home_art/theme_costrutto_prismatico_mobile_canon_20261101.png',
    'brumilio' =>
      'assets/oculum/home_art/theme_brumilio_mobile_canon_20261101.png',
    'vendulo' =>
      'assets/oculum/home_art/theme_vendulo_mobile_canon_20261101.png',
    'rock_cloud_golem' =>
      'assets/oculum/home_art/theme_rock_cloud_golem_mobile_canon_20261101.png',
    'ciclo_orso_aculei' =>
      'assets/oculum/home_art/theme_ciclo_orso_aculei_mobile_canon_20261101.png',
    'golem_runico' =>
      'assets/oculum/home_art/theme_golem_runico_mobile_canon_20261101.png',
    'goblin_kamikaze' =>
      'assets/oculum/home_art/theme_goblin_kamikaze_mobile_canon_20261101.png',
    'obliterated_devil' =>
      'assets/oculum/home_art/theme_obliterated_devil_mobile_canon_20261101.png',
    'zombie_acido' =>
      'assets/oculum/home_art/theme_zombie_acido_mobile_canon_20261101.png',
    'fire_shield' =>
      'assets/oculum/home_art/theme_fire_shield_mobile_canon_20261101.png',
    'meccanio' =>
      'assets/oculum/home_art/theme_meccanio_mobile_canon_20261101.png',
    'meccanio_ammaccato' =>
      'assets/oculum/home_art/theme_meccanio_ammaccato_mobile_canon_20261101.png',
    'meccanio_primordiale' =>
      'assets/oculum/home_art/theme_meccanio_primordiale_mobile_canon_20261101.png',
    'specchio_mangiavoce' =>
      'assets/oculum/home_art/theme_specchio_mangiavoce_mobile_canon_20261031.png',
    'teschio_mostruoso' =>
      'assets/oculum/home_art/theme_teschio_mostruoso_mobile_canon_20261031.png',
    'torretta_oculum' =>
      'assets/oculum/home_art/theme_torretta_oculum_mobile_canon_20261031.png',
    'adoratore_bestia' =>
      'assets/oculum/home_art/theme_adoratore_bestia_mobile_canon_20261031.png',
    'cavaliere_morto' =>
      'assets/oculum/home_art/theme_cavaliere_morto_mobile_canon_20261031.png',
    'scheletro_bombarolo' =>
      'assets/oculum/home_art/theme_scheletro_bombarolo_mobile_canon_20261031.png',
    'armadillo_corazzato' =>
      'assets/oculum/home_art/theme_armadillo_corazzato_mobile_v1.png',
    'custode_campana_cieca' =>
      'assets/oculum/home_art/theme_custode_campana_cieca_mobile_v1.png',
    'mammuth_in_decomposizione' =>
      'assets/oculum/home_art/theme_mammuth_decomposizione_mobile_v1.png',
    'mosca_campana' =>
      'assets/oculum/home_art/theme_mosca_campana_mobile_v1.png',
    'scostubandito_errato' =>
      'assets/oculum/home_art/theme_scostubandito_errato_mobile_v1.png',
    'scostubandito_veterano_errato' =>
      'assets/oculum/home_art/theme_scostubandito_veterano_errato_mobile_v1.png',
    'sharp' => 'assets/oculum/home_art/theme_sharp_mobile_v1.png',
    'topino_avventuroso' =>
      'assets/oculum/home_art/theme_topino_avventuroso_mobile_v1.png',
    'sciamano_malizioso' =>
      'assets/oculum/home_art/theme_sciamano_malizioso_mobile_v1.png',
    'mezzo_demone_massiccio' =>
      'assets/oculum/home_art/theme_mezzo_demone_massiccio_mobile_v1.png',
    'weak_horror_mastino' =>
      'assets/oculum/home_art/theme_mastino_cripta_mobile_v1.png',
    'mezzo_demone_cosciente' =>
      'assets/oculum/home_art/theme_mezzo_demone_cosciente_mobile_v1.png',
    'nuvola_in_bottiglia' =>
      'assets/oculum/home_art/theme_nuvola_in_bottiglia_mobile_v1.png',
    'il_doppione' => 'assets/oculum/home_art/theme_il_doppione_mobile_v1.png',
    'aberrazione_metallica_angelica' =>
      'assets/oculum/home_art/theme_aberrazione_metallica_angelica_mobile_v1.png',
    'aberrazione_metallica_solare' =>
      'assets/oculum/home_art/theme_aberrazione_metallica_solare_mobile_v1.png',
    'funghetto_cappuccio_rosso' =>
      'assets/oculum/home_art/theme_funghetto_cappuccio_rosso_mobile_v1.png',
    'costrutto_minore' =>
      'assets/oculum/home_art/theme_costrutto_minore_mobile_v1.png',
    'shadow_devil' => 'assets/oculum/home_art/theme_shadow_devil_mobile_v1.png',
    'mostro_sabbia' =>
      'assets/oculum/home_art/theme_mostro_sabbia_mobile_v1.png',
    'gigante_sabbia' =>
      'assets/oculum/home_art/theme_gigante_sabbia_mobile_v1.png',
    'bramble' => 'assets/oculum/home_art/theme_bramble_mobile_v3.png',
    'pawn_guardiano' => 'assets/oculum/home_art/theme_pawn_mobile_v1.png',
    'ogle' => 'assets/oculum/home_art/theme_ogle_mobile_v1.png',
    'guardia_lunare' =>
      'assets/oculum/home_art/theme_guardia_lunare_mobile_v1.png',
    'guardia_lunare_elite' =>
      'assets/oculum/home_art/theme_guardia_lunare_elite_mobile_v1.png',
    'guardiano_lunare' =>
      'assets/oculum/home_art/theme_guardiano_lunare_mobile_v1.png',
    'guardian_devil_moon' =>
      'assets/oculum/home_art/theme_guardian_devil_moon_mobile_v1.png',
    'guardia_infernale_ik' =>
      'assets/oculum/home_art/theme_guardia_infernale_ik_mobile_v1.png',
    'guardia_infernale_ik_elite' =>
      'assets/oculum/home_art/theme_guardia_infernale_ik_elite_mobile_v1.png',
    'pinepine' => 'assets/oculum/home_art/theme_pinepine_mobile_v1.png',
    'grofix' => 'assets/oculum/home_art/theme_grofix_mobile_v1.png',
    'guardiano_solare' =>
      'assets/oculum/home_art/theme_guardiano_solare_mobile_v2.png',
    _ => null,
  };
  String get shape {
    if (const {
      'aberrazione_metallica_angelica',
      'aberrazione_metallica_solare',
    }.contains(monster.id)) {
      return 'plate';
    }
    if (monster.id == 'nuvola_in_bottiglia') return 'drop';
    if (monster.id == 'pinepine') return 'root';
    if (monster.id == 'guardiano_solare') return 'plate';
    final text = '${monster.id} ${monster.nameIt} ${monster.formTags.join(' ')}'
        .toLowerCase();
    if (text.contains('maschera') || monster.id == 'ombra_ignota') {
      return 'mask';
    }
    if (RegExp('observer|obser|denero').hasMatch(text)) return 'tear';
    if (RegExp('meccan|robot|bot|runic').hasMatch(text)) return 'core';
    if (RegExp(
      'farfall|falena|nuvi|brumilio|uccell|mosca|navigatore|ala|thunderbird',
    ).hasMatch(text)) {
      return 'wing';
    }
    if (RegExp('teschio|scheletr|morti|ossa').hasMatch(text)) return 'skull';
    if (RegExp('pupazzo|artiglio|mantide|ragno').hasMatch(text)) return 'claw';
    if (RegExp('golem|scudo|tartarug|roc|guravo|corazz').hasMatch(text)) {
      return 'plate';
    }
    if (RegExp(
      'coniglio|lepre|top|ogle|rascalume|scostubandit',
    ).hasMatch(text)) {
      return 'ears';
    }
    if (RegExp('albero|radic|legno|fung|vendulo|bramble').hasMatch(text)) {
      return 'root';
    }
    if (RegExp('medusa|slime|acqua|pesce|mirula').hasMatch(text)) return 'drop';
    return 'fang';
  }

  String get motif => switch (monster.id) {
    'fire_shield' => 'Testa del bastione · corna e placche vulcaniche',
    'meccanio' => 'Compagno su ruota · carbone e rame',
    'meccanio_ammaccato' => 'Latta rientrata · lente incrinata e scintille',
    'meccanio_primordiale' => 'Nodulo antico · pietra e rune del Fulmine',
    'mezzo_demone_cosciente' =>
      'Fauci del risveglio · corna a lama e pelle oliva',
    'nuvola_in_bottiglia' =>
      'Ampolla dei temporali · vetro e ricevitori color rame',
    'il_doppione' => 'Corona dell’illusione · lembi e copie',
    'aberrazione_metallica_angelica' =>
      'Mantello angelico · metallo bianco e oro',
    'aberrazione_metallica_solare' => 'Lamelle del mantello solare · oro',
    'funghetto_cappuccio_rosso' =>
      'Cappello rosso del sottobosco · muschio e foglie',
    'costrutto_minore' => 'Scudo del piccolo costrutto · bronzo consumato',
    'shadow_devil' => 'Resti dello Shadow Hell · corna e filamenti d’ombra',
    'mostro_sabbia' => 'Coda delle dune · strati di sabbia e artigli',
    'gigante_sabbia' => 'Coda del gigante · sabbia stratificata e artigli',
    'sharp' => 'Calotta dello scavatore · metallo e denti triangolari',
    'topino_avventuroso' =>
      'Ricordo del viandante · fiaccola e mantello tortora',
    'mosca_campana' => 'Rintocco del bosco · bronzo ossidato e ali sottili',
    'bramble' => 'Cuore del custode · corteccia e quattro tralci di rovi',
    'pawn_guardiano' => 'Sigillo del pedone · spada e scudo sospesi',
    'ogle' => 'Occhi del sottobosco · malva e artigli gialli',
    'guardia_lunare' =>
      'Sigillo della ronda pallida · argento annerito e pietra lunare',
    'guardia_lunare_elite' =>
      'Cimiero dei custodi antichi · argento annerito e viola lunare',
    'guardiano_lunare' =>
      'Corazza del colosso lunare · pietra integra e vene viola-blu',
    'guardian_devil_moon' =>
      'Sigillo della Devil Moon · pietra diabolica e luce infernale',
    'guardia_infernale_ik' =>
      'Emblema della ronda Ik · argento annerito e rosa infernale',
    'guardia_infernale_ik_elite' =>
      'Cimiero reale Ik · corazza e scudo della guardia Elité',
    _ => _bookPaintings[monster.id]?.motif ?? _fallbackMotif,
  };
  String get _fallbackMotif => monster.id == 'pinepine'
      ? 'Squame della pigna curiosa · aghi e seme del bosco'
      : monster.id == 'guardiano_solare'
      ? 'Elmo del colosso · arco e due frecce d’oro'
      : switch (shape) {
          'mask' =>
            monster.id == 'ombra_ignota'
                ? 'Spirale d’ossidiana · un solo occhio viola'
                : 'Maschera incisa · ${color.name.toLowerCase()}',
          'tear' => 'Lacrima d’Obser · fenditure e iride',
          'core' => 'Nucleo runico · ottone e giunti bruniti',
          'wing' => 'Piume e nervature · argento consumato',
          'skull' => 'Osso inciso · filo funerario',
          'claw' => 'Artigli ricurvi · cuciture e legature',
          'plate' => 'Scaglie sovrapposte · pietra levigata',
          'ears' => 'Orecchie sottili · talismano intagliato',
          'root' => 'Radici intrecciate · nodi di corteccia',
          'drop' => 'Goccia sospesa · vetro e filamenti',
          _ => 'Zanne legate · incisioni della creatura',
        };
}

OculumMonsterTheme? oculumMonsterThemeById(String key, {int grade = 0}) {
  // Ordinary theme IDs are common on every background rebuild.
  if (!key.startsWith('monster/')) return null;
  final parts = key.split('/');
  if (parts.length != 3 || parts.first != 'monster') return null;
  final monster = monsterBookEntryById(parts[1]);
  if (monster == null) return null;
  final colors = oculumMonsterColors(monster);
  final color = colors.where((c) => c.id == parts[2]).firstOrNull;
  return color == null
      ? null
      : OculumMonsterTheme(monster, color, grade: grade);
}

/// Artwork and access are separate. Owning a creature never unlocks its theme
/// for all player sheets; the party must still discover or buy its exact page.
final oculumMonsterThemeUnlocks = ValueNotifier<Set<String>>({});
final oculumSheetMonsterThemes = ValueNotifier<Map<String, String>>({});

class OculumMonsterRelic extends StatelessWidget {
  const OculumMonsterRelic({super.key, required this.theme});
  final OculumMonsterTheme theme;

  Widget _artwork(BuildContext context, BoxConstraints constraints) {
    final size = constraints.biggest;
    // A fixed 19.2 inset consumes the whole dense banner. Keep compact icons
    // full-size and ease back to the original margin at 160 logical pixels.
    final inset = ((size.shortestSide - 64) * .2).clamp(0.0, 19.2).toDouble();
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    // Share a few decodes across banners and pickers. Keep full-size art intact.
    final cacheWidth = size.longestSide > 164
        ? null
        : switch ((size.width - 2 * inset) * dpr) {
            <= 96 => 96,
            <= 192 => 192,
            <= 384 => 384,
            _ => 512,
          };
    return Padding(
      padding: EdgeInsets.all(inset),
      child: Image.asset(
        theme.relicIllustration!,
        fit: BoxFit.contain,
        cacheWidth: cacheWidth,
        errorBuilder: (_, _, _) =>
            CustomPaint(painter: OculumMonsterRelicPainter(theme)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox(
          width: 240,
          height: 280,
          child: theme.relicIllustration == null
              ? CustomPaint(painter: OculumMonsterRelicPainter(theme))
              : LayoutBuilder(builder: _artwork),
        ),
      ),
    ),
  );
}

/// Small authored silhouettes, engraved rather than glowing. All geometry is
/// vector-native, so the same relic stays crisp on a phone and a large display.
class OculumMonsterRelicPainter extends CustomPainter {
  OculumMonsterRelicPainter(this.theme);
  final OculumMonsterTheme theme;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final scale = math.min(size.width / 200, size.height / 240);
    canvas.translate(
      (size.width - 200 * scale) / 2,
      (size.height - 240 * scale) / 2,
    );
    canvas.scale(scale);
    final accent = theme.accent;
    final edge = Paint()
      ..color = Color.lerp(accent, const Color(0xffe1d6bc), .25)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    final cut = Paint()
      ..color = const Color(0xff080a0e)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round;
    final etch = Paint()
      ..color = accent.withValues(alpha: .45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7;
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(accent, const Color(0xff28282e), .52)!,
          const Color(0xff14151b),
          Color.lerp(accent, const Color(0xff111318), .75)!,
        ],
      ).createShader(const Rect.fromLTWH(20, 20, 160, 190));
    final inset = 18 + theme.seed % 9;
    // A broken suspension frame, with asymmetrical ties rather than a halo.
    final suspension = Path()
      ..moveTo(100, 7)
      ..lineTo(93, 18)
      ..lineTo(100, 26)
      ..lineTo(107, 18)
      ..close();
    canvas.drawPath(suspension, etch);
    for (final side in [-1.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(100 + side * 8, 22)
          ..cubicTo(
            100 + side * 77,
            35,
            100 + side * 91,
            154,
            100 + side * 58,
            196,
          ),
        etch,
      );
      for (var i = 0; i < 4; i++) {
        final y = 71.0 + i * 29 + theme.seed % 5;
        canvas.drawLine(
          Offset(100 + side * (78 - i * 2), y),
          Offset(100 + side * (83 - i * 2), y + 3),
          edge,
        );
      }
    }
    void plate(Path p) {
      canvas.drawPath(p, fill);
      canvas.drawPath(p, edge);
    }

    void eye(double x, double y, {double width = 19, bool purple = false}) {
      final p = Path()
        ..moveTo(x - width, y)
        ..quadraticBezierTo(x, y - 12, x + width, y)
        ..quadraticBezierTo(x, y + 10, x - width, y)
        ..close();
      canvas.drawPath(p, Paint()..color = const Color(0xff05060a));
      canvas.drawPath(p, etch);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: width * .63, height: 17),
        Paint()..color = purple ? const Color(0xffaa79da) : accent,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: 3, height: 13),
        Paint()..color = const Color(0xff11101b),
      );
      canvas.drawCircle(
        Offset(x - 2, y - 4),
        1.7,
        Paint()..color = const Color(0xffddd1ee),
      );
    }

    switch (theme.shape) {
      case 'mask':
        plate(
          Path()
            ..moveTo(100, 34)
            ..cubicTo(29, 32, 35, 121, 56, 161)
            ..quadraticBezierTo(100, 216, 144, 161)
            ..cubicTo(165, 121, 171, 32, 100, 34)
            ..close(),
        );
        if (theme.monster.id == 'ombra_ignota') {
          final p = Path();
          for (var i = 0; i < 250; i++) {
            final t = i / 249 * math.pi * 6.1;
            final r = 3 + t * 3.5;
            final point = Offset(
              78 + math.cos(t) * r * .94,
              108 + math.sin(t) * r * 1.15,
            );
            if (i == 0) {
              p.moveTo(point.dx, point.dy);
            } else {
              p.lineTo(point.dx, point.dy);
            }
          }
          canvas.save();
          canvas.clipPath(
            Path()..addOval(const Rect.fromLTWH(44, 37, 113, 158)),
          );
          canvas.drawPath(p, cut);
          canvas.drawPath(p.shift(const Offset(.8, 1)), etch);
          canvas.restore();
          eye(78, 108, width: 20, purple: true);
        } else {
          if (theme.monster.id.contains('solare') ||
              theme.monster.id.contains('angelica')) {
            eye(78, 108, width: 20);
          } else {
            eye(76, 108, width: 15);
            eye(124, 108, width: 15);
          }
          canvas.drawPath(
            Path()
              ..moveTo(100, 110)
              ..lineTo(95, 139)
              ..lineTo(104, 141),
            etch,
          );
          canvas.drawPath(
            Path()
              ..moveTo(80, 159)
              ..quadraticBezierTo(100, 166, 120, 159),
            cut,
          );
          if (theme.monster.id.contains('solare') ||
              theme.monster.id.contains('angelica')) {
            canvas.drawCircle(const Offset(100, 66), 10, edge);
            for (var i = 0; i < 12; i++) {
              final a = i * math.pi / 6;
              canvas.drawLine(
                Offset(100 + math.cos(a) * 14, 66 + math.sin(a) * 14),
                Offset(100 + math.cos(a) * 20, 66 + math.sin(a) * 20),
                etch,
              );
            }
          } else {
            canvas.drawPath(
              Path()
                ..moveTo(77, 65)
                ..lineTo(100, 80)
                ..lineTo(123, 65)
                ..moveTo(88, 66)
                ..lineTo(100, 54)
                ..lineTo(112, 66),
              etch,
            );
          }
        }
      case 'tear':
        plate(
          Path()
            ..moveTo(100, 31)
            ..cubicTo(82, 60, 38, 110, 45, 153)
            ..cubicTo(54, 218, 146, 218, 155, 153)
            ..cubicTo(162, 110, 118, 60, 100, 31)
            ..close(),
        );
        eye(
          100,
          134,
          width: 42,
          purple: !theme.monster.id.contains('sunshine'),
        );
        for (var i = 0; i < 7; i++) {
          final a = i * math.pi * 2 / 7;
          canvas.drawPath(
            Path()
              ..moveTo(100 + math.cos(a) * 50, 137 + math.sin(a) * 57)
              ..lineTo(
                100 + math.cos(a + .08) * 65,
                137 + math.sin(a + .08) * 69,
              )
              ..lineTo(100 + math.cos(a) * 73, 137 + math.sin(a) * 78),
            etch,
          );
        }
      case 'wing':
        for (final s in [-1.0, 1.0]) {
          canvas.save();
          canvas.translate(100, 118);
          canvas.scale(s, 1);
          plate(
            Path()
              ..moveTo(0, 26)
              ..cubicTo(16, -33, 48, -64, 79, -73)
              ..quadraticBezierTo(82, -23, 38, 31)
              ..lineTo(10, 50)
              ..close(),
          );
          for (var i = 0; i < 7; i++) {
            canvas.drawPath(
              Path()
                ..moveTo(7, 28)
                ..quadraticBezierTo(
                  30 + i * 4,
                  -i * 5,
                  75 - i * 7,
                  -64 + i * 13,
                ),
              etch,
            );
          }
          canvas.restore();
        }
        canvas.drawLine(const Offset(100, 67), const Offset(100, 183), edge);
      case 'core':
        plate(
          Path()
            ..moveTo(63, 59)
            ..lineTo(137, 59)
            ..lineTo(165, 92)
            ..lineTo(165, 153)
            ..lineTo(133, 184)
            ..lineTo(67, 184)
            ..lineTo(35, 153)
            ..lineTo(35, 92)
            ..close(),
        );
        canvas.drawCircle(const Offset(100, 122), 37, cut);
        canvas.drawCircle(const Offset(100, 122), 30, edge);
        eye(100, 122, width: 24);
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          canvas.drawCircle(
            Offset(100 + math.cos(a) * 53, 122 + math.sin(a) * 53),
            2.3,
            etch,
          );
        }
        canvas.drawPath(
          Path()
            ..moveTo(62, 84)
            ..lineTo(70, 94)
            ..lineTo(59, 104)
            ..moveTo(138, 160)
            ..lineTo(130, 150)
            ..lineTo(141, 140),
          edge,
        );
      case 'skull':
        plate(
          Path()
            ..moveTo(100, 49)
            ..cubicTo(28, 47, 42, 129, 58, 142)
            ..lineTo(69, 177)
            ..lineTo(131, 177)
            ..lineTo(142, 142)
            ..cubicTo(158, 129, 172, 47, 100, 49)
            ..close(),
        );
        canvas.drawOval(
          const Rect.fromLTWH(60, 98, 29, 31),
          Paint()..color = const Color(0xff090a10),
        );
        canvas.drawOval(
          const Rect.fromLTWH(111, 98, 29, 31),
          Paint()..color = const Color(0xff090a10),
        );
        canvas.drawPath(
          Path()
            ..moveTo(100, 127)
            ..lineTo(91, 145)
            ..lineTo(109, 145)
            ..close(),
          cut,
        );
        for (var i = 0; i < 5; i++) {
          canvas.drawLine(
            Offset(77 + i * 11, 157),
            Offset(77 + i * 11, 177),
            etch,
          );
        }
      case 'ears':
        for (final s in [-1.0, 1.0]) {
          canvas.save();
          canvas.translate(100, 110);
          canvas.scale(s, 1);
          plate(
            Path()
              ..moveTo(9, 0)
              ..cubicTo(14, -51, 33, -79, 43, -81)
              ..cubicTo(57, -44, 51, -16, 29, 15)
              ..close(),
          );
          canvas.drawLine(const Offset(26, -7), const Offset(39, -62), etch);
          canvas.restore();
        }
        plate(
          Path()
            ..moveTo(55, 109)
            ..quadraticBezierTo(100, 82, 145, 109)
            ..quadraticBezierTo(162, 157, 100, 185)
            ..quadraticBezierTo(38, 157, 55, 109)
            ..close(),
        );
        eye(77, 132, width: 11);
        eye(123, 132, width: 11);
        canvas.drawPath(
          Path()
            ..moveTo(96, 155)
            ..lineTo(100, 159)
            ..lineTo(104, 155),
          etch,
        );
      case 'plate':
        for (var row = 0; row < 3; row++) {
          for (var col = 0; col < 3; col++) {
            final x = 63.0 + col * 35 + (row.isOdd ? 9 : 0),
                y = 75.0 + row * 38;
            plate(
              Path()
                ..moveTo(x - 22, y)
                ..quadraticBezierTo(x, y - 22, x + 22, y)
                ..lineTo(x + 14, y + 21)
                ..lineTo(x, y + 32)
                ..lineTo(x - 14, y + 21)
                ..close(),
            );
          }
        }
      case 'claw':
      case 'fang':
        for (var i = 0; i < 3; i++) {
          final x = 59.0 + i * 37;
          plate(
            Path()
              ..moveTo(x - 9, 69 + i * 4)
              ..cubicTo(x - 24, 121, x + 12, 154, x - 6, 181 + i * 5)
              ..cubicTo(x + 40, 151, x + 15, 103, x + 10, 65 + i * 4)
              ..close(),
          );
          canvas.drawPath(
            Path()
              ..moveTo(x - 7, 80)
              ..quadraticBezierTo(x + 3, 122, x + 1, 150),
            etch,
          );
        }
        canvas.drawPath(
          Path()
            ..moveTo(38, 80)
            ..quadraticBezierTo(103, 106, 159, 80),
          cut,
        );
        canvas.drawPath(
          Path()
            ..moveTo(38, 77)
            ..quadraticBezierTo(103, 103, 159, 77),
          edge,
        );
      case 'root':
        for (var i = 0; i < 5; i++) {
          final x = 57.0 + i * 22;
          plate(
            Path()
              ..moveTo(98, 67)
              ..cubicTo(x + 20, 91, x - 16, 155, x - 14, 187)
              ..quadraticBezierTo(x + 8, 168, x + 4, 154)
              ..cubicTo(x + 23, 133, 113, 105, 102, 67)
              ..close(),
          );
        }
        canvas.drawOval(const Rect.fromLTWH(72, 48, 56, 35), fill);
        canvas.drawOval(const Rect.fromLTWH(72, 48, 56, 35), edge);
      case 'drop':
        plate(
          Path()
            ..moveTo(100, 44)
            ..cubicTo(92, 88, 48, 105, 57, 150)
            ..cubicTo(63, 192, 137, 192, 143, 150)
            ..cubicTo(152, 105, 108, 88, 100, 44)
            ..close(),
        );
        for (var i = 0; i < 4; i++) {
          canvas.drawPath(
            Path()
              ..moveTo(73 + i * 17, 155)
              ..cubicTo(60 + i * 20, 181, 85 + i * 10, 197, 69 + i * 22, 213),
            etch,
          );
        }
        canvas.drawPath(
          Path()
            ..moveTo(83, 103)
            ..quadraticBezierTo(67, 127, 76, 143),
          edge,
        );
    }
    // The engraving pattern is unique for each exact species/variant, and is
    // stable across platforms. It never uses random values while painting.
    for (var i = 0; i < 9; i++) {
      final x = 65.0 + i * 8;
      final h = 3.0 + ((theme.seed >> (i * 2)) & 3) * 2;
      canvas.drawLine(Offset(x, 218), Offset(x, 218 + h), etch);
    }
    canvas.drawPath(
      Path()
        ..moveTo(inset.toDouble() + 24, 210)
        ..quadraticBezierTo(100, 230, 176 - inset.toDouble(), 210),
      etch,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant OculumMonsterRelicPainter oldDelegate) =>
      oldDelegate.theme.id != theme.id;
}
