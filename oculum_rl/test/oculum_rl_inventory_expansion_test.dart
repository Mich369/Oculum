import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/game/oculum_lite_tct_match.dart';
import 'package:oculum_rl/widgets/oculum_lite_rest_panel.dart';

LiteRun _world(int seed, {int seats = 1}) =>
    LiteRun(
        seed: seed,
        hero: LiteHero.ashley,
        weapon: LiteWeapon.guanti,
        explorationRoutes: false,
        suspendedRoutes: false,
        playerCount: seats,
      )
      ..restHub = true
      ..stageClear = true
      ..level = 6
      ..exp = 675
      ..obser = 850;

LiteRun _market({int seats = 1}) {
  for (var seed = 1; seed < 500; seed += 2) {
    final world = _world(seed, seats: seats);
    if (world.inventoryExpansionOffer() != null) return world;
  }
  throw StateError('Expected at least one early Goblin offer');
}

LiteInventoryExpansionOffer _nextMarket(LiteRun world) {
  for (var count = 0; count < 18; count++) {
    world
      ..restHub = false
      ..stageClear = true
      ..position = world.portalPosition;
    expect(
      world.advance(LiteBiome.foresta),
      isTrue,
      reason: 'floor ${world.stage}',
    );
    world.restHub = true;
    if (world.inventoryExpansionOffer() case final offer?) return offer;
  }
  throw StateError('Expected a later Goblin offer for seed ${world.seed}');
}

LiteRun _checkpoint(LiteRun world) => LiteRun.fromJson(
  jsonDecode(jsonEncode(world.toJson())) as Map<String, dynamic>,
);

OculumLiteCoop _master(LiteRun world, int epoch) {
  final master = OculumLiteCoop(
    runId: 'stessa-run',
    epoch: epoch,
    localAccount: 'master',
    authority: world,
    send: (_) async => true,
  );
  addTearDown(master.dispose);
  return master;
}

void _sendOrder(
  OculumLiteCoop master,
  String account,
  LiteInventoryExpansionOffer offer, {
  int id = 1,
  int? epoch,
}) {
  final world = master.authority!;
  master.receive(
    {
      'kind': 'playInput',
      'runId': master.runId,
      'epoch': epoch ?? master.epoch,
      'stage': world.stage,
      'arena': world.inputArena,
      'input': id,
      'move': [0, 0],
      'aim': [16, 14],
      'restAction': {
        'kind': 'inventoryExpansion',
        'item': '${offer.rank}/${offer.arena}',
        'id': id,
      },
    },
    account: account,
    sessionId: 'device-$account-${master.epoch}',
    verifiedMaster: false,
  );
}

