import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_rest_panel.dart';

void _clear(LiteRun run) {
  for (var attempt = 0; attempt < 5 && !run.stageClear; attempt++) {
    for (final enemy in run.enemies) {
      enemy.hp = 0;
    }
    run.step(.04);
  }
  expect(run.stageClear, isTrue);
}

void _advance(LiteRun run, {bool coop = false}) {
  _clear(run);
  run.position = LiteSecretAct.exit;
  expect(run.advanceSecretAct(remote: coop), isTrue);
}

LiteRun _stage({
  int seed = 251,
  bool coop = false,
  bool clear = true,
  int floor = 6,
}) {
  final initial = LiteRun(
    seed: seed,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    playerCount: coop ? 2 : 1,
    difficulty: LiteDifficulty.difficile,
    explorationRoutes: false,
  );
  final run = LiteRun.fromJson(
    initial.toJson()
      ..['stage'] = LiteRun.finalStage
      ..['thirdRoom'] = LiteThirdAct.rooms.length
      ..['thirdRoute'] = 2
      ..['stageClear'] = true
      ..['victorious'] = true
      ..['achievements'] = ['campagna-completata', 'atto-iii-completato'],
  );
  if (coop) {
    expect(
      run.addCoopFighter(
        'client',
        'Giocatore 2',
        LiteHero.ashley,
        LiteWeapon.guanti,
      ),
      isTrue,
    );
  }
  expect(run.enterSecretAct(), isTrue);
  while (run.secretDepth < floor) {
    _advance(run, coop: coop);
  }
  if (clear) _clear(run);
  return run;
}

LiteRun _offers(LiteBountyContract contract) {
  for (var seed = 251; seed < 290; seed++) {
    final run = _stage(seed: seed);
    if (!run.bountyOffers.contains(contract)) continue;
    run.position = run.bountyHunterPosition!;
    run.obser = 500;
    return run;
  }
  throw StateError('Expected an available offer for ${contract.label}');
}

