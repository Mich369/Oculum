import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/pages/oculum_lite_coop_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('leaving the co-op page sends the final neutral input', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final world = LiteRun(
      seed: 251,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      playerCount: 2,
    )..addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco);
    final inputs = <Map<String, dynamic>>[];
    final session = OculumLiteCoop(
      runId: 'page-release',
      localAccount: 'guest',
      send: (packet) async {
        if (packet['kind'] == 'playInput') inputs.add(packet);
        return true;
      },
    );
    addTearDown(session.dispose);
    session.receive(
      {
        'kind': 'playState',
        'runId': session.runId,
        'frame': 1,
        'world': world.toJson(includeEffects: true),
        'acks': <String, Object>{},
      },
      account: 'master',
      sessionId: 'master',
      verifiedMaster: true,
    );
    await tester.pumpWidget(
      MaterialApp(home: OculumLiteCoopPage(session: session)),
    );
    await tester.pump(const Duration(milliseconds: 24));
    session.move = const Point(1, 0);
    expect(inputs.last['move'], [1, 0]);
    await tester.pumpWidget(const SizedBox());
    expect(session.active, isFalse);
    expect(inputs.last['move'], [0, 0]);
  });

  for (final reconnect in [false, true]) {
    for (final mode in [
      'new key',
      'held drag',
      'released',
      'background',
      'lost focus',
    ]) {
      testWidgets(
        'touch movement after ${reconnect ? 'transport rejoin' : 'Master change'} '
        'handles $mode',
        (tester) async {
          SharedPreferences.setMockInitialValues({});
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          addTearDown(
            () => tester.binding.handleAppLifecycleStateChanged(
              AppLifecycleState.resumed,
            ),
          );
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final world =
              LiteRun(
                seed: 251,
                hero: LiteHero.evasore,
                weapon: LiteWeapon.arco,
                playerCount: 2,
              )..addCoopFighter(
                'guest',
                'Ospite',
                LiteHero.evasore,
                LiteWeapon.arco,
              );
          final inputs = <Map<String, dynamic>>[];
          final session = OculumLiteCoop(
            runId: 'rejoin-held-touch',
            localAccount: 'guest',
            localSessionId: 'guest-seat',
            send: (packet) async {
              if (packet['kind'] == 'playInput') inputs.add(packet);
              return true;
            },
          );
          addTearDown(session.dispose);
          void frame(int epoch, int sequence) => session.receive(
            {
              'kind': 'playState',
              'runId': session.runId,
              'epoch': epoch,
              'frame': sequence,
              'arenaRevision': 0,
              'world': world.toJson(includeEffects: true),
              'acks': <String, Object>{},
            },
            account: 'master',
            sessionId: 'master-$epoch',
            verifiedMaster: true,
          );
          frame(0, 1);
          await tester.pumpWidget(
            MaterialApp(home: OculumLiteCoopPage(session: session)),
          );
          await tester.pump(const Duration(milliseconds: 24));
          final center = tester.getCenter(find.byIcon(Icons.control_camera));
          TestGesture? finger;
          if (mode != 'new key') {
            finger = await tester.startGesture(center + const Offset(40, 0));
          }
          if (reconnect) {
            session.setTransportReady(false);
            session.setTransportReady(true);
          } else {
            session.adoptAuthority(1);
          }
          await tester.pump(const Duration(milliseconds: 24));
          if (mode == 'new key') {
            await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
            expect(session.move, const Point<double>(1, 0));
          } else if (mode == 'released') {
            await finger!.up();
          } else if (mode == 'background') {
            tester.binding.handleAppLifecycleStateChanged(
              AppLifecycleState.inactive,
            );
          } else if (mode == 'lost focus') {
            FocusManager.instance.primaryFocus?.unfocus();
            await tester.pump();
          }
          final stillHeld = mode == 'new key' || mode == 'held drag';
          inputs.clear();
          frame(reconnect ? 0 : 1, reconnect ? 2 : 1);
          await tester.pump();
          expect(
            session.move,
            stillHeld ? const Point<double>(1, 0) : const Point<double>(0, 0),
          );
          if (stillHeld) {
            expect(
              inputs.any((packet) => (packet['move'] as List)[0] == 1),
              isTrue,
            );
          }
          if (mode == 'new key') {
            await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
            expect(session.move, const Point<double>(0, 0));
          } else if (mode != 'released') {
            await finger!.up();
            expect(session.move, const Point<double>(0, 0));
          }
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }

  for (final reconnect in [false, true]) {
    testWidgets(
      'a different arena clears touch movement ${reconnect ? 'during reconnect' : 'without reconnect'}',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final world = LiteRun(
          seed: 251,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          playerCount: 2,
        )..addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco);
        final session = OculumLiteCoop(
          runId: 'rejoin-another-arena',
          localAccount: 'guest',
          send: (_) async => true,
        );
        addTearDown(session.dispose);
        void frame(int epoch, int sequence) => session.receive(
          {
            'kind': 'playState',
            'runId': session.runId,
            'epoch': epoch,
            'frame': sequence,
            'arenaRevision': 0,
            'world': world.toJson(includeEffects: true),
            'acks': <String, Object>{},
          },
          account: 'master',
          sessionId: 'master-$epoch',
          verifiedMaster: true,
        );
        frame(0, 1);
        await tester.pumpWidget(
          MaterialApp(home: OculumLiteCoopPage(session: session)),
        );
        await tester.pump(const Duration(milliseconds: 24));
        final center = tester.getCenter(find.byIcon(Icons.control_camera));
        final finger = await tester.startGesture(center + const Offset(40, 0));
        expect(session.move, const Point<double>(1, 0));
        if (reconnect) {
          session.adoptAuthority(1);
          await tester.pump(const Duration(milliseconds: 24));
        }
        world.stage = 1;
        frame(reconnect ? 1 : 0, reconnect ? 1 : 2);
        await tester.pump();
        expect(session.move, const Point<double>(0, 0));
        await finger.moveBy(const Offset(8, 0));
        expect(session.move, const Point<double>(0, 0));
        await finger.up();
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
