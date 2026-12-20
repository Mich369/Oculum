import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  testWidgets('Ventus uses the actual summoner team, including rerolls', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    try {
      final hero = probe.ownerTag();
      const boss = 'CapoOcu:3690X123';
      final base = probe.snapshot();
      state.schedePersonaggio.add(<String, dynamic>{
        ...base,
        'id': boss,
        'sheetTag': boss,
        'nome': 'Ventus',
        'tipoScheda': 'Mostro Boss',
        'monsterBookSourceId': 'ventus',
        'masterSideOverride': 'enemy',
        'currentHp': '200',
        'derivedMaxHp': 200,
      });
      expect(
        probe.prepareFightCreator(assignments: {hero: 'ally', boss: 'enemy'}),
        isTrue,
      );
      probe.startFight(state.selectedMasterInitiativeGroupId as String);
      final tokens = (state.masterInitiativeTokens as List)
          .cast<Map<String, dynamic>>();
      expect(tokens.where(isVentusCoreToken), hasLength(4));
      final before = tokens.length;
      int summon(String owner, String type) {
        final index = (state.schedePersonaggio as List).length;
        state.schedePersonaggio.add(<String, dynamic>{
          ...base,
          'id': '',
          'sheetTag': '',
          'nome': 'Evocazione $index',
          'tipoScheda': type,
          'monsterBookSourceId': '',
          'masterSideOverride': '',
          'isSummon': true,
          'summonerTag': owner,
        });
        probe.ensureSheetTags();
        return index;
      }

      final ally = summon(hero, 'Mostro');
      expect(probe.sheetSideAt(ally), 'enemy');
      for (var n = 0; n < 2; n++) {
        probe.addInitiativeSheetForTest(ally);
        expect(tokens, hasLength(before + 1));
        final child = tokens.singleWhere((t) => t['summonerTag'] == hero);
        expect(child['side'], 'ally');
        expect(child['fightTeamId'], 'ally');
        expect(
          child['fightInstanceId'],
          tokens.firstWhere((t) => t['sheetTag'] == hero)['fightInstanceId'],
        );
      }
      final enemy = summon(boss, 'Evocazione');
      expect(probe.sheetSideAt(enemy), 'ally');
      probe.addInitiativeSheetForTest(enemy);
      expect(tokens, hasLength(before + 1));
      expect(
        tokens.where((t) => t['summonerTag'] == boss).every(isVentusCoreToken),
        isTrue,
      );
      final stale = summon(hero, 'Mostro');
      state.schedePersonaggio[stale]['isSummon'] = false;
      probe.addInitiativeSheetForTest(stale);
      expect(tokens, hasLength(before + 1));
    } finally {
      await closeFixture(tester, probe);
    }
  });

  testWidgets('a forbidden side edit still mirrors an allied free token', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    try {
      final tokens = (state.masterInitiativeTokens as List)
          .cast<Map<String, dynamic>>();
      tokens[1]['ventusInitializedFor'] = 'fight';
      final mirror = tokens[2]
        ..['mapTokenId'] = 'free'
        ..['side'] = 'ally'
        ..['name'] = 'Prima'
        ..remove('sheetTag');
      final edited = <String, dynamic>{
        'id': 'free',
        'name': 'Dopo',
        'side': 'enemy',
        'initiativeBase': 13,
        'reactionMax': 5,
      };
      probe.mirrorMapTokenForTest(edited);
      expect(edited['side'], 'ally');
      expect(mirror['side'], 'ally');
      expect(mirror['name'], 'Dopo');
      expect(mirror['initiativeBase'], 13);
      expect(mirror['reactionMax'], 5);
    } finally {
      await closeFixture(tester, probe);
    }
  });

  for (final variant in ['same', 'distinct', 'live']) {
    testWidgets(
      'Ventus merge uses destination-first sheet identity ($variant)',
      (tester) async {
        final (state, probe) = await mountFight(tester);
        try {
          final id = state.selectedMasterInitiativeGroupId as String;
          final groups = (state.masterInitiativeGroups as List)
              .cast<Map<String, dynamic>>();
          final tokens = (state.masterInitiativeTokens as List)
              .cast<Map<String, dynamic>>();
          groups.first['fightStarted'] = false;
          tokens.removeLast();
          final boss = tokens.last
            ..['monsterBookSourceId'] = 'ventus'
            ..['notes'] = 'destination';
          final source = groups[1]
            ..['name'] = 'Origine Ventus'
            ..['tokens'] = <Map<String, dynamic>>[
              {
                ...boss,
                'id': 'boss-copy',
                if (variant == 'distinct') 'sheetTag': 'OTHER',
                if (variant == 'live') 'ventusInitializedFor': 'another-fight',
                'notes': 'source',
              },
              {'id': 'guest', 'side': 'ally', 'name': 'Ospite'},
            ];
          final merge = probe.mergeEncountersForTest(id);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
          await tester.tap(find.text('Origine Ventus'));
          await tester.pump();
          await tester.tap(find.text('Unisci'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
          await merge;
          final accepted = variant == 'same';
          expect(source['tokens'], hasLength(accepted ? 0 : 2));
          expect(tokens.any((t) => t['id'] == 'guest'), accepted);
          final mergedBoss = tokens.singleWhere(
            (t) => t['monsterBookSourceId'] == 'ventus',
          );
          expect(mergedBoss['notes'], 'destination');
          expect(
            groups.first['mergedEncounterIds'] ?? const [],
            accepted ? contains(source['id']) : isEmpty,
          );
        } finally {
          await closeFixture(tester, probe);
        }
      },
    );
  }

  for (final solo in [true, false]) {
    testWidgets(
      'a live Fight enforces solo restrictions only for Ventus ($solo)',
      (tester) async {
        final (state, probe) = await mountFight(tester);
        try {
          final hero = probe.ownerTag();
          const boss = 'CapoOcu:3690X123';
          const enemy = 'NemicoOcu:3690Z123';
          // The fourth local sheet uses the non-starter prefix. A 3690 tag
          // would be reassigned before the late addition to the live Fight.
          const ally = 'AmicoOcu:413Y1234';
          final base = probe.snapshot();
          for (final tag in [boss, enemy, ally]) {
            state.schedePersonaggio.add(<String, dynamic>{
              ...base,
              'id': tag,
              'sheetTag': tag,
              'nome': tag,
              'tipoScheda': tag == ally ? 'Player' : 'Mostro Boss',
              'monsterBookSourceId': tag == boss && solo ? 'ventus' : '',
              'masterSideOverride': tag == ally ? 'ally' : 'enemy',
              'currentHp': '200',
              'derivedMaxHp': 200,
            });
          }
          expect(
            probe.prepareFightCreator(
              assignments: {hero: 'ally', boss: 'enemy'},
            ),
            isTrue,
          );
          final id = state.selectedMasterInitiativeGroupId as String;
          probe.startFight(id);
          final tokens = (state.masterInitiativeTokens as List)
              .cast<Map<String, dynamic>>();
          Map<String, dynamic> token(String tag) =>
              tokens.singleWhere((t) => t['sheetTag'] == tag);
          int index(String tag) => (state.schedePersonaggio as List).indexWhere(
            (s) => s['sheetTag'] == tag,
          );
          expect(tokens.where(isVentusCoreToken), hasLength(solo ? 4 : 0));
          final originalCount = tokens.length;
          probe.addInitiativeSheetForTest(index(enemy));
          expect(tokens.length, originalCount + (solo ? 0 : 1));
          expect(tokens.any((t) => t['sheetTag'] == enemy), !solo);
          probe.addInitiativeSheetForTest(index(ally));
          expect(token(ally)['side'], 'ally');
          await probe.participantCommand(id, token(ally), 'side:enemy');
          expect(token(ally)['side'], solo ? 'ally' : 'enemy');
          await probe.participantCommand(id, token(boss), 'toggleEnemy');
          expect(token(boss)['side'] == 'enemy', solo);
          if (solo) {
            final core = tokens.firstWhere(isVentusCoreToken);
            await probe.participantCommand(id, core, 'side:ally');
            expect(core['side'], 'enemy');
            expect(probe.isVentusBodyProtected(token(boss)), isTrue);
          }
        } finally {
          await closeFixture(tester, probe);
        }
      },
    );
  }
}
