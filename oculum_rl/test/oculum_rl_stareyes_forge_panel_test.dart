import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_rest_panel.dart';

void main() {
  testWidgets(
    'the existing Fabbro shows the offer, price and full grid before payment',
    (tester) async {
      final run =
          LiteRun(
              seed: 81,
              biome: LiteBiome.postea,
              hero: LiteHero.evasore,
              weapon: LiteWeapon.arco,
              explorationRoutes: true,
              suspendedRoutes: true,
            )
            ..stage = 17
            ..stageClear = true
            ..obser = 300
            ..enemies.clear();
      run.position = run.portalPosition;
      expect(run.enterRestHub(), isTrue);
      run
        ..position = run.restStationPoint(LiteRestStation.forge)
        ..obser = 300;
      run.ownedWeapons.add(LiteWeapon.guanti);
      final refresh = ValueNotifier<int>(0);
      addTearDown(refresh.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showLiteRestHub(
                  context,
                  world: () => run,
                  playVoice: (_) {},
                  buy: (_) {},
                  buySignature: (item) => run.buySignature(item),
                  equipWeapon: (_) {},
                  fuseWeapons: (_, _) {},
                  splitWeapons: () {},
                  equip: (_) {},
                  remember: (_) {},
                  exchange: () {},
                  refresh: refresh,
                  initialStation: LiteRestStation.forge,
                ),
                child: const Text('Apri forgia'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Apri forgia'));
      await tester.pumpAndSettle();
      final quote = find.widgetWithText(FilledButton, '300 Obser');
      expect(find.text('Spada Stareyes'), findsOneWidget);
      expect(
        find.textContaining('Tre ondate ogni terzo attacco'),
        findsOneWidget,
      );
      expect(find.textContaining('Griglia piena.'), findsOneWidget);
      expect(tester.widget<FilledButton>(quote).onPressed, isNull);
      expect(run.obser, 300);
      run.ownedWeapons.remove(LiteWeapon.guanti);
      refresh.value++;
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(quote).onPressed, isNotNull);
      await tester.ensureVisible(quote);
      await tester.tap(quote);
      await tester.pumpAndSettle();
      expect(run.obser, 0);
      expect(run.ownedWeapons, contains(LiteWeapon.stareyes));
      expect(quote, findsNothing);
    },
  );
}
