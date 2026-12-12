import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

void main() {
  test('One independent dart per known element, including custom types', () {
    final ids = oculumDartElements(['Ghiaccio', 'gelo', 'Ambra', '', 'Chaos']);
    expect(ids, containsAll(['gelo', 'ambra', 'caos']));
    expect(ids, isNot(contains('sconosciuto')));
    expect(ids, isNot(contains('ghiaccio')));
    for (final id in ids) {
      final dart = oculumElementalDart(id);
      expect(dart.id, 'dardo_elementale_$id');
      expect(dart.forme, hasLength(3));
      for (final form in dart.forme) {
        expect(form.effettiStrutturati, hasLength(2));
        final state = form.effettiStrutturati.last;
        expect(
          oculumConditionDefinition(state.appliedState)?.polarity,
          OculumConditionPolarity.negative,
          reason: id,
        );
        expect(state.duration, '1d4');
        expect(state.requiresHpDamage, isTrue);
        expect(state.criticalOnly, isFalse);
        expect(form.effettiStrutturati.first.elementType, id);
      }
    }
  });

  test(
    'Every expense from 1 to 30 matches one band and adds its bonus once',
    () {
      final dart = oculumElementalDart('Fulmine');
      final art = ArtSkill.fromJson(oculumArtSkillFromCharacter(dart).toJson());
      final copy = oculumCharacterSkillFromArt(art);
      for (var spent = 1; spent <= 30; spent++) {
        final band = spent <= 3 ? 1 : (spent <= 6 ? 2 : 3);
        final form = dart.forme.singleWhere(
          (f) =>
              f.costoStrutturato!.minimum <= spent &&
              f.costoStrutturato!.maximum >= spent,
        );
        expect(form.aumentoMassimoOculumAttivo, isFalse);
        expect(art.aumentoMassimoOculumAttivo(band), isFalse);
        expect(copy.forme[band - 1].aumentoMassimoOculumAttivo, isFalse);
        expect(form.costoStrutturato!.isValid(), isTrue);
        expect(
          art.oculumMinimoPerLivello(band),
          form.costoStrutturato!.minimum,
        );
        expect(
          art.oculumMassimoPerLivello(band),
          form.costoStrutturato!.maximum,
        );
        final effects = art.effettiEvoluzione(band);
        final damage = effects.singleWhere((e) => e.type == 'danno');
        expect(damage.mode, 'prossima_azione');
        expect(
          oculumEvaluateStructuredEffectValue(
            damage,
            variables: const {},
            spentResources: {'oculum': spent},
          ),
          [spent, (spent * 3 / 2).ceil(), spent * 2][band - 1],
        );
        expect(effects.last.minimumNaturalD20, 21 - band);
        expect(effects.last.appliedState, 'elettrizzato');
      }
    },
  );

  test('Catalogue filters custom darts and saved copies retain overrides', () {
    final entry = oculumAbilityCatalogueEntries(
      dartElements: ['Ambra', 'ambra'],
      elementFilter: 'ambra',
    ).singleWhere((e) => e.id == 'dardo_elementale_ambra');
    expect(oculumCatalogueElement(entry), 'ambra');
    final copy = CharacterSkill.fromJson(
      jsonDecode(jsonEncode(entry.natural!.toJson())),
    );
    copy.forme.last.effettiStrutturati.last
      ..minimumNaturalD20 = 16
      ..appliedState = 'assordato'
      ..duration = '3';
    final saved = CharacterSkill.fromJson(
      jsonDecode(jsonEncode(copy.toJson())),
    );
    final state = saved.forme.last.effettiStrutturati.last;
    expect(state.minimumNaturalD20, 16);
    expect(state.duration, '3');
    expect(state.appliedState, 'assordato');
    expect(
      entry.natural!.forme.last.effettiStrutturati.last.minimumNaturalD20,
      18,
    );
    expect(saved.forme.last.costoStrutturato!.maximum, 30);
    expect(saved.forme.last.aumentoMassimoOculumAttivo, isFalse);
  });
}
