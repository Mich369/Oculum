import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

const _bonuses = {'facile': 5, 'normale': 4, 'difficile': 3, 'oculum': 2};

void _prepare(dynamic state) {
  state.tutorialGeneraMostro = false;
  state.tutorialRaceId = 'marino';
  state.tutorialFateId = 'avventura';
  state.tutorialArtName = oculumStarterWaterArt().nome;
  state.tutorialSubtraitPoints
    ..clear()
    ..addAll({'forza': 3, 'riflessi': 3, 'concentrazione': 3});
}

List<int> _stats(dynamic state) => [
  int.parse(state.resilienzaController.text),
  int.parse(state.volontaController.text),
  int.parse(state.materiaController.text),
  int.parse(state.oculumController.text),
];

List<OculumTitle> _origins(dynamic state) => (state.titoli as List<OculumTitle>)
    .where((title) => title.chiaveSistema.startsWith('tutorial_background_'))
    .toList();

void main() {
  test('every authored origin has three paths and one difficulty bonus', () {
    final authored = oculumStarterBackgrounds.where((b) => !b.conMaster);
    expect(authored.length, greaterThanOrEqualTo(29));
    expect(oculumStarterBackgrounds.map((b) => b.id).toSet().length,
        oculumStarterBackgrounds.length);
    for (final origin in authored) {
      expect(origin.percorsi.toSet(), hasLength(3), reason: origin.id);
      expect(origin.percorsi, everyElement(isNotEmpty));
      expect(origin.luogo, isNotEmpty);
      expect(origin.puntoCieco, isNotEmpty);
      expect(origin.statBonuses.values, everyElement(0), reason: origin.id);
      for (final entry in _bonuses.entries) {
        expect(oculumStarterBackgroundBonus(origin, entry.key), entry.value);
      }
    }
  });

  testWidgets('historical and new backgrounds replace each other without stacking',
      (tester) async {
    final (state, probe) = await mountFight(tester);
    _prepare(state);
    for (final id in [
      'contatto_naturale', 'povero_citta', 'benestante', 'umano_postea',
      'bocciolo_angelico', 'nobile_decaduto',
    ]) {
      state.tutorialBackgroundId = id;
      for (final entry in _bonuses.entries) {
        state.tutorialDifficultyId = entry.key;
        expect(probe.applyCreation(), isTrue, reason: '$id ${entry.key}');
        final b = entry.value;
        // Base 3/2/1/1, Marino +1 MAT, Avventura +1 OCU.
        expect(_stats(state), [3 + b, 2 + b, 2 + b, 2 + b]);
        final origin = probe.snapshot()['planarRuntime']['creationOrigin'];
        expect(origin['backgroundId'], id);
        expect(origin['difficultyId'], entry.key);
        final sources = origin['statSources'];
        expect(sources['background'], {
          'resilienza': b, 'volonta': b, 'materia': b, 'oculum': b,
        });
        expect(sources['fate']['oculum'], 1);
        expect(sources['race']['materia'], 1);
        expect(_origins(state).single.chiaveSistema, 'tutorial_background_$id');
      }
    }
    state.tutorialBackgroundId = 'crea_master';
    expect(probe.applyCreation(), isTrue);
    expect(_stats(state), [3, 2, 2, 2]);
    expect(_origins(state).single.nome, 'Crea con il Master');
    expect(probe.creationDraft.containsKey('backgroundPath'), isFalse);
    await closeFixture(tester, probe);
  });

  testWidgets('one selected path and the original funds survive JSON and spending',
      (tester) async {
    final (state, probe) = await mountFight(tester);
    _prepare(state);
    state.obserController.text = '100';
    state.tutorialBackgroundId = 'benestante';
    state.tutorialDifficultyId = 'difficile';
    probe.creationDraft.addAll({
      'backgroundId': 'benestante',
      'backgroundPath': 'Mecenate',
    });
    expect(probe.applyCreation(), isTrue);
    final initial = int.parse(state.obserController.text);
    expect(initial, inInclusiveRange(121, 170));
    expect(probe.applyCreation(), isTrue);
    expect(state.obserController.text, '$initial');
    state.obserController.text = '7';
    final sheet = jsonDecode(jsonEncode(probe.snapshot())) as Map<String, dynamic>;
    expect(sheet['background'], contains('Mecenate'));
    expect(sheet['background'], contains('Lost Town alta'));
    expect(sheet['background'], contains('Non puoi mentire.'));
    expect(sheet['background'], contains('+3 a Resilienza'));
    state.tutorialBackgroundId = 'crea_master';
    state.tutorialDifficultyId = 'facile';
    state.schedePersonaggio[state.schedaCorrente] = sheet;
    probe.load(sheet);
    expect(state.tutorialBackgroundId, 'benestante');
    expect(state.tutorialDifficultyId, 'difficile');
    expect(probe.creationDraft['backgroundPath'], 'Mecenate');
    final title = _origins(state).single;
    expect(title.nome, 'Erede delle Torri · Mecenate');
    expect(title.sempreVisibile, isTrue);
    expect(title.equipaggiato, isTrue);
    expect(title.buff, contains('+1 Sopravvivenza'));
    expect(probe.applyCreation(), isTrue);
    expect(state.obserController.text, '7');
    state.tutorialBackgroundId = 'povero_citta';
    expect(probe.applyCreation(), isTrue);
    expect(state.obserController.text, '7');
    expect(probe.creationDraft['backgroundPath'], 'Rigattiere');
    expect(state.backgroundController.text, isNot(contains('Mecenate')));
    await closeFixture(tester, probe);
  });

  testWidgets('old sheet keeps its own values and cannot receive starting money twice',
      (tester) async {
    final (state, probe) = await mountFight(tester);
    _prepare(state);
    state.tutorialBackgroundId = 'povero_citta';
    state.obserController.text = '0';
    expect(probe.applyCreation(), isTrue);
    expect(int.parse(state.obserController.text), inInclusiveRange(1, 4));
    final old = probe.snapshot()
      ..['planarRuntime'] = <String, dynamic>{}
      ..['background'] = 'Testo personale'
      ..['resilienza'] = '17'
      ..['obser'] = '0';
    state.schedePersonaggio[state.schedaCorrente] = old;
    probe.load(old);
    expect(state.backgroundController.text, 'Testo personale');
    expect(state.resilienzaController.text, '17');
    expect(state.obserController.text, '0');
    state.tutorialBackgroundId = 'benestante';
    expect(probe.applyCreation(), isTrue);
    expect(state.obserController.text, '0');
    await closeFixture(tester, probe);
  });

  testWidgets('Martial Art transfers all OCU once and monsters skip the origin',
      (tester) async {
    final (state, probe) = await mountFight(tester);
    _prepare(state);
    state.tutorialArtName = 'Zanna del Drago';
    state.tutorialDifficultyId = 'normale';
    state.tutorialBackgroundId = 'umano_postea';
    expect(probe.applyCreation(), isTrue);
    expect(_stats(state), [9, 8, 8, 0]);
    expect(probe.applyCreation(), isTrue);
    expect(_stats(state), [9, 8, 8, 0]);
    state.tutorialGeneraMostro = true;
    state.tutorialMonsterPresetId = 'blade_skull';
    state.tutorialMonsterVariantId = 'blade_skull';
    expect(probe.applyCreation(), isTrue);
    final monster = _stats(state);
    expect(_origins(state), isEmpty);
    expect(probe.snapshot()['planarRuntime'].containsKey('creationOrigin'), isFalse);
    state.tutorialDifficultyId = 'facile';
    state.tutorialBackgroundId = 'benestante';
    expect(probe.applyCreation(), isTrue);
    expect(_stats(state), monster);
    await closeFixture(tester, probe);
  });

  testWidgets('Rito separates base totals from active bonuses in both languages',
      (tester) async {
    final (state, probe) = await mountFight(tester);
    _prepare(state);
    state.tutorialBackgroundId = 'povero_citta';
    state.tutorialDifficultyId = 'normale';
    state.tutorialRaceId = 'mhunan';
    state.tutorialLevelController.text = '1';
    state.tutorialExtraOcuController.text = '1';
    probe.creationDraft['step'] = 6;
    final before = _stats(state);
    for (final english in [false, true]) {
      state.linguaInglese = english;
      probe.showTutorial();
      await tester.pumpAndSettle();
      final label = english ? 'Base total' : 'Totale base';
      final summary = find.textContaining('$label · 7 / 6 / 6 / 7');
      expect(summary, findsOneWidget);
      final text = tester.widget<Text>(summary).data!;
      expect(text, contains(english ? 'visible title' : 'Titolo visibile'));
      expect(text, contains(english ? 'threshold skill' : 'Skill di soglia'));
      expect(text, contains(english ? 'first reaches 6' : 'raggiunge 6'));
      expect(_stats(state), before);
      Navigator.of(tester.element(summary)).pop();
      await tester.pumpAndSettle();
    }
    await closeFixture(tester, probe);
  });

  testWidgets('Rito path selector updates the visible title and draft', (tester) async {
    final (state, probe) = await mountFight(tester);
    state.tutorialBackgroundId = 'benestante';
    probe.creationDraft['step'] = 4;
    probe.showTutorial();
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('tutorial_background_path_benestante'));
    await tester.ensureVisible(field);
    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mecenate').last);
    await tester.pumpAndSettle();
    expect(probe.creationDraft['backgroundPath'], 'Mecenate');
    expect(find.textContaining('Erede delle Torri · Mecenate'), findsOneWidget);
    expect(find.textContaining('Punto cieco · Non puoi mentire.'), findsOneWidget);
    Navigator.of(tester.element(field)).pop();
    await tester.pumpAndSettle();
    await closeFixture(tester, probe);
  });
}
