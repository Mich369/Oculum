import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/pages/oculum_dungeon/monster_book.dart';
import 'package:oculum/pages/oculum_dungeon/monster_registry.dart';
import 'package:oculum/main.dart'
    show
        oculumBlackMarketMonsterBookPageEligible,
        oculumCelestialAllegiance,
        oculumRankBlackMarketMonsterBookPages;

const retiredCycleIds = [
  'ciclo_ragno_fili_giurati',
  'ciclo_rondine_respiro_lieve',
  'ciclo_viandante_ricordi_spenti',
  'ciclo_lepre_fiato_vetro',
];

void main() {
  test(
    'custom legacy variants stay compatible without entering the manual',
    () {
      final custom = monsterBookEntryById('cuore_filo')!.copyWith(
        id: 'cuore_filo_variante_personale',
        stats: {'resilienza': 37},
      );
      configureMonsterBookEntries(customEntries: [custom]);
      expect(monsterBookEntryById(custom.id)!.stats['resilienza'], 37);
      expect(monsterBookEntries.any((e) => e.id == custom.id), isFalse);
    },
  );
  tearDown(resetMonsterBookEntries);
  test('curated generated forms stay readable only in saved campaigns', () {
    const retired = <String>{
      'errante_bocca_cucita_variante_errante',
      'generated_normal_001',
      'generated_normal_001_variante_veterana',
      'goblin_kamikaze_variante_veterana',
      'grisfi_variante_errante',
      'lumaca_pelosa_seta_variante_rituale',
      'meccanio_primordiale_variante_rituale',
      'paffer_axolotl_variante_rituale',
      'pesce_alato_cromatico_variante_errante',
      'polletto_variante_veterana',
      'ranu_variante_rituale',
    };
    final old = <MonsterBookEntry>[];
    for (final id in retired) {
      expect(oculumIsRetiredMonsterId(' $id '), isTrue);
      expect(monsterById(id), isNull, reason: id);
      final entry = oculumSavedMonsterBookEntryById(id)!;
      expect(entry.id, id);
      expect(
        oculumBlackMarketMonsterBookPageEligible(entry),
        isFalse,
        reason: id,
      );
      old.add(
        entry.copyWith(
          nameIt: 'Mio $id',
          stats: {'resilienza': 137},
          dropIds: [...entry.dropIds, 'raro_storico'],
        ),
      );
      final base = id.split('_variante_').first;
      if (!retired.contains(base)) {
        expect(monsterById(base), isNotNull, reason: base);
      }
    }
    final own = old.first.copyWith(id: 'mia_forma_dello_stesso_nome');
    configureMonsterBookEntries(customEntries: [...old, own]);
    for (final entry in old) {
      expect(monsterBookEntries.any((e) => e.id == entry.id), isFalse);
      expect(monsterById(entry.id), isNull);
      final saved = oculumSavedMonsterBookEntryById(entry.id)!;
      expect(saved.toJson(), entry.toJson());
      expect(saved.dropIds.last, 'raro_storico');
    }
    expect(monsterById(own.id)?.nameIt, own.nameIt);
    expect(
      monsterById('generated_normal_002_variante_errante')?.nameIt,
      'Orcryx',
    );
    expect(monsterById('goblin_king'), isNotNull);
  });

  test('a fast travelling companion is not described as an ambush hunter', () {
    for (final id in [
      'grisfi',
      'polletto',
      'lumaca_pelosa_seta',
      'pesce_alato_cromatico',
      'ranu',
      'paffer_axolotl',
    ]) {
      final animal = monsterById(id)!;
      expect(animal.descIt, isNot(contains('cacciatore mobile')), reason: id);
      expect(animal.descIt, isNot(contains('guardiano di linea')), reason: id);
      expect(animal.descEn, contains('Scene role:'), reason: id);
    }
    expect(
      monsterById('goblin_kamikaze')!.descIt,
      isNot(contains('alterna pressione')),
    );
  });

  test(
    'the retired smith is hidden from new encounters and resolves saves',
    () {
      const base = 'fabbro_senza_lingua';
      final saved = [
        oculumSavedMonsterBookEntryById(base)!,
        oculumSavedMonsterBookEntryById('${base}_variante_veterana')!,
      ];
      configureMonsterBookEntries(
        customEntries: [
          saved.first.copyWith(stats: {'resilienza': 41}),
        ],
      );
      for (final entry in saved) {
        expect(defaultMonsterBookEntries.any((m) => m.id == entry.id), isFalse);
        expect(monsterBookEntries.any((m) => m.id == entry.id), isFalse);
        expect(monsterById(entry.id), isNull);
        expect(oculumSavedMonsterBookEntryById(entry.id)?.id, entry.id);
      }
      expect(oculumSavedMonsterBookEntryById(base)!.stats['resilienza'], 41);
    },
  );

  test(
    'lot retirements preserve selected forms and saved encounter sources',
    () {
      const retiredIds = [
        'cavaliere_campana_ruggine',
        'cavaliere_campana_ruggine_variante_errante',
        'cervo_candela_variante_rituale',
        'ciclope_del_fato_variante_errante',
        'base_mezzano_03',
        'crosty_variante_errante',
        'habitat_isole_custode_del_faro_volante',
        'habitat_isole_custode_del_faro_volante_variante_corazzata',
        'demone_intermedio_variante_veterana',
        'demone_maggiore_variante_rituale',
        'hero_path_diverso_tank',
      ];
      const activeIds = [
        'cervo_candela',
        'ciclope_del_fato',
        'crosty',
        'demone_intermedio',
        'demone_maggiore',
        'hero_path_diverso_assalto',
      ];
      final customized = [
        for (final id in retiredIds)
          oculumSavedMonsterBookEntryById(id)!.copyWith(
            nameIt: 'Voce personale salvata',
            stats: {'level': 9, 'resilienza': 41},
            skillIds: ['saved_lot_skill'],
            imageBase64: 'c2F2ZWQtaW1hZ2U=',
            encounterRules: {'celestialIdentity': 'lunare'},
          ),
      ];
      configureMonsterBookEntries(customEntries: customized);

      for (final entry in customized) {
        final id = entry.id;
        expect(oculumIsRetiredMonsterId(' $id '), isTrue, reason: id);
        expect(defaultMonsterBookEntries.any((m) => m.id == id), isFalse);
        expect(monsterBookEntries.any((m) => m.id == id), isFalse);
        expect(monsterById(id), isNull);
        expect(oculumBlackMarketMonsterBookPageEligible(entry), isFalse);
        expect(getStatsForMonster(id), entry.stats);
        expect(oculumSavedMonsterBookEntryById(id)?.toJson(), entry.toJson());
        expect(
          oculumCelestialAllegiance({'monsterBookSourceId': id}),
          'lunare',
        );
      }
      for (final id in activeIds) {
        expect(monsterById(id), isNotNull, reason: id);
      }
      expect(
        oculumIsRetiredMonsterId(
          'cavaliere_campana_ruggine_variante_personale',
        ),
        isFalse,
      );
    },
  );

  test('retired cycle sources cannot restore active encounters', () {
    configureMonsterBookEntries(customEntries: oculumCycleMonsterEntries);
    for (final id in retiredCycleIds) {
      final source = oculumCycleMonsterEntries.singleWhere((m) => m.id == id);
      final legacy = oculumSavedMonsterBookEntryById(id)!;
      expect(legacy.stats, source.stats);
      expect(legacy.skillIds, containsAll(source.skillIds));
      for (final retiredId in [
        id,
        '${id}_variante_errante',
        '${id}_variante_corazzata',
        '${id}_variante_rituale',
        '${id}_variante_veterana',
        '${id}_variante_personale',
      ]) {
        expect(oculumIsRetiredMonsterId(' $retiredId '), isTrue);
        expect(monsterById(retiredId), isNull);
      }
      expect(oculumIsRetiredMonsterId('${id}_personale'), isFalse);
      expect(
        defaultMonsterBookEntries.any((m) => m.id.startsWith(id)),
        isFalse,
      );
      expect(monsterBookEntries.any((m) => m.id.startsWith(id)), isFalse);
    }
    expect(monsterById('ciclo_cavaliere_filo_oro'), isNotNull);
    expect(monsterById('ciclo_custode_nastri_sospesi'), isNotNull);
    expect(monsterById('ciclo_larva_nome_vuoto'), isNotNull);
    expect(monsterById('ciclo_golem_brina_profonda'), isNotNull);
  });

  test('retired cycle species keep saved custom and Eye sources', () {
    for (final id in retiredCycleIds) {
      final custom = oculumSavedMonsterBookEntryById(id)!.copyWith(
        nameIt: 'Creatura personale salvata',
        stats: {'level': 9, 'resilienza': 41},
        skillIds: ['saved_cycle_skill'],
        imageBase64: 'c2F2ZWQtaW1hZ2U=',
        encounterRules: {'celestialIdentity': 'lunare', 'savedSetting': 7},
      );
      final variant = custom.copyWith(id: '${id}_variante_personale');
      configureMonsterBookEntries(customEntries: [custom, variant]);
      for (final entry in [custom, variant]) {
        final saved = oculumSavedMonsterBookEntryById(entry.id)!;
        final restored = MonsterBookEntry.fromJson(saved.toJson());
        expect(restored.nameIt, entry.nameIt);
        expect(restored.stats, entry.stats);
        expect(restored.skillIds, entry.skillIds);
        expect(restored.imageBase64, entry.imageBase64);
        expect(restored.encounterRules, entry.encounterRules);
        expect(getStatsForMonster(entry.id), entry.stats);
        expect(
          oculumCelestialAllegiance({'monsterBookSourceId': entry.id}),
          'lunare',
        );
        expect(monsterById(entry.id), isNull);
      }
      expect(monsterBookEntries.any((m) => m.id.startsWith(id)), isFalse);
      configureMonsterBookEntries(removedIds: [id, variant.id]);
      expect(oculumSavedMonsterBookEntryById(id), isNull);
      expect(oculumSavedMonsterBookEntryById(variant.id), isNull);
      resetMonsterBookEntries();
      expect(oculumSavedMonsterBookEntryById(id), isNotNull);
      expect(monsterById(id), isNull);
    }
  });

  test('retired cycle species cannot become new Black Market pages', () {
    for (final id in retiredCycleIds) {
      final retired = oculumSavedMonsterBookEntryById(
        id,
      )!.copyWith(nameIt: 'Creatura Errante personale');
      final control = retired.copyWith(id: 'test_cycle_market_control');
      expect(oculumBlackMarketMonsterBookPageEligible(control), isTrue);
      expect(oculumBlackMarketMonsterBookPageEligible(retired), isFalse);
      expect(
        oculumRankBlackMarketMonsterBookPages(
          entries: [retired, control],
          playerLevel: 9,
          playerStats: const {
            'resilienza': 7,
            'volonta': 8,
            'materia': 10,
            'oculum': 8,
          },
        ).map((entry) => entry.id),
        [control.id],
      );
    }
  });

  test(
    'retired saved sources retain registry stats and celestial identity',
    () {
      final personal = monsterBookEntryById('errante_con_la_sedia')!.copyWith(
        stats: {'level': 9, 'resilienza': 41},
        skillIds: ['saved_chair_skill'],
        encounterRules: {'celestialIdentity': 'lunare'},
      );
      configureMonsterBookEntries(customEntries: [personal]);
      expect(monsterById(personal.id), isNull);
      expect(oculumSavedMonsterBookEntryById(personal.id)!.skillIds, [
        'saved_chair_skill',
      ]);
      expect(getStatsForMonster(personal.id), personal.stats);
      expect(
        oculumCelestialAllegiance({'monsterBookSourceId': personal.id}),
        'lunare',
      );
      expect(
        monsterBookEntries.any((entry) => entry.id == personal.id),
        isFalse,
      );
      configureMonsterBookEntries(removedIds: [personal.id]);
      expect(oculumSavedMonsterBookEntryById(personal.id), isNull);
    },
  );

  test(
    'Chair Wanderer retires without shifting other variants or losing saved kits',
    () {
      const id = 'errante_con_la_sedia';
      for (final retiredId in [id, '${id}_variante_corazzata']) {
        expect(oculumIsRetiredMonsterId(retiredId), isTrue);
        expect(
          defaultMonsterBookEntries.any((e) => e.id == retiredId),
          isFalse,
        );
        final saved = monsterBookEntryById(retiredId)!;
        final restored = MonsterBookEntry.fromJson(saved.toJson());
        expect(restored.stats, saved.stats);
        expect(restored.skillIds, saved.skillIds);
      }
      final personal = monsterBookEntryById(id)!.copyWith(
        id: '${id}_variante_personale',
        stats: {'level': 9, 'resilienza': 41},
        skillIds: ['saved_chair_skill'],
      );
      configureMonsterBookEntries(customEntries: [personal]);
      expect(monsterBookEntryById(personal.id)!.stats['resilienza'], 41);
      expect(monsterBookEntryById(personal.id)!.skillIds, [
        'saved_chair_skill',
      ]);
      expect(monsterBookEntries.any((e) => e.id.startsWith(id)), isFalse);
      expect(monsterBookEntries.any((e) => e.id == 'fire_shield'), isTrue);
      expect(
        monsterBookEntries.any(
          (e) => e.id == 'specchio_mangiavoce_variante_veterana',
        ),
        isTrue,
      );
    },
  );

  test('Umbrella Wanderer and its Veteran remain saved-only sources', () {
    for (final id in [
      'errante_con_ombrello',
      'errante_con_ombrello_variante_veterana',
    ]) {
      expect(oculumIsRetiredMonsterId(id), isTrue);
      expect(monsterById(id), isNull);
      final source = oculumSavedMonsterBookEntryById(id)!;
      final restored = MonsterBookEntry.fromJson(source.toJson());
      expect(restored.stats, source.stats);
      expect(restored.skillIds, source.skillIds);
      expect(monsterBookEntries.any((entry) => entry.id == id), isFalse);
    }
  });

  test(
    'False Obser Spider is retired while saved sheets remain resolvable',
    () {
      const id = 'ragno_obser_falsi';
      expect(oculumIsRetiredMonsterId(id), isTrue);
      expect(oculumIsRetiredMonsterId(' ${id}_variante_personale '), isTrue);
      expect(oculumIsRetiredMonsterId('${id}_personale'), isFalse);
      expect(
        defaultMonsterBookEntries.any((e) => e.id.startsWith(id)),
        isFalse,
      );
      expect(monsterBookEntries.any((e) => e.id.startsWith(id)), isFalse);

      final legacy = monsterBookEntryById(id)!;
      final restored = MonsterBookEntry.fromJson(legacy.toJson());
      expect(restored.skillIds, legacy.skillIds);
      expect(restored.stats, legacy.stats);

      final custom = legacy.copyWith(
        id: '${id}_variante_personale',
        stats: {'level': 9, 'resilienza': 41},
        skillIds: ['saved_spider_skill'],
      );
      configureMonsterBookEntries(customEntries: [custom]);
      expect(monsterBookEntryById(custom.id)!.stats['resilienza'], 41);
      expect(monsterBookEntryById(custom.id)!.skillIds, ['saved_spider_skill']);
      expect(monsterBookEntries.any((e) => e.id.startsWith(id)), isFalse);

      configureMonsterBookEntries(removedIds: [id]);
      expect(monsterBookEntryById(id), isNull);
      resetMonsterBookEntries();
      expect(monsterBookEntryById(id), isNotNull);
      expect(monsterBookEntries.any((e) => e.id.startsWith(id)), isFalse);
    },
  );

  test(
    'rejected Thread Heart and its variants leave the active manual catalogue',
    () {
      expect(
        defaultMonsterBookEntries.any((e) => oculumIsRetiredMonsterId(e.id)),
        isFalse,
      );
      expect(
        monsterBookEntries.any((e) => oculumIsRetiredMonsterId(e.id)),
        isFalse,
      );
      expect(monsterBookEntryById('specchio_mangiavoce'), isNotNull);
      // Retirement must not shift index-based variant styles of other species.
      expect(
        defaultMonsterBookEntries.any(
          (e) => e.id == 'specchio_mangiavoce_variante_veterana',
        ),
        isTrue,
      );
      expect(
        defaultMonsterBookEntries.any(
          (e) => e.id == 'scheletro_bombarolo_variante_corazzata',
        ),
        isTrue,
      );
    },
  );

  test(
    'legacy sheets still resolve the original definitions without reintroducing encounters',
    () {
      for (final id in ['cuore_filo', 'cuore_filo_variante_veterana']) {
        final legacy = monsterBookEntryById(id);
        expect(legacy, isNotNull, reason: id);
        expect(legacy!.skillIds, isNotEmpty);
        final restored = MonsterBookEntry.fromJson(legacy.toJson());
        expect(restored.id, id);
        expect(restored.stats, legacy.stats);
        expect(restored.skillIds, legacy.skillIds);
      }
      configureMonsterBookEntries();
      expect(monsterBookEntryById('cuore_filo'), isNotNull);
      expect(
        monsterBookEntries.any((e) => oculumIsRetiredMonsterId(e.id)),
        isFalse,
      );
    },
  );

  test(
    'saved custom legacy stats and abilities survive while the entry stays retired',
    () {
      final custom = monsterBookEntryById('cuore_filo')!.copyWith(
        nameIt: 'Nome personalizzato salvato',
        stats: {'level': 7, 'resilienza': 23},
        skillIds: ['custom_saved_skill'],
      );
      configureMonsterBookEntries(customEntries: [custom]);
      expect(monsterBookEntries.any((e) => e.id == custom.id), isFalse);
      expect(monsterBookEntryById(custom.id)!.stats['resilienza'], 23);
      expect(monsterBookEntryById(custom.id)!.skillIds, ['custom_saved_skill']);
      expect(custom.toJson()['nameIt'], 'Nome personalizzato salvato');
    },
  );

  test(
    'explicit removed IDs still prevent legacy lookups, reset restores compatibility only',
    () {
      configureMonsterBookEntries(
        removedIds: ['cuore_filo', 'cuore_filo_variante_veterana'],
      );
      expect(monsterBookEntryById('cuore_filo'), isNull);
      expect(monsterBookEntryById('cuore_filo_variante_veterana'), isNull);
      resetMonsterBookEntries();
      expect(monsterBookEntryById('cuore_filo'), isNotNull);
      expect(
        monsterBookEntries.any((e) => oculumIsRetiredMonsterId(e.id)),
        isFalse,
      );
    },
  );
}
