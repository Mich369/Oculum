import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/pages/oculum_dungeon/monster_book.dart';

import 'oculum_theme_effects_portrait_test.dart' as fixtures;

const _lookout = 'affogato_vedetta_dei_canali';
void _only(MonsterBookEntry creature) {
  configureMonsterBookEntries(
    customEntries: [creature],
    removedIds: defaultMonsterBookEntries
        .where((m) => m.id != creature.id)
        .map((m) => m.id),
  );
}

void main() {
  tearDown(resetMonsterBookEntries);
  test(
    'Il catalogo conserva ordine, sblocco e copie modificabili separate',
    () {
      final source = monsterBookEntryById(_lookout)!;
      _only(source);
      List<OculumCatalogueEntry> moves() => oculumAbilityCatalogueEntries(
        includeAdditionalMonsterArts: true,
        includeMasterPassives: true,
      ).where((row) => row.id.startsWith('$_lookout:')).toList();
      final rows = moves();
      expect(rows.map((row) => row.id.split(':').last), [
        '1',
        '4',
        '7',
        '0',
        '2',
        '5',
        '8',
        '3',
        '6',
        '9',
        '10',
        '11',
        '12',
      ]);
      final authored = rows.firstWhere((r) => r.id == '$_lookout:0');
      expect(authored.art.nome, 'Canalstryke');
      expect(
        [
          for (var i = 1; i <= 3; i++)
            oculumCatalogueRequiredLevel(authored, i),
        ],
        [2, 5, 8],
      );
      final opening = rows.firstWhere((r) => r.id == '$_lookout:10');
      expect(
        [for (var i = 1; i <= 3; i++) oculumCatalogueRequiredLevel(opening, i)],
        [15, 18, 21],
      );
      final natural = opening.natural!.forme.first;
      final naturalEffect = natural.effettiStrutturati.first;
      final original = naturalEffect.valueExpression;
      final artEffect = opening.art.effettiEvoluzione(1).first;
      final expression = artEffect.valueExpression;
      expect(identical(artEffect, naturalEffect), isFalse);
      artEffect.valueExpression = '1234';
      expect(naturalEffect.valueExpression, original);
      naturalEffect.valueExpression = '9876';
      expect(artEffect.valueExpression, '1234');
      final reloaded = moves().firstWhere((r) => r.id == opening.id);
      expect(
        reloaded.art.effettiEvoluzione(1).first.valueExpression,
        expression,
      );
      expect(
        reloaded.natural!.forme.first.effettiStrutturati.first.valueExpression,
        original,
      );
    },
  );
  test(
    'Riapertura con nomi del Master e Art personali senza risultati obsoleti',
    () {
      final source = monsterBookEntryById(_lookout)!;
      final personal = ArtSkill(
        nome: 'Taglio di scheggia',
        evo1: 'I/Richiede livello 7. +5 Danni',
      );
      final custom = CharacterArt(
        nome: 'Trama personale',
        tipo: 'Art',
        descrizione: '',
        skills: [personal],
      );
      List<OculumCatalogueEntry> open(String name) {
        _only(source.copyWith(nameIt: name));
        return oculumAbilityCatalogueEntries(arts: [custom]);
      }

      final first = open('Argentocavo');
      expect(oculumRankMasterSkillChoices(first, 'Argentocavo'), hasLength(13));
      final imported = first.singleWhere(
        (r) => r.art.nome == 'Taglio di scheggia',
      );
      expect(oculumCatalogueRequiredLevel(imported), 7);
      personal.evo1 = 'I/Richiede livello 11. +8 Danni';
      final second = open('Saldoponte');
      expect(oculumRankMasterSkillChoices(second, 'Argentocavo'), isEmpty);
      expect(oculumRankMasterSkillChoices(second, 'Saldoponte'), hasLength(13));
      final updated = second.singleWhere((r) => r.id == imported.id);
      expect(oculumCatalogueRequiredLevel(updated), 11);
      expect(updated.art.evo1, personal.evo1);
      configureMonsterBookEntries(
        removedIds: defaultMonsterBookEntries.map((m) => m.id),
      );
      expect(
        oculumAbilityCatalogueEntries().where(
          (r) => r.id.startsWith('$_lookout:'),
        ),
        isEmpty,
      );
    },
  );
  testWidgets(
    'La selezione resta nella finestra, la ricerca si aggiorna e Annulla non importa',
    (tester) async {
      final state = await fixtures.mountSheet(tester, const Size(1440, 1000));
      state.datiCaricati = false;
      final p = OculumPerformanceProbe(state);
      _only(monsterBookEntryById(_lookout)!);
      final before = p.snapshot();
      final pending = p.abilityCatalogue();
      Future<void> pump() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      }

      await pump();
      final search = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      final item = find.byKey(const ValueKey('$_lookout:0'));
      final check = find.descendant(of: item, matching: find.byType(Checkbox));
      await tester.enterText(search, 'Canalstryke');
      await pump();
      expect(tester.widget<Checkbox>(check).value, isFalse);
      await tester.tap(check);
      await pump();
      expect(tester.widget<Checkbox>(check).value, isTrue);
      expect(find.text('Aggiungi 1 abilità'), findsOneWidget);
      await tester.enterText(search, 'zzzzzyyyzzz');
      await pump();
      expect(item, findsNothing);
      await tester.enterText(search, 'Canalstryke');
      await pump();
      expect(tester.widget<Checkbox>(check).value, isTrue);
      await tester.tap(find.text('Annulla'));
      await pump();
      await pending;
      expect(p.snapshot()['arti'], before['arti']);
      expect(p.snapshot()['skills'], before['skills']);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );
}
