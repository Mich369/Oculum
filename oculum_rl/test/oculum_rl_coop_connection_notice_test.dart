import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/pages/oculum_lite_coop_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _account = 'ospite-qa';
const _lost = 'Connessione interrotta. Riconnessione in corso…';
const _waiting = 'Collegamento ripristinato. Attendo la partita del Master…';
const _seat = 'Rientro in corso · attendo conferma del Master';
const _remote = 'Anna · collegamento interrotto';

LiteRun _world() =>
    LiteRun(
      seed: 251,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      playerCount: 2,
    )..addCoopFighter(
      _account,
      'Anna',
      LiteHero.scostubandito,
      LiteWeapon.fucileScostubandito,
    );

void main() {
  testWidgets('the Master sees who lost connection without pausing the run', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final world = _world();
    final fighter = world.coopFighter(_account)!;
    void refreshInput() => world.setCoopControls(
      _account,
      const Point(0, 0),
      fighter.position,
      attack: false,
    );
    refreshInput();
    final host = OculumLiteCoop(
      runId: 'connection-notice',
      localAccount: 'master',
      authority: world,
      send: (_) async => true,
    );
    addTearDown(host.dispose);
    await tester.pumpWidget(
      MaterialApp(home: OculumLiteCoopPage(session: host)),
    );
    await tester.pump(const Duration(milliseconds: 24));
    expect(find.text(_remote), findsNothing);
    world.suspendCoopControls();
    await tester.pump(const Duration(milliseconds: 24));
    expect(find.text(_remote), findsOneWidget);
    expect(host.canAct, isTrue);
    expect(host.pausedByHost, isFalse);
    expect(world.hostDown, isFalse);
    refreshInput();
    await tester.pump(const Duration(milliseconds: 24));
    expect(find.text(_remote), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the guest distinguishes no link, no frame and a restored seat', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final world = _world();
    final fighter = world.coopFighter(_account)!
      ..ownedWeapons.add(LiteWeapon.spadaScudo)
      ..obser = 31;
    final actorId = fighter.id;
    final guest = OculumLiteCoop(
      runId: 'connection-notice',
      localAccount: _account,
      send: (_) async => true,
    );
    addTearDown(guest.dispose);
    void frame(int sequence) => guest.receive(
      {
        'kind': 'playState',
        'runId': guest.runId,
        'frame': sequence,
        'world': world.toJson(includeEffects: true),
      },
      account: 'master',
      sessionId: 'host',
      verifiedMaster: true,
    );
    frame(1);
    await tester.pumpWidget(
      MaterialApp(home: OculumLiteCoopPage(session: guest)),
    );
    await tester.pump(const Duration(milliseconds: 24));
    guest.setTransportReady(false);
    await tester.pump();
    expect(find.text(_lost), findsOneWidget);
    expect(guest.canAct, isFalse);
    guest.setTransportReady(true);
    await tester.pump();
    expect(find.text(_waiting), findsOneWidget);
    world.suspendCoopControls();
    frame(2);
    await tester.pump();
    expect(find.text(_waiting), findsNothing);
    expect(find.text(_seat), findsOneWidget);
    expect(guest.canAct, isTrue, reason: 'input still reaches the Master');
    world.setCoopControls(
      _account,
      const Point(0, 0),
      fighter.position,
      attack: false,
    );
    frame(3);
    await tester.pump();
    expect(find.text(_seat), findsNothing);
    expect(find.text(_remote), findsNothing);
    expect(guest.localFighter!.id, actorId);
    expect(guest.localFighter!.obser, 31);
    expect(guest.localFighter!.ownedWeapons, contains(LiteWeapon.spadaScudo));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
