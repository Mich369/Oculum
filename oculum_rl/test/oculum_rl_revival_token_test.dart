import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _run({int players = 1}) =>
    LiteRun(
        seed: 104,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        difficulty: LiteDifficulty.difficile,
        playerCount: players,
      )
      ..enemies.clear()
      ..obstacles.clear()
      ..stageClear = true;

LiteRun _reload(LiteRun run) => LiteRun.fromJson(run.toJson());

void _shoot(
  LiteRun run,
  Point<double> target,
  double damage, {
  bool banditCapture = false,
}) {
  run.projectiles.add(
    LiteProjectile(
      position: target,
      direction: const Point(1, 0),
      speed: 6,
      remaining: 3,
      damage: damage,
      fromEnemy: true,
      kind: LiteProjectileKind.solarRay,
      banditCapture: banditCapture,
    ),
  );
  run.step(.02);
}

void _waitOutProtection(LiteRun run) {
  for (var i = 0; i < 12; i++) {
    run.step(.2);
  }
}

void _keepGuestPresent(LiteRun run, {bool rescue = false}) {
  run.setCoopControls(
    'guest',
    const Point(0, 0),
    run.position,
    attack: false,
    rescue: rescue,
  );
}

void _stepCoop(LiteRun run, double seconds, {bool guestRescue = false}) {
  while (seconds > 1e-9) {
    final batch = min(seconds, .2);
    _keepGuestPresent(run, rescue: guestRescue);
    run.step(batch);
    seconds -= batch;
  }
}

LiteRun _duo() {
  final run = _run(players: 2)
    ..position = const Point(8, 6)
    ..shield = 0;
  expect(
    run.addCoopFighter(
      'guest',
      'Ospite',
      LiteHero.duplicatore,
      LiteWeapon.arco,
    ),
    isTrue,
  );
  run.coopFighter('guest')!
    ..position = const Point(9.7, 6)
    ..shield = 0;
  _keepGuestPresent(run);
  return run;
}

