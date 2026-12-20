import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/catalog/monsters/monster_book.dart';

MonsterBookEntry _fixture(String text, {String id = 'prova'}) =>
    MonsterBookEntry(
      id: id,
      nameIt: 'Creatura di prova',
      nameEn: 'Fixture',
      descIt: text,
      descEn: '',
      elementId: 'fisico',
      spriteAssetPath: '',
      isMiniBoss: false,
      isBoss: false,
      isNullFateless: false,
    );

Set<String> _weak(MonsterBookEntry m) => {
  for (final p in oculumMonsterPrecisionAnatomy(m))
    if (p['weak'] == true) p['id'] as String,
};

void main() {
  test('Frammenti interni alle parole non forniscono punti di Precisione', () {
    final control = _fixture('');
    for (final text in [
      'Scatta allo spawn.',
      'Indossa una veste rossa. Una grossa fossa.',
      'È il Capofossa Colossale.',
      'Morso al dorso. Una cicatrice su torso e schiena.',
      'Una corsa in piena luce lungo un percorso in salita.',
      'Un ranocchio in penombra che provoca il bersaglio.',
      'Controllo: il controllore controlla un oggetto gigantesco.',
      'Si consumano cariche per corazzare il corpo.',
      'È disponibile come Occhio dei Caduti.',
    ]) {
      final item = _fixture(text);
      expect(
        item.weakPointDescriptionIt,
        control.weakPointDescriptionIt,
        reason: text,
      );
      expect(
        item.weakPointDescriptionEn,
        control.weakPointDescriptionEn,
        reason: text,
      );
    }
    expect(
      _fixture('Un carapace.').weakPointDescriptionIt,
      contains('protezioni'),
    );
  });

  test('Restano validi i nomi completi e i segmenti degli ID', () {
    for (final e in const {
      'pawn_guardiano': 'manutenzione',
      'delle_ossa_cucite': 'ossa lunghe',
      'orso_del_nord': 'zampa anteriore',
      'iena_dorata': 'zampa anteriore',
      'troll_base': 'gomito',
      'gigante_comune': 'gomito',
      'hobgoblin_base': 'gomito',
      'ombra_nera': 'contorno',
      'occhio_centrale': 'occhio',
      'arcangelo': 'attaccatura',
      'rapace_notturno': 'attaccatura',
      'scudo_di_rovo': 'fibre',
    }.entries) {
      expect(
        _fixture('', id: e.key).weakPointDescriptionIt,
        contains(e.value),
        reason: e.key,
      );
    }
  });

  test(
    'Larva Bianca, il ventre confermato è il solo punto in tutte le pose',
    () {
      for (final id in ['larva_bianca', 'larva_bianca_variante_veterana']) {
        final m = monsterBookEntryById(id)!;
        expect(m.weakPointDescriptionIt, contains('ventre'));
        expect(m.weakPointDescriptionEn, contains('belly'));
        for (final exposed in [false, true]) {
          final parts = oculumMonsterPrecisionAnatomy(
            m,
            solarFaceUncovered: exposed,
          );
          for (final known in [true, false]) {
            final choices = oculumMonsterPrecisionChoices(
              parts,
              monster: m,
              weakPointDiscovered: known,
            );
            expect(
              choices.where((p) => p['weak'] == true).map((p) => p['id']),
              ['belly'],
            );
            expect(choices.map((p) => p['id']), isNot(contains('joint')));
          }
        }
      }
    },
  );

  test('Il catalogo usa solo indizi effettivi per i punti dedotti', () {
    for (final id in ['patalpa_dolce', 'patalpa_dolce_variante_corazzata']) {
      final m = monsterBookEntryById(id)!;
      expect(m.weakPointDescriptionIt, isNot(contains('manutenzione')));
      expect(m.weakPointDescriptionEn, isNot(contains('maintenance joint')));
    }
    for (final id in [
      'guardia_del_pozzo',
      'guardia_del_pozzo_variante_rituale',
      'mistificatore_runico_natura',
      'mostricciattolo_di_sugo',
      'pack_leader_papera_ranocchio',
      'pack_leader_weak_horror_affamato',
    ]) {
      final m = monsterBookEntryById(id)!;
      expect(
        m.weakPointDescriptionIt,
        isNot(contains('ossa lunghe')),
        reason: id,
      );
      expect(
        m.weakPointDescriptionEn,
        isNot(contains('long bones')),
        reason: id,
      );
    }
    for (final id in [
      'vampiro_base',
      'zombie_base',
      'armaiolo_della_fila_lunga',
      'larva_del_grimorio',
      'ciclope_del_fato',
    ]) {
      final m = monsterBookEntryById(id)!;
      expect(
        m.weakPointDescriptionIt,
        isNot(contains('zampa anteriore')),
        reason: id,
      );
      expect(m.weakPointDescriptionEn, isNot(contains('foreleg')), reason: id);
    }
    expect(_weak(monsterBookEntryById('sharp')!), contains('joint'));
    expect(_weak(monsterBookEntryById('sensimoss')!), isEmpty);
    for (final id in ['soul_fighter', 'soul_fighter_variante_elite']) {
      expect(_weak(monsterBookEntryById(id)!), {'body'}, reason: id);
    }
  });

  test(
    'Prevalgono testo, corpo e percentuali del Master anche dopo importazione',
    () {
      const custom = {
        'id': 'saved',
        'label': 'Scelta',
        'weak': true,
        'penalty': 4,
      };
      const damage = {'ghiaccio': '37%', 'fulmine': 'Immune'};
      final source = monsterBookEntryById('larva_bianca')!;
      final saved = source.copyWith(
        weakPointIt: 'Scelta del Master.',
        weakPointEn: 'Master choice.',
        damageResistancePresets: damage,
        encounterRules: {
          ...source.encounterRules,
          'precisionBodyParts': [custom],
        },
      );
      final m = MonsterBookEntry.fromJson(saved.toJson());
      expect(m.weakPointDescriptionIt, 'Scelta del Master.');
      expect(m.weakPointDescriptionEn, 'Master choice.');
      expect(oculumMonsterPrecisionAnatomy(m), [custom]);
      expect(m.damageResistancePresets, damage);
      expect(
        m.incomingDamageResistancePresets,
        containsPair('ghiaccio', '37%'),
      );
      final inline = source.copyWith(
        descIt: 'Punto debole: il segno sotto la coda.',
        descEn: 'Weak point: a mark under its tail.',
      );
      expect(inline.weakPointDescriptionIt, 'il segno sotto la coda');
      expect(inline.weakPointDescriptionEn, 'a mark under its tail');
    },
  );

  test(
    'Il testo inglese segue il punto italiano quando manca una traduzione esplicita',
    () {
      for (final e in const {
        'habitat_postea_ratto_portabatterie': 'sensory node',
        'habitat_ghiaccio_lepre_delle_crepe_azzurre': 'tendon',
        'teschio_quattro_lame': 'four arms',
        'nuvi': 'feathers',
      }.entries) {
        final original = monsterBookEntryById(e.key)!;
        expect(
          original.weakPointDescriptionEn,
          contains(e.value),
          reason: e.key,
        );
        expect(
          original.copyWith(weakPointEn: 'Master text.').weakPointDescriptionEn,
          'Master text.',
        );
        expect(
          original
              .copyWith(descEn: 'Weak point: custom text.')
              .weakPointDescriptionEn,
          'custom text',
        );
      }
      final changed = _fixture('').copyWith(weakPointIt: 'Gola');
      expect(changed.weakPointDescriptionEn, 'Throat');
      expect(
        changed.copyWith(weakPointIt: 'Gola esclusa').weakPointDescriptionEn,
        isNot('Throat'),
      );
    },
  );
}
