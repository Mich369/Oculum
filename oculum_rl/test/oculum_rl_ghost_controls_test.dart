import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/pages/oculum_lite_coop_page.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('a ghost has touch controls and the actual right mouse talent', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final original = LiteRun(
      seed: 104,
      hero: LiteHero.ashley,
      weapon: LiteWeapon.guanti,
      difficulty: LiteDifficulty.difficile,
      playerCount: 2,
    );
    original.addCoopFighter(
      'peer',
      'Ospite',
      LiteHero.evasore,
      LiteWeapon.arco,
    );
    original
      ..enemies.clear()
      ..obstacles.clear()
      ..position = const Point(10, 10)
      ..hp = 0;
    final run = LiteRun.fromJson({
      ...original.toJson(),
      'ghosts': [
        [0, 0, 0, 0, 0, 0, 0],
      ],
    });
    final session = OculumLiteCoop(
      authority: run,
      runId: 'ghost-controls',
      localAccount: 'host',
      send: (_) async => true,
    );
    addTearDown(session.dispose);

    await tester.pumpWidget(
      MaterialApp(home: OculumLiteCoopPage(session: session)),
    );
    await tester.pump(const Duration(milliseconds: 30));
    expect(find.text('Pugno spettrale'), findsOneWidget);
    expect(find.textContaining('Destro o V'), findsOneWidget);
    expect(find.textContaining('Sei a terra'), findsNothing);
    expect(find.textContaining('Molla dell’aldilà'), findsWidgets);
    await tester.tap(find.text('Pugno spettrale'));
    await tester.pump();
    expect(run.ghostStatus()!.punchRemaining, greaterThan(0));

    final aim =
        tester.getCenter(find.byType(OculumLiteArena)) + const Offset(80, 0);
    final right = await tester.startGesture(
      aim,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await right.up();
    await tester.pump();
    expect(run.ghostStatus()!.talentRemaining, greaterThan(0));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('spectator cameras accept arrows, A/D and the visible buttons', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final original =
        LiteRun(
            seed: 104,
            hero: LiteHero.ashley,
            weapon: LiteWeapon.guanti,
            difficulty: LiteDifficulty.difficile,
            playerCount: 3,
          )
          ..enemies.clear()
          ..obstacles.clear()
          ..hp = 0;
    original.addCoopFighter(
      'first',
      'Primo',
      LiteHero.evasore,
      LiteWeapon.arco,
    );
    original.addCoopFighter(
      'second',
      'Secondo',
      LiteHero.evasore,
      LiteWeapon.arco,
    );
    final run = LiteRun.fromJson({
      ...original.toJson(),
      'ghosts': [
        [0, 500, 0, 0, 0, 0, 0, true],
      ],
    });
    final session = OculumLiteCoop(
      authority: run,
      runId: 'spectator-controls',
      localAccount: 'host',
      send: (_) async => true,
    );
    addTearDown(session.dispose);
    await tester.pumpWidget(
      MaterialApp(home: OculumLiteCoopPage(session: session)),
    );
    const frame = Duration(milliseconds: 30);
    await tester.pump(frame);

    String? followedAccount() => tester
        .widget<OculumLiteArena>(find.byType(OculumLiteArena))
        .focusAccount;

    expect(followedAccount(), 'first');
    expect(find.textContaining('A/D'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
    await tester.pump(frame);
    expect(followedAccount(), 'second');
    expect(find.text('Visuale di Secondo'), findsOneWidget);
    expect(session.move, const Point<double>(0, 0));

    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.pump(frame);
    expect(followedAccount(), 'first');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump(frame);
    expect(followedAccount(), 'second');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump(frame);
    expect(followedAccount(), 'first');
    await tester.tap(find.byTooltip('Visuale successiva'));
    await tester.pump(frame);
    expect(followedAccount(), 'second');

    run.coopFighter('second')!.hp = 0;
    await tester.pump(frame);
    expect(followedAccount(), 'first');

    run.hp = 25;
    await tester.pump(frame);
    expect(followedAccount(), isNull);
    expect(find.textContaining('In attesa di rianimazione'), findsNothing);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
    expect(session.move, const Point<double>(-1, 0));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
    expect(session.move, const Point<double>(0, 0));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'R picks up an arena prop and the left mouse button launches it',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final run = LiteRun(
        seed: 104,
        hero: LiteHero.ashley,
        weapon: LiteWeapon.guanti,
        difficulty: LiteDifficulty.difficile,
        biome: LiteBiome.campo,
        explorationRoutes: true,
        suspendedRoutes: true,
        playerCount: 2,
      );
      run.addCoopFighter('peer', 'Ospite', LiteHero.evasore, LiteWeapon.arco);
      run.position = run.looseProps.first.position;
      final session = OculumLiteCoop(
        authority: run,
        runId: 'prop-controls',
        localAccount: 'host',
        send: (_) async => true,
      );
      addTearDown(session.dispose);
      await tester.pumpWidget(
        MaterialApp(home: OculumLiteCoopPage(session: session)),
      );
      await tester.pump(const Duration(milliseconds: 40));
      expect(run.nearLooseRock(), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await tester.pump(const Duration(milliseconds: 20));
      expect(run.hasLooseRock(), isTrue);
      final aim =
          tester.getCenter(find.byType(OculumLiteArena)) + const Offset(77, 0);
      final left = await tester.startGesture(
        aim,
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryMouseButton,
      );
      await left.up();
      expect(run.hasLooseRock(), isFalse);
      expect(
        run.projectiles.any(
          (shot) => shot.kind == LiteProjectileKind.looseRock,
        ),
        isTrue,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
