import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

Iterable<CharacterArt> _all() sync* {
  for (final element in oculumRiteElements) {
    yield* oculumRiteArts(element);
    yield* oculumRiteArts(element, martial: true);
  }
}

void main() {
  test('All 61 categories each offer three Oculum and three Martial Arts', () {
    expect(oculumRiteElements, oculumDefaultElementIds);
    expect(oculumRiteElements.toSet(), hasLength(61));
    final names = <String>{};
    final ids = <String>{};
    final stories = <String>{};
    final old = oculumStarterArtChoices().map((a) => a.nome).toSet();
    for (final martial in [false, true]) {
      final index = oculumRiteArtNames(martial: martial).toList();
      expect(index, hasLength(183));
      for (final element in oculumRiteElements) {
        final arts = oculumRiteArts(element, martial: martial);
        expect(arts, hasLength(3), reason: element);
        for (final art in arts) {
          expect(index, contains(art.nome));
          expect(old, isNot(contains(art.nome)));
          expect(
            oculumRecognizedArtKind(art),
            martial ? 'martial' : 'oculum',
            reason: art.nome,
          );
          expect(oculumRiteElementOf(art.nome), element);
          expect(oculumRiteArtByName(art.nome.toUpperCase())!.nome, art.nome);
          expect(stories.add(art.descrizione), isTrue);
          expect(art.skills, hasLength(3));
          for (final name in [
            art.nome,
            art.openName,
            ...art.skills.map((s) => s.nome),
          ]) {
            expect(name, isNotEmpty);
            expect(names.add(oculumNormalizeText(name)), isTrue, reason: name);
          }
          for (final effect in [
            ...art.openDescriptionEffects,
            ...art.openBuffEffects,
            ...art.openSkillEffects,
            for (final skill in art.skills)
              ...skill.effettiPerLivello.expand((x) => x),
          ]) {
            expect(effect.id, startsWith('rite:$element:'));
            expect(ids.add(effect.id), isTrue, reason: effect.id);
            expect(effect.enabled, isTrue);
            expect(
              effect.bypassDefense ||
                  effect.bypassShields ||
                  effect.bypassResistance,
              isFalse,
            );
            if (effect.type != 'stato') expect(effect.elementType, element);
            if (element == 'cura') expect(effect.type, isNot('danno'));
          }
        }
      }
    }
    expect(names, hasLength(1830));
  });

  test('Rito conversion preserves level gates, costs and active effects', () {
    for (final art in _all()) {
      final martial = art.tipo == 'Martial Art';
      final element = oculumRiteElementOf(art.nome)!;
      final roles = <String>{};
      for (final lesson in art.skills) {
        final skill = oculumCharacterSkillFromArt(lesson);
        final reconstructed = oculumArtSkillFromCharacter(skill);
        for (var i = 0; i < 3; i++) {
          final form = skill.forme[i];
          final text = lesson.testoEvoluzione(i + 1);
          final cost = form.costoStrutturato!;
          expect(form.livello, '${i * 3}');
          expect(form.unlockRequirements['level'], i * 3);
          expect(oculumCombatTextHasUnresolvedRequirement(text), isFalse);
          expect(form.effettiStrutturati, isNotEmpty);
          expect(form.effettiStrutturati.first.elementType, element);
          expect(oculumParseAbilityCost(text), (
            minimum: cost.minimum,
            maximum: cost.maximum,
            resource: cost.resource,
          ), reason: text);
          expect(cost.minimum, inInclusiveRange(1, martial ? 9 : 13));
          expect(cost.maximum, greaterThanOrEqualTo(cost.minimum));
          expect(
            cost.resource,
            isIn(martial ? ['materia', 'volonta'] : ['oculum']),
          );
          expect(lesson.risorsaCostoPerLivello(i + 1), cost.resource);
          expect(reconstructed.risorsaCostoPerLivello(i + 1), cost.resource);
          expect(reconstructed.oculumMinimoPerLivello(i + 1), cost.minimum);
          expect(reconstructed.oculumMassimoPerLivello(i + 1), cost.maximum);
          expect(
            reconstructed.effettiEvoluzione(i + 1).first.toJson(),
            form.effettiStrutturati.first.toJson(),
          );
          roles.add(form.tipo);
          expect(
            oculumCombatAbilityRole(
              form.effettiStrutturati,
              explicitType: form.tipo,
            ),
            switch (form.tipo) {
              'Attacco' => OculumCombatAbilityRole.attack,
              'Difesa' => OculumCombatAbilityRole.defense,
              _ => OculumCombatAbilityRole.support,
            },
            reason: lesson.nome,
          );
          final cooldown = form.cooldownStrutturato!;
          expect(cooldown.amount, inInclusiveRange(2, 4));
          expect(cooldown.activate(), isTrue);
          expect(cooldown.activate(), isFalse);
          expect(cooldown.tick('ore'), isFalse);
          for (var t = 0; t < cooldown.amount; t++) {
            expect(cooldown.ready, isFalse);
            expect(cooldown.tick('turni'), isTrue);
          }
          expect(cooldown.ready, isTrue);
        }
      }
      expect(roles.length, greaterThanOrEqualTo(2), reason: art.nome);
    }
  });

  test(
    'Each three-move rotation is mechanically distinct even without its name and element',
    () {
      final seen = <String, String>{};
      for (final art in _all()) {
        final kit = <String>[
          for (final skill in art.skills)
            jsonEncode([
              for (final e in skill.effettiEvoluzione(1))
                [
                  e.type,
                  e.type == 'costrutto' ? '' : e.target,
                  e.mode,
                  e.recipient,
                  e.valueExpression,
                  e.maximumTargets,
                  e.duration,
                  e.appliedState,
                ],
            ]),
        ]..sort();
        final signature = jsonEncode(kit);
        expect(
          seen[signature],
          isNull,
          reason: '${art.nome} duplicates ${seen[signature]}',
        );
        seen[signature] = art.nome;
      }
    },
  );

  test('Every effect rolls, scales its investment and respects targeting', () {
    final random = Random(486);
    final states = <String>{};
    var constructs = 0, multi = 0, allies = 0, variable = 0;
    for (final art in _all()) {
      for (final skill in art.skills) {
        for (var i = 1; i <= 3; i++) {
          final min = skill.oculumMinimoPerLivello(i);
          final max = skill.oculumMassimoPerLivello(i);
          final resource = skill.risorsaCostoPerLivello(i);
          final effects = skill.effettiEvoluzione(i);
          for (final effect in effects) {
            final roll = oculumResolveStructuredEffectRoll(
              effect,
              variables: {},
              spentResources: {resource: min},
              random: random,
            );
            expect(roll.value, greaterThan(0), reason: effect.id);
            if (effect.type == 'stato') {
              expect(oculumConditionDefinition(effect.appliedState), isNotNull);
              expect(effect.recipient, 'nemico');
              expect(effect.requiresHpDamage, isTrue);
              expect(effect.minimumNaturalD20, inInclusiveRange(13, 18));
              expect(roll.baseDuration, 1);
              expect(effects.first.type, 'danno');
              states.add(effect.appliedState);
            } else if (effect.type == 'costrutto') {
              expect(effect.target, skill.nome);
              expect(roll.baseDuration, greaterThan(0));
              constructs++;
            } else if (effect.mode == 'temporaneo' ||
                effect.mode == 'rigenerazione') {
              expect(roll.baseDuration, inInclusiveRange(1, 2));
            }
            if (effect.maximumTargets > 1) {
              expect(effect.minimumTargets, 1);
              expect(effect.maximumTargets, 2);
              expect(effect.damagePerTarget, isFalse);
              multi++;
            }
            if (effect.recipient == 'alleato') allies++;
            if (max > min) {
              expect(
                oculumResolveStructuredEffectRoll(
                  effect,
                  variables: {},
                  spentResources: {resource: max},
                  random: random,
                ).value,
                roll.value + max - min,
                reason: skill.nome,
              );
              variable++;
            }
          }
        }
      }
    }
    expect(states.length, greaterThanOrEqualTo(6));
    for (final metric in [constructs, multi, allies, variable]) {
      expect(metric, greaterThan(0));
    }
  });

  test('Open has a real, independent paid Skill and a source-bound bonus', () {
    for (final art in _all()) {
      expect(oculumArtHasDistinctThirdForms(art), isTrue);
      expect(art.openAttiva, isFalse);
      expect(art.openDescription, contains('Richiede livello 6.'));
      expect(art.openSkill, contains('Richiede livello 6.'));
      expect(art.openDescriptionEffects, isNotEmpty);
      expect(art.openSkillCooldown!.amount, 4);
      final payment = oculumParseAbilityCost(art.openSkill)!;
      expect(payment.minimum, greaterThan(0));
      expect(
        payment.resource,
        isIn(art.tipo == 'Martial Art' ? ['volonta', 'materia'] : ['oculum']),
      );
      final boost = art.openBuffEffects.singleWhere(
        (e) => e.target == 'monster_open_power',
      );
      final values = [
        for (final bonus in [0, int.parse(boost.valueExpression)])
          oculumResolveStructuredEffectRoll(
            art.openSkillEffects.first,
            variables: {'monster_open_bonus': bonus},
            random: Random(61),
          ).value,
      ];
      expect(values.first, greaterThan(0));
      expect(
        values.last - values.first,
        int.parse(boost.valueExpression),
        reason: art.nome,
      );
    }
  });

  test(
    'Lookup handles aliases, preserves old names and never shares mutable state',
    () {
      expect(oculumRiteArts(''), isEmpty);
      expect(oculumRiteArts('inesistente'), isEmpty);
      expect(oculumRiteArtByName('Berserk'), isNull);
      expect(oculumRiteElementOf('  '), isNull);
      for (final (alias, id) in [
        ('Buio', 'oscuro'),
        ('Ghiaccio', 'gelo'),
        ('Luna', 'lunare'),
        ('Luce', 'sacro'),
      ]) {
        expect(oculumRiteArts(alias).first.nome, oculumRiteArts(id).first.nome);
      }
      for (final art in _all()) {
        final raw = jsonEncode(art.toJson());
        final copy = CharacterArt.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
        expect(jsonEncode(copy.toJson()), raw, reason: art.nome);
        copy.skills.first.cooldownPerLivello.first.activate();
        copy.skills.last.effettiPerLivello.first.first.valueExpression = '999';
        art.skills.first.unlockRequirementsPerLevel.first['level'] = 99;
        art.skills.first.cooldownPerLivello.first.activate();
        art.openBuffEffects.clear();
        art.openSkillCooldown!.activate();
        art.integritaCorrente = 0;
        expect(
          jsonEncode(oculumRiteArtByName(art.nome)!.toJson()),
          raw,
          reason: art.nome,
        );
      }
    },
  );
}
