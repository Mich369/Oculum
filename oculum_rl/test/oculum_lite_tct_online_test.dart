import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/game/oculum_lite_tct_catalog.dart';
import 'package:oculum_rl/game/oculum_lite_tct_match.dart';
import 'package:oculum_rl/game/oculum_lite_tct_online.dart';
import 'package:oculum_rl/services/oculum_lite_progress.dart';

const _host = 'host-account';
const _guest = 'guest-account';
const _other = 'other-account';
const _id = 'online-match';
final _now = DateTime.now().toUtc();
final _roster = LiteTctOnlineRoster(_host, [_host, _guest, _other]);

LiteRun _newWorld() {
  final match = LiteTctMatch.start(
    id: _id,
    hostSlot: _roster.slotsByAccount[_host]!,
    mode: LiteTctMode.online,
    admitted: [
      for (final entry in _roster.slotsByAccount.entries)
        LiteTctAdmission(entry.value, const {
          'classic': ['potion'],
        }, profileAccount: entry.key),
    ],
    now: _now,
  );
  return LiteTctCombat.open(match, {
    for (final entry in _roster.slotsByAccount.entries)
      entry.value: (
        name: entry.key,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
      ),
  }, seed: 126);
}

OculumLiteCoop _session(
  String account, {
  LiteRun? authority,
  int epoch = 5,
  String? sessionId,
}) => OculumLiteCoop(
  runId: _id,
  localAccount: account,
  localSessionId: sessionId,
  authority: authority,
  tctRoster: _roster,
  epoch: epoch,
  send: (_) async => true,
);

Map<String, dynamic> _input(LiteRun world, {int count = 1, int? round}) => {
  'kind': 'playInput',
  'mode': LiteTctOnlineRoster.roomKind,
  'runId': _id,
  'epoch': 5,
  'input': count,
  'stage': world.stage,
  'arena': world.inputArena,
  'tctRound': round ?? world.tctMatch!.currentFight?.round,
  'aim': [10, 10],
  'move': [0.75, 0],
};

Map<String, dynamic> _frame(LiteRun world, {int epoch = 5, int frame = 1}) => {
  'kind': 'playState',
  'mode': LiteTctOnlineRoster.roomKind,
  'runId': _id,
  'epoch': epoch,
  'frame': frame,
  'world': world.toJson(includeEffects: true),
};

