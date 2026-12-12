import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  testWidgets(
    'reopening creation as a character clears the old catalogue identity only',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      final sheet = state.schedePersonaggio[state.schedaCorrente];
      final id = sheet['id'];
      final tag = sheet['sheetTag'];
      sheet.addAll({
        'monsterBookSourceId': 'blade_skull',
        'monsterBookApprovalRequired': true,
        'monsterBookApproved': true,
        'monsterBookApprovedScope': 'old-monster-scope',
      });
      final customArt = CharacterArt(
        nome: 'Art personale conservata',
        tipo: 'Oculum Art',
        descrizione: 'Parametri personali',
        skills: [],
      );
      final customTrait = OculumTitle(
        nome: 'Tratto personale conservato',
        tipo: 'Tratto Razziale',
        ottenimento: 'Personalizzato',
        buff: '@Velo+2',
        puntoCieco: '',
        skill: '',
        richiede: '',
        chiaveSistema: 'custom_race_keep',
      );
      state.arti.add(customArt);
      state.trattiRazziali.add(customTrait);
      final customItem = InventoryItem(
        nome: 'Ricordo personale',
        peso: 0.3,
        quantita: 2,
        note: 'Da conservare',
      );
      state.inventario.add(customItem);
      state.tutorialGeneraMostro = false;
      probe.generateCreation();
      final raceId = state.tutorialRaceId;
      final allocation = Map<String, int>.from(state.tutorialSubtraitPoints);
      probe.creationDraft['wizardVersion'] = 2;

      expect(probe.applyCreation(), isTrue);
      final created = probe.snapshot();
      expect(created['tipoScheda'], 'Personaggio');
      for (final key in [
        'monsterBookSourceId',
        'monsterBookApprovalRequired',
        'monsterBookApproved',
        'monsterBookApprovedScope',
      ]) {
        expect(created.containsKey(key), isFalse, reason: key);
      }
      expect(created['id'], id);
      expect(created['sheetTag'], tag);
      expect(state.arti, contains(same(customArt)));
      expect(state.trattiRazziali, contains(same(customTrait)));
      expect(state.inventario, contains(same(customItem)));
      expect(
        (state.trattiRazziali as List<OculumTitle>).any(
          (trait) => trait.chiaveSistema == 'tutorial_race_$raceId',
        ),
        isTrue,
      );
      expect(created['tutorialSubtraitAllocation'], allocation);
      probe.load(created);
      expect(probe.snapshot().containsKey('monsterBookSourceId'), isFalse);
      expect(probe.snapshot()['id'], id);
      expect(probe.snapshot()['sheetTag'], tag);
      await closeFixture(tester, probe);
    },
  );

  testWidgets('catalogue monster creation keeps the selected source identity', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    state.tutorialGeneraMostro = true;
    state.tutorialMonsterPresetId = 'blade_skull';
    state.tutorialMonsterVariantId = 'blade_skull';
    state.tutorialSubtraitPoints
      ..clear()
      ..addAll({'forza': 3, 'riflessi': 3, 'concentrazione': 3});
    expect(probe.applyCreation(), isTrue);
    expect(probe.snapshot()['monsterBookSourceId'], 'blade_skull');
    await closeFixture(tester, probe);
  });

  testWidgets('free monster creation clears a previous catalogue identity', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    state.schedePersonaggio[state.schedaCorrente].addAll({
      'monsterBookSourceId': 'blade_skull',
      'monsterBookApprovalRequired': true,
      'monsterBookApproved': true,
    });
    state.tutorialGeneraMostro = true;
    state.tutorialMonsterPresetId = '';
    state.tutorialMonsterVariantId = '';
    state.tutorialSubtraitPoints
      ..clear()
      ..addAll({'forza': 3, 'riflessi': 3, 'concentrazione': 3});
    expect(probe.applyCreation(), isTrue);
    final created = probe.snapshot();
    expect(created.containsKey('monsterBookSourceId'), isFalse);
    expect(created.containsKey('monsterBookApprovalRequired'), isFalse);
    expect(created.containsKey('monsterBookApproved'), isFalse);
    await closeFixture(tester, probe);
  });
}
