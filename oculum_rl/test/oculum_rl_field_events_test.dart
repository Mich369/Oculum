import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const _guest = 'ospite';

LiteRun _setup(LiteFieldEventKind kind, {bool coOp = false}) {
  for (var seed = 1; seed < 192; seed++) {
    final run = LiteRun(
      seed: seed,
      hero: LiteHero.duplicatore,
      weapon: LiteWeapon.spadaScudo,
      explorationRoutes: true,
      suspendedRoutes: true,
      playerCount: coOp ? 2 : 1,
    );
    if (run.fieldEvent?.kind != kind) continue;
    return run
      ..enemies.clear()
      ..fauna.clear()
      ..stageClear = true;
  }
  throw StateError('No eligible seed for ${kind.name}');
}

LiteRun _checkpoint(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

void _tick(LiteRun run, double atLeast) {
  while (atLeast > 1e-9) {
    final dt = min(.20, atLeast);
    if (run.coopFighter(_guest) case final actor?) {
      run.setCoopControls(
        _guest,
        const Point(0, 0),
        actor.position,
        attack: false,
      );
    }
    run.step(dt);
    atLeast -= dt;
  }
}

LiteProjectile _bolt(Point<double> at, {int? owner, bool rival = false}) =>
    LiteProjectile(
      position: at,
      direction: const Point(1, 0),
      speed: 2,
      remaining: 1.5,
      damage: 12,
      fromEnemy: rival,
      sourceCloneId: owner,
      ownerCanHeal: owner == null,
    );

class _FieldCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

void main() {
  test('wax challenge rewards beat timing and saves the accepted hit once', () {
    var run = _setup(LiteFieldEventKind.waxPinata);
    final at = run.fieldEvent!.position;
    expect(run.fieldEvent!.command, contains('R'));
    expect(run.canUseFieldEvent(), isFalse);
    run.position = at + const Point(-.66, 0);
    expect(run.useRest(), isTrue);
    expect(run.fieldEvent!.command, contains('7 s'));
    expect(run.useRest(), isFalse);
    final money = run.obser;
    run.projectiles.addAll([_bolt(at), _bolt(at), _bolt(at, rival: true)]);
    _tick(run, .015);
    expect(run.fieldEvent!.score, 2);
    run = _checkpoint(run);
    expect(run.fieldEvent!.score, 2);
    expect(run.fieldEvent!.phase, LiteFieldEventPhase.active);
    run.projectiles.add(_bolt(at));
    _tick(run, .025);
    expect(
      run.fieldEvent!.score,
      2,
      reason: 'the hit lock also survives the checkpoint',
    );
    _tick(run, .41);
    // The eye is dark between bright beats.
    run.projectiles.add(_bolt(at));
    _tick(run, .025);
    expect(run.fieldEvent!.score, 3);

    _tick(run, 7);
    expect(run.fieldEvent!.phase, LiteFieldEventPhase.won);
    expect(run.obser - money, 14);
    run = _checkpoint(run);
    _tick(run, 7);
    expect(run.obser - money, 14);
    expect(run.useRest(), isFalse);
    expect(run.stageClear, isTrue);
  });

  test('normal melee hits the wax and an intervening obstacle protects it', () {
    final run = _setup(LiteFieldEventKind.waxPinata)..obstacles.clear();
    final at = run.fieldEvent!.position;
    run.position = at + const Point(-1.13, 0);
    expect(run.useFieldEvent(), isTrue);
    run.obstacles.add(LiteObstacle(at.x - .55, at.y - .36, .10, .72));
    expect(run.attack(at), isTrue);
    _tick(run, .36);
    expect(run.fieldEvent!.score, 0);
    run.obstacles.clear();
    _tick(run, .55);
    expect(run.attack(at), isTrue);
    _tick(run, .26);
    expect(run.fieldEvent!.score, greaterThan(0));
  });

  test('only the coop catcher of the real Echo obtains a persistent prize', () {
    var run = _setup(LiteFieldEventKind.runawayEcho, coOp: true);
    expect(
      run.addCoopFighter(_guest, 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    final at = run.fieldEvent!.position;
    run.coopFighter(_guest)!.position = at;
    run.setCoopControls(_guest, const Point(0, 0), at, attack: false);
    expect(run.useRest(run.coopFighter(_guest)), isTrue);
    expect(
      run.useFieldEvent(run.coopFighter(_guest)),
      isFalse,
      reason: 'head start',
    );
    expect(run.fieldEvent!.echoes.where((echo) => echo.real), hasLength(1));
    expect(run.fieldEvent!.echoes, hasLength(4));
    final first = run.fieldEvent!.echoes.first.position;
    _tick(run, .95);
    expect(
      run.fieldEvent!.echoes.first.position.distanceTo(first),
      greaterThan(.20),
    );
    run = _checkpoint(run);
    final echoes = run.fieldEvent!.echoes;
    final guest = run.coopFighter(_guest)!;
    final hostMoney = run.obser;
    final guestMoney = guest.obser;
    final decoy = echoes.lastWhere((echo) => !echo.real);
    guest.position = decoy.position;
    expect(run.useRest(guest), isTrue);
    expect(run.fieldEvent!.phase, LiteFieldEventPhase.active);
    expect(run.fieldEvent!.echoes, hasLength(3));
    expect(guest.obser, guestMoney);

    guest.position = run.fieldEvent!.echoes
        .singleWhere((echo) => echo.real)
        .position;
    expect(run.useRest(guest), isTrue);
    expect(run.fieldEvent!.phase, LiteFieldEventPhase.won);
    expect(guest.obser - guestMoney, 45);
    expect(run.obser, hostMoney);
    expect(guest.supply.scrolls[LiteScroll.velo], 1);
    expect(run.useRest(guest), isFalse);
    run = _checkpoint(run);
    expect(run.coopFighter(_guest)!.obser - guestMoney, 45);
    expect(run.fieldEvent!.echoes, isEmpty);
    expect(run.useFieldEvent(run.coopFighter(_guest)), isFalse);
  });

  test('skip a live optional event and keep the old floor resumable', () {
    var run = _setup(LiteFieldEventKind.runawayEcho);
    final raw = run.toJson()..remove('fieldEvent');
    expect(LiteRun.fromJson(raw).fieldEvent, isNull);
    run.position = run.fieldEvent!.position;
    expect(run.useFieldEvent(), isTrue);
    run.position = run.portalPosition;
    final floor = run.stage;
    expect(run.advance(), isTrue);
    expect(run.stage, floor + 1);
    expect(run.fieldEvent?.phase == LiteFieldEventPhase.active, isFalse);
  });

  test('wax pays each contributor once even when the guest reconnects', () {
    var run = _setup(LiteFieldEventKind.waxPinata, coOp: true);
    expect(
      run.addCoopFighter(_guest, 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    final at = run.fieldEvent!.position;
    final guest = run.coopFighter(_guest)!;
    final hostMoney = run.obser;
    final guestMoney = guest.obser;
    run.position = at;
    guest.position = at;
    expect(run.useRest(), isTrue);
    run.projectiles.addAll([_bolt(at), _bolt(at, owner: guest.id)]);
    _tick(run, .015);
    expect(run.fieldEvent!.score, 4);
    _tick(run, .44);
    run.projectiles.add(_bolt(at, owner: guest.id));
    _tick(run, .015);
    expect(run.fieldEvent!.score, 5);

    // Leave the same actor in the host's run while its controls time out.
    for (var frame = 0; frame < 35; frame++) {
      run.step(.20);
    }
    expect(guest.connected, isFalse);
    expect(run.obser - hostMoney, 11);
    expect(guest.obser - guestMoney, 14);
    expect(run.fieldEvent!.phase, LiteFieldEventPhase.won);

    run = _checkpoint(run);
    final rejoined = run.coopFighter(_guest)!;
    expect(rejoined.id, guest.id);
    run.setCoopControls(
      _guest,
      const Point(0, 0),
      rejoined.position,
      attack: false,
      rest: true,
    );
    _tick(run, 7);
    expect(rejoined.connected, isTrue);
    expect(run.obser - hostMoney, 11);
    expect(rejoined.obser - guestMoney, 14);
    expect(run.fieldEvent!.phase, LiteFieldEventPhase.won);
  });

  test('the chase expires at its deadline and awards no prize', () {
    var run = _setup(LiteFieldEventKind.runawayEcho);
    final money = run.obser;
    run.position = run.fieldEvent!.position;
    expect(run.useRest(), isTrue);
    _tick(run, 13.99);
    expect(run.fieldEvent!.phase, LiteFieldEventPhase.active);
    expect(run.fieldEvent!.echoes.where((echo) => echo.real), hasLength(1));
    run = _checkpoint(run);
    _tick(run, .01);
    expect(run.fieldEvent!.phase, LiteFieldEventPhase.expired);
    expect(run.fieldEvent!.remaining, 0);
    expect(run.fieldEvent!.echoes, isEmpty);
    expect(run.obser, money);
    expect(run.supply.scrolls[LiteScroll.velo], isNull);
    expect(run.useFieldEvent(), isFalse);
  });

  test('the chase interaction yields to an open portal even in range', () {
    for (final coOp in [false, true]) {
      final run = _setup(LiteFieldEventKind.runawayEcho, coOp: coOp);
      run.position = run.fieldEvent!.position;
      expect(run.useFieldEvent(), isTrue);
      _tick(run, .90);
      final portal = run.portalPosition;
      final state = run.toJson();
      final event = state['fieldEvent'] as Map;
      event['echoes'] = [
        [
          [portal.x, portal.y],
          true,
          0,
          0,
        ],
      ];
      final restored = LiteRun.fromJson(state)..position = portal;
      expect(restored.coopPortalOpen, isTrue);
      expect(restored.hasPortalNearby, isTrue);
      expect(restored.fieldEvent!.phase, LiteFieldEventPhase.active);
      expect(restored.canUseFieldEvent(), isFalse);
      expect(restored.useFieldEvent(), isFalse);
      if (!coOp) expect(restored.advance(), isTrue);
    }
  });

  testWidgets('arena draws the wax atlas and the set of four field echoes', (
    tester,
  ) async {
    final wax = _setup(LiteFieldEventKind.waxPinata)..obstacles.clear();
    final chase = _setup(LiteFieldEventKind.runawayEcho)..obstacles.clear();
    Future<int> draw(LiteRun run) async {
      await tester.pumpWidget(MaterialApp(home: OculumLiteArena(run: run)));
      final arena = find.byType(OculumLiteArena);
      await tester.runAsync(
        () => precacheImage(
          const AssetImage('assets/oculum/lite/sfide-facoltative-ink.webp'),
          tester.element(arena),
        ),
      );
      await tester.pumpAndSettle();
      final painter = tester
          .widget<CustomPaint>(
            find.descendant(of: arena, matching: find.byType(CustomPaint)),
          )
          .painter!;
      final canvas = _FieldCanvas();
      painter.paint(canvas, const Size(800, 600));
      return canvas.invocations.where((record) {
        final call = record.invocation;
        if (call.memberName != #drawImageRect) return false;
        final image = call.positionalArguments.first as ui.Image;
        return image.width == 1152 &&
            image.height == 768 &&
            (call.positionalArguments[1] as Rect).width == 384;
      }).length;
    }

    wax.position = wax.fieldEvent!.position;
    expect(await draw(wax), 1);
    chase.position = chase.fieldEvent!.position;
    expect(chase.useFieldEvent(), isTrue);
    _tick(chase, .95);
    final echoes = chase.fieldEvent!.echoes;
    expect(echoes, hasLength(4));
    final visibleEchoes = echoes
        .where((echo) => !chase.bushBlocksSight(chase.position, echo.position))
        .length;
    expect(visibleEchoes, greaterThanOrEqualTo(3));
    expect(await draw(chase), visibleEchoes);
    await tester.pumpWidget(const SizedBox());
  });
}