void main() {
  test('chance increases, stock is stable, and the Armorer cannot sell it', () {
    expect(
      [0, 1, 2, 10, 30, 200].map(LiteGoblinInventoryExpansion.chanceAtStage),
      [5, 5, 7, 15, 35, 35],
    );
    final world = _market();
    final offer = world.inventoryExpansionOffer()!;
    expect(offer, _checkpoint(world).inventoryExpansionOffer());
    final armorer = _world(world.seed + 1);
    expect(armorer.hubGoblin, isFalse);
    expect(armorer.inventoryExpansionOffer(), isNull);
    expect(armorer.buyInventoryExpansion(1, armorer.inputArena), isFalse);
    expect(armorer.obser, 850);
    final noEarlyStock = [
      for (var seed = 1; seed < 17; seed += 2)
        _world(seed).inventoryExpansionOffer(),
    ];
    expect(noEarlyStock, contains(null));
  });

  test(
    'real floor changes unlock prices and capacity, preserving placement',
    () {
      final world = _world(109);
      const weapon = 'weapon:guanti';
      const kept = (x: 2, y: 1, turns: 0);
      expect(world.placeInventoryItem(weapon, kept), isTrue);
      final startSide = world.inventoryGrid().side;
      final first = world.inventoryExpansionOffer()!;
      expect(first.price, 90);
      expect(world.buyInventoryExpansion(first.rank, first.arena), isTrue);
      expect(world.obser, 850 - first.price);
      expect(world.inventoryExpansionOffer(), isNull);
      expect(world.inventoryGrid().side, startSide + 3);

      final second = _nextMarket(world);
      expect(world.stage, 10);
      expect(second.rank, 2);
      expect(second.price, 160);
      final beforeSecond = world.obser;
      expect(world.buyInventoryExpansion(second.rank, first.arena), isFalse);
      expect(world.obser, beforeSecond);
      expect(world.buyInventoryExpansion(second.rank, second.arena), isTrue);
      expect(world.obser, beforeSecond - second.price);
      expect(world.inventoryGrid().side, startSide + 6);

      final third = _nextMarket(world);
      expect(world.stage, 16);
      expect(third.rank, 3);
      expect(third.price, 250);
      final beforeThird = world.obser;
      expect(world.buyInventoryExpansion(third.rank, third.arena), isTrue);
      final resumed = _checkpoint(world);
      final grid = resumed.inventoryGrid();
      expect(grid.side, startSide + 9);
      expect(grid.entries.single.placement, kept);
      expect(resumed.obser, beforeThird - third.price);
      expect(resumed.inventoryExpansionOffer(), isNull);
    },
  );

  test('the Goblin checks current shop, buyer balance, and exact rank', () {
    final world = _market()..restHub = false;
    world
      ..position = world.shopPosition
      ..shopOpen = true;
    final offer = world.inventoryExpansionOffer()!;
    world.obser = offer.price - 1;
    expect(world.buyInventoryExpansion(offer.rank, offer.arena), isFalse);
    expect(world.obser, offer.price - 1);
    world.obser = offer.price;
    expect(world.buyInventoryExpansion(2, offer.arena), isFalse);
    world.shopOpen = false;
    expect(world.buyInventoryExpansion(offer.rank, offer.arena), isFalse);
    world.shopOpen = true;
    expect(world.buyInventoryExpansion(offer.rank, offer.arena), isTrue);
    expect(world.obser, 0);
    expect(world.inventoryExpansionRevision, 1);
  });

  test('simultaneous purchases are personal and survive a new epoch', () async {
    final world = _market(seats: 3);
    for (final account in ['alice', 'bob']) {
      expect(
        world.addCoopFighter(
          account,
          account,
          LiteHero.evasore,
          LiteWeapon.spadaScudo,
        ),
        isTrue,
      );
      world.coopFighter(account)!.obser = 200;
    }
    final master = _master(world, 7);
    final offer = world.inventoryExpansionOffer(world.coopFighter('alice'))!;
    _sendOrder(master, 'outsider', offer);
    expect(world.inventoryExpansionRevision, 0);
    await Future.wait([
      for (final account in ['alice', 'bob'])
        Future<void>.microtask(() => _sendOrder(master, account, offer)),
    ]);
    expect(world.inventoryExpansionRevision, 2);
    expect(world.inventoryGrid().dimensionRank, 0);
    expect(world.obser, 850);
    final restored = _checkpoint(world)..suspendCoopControls();
    final reopened = _master(restored, 8);
    for (final account in ['alice', 'bob']) {
      final fighter = restored.coopFighter(account)!;
      _sendOrder(reopened, account, offer, epoch: 7);
      _sendOrder(reopened, account, offer);
      _sendOrder(reopened, account, (
        arena: offer.arena,
        rank: 2,
        price: 160,
        baseSide: 9,
        side: 9,
      ), id: 2);
      expect(fighter.obser, 110);
      expect(restored.inventoryGrid(fighter).dimensionRank, 1);
    }
    expect(restored.inventoryExpansionRevision, 2);
  });

  test('Tutti contro tutti preserves its separate catalogue', () {
    final seed = _market().seed;
    final match = LiteTctMatch.start(
      id: 'tc',
      hostSlot: 'one',
      mode: LiteTctMode.local,
      admitted: [
        LiteTctAdmission('one', const {}),
        LiteTctAdmission('two', const {}),
      ],
      now: DateTime.utc(2026, 12, 1),
    );
    final world = LiteTctCombat.open(match, {
      for (final id in match.slots)
        id: (name: id, hero: LiteHero.evasore, weapon: LiteWeapon.arco),
    }, seed: seed)..obser = 900;
    expect(world.inventoryExpansionOffer(), isNull);
    expect(world.buyInventoryExpansion(1, world.inputArena), isFalse);
    expect(world.obser, 900);
    expect(world.inventoryExpansionRevision, 0);
  });

  testWidgets('the Goblin quote previews the size and blocks low balance', (
    tester,
  ) async {
    final offer = _market().inventoryExpansionOffer()!;
    final received = <LiteInventoryExpansionOffer>[];
    Future<void> render(int balance) => tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(splashFactory: InkRipple.splashFactory),
        home: Scaffold(
          body: LiteInventoryExpansionTile(
            offer: offer,
            balance: balance,
            buy: received.add,
          ),
        ),
      ),
    );
    await render(offer.price - 1);
    expect(find.text('Espansione della propria dimensione'), findsOneWidget);
    expect(find.textContaining('Base 6 × 6'), findsOneWidget);
    expect(
      find.textContaining('Con Volontà ${offer.side} × ${offer.side}'),
      findsOneWidget,
    );
    await tester.tap(find.text('90 Obser'));
    expect(received, isEmpty);
    await render(offer.price);
    await tester.tap(find.text('90 Obser'));
    expect(received, [offer]);
  });
}
