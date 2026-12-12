part of 'oculum_monster_theme.dart';

typedef _ApprovedInkVariant = ({OculumCreatureColor color, String asset});
typedef _ApprovedInkArtwork = ({
  String base,
  String? gradeTwoBase,
  Map<String, _ApprovedInkVariant> variants,
});

const _november29MonsterArt = <String, _ApprovedInkArtwork>{
  'affogato_granchio_delle_cappelle': (
    base:
        'assets/oculum/home_art_authored/theme_affogato_granchio_delle_cappelle_canon_20261129_c_d7bcaf37.webp',
    gradeTwoBase: null,
    variants: {
      'ink_cupola_ametista': (
        color: OculumCreatureColor(
          'ink_cupola_ametista',
          'Cupola ametista',
          Color(0xffa990c6),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_affogato_granchio_delle_cappelle_canon_20261129_i_fd0307f6.webp',
      ),
      'ink_cupola_ambra': (
        color: OculumCreatureColor(
          'ink_cupola_ambra',
          'Cupola ambra',
          Color(0xffdba14e),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_affogato_granchio_delle_cappelle_canon_20261129_j_a3d64d82.webp',
      ),
    },
  ),
  'affogato_pesce_scalpellino': (
    base:
        'assets/oculum/home_art_authored/theme_affogato_pesce_scalpellino_canon_20261129_e_588e0f9e.webp',
    gradeTwoBase: null,
    variants: {
      'ink_avorio_fondale': (
        color: OculumCreatureColor(
          'ink_avorio_fondale',
          'Avorio del fondale',
          Color(0xffd6c1b2),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_affogato_pesce_scalpellino_canon_20261129_i_af0a45bc.webp',
      ),
      'ink_ardesia_vino': (
        color: OculumCreatureColor(
          'ink_ardesia_vino',
          'Ardesia di vino',
          Color(0xffbc89a5),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_affogato_pesce_scalpellino_canon_20261129_j_0ac68731.webp',
      ),
    },
  ),
  'affogato_rospo_riccio_ocra': (
    base:
        'assets/oculum/home_art_authored/theme_affogato_rospo_riccio_ocra_canon_20261129_f_6189ebae.webp',
    gradeTwoBase: null,
    variants: {
      'ink_porcellana_cinabro': (
        color: OculumCreatureColor(
          'ink_porcellana_cinabro',
          'Porcellana e cinabro',
          Color(0xffd6a18c),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_affogato_rospo_riccio_ocra_canon_20261129_i_fbf8103a.webp',
      ),
      'ink_indaco_rame_verde': (
        color: OculumCreatureColor(
          'ink_indaco_rame_verde',
          'Indaco e rame verde',
          Color(0xff98a3cd),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_affogato_rospo_riccio_ocra_canon_20261129_j_b695aab4.webp',
      ),
    },
  ),
  'base_nuvole_02': (
    base:
        'assets/oculum/home_art_authored/theme_base_nuvole_02_canon_20261212_a_89c491dd.webp',
    gradeTwoBase: null,
    variants: {
      'ink_crema_terracotta': (
        color: OculumCreatureColor(
          'ink_crema_terracotta',
          'Crema e terracotta',
          Color(0xffbf8766),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_base_nuvole_02_canon_20261212_j_97f74bd6.webp',
      ),
    },
  ),
  'base_nuvole_05': (
    base:
        'assets/oculum/home_art_authored/theme_base_nuvole_05_canon_20261212_g_416d91c7.webp',
    gradeTwoBase: null,
    variants: {},
  ),
  'cavaliere_non_ritorno': (
    base:
        'assets/oculum/home_art_authored/theme_cavaliere_non_ritorno_canon_20261212_d_70239712.webp',
    gradeTwoBase: null,
    variants: {},
  ),
  'deadly_sins': (
    base:
        'assets/oculum/home_art_authored/theme_deadly_sins_canon_20261212_g_08eb31b9.webp',
    gradeTwoBase: null,
    variants: {},
  ),
  'pupazzo_artigliato': (
    base:
        'assets/oculum/home_art_authored/theme_pupazzo_artigliato_canon_20261212_g_f3b8b116.webp',
    gradeTwoBase: null,
    variants: {},
  ),
  'eiva_bocca_tonante': (
    base:
        'assets/oculum/home_art_authored/theme_eiva_bocca_tonante_canon_20261129_f_1380531a.webp',
    gradeTwoBase: null,
    variants: {
      'ink_mandibola_granato': (
        color: OculumCreatureColor(
          'ink_mandibola_granato',
          'Mandibola granato',
          Color(0xffbe7d89),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_eiva_bocca_tonante_canon_20261129_i_50d21323.webp',
      ),
      'ink_mandibola_indaco': (
        color: OculumCreatureColor(
          'ink_mandibola_indaco',
          'Mandibola indaco',
          Color(0xff8f95d4),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_eiva_bocca_tonante_canon_20261129_j_906dba84.webp',
      ),
    },
  ),
  'eiva_chiocciola_condotte': (
    base:
        'assets/oculum/home_art_authored/theme_eiva_chiocciola_condotte_canon_20261129_a_52f79851.webp',
    gradeTwoBase: null,
    variants: {
      'ink_ardesia_verderame': (
        color: OculumCreatureColor(
          'ink_ardesia_verderame',
          'Ardesia e verderame',
          Color(0xff72ada8),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_eiva_chiocciola_condotte_canon_20261129_i_fbdd35ec.webp',
      ),
      'ink_rame_condotte': (
        color: OculumCreatureColor(
          'ink_rame_condotte',
          'Rame delle condotte',
          Color(0xffcf8d68),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_eiva_chiocciola_condotte_canon_20261129_j_e45078f3.webp',
      ),
    },
  ),
  'eiva_pteroi_delle_fronde': (
    base:
        'assets/oculum/home_art_authored/theme_eiva_pteroi_delle_fronde_canon_20261129_a_b8424fc7.webp',
    gradeTwoBase: null,
    variants: {
      'ink_rame_alghe': (
        color: OculumCreatureColor(
          'ink_rame_alghe',
          'Rame e alghe',
          Color(0xffbd956f),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_eiva_pteroi_delle_fronde_canon_20261129_i_cb9c5132.webp',
      ),
      'ink_avorio_ruggine': (
        color: OculumCreatureColor(
          'ink_avorio_ruggine',
          'Avorio e ruggine',
          Color(0xffd0ac92),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_eiva_pteroi_delle_fronde_canon_20261129_j_f6c4d83a.webp',
      ),
    },
  ),
  'eiva_razza_cisterne': (
    base:
        'assets/oculum/home_art_authored/theme_eiva_razza_cisterne_canon_20261129_b_d2b547fb.webp',
    gradeTwoBase: null,
    variants: {
      'ink_prugna_screziata': (
        color: OculumCreatureColor(
          'ink_prugna_screziata',
          'Prugna screziata',
          Color(0xffbe9ac5),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_eiva_razza_cisterne_canon_20261129_i_7aa10213.webp',
      ),
      'ink_rame_sabbia': (
        color: OculumCreatureColor(
          'ink_rame_sabbia',
          'Rame e sabbia',
          Color(0xffd6a778),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_eiva_razza_cisterne_canon_20261129_j_604d0c9d.webp',
      ),
    },
  ),
  'eiva_rondine_guglie': (
    base:
        'assets/oculum/home_art_authored/theme_eiva_rondine_guglie_canon_20261129_f_86255a0f.webp',
    gradeTwoBase: null,
    variants: {
      'ink_ocra': (
        color: OculumCreatureColor('ink_ocra', 'Ocra', Color(0xffc49151), 0),
        asset:
            'assets/oculum/home_art_authored/theme_eiva_rondine_guglie_canon_20261129_i_61e2536d.webp',
      ),
      'ink_perla_magenta': (
        color: OculumCreatureColor(
          'ink_perla_magenta',
          'Perla magenta',
          Color(0xffbf8bb4),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_eiva_rondine_guglie_canon_20261129_j_0fca3cdf.webp',
      ),
    },
  ),
  'eiva_spugna_salmastra': (
    base:
        'assets/oculum/home_art_authored/theme_eiva_spugna_salmastra_canon_20261129_a_4c61eb9a.webp',
    gradeTwoBase: null,
    variants: {
      'ink_corallo_menta': (
        color: OculumCreatureColor(
          'ink_corallo_menta',
          'Calice corallo e menta',
          Color(0xff78bcac),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_eiva_spugna_salmastra_canon_20261129_i_eb266203.webp',
      ),
      'ink_avorio_viola': (
        color: OculumCreatureColor(
          'ink_avorio_viola',
          'Conca avorio e viola',
          Color(0xffc9aed1),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_eiva_spugna_salmastra_canon_20261129_j_f2751501.webp',
      ),
    },
  ),
  'eiva_stella_fratture': (
    base:
        'assets/oculum/home_art_authored/theme_eiva_stella_fratture_canon_20261129_b_3dadf4c2.webp',
    gradeTwoBase: null,
    variants: {
      'ink_rosetta_indaco': (
        color: OculumCreatureColor(
          'ink_rosetta_indaco',
          'Rosetta indaco',
          Color(0xff8e98d2),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_eiva_stella_fratture_canon_20261129_i_334103b7.webp',
      ),
      'ink_ocra_corallina': (
        color: OculumCreatureColor(
          'ink_ocra_corallina',
          'Ocra corallina',
          Color(0xffd99c64),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_eiva_stella_fratture_canon_20261129_j_ee17296b.webp',
      ),
    },
  ),
  'golem_carne': (
    base:
        'assets/oculum/home_art_authored/theme_golem_carne_canon_20261129_g_e0a77fed.webp',
    gradeTwoBase: null,
    variants: {
      'ink_marmo': (
        color: OculumCreatureColor('ink_marmo', 'Marmo', Color(0xffccc5b3), 0),
        asset:
            'assets/oculum/home_art_authored/theme_golem_carne_canon_20261129_i1_96bec9b8.webp',
      ),
      'ink_natura': (
        color: OculumCreatureColor(
          'ink_natura',
          'Natura',
          Color(0xff738957),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_golem_carne_canon_20261129_j1_5994475a.webp',
      ),
    },
  ),
  'orea_gambio': (
    base:
        'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261202_c_render_f_a8598980.webp',
    gradeTwoBase:
        'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261129_h_12051427.webp',
    variants: {
      'ink_indaco_salvia': (
        color: OculumCreatureColor(
          'ink_indaco_salvia',
          'Indaco e salvia',
          Color(0xff849695),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261129_i_86fc6b7e.webp',
      ),
      'ink_gelso_ambra': (
        color: OculumCreatureColor(
          'ink_gelso_ambra',
          'Gelso e ambra',
          Color(0xffad7584),
          0,
        ),
        asset:
            'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261129_j_3f4deb9d.webp',
      ),
    },
  ),
};