void main() {
  test('Ristoro: the nearest counter wins after crossing the portal', () {
    for (final seats in [1, 2]) {
      final run = LiteRun(
        seed: 2,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        biome: LiteBiome.campo,
        playerCount: seats,
        explorationRoutes: true,
        suspendedRoutes: true,
      );
      if (seats == 2) {
        expect(
          run.addCoopFighter(
            'ospite',
            'Ospite',
            LiteHero.evasore,
            LiteWeapon.arco,
          ),
          isTrue,
        );
      }
      while (run.stage < 5) {
        _clear(run);
        run.position = run.portalPosition;
        expect(
          seats == 2 ? run.advanceCoop(run.biome) : run.advance(run.biome),
          isTrue,
        );
      }
      _clear(run);
      run.position = run.portalPosition;
      expect(run.enterRestHub(), isTrue);

      final forge = run.restStationPoint(LiteRestStation.forge);
      final hunter = run.bountyHunterPosition!;
      final direction = (hunter - forge) * (1 / hunter.distanceTo(forge));
      final guest = run.coopFighter('ospite');
      final nearForge = forge + direction * 1.65;
      final nearHunter = hunter - direction * 1.60;
      if (guest == null) {
        run.position = nearForge;
      } else {
        expect(
          run.setCoopControls(
            guest.account,
            const Point(0, 0),
            nearForge,
            attack: false,
          ),
          isTrue,
        );
        expect(guest.connected, isTrue);
        guest.position = nearForge;
      }
      final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
      for (final world in [run, restored]) {
        final buyer = world.coopFighter('ospite');
        expect(world.restStationNearby(buyer), LiteRestStation.forge);
        expect(world.canSpeakToBountyHunter(buyer), isFalse);
        if (buyer == null) {
          world.position = nearHunter;
        } else {
          buyer.position = nearHunter;
        }
        expect(world.restStationNearby(buyer), LiteRestStation.forge);
        expect(world.canSpeakToBountyHunter(buyer), isTrue);
      }
    }
  });

  test('a contract is available after clearing, nearby, and charged once', () {
    final run = _stage(clear: false);
    expect(run.bountyHunterPosition, isNull);
    _clear(run);
    expect(run.bountyHunterPosition, isNotNull);
    final options = run.bountyOffers;
    expect(options.toSet(), hasLength(3));
    expect(run.canSpeakToBountyHunter(), isFalse);
    run.position = run.bountyHunterPosition!;
    run.obser = 600;
    final choice = options.first;
    final price = run.bountyPrice(choice);
    expect(run.hireBounty(choice), isTrue);
    expect(run.hireBounty(choice), isFalse);
    expect(run.obser, 600 - price);
    expect(run.hiredAlly()!.hero, choice.hero);
    expect(run.coopFighters, isEmpty);
    final copy = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(copy.hiredAlly()!.hero, choice.hero);
    expect(copy.hiredAlly()!.ownerId, 0);
    expect(copy.bountyOffers, options);
    expect(copy.hireBounty(choice), isFalse);
    expect(copy.obser, 600 - price);
  });

  test('a guest pays from its own wallet and replay leaves one contract', () {
    final run = _stage(coop: true);
    final buyer = run.coopFighter('client')!;
    buyer
      ..position = run.bountyHunterPosition!
      ..obser = 600;
    run.obser = 120;
    final choice = run.bountyOffers.first;
    final host = OculumLiteCoop(
      runId: 'bounty-test',
      localAccount: 'master',
      authority: run,
      send: (_) async => true,
    );
    addTearDown(host.dispose);
    for (var input = 1; input <= 3; input++) {
      host.receive(
        {
          'runId': 'bounty-test',
          'kind': 'playInput',
          'stage': run.stage,
          'arena': run.inputArena,
          'input': input,
          'move': [0, 0],
          'aim': [buyer.position.x + 1, buyer.position.y],
          'restAction': {
            'id': input == 3 ? 2 : 1,
            'kind': 'bounty',
            'item': choice.name,
          },
        },
        account: 'client',
        sessionId: 'guest-seat',
        verifiedMaster: false,
      );
    }
    expect(buyer.obser, 600 - run.bountyPrice(choice));
    expect(run.obser, 120);
    expect(run.coopFighters, [buyer]);
    expect(run.hiredAlly(), isNull);
    expect(run.hiredAlly(buyer)!.ownerId, buyer.id);
    final copy = LiteRun.fromJson(run.toJson(includeEffects: true));
    final guest = copy.coopFighter('client')!;
    expect(copy.hiredAlly(guest)!.hero, choice.hero);
    expect(copy.playerCount, 2);
    expect(copy.hireBounty(choice, guest), isFalse);
  });

  test('Ashley keeps her own talent, Open, cinematic and dash', () {
    final run = _offers(LiteBountyContract.ashley);
    expect(run.hireBounty(LiteBountyContract.ashley), isTrue);
    _advance(run);
    final ally = run.hiredAlly()!;
    run.obstacles.clear();
    run.enemies.clear();
    run.position = const Point(64, 27);
    ally.position = const Point(64, 26);
    final foe = LiteEnemy(9876, LiteEnemyKind.gablyn, const Point(65.6, 26), 95)
      ..windup = .2
      ..attackTarget = run.position;
    run.enemies.add(foe);
    run.step(.01);
    expect(ally.burstRemaining, greaterThan(0));
    expect(ally.position, isNot(const Point(64, 26)));

    // A calm, close target lets her use the spring gauntlet without an Open.
    foe.cooldown = 50;
    foe.windup = 0;
    foe.attackTarget = null;
    for (var i = 0; i < 30; i++) {
      run.step(.015);
    }
    ally.position = const Point(64, 26);
    foe.position = const Point(65.6, 26);
    foe
      ..windup = .3
      ..attackTarget = run.position;
    run.step(.01);
    expect(ally.springPunchActive, isTrue);
    expect(foe.hp, lessThan(95));

    final fresh = _offers(LiteBountyContract.ashley);
    expect(fresh.hireBounty(LiteBountyContract.ashley), isTrue);
    _advance(fresh);
    fresh.position = const Point(64, 27);
    final striker = fresh.hiredAlly()!..position = const Point(64, 26);
    fresh.obstacles.clear();
    final highLife =
        LiteEnemy(9877, LiteEnemyKind.gablyn, const Point(67.25, 26), 310)
          ..windup = .5
          ..attackTarget = fresh.position;
    fresh.enemies
      ..clear()
      ..add(highLife);
    fresh.advanceFrame(.015);
    expect(fresh.openScene?.hero, LiteHero.ashley);
    expect(fresh.openScene?.actorId, striker.id);
    expect(highLife.hp, lessThan(310));
    expect(fresh.soloOpenCanResume, isFalse);
    fresh.advanceFrame(LiteOpenScene.duration + .01);
    expect(fresh.openScene, isNull);
    expect(fresh.openRoomsRemaining(striker), 2);
  });

  test(
    'a contract expires after four different arenas and survives save/load',
    () {
      var run = _stage();
      run.position = run.bountyHunterPosition!;
      run.obser = 800;
      expect(run.hireBounty(run.bountyOffers.first), isTrue);
      final id = run.hiredAlly()!.id;
      for (var room = 0; room < LiteBountyContract.duration; room++) {
        _advance(run);
        run.step(.01);
        expect(run.hiredAlly()?.id, id);
        run = LiteRun.fromJson(run.toJson());
      }
      _advance(run);
      run.step(.01);
      expect(run.hiredAlly(), isNull);
      expect(
        run.clones.any((ally) => ally.id == id || ally.ownerId == id),
        isFalse,
      );
    },
  );

  test('all five cleared secret rest areas can place the bounty hunter', () {
    for (final floor in [6, 12, 18, 24, 32]) {
      final run = _stage(floor: floor);
      expect(run.bountyHunterPosition, isNotNull, reason: 'Piano $floor');
      expect(run.bountyOffers, hasLength(3));
    }
  });

  test(
    'a hired smith uses the playable Armory and preserves its owner in a save',
    () {
      final run = _offers(LiteBountyContract.fabbro);
      expect(run.hireBounty(LiteBountyContract.fabbro), isTrue);
      _advance(run);
      run.obstacles.clear();
      run.position = const Point(64, 27);
      final smith = run.hiredAlly()!;
      smith.position = const Point(64, 26);
      final foe =
          LiteEnemy(9801, LiteEnemyKind.gablyn, const Point(67.28, 26), 400)
            ..windup = .8
            ..attackTarget = run.position;
      run.enemies
        ..clear()
        ..add(foe);
      run.advanceFrame(.025);
      expect(run.openScene?.hero, LiteHero.fabbro);
      expect(run.openScene?.actorId, smith.id);
      final forged = run.clones.where((weapon) => weapon.forgedWeapon).toList();
      expect(forged, hasLength(20));
      expect(
        forged.every(
          (weapon) => weapon.ownerId == smith.id && weapon.forgedProtected,
        ),
        isTrue,
      );
      final copied = LiteRun.fromJson(run.toJson(includeEffects: true));
      expect(copied.hiredAlly()!.id, smith.id);
      expect(
        copied.clones.where(
          (weapon) => weapon.forgedWeapon && weapon.ownerId == smith.id,
        ),
        hasLength(20),
      );
    },
  );

  testWidgets('R dialog displays full canonical contract choices and price', (
    tester,
  ) async {
    final run = _offers(LiteBountyContract.ashley);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return TextButton(
              onPressed: () async => showLiteBountyHunter(context, run),
              child: const Text('Contratti'),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Contratti'));
    await tester.pumpAndSettle();
    expect(find.text(LiteBountyContract.vendorLabel), findsOneWidget);
    expect(find.text('Ashley'), findsOneWidget);
    expect(find.textContaining(LiteHero.ashley.openName), findsOneWidget);
  });
}
