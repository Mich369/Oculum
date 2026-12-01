import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const _at = Point<double>(15, 10);
const _zero = Point<double>(0, 0);
const _guest = 'nature-guest';
const _innocent = 'nature-innocent';
const _rooms = [0, 1, 2, 3, 4, 5];

LiteRun _world({
  int floor = 0,
  bool blameHost = false,
  bool blameGuest = false,
}) {
  var run = LiteRun(
    seed: 456,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.guanti,
    playerCount: 3,
  );
  for (final account in [_guest, _innocent]) {
    expect(
      run.addCoopFighter(account, account, LiteHero.evasore, LiteWeapon.guanti),
      isTrue,
    );
  }
  run
    ..stage = floor
    ..position = _at
    ..stageClear = true
    ..enemies.clear()
    ..obstacles.clear()
    ..fauna.clear();
  for (final fighter in run.coopFighters) {
    fighter.position = _at;
  }
  run = LiteRun.fromJson({
    ...run.toJson(),
    if (blameHost) 'provokedRooms': _rooms,
    if (blameGuest)
      'motherNature': {
        'guests': {_guest: _rooms},
      },
  });
  return run;
}

void _tick(LiteRun run, double seconds) {
  const rate = 100;
  for (var i = 0; i < (seconds * rate).round(); i++) {
    for (final fighter in run.coopFighters) {
      run.setCoopControls(fighter.account, _zero, _at, attack: false);
    }
    run.step(1 / rate);
  }
}

void _awaitWarning(LiteRun run, {double maxSeconds = 30}) {
  for (var i = 0; i < maxSeconds * 100; i++) {
    _tick(run, .01);
    if (run.motherNatureCues.any((cue) => !cue.striking)) return;
  }
  fail('Mano di Madre Natura assente entro il limite.');
}

