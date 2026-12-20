import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/catalog/monsters/monster_book.dart';
import 'package:oculum/game/oculum_name_search.dart';
import 'package:oculum/main.dart';

const _habitats = {
  'scostubandito_miniera': 'sotterraneo',
  'scostubandito_postea': 'postea',
  'scostubandito_dune': 'deserto_divoratore',
  'scostubandito_azzurro': 'orea_zalira',
  'scostubandito_rosa': 'orea_zalira',
  'scostubandito_infernale': 'demoniaco',
  'scostubandito_caramella': 'caramella',
  'scostubandito_pirata': 'affogato',
  'scostubandito_nuvole': 'nuvole_rocciose',
  'scostubandito_oblio': 'oblio',
  'scostubandito_ferro_lunare': 'sotterraneo_maggiore',
  'scostubandito_cisterne': 'affogato',
  'scostubandito_isole': 'isole',
  'scostubandito_ghiacci': 'ghiaccio',
  'scostubandito_traghetto': 'morti',
  'scostubandito_coro': 'sacro',
  'scostubandito_shadow_hell': 'shadow_hell',
  'scostubandito_soglia': 'vero_inferno',
  'granscostumato_elite': 'mezzano',
};

const _original = {
  'scostubanditi',
  'scostubanditi_empatico',
  'scostubandito_errato',
  'scostubandito_veterano_errato',
  'granscostumato',
  'granscostumato_empatico',
};

int _score(MonsterBookEntry m, String query) => oculumMonsterNameMatchScore(
  m,
  OculumNameQuery(query.toLowerCase()),
  normalize: (n) => n.toLowerCase(),
);

