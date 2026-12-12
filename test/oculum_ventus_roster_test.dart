import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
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
