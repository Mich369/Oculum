import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/catalog/monsters/monster_book.dart';
import 'package:oculum/main.dart';

void main() {
  test(
    'Ventus is a solitary boss with no duplicate species or invented rewards',
    () {
      final boss = monsterBookEntryById('ventus')!;
      expect(oculumVentusId, 'ventus');
      expect(boss.nameIt, 'Ventus');
      expect(boss.isBoss, isTrue);
      expect(boss.isMiniBoss, isFalse);
      expect(boss.fightsAlone, isTrue);
      expect(boss.visibleInMonsterBook, isTrue);
      expect(boss.elementId, 'vento');
      expect(boss.descIt, contains('Signore delle quattro correnti'));
      expect(boss.spriteAssetPath, isEmpty);
      expect(boss.imageBase64, isEmpty);
      expect(boss.dropIds, isEmpty);
      expect(boss.encounterRules.containsKey('huntReward'), isFalse);
      expect(
        defaultMonsterBookEntries.where(
          (entry) => entry.id.startsWith('ventus'),
        ),
        hasLength(1),
      );
      final saved = MonsterBookEntry.fromJson(
        jsonDecode(jsonEncode(boss.toJson())) as Map<String, dynamic>,
      );
      expect(saved.id, boss.id);
      expect(saved.fightsAlone, isTrue);
      expect(saved.skillIds, boss.skillIds);
      expect(saved.damageResistancePresets, boss.damageResistancePresets);
    },
  );

  test(
    'Ventus reduces the four physical types and preserves explicit overrides',
    () {
      final boss = monsterBookEntryById('ventus')!;
      const physical = ['fisico', 'taglio', 'perforante', 'contundente'];
      const resistance = 'Resistenza Semi Perfetta';
      expect(boss.damageResistancePresets, {
        for (final type in physical) type: resistance,
      });
      final incoming = boss.incomingDamageResistancePresets;
      for (final type in physical) {
        expect(incoming[type], resistance, reason: type);
      }
      expect(
        incoming.entries.where((e) => e.value == resistance).map((e) => e.key),
        unorderedEquals(physical),
      );
      final custom = boss.copyWith(
        damageResistancePresets: {
          ...boss.damageResistancePresets,
          'taglio': 'Normale',
        },
      );
      final saved = MonsterBookEntry.fromJson(custom.toJson());
      expect(saved.incomingDamageResistancePresets['taglio'], 'Normale');
      expect(saved.incomingDamageResistancePresets['perforante'], resistance);
      expect(boss.incomingDamageResistancePresets['taglio'], resistance);
    },
  );

  test(
    'Ventus imports three editable wind techniques without a second Open',
    () {
      final boss = monsterBookEntryById('ventus')!;
      expect(boss.skillIds, [
        'ventus_dash',
        'ventus_tornado',
        'ventus_corrente',
      ]);
      final art = oculumMonsterBookImportArt(boss)!;
      expect(art.openName, isEmpty);
      expect(oculumMonsterBookOpenPool(boss, primary: art), isEmpty);
      expect(oculumMonsterBookWeakOpen(boss, art), isNull);
      expect(art.skills, hasLength(3));
      final restored = CharacterArt.fromJson(
        jsonDecode(jsonEncode(art.toJson())) as Map<String, dynamic>,
      );
      for (final (index, id) in boss.skillIds.indexed) {
        final technique = monsterBookConcreteTechnique(id)!;
        final skill = restored.skills[index];
        expect(skill.nome, technique.name);
        expect(technique.element, 'vento');
        expect(
          monsterBookSkillRequiredLevel(boss, index),
          technique.requiredLevel,
        );
        expect(monsterBookSkillText(id), technique.text());
        for (var form = 1; form <= 3; form++) {
          final effects = skill.effettiEvoluzione(form);
          expect(
            skill.cooldownPerLivello[form - 1].amount,
            technique.cooldowns[form - 1],
          );
          expect(
            skill.oculumMinimoPerLivello(form),
            technique.minimums[form - 1],
          );
          expect(
            skill.oculumMassimoPerLivello(form),
            technique.maximums[form - 1],
          );
          if (id == 'ventus_corrente') {
            expect(
              effects.singleWhere((e) => e.type == 'difesa').duration,
              '1',
            );
            expect(
              effects.singleWhere((e) => e.target == 'movimento').duration,
              '1',
            );
            continue;
          }
          final hit = effects.singleWhere((e) => e.type == 'danno');
          expect(hit.elementType, 'vento');
          expect(hit.mode, 'prossima_azione');
          final control = effects.singleWhere((e) => e.type == 'stato');
          expect(
            control.appliedState,
            id == 'ventus_dash' ? 'rallentato' : 'immobilizzato',
          );
          expect(control.recipient, 'nemico');
          expect(control.maximumTargets, 1);
          expect(control.duration, '1');
          expect(control.durationUnit, 'turni');
        }
      }
      restored.skills.first.impostaLimitiOculumPerLivello(
        1,
        minimo: 2,
        massimo: 3,
      );
      final custom = CharacterArt.fromJson(restored.toJson());
      expect(custom.skills.first.oculumMinimoPerLivello(1), 2);
      expect(custom.skills.first.oculumMassimoPerLivello(1), 3);
      expect(art.skills.first.oculumMinimoPerLivello(1), 1);
    },
  );
}