void main() {
  test(
    'Every new profile has one habitat, correct floor, rodent anatomy and searchable aliases',
    () {
      final lookouts = defaultMonsterBookEntries.where(
        (m) => oculumIsBanditLookout(m.id),
      );
      expect(
        lookouts.map((m) => m.id).toSet(),
        _habitats.keys.where((id) => id != 'granscostumato_elite').toSet(),
      );
      expect(lookouts, hasLength(18));
      expect(oculumIsBanditLookout('scostubandito_personale'), isFalse);
      for (final e in _habitats.entries) {
        final m = monsterBookEntryById(e.key)!;
        expect(m.visibleInMonsterBook, isTrue);
        expect(m.planeIds, [e.value], reason: m.id);
        expect(oculumMonsterMatchesHabitatFilter(m, e.value), isTrue);
        final micro = oculumMicroRealityIds.contains(e.value);
        expect(
          oculumMonsterMatchesHabitatFilter(m, 'kind:microrealities'),
          micro,
        );
        expect(oculumMonsterMatchesHabitatFilter(m, 'kind:realms'), !micro);
        expect(_score(m, 'Scostubanditi'), 1000, reason: m.id);
        expect(_score(m, oculumBanditArtName(m)!), 1000);
        final grade =
            const {
              'sotterraneo_maggiore': 1,
              'sacro': 3,
              'shadow_hell': 4,
              'vero_inferno': 9,
            }[e.value] ??
            0;
        final level = m.stats['level']!;
        expect(m.encounterRules['minimumGrade'], grade);
        expect(oculumGradeForLevel(level), grade);
        final stats = oculumMonsterCreationStats(m, level);
        expect(
          stats.values.reduce((a, b) => a + b),
          oculumGeneratedMonsterBudget(m.creationStatType, level) +
              stats.keys.fold<int>(0, (sum, key) => sum + m.stats[key]!),
          reason: m.id,
        );
        final parts = oculumMonsterPrecisionAnatomy(m);
        expect(
          parts.where((p) => p['weak'] == true),
          hasLength(1),
          reason: m.id,
        );
        expect(
          parts.where((p) => p['group'] == 'arms' || p['group'] == 'legs'),
          hasLength(4),
        );
        expect(parts.map((p) => p['group']), isNot(contains('wings')));
        expect(m.encounterRules['nonLethal'], isTrue);
        if (oculumIsBanditLookout(m.id)) {
          expect(m.encounterRules['robberyPercent'], 75);
          expect(m.encounterRules['accidentalKillChancePercent'], isNull);
        } else {
          expect(m.isBoss, isTrue);
          expect(m.encounterRules['firearmWeaknessPercent'], 50);
          expect(m.encounterRules['canonicalVariantOf'], 'granscostumato');
        }
      }
      expect(
        _score(monsterBookEntryById('scostubandito_pirata')!, 'Regno Sommerso'),
        1000,
      );
      expect(
        _score(
          monsterBookEntryById('scostubandito_cisterne')!,
          'Regno Sommerso',
        ),
        0,
      );
      expect(
        _score(monsterBookEntryById('scostubandito_azzurro')!, 'Vedetta rosa'),
        0,
      );
      expect(
        _score(
          monsterBookEntryById('scostubandito_infernale')!,
          'Vero Inferno',
        ),
        0,
      );
    },
  );

  test(
    'All 57 skills survive real creation, form selection and sheet serialization',
    () {
      final arts = <String>{};
      final names = <String>{};
      for (final id in _habitats.keys) {
        final m = MonsterBookEntry.fromJson(
          jsonDecode(jsonEncode(monsterBookEntryById(id)!.toJson())),
        );
        final kit = oculumMonsterBookLoadout(m, random: Random(5));
        expect(kit.skills, isEmpty, reason: id);
        final art = CharacterArt.fromJson(kit.art!.toJson());
        expect(art.nome, oculumBanditArtName(m), reason: id);
        expect(arts.add(art.nome), isTrue);
        expect(art.skills, hasLength(3), reason: id);
        expect(m.skillIds, hasLength(3));
        for (final (index, source) in m.skillIds.indexed) {
          final skill = art.skills[index];
          final move = monsterBookConcreteTechnique(source)!;
          expect(monsterBookSkillText(source), move.text());
          expect(skill.nome, move.name);
          expect(names.add(skill.nome), isTrue, reason: skill.nome);
          expect(oculumDefaultElementIds, contains(move.element));
          expect(move.forms, hasLength(3));
          if (index == 0) expect(move.forms.first.first.type, 'danno');
          for (final (f, effects) in move.forms.indexed) {
            final form = f + 1;
            expect(
              skill.tipoPerLivello(form).toLowerCase(),
              isNot(contains('passiv')),
            );
            expect(
              skill.risorsaCostoPerLivello(form),
              move.costResource,
              reason: source,
            );
            expect(skill.oculumMinimoPerLivello(form), move.minimums[f]);
            expect(
              skill.oculumMassimoPerLivello(form),
              move.maximums[f],
              reason: source,
            );
            expect(skill.cooldownPerLivello[f].amount, move.cooldowns[f]);
            expect(
              skill.testoEvoluzione(form),
              contains('Richiede livello ${f * 3}'),
              reason: source,
            );
            expect(effects, isNotEmpty);
            expect(skill.effettiPerLivello[f], hasLength(effects.length));
            for (final (n, effect) in effects.indexed) {
              final restored = skill.effettiPerLivello[f][n];
              expect(restored.type, effect.type, reason: source);
              expect(restored.valueExpression, effect.formula);
              expect(restored.recipient, effect.recipient);
              expect(restored.maximumTargets, effect.maximumTargets);
              expect(restored.criticalOnly, effect.criticalOnly);
              expect(restored.minimumNaturalD20, effect.minimumNaturalD20);
              expect(restored.requiresHpDamage, effect.requiresHpDamage);
              if (effect.type == 'stato') {
                expect(restored.appliedState, effect.target);
                expect(
                  oculumConditionDefinition(effect.target),
                  isNotNull,
                  reason: effect.target,
                );
                expect(
                  effect.target,
                  isNot(isIn(['avvelenato', 'bruciatura', 'sanguinamento'])),
                );
              }
            }
          }
        }
      }
      expect(arts, hasLength(19));
      expect(names, hasLength(57));
    },
  );

  test(
    'Each of the 25 bandits has its own costed Open on each spawn and no alternate roll',
    () {
      final titles = <String>{};
      final mechanics = <String>{};
      for (final id in {..._original, ..._habitats.keys}) {
        final m = monsterBookEntryById(id)!;
        final source =
            (m.encounterRules['authoredUltimateIds'] as List).single as String;
        expect(oculumBanditOpen(source), isTrue);
        final move = monsterBookConcreteTechnique(source)!;
        expect(titles.add(move.name), isTrue, reason: id);
        expect(oculumMonsterBookOpenPool(m).single.openName, move.name);
        final signatures = move.forms.first.map(
          (e) => [
            move.element,
            e.type,
            e.target,
            e.formula,
            e.recipient,
            e.duration,
            e.maximumTargets,
            e.minimumNaturalD20,
          ],
        );
        expect(
          mechanics.add(jsonEncode(signatures.toList())),
          isTrue,
          reason: id,
        );
        for (final seed in [1, 3, 7]) {
          final kit = oculumMonsterBookLoadout(
            m,
            random: Random(seed),
            level: m.stats['level'],
          );
          expect(kit.weakOpen, isNull);
          final art = CharacterArt.fromJson(kit.art!.toJson());
          expect(art.openName, move.name, reason: id);
          expect(art.monsterOpenSkill, isTrue);
          expect(art.openSkillCooldown!.amount, move.cooldowns.first);
          expect(art.openDescriptionCooldown!.amount, greaterThan(0));
          expect(art.openBuffCooldown!.amount, greaterThan(0));
          expect(
            art.openBuffEffects.any((e) => e.target == 'monster_open_power'),
            isTrue,
          );
          expect(
            art.openSkillEffects.map((e) => e.type),
            move.forms.first.map((e) => e.type),
          );
          expect(
            art.openSkillEffects.any(
              (e) => e.valueExpression.contains('monster_open_bonus'),
            ),
            isTrue,
            reason: id,
          );
          final cost = oculumParseAbilityCost(art.openSkill)!;
          expect(cost.minimum, move.minimums.first);
          expect(cost.maximum, move.maximums.first);
        }
      }
      expect(titles, hasLength(25));
    },
  );

  test(
    'Candy, Postea and the two Orea lookouts retain their distinct mechanics',
    () {
      CharacterArt art(String name) => oculumMonsterBookImportArt(
        monsterBookEntryById('scostubandito_$name')!,
      )!;
      final candy = art('caramella');
      expect(candy.nome, 'Oculum Art dei Dolci');
      expect(candy.skills.map((s) => s.nome), [
        'Fucile di zucchero',
        'Sciabola di panna',
        'Millefoglie di guardia',
      ]);
      expect(candy.openName, 'In sella a Divoramitù');
      expect(
        candy.skills.first.effettiPerLivello.first.last.criticalOnly,
        isTrue,
      );
      final cream = candy.skills[1].effettiPerLivello.first.last;
      expect(cream.maximumTargets, 3);
      expect(cream.requiresHpDamage, isTrue);
      expect(cream.appliedState, 'confusione');
      expect(
        art('azzurro').skills[1].effettiPerLivello.first.last.requiresHpDamage,
        isFalse,
      );
      expect(
        art('rosa').skills[1].effettiPerLivello.first.first.maximumTargets,
        1,
      );
      expect(art('rosa').openSkillEffects.first.maximumTargets, 3);
      final pack = art('postea').skills[1];
      expect(pack.nome, 'Caccia di coppia');
      for (final (i, effects) in pack.effettiPerLivello.take(3).indexed) {
        final e = effects.single;
        expect(e.type, 'evocazione');
        expect(e.target, 'scostu_postea_pack');
        expect(e.mode, 'immediato');
        expect(e.recipient, 'se_stesso');
        expect(e.valueExpression, '${i + 1}');
        expect(pack.risorsaCostoPerLivello(i + 1), 'materia');
        expect(pack.oculumMinimoPerLivello(i + 1), i + 2);
        expect(pack.cooldownPerLivello[i].amount, 4);
      }
    },
  );
  test('Bandit preview, Open pool and generated sheet agree on the Buff', () {
    List<(String, String, String)> signature(CharacterArt art) => [
      for (final e in art.openBuffEffects)
        (e.type, e.target, e.valueExpression),
    ];
    for (final id in {..._original, ..._habitats.keys}) {
      final monster = monsterBookEntryById(id)!;
      final preview = oculumMonsterBookArt(monster);
      final entry = oculumMonsterBookOpenPool(monster).single;
      final kit = oculumMonsterBookLoadout(monster, random: Random(17)).art!;
      for (final art in [entry, CharacterArt.fromJson(kit.toJson())]) {
        expect(art.openBuff, preview.openBuff, reason: id);
        expect(signature(art), signature(preview), reason: id);
      }
    }
  });
}
