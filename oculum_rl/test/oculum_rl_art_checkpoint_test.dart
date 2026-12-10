import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _origin = Point<double>(14, 11);
const _target = Point<double>(21, 11);
const _account = 'ospite';

LiteRun _world(LiteHero hero, {int players = 1}) =>
    LiteRun(
        seed: 12773,
        hero: hero,
        weapon: LiteWeapon.spadaScudo,
        playerCount: players,
      )
      ..position = _origin
      ..obstacles.clear()
      ..fauna.clear()
      ..enemies.clear();

LiteRun _restore(LiteRun run, {bool wire = false}) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: wire)))
      as Map<String, dynamic>,
);

OculumLiteCoop _master(LiteRun run, int epoch) {
  final master = OculumLiteCoop(
    runId: 'regression-arts',
    localAccount: 'master',
    localSessionId: 'master-$epoch',
    epoch: epoch,
    authority: run,
    send: (_) async => true,
  );
  addTearDown(master.dispose);
  return master;
}

void _guestCast(OculumLiteCoop coop, int input, {int? epoch}) {
  coop.receive(
    {
      'kind': 'playInput',
      'runId': coop.runId,
      'epoch': epoch ?? coop.epoch,
      'stage': coop.authority!.stage,
      'arena': coop.authority!.inputArena,
      'input': input,
      'move': [0, 0],
      'aim': [_target.x, _target.y],
      'restAction': {'kind': 'art', 'id': input},
    },
    account: _account,
    sessionId: 'guest-device',
    verifiedMaster: false,
  );
}

void _tick(LiteRun run, int centiseconds) {
  for (var i = 0; i < centiseconds; i++) {
    run.step(.01);
  }
}

void main() {
  test(
    'a fixed Martial Art without a Grimorio keeps its recovery on reload',
    () {
      final run = _world(LiteHero.guardiaSolare);
      expect(run.supply.hasGrimoire, isFalse);
      expect(run.useLearnedArt(_target), isTrue);
      expect(run.useLearnedArt(_target), isFalse);
      final expected = LiteLearnedArt.pattuglia.cooldown;
      final resumed = _restore(run);
      expect(resumed.supply.artCooldown, expected);
      expect(resumed.useLearnedArt(_target), isFalse);
      expect(_restore(run, wire: true).supply.artCooldown, expected);
      _tick(resumed, 232);
      expect(resumed.useLearnedArt(_target), isTrue);
    },
  );

  test('a new Master preserves the guest’s fixed Martial Art cooldown', () {
    final run = _world(LiteHero.evasore, players: 2);
    expect(
      run.addCoopFighter(
        _account,
        'Ospite',
        LiteHero.cavaliereLunare,
        LiteWeapon.spadaScudo,
      ),
      isTrue,
    );
    final guest = run.coopFighter(_account)!..position = _origin;
    final enemy = LiteEnemy(1001, LiteEnemyKind.slime, const Point(16, 11), 100)
      ..stunned = 100;
    run.enemies.add(enemy);
    final old = _master(run, 6);
    _guestCast(old, 1);
    final expected = LiteLearnedArt.lame.cooldown;
    expect(guest.supply.artCooldown, expected);
    expect(enemy.hp, 84);

    final resumed = _restore(run)..suspendCoopControls();
    final incoming = resumed.coopFighter(_account)!;
    final newMaster = _master(resumed, 7);
    expect(incoming.supply.artCooldown, expected);
    _guestCast(newMaster, 1, epoch: 6);
    expect(incoming.connected, isFalse);
    _guestCast(newMaster, 1);
    expect(incoming.connected, isTrue);
    expect(resumed.enemies.single.hp, 84);
    _tick(resumed, 282);
    _guestCast(newMaster, 2);
    expect(incoming.supply.artCooldown, expected);
    expect(resumed.enemies.single.hp, lessThan(84));
  });

  for (final extra in [false, true]) {
    final name = extra ? 'extra' : 'primary';
    test('Eco velata keeps its full 8.8s recovery as the $name Art', () {
      final run = _world(extra ? LiteHero.guardiaSolare : LiteHero.evasore)
        ..stage = 5
        ..restHub = true
        ..obser = 1000;
      expect(run.buyRestItem(LiteRestItem.artEcoVelata), isTrue);
      run.restHub = false;
      expect(run.useLearnedArt(_target, null, extra), isTrue);
      final expected = LiteLearnedArt.ecoVelata.cooldown;
      double remaining(LiteRun game) =>
          extra ? game.supply.extraArtCooldown : game.supply.artCooldown;
      final resumed = _restore(run);
      expect(remaining(resumed), expected);
      expect(remaining(_restore(run, wire: true)), expected);
      _tick(resumed, 820);
      expect(resumed.clones, isEmpty);
      expect(resumed.useLearnedArt(_target, null, extra), isFalse);
      _tick(resumed, 65);
      expect(resumed.useLearnedArt(_target, null, extra), isTrue);
    });
  }
}
