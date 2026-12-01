import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/services/oculum_lite_progress.dart';
import 'package:oculum_rl/services/oculum_lite_saves.dart';
import 'package:oculum_rl/widgets/oculum_lite_reysercth_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'the eligible slot alone keeps its discount across receipts and repair',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = await OculumLiteSaveStore.open();
      const empty = OculumLiteProgress();
      final earned = empty.record(-1, {}, raysertchScientistVictory: true);
      await store.recordSlotRunReceipt(0, 'scientist-victory', earned);
      await store.recordSlotRunReceipt(0, 'scientist-victory', empty);
      final recovered = await store.reviewSlotUnlocks(0);
      expect(recovered.after.raysertchScientistVictory, isTrue);
      expect(
        (await store.readSlotProgress(1)).raysertchScientistVictory,
        isFalse,
      );
      final next = _fresh()
        ..carryRaysertchVictory(recovered.after.raysertchScientistVictory);
      expect(next.raysertchPrice(), 42);
      expect(next.posteaScientistDefeated, isFalse);
    },
  );

  testWidgets(
    'the workshop exposes price, effects and a choice before charging',
    (tester) async {
      final run = _fresh()
        ..carryRaysertchVictory(true)
        ..obser = 42;
      LiteReysercthMod? chosen;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async =>
                    chosen = await showLiteReysercth(context, run),
                child: const Text('Officina'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Officina'));
      await tester.pumpAndSettle();
      expect(
        find.text('Vittoria sullo Scienziato Pazzo · sconto del 30%'),
        findsOneWidget,
      );
      expect(find.text('Acceleratore · 42 Obser'), findsOneWidget);
      expect(find.text('Estensore · 42 Obser'), findsOneWidget);
      expect(find.textContaining('+15% velocità d’attacco'), findsOneWidget);
      expect(find.textContaining('+20% portata'), findsOneWidget);
      expect(find.text('Più tardi'), findsOneWidget);
      expect(run.obser, 42);
      await tester.tap(find.text('Acceleratore · 42 Obser'));
      await tester.pumpAndSettle();
      expect(chosen, LiteReysercthMod.acceleratore);
      expect(run.obser, 42);
    },
  );
}

LiteRun _fresh() => LiteRun(
  seed: 72241,
  biome: LiteBiome.postea,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.arco,
  explorationRoutes: true,
  suspendedRoutes: true,
);
