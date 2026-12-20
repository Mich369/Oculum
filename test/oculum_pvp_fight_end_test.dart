import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_eiva_integration_test.dart' show openEivaForTest;
import 'oculum_october27_resources_test.dart' show closeFixture;

Future<void> _pump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pump();
}

void main() {
  final end = find.byKey(const ValueKey('pvp-end-review'));
  for (final guest in [false, true]) {
    testWidgets(
      'Only Master sees the PvP end prompt after KO or death (guest $guest)',
      (tester) async {
        final (s, raw, _, _, local, roster, shared) = await openEivaForTest(
          tester,
          guest,
          campaignId: 'pvp-test',
        );
        final p = raw as OculumPerformanceProbe;
        final group = guest ? shared : local;
        final rows = guest
            ? (shared['tokens'] as List).cast<Map<String, dynamic>>()
            : roster;
        Future<void> update(VoidCallback run) async {
          s.updateOculumHomeUi(run);
          if (!guest) p.recordCurrentEncounter();
          s.notifyActiveSheetSummaryChanged();
          await _pump(tester);
        }

        try {
          tester.view.physicalSize = const Size(390, 844);
          await update(() {
            for (final t in rows) {
              t['type'] = 'PG';
              t['statsTotal'] = 70;
            }
            rows[1]['status'] = 'dead';
            rows[2]['fightTeamId'] = 'team:gold';
            rows[3]['fightTeamId'] = 'neutral';
          });
          expect(end, findsNothing, reason: 'Blue and gold are still opposed');
          await update(() => rows[2]['status'] = 'downed');
          expect(end, guest ? findsNothing : findsOneWidget);
          expect(group['rewards'] ?? const [], isEmpty);
          expect(group['fightStarted'], isTrue);
          await update(() => rows[2]['status'] = 'ready');
          expect(end, findsNothing, reason: 'Revival restores the contest');
          await update(() => rows[2]['status'] = 'dead');
          expect(end, guest ? findsNothing : findsOneWidget);
          if (guest) return;
          expect(end.hitTestable(), findsOneWidget);
          await tester.tap(end);
          await _pump(tester);
          expect(find.text('Termina scontro'), findsOneWidget);
          await tester.tap(find.text('Annulla').last);
          await _pump(tester);
          expect(group['rewards'] ?? const [], isEmpty);
          expect(group['fightStarted'], isTrue);
          expect(end, findsOneWidget);
          await update(() => rows[1]['npc'] = true);
          expect(end, findsNothing, reason: 'A real NPC changes the encounter');
        } finally {
          if (guest) s.realtimeService = null;
          await closeFixture(tester, p);
        }
      },
    );
  }
}