void main() {
  test(
    'legacy host provocations apply only to the host after the sixth floor',
    () {
      final run = _world(floor: 5, blameHost: true);
      expect(run.provokedFaunaRooms, 6);
      expect(run.faunaAggressive, isFalse);
      run.stage = 6;
      expect(run.faunaAggressive, isTrue);
      expect(run.faunaAggressiveFor(run.coopFighter(_guest)), isFalse);
      final reloaded = LiteRun.fromJson(run.toJson());
      expect(reloaded.faunaAggressive, isTrue);
      expect(
        reloaded.faunaAggressiveFor(reloaded.coopFighter(_guest)),
        isFalse,
      );
    },
  );

  test('six distinct guest attacks mark that guest in the resumed run', () {
    var run = _world();
    for (var i = 0; i < 6; i++) {
      run.stage = i;
      final player = run.coopFighter(_guest)!;
      player
        ..position = _at
        ..cooldown = 0;
      final target = _at + const Point<double>(.7, 0);
      final chicken = LiteEnemy(800 + i, LiteEnemyKind.pollo, target, 100);
      run.fauna.add(chicken);
      run.setCoopControls(_guest, _zero, target, attack: true);
      _tick(run, .68);
      final memory = run.toJson()['motherNature'] as Map;
      expect(memory['guests'][_guest], contains(i), reason: 'Provocazione sul piano $i');
      expect(run.faunaAggressiveFor(player), isFalse);
      run.fauna.clear();
      run = LiteRun.fromJson(run.toJson());
    }
    run.stage = 6;
    expect(run.faunaAggressive, isFalse);
    expect(run.faunaAggressiveFor(run.coopFighter(_guest)), isTrue);
    expect(run.faunaAggressiveFor(run.coopFighter(_innocent)), isFalse);
  });

  test('a fully parried guest attack provokes without scaring Gambio', () {
    final run = _world(floor: 12);
    final target = _at + const Point<double>(.7, 0);
    final gambio = LiteEnemy(830, LiteEnemyKind.gambio, target, 100);
    run.fauna.add(gambio);
    expect(run.setCoopControls(_guest, _zero, target, attack: true), isTrue);
    _tick(run, .68);
    expect(gambio.hp, 100);
    expect(gambio.shockSource, isNull);
    expect(gambio.shockRemaining, 0);
    expect(run.provokedFaunaRooms, 0);
    final saved = run.toJson();
    final actor = (saved['fauna'] as List).single as Map;
    expect(actor['activeGuard']['wear'][0], greaterThan(0));
    expect(actor.containsKey('gambioThreat'), isFalse);
    final reload = LiteRun.fromJson(saved);
    expect(reload.toJson()['motherNature']['guests'], {_guest: [12]});

    reload.stage = 13;
    reload.fauna.clear();
    expect(reload.setCoopControls(_guest, _zero, target, attack: true), isTrue);
    _tick(reload, .68);
    expect(reload.toJson()['motherNature']['guests'], {_guest: [12]});
  });

  test('Gambio pursues the disliked guest alone after a saved windup', () {
    var run = _world(floor: 7, blameGuest: true);
    final original = run.coopFighter(_guest)!;
    final target = _at + const Point<double>(.82, 0);
    run.fauna.add(LiteEnemy(835, LiteEnemyKind.gambio, target, 45));
    _tick(run, .76);
    expect(run.fauna.single.windup, greaterThan(0));
    run = LiteRun.fromJson(run.toJson());
    final guest = run.coopFighter(_guest)!;
    final innocent = run.coopFighter(_innocent)!;
    final hostLife = run.hp;
    final otherLife = innocent.hp;
    _tick(run, .5);
    expect(guest.hp, lessThan(original.hp));
    expect(run.hp, hostLife);
    expect(innocent.hp, otherLife);
  });

  test('floor 24 warning lasts .9 seconds and hits only its saved owner', () {
    var run = _world(floor: 23, blameGuest: true);
    _tick(run, 30);
    expect(run.motherNatureCues, isEmpty);

    run.stage = 24;
    _awaitWarning(run);
    _tick(run, .45);
    run = LiteRun.fromJson(run.toJson());
    final guest = run.coopFighter(_guest)!;
    final innocent = run.coopFighter(_innocent)!;
    final starting = guest.hp;
    final hostLife = run.hp;
    final otherLife = innocent.hp;
    expect(run.motherNatureCues.single.seconds, closeTo(.45, .015));
    _tick(run, .42);
    expect(guest.hp, starting);
    expect(run.motherNatureCues.single.striking, isFalse);
    _tick(run, .06);
    expect(guest.hp, lessThan(starting));
    expect(run.motherNatureCues.single.striking, isTrue);
    expect(run.hp, hostLife);
    expect(innocent.hp, otherLife);

    final struck = guest.hp;
    run = LiteRun.fromJson(run.toJson());
    _tick(run, .45);
    expect(run.coopFighter(_guest)!.hp, struck);
    expect(run.motherNatureCues, isEmpty);
  });

  test('moving out of the ground mark avoids the hand', () {
    final run = _world(floor: 24, blameGuest: true);
    _awaitWarning(run);
    final guest = run.coopFighter(_guest)!;
    final before = guest.hp;
    guest.position = _at + const Point<double>(2, 0);
    _tick(run, .92);
    expect(guest.hp, before);
    expect(run.motherNatureCues.single.striking, isTrue);
  });

  test('a later displayed floor produces a sooner warning', () {
    final start = _world(floor: 24, blameHost: true);
    final later = _world(floor: 24, blameHost: true)..thirdRoom = 7;
    expect(later.visibleCampaignFloor, greaterThan(24));
    _awaitWarning(start);
    _awaitWarning(later);
    expect(later.time, lessThan(start.time));
  });

  testWidgets('the guest arena paints the warning and the strike', (
    tester,
  ) async {
    final run = _world(floor: 24, blameGuest: true);
    _awaitWarning(run);
    Widget arena() => MaterialApp(
      home: Scaffold(
        body: OculumLiteArena(run: run, focusAccount: _guest),
      ),
    );
    await tester.pumpWidget(arena());
    await tester.pump();
    expect(find.byType(OculumLiteArena), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
    expect(tester.takeException(), isNull);
    _tick(run, .94);
    await tester.pumpWidget(arena());
    await tester.pump();
    expect(run.motherNatureCues.single.striking, isTrue);
    expect(tester.takeException(), isNull);
  });

  test('merchant charges only the pardoned guest and clears their warning', () {
    var run = _world(floor: 24, blameHost: true, blameGuest: true);
    _awaitWarning(run);
    expect(run.motherNatureCues, hasLength(2));
    run.restHub = true;
    final guest = run.coopFighter(_guest)!..obser = 300;
    final innocent = run.coopFighter(_innocent)!..obser = 300;
    final start = run.obser = 300;
    const item = LiteRestItem.perdonoMadreNatura;
    final price = run.restPrice(item, fighter: guest);
    expect(run.buyRestItem(item, fighter: innocent), isFalse);
    expect(run.buyRestItem(item, fighter: guest), isTrue);
    expect(run.buyRestItem(item, fighter: guest), isFalse);
    expect(guest.obser, 300 - price);
    expect(innocent.obser, 300);
    expect(run.obser, start);
    expect(run.motherNatureCues, hasLength(1));
    expect(run.faunaAggressive, isTrue);
    expect(run.faunaAggressiveFor(guest), isFalse);
    run = LiteRun.fromJson(run.toJson());
    expect(run.faunaAggressive, isTrue);
    expect(run.faunaAggressiveFor(run.coopFighter(_guest)), isFalse);
  });
}
