import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _startingRun({int seed = 251, bool coop = false}) => LiteRun(
  seed: seed,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.arco,
  playerCount: coop ? 2 : 1,
  explorationRoutes: false,
  difficulty: LiteDifficulty.difficile,
);

LiteRun _secretAt(
  int depth, {
  int seed = 251,
  bool coop = false,
  bool clear = true,
}) {
  final frame = _startingRun(seed: seed, coop: coop).toJson()
    ..['stage'] = LiteRun.finalStage
    ..['thirdRoom'] = LiteThirdAct.rooms.length
    ..['thirdRoute'] = 2
    ..['stageClear'] = true
    ..['victorious'] = true
    ..['achievements'] = ['campagna-completata', 'atto-iii-completato'];
  final run = LiteRun.fromJson(frame);
  if (coop) {
    expect(
      run.addCoopFighter(
        'guest',
        'Guest',
        LiteHero.duplicatore,
        LiteWeapon.arco,
      ),
      isTrue,
    );
  }
  expect(run.enterSecretAct(), isTrue);
  while (run.secretDepth < depth) {
    _clear(run);
    run.position = LiteSecretAct.exit;
    expect(run.advanceSecretAct(remote: coop), isTrue);
  }
  if (clear) _clear(run);
  return run;
}

void _clear(LiteRun run) {
  for (var count = 0; !run.stageClear && count < 5; count++) {
    for (final enemy in run.enemies) {
      enemy.hp = 0;
    }
    run.step(.045);
  }
  expect(run.stageClear, isTrue);
}

