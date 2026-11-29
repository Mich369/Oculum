// Approved desktop choices from SCELTE-TEMI-PLAYER-20261118.json and
// the Kingi and Iride cesellata receipts of 19 November. Stable saved IDs stay unchanged.
// Explicit theme artwork and custom layers retain their existing precedence.
// Desktop remains the existing fallback where no mobile scene is approved.
const oculumApprovedThemeStoryAssets = <String, String>{
  'abyssal_tide':
      'assets/oculum/theme_stories/webp/abyssal_tide_canon_20261118_d_dc86d375.webp',
  'benedict':
      'assets/oculum/theme_stories/webp/benedict_canon_20261118_a_8007de51.webp',
  'blood_court':
      'assets/oculum/theme_stories/webp/blood_court_canon_20261118_a_e614e427.webp',
  'bolted_black_iron':
      'assets/oculum/theme_stories/webp/bolted_black_iron_canon_20261118_d_d59878f7.webp',
  'bone_saint':
      'assets/oculum/theme_stories/webp/bone_saint_canon_20261118_a_45867a79.webp',
  'cell_crimson_run':
      'assets/oculum/theme_stories/webp/cell_crimson_run_canon_20261118_f_b398b69c.webp',
  'element_pack_acido':
      'assets/oculum/theme_stories/webp/element_pack_acido_canon_20261118_b_ac4df5ae.webp',
  'element_pack_angelico':
      'assets/oculum/theme_stories/webp/element_pack_angelico_canon_20261118_d_db1a1e09.webp',
  'element_pack_esplosivo':
      'assets/oculum/theme_stories/webp/element_pack_esplosivo_canon_20261118_d_8ccf2c04.webp',
  'element_pack_oculum':
      'assets/oculum/theme_stories/webp/element_pack_oculum_canon_20261119_c_1455481c.webp',
  'element_pack_postea':
      'assets/oculum/theme_stories/webp/element_pack_postea_canon_20261118_b_2ebd66f1.webp',
  'element_pack_proiettile':
      'assets/oculum/theme_stories/webp/element_pack_proiettile_canon_20261118_a_4e398923.webp',
  'element_pack_radiazione':
      'assets/oculum/theme_stories/webp/element_pack_radiazione_canon_20261118_d_21ace57d.webp',
  'element_pack_radice':
      'assets/oculum/theme_stories/webp/element_pack_radice_canon_20261118_d_2a24b130.webp',
  'element_pack_spazio':
      'assets/oculum/theme_stories/webp/element_pack_spazio_canon_20261118_d_a7620466.webp',
  'element_pack_tempo':
      'assets/oculum/theme_stories/webp/element_pack_tempo_canon_20261118_b_62c9fe85.webp',
  'element_pack_veleno':
      'assets/oculum/theme_stories/webp/element_pack_veleno_canon_20261118_b_a5cef015.webp',
  'home_canva_spirit_duelist':
      'assets/oculum/theme_stories/webp/home_canva_spirit_duelist_canon_20261118_b_89d19026.webp',
  'home_cathedral_eye':
      'assets/oculum/theme_stories/webp/home_cathedral_eye_canon_20261118_e_41839ab5.webp',
  'hoshy_cosmic_cat':
      'assets/oculum/theme_stories/webp/hoshy_cosmic_cat_canon_20261118_d_9802ff9d.webp',
  'karma_duality':
      'assets/oculum/theme_stories/webp/karma_duality_canon_20261118_b_b7cd5b14.webp',
  'kingi_wrong_future':
      'assets/oculum/theme_stories/webp/kingi_wrong_future_canon_20261119_f_cd1a4468.webp',
  'lunar_eclipse':
      'assets/oculum/theme_stories/webp/lunar_eclipse_canon_20261118_f_89c62655.webp',
  'meadow_sprite':
      'assets/oculum/theme_stories/webp/meadow_sprite_canon_20261118_b_20ad125a.webp',
  'moon_iron':
      'assets/oculum/theme_stories/webp/moon_iron_canon_20261118_e_4ab89f48.webp',
  'obsidian_sigil':
      'assets/oculum/theme_stories/webp/obsidian_sigil_canon_20261118_e_91693ee8.webp',
  'phobia_dark':
      'assets/oculum/theme_stories/webp/phobia_dark_canon_20261118_d_9fc04a9f.webp',
  'restyle_lume':
      'assets/oculum/theme_stories/webp/restyle_lume_canon_20261118_b_5200a706.webp',
  'restyle_sogno':
      'assets/oculum/theme_stories/webp/restyle_sogno_canon_20261118_a_f2f4d724.webp',
  'solar_reliquary':
      'assets/oculum/theme_stories/webp/solar_reliquary_canon_20261118_b_81f72337.webp',
  'vervain_gothic':
      'assets/oculum/theme_stories/webp/vervain_gothic_canon_20261118_b_97839b7a.webp',
  'void_liturgy':
      'assets/oculum/theme_stories/webp/void_liturgy_canon_20261118_b_65550dd8.webp',
  'deep_forest_demon':
      'assets/oculum/theme_stories/webp/deep_forest_demon_canon_20261128_e_f34986a4.webp',
  'eclipse_bonfire':
      'assets/oculum/theme_stories/webp/eclipse_bonfire_canon_20261128_f1_306c4289.webp',
  'element_pack_cenere':
      'assets/oculum/theme_stories/webp/element_pack_cenere_canon_20261128_d_55251b19.webp',
  'element_pack_gravita':
      'assets/oculum/theme_stories/webp/element_pack_gravita_canon_20261128_f_fa209101.webp',
  'element_pack_solare':
      'assets/oculum/theme_stories/webp/element_pack_solare_canon_20261128_f_af2883a0.webp',
  'element_pack_vapium':
      'assets/oculum/theme_stories/webp/element_pack_vapium_canon_20261128_a_0fd2c9cb.webp',
  'element_pack_vero':
      'assets/oculum/theme_stories/webp/element_pack_vero_canon_20261128_d_fc2e20ff.webp',
  'ember_rite':
      'assets/oculum/theme_stories/webp/ember_rite_canon_20261128_b_8a098210.webp',
  'monster_lantern':
      'assets/oculum/theme_stories/webp/monster_lantern_canon_20261128_b1_8a6a19c4.webp',
  'restyle_sangue':
      'assets/oculum/theme_stories/webp/restyle_sangue_canon_20261128_b_f79dd1e6.webp',
  'element_pack_nonmorto':
      'assets/oculum/theme_stories/webp/element_pack_nonmorto_canon_20261128_b_ca1a367b.webp',
  'cathedral_rose':
      'assets/oculum/theme_stories/webp/cathedral_rose_canon_20261128_c_dd6d45be.webp',
  'buried_herbarium':
      'assets/oculum/theme_stories/webp/buried_herbarium_canon_20261128_c_99e23d27.webp',
  'element_pack_acqua':
      'assets/oculum/theme_stories/webp/element_pack_acqua_canon_20261128_e_254e5233.webp',
  'slime_prince':
      'assets/oculum/theme_stories/webp/slime_prince_canon_20261128_c_78673aa3.webp',
  'element_pack_perforante':
      'assets/oculum/theme_stories/webp/element_pack_perforante_canon_20261128_c_0a0a315f.webp',
  'plane_postea':
      'assets/oculum/theme_stories/webp/plane_postea_canon_20261128_c1_86264e7e.webp',
  'element_pack_benedizione':
      'assets/oculum/theme_stories/webp/element_pack_benedizione_canon_20261128_c_a9b46941.webp',
  'restyle_natura':
      'assets/oculum/theme_stories/webp/restyle_natura_canon_20261128_c1_4e4bba45.webp',
  'element_pack_vento':
      'assets/oculum/theme_stories/webp/element_pack_vento_canon_20261128_b_b7e1fd83.webp',
  'vtt_obsidian_grid':
      'assets/oculum/theme_stories/webp/vtt_obsidian_grid_canon_20261128_f_77bc6eda.webp',
  'tidal_stained_glass':
      'assets/oculum/theme_stories/webp/tidal_stained_glass_canon_20261128_c_6189d08d.webp',
  'shadow_gate_rank':
      'assets/oculum/theme_stories/webp/shadow_gate_rank_canon_20261128_b_35118eac.webp',
  'plane_sacro':
      'assets/oculum/theme_stories/webp/plane_sacro_canon_20261128_f_63b1e598.webp',
  'element_pack_fulmine':
      'assets/oculum/theme_stories/webp/element_pack_fulmine_canon_20261128_b_27f34882.webp',
  'restyle_originale':
      'assets/oculum/theme_stories/webp/restyle_originale_canon_20261128_c_58672010.webp',
  'restyle_legno':
      'assets/oculum/theme_stories/webp/restyle_legno_canon_20261128_f_de4e35fe.webp',
  'element_pack_magia':
      'assets/oculum/theme_stories/webp/element_pack_magia_canon_20261128_e_8e52093e.webp',
  'ash_oracle':
      'assets/oculum/theme_stories/webp/ash_oracle_canon_20261128_e_026cd05e.webp',
  'hidenas':
      'assets/oculum/theme_stories/webp/hidenas_canon_20261128_b_ba6f9672.webp',
  'element_pack_sacro':
      'assets/oculum/theme_stories/webp/element_pack_sacro_canon_20261128_e_c270a3d3.webp',
  'modern_school_day':
      'assets/oculum/theme_stories/webp/modern_school_day_canon_20261128_e_de621adc.webp',
  'element_pack_corrotto':
      'assets/oculum/theme_stories/webp/element_pack_corrotto_canon_20261128_f_0abdea1a.webp',
  'canva_physical':
      'assets/oculum/theme_stories/webp/canva_physical_canon_20261128_b_0eff2304.webp',
  'witch_glass':
      'assets/oculum/theme_stories/webp/witch_glass_canon_20261128_c_c006b5dc.webp',
  'element_pack_metallo':
      'assets/oculum/theme_stories/webp/element_pack_metallo_canon_20261128_e_0a025e78.webp',
  'element_pack_cura':
      'assets/oculum/theme_stories/webp/element_pack_cura_canon_20261128_c_a3f28901.webp',
  'plane_sotterraneo':
      'assets/oculum/theme_stories/webp/plane_sotterraneo_canon_20261128_f_980a106c.webp',
  'vtt_parchment_layers':
      'assets/oculum/theme_stories/webp/vtt_parchment_layers_canon_20261129_c_0ca85e46.webp',
  'restyle_spiritualita':
      'assets/oculum/theme_stories/webp/restyle_spiritualita_canon_20261129_d_22e8b879.webp',
  'darkest_stagecoach':
      'assets/oculum/theme_stories/webp/darkest_stagecoach_canon_20261129_b_6fceddea.webp',
  'canva_ice':
      'assets/oculum/theme_stories/webp/canva_ice_canon_20261129_c_ad45003c.webp',
  'plane_demoniaco':
      'assets/oculum/theme_stories/webp/plane_demoniaco_canon_20261129_e_bcc1e397.webp',
  'jrpg_legend':
      'assets/oculum/theme_stories/webp/jrpg_legend_canon_20261129_e_da7491fc.webp',
  'plane_isole':
      'assets/oculum/theme_stories/webp/plane_isole_canon_20261129_e_40f5aaa4.webp',
  'plane_affogato':
      'assets/oculum/theme_stories/webp/plane_affogato_canon_20261129_e_6f82123c.webp',
};

