import 'dart:convert';
import 'oculum_theme_effects_portrait_test.dart' show mountSheet;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  testWidgets(
    'Hybrid inherits one skill per origin and one passive through save and reroll',
    (tester) async {
      final (state, p) = await mountFight(tester);
      state.tutorialGeneraMostro = false;
      state.tutorialRaceId = 'elfo';
      state.tutorialLevelController.text = '5';
      state.tutorialSubtraitPoints
        ..clear()
        ..addAll({'forza': 3, 'riflessi': 3, 'concentrazione': 3});
      p.creationDraft['raceId'] = 'elfo';
      p.creationDraft['hybrid_elfo'] = {
        'partner': 'nano',
        'first': 0,
        'second': 2,
        'passive': 'nano',
      };
      expect(p.applyCreation(), true);
      OculumTitle trait() => state.trattiRazziali.singleWhere(
        (t) => t.chiaveSistema == 'tutorial_race_elfo',
      );
      expect(trait().skillExtra.map((e) => e.nome), [
        oculumFantasySkills('elfo')[0].nome,
        oculumFantasySkills('nano')[2].nome,
      ]);
      trait().skillExtra.first.nome = 'Fendente personale';
      trait().skillExtra.first.cooldown!.remaining = 2;
      trait().skillExtra.last.nome = 'Fiato personale';
      trait().skillExtra = trait().skillExtra.reversed.toList();
      expect(p.racialRollBonus('percezione'), 0);
      expect(p.racialRollBonus('resistenza'), 2);
      final sheet =
          jsonDecode(jsonEncode(p.snapshot())) as Map<String, dynamic>;
      expect(
        sheet['planarRuntime']['creationOrigin']['statSources']['race']['oculum'],
        2,
      );
      state.schedePersonaggio[0] = sheet;
      p.load(sheet);
      expect(p.racialRollBonus('resistenza'), 2);
      expect(state.tutorialRaceId, 'elfo');
      p.creationDraft['hybrid_elfo']['second'] = 4;
      expect(p.applyCreation(), true);
      expect(trait().skillExtra.first.nome, 'Fendente personale');
      expect(trait().skillExtra.first.cooldown!.remaining, 2);
      expect(trait().skillExtra.last.nome, oculumFantasySkills('nano')[4].nome);
      p.creationDraft.remove('hybrid_elfo');
      p.creationDraft['racialSkills_elfo'] = [5, 0];
      expect(p.applyCreation(), true);
      expect(trait().skillExtra.first.nome, 'Fendente personale');
      trait().skillExtra.first.nome = 'Modificata nella forma singola';
      p.creationDraft['hybrid_elfo'] = {
        'partner': 'nano',
        'first': 0,
        'second': 2,
        'passive': 'nano',
      };
      expect(p.applyCreation(), true);
      expect(trait().skillExtra.map((e) => e.nome), [
        'Modificata nella forma singola',
        'Fiato personale',
      ]);
      expect(trait().skillExtra.first.cooldown!.remaining, 2);
      p.creationDraft['hybrid_elfo'] = {
        'partner': 'elfo',
        'first': 0,
        'second': 0,
        'passive': 'elfo',
      };
      expect(p.applyCreation(), false);
      p.creationDraft['hybrid_elfo'] = {
        'partner': 'monster:blade_skull',
        'first': 3,
        'second': 0,
        'passive': 'wild',
      };
      expect(p.applyCreation(), true);
      expect(trait().skillExtra, hasLength(2));
      expect(trait().skillExtra.last.nome, startsWith('Eco di '));
      expect(p.racialRollBonus('sopravvivenza'), 2);
      expect(p.racialRollBonus('resistenza'), 0);
      await closeFixture(tester, p);
    },
  );

  test(
    'nine lineages, unique choices and effects, progression and legacy balance',
    () {
      expect(oculumFantasyRaces.length, 9);
      expect(
        oculumStarterRaces.map((r) => r.id).toSet().length,
        oculumStarterRaces.length,
      );
      final ids = <String>{};
      for (final race in oculumFantasyRaces) {
        final pool = oculumFantasySkills(race.id);
        expect(pool.map((e) => e.nome).toSet(), hasLength(6));
        expect(
          oculumCombatAbilityRole(
            pool[2].effects,
            explicitType: pool[2].combatRole,
          ),
          OculumCombatAbilityRole.defense,
        );
        expect(
          oculumCombatAbilityRole(
            pool[5].effects,
            explicitType: pool[5].combatRole,
          ),
          OculumCombatAbilityRole.support,
        );
        for (final skill in pool) {
          expect(ids.add(skill.effects.single.id), isTrue);
          expect(
            TitleExtraSkillEntry.fromJson(
              jsonDecode(jsonEncode(skill.toJson())),
            ).toJson(),
            skill.toJson(),
          );
        }
        for (final (diff, value) in [
          ('facile', 2),
          ('normale', 2),
          ('difficile', 1),
          ('oculum', 1),
        ]) {
          expect(
            oculumRaceBonuses(race, diff).values.reduce((a, b) => a + b),
            value,
          );
        }
        final p = oculumLineages[race.id]!;
        expect(oculumLineageBonuses(race.id, 4), {p.$2: 1});
        expect(oculumLineageBonuses(race.id, 5), {p.$2: 2});
        expect(oculumLineageBonuses(race.id, 10), {p.$2: 2, p.$3: 1});
      }
      for (final race in oculumStarterRaces.where(
        (r) => !oculumLineages.containsKey(r.id),
      )) {
        expect(oculumRaceBonuses(race, 'facile'), race.statBonuses);
        expect(oculumFantasySkills(race.id), isEmpty);
      }
    },
  );
  testWidgets(
    'Rito validates racial pair, preserves customized skills and rolls on repeat',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      state.tutorialGeneraMostro = false;
      state.tutorialRaceId = 'elfo';
      state.tutorialLevelController.text = '10';
      state.tutorialSubtraitPoints
        ..clear()
        ..addAll({'forza': 3, 'riflessi': 3, 'concentrazione': 3});
      probe.creationDraft['racialSkills_elfo'] = [1, 1, 77];
      expect(probe.applyCreation(), false);
      probe.creationDraft['racialSkills_elfo'] = [1, 4, 5];
      expect(probe.applyCreation(), false);
      probe.creationDraft['racialSkills_elfo'] = [1, 4];
      expect(probe.applyCreation(), true);
      OculumTitle trait() => state.trattiRazziali.singleWhere(
        (t) => t.chiaveSistema == 'tutorial_race_elfo',
      );
      expect(trait().skillExtra, hasLength(2));
      expect(probe.racialRollBonus('percezione'), 2);
      expect(probe.racialRollBonus('precisione'), 1);
      trait().skillExtra.first.nome = 'La mia difesa';
      trait().skillExtra.first.cooldown!.remaining = 2;
      final before = jsonEncode(trait().toJson());
      expect(probe.applyCreation(), true);
      expect(jsonEncode(trait().toJson()), before);
      expect(jsonEncode(probe.snapshot()), contains('La mia difesa'));
      trait().skillExtra.add(TitleExtraSkillEntry(nome: 'Tecnica personale'));
      probe.creationDraft['racialSkills_elfo'] = [1, 5];
      expect(probe.applyCreation(), true);
      expect(trait().skillExtra.first.nome, 'La mia difesa');
      expect(trait().skillExtra.first.cooldown!.remaining, 2);
      expect(trait().skillExtra.last.nome, 'Tecnica personale');
      expect(trait().skillExtra, hasLength(3));
      state.tutorialRaceId = 'nano';
      probe.creationDraft['racialSkills_nano'] = [1, 2];
      expect(probe.applyCreation(), true);
      state.tutorialRaceId = 'elfo';
      expect(probe.applyCreation(), true);
      expect(trait().skillExtra.first.nome, 'La mia difesa');
      await closeFixture(tester, probe);
    },
  );
  testWidgets('phone racial choice keeps two slots and separate Art choices', (
    tester,
  ) async {
    final state = await mountSheet(tester, const Size(390, 844));
    final probe = OculumPerformanceProbe(state);
    state.datiCaricati = false;
    final sheet = probe.snapshot()..['planarRuntime'] = <String, dynamic>{};
    state.schedePersonaggio
      ..clear()
      ..add(sheet);
    state.schedaCorrente = 0;
    probe.load(sheet);
    state.modalitaDesktop = false;
    state.tutorialRaceId = 'nano';
    probe.creationDraft['step'] = 4;
    probe.creationDraft['skills'] = ['a', 'b', 'c'];
    probe.showTutorial();
    await tester.pumpAndSettle();
    for (final i in [0, 5]) {
      final item = find.byKey(ValueKey('race_nano_$i'));
      await tester.ensureVisible(item);
      await tester.pumpAndSettle();
      await tester.tap(item);
      await tester.pumpAndSettle();
    }
    expect(probe.creationDraft['racialSkills_nano'], [0, 5]);
    expect(probe.creationDraft['skills'], ['a', 'b', 'c']);
    expect(
      tester
          .widget<CheckboxListTile>(find.byKey(const ValueKey('race_nano_2')))
          .onChanged,
      isNull,
    );
    Navigator.of(
      tester.element(find.byKey(const ValueKey('race_nano_2'))),
    ).pop();
    await tester.pumpAndSettle();
    await closeFixture(tester, probe);
  });
}
