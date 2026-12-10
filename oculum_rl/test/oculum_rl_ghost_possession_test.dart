import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/pages/oculum_lite_page.dart';
import 'package:oculum_rl/services/oculum_lite_saves.dart';
import 'package:oculum_rl/widgets/oculum_lite_appearance.dart';
import 'package:oculum_rl/widgets/oculum_lite_ghost_possession.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _PreferencesOnlyPaths extends PathProviderPlatform {
  @override
  Future<String?> getApplicationSupportPath() async =>
      throw MissingPluginException();
}

Future<void> until(bool Function() ready, String Function() reason) async {
  for (var poll = 0; poll < 180; poll++) {
    if (ready()) return;
    await Future<void>.delayed(const Duration(milliseconds: 15));
  }
  fail(reason());
}

void main() {
  for (final transportDrops in [false, true]) {
    test(
      'a possessed guest releases the body guard ${transportDrops ? 'when transport drops' : 'when controls time out'}',
      () {
        final world = _scene(
          hostGhost: false,
          guestGhosts: 1,
          victories: const ['slime:normal'],
        );
        final fighter = world.coopFighter('guest')!;
        final body = _addBody(world, 700, LiteEnemyKind.slime, _bodyAt);
        _possessNormal(world, fighter);
        final host = OculumLiteCoop(
          runId: 'possessed-guard-offline',
          localAccount: 'host',
          authority: world,
          send: (_) async => true,
        );
        addTearDown(host.dispose);
        expect(
          world.setCoopControls(
            'guest',
            const Point(1, 0),
            _bodyAt,
            attack: false,
            block: true,
          ),
          isTrue,
        );
        expect(body.blocking, isTrue);

        if (transportDrops) {
          host.setTransportReady(false);
        } else {
          _tick(world, 1.05);
        }

        expect(fighter.connected, isFalse);
        if (transportDrops) {
          expect(fighter.movement, const Point<double>(0, 0));
        }
        expect(body.blocking, isFalse);
        expect(world.ghostPossessionStatus(fighter)?.controlling, isTrue);
        host.setTransportReady(true);
        expect(body.blocking, isFalse);
      },
    );
  }

  testWidgets('the timing dial fits a small viewport and accepts a touch tap', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 320);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final world = _scene(victories: const ['arconte:boss']);
    final target = _addBody(world, 700, LiteEnemyKind.arconte, _bodyAt)
      ..hp = 49
      ..stunned = 20;
    final dial = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Material(
          child: Align(
            alignment: const Alignment(0, .28),
            child: StatefulBuilder(
              builder: (context, update) => OculumLiteGhostPossession(
                key: dial,
                status: world.ghostPossessionStatus(),
                onTap: () => update(world.tapGhostPossession),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('R · Possessione'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    await tester.tap(find.text('R · Possessione'));
    await tester.pump();
    expect(tester.getSize(find.byKey(dial)).width, lessThan(174));
    expect(world.ghostPossessionStatus()?.taps, 1);
    expect(find.text(target.name), findsOneWidget);
    expect(find.text('R · Premi nel varco'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/oculum/lite/sigillo-possesso-ink.png'),
        tester.element(find.byKey(dial)),
      );
    });
    await tester.pump();
    expect(tester.takeException(), isNull);
    for (var press = 0; press < 5; press++) {
      _tick(world, .36);
      await tester.tap(find.text('R · Premi nel varco'));
      await tester.pump();
    }
    expect(world.ghostPossessionStatus()?.controlling, isTrue);
    expect(find.byType(Image), findsNothing);
    expect(find.text('Possessione · ${target.name}'), findsOneWidget);
    expect(find.text('Vita del corpo · 49 / 200'), findsOneWidget);
    await tester.tap(find.text('R · Libera il corpo'));
    await tester.pump();
    expect(world.ghostPossessionStatus(), isNull);
  });

  testWidgets('the local arena updates the timed sigil between keys', (
    tester,
  ) async {
    final previousPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _PreferencesOnlyPaths();
    addTearDown(() => PathProviderPlatform.instance = previousPaths);
    tester.view.physicalSize = const Size(1080, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final run = _scene(victories: const ['arconte:boss']);
    _addBody(run, 700, LiteEnemyKind.arconte, _bodyAt)
      ..hp = 49
      ..stunned = 20;
    final slot = OculumLiteSaveSlot(
      run: run,
      name: 'Evasore',
      appearance: const OculumLiteAppearance(),
      attempt: 1,
      startingWeapon: LiteWeapon.guanti,
      startingBiome: LiteBiome.campo,
    );
    SharedPreferences.setMockInitialValues({
      oculumLiteSaveSlotKey(0): slot.encode(),
    });
    await tester.pumpWidget(
      const MaterialApp(home: OculumLitePage(suspendUpdates: true)),
    );
    await tester.pumpAndSettle();
    final resume = find.text('Continua');
    await tester.ensureVisible(resume);
    await tester.tap(resume);
    await tester.pump();
    await tester.pump();
    expect(find.text('R · Possessione'), findsOneWidget);

    LiteGhostPossessionStatus status() => tester
        .widget<OculumLiteGhostPossession>(
          find.byType(OculumLiteGhostPossession),
        )
        .status!;

    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    await tester.pump();
    expect(status().taps, 1);
    // Each frame updates the sigil even before the general HUD check.
    for (var frame = 0; frame < 3; frame++) {
      final previous = status().cursor;
      await tester.pump(const Duration(milliseconds: 20));
      expect(status().cursor, greaterThan(previous));
    }
    for (var frame = 0; frame < 20; frame++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.text('R · Possessione'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('six rapid guest inputs survive a lost batch, missing ACK and replay', () async {
    var world = _scene(hostGhost: false, guestGhosts: 1, soulEye: true);
    world.coopFighter('guest')!.supply.restore({'soulEye': true});
    final target = _addBody(world, 700, LiteEnemyKind.slime, _bodyAt)
      ..stunned = 20;
    final defeated =
        _addBody(world, 701, LiteEnemyKind.slime, const Point(8, 8))
          ..hp = 1
          ..stunned = 20;
    expect(world.canTapGhostPossession(world.coopFighter('guest')), isFalse);
    _projectileHit(world, defeated, damage: 20);
    expect(defeated.hp, 0);
    expect(world.canTapGhostPossession(world.coopFighter('guest')), isTrue);
    world = LiteRun.fromJson(world.toJson());
    expect(world.enemies.singleWhere((enemy) => enemy.id == target.id).hp, 200);
    final guestFighter = world.coopFighter('guest')!;
    final uniqueTaps = <int>{};
    var receipts = 0;
    var lostBatch = false;
    var lostAck = false;
    final sequences = <List<int>>[];
    late final OculumLiteCoop host;
    late final OculumLiteCoop guest;
    host = OculumLiteCoop(
      runId: 'possession',
      localAccount: 'host',
      authority: world,
      localSessionId: 'test-host',
      send: (packet) async {
        final acks = packet['acks'] as Map?;
        final ack = acks?['guest'];
        final acknowledgesBatch =
            ack is List && ack.length == 2 && uniqueTaps.contains(ack[1]);
        final suppress = acknowledgesBatch && (!lostAck || receipts < 3);
        if (suppress) lostAck = true;
        guest.receive(
          suppress ? {...packet, 'acks': <String, Object>{}} : packet,
          account: 'host',
          sessionId: 'test-host',
          verifiedMaster: true,
        );
        return true;
      },
    );
    guest = OculumLiteCoop(
      runId: 'possession',
      localAccount: 'guest',
      localSessionId: 'test-guest',
      send: (packet) async {
        if (packet['quickGhostPossession'] case final List sequence) {
          expect(packet['ghostPossession'], isNot(true));
          expect(packet['rest'], isNot(true));
          uniqueTaps.add(packet['input'] as int);
          sequences.add(sequence.cast<int>());
          receipts++;
          if (!lostBatch) {
            lostBatch = true;
            return true;
          }
        }
        for (var copy = 0; copy < 2; copy++) {
          host.receive(
            packet,
            account: 'guest',
            sessionId: 'test-guest',
            verifiedMaster: false,
          );
        }
        return true;
      },
    );
    addTearDown(host.dispose);
    addTearDown(guest.dispose);
    host.start();
    guest.start();
    await until(
      () => guest.canAct && guest.localFighter != null,
      () =>
          'Initial state failed: canAct ${guest.canAct}, fighter ${guest.localFighter != null}',
    );
    expect(world.canTapGhostPossession(guestFighter), isTrue);
    expect(guest.run?.canTapGhostPossession(guest.localFighter), isTrue);
    for (var press = 0; press < 6; press++) {
      guest.rest();
    }
    await until(
      () =>
          receipts >= 3 &&
          lostAck &&
          world.ghostPossessionStatus(guestFighter)?.controlling == true &&
          guest.run?.ghostPossessionStatus(guest.localFighter)?.controlling ==
              true,
      () =>
          'No control after $receipts receipts, action IDs $uniqueTaps, '
          'master taps ${world.ghostPossessionStatus(guestFighter)?.taps}',
    );
    expect(uniqueTaps, hasLength(1));
    expect(sequences, everyElement([target.id, 1, 6]));
    expect(world.ghostPossessionStatus(guestFighter)?.taps, 6);

    guest.castLearnedArt();
    await until(
      () =>
          world.ghostPossessionStatus(guestFighter)?.bodyStabilized == true &&
          guest.localFighter?.supply.soulEyeSpent == true,
      () => 'The guest did not receive confirmation of the spent Soul Eye.',
    );
    expect(guestFighter.supply.hasSoulEye, isFalse);
    expect(world.supply.hasSoulEye, isTrue);
    expect(
      guest.run?.ghostPossessionStatus(guest.localFighter)?.bodyStabilized,
      isTrue,
    );
    guest.castLearnedArt();
    expect(world.canStabilizeGhostBody(guestFighter), isFalse);
  });

  test('quick guest progress tolerates expiry and cannot release a body', () {
    final world = _scene(
      hostGhost: false,
      guestGhosts: 1,
      victories: const ['slime:normal'],
    );
    final guest = world.coopFighter('guest')!;
    final target = _addBody(world, 700, LiteEnemyKind.slime, _bodyAt)
      ..stunned = 20;
    world.applyQuickGhostPossession(guest, target.id, 1, 7);
    world.applyQuickGhostPossession(guest, target.id + 1, 1, 6);
    expect(world.ghostPossessionStatus(guest), isNull);

    world.applyQuickGhostPossession(guest, target.id, 1, 2);
    world.applyQuickGhostPossession(guest, target.id, 1, 2);
    expect(world.ghostPossessionStatus(guest)?.taps, 2);
    _tick(world, .6, fighter: guest);
    expect(world.ghostPossessionStatus(guest), isNull);

    world.applyQuickGhostPossession(guest, target.id, 1, 6);
    world.applyQuickGhostPossession(guest, target.id, 2, 6);
    expect(world.ghostPossessionStatus(guest)?.controlling, isTrue);
    expect(world.ghostPossessionStatus(guest)?.taps, 6);
    expect(world.tapGhostPossession(guest), isTrue);
    expect(world.ghostPossessionStatus(guest), isNull);
  });

  test('quick guest progress cannot start a timed boss possession', () {
    final world = _scene(
      hostGhost: false,
      guestGhosts: 1,
      victories: const ['arconte:boss'],
    );
    final guest = world.coopFighter('guest')!;
    final target = _addBody(world, 700, LiteEnemyKind.arconte, _bodyAt)
      ..hp = 49;
    expect(world.canTapGhostPossession(guest), isTrue);
    expect(world.quickGhostPossessionTarget(guest), isNull);
    world.applyQuickGhostPossession(guest, target.id, 1, 6);
    expect(world.ghostPossessionStatus(guest), isNull);
    expect(world.tapGhostPossession(guest), isTrue);
    world.applyQuickGhostPossession(guest, target.id, 1, 6);
    expect(world.ghostPossessionStatus(guest)?.taps, 1);
    expect(world.ghostPossessionStatus(guest)?.timed, isTrue);
  });

  test('a victory unlocks only the same creature at the same rank', () {
    final world = _scene(victories: const ['slime:normal']);
    final target = _addBody(world, 700, LiteEnemyKind.slime, _bodyAt)
      ..chamberSeat = 0
      ..hp = 10;
    expect(world.threatRankFor(target), LiteThreatRank.elite);
    expect(world.canTapGhostPossession(), isFalse);

    world.enemies.clear();
    _addBody(world, 701, LiteEnemyKind.scostubandito, _bodyAt);
    expect(world.canTapGhostPossession(), isFalse);

    world.enemies.clear();
    _addBody(world, 702, LiteEnemyKind.slime, _bodyAt);
    expect(world.canTapGhostPossession(), isTrue);
  });

  for (final (kind, rank) in const [
    (LiteEnemyKind.costrutto, LiteThreatRank.elite),
    (LiteEnemyKind.divoramitu, LiteThreatRank.miniBoss),
    (LiteEnemyKind.arconte, LiteThreatRank.boss),
  ]) {
    test('${rank.name} requires strictly less than a quarter of Life', () {
      final world = _scene(victories: ['${kind.name}:${rank.name}']);
      final target = _addBody(world, 700, kind, _bodyAt);
      target.burrow?.leap = .5;
      expect(world.threatRankFor(target), rank);

      target.hp = 50.01;
      expect(world.tapGhostPossession(), isFalse);
      target.hp = 50;
      expect(world.tapGhostPossession(), isFalse);
      target.hp = 49.99;
      expect(world.tapGhostPossession(), isTrue);
      expect(world.ghostPossessionStatus()?.timed, isTrue);
    });
  }

  test('draining a possessed body defeats it and does not heal the ghost', () {
    final world = _scene(victories: const ['slime:normal']);
    final target = _addBody(world, 700, LiteEnemyKind.slime, _bodyAt)..hp = 1.5;
    _possessNormal(world);

    _tick(world, 1);
    expect(target.hp, closeTo(.5, 1e-8));
    expect(world.ghostPossessionStatus()?.controlling, isTrue);

    _tick(world, .51);
    expect(target.hp, 0);
    expect(
      world.defeats.map((impact) => impact.subjectId),
      contains(target.id),
    );
    expect(world.ghostPossessionStatus(), isNull);
    expect(world.ghostStatus()?.damageTaken, 11);
  });

  test('the regular merchant charges exactly 500 Obser for one Soul Eye', () {
    final world =
        LiteRun(seed: 251, hero: LiteHero.evasore, weapon: LiteWeapon.arco)
          ..obser = 499
          ..shopOpen = true
          ..stageClear = true;
    world.position = world.shopPosition;
    const eye = LiteRestItem.occhioAnima;
    expect(world.restPrice(eye), 500);
    expect(world.buyRestItem(eye), isFalse);
    expect(world.obser, 499);
    expect(world.supply.hasSoulEye, isFalse);

    world.obser = 1100;
    expect(world.buyRestItem(eye), isTrue);
    expect(world.supply.hasSoulEye, isTrue);
    expect(world.obser, 600);
    expect(world.buyRestItem(eye), isFalse);
    expect(world.obser, 600);
    expect(LiteRun.fromJson(world.toJson()).supply.hasSoulEye, isTrue);
  });

  test('the authority sells the Soul Eye to the guest who pays once', () {
    final world = _scene(hostGhost: false)..restHub = true;
    final guest = world.coopFighter('guest')!
      ..obser = 499
      ..position = world.restStationPoint(LiteRestStation.merchant);
    world.obser = 800;
    final host = OculumLiteCoop(
      runId: 'soul-eye',
      localAccount: 'host',
      send: (_) async => true,
      authority: world,
      epoch: 5,
    );
    addTearDown(host.dispose);
    void submit(String account, int sequence) {
      host.receive(
        {
          'runId': host.runId,
          'epoch': 5,
          'kind': 'playInput',
          'stage': world.stage,
          'arena': world.inputArena,
          'input': sequence,
          'move': [0, 0],
          'aim': [10, 10],
          'restAction': {
            'kind': 'buy',
            'item': LiteRestItem.occhioAnima.name,
            'id': sequence,
          },
        },
        account: account,
        sessionId: 'test-guest',
        verifiedMaster: false,
      );
    }

    expect(world.soulEyeRevision, 0);
    submit('guest', 1);
    expect(world.soulEyeRevision, 0);
    expect(guest.obser, 499);
    expect(guest.supply.hasSoulEye, isFalse);
    guest.obser = 1100;
    submit('outsider', 2);
    expect(guest.obser, 1100);
    submit('guest', 2);
    submit('guest', 2);
    submit('guest', 3);
    expect(guest.obser, 600);
    expect(guest.supply.hasSoulEye, isTrue);
    expect(world.obser, 800);
    expect(world.soulEyeRevision, 1);
    expect(world.supply.hasSoulEye, isFalse);

    final restored = LiteRun.fromJson(world.toJson(includeEffects: true));
    expect(restored.soulEyeRevision, 1);
    expect(restored.supply.hasSoulEye, isFalse);
    expect(restored.coopFighter('guest')?.supply.hasSoulEye, isTrue);
  });

  test('the Soul Eye stabilizes a single body and survives a reload', () {
    var world = _scene(victories: const ['slime:normal'], soulEye: true);
    var target = _addBody(world, 700, LiteEnemyKind.slime, _bodyAt)..hp = 20;
    expect(world.useLearnedArt(_bodyAt), isFalse);
    _possessNormal(world);
    _tick(world, 1);
    expect(target.hp, closeTo(19, 1e-8));

    expect(world.soulEyeRevision, 1);
    expect(world.canStabilizeGhostBody(), isTrue);
    expect(world.useLearnedArt(_bodyAt), isTrue);
    expect(world.ghostPossessionStatus()?.bodyStabilized, isTrue);
    expect(world.supply.hasPurchasedSoulEye, isTrue);
    expect(world.supply.hasSoulEye, isFalse);
    expect(world.supply.soulEyeSpent, isTrue);
    expect(world.canStabilizeGhostBody(), isFalse);
    expect(world.soulEyeRevision, 2);
    world = LiteRun.fromJson(world.toJson());
    expect(world.soulEyeRevision, 2);
    expect(world.supply.soulEyeSpent, isTrue);
    target = world.visibleFightBodies.singleWhere((enemy) => enemy.id == 700);
    expect(world.ghostPossessionStatus()?.bodyStabilized, isTrue);
    _tick(world, 2);
    expect(target.hp, closeTo(19, 1e-8));

    _projectileHit(world, target, damage: 4, hostile: true);
    expect(target.hp, closeTo(15, 1e-8));
    _projectileHit(world, target, damage: 99, hostile: true);
    expect(target.hp, 0);
    expect(world.ghostStatus()?.damageTaken, closeTo(6.25, 1e-8));
    world.projectiles.clear();
    final other = _addBody(world, 701, LiteEnemyKind.slime, _bodyAt)..hp = 20;
    _possessNormal(world);
    expect(world.ghostPossessionStatus()?.bodyStabilized, isFalse);
    _tick(world, 1);
    expect(other.hp, closeTo(19, 1e-8));
    expect(world.useLearnedArt(_bodyAt), isFalse);

    world
      ..stageClear = true
      ..position = world.portalPosition;
    expect(world.advance(LiteBiome.foresta), isTrue);
    expect(world.supply.soulEyeSpent, isTrue);
  });

  test('an old stabilized body exhausts the purchase on load', () {
    final world = _scene(victories: const ['slime:normal'], soulEye: true);
    _addBody(world, 700, LiteEnemyKind.slime, _bodyAt);
    _possessNormal(world);
    expect(world.useLearnedArt(_bodyAt), isTrue);
    final currentFrame = world.toJson();
    final possession =
        (currentFrame['ghostPossessions'] as Iterable).single as List<Object>;
    final legacyFrame = {
      ...currentFrame,
      'supplies': {'soulEye': true},
      'ghostPossessions': [possession.take(10).toList()],
      'enemies': [possession[10]],
    };

    final restored = LiteRun.fromJson(legacyFrame);
    expect(restored.supply.soulEyeSpent, isTrue);
    expect(restored.ghostPossessionStatus()?.bodyStabilized, isTrue);
    expect(restored.canStabilizeGhostBody(), isFalse);
  });

  test('a living character cannot buy a replacement after consumption', () {
    final world =
        LiteRun(seed: 251, hero: LiteHero.evasore, weapon: LiteWeapon.arco)
          ..obser = 1100
          ..shopOpen = true
          ..stageClear = true;
    world.position = world.shopPosition;
    const eye = LiteRestItem.occhioAnima;
    expect(world.canBuyRestItem(eye), isTrue);

    world.supply.restore({'soulEye': true, 'soulEyeSpent': true});
    expect(world.supply.soulEyeSpent, isTrue);
    expect(world.canBuyRestItem(eye), isFalse);
    expect(world.buyRestItem(eye), isFalse);
    expect(world.obser, 1100);
  });

  for (final hostGhost in [true, false]) {
    test(
      'external damage heals after restore and ignores overkill ($hostGhost)',
      () {
        var world = _scene(
          hostGhost: hostGhost,
          guestGhosts: hostGhost ? 0 : 1,
          victories: const ['slime:normal'],
        );
        LiteCoopFighter? ghost() =>
            hostGhost ? null : world.coopFighter('guest');
        var target = _addBody(world, 700, LiteEnemyKind.slime, _bodyAt)
          ..hp = 14;
        _possessNormal(world, ghost());
        final initialDamage = world.ghostStatus(ghost())!.damageTaken;

        _tick(world, 2, fighter: ghost());
        expect(target.hp, closeTo(12, 1e-8));
        _projectileHit(world, target, damage: 4, hostile: true);
        expect(target.hp, closeTo(8 - 1 / 120, 1e-8));

        world = LiteRun.fromJson(world.toJson());
        target = world.visibleFightBodies.singleWhere(
          (enemy) => enemy.id == 700,
        );
        expect(world.ghostPossessionStatus(ghost())?.controlling, isTrue);
        _projectileHit(world, target, damage: 999, hostile: true);

        expect(target.hp, 0);
        expect(world.ghostPossessionStatus(ghost()), isNull);
        expect(
          world.ghostStatus(ghost())?.damageTaken,
          closeTo(initialDamage - 3, .007),
        );
      },
    );
  }
}

const _origin = Point<double>(15, 15);
const _bodyAt = Point<double>(16, 15);

LiteRun _scene({
  bool hostGhost = true,
  int guestGhosts = 0,
  List<String> victories = const [],
  bool soulEye = false,
}) {
  final source = LiteRun(
    seed: 52337,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.guanti,
    playerCount: 2,
  );
  expect(
    source.addCoopFighter(
      'guest',
      'Ospite',
      LiteHero.ashley,
      LiteWeapon.guanti,
    ),
    isTrue,
  );
  final ghosts = [
    if (hostGhost) [0, 11, 0, 0, 0, 0, 0, false, 7],
    for (final guest in source.coopFighters.take(guestGhosts))
      [(guest..hp = 0).id, 25, 0, 0, 0, 0, 0, false, 8],
  ];
  final run =
      LiteRun.fromJson({
          ...source.toJson(),
          if (hostGhost) 'hp': 0,
          'ghosts': ghosts,
          if (victories.isNotEmpty) 'ghostVictories': victories,
          if (soulEye) 'supplies': {'soulEye': true},
        })
        ..position = hostGhost ? _origin : const Point(6, 6)
        ..enemies.clear()
        ..obstacles.clear()
        ..projectiles.clear()
        ..fauna.clear();
  for (final guest in run.coopFighters) {
    guest.position = guest.hp <= 0 ? _origin : const Point(6, 6);
  }
  return run;
}

LiteEnemy _addBody(LiteRun run, int id, LiteEnemyKind kind, Point<double> at) {
  final enemy = LiteEnemy(id, kind, at, 200)..cooldown = 100;
  run.enemies.add(enemy);
  return enemy;
}

void _possessNormal(LiteRun run, [LiteCoopFighter? fighter]) {
  for (var press = 0; press < 6; press++) {
    expect(run.tapGhostPossession(fighter), isTrue);
  }
  expect(run.ghostPossessionStatus(fighter)?.controlling, isTrue);
}

void _projectileHit(
  LiteRun run,
  LiteEnemy enemy, {
  required double damage,
  bool hostile = false,
}) {
  run.projectiles.add(
    LiteProjectile(
      position: enemy.position,
      direction: const Point(1, 0),
      speed: 2,
      remaining: 1,
      damage: damage,
      fromEnemy: hostile,
    ),
  );
  run.step(1 / 120);
}

void _tick(LiteRun run, double seconds, {LiteCoopFighter? fighter}) {
  for (var elapsed = 0.0; elapsed < seconds - 1e-8; elapsed += .03) {
    if (fighter != null) {
      run.setCoopControls(
        fighter.account,
        const Point(0, 0),
        fighter.position,
        attack: false,
      );
    }
    run.step(min(.03, seconds - elapsed));
  }
}
