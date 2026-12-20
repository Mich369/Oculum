import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

OculumRitePath choice(OculumRiteFamily f) => OculumRitePath(
  family: f,
  element: 'vento',
  school: 1,
  secondary: 'cura',
  foreignSlot: 0,
  secondSchool: 2,
);

void prepare(dynamic state, OculumPerformanceProbe p) {
  state.tutorialGeneraMostro = false;
  state.tutorialLevelController.text = '1';
  state.tutorialGradeController.text = '0';
  state.tutorialExtraOcuController.text = '0';
  state.tutorialRaceId = 'mhunan';
  state.tutorialFateId = 'avventura';
  state.tutorialSubtraitPoints
    ..clear()
    ..addAll({'forza': 3, 'riflessi': 3, 'percezione': 3});
  p.riteOrigin('contatto_naturale', 'Erborista');
  p.creationDraft.addAll({
    'name': 'Tiro di prova',
    'step': 5,
    'wizardVersion': 2,
  });
}

void main() {
  test(
    'All 100 faces have the stated family and all starting paths are valid',
    () {
      final all = List.generate(100, (i) => oculumRiteFamilyForRoll(i + 1));
      expect(
        [
          for (final f in OculumRiteFamily.values)
            all.where((e) => e == f).length,
        ],
        [25, 16, 15, 10, 10, 10, 6, 5, 3],
      );
      for (final i in [0, -5, 101]) {
        expect(() => oculumRiteFamilyForRoll(i), throwsRangeError);
      }
      final r = Random(72);
      for (final b in oculumStarterBackgrounds) {
        for (final path in b.percorsi) {
          expect(oculumRiteElements, contains(oculumRiteAffinity(b.id, path)));
          final test = oculumRollRite(r, backgroundId: b.id, path: path);
          expect(test.art().skills.map((s) => s.nome).toSet(), hasLength(3));
        }
      }
      expect(oculumRiteAffinity('contatto_naturale', 'Erborista'), 'cura');
      expect(
        oculumRiteAffinity('artigiano_di_postea', 'Tecnico di innesti'),
        'tecnologia',
      );
      expect(
        oculumRiteAffinity('povero_citta', 'Corriere dei vicoli'),
        'vento',
      );
    },
  );
  test(
    'Catalog produces stable, separate Arts through JSON without duplicating effects',
    () {
      for (final f in OculumRiteFamily.values) {
        final path = choice(f);
        final a = path.art();
        final b = OculumRitePath.read(
          jsonDecode(jsonEncode(path.toJson())),
        )!.art();
        expect(b.toJson(), a.toJson(), reason: f.label);
        expect(b.riteKind, f.name);
        expect(b.skills, hasLength(3));
        b.skills.first.nome = 'Cambiato';
        expect(a.skills.first.nome, isNot('Cambiato'));
        expect(
          a.skills.every((s) => s.effettiEvoluzione(1).isNotEmpty),
          isTrue,
        );
        if (f == OculumRiteFamily.eyes) {
          expect(a.skills[0].nome, oculumRiteArts('cura')[2].skills[0].nome);
          expect(
            a.skills.skip(1).map((s) => s.nome),
            oculumRiteArts('vento')[1].skills.skip(1).map((s) => s.nome),
          );
        }
        if (f == OculumRiteFamily.martial) expect(a.tipo, 'Martial Art');
        if (f.isBook) {
          expect(a.riteGrimoire!.filled, 3);
          expect(
            a.riteGrimoire!.ownCapacity,
            f == OculumRiteFamily.tricked ? 3 : 6,
          );
          expect(CharacterArt.fromJson(a.toJson()).riteGrimoire!.filled, 3);
        }
      }
    },
  );
  test(
    'Rune generation supplies all seven sections once, with intensity II selectable immediately',
    () {
      final blocks = runeArtOfficialWords.map((w) => w.block).toSet();
      for (final element in oculumRiteElements) {
        for (var i = 0; i < 3; i++) {
          final a = OculumRitePath(
            family: OculumRiteFamily.rune,
            element: element,
            school: i,
          ).art();
          expect(a.runeQuickWordIds, hasLength(blocks.length));
          expect(a.runeQuickWordIds, contains('intensity_ii'));
          expect(a.runeQuickWordIds, isNot(contains('intensity_i')));
          expect(a.runeQuickWordIdsSlot2, a.runeQuickWordIds);
          expect(
            a.runeWordsKnown,
            containsAll([...a.runeQuickWordIds, 'intensity_i']),
          );
          expect(
            runeArtOfficialWords
                .where((w) => a.runeQuickWordIds.contains(w.id))
                .map((w) => w.block)
                .toSet(),
            blocks,
          );
        }
      }
    },
  );
  test('Old or malformed data never invents a fresh roll', () {
    final good = choice(OculumRiteFamily.eyes).toJson();
    for (final raw in [
      null,
      true,
      {'element': 'acqua'},
      {...good, 'secondary': 'vento'},
      {...good, 'school': 3},
      {...good, 'slot': -1},
      {...good, 'school': '2'},
      {...good, 'version': 9},
      {...good, 'element': 'altro'},
      {...good, 'family': 'boh'},
    ]) {
      expect(OculumRitePath.read(raw), isNull);
    }
  });
  for (final f in OculumRiteFamily.values) {
    testWidgets(
      '${f.label} starts ready, survives a real save and cannot reset cooldowns',
      (tester) async {
        final (state, p) = await mountFight(tester);
        prepare(state, p);
        p.chooseRite(choice(f));
        expect(p.creationPool().length, greaterThanOrEqualTo(15));
        expect(
          p.creationDraft['skills'],
          choice(f).art().skills.map((s) => s.nome),
        );
        final bonus = state.tutorialMartialBonus as int;
        final stored =
            jsonDecode(jsonEncode(p.snapshot())) as Map<String, dynamic>;
        p.load(stored);
        expect(p.currentRite?.family, f);
        expect(state.tutorialMartialBonus, bonus);
        prepare(state, p);
        expect(p.applyCreation(), isTrue, reason: '${state.risultato}');
        final arts = state.arti as List<CharacterArt>;
        final a = arts.first;
        expect(a.riteKind, f.name);
        expect(
          a.skills.map((s) => s.nome),
          choice(f).art().skills.map((s) => s.nome),
        );
        if (f == OculumRiteFamily.defiled) {
          expect(a.skills.every((s) => s.evo5.isNotEmpty), isTrue);
        }
        if (f.isBook) {
          expect(a.riteGrimoire!.filled, 3);
          expect(a.openName, isEmpty);
        }
        if (f == OculumRiteFamily.martial) {
          expect(state.oculumController.text, '0');
          expect(bonus, inInclusiveRange(3, 12));
        }
        a.skills.first.cooldownPerLivello.first.amount = 8;
        final prior = a.toJson();
        p.load(jsonDecode(jsonEncode(p.snapshot())) as Map<String, dynamic>);
        expect(arts.first.toJson(), prior);
        prepare(state, p);
        expect(p.applyCreation(), isTrue, reason: '${state.risultato}');
        expect(arts.first.toJson(), prior);
        expect(arts, hasLength(3));
        await closeFixture(tester, p);
      },
    );
  }
  testWidgets(
    'A selected background follows explicit suggestions, never overwriting a manual path',
    (tester) async {
      final (state, p) = await mountFight(tester);
      prepare(state, p);
      p.riteSuggestion();
      expect(p.currentRite!.element, 'cura');
      p.riteOrigin('povero_citta', 'Corriere dei vicoli');
      expect(p.currentRite!.element, 'vento');
      p.chooseRite(choice(OculumRiteFamily.eyes));
      p.riteOrigin('contatto_naturale', 'Erborista');
      expect(p.currentRite!.element, 'vento');
      p.creationDraft['skills'] = ['Sostituita'];
      expect(p.applyCreation(), isFalse);
      p.creationDraft['ritePath'] = {'bad': true};
      expect(p.applyCreation(), isFalse);
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'Compact Rito changes family, both eyes and slot without losing the draft',
    (tester) async {
      final (state, p) = await mountFight(tester);
      prepare(state, p);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      p.showTutorial();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 380));
      Future<void> select<T extends Object>(String k, T v) async {
        final field = find.byKey(ValueKey('rite-$k'));
        expect(field, findsOneWidget);
        tester.widget<DropdownButtonFormField<T>>(field).onChanged!(v);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 380));
        expect(tester.takeException(), isNull);
      }

      await select('family-classic', 'eyes');
      await select('element-cura', 'natura');
      await select('second-element-vento', 'cura');
      await select('slot-2', 0);
      expect(p.currentRite!.foreignSlot, 0);
      expect(p.currentRite!.secondary, 'cura');
      await select('family-eyes', 'martial');
      expect(p.currentRite!.martial, isTrue);
      final bonus = state.tutorialMartialBonus;
      await select('school-0', 2);
      expect(state.tutorialMartialBonus, bonus);
      await select('family-martial', 'rune');
      await select('family-rune', 'defiled');
      await select('family-defiled', 'tricked');
      await select('family-tricked', 'classic');
      expect(p.currentRite, isNull);
      expect(p.creationDraft['skills'], isEmpty);
      Navigator.of(
        tester.element(find.byKey(const ValueKey('creation_completion'))),
      ).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 380));
      await closeFixture(tester, p);
    },
  );
}