void main() {
  test('ready accounts receive deterministic slots and eligible offers are bounded', () {
    final otherOrder = LiteTctOnlineRoster(_host, [_other, _guest, _host]);
    expect(otherOrder.slotsByAccount, _roster.slotsByAccount);
    expect(_roster.slotsByAccount[_host], 'slot-1');
    final offer = LiteTctCatalog.admission(
      'slot-1',
      const OculumLiteProgress(),
    ).unlockedShops;
    expect(offer['classic'], contains('potion'));
    expect(offer['art'], isNull);
    expect(
      LiteTctOnlineRoster.readOffers({
        'art': ['artPlasma', 'invented', 'stufato'],
        'tavern': ['stufato', 'artPlasma'],
      }),
      {
        'art': {'artPlasma'},
        'tavern': {'stufato'},
      },
    );
  });

  test('auth identity selects the actor and old round cannot command it', () {
    final world = _newWorld();
    final host = _session(_host, authority: world);
    addTearDown(host.dispose);
    final guest = world.coopFighter(_roster.slotsByAccount[_guest]!)!;
    final other = world.coopFighter(_roster.slotsByAccount[_other]!)!;
    expect(guest.movement.x, 0);

    host.receive(
      {..._input(world), 'actor': other.account},
      account: 'unadmitted-account',
      sessionId: 'outsider',
      verifiedMaster: false,
    );
    expect(other.movement.x, 0);
    host.receive(
      {..._input(world), 'actor': other.account},
      account: _guest,
      sessionId: 'old-guest-device',
      verifiedMaster: false,
    );
    expect(guest.movement.x, greaterThan(0));
    expect(other.movement.x, 0);

    final match = world.tctMatch!;
    expect(
      match.recordEliminations(
        authoritySlot: match.hostSlot,
        fight: match.currentFight!,
        slotsDown: [guest.account, other.account],
        now: _now,
      ),
      isTrue,
    );
    world.suspendCoopControls();
    host.receive(
      _input(world, count: 2, round: 1),
      account: _guest,
      sessionId: 'old-guest-device',
      verifiedMaster: false,
    );
    expect(guest.movement.x, 0);
    world.advanceTct(_now.add(const Duration(minutes: 10)), seconds: 0);
    expect(world.tctMatch!.currentFight?.round, 2);
    host.receive(
      _input(world, count: 3, round: 1),
      account: _guest,
      sessionId: 'old-guest-device',
      verifiedMaster: false,
    );
    expect(guest.movement.x, 0);
    host.receive(
      _input(world, count: 2),
      account: _guest,
      sessionId: 'old-guest-device',
      verifiedMaster: false,
    );
    expect(guest.movement.x, greaterThan(0));
  });

  test('each fight clears poison and burn even after a market checkpoint', () {
    final world = _newWorld();
    final guest = world.coopFighter(_roster.slotsByAccount[_guest]!)!;
    final other = world.coopFighter(_roster.slotsByAccount[_other]!)!;
    const poison = LiteCondition.avvelenato;
    const burn = LiteCondition.ustione;
    world.obstacles.clear();
    world
      ..shield = 0
      ..position = const Point(9, 10);
    guest
      ..shield = 0
      ..position = const Point(15, 10);
    other.position = const Point(12, 14);

    LiteProjectile shot(
      Point<double> target,
      LiteProjectileKind kind, {
      int? source,
    }) => LiteProjectile(
      position: target - const Point(.17, 0),
      direction: const Point(1, 0),
      speed: 15,
      remaining: 1,
      damage: 6,
      magic: true,
      kind: kind,
      sourceCloneId: source,
      ignites: kind == LiteProjectileKind.fireball,
    );

    world.projectiles.addAll([
      shot(world.position, LiteProjectileKind.plagueDart, source: guest.id),
      shot(guest.position, LiteProjectileKind.fireball),
    ]);
    world.advanceTct(_now, seconds: .01);
    expect(world.conditions.grade(poison), 1);
    expect(guest.conditions.grade(burn), 1);

    final match = world.tctMatch!;
    expect(
      match.recordEliminations(
        authoritySlot: match.hostSlot,
        fight: match.currentFight!,
        slotsDown: [guest.account, other.account],
        now: _now,
      ),
      isTrue,
    );
    final market = LiteRun.fromJson(
      jsonDecode(jsonEncode(world.toJson())) as Map<String, dynamic>,
    );
    for (final run in [world, market]) {
      final fighter = run.coopFighter(guest.account)!;
      expect(run.conditions.grade(poison), 1);
      expect(fighter.conditions.grade(burn), 1);
      run.advanceTct(_now.add(const Duration(minutes: 10)), seconds: 0);
      expect(run.tctMatch!.currentFight?.round, 2);
      expect(run.conditions.grade(poison), 0);
      expect(fighter.conditions.grade(burn), 0);
      expect(run.hp, run.maxHp);
      expect(fighter.hp, fighter.maxHp);
    }
  });

  test(
    'guest accepts only correct mode, authenticated owner and current epoch',
    () {
      final world = _newWorld();
      final guest = _session(_guest, sessionId: 'guest-device');
      addTearDown(guest.dispose);
      guest.start();
      void deliver(
        Map<String, dynamic> packet, {
        String actor = _host,
        bool valid = true,
      }) {
        guest.receive(
          packet,
          account: actor,
          sessionId: 'host-device',
          verifiedMaster: valid,
        );
      }

      deliver(_frame(world), actor: _other);
      deliver(_frame(world), valid: false);
      deliver({..._frame(world)}..remove('mode'));
      expect(guest.run, isNull);
      deliver(_frame(world));
      expect(guest.run?.tctMatch?.id, _id);
      expect(guest.localFighter?.account, _roster.slotsByAccount[_guest]);
      guest.adoptAuthority(6);
      deliver(_frame(world, frame: 2));
      expect(guest.pausedByHost, isTrue);
      final checkpoint = Map<String, dynamic>.from(
        jsonDecode(jsonEncode(world.toJson())) as Map,
      );
      deliver(_frame(LiteRun.fromJson(checkpoint), epoch: 6));
      expect(guest.pausedByHost, isFalse);
      expect(guest.localFighter?.account, _roster.slotsByAccount[_guest]);
    },
  );

  test('legacy campaign packet path does not hydrate a TCT checkpoint', () {
    final world = _newWorld();
    final legacy = OculumLiteCoop(
      runId: _id,
      localAccount: _guest,
      epoch: 5,
      send: (_) async => true,
    );
    addTearDown(legacy.dispose);
    legacy.receive(
      {..._frame(world)}..remove('mode'),
      account: _host,
      sessionId: 'host-device',
      verifiedMaster: true,
    );
    expect(legacy.run, isNull);
    final campaign = LiteRun(
      seed: 165,
      playerCount: 2,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
    );
    campaign.addCoopFighter(
      _guest,
      'Ospite',
      LiteHero.evasore,
      LiteWeapon.arco,
    );
    legacy.receive(
      {..._frame(campaign)}..remove('mode'),
      account: _host,
      sessionId: 'host-device',
      verifiedMaster: true,
    );
    expect(legacy.localFighter?.account, _guest);
    expect(legacy.run?.tctMatch, isNull);
    expect(legacy.localFighter?.movement, const Point<double>(0, 0));
  });

  test('guest purchase is settled once by the Master and restored', () {
    final world = _newWorld();
    final host = _session(_host, authority: world);
    addTearDown(host.dispose);
    final slot = _roster.slotsByAccount[_guest]!;
    final match = world.tctMatch!;
    expect(
      match.recordEliminations(
        authoritySlot: match.hostSlot,
        fight: match.currentFight!,
        slotsDown: match.slots.where((other) => other != match.hostSlot),
        now: _now,
      ),
      isTrue,
    );
    final guest = OculumLiteCoop(
      runId: _id,
      localAccount: _guest,
      localSessionId: 'guest-device',
      tctRoster: _roster,
      epoch: 5,
      send: (packet) async {
        final wire = Map<String, dynamic>.from(
          jsonDecode(jsonEncode(packet)) as Map,
        );
        host.receive(
          wire,
          account: 'unadmitted-account',
          sessionId: 'unknown-device',
          verifiedMaster: false,
        );
        host.receive(
          {...wire, 'tctRound': 0},
          account: _guest,
          sessionId: 'guest-device',
          verifiedMaster: false,
        );
        expect(world.tctPotionCount(slot), 0);
        for (var retry = 0; retry < 2; retry++) {
          host.receive(
            wire,
            account: _guest,
            sessionId: 'guest-device',
            verifiedMaster: false,
          );
        }
        return true;
      },
    );
    addTearDown(guest.dispose);
    guest.receive(
      _frame(world),
      account: _host,
      sessionId: 'host-device',
      verifiedMaster: true,
    );
    expect(guest.canShopTct, isTrue);
    final openingBalance = match.balanceOf(slot);
    final price = world.tctOfferPrice(slot, 'classic', 'potion')!;
    guest.buyTct('classic', 'potion');
    expect(match.purchasesOf(slot), hasLength(1));
    expect(match.balanceOf(slot), openingBalance - price);
    expect(world.tctPotionCount(slot), 1);
    final saved = Map<String, dynamic>.from(
      jsonDecode(jsonEncode(world.toJson())) as Map,
    );
    final restored = LiteRun.fromJson(saved);
    expect(restored.tctMatch!.purchasesOf(slot), hasLength(1));
    expect(restored.tctPotionCount(slot), 1);
  });
}
