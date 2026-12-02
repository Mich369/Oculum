import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/pages/oculum_lite_coop_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('the Assassin toggles the same box with C and the touch button', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final run = LiteRun(
      seed: 251,
      hero: LiteHero.assassino,
      weapon: LiteWeapon.doppieLame,
      playerCount: 2,
    );
    final session = OculumLiteCoop(
      runId: 'touch-box',
      localAccount: 'master',
      authority: run,
      send: (_) async => true,
    );
    addTearDown(session.dispose);
    await tester.pumpWidget(
      MaterialApp(home: OculumLiteCoopPage(session: session)),
    );
    await tester.pump(const Duration(milliseconds: 24));
    expect(find.text('C · Mimetizzati nel cespuglio'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.pump(const Duration(milliseconds: 24));
    expect(run.assassinBoxActive, isTrue);
    final exit = find.text('C · Esci dal cespuglio');
    await tester.ensureVisible(exit);
    await tester.tap(exit);
    await tester.pump();
    expect(run.assassinBoxActive, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('co-op touch walking and Ctrl use the same movement mode', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final run = LiteRun(
      seed: 251,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      playerCount: 2,
    );
    final session = OculumLiteCoop(
      runId: 'touch-walk',
      localAccount: 'master',
      authority: run,
      send: (_) async => true,
    );
    addTearDown(session.dispose);
    final chip = find.widgetWithText(FilterChip, 'Cammina');

    await tester.pumpWidget(
      MaterialApp(home: OculumLiteCoopPage(session: session)),
    );
    await tester.pump(const Duration(milliseconds: 24));
    expect(chip, findsOneWidget);
    expect(tester.widget<FilterChip>(chip).selected, isFalse);
    expect(session.slowed, isFalse);

    await tester.tap(chip);
    await tester.pump();
    expect(tester.widget<FilterChip>(chip).selected, isTrue);
    expect(session.slowed, isTrue);

    await tester.tap(chip);
    await tester.pump();
    expect(session.slowed, isFalse);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    expect(session.slowed, isTrue);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(session.slowed, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a second pointer cannot stop the co-op movement pad', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final run = LiteRun(
      seed: 251,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      playerCount: 2,
    );
    final session = OculumLiteCoop(
      runId: 'movement-pad',
      localAccount: 'master',
      authority: run,
      send: (_) async => true,
    );
    addTearDown(session.dispose);
    await tester.pumpWidget(
      MaterialApp(home: OculumLiteCoopPage(session: session)),
    );
    await tester.pump(const Duration(milliseconds: 24));
    final center = tester.getCenter(find.byIcon(Icons.control_camera));

    final finger = await tester.startGesture(center + const Offset(40, 0));
    expect(session.move, const Point<double>(1, 0));
    final second = await tester.startGesture(center - const Offset(40, 0));
    expect(session.move, const Point<double>(1, 0));
    await second.up();
    expect(session.move, const Point<double>(1, 0));
    await finger.cancel();
    expect(session.move, const Point<double>(0, 0));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the guest page sends an arrow press and release on the event', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final run = LiteRun(
      seed: 251,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      playerCount: 2,
    );
    run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco);
    final moves = <Object?>[];
    final session = OculumLiteCoop(
      runId: 'movement-key',
      localAccount: 'guest',
      send: (packet) async {
        if (packet['kind'] == 'playInput') moves.add(packet['move']);
        return true;
      },
    );
    addTearDown(session.dispose);
    session.receive(
      {
        'kind': 'playState',
        'runId': session.runId,
        'frame': 1,
        'world': run.toJson(includeEffects: true),
        'acks': <String, Object>{},
      },
      account: 'master',
      sessionId: 'host',
      verifiedMaster: true,
    );
    await tester.pumpWidget(
      MaterialApp(home: OculumLiteCoopPage(session: session)),
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
    expect(moves.last, [-1, 0]);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
    expect(moves.last, [0, 0]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('losing the app releases all held co-op controls together', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final run = LiteRun(
      seed: 251,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      playerCount: 2,
    );
    run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco);
    final controls = <Map<String, dynamic>>[];
    final authority = OculumLiteCoop(
      runId: 'foreground-loss',
      localAccount: 'master',
      authority: run,
      send: (_) async => true,
    );
    addTearDown(authority.dispose);
    final session = OculumLiteCoop(
      runId: authority.runId,
      localAccount: 'guest',
      send: (packet) async {
        if (packet['kind'] == 'playInput') controls.add(packet);
        authority.receive(
          packet,
          account: 'guest',
          sessionId: 'guest-device',
          verifiedMaster: false,
        );
        return true;
      },
    );
    addTearDown(session.dispose);
    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    addTearDown(
      () => binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
    );
    session.receive(
      {
        'kind': 'playState',
        'runId': session.runId,
        'frame': 1,
        'world': run.toJson(includeEffects: true),
        'acks': <String, Object>{},
      },
      account: 'master',
      sessionId: 'host',
      verifiedMaster: true,
    );
    await tester.pumpWidget(
      MaterialApp(home: OculumLiteCoopPage(session: session)),
    );

    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyF);
    session.holdFire(true);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
    expect(controls.last['move'], [-1, 0]);
    expect(controls.last['block'], isTrue);
    expect(controls.last['holdAttack'], isTrue);
    final fighter = run.coopFighters.single;
    expect(fighter.movement, const Point<double>(-1, 0));
    expect(fighter.blocking, isTrue);
    final before = controls.length;

    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(controls.length, before + 1);
    expect(controls.last['move'], [0, 0]);
    expect(controls.last['block'], isFalse);
    expect(controls.last['holdAttack'], isFalse);
    expect(controls.last['rescue'], isFalse);
    expect(fighter.movement, const Point<double>(0, 0));
    expect(fighter.blocking, isFalse);

    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    expect(session.move, const Point<double>(0, 0));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);

    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(session.move, const Point<double>(0, 0));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    expect(controls.last['move'], [1, 0]);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'the desktop co-op guide stays visible and the labelled scroll works',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final run = LiteRun(
        seed: 251,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        playerCount: 2,
      );
      const scroll = LiteScroll.onda;
      run.scrolls[scroll.index] = 1;
      expect(run.assignQuickScroll(scroll), isTrue);
      run.oculum = 50;
      final session = OculumLiteCoop(
        runId: 'command-list-host',
        localAccount: 'master',
        authority: run,
        send: (_) async => true,
      );
      addTearDown(session.dispose);
      await tester.pumpWidget(
        MaterialApp(home: OculumLiteCoopPage(session: session)),
      );
      await tester.pump(const Duration(milliseconds: 24));
      expect(find.text('WASD / Frecce · Muoviti'), findsOneWidget);
      expect(find.text('Tieni R · Soccorri un alleato'), findsOneWidget);
      expect(find.text('Q · ${scroll.label}'), findsOneWidget);
      session.setTransportReady(false);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyQ);
      expect(run.scrolls[scroll.index], 1);
      expect(find.text('WASD / Frecce · Muoviti'), findsOneWidget);
      session.setTransportReady(true);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      expect(run.scrolls[scroll.index], 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyQ);
      await tester.pump(const Duration(milliseconds: 24));
      expect(run.scrolls[scroll.index], 0);
      expect(find.text('WASD / Frecce · Muoviti'), findsOneWidget);
      expect(find.text('Q · ${scroll.label}'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
    variant: const TargetPlatformVariant({TargetPlatform.windows}),
  );

  testWidgets(
    'a wide Android tablet retains the co-op movement and attack controls',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(900, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final run = LiteRun(
        seed: 251,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        playerCount: 2,
      );
      final session = OculumLiteCoop(
        runId: 'wide-android',
        localAccount: 'master',
        authority: run,
        send: (_) async => true,
      );
      addTearDown(session.dispose);
      await tester.pumpWidget(
        MaterialApp(home: OculumLiteCoopPage(session: session)),
      );
      await tester.pump(const Duration(milliseconds: 24));
      expect(find.text('Frecce a schermo · Muoviti'), findsOneWidget);
      expect(find.text('Tocca l’arena · Mira e attacca'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Cammina'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Attacca'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );

  test(
    'every scroll can be cast by the guest with guest-only costs and effects',
    () {
      for (final scroll in LiteScroll.values) {
        final run = LiteRun(
          seed: 251,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          playerCount: 2,
        );
        expect(
          run.addCoopFighter(
            'guest',
            'Ospite',
            LiteHero.duplicatore,
            LiteWeapon.scettro,
          ),
          isTrue,
        );
        final fighter = run.coopFighter('guest')!
          ..oculum = 50
          ..shield = 0;
        fighter.hp = fighter.maxHp / 2;
        fighter.supply.scrolls[scroll] = 1;
        final hostOculum = run.oculum;
        final hostShield = run.shield;
        final hostStock = run.scrolls[scroll.index];
        final target = fighter.position + const Point<double>(3, 0);
        expect(
          run.castRestScroll(scroll, target, fighter),
          isTrue,
          reason: scroll.name,
        );
        expect(fighter.oculum, 50 - scroll.cost);
        expect(fighter.supply.scrolls[scroll], 0);
        expect(run.oculum, hostOculum);
        expect(run.shield, hostShield);
        expect(run.scrolls[scroll.index], hostStock);
        switch (scroll) {
          case LiteScroll.velo:
            expect(fighter.shield, 15);
          case LiteScroll.richiamo:
            expect(
              run.clones.any(
                (ally) => ally.ownerId == fighter.id && ally.summoned,
              ),
              isTrue,
            );
          case LiteScroll.dardo || LiteScroll.raggioAlPlasma:
            expect(
              run.projectiles.any((shot) => shot.sourceCloneId == fighter.id),
              isTrue,
            );
          case LiteScroll.linfaVerde:
            expect(fighter.hp, closeTo(fighter.maxHp * .70, 1e-6));
          default:
            break;
        }
      }
    },
  );
}