void main() {
  test('secret campaign merchants sell the private Radar after the fight', () {
    final world = _secretAt(32, coop: true, clear: false);
    final guest = world.coopFighter('guest')!..obser = 200;
    const radar = LiteRestItem.radarSegreto;
    void connectGuest() {
      expect(
        world.setCoopControls(
          guest.account,
          const Point(0, 0),
          guest.position,
          attack: false,
        ),
        isTrue,
      );
    }

    guest.position = world.restStationPoint(LiteRestStation.merchant);
    connectGuest();
    expect(world.buyRestItem(radar, fighter: guest), isFalse);
    _clear(world);
    guest.position = world.restStationPoint(LiteRestStation.merchant);
    connectGuest();
    expect(world.canUseRestStation(LiteRestStation.merchant, guest), isTrue);
    final beforePurchase = guest.obser;
    expect(world.buyRestItem(radar, fighter: guest), isTrue);
    expect(guest.obser, beforePurchase - 200);
    expect(world.secretRadarChamber(), isNull);
    final chamber = world.secretRoomChamber!;
    final signal = world.secretRadarChamber(fighter: guest)!;
    expect(signal.left, chamber.left);
    expect(signal.top, chamber.top);
    expect(signal.right, chamber.right);
    expect(signal.bottom, chamber.bottom);
    final restored = LiteRun.fromJson(world.toJson());
    final restoredSignal = restored.secretRadarChamber(
      fighter: restored.coopFighter('guest'),
    );
    expect(restoredSignal?.left, signal.left);
    expect(restoredSignal?.bottom, signal.bottom);
    expect(restored.secretRoomRevealed, isFalse);
  });

  test(
    'paid boosts unlock in order and have a rising price within the same run',
    () {
      final run = _startingRun()
        ..restHub = true
        ..obser = 600;
      const item = LiteRestItem.irideAttrazione;
      final before = run.obserPullRadius();
      expect(run.restItemInStock(item), isFalse);
      expect(run.buyRestItem(item), isFalse);
      run.stage = 4;
      expect(run.paidMarketRankLimit(item), 1);
      expect(run.restPrice(item), 38);
      expect(run.buyRestItem(item), isTrue);
      expect(run.obserPullRadius(), closeTo(before + .6, 1e-8));
      expect(run.obser, 562);
      expect(run.buyRestItem(item), isFalse);
      run.stage = 14;
      expect(run.paidMarketRankLimit(item), 2);
      expect(run.restPrice(item), 64);
      expect(run.buyRestItem(item), isTrue);
      run.stage = 26;
      expect(run.paidMarketRankLimit(item), 3);
      expect(run.buyRestItem(item), isTrue);
      expect(run.buyRestItem(item), isFalse);
      expect(run.obser, 408);
      expect(run.obserPullRadius(), closeTo(before + 1.8, 1e-8));
      expect(run.powerRank(LitePowerUp.irideVorace), 0);
      final restored = LiteRun.fromJson(run.toJson());
      expect(restored.paidMarketRank(item), 3);
      expect(restored.obser, run.obser);
      expect(restored.obserPullRadius(), closeTo(run.obserPullRadius(), 1e-8));
    },
  );

  test(
    'secret rest stock opens after a clear, varies by seed, and persists',
    () {
      final floor = _secretAt(6, clear: false);
      expect(floor.secretMarketOpen, isFalse);
      expect(floor.restStations, isEmpty);
      _clear(floor);
      expect(floor.secretMarketOpen, isTrue);
      final stock = LiteRestItem.values
          .where(
            (item) =>
                floor.isPaidMarketBoost(item) && floor.restItemInStock(item),
          )
          .toList();
      expect(stock, hasLength(2));
      final restored = LiteRun.fromJson(floor.toJson());
      expect(restored.restStations, floor.restStations);
      expect(
        LiteRestItem.values.where(
          (item) =>
              restored.isPaidMarketBoost(item) &&
              restored.restItemInStock(item),
        ),
        stock,
      );
      expect(_secretAt(6, seed: 252).restStations, isNot(floor.restStations));
    },
  );

  test('before Iridefice both counters exist and a guest can pay once for the party', () {
    final world = _secretAt(32, coop: true);
    final fighter = world.coopFighter('guest')!;
    fighter.position = world.restStationPoint(LiteRestStation.forge);
    expect(
      world.setCoopControls('guest', const Point(0, 0), fighter.position, attack: false),
      isTrue,
    );
    expect(
      world.restStations,
      containsAll([LiteRestStation.forge, LiteRestStation.merchant]),
    );
    expect(world.restStationNearby(fighter), LiteRestStation.forge);
    expect(world.restStations, isNotEmpty);
    const item = LiteRestItem.sigilloDelloScudo;
    world.obser = 55;
    fighter.obser = 550;
    final fee = world.restPrice(item, fighter: fighter);
    final hostShield = world.shield, guestShield = fighter.shield;
    final hostWorld = OculumLiteCoop(
      runId: 'rest-test',
      localAccount: 'master',
      authority: world,
      send: (_) async => true,
    );
    addTearDown(hostWorld.dispose);
    for (var input = 1; input < 3; input++) {
      hostWorld.receive(
        {
          'runId': 'rest-test',
          'kind': 'playInput',
          'stage': world.stage,
          'arena': world.inputArena,
          'input': input,
          'move': [0, 0],
          'aim': [62.6, 21.1],
          'restAction': {'id': 1, 'kind': 'buy', 'item': item.name},
        },
        account: 'guest',
        sessionId: 'guest-seat',
        verifiedMaster: false,
      );
    }
    expect(world.paidMarketRank(item), 1);
    expect(world.obser, 55);
    expect(fighter.obser, 550 - fee);
    expect(world.shield, hostShield + 5);
    expect(fighter.shield, guestShield + 5);
    final restored = LiteRun.fromJson(world.toJson(includeEffects: true));
    expect(restored.paidMarketRank(item), 1);
    expect(restored.coopFighter('guest')!.obser, 550 - fee);
    restored.position = LiteSecretAct.exit;
    expect(restored.advanceSecretAct(remote: true), isTrue);
    expect(restored.secretDepth, 33);
    expect(restored.secretMarketOpen, isFalse);
    expect(restored.paidMarketRank(item), 1);
    expect(restored.restStations, isEmpty);
  });
}