String? oculumApprovedThemeStoryAsset(String id) =>
    oculumApprovedThemeStoryAssets[id];

/// Independent votes for the small ornaments used in the relic picker.
const oculumApprovedThemeRelicAssets = <String, String>{
  'deep_forest_demon':
      'assets/oculum/home_art_authored/relic_deep_forest_demon_canon_20261129_c_8c921bd4.webp',
  'restyle_natura':
      'assets/oculum/home_art_authored/relic_restyle_natura_canon_20261129_e_f636f1d1.webp',
  'witch_glass':
      'assets/oculum/home_art_authored/relic_witch_glass_canon_20261129_b_56dd6377.webp',
  'vtt_obsidian_grid':
      'assets/oculum/home_art_authored/relic_vtt_obsidian_grid_canon_20261129_c_c9bf22cd.webp',
  'eclipse_bonfire':
      'assets/oculum/home_art_authored/relic_eclipse_bonfire_canon_20261129_b_ccd5fba8.webp',
  'modern_school_day':
      'assets/oculum/home_art_authored/relic_modern_school_day_canon_20261129_b_326fb2d7.webp',
  'monster_lantern':
      'assets/oculum/home_art_authored/relic_monster_lantern_canon_20261129_c_7f671494.webp',
  'restyle_sangue':
      'assets/oculum/home_art_authored/relic_restyle_sangue_canon_20261129_d_4dbb6ef6.webp',
  'ash_oracle':
      'assets/oculum/home_art_authored/relic_ash_oracle_canon_20261129_f_95e6c8d0.webp',
  'cathedral_rose':
      'assets/oculum/home_art_authored/relic_cathedral_rose_canon_20261129_c_b39a0e75.webp',
  'shadow_gate_rank':
      'assets/oculum/home_art_authored/relic_shadow_gate_rank_canon_20261129_c_ce8fdb3c.webp',
  'ember_rite':
      'assets/oculum/home_art_authored/relic_ember_rite_canon_20261129_d_7a32e35e.webp',
  'slime_prince':
      'assets/oculum/home_art_authored/relic_slime_prince_canon_20261129_c_88bbc822.webp',
  'restyle_legno':
      'assets/oculum/home_art_authored/relic_restyle_legno_canon_20261129_d_3d795154.webp',
  'element_pack_perforante':
      'assets/oculum/home_art_authored/relic_element_pack_perforante_canon_20261129_b_dfb7c21f.webp',
  'restyle_originale':
      'assets/oculum/home_art_authored/relic_restyle_originale_canon_20261129_c_24663ff4.webp',
  'element_pack_acqua':
      'assets/oculum/home_art_authored/relic_element_pack_acqua_canon_20261129_a_c2ded693.webp',
  'element_pack_sacro':
      'assets/oculum/home_art_authored/relic_element_pack_sacro_canon_20261129_b_a709a6df.webp',
  'plane_postea':
      'assets/oculum/home_art_authored/relic_plane_postea_canon_20261129_d_3b763512.webp',
  'element_pack_solare':
      'assets/oculum/home_art_authored/relic_element_pack_solare_canon_20261129_b_de162669.webp',
  'canva_physical':
      'assets/oculum/home_art_authored/relic_canva_physical_canon_20261129_d_a7556eee.webp',
  'element_pack_metallo':
      'assets/oculum/home_art_authored/relic_element_pack_metallo_canon_20261129_f_5e4ae50c.webp',
};

/// Independent votes for portrait scenes, keyed by the same saved theme ID.
const oculumApprovedThemePhoneStoryAssets = <String, String>{
  'element_pack_angelico':
      'assets/oculum/theme_stories/webp/element_pack_angelico_mobile_canon_20261124_f_b17b8d78.webp',
};

/// Only the three already selectable Home scenes included in this vote.
const oculumApprovedManualHomeStoryIds = <String>{
  'benedict',
  'home_cathedral_eye',
  'home_canva_spirit_duelist',
};

/// Independent votes for the manual Home artwork chooser.
const _oculumApprovedHomeOnlyStoryAssets = <String, String>{
  'home_anime_reliquary':
      'assets/oculum/theme_stories/webp/home_anime_reliquary_canon_20261128_c_e1393101.webp',
};

String? oculumApprovedHomeStoryAsset(String normalizedId) =>
    _oculumApprovedHomeOnlyStoryAssets[normalizedId] ??
    (oculumApprovedManualHomeStoryIds.contains(normalizedId)
        ? oculumApprovedThemeStoryAsset(normalizedId)
        : null);
