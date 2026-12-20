import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/catalog/monsters/monster_book.dart';

MonsterBookEntry species(
  String desc, {
  String name = 'Ospite',
  Map<String, String> defenses = const {},
}) => MonsterBookEntry(
  id: 'test_ospite',
  nameIt: name,
  nameEn: 'Guest',
  descIt: desc,
  descEn: '',
  elementId: 'fisico',
  spriteAssetPath: '',
  isMiniBoss: false,
  isBoss: false,
  isNullFateless: false,
  damageResistancePresets: defenses,
);

void main() {
  test(
    'Le frasi sulle azioni automatiche non attribuiscono un corpo meccanico',
    () {
      for (final text in [
        'Nessuna variante potenziata automatica.',
        'Non guadagna immunità automatiche.',
        'Dopo un colpo torna automaticamente in acqua.',
        'Può intervenire in modo automatico.',
        'Non ottiene successi automatici.',
        'Azione automatica. Usa una lama spirituale.',
      ]) {
        expect(
          oculumMonsterBookDamageResistancePresets(species(text)),
          isEmpty,
          reason: text,
        );
      }
      for (final name in [
        'Automa',
        'Automate infermiere guasto',
        'Golem runico',
      ]) {
        final presets = oculumMonsterBookDamageResistancePresets(
          species('Agisce automaticamente.', name: name),
        );
        expect(presets['acido'], 'Resistenza Leggera');
        expect(presets['taglio'], 'Resistenza');
        expect(
          presets['elettrico'],
          name.contains('runico') ? 'Fragilità Bassa' : isNull,
        );
      }
    },
  );

  test(
    'La corazza di Seahold ferma le lame ma il cavalluccio non diventa un automa',
    () {
      final actual = oculumMonsterBookDamageResistancePresets(
        monsterBookEntryById('base_affogato_06')!,
      );
      expect(actual, {
        'taglio': 'Resistenza Leggera',
        'perforante': 'Resistenza Leggera',
        'contundente': 'Fragilità Bassa',
        'acqua': 'Resistenza Leggera',
      });
      final carp = oculumMonsterBookDamageResistancePresets(
        monsterBookEntryById('base_affogato_04')!,
      );
      expect(carp, {'acqua': 'Resistenza Leggera'});
    },
  );

  test('La magia dell’arma da sola non rende il corpo incorporeo', () {
    for (final text in [
      'Combina fendenti e magia spirituale.',
      'Una lama spirituale recide il respiro.',
      'A spiritual blade.',
      'Impugna due lame incise e usa spiritual magic.',
    ]) {
      expect(oculumMonsterBookDamageResistancePresets(species(text)), isEmpty);
      final spirit = oculumMonsterBookDamageResistancePresets(
        species(text, name: 'Spettro'),
      );
      expect(spirit['taglio'], 'Alta Resistenza');
      expect(spirit['luce'], 'Fragilità Bassa');
    }
    for (final id in [
      'scostubandito_errato',
      'scostubandito_veterano_errato',
      'soul_fighter',
      'soul_fighter_variante_elite',
    ]) {
      final actual = oculumMonsterBookDamageResistancePresets(
        monsterBookEntryById(id)!,
      );
      expect(actual, {'spirituale': 'Resistenza Leggera'}, reason: id);
    }
  });
  test(
    'Il Master conserva resistenze, normalità e immunità assegnate esplicitamente',
    () {
      const choices = {
        'acido': 'Immunità',
        'taglio': 'Normale',
        'luce': 'Rigenerazione',
      };
      for (final text in [
        'Avanza automaticamente.',
        'Un automa con una lama spirituale.',
        'Uno spettro agisce automaticamente.',
      ]) {
        final creature = species(text, defenses: choices);
        final restored = MonsterBookEntry.fromJson(creature.toJson());
        final result = oculumMonsterBookDamageResistancePresets(restored);
        for (final entry in choices.entries) {
          expect(result[entry.key], entry.value);
        }
        expect(restored.damageResistancePresets, choices);
      }
    },
  );
}
