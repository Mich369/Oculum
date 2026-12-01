import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _blade = LiteWeapon.stareyes;
const _price = LiteStareyesMerchant.price;

void main() {
  test('the seeded campaign forge has one late, reload-stable offer', () {
    final early = _reachRest(60, floor: 6);
    expect(early.stareyesForSale, isFalse);
    final present = _reachRest(81);
    expect(present.stareyesForSale, isTrue);
    expect(_reload(present).stareyesForSale, isTrue);
    expect(present.signatureWeapons, isNot(contains(_blade)));
    expect(LiteForgeFusion.signatureStock, isNot(contains(_blade)));
    final missed = _reachRest(82);
    expect(missed.stareyesForSale, isFalse);
    expect(missed.buySignature(_blade), isFalse);
    expect(missed.obser, 500);
  });

  test(
    'solo sale preserves the offer following lack of funds or bag space',
    () {
      var run = _reachRest(81)..obser = _price - 1;
      final forge = run.restStationPoint(LiteRestStation.forge);
      expect(run.buySignature(_blade), isFalse);
      _walkToForge(run, forge);
      expect(run.canUseRestStation(LiteRestStation.forge), isTrue);
      expect(run.signaturePrice(_blade), 300);
      expect(run.buySignature(_blade), isFalse);
      expect(run.obser, _price - 1);
      run.obser = _price;
      run.ownedWeapons.add(LiteWeapon.guanti);
      expect(run.inventoryGrid().occupied.length, 9);
      expect(run.canFitInventoryWeapon(_blade), isFalse);
      expect(run.buySignature(_blade), isFalse);
      expect(run.obser, _price);
      expect(run.ownedWeapons, isNot(contains(_blade)));
      expect(run.stareyesForSale, isTrue);
      run.ownedWeapons.remove(LiteWeapon.guanti);
      expect(run.canFitInventoryWeapon(_blade), isTrue);
      expect(run.buySignature(_blade), isTrue);
      expect(run.obser, 0);
      expect(run.stareyesForSale, isFalse);
      final entry = _entry(run);
      expect(entry.placement, isNotNull);
      expect(entry.item.shape.width, 1);
      expect(entry.item.shape.height, 3);
      expect(entry.item.shape.rotatable, isTrue);
      run = _reload(run);
      expect(run.obser, 0);
      expect(_entry(run).placement, entry.placement);
      expect(run.stareyesForSale, isFalse);
      expect(run.equipFromForge(_blade), isTrue);
      expect(run.weaponArtLabel(), 'Stelle rosse · ogni terzo attacco');
      expect(run.hasActiveWeaponTechnique(), isFalse);
      run.restHub = false;
      final mana = run.oculum;
      expect(run.useWeaponArt(run.position + const Point(3, 0), null), isFalse);
      expect(run.oculum, mana);
      expect(run.weaponArtCooldown, 0);
    },
  );

  test('the guest purchases the single shared copy with their own Obser', () {
    var run = _reachRest(32517, party: 2);
    expect(_reachRest(32517, floor: 24).stareyesForSale, isTrue);
    expect(run.stareyesForSale, isTrue);
    final at = run.restStationPoint(LiteRestStation.forge);
    run.position = at;
    var guest = run.coopFighters.single;
    guest.obser = 500;
    OculumLiteCoop authority() => OculumLiteCoop(
      runId: 'stareyes-shop',
      localAccount: 'host',
      authority: run,
      send: (_) async => true,
    );
    var room = authority();
    void buy(int id, {String transport = 'first'}) => room.receive(
      {
        'runId': 'stareyes-shop',
        'kind': 'playInput',
        'stage': run.stage,
        'arena': run.inputArena,
        'input': id,
        'move': [0, 0],
        'aim': [guest.position.x, guest.position.y],
        'restAction': {
          'id': id,
          'kind': 'signature',
          'item': 'stareyes',
          'actor': 'host',
          'price': 0,
        },
      },
      account: 'guest',
      sessionId: transport,
      verifiedMaster: false,
    );
    guest.position = const Point(7, 11);
    buy(1);
    expect(guest.obser, 500);
    expect(run.stareyesForSale, isTrue);
    guest.position = at;
    guest.ownedWeapons.add(LiteWeapon.guanti);
    buy(2);
    expect(guest.obser, 500);
    expect(run.stareyesForSale, isTrue);
    guest.ownedWeapons.remove(LiteWeapon.guanti);
    buy(3);
    buy(3);
    expect(guest.obser, 200);
    expect(_entry(run, guest).placement, isNotNull);
    expect(run.obser, 500);
    expect(run.ownedWeapons, isNot(contains(_blade)));
    expect(run.buySignature(_blade), isFalse);
    room.dispose();
    run = _reload(run);
    guest = run.coopFighters.single;
    room = authority();
    buy(1, transport: 'after-rejoin');
    expect(guest.obser, 200);
    expect(guest.ownedWeapons.where((item) => item == _blade), hasLength(1));
    expect(run.stareyesForSale, isFalse);
    guest.ownedWeapons.remove(_blade);
    run.stage = 23;
    expect(run.stareyesForSale, isFalse);
    room.dispose();
  });
}

LiteRun _reachRest(int seed, {int floor = 18, int party = 1}) {
  final run =
      LiteRun(
          seed: seed,
          biome: LiteBiome.postea,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          explorationRoutes: true,
          suspendedRoutes: true,
          playerCount: party,
        )
        ..stage = floor - 1
        ..stageClear = true
        ..obser = 500
        ..enemies.clear();
  if (party > 1) {
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
  }
  run.position = run.portalPosition;
  expect(run.enterRestHub(), isTrue);
  run.obser = 500;
  return run;
}

LiteRun _reload(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

LiteInventoryEntry _entry(LiteRun run, [LiteCoopFighter? guest]) => run
    .inventoryGrid(guest)
    .entries
    .singleWhere((entry) => entry.item.id == 'weapon:stareyes');

void _walkToForge(LiteRun run, Point<double> forge) {
  for (
    var tick = 0;
    tick < 600 && run.position.distanceTo(forge) > .27;
    tick++
  ) {
    run.step(.015, move: forge - run.position, walk: true);
  }
  expect(run.position.distanceTo(forge), lessThanOrEqualTo(.27));
}
