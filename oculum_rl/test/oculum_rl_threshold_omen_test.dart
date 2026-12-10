import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/pages/oculum_lite_coop_page.dart';
import 'package:oculum_rl/widgets/oculum_lite_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

LiteRun _world() {
  final run = LiteRun(
    seed: 251,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    difficulty: LiteDifficulty.difficile,
    playerCount: 2,
  );
  expect(
    run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
    isTrue,
  );
  run
    ..stage = LiteRun.finalStage
    ..victorious = true
    ..achievements.add('campagna-completata');
  expect(run.enterThirdAct(), isTrue);
  return run;
}

void main() {
  testWidgets('co-op shows the seal using the guest position, not the host', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final run = _world()
      ..position = const Point(5, 11)
      ..stageClear = true;
    final guest = run.coopFighter('guest')!..position = run.portalPosition;
    final session = OculumLiteCoop(
      runId: 'threshold-omen',
      localAccount: 'guest',
      send: (_) async => true,
    );
    addTearDown(session.dispose);
    void send(int frame) => session.receive(
      {
        'kind': 'playState',
        'runId': session.runId,
        'frame': frame,
        'world': run.toJson(includeEffects: true),
      },
      account: 'master',
      sessionId: 'master',
      verifiedMaster: true,
    );
    send(1);
    await tester.pumpWidget(
      MaterialApp(home: OculumLiteCoopPage(session: session)),
    );
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('Oltre il varco · Navata delle catene'), findsOneWidget);
    guest.position = run.position;
    run.position = run.portalPosition;
    send(2);
    await tester.pump();
    expect(find.byType(OculumLiteThresholdOmen), findsNothing);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  test(
    'the omen follows a cleared threshold and agrees with the room entered',
    () {
      final run = _world()..position = const Point(5, 11);
      final guest = run.coopFighter('guest')!;
      guest.position = run.portalPosition;
      expect(run.thirdThresholdFor(guest), isNull);
      run.stageClear = true;
      expect(run.thirdThresholdFor(), isNull);
      expect(run.thirdThresholdFor(guest)?.label, 'Navata delle catene');
      run.suspendCoopControls();
      expect(run.thirdThresholdFor(guest), isNull);
      run.position = run.portalPosition;
      final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
      final predicted = restored.thirdThresholdFor();
      expect(predicted?.label, 'Navata delle catene');
      expect(restored.advanceThirdAct(), isTrue);
      expect(restored.thirdEncounter, predicted);
      expect(restored.thirdThresholdFor(), isNull);
    },
  );

  test('no omen is shown at the final room or in the secret act', () {
    final run = _world()
      ..thirdRoom = LiteThirdAct.rooms.length
      ..stageClear = true
      ..victorious = true
      ..achievements.add('atto-iii-completato');
    run.position = run.portalPosition;
    expect(run.thirdThresholdFor(), isNull);
    expect(run.enterSecretAct(), isTrue);
    run
      ..stageClear = true
      ..position = run.portalPosition;
    expect(run.hasPortalNearby, isTrue);
    expect(run.thirdThresholdFor(), isNull);
  });

  testWidgets(
    'the compact seal distinguishes boss and well without relying on color',
    (tester) async {
      Future<void> show(LiteThirdRoom room) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 150,
                child: OculumLiteThresholdOmen(room: room),
              ),
            ),
          ),
        ),
      );
      await show(LiteThirdAct.rooms[3]);
      expect(find.byIcon(Icons.architecture), findsOneWidget);
      expect(find.text('Oblio · Boss'), findsOneWidget);
      await show(LiteThirdAct.rooms[4]);
      expect(find.byIcon(Icons.water_drop_outlined), findsOneWidget);
      expect(
        find.text('Regno Sommerso · Scontro · Pozzo del potere'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
