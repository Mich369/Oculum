import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/pages/oculum_dungeon/monster_book.dart';
import 'package:oculum/main.dart'
    show
        CharacterArt,
        oculumBlackMarketMonsterBookPageBasePrice,
        oculumBlackMarketMonsterBookPageEligible,
        oculumMonsterBookArt,
        oculumRankBlackMarketMonsterBookPages,
        oculumStarterRaces;

void main() {
  tearDown(resetMonsterBookEntries);

  test('buying a Monster Book page reveals the creature name', () {
    expect(oculumMonsterBookNameIsDiscovered(null), isFalse);
    expect(oculumMonsterBookNameIsDiscovered({'seen': true}), isFalse);
    expect(oculumMonsterBookNameIsDiscovered({'weakPoint': true}), isFalse);
    expect(oculumMonsterBookNameIsDiscovered({'pagePurchased': true}), isTrue);
    expect(oculumMonsterBookNameIsDiscovered({'nameKnown': true}), isTrue);
  });

  test('Monster Book custom entry keeps names, image, category and drops', () {
    const entry = MonsterBookEntry(
      id: 'custom_keeper',
      nameIt: 'Custode Personalizzato',
      nameEn: 'Custom Keeper',
      descIt: 'Descrizione modificabile.',
      descEn: 'Editable description.',
      elementId: 'ombra',
      spriteAssetPath: 'assets/custom.png',
      imageBase64: 'aW1hZ2U=',
      isMiniBoss: false,
      isBoss: false,
      isNpc: true,
      isNullFateless: false,
      dropIds: ['chiave_ombra', 'occhio_vetro'],
    );

    final restored = MonsterBookEntry.fromJson(entry.toJson());

    expect(restored.nameIt, entry.nameIt);
    expect(restored.imageBase64, entry.imageBase64);
    expect(restored.presetType, 'NPC');
    expect(restored.dropIds, entry.dropIds);
  });

  test('Monster Book weak points and resistance overrides survive JSON', () {
    const entry = MonsterBookEntry(
      id: 'custom_shell_keeper',
      nameIt: 'Custode dal Guscio',
      nameEn: 'Shell Keeper',
      descIt: 'Una creatura protetta da un guscio duro.',
      descEn: 'A creature protected by a hard shell.',
      elementId: 'fisico',
      spriteAssetPath: '',
      isMiniBoss: false,
      isBoss: false,
      isNullFateless: false,
      weakPointIt: 'La giuntura molle sotto il bordo inferiore.',
      weakPointEn: 'The soft joint beneath its lower rim.',
      damageResistancePresets: {
        'taglio': 'Resistenza',
        'contundente': 'Fragilità Bassa',
      },
    );

    final restored = MonsterBookEntry.fromJson(entry.toJson());

    expect(restored.weakPointDescriptionIt, entry.weakPointIt);
    expect(restored.weakPointDescriptionEn, entry.weakPointEn);
    expect(restored.incomingDamageResistancePresets['taglio'], 'Resistenza');
    expect(
      restored.incomingDamageResistancePresets['contundente'],
      'Fragilità Bassa',
    );
  });

  test('weak point and resistance defaults follow creature anatomy', () {
    final golem = monsterById('fate_golem')!;
    final shell = monsterById('lumaca_assassina')!;
    final runicGolem = monsterById('golem_runico')!;
    final kamikaze = monsterById('goblin_kamikaze')!;
    final acidSpitter = monsterById('sputatore_corrosivo')!;
    const assassin = MonsterBookEntry(
      id: 'goblin_assassino_test',
      nameIt: 'Goblin Assassino',
      nameEn: 'Goblin Assassin',
      descIt: 'Un goblin addestrato con un pugnale.',
      descEn: 'A dagger-wielding goblin assassin.',
      elementId: 'fisico',
      spriteAssetPath: '',
      isMiniBoss: false,
      isBoss: false,
      isNullFateless: false,
      classificationTags: ['Mostro'],
    );
    const incorporeal = MonsterBookEntry(
      id: 'test_incorporeal_wraith',
      nameIt: 'Spettro Incorporeo',
      nameEn: 'Incorporeal Wraith',
      descIt: 'Una sagoma senza corpo solido.',
      descEn: 'A shape with no solid body.',
      elementId: 'ombra',
      spriteAssetPath: '',
      isMiniBoss: false,
      isBoss: false,
      isNullFateless: false,
      classificationTags: ['Aberrazione'],
    );

    expect(golem.weakPointDescriptionIt, contains('giunture esterne'));
    expect(golem.weakPointDescriptionIt, contains('Nucleo con fata riflette'));
    expect(runicGolem.weakPointDescriptionIt, contains('nucleo runico'));
    expect(kamikaze.weakPointDescriptionIt, contains('innesco centrale'));
    expect(acidSpitter.weakPointDescriptionIt, contains('ghiandole acide'));
    expect(
      runicGolem.incomingDamageResistancePresets['contundente'],
      'Fragilità Bassa',
    );
    expect(assassin.weakPointDescriptionIt, contains('gomito'));
    expect(incorporeal.weakPointDescriptionIt, contains('contorno'));
    expect(
      shell.incomingDamageResistancePresets['taglio'],
      'Resistenza Leggera',
    );
    expect(
      shell.incomingDamageResistancePresets['contundente'],
      'Fragilità Bassa',
    );
    expect(oculumBlackMarketMonsterBookPageBasePrice(incorporeal), 90);
  });

  test(
    'black market page selection offers up to three distinct nearby wanderers or aberrations',
    () {
      final candidates = [
        const MonsterBookEntry(
          id: 'test_market_wanderer',
          nameIt: 'Errante di prova',
          nameEn: 'Test Wanderer',
          descIt: 'Candidato sintetico del mercato.',
          descEn: 'Synthetic market candidate.',
          elementId: 'fisico',
          spriteAssetPath: '',
          isMiniBoss: false,
          isBoss: false,
          isNullFateless: false,
          stats: {
            'level': 5,
            'resilienza': 8,
            'volonta': 7,
            'materia': 6,
            'oculum': 5,
          },
        ),
        monsterById('errante_bocca_cucita')!,
        monsterById('errante_specchio')!,
        monsterById('goblin_killer')!,
        monsterById('mini_fate_golem')!,
      ];
      final selected = oculumRankBlackMarketMonsterBookPages(
        entries: candidates,
        playerLevel: 8,
        playerStats: const {
          'resilienza': 7,
          'volonta': 8,
          'materia': 10,
          'oculum': 8,
        },
      );

      expect(selected, hasLength(3));
      expect(selected.map((entry) => entry.id).toSet(), hasLength(3));
      expect(selected.first.id, 'errante_specchio');
      expect(selected.every(oculumBlackMarketMonsterBookPageEligible), isTrue);
      expect(
        oculumBlackMarketMonsterBookPageBasePrice(
          monsterById('errante_specchio')!,
        ),
        56,
      );
      expect(
        oculumRankBlackMarketMonsterBookPages(
          entries: candidates,
          playerLevel: 8,
          playerStats: const {
            'resilienza': 7,
            'volonta': 8,
            'materia': 10,
            'oculum': 8,
          },
          alreadyKnownWeakPoints: const {
            'errante_specchio',
            'test_market_wanderer',
          },
        ).map((entry) => entry.id),
        isNot(contains('errante_specchio')),
      );
    },
  );

  test('retired legacy entries cannot become new black market pages', () {
    final legacy = monsterBookEntryById('errante_con_la_sedia')!;
    expect(oculumBlackMarketMonsterBookPageEligible(legacy), isFalse);
    expect(
      oculumRankBlackMarketMonsterBookPages(
        entries: [legacy, monsterById('errante_specchio')!],
        playerLevel: 8,
        playerStats: const {
          'resilienza': 7,
          'volonta': 8,
          'materia': 10,
          'oculum': 8,
        },
      ).map((entry) => entry.id),
      isNot(contains(legacy.id)),
    );
  });

  test('default monsters are visual descriptions without imposed images', () {
    for (final entry in defaultMonsterBookEntries) {
      expect(entry.spriteAssetPath, isEmpty, reason: entry.id);
      expect(entry.imageBase64, isEmpty, reason: entry.id);
      expect(entry.descIt.trim(), isNotEmpty, reason: entry.id);
    }
    expect(monsterById('papera_ranocchio')?.imageBase64, isEmpty);
  });

  test('weak minor creatures have level-zero life under sixteen', () {
    for (final id in [
      'koboldo_delle_braci',
      'fuoco_fatuo_affamato',
      'strige_del_fienile',
      'larva_del_grimorio',
    ]) {
      final entry = monsterById(id)!;
      expect(entry.formTags, contains('Creatura Minore'), reason: id);
      expect(entry.stats['level'], 0, reason: id);
      expect(entry.stats['resilienza'], 1, reason: id);
      // Authored no-Art creatures are exceptions to the ordinary random pool.
      expect(
        entry.skillIds.where(
          (s) => !s.startsWith(oculumMonsterProgressionPrefix),
        ),
        isEmpty,
        reason: id,
      );
      expect(monsterBookUsableSkillIds(entry), isEmpty, reason: id);
      expect(oculumMonsterBookArt(entry).skills, isEmpty, reason: id);
      // Already saved growth techniques still resolve without assigning them
      // to newly generated no-Art creatures.
      expect(
        monsterBookSkillForms('$oculumMonsterProgressionPrefix${id}__0'),
        isNotEmpty,
        reason: id,
      );
      expect(entry.imageBase64, isEmpty, reason: id);
      // Oculum derives HP from Resilienza x 10, so these start at 10 HP.
      expect((entry.stats['resilienza'] as int) * 10, lessThan(16), reason: id);
    }
  });

  test('monster Art requirements scale with the creature power', () {
    final weak = monsterById('topo_con_mani')!;
    final strong = monsterById('demone_maggiore')!;
    expect(monsterBookSkillRequiredLevel(weak, 0), greaterThanOrEqualTo(0));
    expect(
      monsterBookSkillRequiredLevel(strong, 2),
      greaterThan(monsterBookSkillRequiredLevel(weak, 2)),
    );
    expect(strong.descIt, contains('Livello richiesto'));
  });

  test('Papera Ranocchio keeps three separate Art forms', () {
    final forms = monsterBookSkillForms('duckfrog_recoil_headbutt');
    expect(forms, hasLength(3));
    expect(forms[0], allOf(startsWith('I/'), contains('(1/4)')));
    expect(forms[1], allOf(startsWith('II/'), contains('(2/4)')));
    expect(forms[2], allOf(startsWith('III/'), contains('(3/4)')));
  });

  test('legacy monster Art keeps integrity enabled', () {
    final art = CharacterArt.fromJson({
      'nome': 'Prima Art — Papera Ranocchio',
      'tipo': 'Art Mostro',
      'descrizione': 'Peculiarità del Book.',
      'skills': const [],
    });
    expect(art.hasIntegrity, isTrue);
  });

  test('Hideniano remains available in tutorial races', () {
    final hideniano = oculumStarterRaces.firstWhere(
      (race) => race.id == 'hideniano',
    );
    expect(hideniano.descrizione, contains('+2 Difesa Fuoco'));
    expect(hideniano.puntoCieco, contains('x2 danni'));
  });

  test('Strega delle Fiale keeps the requested +6 Precisione', () {
    final witch = monsterById('strega_delle_fiale');
    expect(witch, isNotNull);
    expect(witch!.stats['precisione'], 6);
    expect(witch.stats['materia'], 24);
    expect(witch.stats['schivateOculum'], 5);
  });

  test(
    'Erranti requested by the Master keep their real stats, Art and drops',
    () {
      final mass = monsterById('ammasso_carne_ossa_errante');
      final ghoul = monsterById('ghoul_errante');
      expect(mass, isNotNull);
      expect(mass!.stats['resilienza'], 1);
      expect(mass.stats['volonta'], 0);
      expect(mass.stats['materia'], 0);
      expect(mass.stats['oculum'], 0);
      expect(mass.spriteAssetPath, isEmpty);
      expect(
        monsterBookSkillText('fleshbone_weeping'),
        contains('Indebolimento'),
      );
      expect(
        monsterBookSkillText('fleshbone_total_hp_burst'),
        contains('HP massimi'),
      );
      expect(ghoul, isNotNull);
      expect(ghoul!.stats['materia'], 15);
      expect(ghoul.stats['oculum'], 10);
      expect(ghoul.skillIds, contains('ghoul_bone_breaker'));
      expect(monsterBookSkillText('ghoul_vital_life'), contains('Vampirismo'));
      expect(ghoul.dropIds, contains('frammento_chaos'));
    },
  );

  test('Monster Book overrides built-ins and hides removed presets', () {
    final original = defaultMonsterBookEntries.first;
    final renamed = original.copyWith(nameIt: 'Nome Rispettato');

    configureMonsterBookEntries(
      customEntries: [renamed],
      removedIds: [defaultMonsterBookEntries[1].id],
    );

    expect(monsterById(original.id)?.nameIt, 'Nome Rispettato');
    expect(monsterById(defaultMonsterBookEntries[1].id), isNull);
  });

  test('manual monsters are present and generated creatures vary by role', () {
    final lesserDemon = monsterById('demone_minore');
    final intermediateDemon = monsterById('demone_intermedio');
    final greaterDemon = monsterById('demone_maggiore');
    expect(lesserDemon?.presetType, 'Mostro Mini Boss');
    expect(lesserDemon?.stats['level'], 0);
    expect(lesserDemon?.stats['defense'], 120);
    expect(intermediateDemon?.presetType, 'Mostro Boss');
    expect(intermediateDemon?.stats['defense'], 200);
    expect(greaterDemon?.presetType, 'Mostro Boss');
    expect(greaterDemon?.stats['resilienza'], 10);
    expect(greaterDemon?.stats['shield'], 120);
    expect(greaterDemon?.stats['defense'], 300);
    expect(monsterById('scheletro_bombarolo')?.stats['resilienza'], 1);
    expect(monsterById('scheletro_bombarolo')?.stats['volonta'], 5);
    expect(monsterById('osservatore_bianco')?.presetType, 'Mostro Mini Boss');
    expect(monsterById('osservatore_bianco')?.stats['oculum'], 30);
    expect(monsterById('immortale')?.stats['resilienza'], 20);
    expect(monsterBookSkillText('immortal_life_harvest'), contains('Vita'));
    expect(monsterById('angelo_fustigatore')?.stats['criticalShield'], 1);
    expect(monsterById('angelo_fustigatore')?.stats['resilienza'], 10);
    expect(monsterById('angelo_protettore')?.stats['materia'], 40);
    expect(monsterById('serafino')?.presetType, 'Mostro Boss');
    expect(monsterById('serafino')?.stats['oculum'], 30);
    expect(monsterById('arcangelo')?.presetType, 'Mostro Boss');
    expect(monsterById('pinepine')?.stats['resistancePercent'], 50);
    expect(
      monsterById('pinepine')?.descIt,
      contains('Pinepine subisce i danni della propria esplosione'),
    );
    expect(
      monsterBookSkillForms('pinepine_cone_skin')[0],
      contains('danneggia anche te'),
    );
    expect(
      monsterBookSkillForms('pinepine_cone_skin')[2],
      contains('subisci anche tu'),
    );
    expect(monsterById('goblin_killer')?.stats['materia'], 10);
    expect(monsterById('demone_glaciale_intermedio')?.stats['oculum'], 13);
    expect(monsterById('demone_glaciale_maggiore')?.stats['materia'], 50);
    expect(monsterById('fate_golem')?.skillIds, contains('fate_fairy_awaken'));
    expect(
      monsterById('patalpa_dolce')?.dropIds,
      contains('pala_patalpa_dolce'),
    );
    expect(
      monsterById('psycho_funginius')?.skillIds,
      contains('mix_illusioni'),
    );
    expect(monsterById('paffer_axolotl')?.nameIt, contains('Paffer'));
    expect(
      monsterById('baby_forest_demon')?.skillIds,
      contains('immaterial_dash_i'),
    );
    expect(
      monsterById('mistificatore_runico_natura')?.skillIds,
      contains('riproduzione_animalesca'),
    );
    final putridSpider = monsterById('ragno_putrido');
    expect(putridSpider?.presetType, 'Mostro Mini Boss');
    expect(putridSpider?.stats, {
      'level': 0,
      'resilienza': 10,
      'volonta': 10,
      'materia': 0,
      'oculum': 10,
    });
    expect(putridSpider?.skillIds, contains('rot_poison_escalation'));
    final assassinSnail = monsterById('lumaca_assassina');
    expect(assassinSnail?.stats['level'], 1);
    expect(assassinSnail?.skillIds, contains('assassin_snail_memory'));
    expect(
      monsterBookSkillText('assassin_snail_slime'),
      contains('Senza Reazioni'),
    );

    final generated = defaultMonsterBookEntries
        .where((entry) => entry.id.startsWith('generated_normal_'))
        .take(2)
        .toList();
    expect(generated, hasLength(2));
    expect(generated.first.skillIds, isNot(generated.last.skillIds));
  });

  test('default roster keeps unique ids after manual additions', () {
    final ids = defaultMonsterBookEntries.map((entry) => entry.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
  });

  test('every base monster keeps an active or retired historical variant', () {
    final bases = defaultMonsterBookEntries
        .where((entry) => !entry.id.contains('_variante_'))
        .toList(growable: false);
    for (final base in bases) {
      if (base.encounterRules['authoredCanonical'] == true) {
        // Hand-authored variants have their own parent link and distinct
        // mechanics; adding a generic fourth form would duplicate them.
        continue;
      }
      final variantIds = [
        '${base.id}_variante_errante',
        '${base.id}_variante_corazzata',
        '${base.id}_variante_rituale',
        '${base.id}_variante_veterana',
      ];
      if (variantIds.any((id) => monsterById(id) != null)) continue;

      final retiredVariantIds = variantIds
          .where(oculumIsRetiredMonsterId)
          .toList(growable: false);
      expect(retiredVariantIds, isNotEmpty, reason: base.id);
      for (final id in retiredVariantIds) {
        expect(monsterById(id), isNull, reason: id);
        expect(oculumSavedMonsterBookEntryById(id)?.id, id, reason: id);
      }
    }
  });

  test('Papero Ranocchio groups its base form and selectable variants', () {
    const baseId = 'papera_ranocchio';
    final forms = monsterBookEntries
        .where(
          (entry) =>
              entry.id == baseId || entry.id.startsWith('${baseId}_variante_'),
        )
        .toList(growable: false);

    expect(forms.first.id, baseId);
    expect(forms.length, greaterThan(1));
    expect(
      forms
          .skip(1)
          .every((entry) => entry.id.startsWith('${baseId}_variante_')),
      isTrue,
    );
  });

  test('starter smalllings stay weak but can become characters', () {
    for (final id in const <String>[
      'mostricciattolo_di_carta',
      'mostricciattolo_di_sugo',
      'mostricciattolo_del_tubo',
      'mostricciattolo_con_un_dente',
      'mostricciattolo_di_lana',
    ]) {
      final entry = monsterById(id)!;
      expect(entry.stats['hp'], inInclusiveRange(5, 10), reason: id);
      expect(entry.stats['atk'], inInclusiveRange(4, 6), reason: id);
      expect(entry.stats['def'], inInclusiveRange(3, 4), reason: id);
      expect(
        monsterBookUsableSkillIds(
          entry,
        ).where((s) => !s.startsWith(oculumMonsterProgressionPrefix)),
        hasLength(3),
        reason: id,
      );
      expect(monsterBookUsableSkillIds(entry), hasLength(15), reason: id);
      expect(oculumMonsterBookArt(entry).skills, hasLength(15), reason: id);
    }
  });

  test(
    'Book keeps minor creatures without Art and legacy techniques usable',
    () {
      for (final entry in defaultMonsterBookEntries) {
        final explicitlyWithoutSkills = const {
          'demonietto_bruciante',
          'demonietto_del_gelo',
          'coboldo_di_brina',
          'sensimoss',
        }.contains(entry.id.split('_variante_').first);
        if (explicitlyWithoutSkills ||
            (entry.formTags.contains('Creatura Minore') &&
                entry.skillIds.isEmpty)) {
          expect(monsterBookUsableSkillIds(entry), isEmpty, reason: entry.id);
          expect(oculumMonsterBookArt(entry).skills, isEmpty, reason: entry.id);
        } else {
          expect(
            monsterBookUsableSkillIds(entry),
            isNotEmpty,
            reason: entry.id,
          );
          expect(
            oculumMonsterBookArt(entry).skills,
            isNotEmpty,
            reason: entry.id,
          );
        }
      }
    },
  );

  test('armed humanoids retain their real inventory through the Book', () {
    final hammerMan = monsterById('uomo_del_martello_lungo');
    final commander = monsterById('armaiolo_della_fila_lunga');
    expect(hammerMan?.stats['level'], 100);
    expect(
      hammerMan?.inventoryItems.firstWhere(
        (item) => item['nome'] == 'Martello Lungo',
      )['bonusDanno'],
      90,
    );
    expect(commander?.isBoss, isTrue);
    expect(
      commander?.inventoryItems
          .map((item) => item['nome'])
          .contains('Guanti d arme enormi'),
      isTrue,
    );
  });

  test(
    'legacy creatures receive distinct scene roles without changing ids',
    () {
      final rhino = monsterById('rock_rhino');
      final slime = monsterById('slime_blu');
      expect(rhino?.descIt, contains('Ruolo in scena:'));
      expect(slime?.descIt, contains('Ruolo in scena:'));
      expect(rhino?.descIt, isNot(slime?.descIt));
    },
  );

  test('Monster Book skill text speaks directly to the player', () {
    expect(
      monsterBookSkillText('fire_charge'),
      startsWith('fire charge — I/carichi'),
    );
    expect(
      monsterBookSkillText('poison_tongue'),
      contains('I/Allunghi la lingua'),
    );
    expect(
      monsterBookSkillText('poison_tongue'),
      isNot(contains('attacco tematico')),
    );
    expect(
      monsterById('rock_rhino')?.descIt,
      contains('Skill per il giocatore:'),
    );
  });

  test('Ushrin techniques explain their distinct effects and consequences', () {
    final ushrin = monsterById('ushrin');

    expect(
      ushrin?.descIt,
      contains(
        'Ruolo in scena: opportunista: alterna pressione e difesa, cercando di non ripetere la stessa azione due turni di fila.',
      ),
    );
    expect(
      ushrin?.descIt,
      contains('solar swarm — I/dirigi un piccolo sciame'),
    );
    expect(ushrin?.descIt, contains('golden pin — I/lanci una spina'));
    expect(ushrin?.descIt, contains('wing flash — I/apri le ali dorate'));
    expect(monsterBookSkillText('solar_swarm'), contains('resta esposto'));
    expect(monsterBookSkillText('golden_pin'), contains('può essere spezzata'));
    expect(
      monsterBookSkillText('wing_flash'),
      contains('rivela con chiarezza la tua posizione'),
    );
    expect(ushrin?.dropIds, ['sun_pin', 'black_gold_chip']);
  });

  test(
    'Putrid Spider escalates the shared Rot Poison condition to rank IX',
    () {
      expect(
        monsterBookSkillText('rot_poison_escalation'),
        contains('Veleno Putrido IX'),
      );
      expect(
        monsterBookSkillText('rot_poison_escalation'),
        contains('ignora Scudo e Difesa'),
      );
    },
  );

  test(
    'solitary stock roles remain idempotent and custom descriptions win',
    () {
      for (final id in ['baby_forest_demon_errato', 'forest_demon_errato']) {
        final stock = defaultMonsterBookEntries.singleWhere(
          (entry) => entry.id == id,
        );
        expect(stock.fightsAlone, isTrue);
        expect(stock.descIt, contains('Ruolo in scena: combatte da solo.'));
        expect(stock.descEn, contains('Scene role: fights alone.'));
        expect('Ruolo in scena:'.allMatches(stock.descIt).length, 1);
        expect(stock.descIt, isNot(contains('copre un alleato')));
        final customized = stock.copyWith(
          descIt: 'Descrizione privata del Master.',
          descEn: 'Private description from the Master.',
        );
        configureMonsterBookEntries(customEntries: [customized]);
        expect(monsterById(id)!.toJson(), customized.toJson());
      }
    },
  );

  test('every default monster has a scene role and explained techniques', () {
    for (final monster in defaultMonsterBookEntries) {
      expect(monster.descIt, contains('Ruolo in scena:'), reason: monster.id);
      for (final skillId in monster.skillIds) {
        final text = monsterBookSkillText(skillId);
        expect(text, contains('I/'), reason: '$skillId I');
        const singleFormNames = <String, String>{
          'soul_fighter_cut': 'Taglio dell’Ultimo Respiro',
          'soul_fighter_guard': 'Mano della Veglia',
          'soul_fighter_skull': 'Marchio dei Senza Nome',
        };
        const fayrekSingleFormNames = <String, String>{
          'fayrek_morso': 'Morso cremisi',
          'fayrek_guardia': 'Guardia ferina',
        };
        if (singleFormNames.containsKey(skillId)) {
          expect(text, startsWith(singleFormNames[skillId]!), reason: skillId);
          expect(text, contains('Una sola forma.'), reason: skillId);
          expect(text, isNot(contains('II/')), reason: skillId);
          expect(text, isNot(contains('III/')), reason: skillId);
        } else if (fayrekSingleFormNames.containsKey(skillId)) {
          expect(
            text,
            startsWith(fayrekSingleFormNames[skillId]!),
            reason: skillId,
          );
          expect(text, isNot(contains('II/')), reason: skillId);
          expect(text, isNot(contains('III/')), reason: skillId);
          final forms = monsterBookSkillForms(skillId);
          expect(forms.first, startsWith('I/'), reason: skillId);
          expect(forms.skip(1), everyElement(isEmpty), reason: skillId);
        } else {
          expect(text, contains('II/'), reason: '$skillId II');
          expect(text, contains('III/'), reason: '$skillId III');
        }
        expect(text, isNot(contains('usi la tecnica contro')), reason: skillId);
      }
    }
  });
}
