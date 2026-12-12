import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

const _waterSkills = ['Getto Distruttivo', 'Raggio Segugio', 'Bolla Magica'];

void _prepareNeris(dynamic state, OculumPerformanceProbe probe) {
  state.tutorialGeneraMostro = false;
  state.tutorialLevelController.text = '1';
  state.tutorialGradeController.text = '0';
  state.tutorialExtraOcuController.text = '1';
  state.tutorialRaceId = 'mhunan';
  state.tutorialFateId = 'avventura';
  state.tutorialBackgroundId = 'povero_citta';
  state.tutorialArtName = oculumStarterWaterArt().nome;
  state.tutorialSubtraitPoints
    ..clear()
    ..addAll({'forza': 3, 'riflessi': 3, 'percezione': 3});
  probe.creationDraft.addAll({
    'wizardVersion': 2,
    'name': 'Neris',
    'element': 'acqua',
    'skills': _waterSkills,
  });
}

void _prepareBookPreset(
  dynamic state,
  OculumPerformanceProbe probe,
  String id,
) {
  // The legacy preset path also accepts creatures with fewer than three skills.
  probe.creationDraft.remove('wizardVersion');
  state.tutorialGeneraMostro = true;
  state.tutorialMonsterPresetId = id;
  state.tutorialMonsterVariantId = id;
  state.tutorialSubtraitPoints
    ..clear()
    ..addAll({'forza': 3, 'riflessi': 3, 'percezione': 3});
}

