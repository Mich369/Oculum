import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const center = Point<double>(17, 11);
const aim = Point<double>(23, 11);

LiteRun match({LiteHero hero = LiteHero.brigantePet, bool online = false}) => LiteRun(
  seed: 251,
  hero: hero,
  weapon: LiteWeapon.spadoneBrigante,
  playerCount: online ? 2 : 1,
  explorationRoutes: false,
)
  ..position = center
  ..obstacles.clear()
  ..fauna.clear()
  ..enemies.clear();

LiteEnemy place(LiteRun run, int id, Point<double> at, {bool alerted = true}) {
  final enemy = LiteEnemy(id, LiteEnemyKind.costrutto, at, 8000)
    ..stunned = 250
    ..cooldown = 250
    ..guard = (LiteGuard(at)
      ..facing = const Point(1, 0)
      ..mode = alerted ? LiteGuardMode.allerta : LiteGuardMode.ronda);
  run.enemies.add(enemy);
  return enemy;
}

void tick(LiteRun run, double seconds, {Point<double> move = const Point(0, 0)}) {
  final steps = (seconds * 120).ceil();
  for (var i = 0; i < steps; i++) {
    run.step(seconds / steps, move: move);
  }
}

void main() {
  test('spadone da fermo, solo allertati, una volta al giro e si interrompe', () {
    final run = match();
    final foe = place(run, 801, const Point(19.2, 11));
    final neutral = place(run, 802, const Point(19.2, 11.6), alerted: false)
      ..guard = null;
    tick(run, 5.95);
    expect(run.briganteSwordOrbit(), isNull);
    tick(run, .75);
    expect(run.briganteSwordOrbit(), isNotNull);
    expect(foe.hp, lessThan(foe.maxHp));
    expect(neutral.hp, neutral.maxHp);
    final afterOneHit = foe.hp;
    tick(run, .15);
    expect(foe.hp, afterOneHit);
    final remote = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(remote.briganteSwordOrbit()!.$1.distanceTo(run.briganteSwordOrbit()!.$1),
      lessThan(1e-7));
    tick(run, .04, move: const Point(1, 0));
    expect(run.briganteSwordOrbit(), isNull);
  });

  test('Brigante ospite gira la lama senza attivare l’host', () {
    final run = match(hero: LiteHero.evasore, online: true);
    expect(run.addCoopFighter('guest', 'Brigante', LiteHero.brigantePet,
      LiteWeapon.spadoneBrigante), isTrue);
    final guest = run.coopFighter('guest')!..position = center;
    run.position = const Point(6, 10);
    final foe = place(run, 811, const Point(19.2, 11));
    expect(guest.maxBlockResistance, 120);
    for (var i = 0; i < 75; i++) {
      run.setCoopControls('guest', const Point(0, 0), aim, attack: false);
      tick(run, .09);
    }
    expect(run.briganteSwordOrbit(), isNull);
    expect(run.briganteSwordOrbit(guest), isNotNull);
    expect(foe.hp, lessThan(foe.maxHp));
    run.setCoopControls('guest', const Point(1, 0), aim, attack: false);
    expect(run.briganteSwordOrbit(guest), isNull);
  });

  test('al nono attacco in F il fronte avanza, consuma 10 e cura entro il ventaglio', () {
    final run = match();
    final target = place(run, 821, const Point(19, 11));
    final distant = place(run, 822, const Point(25, 11));
    final backwards = place(run, 823, const Point(15, 11));
    final ally = LiteClone(const Point(24, 10.3), 150, LiteWeapon.spadaScudo)
      ..hp = 30
      ..cooldown = 500;
    run.clones.add(ally);
    expect(run.maxBlockResistance, 120);
    expect(run.attack(aim), isTrue);
    tick(run, 1.10);
    expect(run.briganteGuardHits(), 0);
    run.setBlocking(true);
    for (var hit = 1; hit <= 8; hit++) {
      expect(run.attack(aim), isTrue, reason: 'colpo $hit');
      tick(run, 1.10);
      expect(run.briganteGuardHits(), hit);
    }
    final rearHp = backwards.hp;
    final farHp = distant.hp;
    final allyHp = ally.hp;
    expect(run.attack(aim), isTrue);
    for (var i = 0; i < 84 && run.briganteGuardWaves.isEmpty; i++) {
      tick(run, .01);
    }
    expect(run.briganteGuardWaves, hasLength(1));
    expect(run.blockResistance, 110);
    expect(run.briganteGuardHits(), 0);
    expect(distant.hp, farHp);
    expect(target.hp, lessThan(target.maxHp));
    final replica = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(replica.briganteGuardWaves.single.radius, run.briganteGuardWaves.single.radius);
    tick(run, .90);
    expect(distant.hp, lessThan(farHp));
    expect(backwards.hp, rearHp);
    expect(ally.hp, greaterThan(allyHp));
    expect(run.briganteGuardWaves, isEmpty);
  });

  testWidgets('l’arena disegna pose e lama orbitante a corpo intero', (tester) async {
    final run = match()..lookAt(aim);
    place(run, 831, const Point(19.4, 11.1));
    const assets = [
      'brigante-pet-spadone-ink.webp',
      'brigante-pet-giro-pistola-ink.webp',
      'brigante-pet-lama-in-orbita.webp',
    ];
    final capture = GlobalKey();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(960, 540);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => tester.view.resetPhysicalSize());
    await tester.pumpWidget(MaterialApp(home: RepaintBoundary(
      key: capture, child: OculumLiteArena(run: run),
    )));
    await tester.runAsync(() async {
      final context = tester.element(find.byType(OculumLiteArena));
      for (final asset in assets) {
        await precacheImage(AssetImage('assets/oculum/lite/$asset'), context);
      }
    });
    await tester.pumpAndSettle();
    final directory = Platform.environment['OCULUM_BRIGANTE_CAPTURE'];
    tick(run, 5.9);
    final fingerprints = <int>{};
    for (var i = 0; i < 42; i++) {
      tick(run, i == 40 ? .12 : .05, move: i >= 40 ? const Point(1, 0) : const Point(0, 0));
      tester.element(find.byType(OculumLiteArena)).markNeedsBuild();
      await tester.pump();
      final hash = await tester.runAsync(() async {
        final boundary = capture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
        image.dispose();
        if (directory != null) {
          final frame = i.toString().padLeft(3, '0');
          await File('$directory/brigante-$frame.png').writeAsBytes(bytes);
        }
        return Object.hashAll(bytes);
      });
      fingerprints.add(hash!);
    }
    expect(fingerprints.length, greaterThan(18));
    expect(run.briganteSwordOrbit(), isNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
