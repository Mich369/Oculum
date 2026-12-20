import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'oculum_monster_ai_test.dart'
    show launchMonsterFightFixture, useMonsterPilot, pendingMonsterHit;
import 'oculum_monster_reactions_test.dart' show mountedMonster;
import 'oculum_october27_resources_test.dart' show closeFixture;

typedef _Json = Map<String, dynamic>;

void main() {
  testWidgets('Un salvataggio durante la difesa ricorda la scheda del PG', (
    tester,
  ) async {
    final (s, p) = await mountedMonster(tester, enabled: false);
    try {
      final owner = p.ownerTag();
      await launchMonsterFightFixture(tester, s, training: true);
      final active = <int>[];
      void snapshot() {
        if (s.schedaCorrente != 1) return;
        active.add(p.campaignSnapshot()['schedaCorrente'] as int);
      }

      s.currentHpController.addListener(snapshot);
      s.diceResultRevision.addListener(snapshot);
      try {
        s.onlineCombatRequests['duel'] = pendingMonsterHit(s, p);
        await useMonsterPilot(tester, once: true);
        await tester.pump(const Duration(seconds: 2));
      } finally {
        s.currentHpController.removeListener(snapshot);
        s.diceResultRevision.removeListener(snapshot);
      }
      expect(active, isNotEmpty);
      expect(active, everyElement(0));
      expect(p.ownerTag(), owner);
      expect(s.onlineCombatRequests['duel']['status'], 'resolved');
    } finally {
      await closeFixture(tester, p);
    }
  });

  for (final same in [false, true]) {
    testWidgets(
      'Cambio campagna mentre il mostro tira, stessi ID di Fight e schede, ripristino $same',
      (tester) async {
        final (s, p) = await mountedMonster(tester, enabled: false);
        try {
          await launchMonsterFightFixture(tester, s, training: true);
          final copy = jsonDecode(jsonEncode(p.campaignSnapshot())) as _Json;
          copy['id'] = same ? 'arena' : 'altro';
          copy['schedaCorrente'] = 0;
          copy['schedePersonaggio'][0]['currentHp'] = '18';
          copy['schedePersonaggio'][1]['currentHp'] = '25';
          var armed = true;
          void onRoll() {
            if (!armed || s.schedaCorrente != 1) return;
            armed = false;
            scheduleMicrotask(() => p.loadCampaign(copy, replaceStore: true));
          }

          s.diceResultRevision.addListener(onRoll);
          try {
            s.onlineCombatRequests['duel'] = pendingMonsterHit(s, p);
            await useMonsterPilot(tester, once: true);
            await tester.pump(const Duration(seconds: 3));
          } finally {
            s.diceResultRevision.removeListener(onRoll);
          }
          expect(armed, isFalse);
          expect(s.activeCampaignId, copy['id']);
          expect(s.schedaCorrente, 0);
          expect(p.currentHp(), 18);
          expect(s.schedePersonaggio[1]['currentHp'], '25');
          expect(s.onlineCombatRequests, isEmpty);
          expect(tester.takeException(), isNull);
        } finally {
          await closeFixture(tester, p);
        }
      },
    );
  }
}