void main() {
  testWidgets(
    'the three chosen skills use Art 1 with a full core immediately',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      _prepareNeris(state, probe);
      final arts = state.arti as List<CharacterArt>;
      expect(arts.first.nome, 'Prima Art');
      final integrity = state.artIntegrityListenable(0);
      expect(probe.applyCreation(), isTrue);
      expect(arts.map((art) => art.nome), [
        'Oculum Art Acquatica',
        'Seconda Art',
        'Terza Art',
      ]);
      expect(arts.first.skills.map((skill) => skill.nome), _waterSkills);
      expect(arts.first.integritaCorrente, 120);
      expect(integrity.value, 120);
      expect(state.artActivationAvailable(0), isTrue);
      expect(arts.skip(1).every((art) => !art.sbloccata), isTrue);

      final saved =
          jsonDecode(jsonEncode(probe.snapshot())) as Map<String, dynamic>;
      final beforeReload = arts.first.toJson();
      probe.load(saved);
      expect(arts.first.toJson(), beforeReload);
      _prepareNeris(state, probe);
      expect(probe.applyCreation(), isTrue);
      expect(arts, hasLength(3));
      expect(arts.first.integritaCorrente, 120);
      expect(integrity.value, 120);
      await closeFixture(tester, probe);
    },
  );

  testWidgets(
    'confirming the same Rito after spending one point keeps 119/120',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      _prepareNeris(state, probe);
      expect(probe.applyCreation(), isTrue);
      final arts = state.arti as List<CharacterArt>;
      final first = arts.first;
      expect(first.integritaCorrente, 120);
      first.integritaCorrente--;
      state.notifyArtIntegrityChanged(0);
      final spent = first.toJson();
      expect(probe.applyCreation(), isTrue);
      expect(arts, hasLength(3));
      expect(arts.first, same(first));
      expect(arts.first.toJson(), spent);
      expect(state.artIntegrityListenable(0).value, 119);
      await closeFixture(tester, probe);
    },
  );

  testWidgets('a renamed and moved Art follows its Rito choices after reload', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    _prepareNeris(state, probe);
    expect(probe.applyCreation(), isTrue);
    final arts = state.arti as List<CharacterArt>;
    final first = arts.removeAt(0);
    first.nome = 'Marea di Neris';
    first.skills.first.nome = 'Getto del faro';
    first.integritaCorrente = 119;
    first.openSkillCooldown = OculumAbilityCooldown(amount: 5, remaining: 2);
    arts.add(first);
    final saved =
        jsonDecode(jsonEncode(probe.snapshot())) as Map<String, dynamic>;
    state.schedePersonaggio[state.schedaCorrente] = saved;
    probe.load(saved);
    final restored = arts.last;
    expect(restored.starterArtChoice, isNotEmpty);
    final before = restored.toJson();
    _prepareNeris(state, probe);
    expect(probe.applyCreation(), isTrue);
    expect(arts, hasLength(3));
    expect(arts.last, same(restored));
    expect(arts.last.toJson(), before);
    expect(restored.integritaCorrente, 119);
    expect(restored.openSkillCooldown!.remaining, 2);
    expect(restored.skills.first.nome, 'Getto del faro');
    await closeFixture(tester, probe);
  });

  testWidgets(
    'a moved starter retains cooldowns and edits through legacy JSON',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      _prepareNeris(state, probe);
      expect(probe.applyCreation(), isTrue);
      final arts = state.arti as List<CharacterArt>;
      final first = arts.first;
      first.integritaCorrente = 119;
      first.openBuff = 'Bonus personale';
      first.openSkillCooldown = OculumAbilityCooldown(amount: 5, remaining: 2);
      final skill = first.skills.first;
      skill.evo1 = 'Forma personale';
      skill.impostaLimitiOculumPerLivello(1, minimo: 2, massimo: 7);
      skill.cooldownPerLivello.first.amount = 4;
      expect(skill.cooldownPerLivello.first.activate(), isTrue);
      arts.add(arts.removeAt(0));
      final saved =
          jsonDecode(jsonEncode(probe.snapshot())) as Map<String, dynamic>;
      final origin = saved['planarRuntime']['creationOrigin'] as Map;
      final signature = origin['starterArtSignature'];
      origin.remove('starterArtChoice');
      (saved['arti'] as List).last.remove('starterArtChoice');
      state.schedePersonaggio[state.schedaCorrente] = saved;
      probe.load(saved);
      final restored = arts.last;
      expect(restored.starterArtChoice, isEmpty);
      state.livelloController.text = '2';
      expect(
        oculumArtMaximumValue(
          level: int.parse(state.livelloController.text),
          grade: 0,
        ),
        140,
      );
      final before = restored.toJson();
      _prepareNeris(state, probe);
      for (var i = 0; i < 2; i++) {
        expect(probe.applyCreation(), isTrue);
        expect(arts, hasLength(3));
        expect(arts.last, same(restored));
        expect(arts.last.toJson()..remove('starterArtChoice'), before);
        expect(state.artIntegrityListenable(2).value, 119);
        expect(arts.last.openSkillCooldown!.remaining, 2);
        expect(arts.last.skills.first.cooldownPerLivello.first.remaining, 4);
        expect(arts.last.skills.first.oculumMassimoPerLivello(1), 7);
        final receipt = probe.snapshot()['planarRuntime']['creationOrigin'];
        expect(receipt['starterArtIndex'], 2);
        expect(receipt['starterArtSignature'], signature);
      }
      restored.skills.first.nome = 'Getto del faro';
      expect(probe.applyCreation(), isTrue);
      expect(arts, hasLength(3));
      expect(arts.last, same(restored));
      expect(arts.last.openSkillCooldown!.remaining, 2);
      await closeFixture(tester, probe);
    },
  );

  testWidgets('returning to a used choice after a different skill reuses it', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    _prepareNeris(state, probe);
    expect(probe.applyCreation(), isTrue);
    final arts = state.arti as List<CharacterArt>;
    final original = arts.first;
    original.integritaCorrente = 119;
    original.openSkillCooldown = OculumAbilityCooldown(amount: 5, remaining: 2);
    final spent = original.toJson();
    final otherSkills = [
      ..._waterSkills.take(2),
      oculumElementalDart('acqua').nome,
    ];
    probe.creationDraft['skills'] = otherSkills;
    expect(probe.applyCreation(), isTrue);
    expect(arts, hasLength(4));
    final other = arts.last;
    expect(other.skills.last.nome, otherSkills.last);
    for (final selected in [_waterSkills, otherSkills, _waterSkills]) {
      probe.creationDraft['skills'] = selected;
      expect(probe.applyCreation(), isTrue);
      expect(arts, hasLength(4));
      expect(arts.first, same(original));
      expect(arts.first.toJson(), spent);
      expect(arts.last, same(other));
    }
    await closeFixture(tester, probe);
  });

  testWidgets(
    'a pre-index starter appended after the three slots is retained',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      _prepareNeris(state, probe);
      final placeholder = (state.arti.first as CharacterArt).toJson();
      expect(probe.applyCreation(), isTrue);
      final saved =
          jsonDecode(jsonEncode(probe.snapshot())) as Map<String, dynamic>;
      final origin = saved['planarRuntime']['creationOrigin'] as Map;
      origin.remove('starterArtChoice');
      origin.remove('starterArtIndex');
      origin.remove('starterArtSignature');
      final slots = saved['arti'] as List;
      final water = slots.first as Map<String, dynamic>;
      water.remove('starterArtChoice');
      final edited = CharacterArt.fromJson(water)
        ..nome = 'Marea antica'
        ..integritaCorrente = 119
        ..openSkillCooldown = OculumAbilityCooldown(amount: 5, remaining: 2);
      edited.skills.first.nome = 'Getto del faro';
      slots[0] = placeholder;
      slots.add(edited.toJson());
      state.schedePersonaggio[state.schedaCorrente] = saved;
      probe.load(saved);
      final arts = state.arti as List<CharacterArt>;
      final old = arts.last;
      _prepareNeris(state, probe);
      expect(probe.applyCreation(), isTrue);
      expect(arts, hasLength(4));
      expect(arts.first.nome, 'Prima Art');
      expect(arts.last, same(old));
      expect(old.integritaCorrente, 119);
      expect(old.openSkillCooldown!.remaining, 2);
      expect(old.starterArtChoice, isNotEmpty);
      await closeFixture(tester, probe);
    },
  );

  for (final renameAll in [true, false]) {
    testWidgets(
      'legacy profile restores a renamed Art (all skills: $renameAll)',
      (tester) async {
        final (state, probe) = await mountFight(tester);
        _prepareNeris(state, probe);
        expect(probe.applyCreation(), isTrue);
        final saved =
            jsonDecode(jsonEncode(probe.snapshot())) as Map<String, dynamic>;
        final origin = saved['planarRuntime']['creationOrigin'] as Map;
        final legacy = (saved['arti'] as List).first as Map<String, dynamic>;
        legacy.remove('starterArtChoice');
        origin.remove('starterArtChoice');
        origin['starterArtSignature'] = oculumRealtimeSheetContentSignature(
          legacy,
        );
        final edited = CharacterArt.fromJson(legacy)
          ..nome = 'Marea di Neris'
          ..integritaCorrente = 119
          ..openSkillCooldown = OculumAbilityCooldown(amount: 5, remaining: 2);
        if (renameAll) {
          for (final (i, skill) in edited.skills.indexed) {
            skill.nome = 'Onda ${i + 1}';
          }
        } else {
          edited.tipo = 'Art personale';
          edited.skills.first.nome = 'Getto del faro';
        }
        saved['arti'][0] = edited.toJson();
        state.schedePersonaggio[state.schedaCorrente] = saved;
        probe.load(saved);
        final arts = state.arti as List<CharacterArt>;
        final original = arts.first;
        final before = original.toJson();
        _prepareNeris(state, probe);
        expect(probe.applyCreation(), isTrue);
        expect(arts, hasLength(3));
        expect(arts.first, same(original));
        expect(arts.first.toJson()..remove('starterArtChoice'), before);
        expect(arts.first.starterArtChoice, isNotEmpty);
        expect(arts.first.openSkillCooldown!.remaining, 2);
        expect(arts.first.integritaCorrente, 119);
        expect(state.artIntegrityListenable(0).value, 119);
        await closeFixture(tester, probe);
      },
    );
  }

  testWidgets('legacy receipt does not suppress a different Skill selection', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    _prepareNeris(state, probe);
    expect(probe.applyCreation(), isTrue);
    final saved =
        jsonDecode(jsonEncode(probe.snapshot())) as Map<String, dynamic>;
    final origin = saved['planarRuntime']['creationOrigin'] as Map;
    final legacy = (saved['arti'] as List).first as Map<String, dynamic>;
    legacy.remove('starterArtChoice');
    origin.remove('starterArtChoice');
    origin['starterArtSignature'] = oculumRealtimeSheetContentSignature(legacy);
    legacy['integritaCorrente'] = 119;
    legacy['nome'] = 'Marea di Neris';
    state.schedePersonaggio[state.schedaCorrente] = saved;
    probe.load(saved);
    final arts = state.arti as List<CharacterArt>;
    final before = arts.first.toJson();
    _prepareNeris(state, probe);
    final dart = oculumElementalDart('acqua').nome;
    probe.creationDraft['skills'] = [..._waterSkills.take(2), dart];
    expect(probe.applyCreation(), isTrue);
    expect(arts, hasLength(4));
    expect(arts.first.toJson()..remove('starterArtChoice'), before);
    expect(arts.last.skills.last.nome, dart);
    _prepareNeris(state, probe);
    expect(probe.applyCreation(), isTrue);
    expect(arts, hasLength(4));
    expect(arts.first.integritaCorrente, 119);
    expect(arts.first.nome, 'Marea di Neris');
    await closeFixture(tester, probe);
  });

  testWidgets(
    'a different skill applies to a pristine starter in the same slot',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      _prepareNeris(state, probe);
      expect(probe.applyCreation(), isTrue);
      final arts = state.arti as List<CharacterArt>;
      final original = arts.first;
      final dart = oculumElementalDart('acqua').nome;
      probe.creationDraft['skills'] = [..._waterSkills.take(2), dart];
      expect(probe.applyCreation(), isTrue);
      expect(arts, hasLength(3));
      expect(arts.first, isNot(same(original)));
      expect(arts.first.skills.map((skill) => skill.nome), [
        ..._waterSkills.take(2),
        dart,
      ]);
      await closeFixture(tester, probe);
    },
  );

  testWidgets('personal edits and same-name Arts survive character creation', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    _prepareNeris(state, probe);
    final arts = state.arti as List<CharacterArt>;
    final customFirst = arts.first;
    customFirst.skills.first.evo1 = 'Forma personale';
    final namesake = oculumStarterWaterArt()
      ..integritaCorrente = 0
      ..openBuff = 'Bonus personale';
    arts.add(namesake);
    final before = jsonEncode(arts.map((art) => art.toJson()).toList());
    expect(probe.applyCreation(), isTrue);
    expect(arts.first, same(customFirst));
    expect(arts[3], same(namesake));
    expect(
      jsonEncode(arts.take(4).map((art) => art.toJson()).toList()),
      before,
    );
    expect(arts.last.integritaCorrente, 120);
    expect(state.artIntegrityListenable(4).value, 120);
    expect(probe.applyCreation(), isTrue);
    expect(arts, hasLength(5));
    expect(namesake.integritaCorrente, 0);
    await closeFixture(tester, probe);
  });

  for (final field in ['evo1', 'openBuff']) {
    testWidgets('a monster keeps Prima Art with only $field edited', (
      tester,
    ) async {
      final (state, probe) = await mountFight(tester);
      final arts = state.arti as List<CharacterArt>;
      final first = arts.first;
      if (field == 'evo1') {
        first.skills.first.evo1 = 'Una sola forma personalizzata';
      } else {
        first.openBuff = 'Bonus personale';
      }
      final before = first.toJson();
      _prepareBookPreset(state, probe, 'ventus');
      expect(probe.applyCreation(), isTrue);
      expect(arts, hasLength(4));
      expect(arts.first, same(first));
      expect(first.toJson(), before);
      expect(arts.last.tipo, 'Art Mostro');

      _prepareNeris(state, probe);
      expect(probe.applyCreation(), isTrue);
      expect(arts, hasLength(4));
      expect(arts.last.nome, 'Oculum Art Acquatica');
      expect(arts.first.toJson(), before);
      await closeFixture(tester, probe);
    });
  }

  for (final monster in ['nuvi', 'ventus']) {
    testWidgets('Art 1 stays in place through Neris, $monster and Neris', (
      tester,
    ) async {
      final (state, probe) = await mountFight(tester);
      final arts = state.arti as List<CharacterArt>;
      _prepareNeris(state, probe);
      expect(probe.applyCreation(), isTrue);
      final second = arts[1];
      final third = arts[2];
      _prepareBookPreset(state, probe, monster);
      expect(probe.applyCreation(), isTrue);
      expect(arts, hasLength(3));
      expect(arts[1], same(second));
      expect(arts[2], same(third));
      expect(arts.first.sbloccata, isTrue);
      if (monster == 'nuvi') {
        expect(arts.first.nome, 'Prima Art');
      } else {
        expect(arts.first.tipo, 'Art Mostro');
      }
      expect(arts.first.integritaCorrente, greaterThan(0));
      expect(
        state.artIntegrityListenable(0).value,
        arts.first.integritaCorrente,
      );

      final saved =
          jsonDecode(jsonEncode(probe.snapshot())) as Map<String, dynamic>;
      state.schedePersonaggio[state.schedaCorrente] = saved;
      probe.load(saved);
      _prepareNeris(state, probe);
      expect(probe.applyCreation(), isTrue);
      expect(arts.map((art) => art.nome), [
        'Oculum Art Acquatica',
        'Seconda Art',
        'Terza Art',
      ]);
      expect(arts.first.integritaCorrente, 120);
      expect(state.artIntegrityListenable(0).value, 120);
      await closeFixture(tester, probe);
    });
  }
}
