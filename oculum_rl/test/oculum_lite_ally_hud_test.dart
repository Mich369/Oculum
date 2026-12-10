import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_audio.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/pages/oculum_lite_coop_page.dart';
import 'package:oculum_rl/widgets/oculum_lite_ally_hud.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      OculumLiteAudio.preferenceKey('muto'): true,
    });
  });

  testWidgets(
    'the ally HUD follows host health and saves display preferences',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final run = _party();
      final ally = run.coopFighter('iris')!
        ..hp = 10
        ..shield = 7
        ..oculum = 0;
      final session = OculumLiteCoop(
        runId: 'ally-display',
        localAccount: 'master',
        authority: run,
        send: (_) async => true,
      );
      addTearDown(session.dispose);
      final hud = find.byType(OculumLiteAllyHud);
      Future<void> openPage() async {
        await tester.pumpWidget(
          MaterialApp(
            home: OculumLiteCoopPage(session: session, hostName: 'Neris'),
          ),
        );
        await tester.pump(const Duration(milliseconds: 24));
      }

      await openPage();
      expect(find.descendant(of: hud, matching: find.text('Iris')), findsOne);
      expect(
        find.descendant(of: hud, matching: find.text('Neris')),
        findsNothing,
      );
      expect(find.text('In pericolo'), findsOne);
      expect(find.text('Scudo 7 · Open · Poco Oculum'), findsOne);
      expect(tester.getCenter(hud).dx, greaterThan(195));

      ally
        ..hp = ally.maxHp
        ..oculum = ally.maxOculum;
      await tester.pump(const Duration(milliseconds: 24));
      expect(find.text('In pericolo'), findsNothing);
      expect(find.text('Scudo 7 · Open pronta'), findsOne);

      await tester.tap(find.byTooltip('Impostazioni · Esc'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      await tester.tap(find.text('HUD alleati compatto'));
      await tester.pump();
      await tester.tap(find.text('HUD alleati a destra'));
      await tester.pump();
      await tester.tap(find.text('Chiudi'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      expect(tester.getCenter(hud).dx, lessThan(195));
      expect(tester.widget<OculumLiteAllyHud>(hud).compact, isFalse);

      await tester.pumpWidget(const SizedBox());
      await openPage();
      expect(tester.getCenter(hud).dx, lessThan(195));
      expect(tester.widget<OculumLiteAllyHud>(hud).compact, isFalse);
      await tester.tap(find.byTooltip('Impostazioni · Esc'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      await tester.tap(find.text('Mostra HUD alleati'));
      await tester.pump();
      expect(hud, findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('a short screen keeps all five ally cards within the HUD', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 350);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final run = _party(count: 6);
    final session = OculumLiteCoop(
      runId: 'ally-display-full-party',
      localAccount: 'master',
      authority: run,
      send: (_) async => true,
    );
    addTearDown(session.dispose);
    final hud = find.byType(OculumLiteAllyHud);
    await tester.pumpWidget(
      MaterialApp(home: OculumLiteCoopPage(session: session)),
    );
    await tester.pump(const Duration(milliseconds: 24));
    final bounds = tester.getRect(hud);
    for (final ally in run.coopFighters) {
      final name = find.descendant(of: hud, matching: find.text(ally.name));
      expect(name, findsOne);
      expect(bounds.contains(tester.getCenter(name)), isTrue);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the ally HUD blocks Open for both actors during a trap rescue', (
    tester,
  ) async {
    final run = LiteRun(
      seed: 251,
      explorationRoutes: true,
      suspendedRoutes: true,
      hero: LiteHero.brigantePet,
      weapon: LiteWeapon.guanti,
      playerCount: 2,
    )..enemies.clear();
    final trap = run.suspendedTrapSites.first;
    run.position = trap - const Point(3.0, 0);
    run.oculum = run.maxOculum;
    run.addCoopFighter('iris', 'Iris', LiteHero.evasore, LiteWeapon.guanti);
    final ally = run.coopFighter('iris')!;
    ally.position = trap;
    ally.oculum = ally.maxOculum;
    run.setCoopControls('iris', const Point(0, 0), trap, attack: false);

    Future<void> showObservers() async {
      final replica = LiteRun.fromJson(run.toJson(includeEffects: true));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                SizedBox(
                  width: 150,
                  child: OculumLiteAllyHud(
                    run: run,
                    viewingAsHost: true,
                    compact: true,
                  ),
                ),
                SizedBox(
                  width: 150,
                  child: OculumLiteAllyHud(
                    run: replica,
                    viewingAsHost: false,
                    localFighter: replica.coopFighter('iris'),
                    compact: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    await showObservers();
    expect(find.textContaining('Open pronta'), findsNWidgets(2));

    run.step(.02);
    expect(run.briganteTrapMoving(0), isTrue);
    expect(run.briganteTrapMoving(ally.id), isTrue);
    expect(run.useOpen(trap), isFalse);
    await showObservers();
    expect(find.textContaining('Open pronta'), findsNothing);
    expect(find.textContaining('Open bloccata'), findsNWidgets(2));

    for (var step = 0; step < 25; step++) {
      run.step(.02);
    }
    expect(run.briganteTrapRescues, isEmpty);
    await showObservers();
    expect(find.textContaining('Open bloccata'), findsNothing);
    expect(find.textContaining('Open pronta'), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a guest sees only its allies from the latest Master frame', (
    tester,
  ) async {
    final run = _party(count: 3);
    final session = OculumLiteCoop(
      runId: 'ally-master-frame',
      localAccount: 'iris',
      send: (_) async => true,
    );
    addTearDown(session.dispose);
    final hud = find.byType(OculumLiteAllyHud);
    var frame = 0;
    void receive({List<Object>? conditions}) {
      session.receive(
        {
          'kind': 'playState',
          'runId': session.runId,
          'frame': ++frame,
          'world': {
            ...run.toJson(includeEffects: true),
            if (conditions != null) 'conditions': conditions,
          },
          'acks': <String, Object>{},
        },
        account: 'master',
        sessionId: 'host',
        verifiedMaster: true,
      );
    }

    run
      ..hp = 8
      ..shield = 11;
    receive(
      conditions: [
        ['ustione', 1, 2.0, .6],
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: OculumLiteCoopPage(session: session, hostName: 'Neris'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 24));
    expect(find.descendant(of: hud, matching: find.text('Neris')), findsOne);
    expect(find.descendant(of: hud, matching: find.text('Iris')), findsNothing);
    expect(find.descendant(of: hud, matching: find.text('Silas')), findsOne);
    expect(find.text('In pericolo · Ustione'), findsOne);

    run.hp = 0;
    receive();
    await tester.pump();
    expect(find.text('A terra'), findsOne);

    session.setTransportReady(false);
    await tester.pump();
    expect(find.text('Dati in attesa'), findsNWidgets(2));

    session.setTransportReady(true);
    run.hp = run.maxHp;
    receive();
    await tester.pump();
    expect(find.text('A terra'), findsNothing);
    expect(find.text('Dati in attesa'), findsNothing);
    expect(find.text('Scudo 11 · Open pronta'), findsOne);
    await tester.pumpWidget(const SizedBox());
  });
}

LiteRun _party({int count = 2}) {
  final run = LiteRun(
    seed: 251,
    hero: LiteHero.duplicatore,
    weapon: LiteWeapon.arco,
    playerCount: count,
  );
  for (final (account, name) in [
    ('iris', 'Iris'),
    if (count > 2) ('silas', 'Silas'),
    if (count > 3) ('lucio', 'Lucio'),
    if (count > 4) ('ines', 'Ines'),
    if (count > 5) ('lidia', 'Lidia'),
  ]) {
    run.addCoopFighter(account, name, LiteHero.evasore, LiteWeapon.arco);
    run.setCoopControls(
      account,
      const Point(0.0, 0.0),
      const Point(1.0, 0.0),
      attack: false,
    );
  }
  return run;
}
