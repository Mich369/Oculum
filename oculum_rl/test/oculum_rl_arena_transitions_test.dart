import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _coopField({LiteWeapon weapon = LiteWeapon.guanti}) {
  final run = LiteRun(
    seed: 251,
    hero: LiteHero.duplicatore,
    weapon: LiteWeapon.guanti,
    biome: LiteBiome.campo,
    playerCount: 2,
  );
  expect(
    run.addCoopFighter('guest', 'Ospite', LiteHero.ashley, weapon),
    isTrue,
  );
  return run;
}

void _clearAtPortal(LiteRun run) {
  run
    ..enemies.clear()
    ..stageClear = true
    ..position = run.portalPosition;
}

void main() {
  test('a guest dash from the old floor never crosses the portal', () {
    final run = _coopField();
    final [near, far] = run.dashPads;
    final guest = run.coopFighter('guest')!..position = near;
    expect(
      run.setCoopControls(
        'guest',
        const Point(0, 0),
        far,
        attack: false,
        dash: true,
      ),
      isTrue,
    );
    expect(run.toJson()['padDashes'], isNotEmpty);
    _clearAtPortal(run);
    expect(run.advanceCoop(LiteBiome.foresta), isTrue);
    final spawn = guest.position;
    for (var frame = 0; frame < 45; frame++) {
      run.step(1 / 120);
    }
    expect(guest.position, spawn);
    expect(run.toJson()['padDashes'], isNull);
    expect(
      run.achievements.where((key) => key.startsWith('passaggio-scatto-')),
      isEmpty,
    );
  });

  test(
    'the supply room cancels a guest move carried from the cleared floor',
    () {
      final run = _coopField()..stage = 5;
      final guest = run.coopFighter('guest')!;
      expect(
        run.setCoopControls(
          'guest',
          const Point(1, 0),
          const Point(11, 11),
          attack: true,
        ),
        isTrue,
      );
      _clearAtPortal(run);
      expect(run.enterRestHub(), isTrue);
      expect(guest.firing, isFalse);
      expect(guest.movement, const Point(0, 0));
      expect(run.toJson()['padDashes'], isNull);
    },
  );

  test('a retried action can release movement without replaying the dash', () {
    final run = _coopField();
    final guest = run.coopFighter('guest')!;
    final session = OculumLiteCoop(
      runId: 'control-retry',
      localAccount: 'master',
      send: (_) async => true,
      authority: run,
    );
    addTearDown(session.dispose);

    void input(int action, int control, double dx, {bool block = false}) {
      session.receive(
        {
          'kind': 'playInput',
          'runId': 'control-retry',
          'stage': run.stage,
          'arena': run.inputArena,
          'input': action,
          'control': control,
          'move': [dx, 0],
          'aim': [12, 11],
          'dash': true,
          'block': block,
        },
        account: 'guest',
        sessionId: 'device',
        verifiedMaster: false,
      );
    }

    input(1, 1, .25, block: true);
    expect(guest.movement, const Point(.25, 0));
    expect(guest.blocking, isTrue);
    final first = run.burstTraceFor(guest.id)!;
    input(1, 3, 0);
    expect(guest.movement, const Point(0, 0));
    expect(guest.blocking, isFalse);
    input(1, 2, 1, block: true);
    expect(guest.movement, const Point(0, 0));
    expect(guest.blocking, isFalse);

    for (var i = 0; i < 6; i++) {
      run.step(.21);
    }
    input(1, 4, -.5);
    expect(guest.movement, const Point(-.5, 0));
    expect(run.burstTraceFor(guest.id), isNot(same(first)));
    expect(run.burstTraceFor(guest.id)?.startedAt, isNot(run.time));
  });

  test('partial joystick movement is distinct from a full run', () {
    final slow = _coopField();
    final fast = _coopField();
    final slowGuest = slow.coopFighter('guest')!;
    final fastGuest = fast.coopFighter('guest')!;
    final from = slowGuest.position;
    const aim = Point<double>(12, 11);
    slow.setCoopControls('guest', const Point(.25, 0), aim, attack: false);
    fast.setCoopControls('guest', const Point(1, 0), aim, attack: false);
    slow.step(.1);
    fast.step(.1);
    final full = (fastGuest.position - from).magnitude;
    expect(full, greaterThan(0));
    expect((slowGuest.position - from).magnitude, closeTo(full / 4, 1e-6));
  });

  test('a coop Art obeys the block in its own packet and spends only once', () {
    final run = _coopField();
    final guest = run.coopFighter('guest')!;
    guest.supply.art = LiteLearnedArt.plasma;
    final before = guest.oculum;
    final session = OculumLiteCoop(
      runId: 'test',
      localAccount: 'master',
      send: (_) async => true,
      authority: run,
    );
    addTearDown(session.dispose);

    void press(int input, int action, {required bool block}) {
      session.receive(
        {
          'kind': 'playInput',
          'runId': 'test',
          'stage': run.stage,
          'arena': run.inputArena,
          'input': input,
          'move': [0, 0],
          'aim': [12, 11],
          'attack': false,
          'block': block,
          'restAction': {'kind': 'art', 'item': '', 'id': action},
        },
        account: 'guest',
        sessionId: 'device',
        verifiedMaster: false,
      );
    }

    press(1, 1, block: true);
    expect(guest.blocking, isTrue);
    expect(guest.oculum, before);
    expect(run.projectiles, isEmpty);

    press(2, 2, block: false);
    expect(guest.blocking, isFalse);
    expect(run.projectiles.single.kind, LiteProjectileKind.plasma);
    expect(guest.oculum, before - LiteLearnedArt.plasma.cost);

    guest.supply.artCooldown = 0;
    press(3, 2, block: false);
    expect(run.projectiles, hasLength(1));
    expect(guest.oculum, before - LiteLearnedArt.plasma.cost);
  });
}