void main() {
  const token = LiteRestItem.token;

  test('token prices compound individually and survive the co-op checkpoint', () {
    var run = _duo()
      ..restHub = true
      ..obser = 1000;
    var guest = run.coopFighter('guest')!..obser = 1000;
    int guestPrice() => run.restPrice(token, fighter: guest);

    expect(run.restPrice(token), 180);
    expect(guestPrice(), 180);
    expect(run.buyRestItem(token), isTrue);
    expect(run.restPrice(token), 225);
    expect(guestPrice(), 189);
    expect(run.buyRestItem(token), isFalse);
    expect(guestPrice(), 189);
    expect(run.buyRestItem(token, fighter: guest), isTrue);
    expect(guest.obser, 811);
    expect(run.restPrice(token), 237);
    expect(guestPrice(), 237);

    run = _reload(run);
    guest = run.coopFighter('guest')!;
    _keepGuestPresent(run);
    expect(run.restPrice(token), 237);
    expect(guestPrice(), 237);

    run.supply.token = false;
    expect(run.buyRestItem(token), isTrue);
    expect(run.obser, 583);
    expect(run.restPrice(token), 296);
    expect(guestPrice(), 249);
  });

  test('a refused solo token purchase never changes the quote', () {
    final run = _run()
      ..restHub = true
      ..obser = 179;
    expect(run.buyRestItem(token), isFalse);
    expect(run.restPrice(token), 180);
    run.obser = 1000;
    expect(run.buyRestItem(token), isTrue);
    expect(run.restPrice(token), 225);

    run.supply.token = false;
    expect(run.buyRestItem(token), isTrue);
    expect(run.restPrice(token), 282);
  });

  test(
    'classic merchant sells the real token and the fatal charge stays spent',
    () {
      var run = _run();
      run.obser = 179;
      run.position = run.shopPosition;
      expect(run.interact(), isTrue);
      expect(run.shopOpen, isTrue);
      expect(run.buyRestItem(token), isFalse);
      expect(run.obser, 179);
      run.obser = 400;
      expect(run.buyRestItem(token), isTrue);
      expect(run.buyRestItem(token), isFalse);
      expect(run.obser, 220);

      run.closeShop();
      run.position = const Point(9, 6);
      run.shield = 0;
      run = _reload(run);
      expect(run.supply.token, isTrue);
      _shoot(run, run.position, 2);
      expect(run.supply.token, isTrue);
      expect(run.hp, lessThan(run.maxHp));
      _waitOutProtection(run);
      _shoot(run, run.position, 10000);
      expect(run.hp, closeTo(run.maxHp * .35, 1e-8));
      expect(run.livesRemaining, 0);
      expect(run.supply.token, isFalse);
      expect(run.dead, isFalse);

      run = _reload(run);
      expect(run.supply.token, isFalse);
      _shoot(run, run.position, 10000);
      expect(run.hp, closeTo(run.maxHp * .35, 1e-8));
      _waitOutProtection(run);
      _shoot(run, run.position, 10000);
      expect(run.dead, isTrue);
    },
  );

  test(
    'rest merchant continues to require access and debits the token once',
    () {
      final run = _run()..obser = 400;
      expect(run.buyRestItem(token), isFalse);
      run.restHub = true;
      expect(run.buyRestItem(token), isTrue);
      expect(run.supply.token, isTrue);
      expect(run.obser, 220);
      expect(run.buyRestItem(token), isFalse);
      expect(run.obser, 220);
    },
  );

  test('authoritative coop orders and consumes each revival on its owner', () {
    final run = _run(players: 2)
      ..restHub = true
      ..obser = 400;
    expect(
      run.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.duplicatore,
        LiteWeapon.arco,
      ),
      isTrue,
    );
    final guest = run.coopFighter('guest')!..obser = 400;
    final hostSession = OculumLiteCoop(
      runId: 'token-run',
      localAccount: 'host',
      authority: run,
      epoch: 1,
      send: (_) async => true,
    );
    final guestSession = OculumLiteCoop(
      runId: hostSession.runId,
      localAccount: 'guest',
      epoch: hostSession.epoch,
      send: (_) async => true,
    );
    addTearDown(hostSession.dispose);
    addTearDown(guestSession.dispose);

    void order(int input, int action, int quote) => hostSession.receive(
      {
        'kind': 'playInput',
        'runId': hostSession.runId,
        'epoch': hostSession.epoch,
        'input': input,
        'stage': run.stage,
        'arena': run.inputArena,
        'move': [0, 0],
        'aim': [16, 14],
        'restAction': {
          'id': action,
          'kind': 'buy',
          'item': token.name,
          'quotedPrice': quote,
        },
      },
      account: 'guest',
      sessionId: 'guest-session',
      verifiedMaster: false,
    );
    void replicate(int frame) => guestSession.receive(
      {
        'kind': 'playState',
        'runId': hostSession.runId,
        'epoch': hostSession.epoch,
        'frame': frame,
        'world': run.toJson(includeEffects: true),
      },
      account: 'host',
      sessionId: 'host-session',
      verifiedMaster: true,
    );

    hostSession.buyRestItem(token);
    expect(run.supply.token, isTrue);
    expect(run.obser, 220);
    expect(guest.supply.token, isFalse);
    order(1, 1, 180);
    expect(guest.supply.token, isFalse);
    expect(guest.obser, 400);
    order(2, 2, 189);
    order(3, 2, 189);
    expect(guest.obser, 211);
    expect(guest.supply.token, isTrue);
    replicate(1);
    expect(guestSession.run!.supply.token, isTrue);
    expect(guestSession.localFighter!.supply.token, isTrue);
    expect(
      guestSession.run!.restPrice(token, fighter: guestSession.localFighter),
      237,
    );

    run
      ..restHub = false
      ..position = const Point(8, 5)
      ..shield = 0;
    guest
      ..position = const Point(10, 12)
      ..shield = 0;
    _shoot(run, guest.position, 10000);
    expect(guest.hp, 0);
    expect(guest.supply.token, isTrue);
    expect(run.revivalTokenRemaining(guest), closeTo(12, .03));
    _stepCoop(run, 4);
    replicate(2);
    final replica = guestSession.run!;
    final replicaGuest = guestSession.localFighter!;
    expect(replicaGuest.supply.token, isTrue);
    expect(
      replica.revivalTokenRemaining(replicaGuest),
      closeTo(run.revivalTokenRemaining(guest), 1e-8),
    );

    final restored = _reload(run);
    final restoredGuest = restored.coopFighter('guest')!;
    _stepCoop(restored, restored.revivalTokenRemaining(restoredGuest) - .1);
    expect(restoredGuest.hp, 0);
    expect(restoredGuest.supply.token, isTrue);
    _stepCoop(restored, .12);
    expect(restoredGuest.hp, closeTo(restoredGuest.maxHp * .35, 1e-8));
    expect(restoredGuest.supply.token, isFalse);
    expect(restored.supply.token, isTrue);
    expect(_reload(restored).coopFighter('guest')!.supply.token, isFalse);

    _stepCoop(run, run.revivalTokenRemaining(guest) + .02);
    replicate(3);
    expect(guestSession.localFighter!.supply.token, isFalse);
    expect(guestSession.run!.supply.token, isTrue);

    _shoot(run, run.position, 10000);
    expect(run.hp, 0);
    expect(run.supply.token, isTrue);
    _stepCoop(run, run.revivalTokenRemaining() - .1);
    expect(run.hostDown, isTrue);
    _stepCoop(run, .12);
    expect(run.hp, closeTo(run.maxHp * .35, 1e-8));
    expect(run.supply.token, isFalse);
  });

  for (final downHost in [true, false]) {
    test(
      'manual rescue at the deadline saves the ${downHost ? "host" : "guest"} token',
      () {
        final run = _duo();
        final guest = run.coopFighter('guest')!;
        final downed = downHost ? null : guest;
        final rescuer = downHost ? guest : null;
        final pack = downed?.supply ?? run.supply;
        pack.token = true;
        _shoot(run, downed?.position ?? run.position, 10000);
        _stepCoop(
          run,
          run.revivalTokenRemaining(downed) - LiteRun.rescueDuration,
        );
        expect(
          run.revivalTokenRemaining(downed),
          closeTo(LiteRun.rescueDuration, .001),
        );
        expect(run.beginRescue(rescuer), isTrue);
        _stepCoop(run, LiteRun.rescueDuration, guestRescue: downHost);
        expect(downed?.hp ?? run.hp, greaterThan(0));
        expect(pack.token, isTrue);
        expect(run.revivalTokenRemaining(downed), 0);
        _stepCoop(run, .1);
        expect(pack.token, isTrue);
      },
    );
  }

  test('changing floor keeps the pending charge and remaining time', () {
    final run = _duo();
    final guest = run.coopFighter('guest')!..supply.token = true;
    _shoot(run, guest.position, 10000);
    final remaining = run.revivalTokenRemaining(guest);
    expect(remaining, greaterThan(0));
    expect(run.advanceCoop(LiteBiome.foresta), isTrue);
    expect(run.stage, 1);
    expect(guest.hp, 0);
    expect(guest.supply.token, isTrue);
    expect(run.revivalTokenRemaining(guest), closeTo(remaining, 1e-8));
  });

  test('the last pending token prevents a party wipe or Bandit capture', () {
    final run = _duo();
    final guest = run.coopFighter('guest')!..supply.token = true;
    _shoot(run, run.position, 10000, banditCapture: true);
    _shoot(run, guest.position, 10000, banditCapture: true);
    expect(run.hostDown, isTrue);
    expect(guest.hp, 0);
    expect(run.inBanditEscape, isFalse);
    expect(run.dead, isFalse);
    expect(guest.supply.token, isTrue);

    final restored = _reload(run);
    final restoredGuest = restored.coopFighter('guest')!;
    _stepCoop(restored, restored.revivalTokenRemaining(restoredGuest) + .02);
    expect(restoredGuest.hp, closeTo(restoredGuest.maxHp * .35, 1e-8));
    expect(restoredGuest.supply.token, isFalse);
    expect(restored.inBanditEscape, isFalse);
    expect(restored.dead, isFalse);
  });
}
