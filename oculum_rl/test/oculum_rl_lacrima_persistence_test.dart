import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

import 'oculum_lite_frozen_tear_test.dart' as fixture;

const _tear = LiteRestItem.lacrimaCongelata;
const _tearId = LiteFrozenTear.itemId;

LiteRun _reload(LiteRun run, {bool wire = false}) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: wire)))
      as Map<String, dynamic>,
);

LiteInventoryPlacement? _placement(LiteRun run, [LiteCoopFighter? fighter]) =>
    run
        .inventoryGrid(fighter)
        .entries
        .singleWhere((entry) => entry.item.id == _tearId)
        .placement;

void main() {
  for (final guestPurchase in [false, true]) {
    test(
      'a paid Lacrima survives the rest hub for ${guestPurchase ? 'the guest' : 'the host'}',
      () {
        final run = fixture.candidate(2)..obser = 200;
        final guest = run.coopFighters.single..obser = 200;
        final buyer = guestPurchase ? guest : null;
        final stall = run.restStationPoint(fixture.stall);
        if (buyer == null) {
          run.position = stall;
        } else {
          buyer.position = stall;
        }
        expect(run.buyRestItem(_tear, fighter: buyer), isTrue);
        expect(buyer?.obser ?? run.obser, 128);
        expect(guestPurchase ? run.obser : guest.obser, 200);
        const location = (x: 1, y: 2, turns: 1);
        expect(run.placeInventoryItem(_tearId, location, buyer), isTrue);

        // Old checkpoints recorded the purchase solely as a merchant receipt.
        final kit = buyer?.supply ?? run.supply;
        final legacy = kit.frame..remove('frozenTear');
        kit.restore(legacy);
        expect(_placement(run, buyer), location);
        final restored = _reload(run);
        final restoredBuyer = guestPurchase
            ? restored.coopFighters.single
            : null;
        restored
          ..stage = 5
          ..stageClear = true
          ..position = restored.portalPosition;
        expect(restored.enterRestHub(), isTrue);
        expect((restoredBuyer?.supply ?? restored.supply).receipts, isEmpty);
        expect(_placement(restored, restoredBuyer), location);

        final rejoined = _reload(restored, wire: true);
        final rejoinedGuest = rejoined.coopFighters.single;
        final rejoinedBuyer = guestPurchase ? rejoinedGuest : null;
        final other = guestPurchase ? null : rejoinedGuest;
        expect(_placement(rejoined, rejoinedBuyer), location);
        expect(
          rejoined.inventoryGrid(other).entries.map((entry) => entry.item.id),
          isNot(contains(_tearId)),
        );

        // Revisit a floor with the same deterministic relic stock after the hub.
        rejoined.stage = run.stage;
        if (rejoinedBuyer == null) {
          rejoined.position = rejoined.restStationPoint(fixture.stall);
        } else {
          rejoinedBuyer.position = rejoined.restStationPoint(fixture.stall);
        }
        expect(
          rejoined.canUseRestStation(fixture.stall, rejoinedBuyer),
          isTrue,
        );
        final balance = rejoinedBuyer?.obser ?? rejoined.obser;
        final otherBalance = other?.obser ?? rejoined.obser;
        expect(rejoined.buyRestItem(_tear, fighter: rejoinedBuyer), isFalse);
        expect(rejoinedBuyer?.obser ?? rejoined.obser, balance);
        expect(other?.obser ?? rejoined.obser, otherBalance);

        rejoined
          ..restHub = false
          ..stageClear = false;
        final enemy = fixture.practice(rejoined);
        fixture.hit(rejoined, guest: other?.id);
        expect(enemy.frozenTearStacks(rejoined.time), 0);
        fixture.hit(rejoined, guest: rejoinedBuyer?.id);
        expect(enemy.frozenTearStacks(rejoined.time), 1);
      },
    );
  }
}
