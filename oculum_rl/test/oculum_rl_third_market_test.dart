import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

import '../tool/misura-superficie.dart' show canReachFromEntrance;

LiteRun _third(int seed) {
  final run = LiteRun(
    seed: seed,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    explorationRoutes: true,
    suspendedRoutes: true,
    compassChambers: true,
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

void _goToRoom(LiteRun run, int room) {
  while (run.thirdRoom < room) {
    run
      ..stageClear = true
      ..position = run.portalPosition;
    expect(run.advanceThirdAct(), isTrue);
  }
}

void main() {
  test('the forge unlocks its two offers only after the room is cleared', () {
    final run = _third(251);
    run.position = run.thirdMarket!.$2;
    run.obser = 600;
    for (final item in [
      LiteRestItem.falceFunerys,
      LiteRestItem.incisoDelleSchegge,
    ]) {
      expect(run.thirdMarketOfferLocked(item), isTrue);
      expect(run.restItemInStock(item), isFalse);
      expect(run.buyRestItem(item), isFalse);
    }
    expect(run.obser, 600);
    expect(run.restItemInStock(LiteRestItem.chakram), isTrue);
    for (final enemy in run.enemies) {
      enemy.hp = 0;
    }
    run.step(.01);
    expect(run.stageClear, isTrue);
    final restored = LiteRun.fromJson(run.toJson());
    expect(restored.restItemInStock(LiteRestItem.falceFunerys), isTrue);
    expect(restored.restItemInStock(LiteRestItem.incisoDelleSchegge), isTrue);
    final balance = restored.obser;
    expect(restored.buyRestItem(LiteRestItem.falceFunerys), isTrue);
    expect(restored.obser, balance - LiteRestItem.falceFunerys.basePrice);
  });

  test(
    'the Master rejects an early guest purchase then accepts it after victory',
    () {
      final run = _third(251);
      _goToRoom(run, 9);
      final guest = run.coopFighter('guest')!
        ..position = run.thirdMarket!.$2
        ..obser = 600;
      final host = OculumLiteCoop(
        runId: 'third-stock',
        localAccount: 'master',
        authority: run,
        send: (_) async => true,
      );
      addTearDown(host.dispose);
      const item = LiteRestItem.falciLunari;
      void buy(int input, int actionId) => host.receive(
        {
          'runId': host.runId,
          'kind': 'playInput',
          'stage': run.stage,
          'arena': run.inputArena,
          'input': input,
          'move': [0, 0],
          'aim': [guest.position.x, guest.position.y],
          'restAction': {'id': actionId, 'kind': 'buy', 'item': item.name},
        },
        account: guest.account,
        sessionId: 'guest',
        verifiedMaster: false,
      );
      final old = LiteRun.fromJson(run.toJson()..remove('thirdMarket'));
      expect(old.restItemInStock(item), isTrue);
      expect(run.restItemInStock(item), isFalse);
      expect(run.restItemInStock(LiteRestItem.sigilloDelRiflusso), isFalse);
      final hostBalance = run.obser;
      buy(1, 1);
      expect(guest.obser, 600);
      for (final enemy in run.enemies) {
        enemy.hp = 0;
      }
      run.step(.01);
      expect(run.stageClear, isTrue);
      final guestBalance = guest.obser;
      final clearedHostBalance = run.obser;
      expect(clearedHostBalance, greaterThan(hostBalance));
      expect(run.restItemInStock(item), isTrue);
      expect(run.restItemInStock(LiteRestItem.sigilloDelRiflusso), isTrue);
      buy(2, 2);
      buy(3, 2);
      expect(guest.obser, guestBalance - item.basePrice);
      expect(run.obser, clearedHostBalance);
    },
  );

  test('regional purchases survive reconnect and a new Master epoch', () {
    final run = _third(251);
    _goToRoom(run, 9);
    for (final enemy in run.enemies) {
      enemy.hp = 0;
    }
    run.step(.01);
    expect(run.stageClear, isTrue);
    final guest = run.coopFighter('guest')!
      ..position = run.thirdMarket!.$2
      ..obser = 200
      ..supply.scrolls.remove(LiteScroll.falciLunari);
    final masterBalance = run.obser;
    const item = LiteRestItem.falciLunari;
    final host = OculumLiteCoop(
      runId: 'third-reconnect',
      localAccount: 'master',
      authority: run,
      send: (_) async => true,
    );
    addTearDown(host.dispose);

    Map<String, dynamic> order(int epoch, int input, int action) => {
      'runId': host.runId,
      'kind': 'playInput',
      'epoch': epoch,
      'stage': run.stage,
      'arena': run.inputArena,
      'input': input,
      'move': [0, 0],
      'aim': [guest.position.x, guest.position.y],
      'restAction': {'id': action, 'kind': 'buy', 'item': item.name},
    };
    void receive(
      OculumLiteCoop master,
      Map<String, dynamic> packet,
      String seat,
    ) => master.receive(
      packet,
      account: guest.account,
      sessionId: seat,
      verifiedMaster: false,
    );
    final original = order(host.epoch, 1, 1);
    receive(host, original, 'guest-seat');
    final paid = 200 - item.basePrice;
    expect(guest.obser, paid);
    expect(guest.supply.scrolls[LiteScroll.falciLunari], 1);

    receive(host, order(host.epoch, 2, 2), 'different-seat');
    expect(guest.obser, paid, reason: 'An active seat cannot be replaced');
    run.suspendCoopControls();
    expect(guest.connected, isFalse);
    receive(host, order(host.epoch, 2, 1), 'guest-seat');
    expect(guest.connected, isTrue);
    expect(guest.obser, paid, reason: 'New input, same transaction ID');
    expect(guest.supply.scrolls[LiteScroll.falciLunari], 1);

    final frame = jsonDecode(
      jsonEncode(run.toJson(includeEffects: true)),
    ) as Map<String, dynamic>;
    final restored = LiteRun.fromJson(frame);
    final buyer = restored.coopFighter(guest.account)!;
    expect(restored.thirdMarket, run.thirdMarket);
    expect(restored.restItemInStock(item), isTrue);
    expect(buyer.obser, paid);
    expect(buyer.supply.scrolls[LiteScroll.falciLunari], 1);
    final resumedHost = OculumLiteCoop(
      runId: host.runId,
      localAccount: 'master',
      authority: restored,
      epoch: host.epoch + 1,
      send: (_) async => true,
    );
    addTearDown(resumedHost.dispose);
    receive(resumedHost, original, 'guest-seat');
    expect(buyer.obser, paid, reason: 'Previous Master epoch');
    receive(resumedHost, order(resumedHost.epoch, 1, 1), 'rejoined-seat');
    expect(buyer.obser, paid - item.basePrice);
    expect(buyer.supply.scrolls[LiteScroll.falciLunari], 2);
    expect(restored.obser, masterBalance);
  });

  for (final seed in [67, 251, 72241, 41119]) {
    test(
      'seed $seed keeps all three new counters grounded and preserves old frames',
      () {
        final run = _third(seed);
        final sites = <Point<double>>{};
        for (final (room, station, item) in const [
          (1, LiteRestStation.forge, LiteRestItem.chakram),
          (5, LiteRestStation.relics, LiteRestItem.lacrimaCongelata),
          (9, LiteRestStation.merchant, LiteRestItem.linfa),
        ]) {
          _goToRoom(run, room);
          final (booth, at, label) = run.thirdMarket!;
          expect(booth, station);
          expect(sites.add(at), isTrue);
          expect(
            run.restStations.where((entry) => entry == station),
            hasLength(1),
          );
          expect(run.restStationName(station), label);
          expect(run.suspendedPlatforms.any((p) => p.contains(at)), isTrue);
          expect(run.obstacles.any((wall) => wall.visibleAt(at, .9)), isFalse);
          expect(canReachFromEntrance(run, at), isTrue, reason: label);
          expect(
            run.explorationLandmarks.any(
              (site) => site.label == label && site.position == at,
            ),
            isTrue,
          );
          final old = LiteRun.fromJson(run.toJson()..remove('thirdMarket'));
          expect(old.thirdMarket, isNull);
          expect(old.restStationPoint(station), isNot(at));
          expect(old.position, run.position);
          expect(old.portalPosition, run.portalPosition);

          final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
          expect(restored.thirdMarket, run.thirdMarket);
          restored.obser = 400;
          expect(restored.buyRestItem(item), isFalse);
          restored.position = at;
          expect(restored.restStationNearby(), station);
          expect(restored.buyRestItem(item), isTrue);
          expect(restored.obser, 400 - item.basePrice);
        }
      },
    );
  }

  test(
    'a guest can buy only at their own reachable counter while connected',
    () {
      final run = _third(251);
      _goToRoom(run, 5);
      final guest = run.coopFighter('guest')!
        ..position = run.thirdMarket!.$2
        ..obser = 200;
      final hostBalance = run.obser;
      run.suspendCoopControls();
      expect(run.restStationNearby(guest), isNull);
      expect(
        run.buyRestItem(LiteRestItem.lacrimaCongelata, fighter: guest),
        isFalse,
      );
      expect(guest.obser, 200);
      expect(
        run.setCoopControls(
          'guest',
          const Point(0, 0),
          guest.position,
          attack: false,
        ),
        isTrue,
      );
      expect(
        run.buyRestItem(LiteRestItem.lacrimaCongelata, fighter: guest),
        isTrue,
      );
      expect(guest.obser, 128);
      expect(run.obser, hostBalance);
      final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
      final copy = restored.coopFighter('guest')!;
      expect(
        restored.buyRestItem(LiteRestItem.lacrimaCongelata, fighter: copy),
        isFalse,
      );
      expect(copy.obser, 128);
    },
  );
}
