import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_audio.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/pages/oculum_lite_coop_page.dart';
import 'package:oculum_rl/widgets/oculum_lite_ally_hud.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('a ghost has touch controls and the actual right mouse talent', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      OculumLiteAudio.preferenceKey('muto'): true,
    });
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
    final aim =
        tester.getCenter(find.byType(OculumLiteArena)) + const Offset(80, 0);
    expect(tester.getRect(find.byType(OculumLiteAllyHud)).contains(aim), isTrue);
    await tester.tapAt(aim, kind: PointerDeviceKind.touch);
    await tester.pump();
    expect(run.ghostStatus()!.punchRemaining, greaterThan(0));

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

  for (final disconnected in [false, true]) {
    testWidgets(
      'R and mouse throw respect arena and HUD (offline peer: $disconnected)',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          OculumLiteAudio.preferenceKey('muto'): true,
        });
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
        run.setCoopControls(
          'peer',
          const Point(0, 0),
          run.position,
          attack: false,
        );
        if (disconnected) run.suspendCoopControls();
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
        expect(
          find.text('Ospite · collegamento interrotto'),
          disconnected ? findsOneWidget : findsNothing,
        );
        expect(run.nearLooseRock(), isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
        await tester.pump(const Duration(milliseconds: 20));
        expect(run.hasLooseRock(), isTrue);

        final arena = find.byType(OculumLiteArena);
        final listener = tester.renderObject(
          find
              .descendant(
                of: arena,
                matching: find.byWidgetPredicate(
                  (widget) =>
                      widget is Listener && widget.onPointerDown != null,
                ),
              )
              .first,
        );
        bool reachesArena(Offset point) => tester
            .hitTestOnBinding(point)
            .path
            .any((hit) => hit.target == listener);
        Future<void> click(Offset target) async {
          final gesture = await tester.startGesture(
            target,
            kind: PointerDeviceKind.mouse,
            buttons: kPrimaryMouseButton,
          );
          await gesture.up();
        }

        final carried = run.heldProp()!;
        final badge = find.text(
          '${carried.label} · ${run.heldPropCharges()} lanci',
        );
        final hudPoint = tester.getCenter(badge);
        expect(reachesArena(hudPoint), isFalse);
        await click(hudPoint);
        expect(run.hasLooseRock(), isTrue);
        expect(session.aim, isNull);

        final bounds = tester.getRect(arena);
        final targets = [
          for (final offset in const [
            Offset(.65, .68),
            Offset(.62, .60),
            Offset(.70, .56),
            Offset(.40, .65),
          ])
            bounds.topLeft +
                Offset(bounds.width * offset.dx, bounds.height * offset.dy),
        ].where(reachesArena);
        expect(
          targets,
          isNotEmpty,
          reason: 'Un punto libero deve raggiungere l’arena.',
        );
        await click(targets.first);
        expect(session.aim, isNotNull);
        expect(run.hasLooseRock(), isFalse);
        expect(
          run.projectiles.where(
            (shot) => shot.kind == LiteProjectileKind.looseRock,
          ),
          hasLength(1),
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
