import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const center = Point<double>(17, 11);
const aim = Point<double>(23, 11);
const targetPosition = Point<double>(19.1, 12.14);
const hammerArt = AssetImage('assets/oculum/lite/martello-clown.webp');

LiteRun match({
  bool coop = false,
  bool hostOwns = true,
  LiteWeapon weapon = LiteWeapon.arco,
}) {
  final run =
      LiteRun(
          seed: 251,
          hero: LiteHero.evasore,
          weapon: weapon,
          playerCount: coop ? 2 : 1,
        )
        ..position = center
        ..obstacles.clear()
        ..fauna.clear()
        ..enemies.clear();
  if (coop) {
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, weapon),
      isTrue,
    );
    run.coopFighter('guest')!.position = center;
    run.position = const Point(11, 12);
  }
  return LiteRun.fromJson(
    run.toJson()
      ..['secretRelics'] = {
        if (hostOwns) '': ['clownHammer'],
        if (coop) 'guest': ['clownHammer'],
      },
  );
}

LiteEnemy place(
  LiteRun run, {
  Point<double> at = targetPosition,
  int id = 902,
  bool animal = false,
}) {
  final enemy = LiteEnemy(
    id,
    animal ? LiteEnemyKind.pollo : LiteEnemyKind.costrutto,
    at,
    8000,
  )..stunned = 100;
  (animal ? run.fauna : run.enemies).add(enemy);
  return enemy;
}

Map<String, dynamic>? hammerFrame(LiteRun run) =>
    run.toJson(includeEffects: true)['clownHammer'] as Map<String, dynamic>?;

void release(LiteRun run, {bool guest = false, bool removeShots = true}) {
  if (guest) {
    expect(
      run.setCoopControls('guest', const Point(0, 0), aim, attack: true),
      isTrue,
    );
  } else {
    expect(run.attack(aim), isTrue);
  }
  for (var step = 0; step < 100 && hammerFrame(run) == null; step++) {
    run.step(.01);
  }
  expect(hammerFrame(run), isNotNull);
  if (removeShots) run.projectiles.clear();
}

void tick(LiteRun run, double seconds) {
  final steps = (seconds * 100).ceil();
  for (var i = 0; i < steps; i++) {
    run.step(seconds / steps);
  }
}

void main() {
  test(
    'la balestra carica prima che parta il martello e colpisce una volta',
    () {
      final run = match(weapon: LiteWeapon.balestraRunica);
      final target = place(run);
      final animal = place(
        run,
        animal: true,
        at: const Point(18, 11.8),
        id: 903,
      );
      final ally = LiteClone(const Point(18, 12), 50, LiteWeapon.guanti)
        ..cooldown = 40;
      run.clones.add(ally);
      expect(run.clownHammerPose()?.swing, 0);
      expect(run.attack(aim), isTrue);
      expect(hammerFrame(run), isNull);
      for (var i = 0; i < 80 && hammerFrame(run) == null; i++) {
        run.step(.01);
      }
      expect(hammerFrame(run), isNotNull);
      expect(run.attack(aim), isFalse);
      run.projectiles.clear();
      tick(run, .11);
      expect(target.hp, target.maxHp);
      tick(run, .07);
      final hpAfterStrike = target.hp;
      expect(hpAfterStrike, lessThan(target.maxHp));
      tick(run, .2);
      expect(target.hp, hpAfterStrike);
      expect(hammerFrame(run), isNull);
      expect(animal.hp, animal.maxHp);
      expect(ally.hp, 50);
    },
  );

  test('i ripari bloccano il martello anche se entrano dopo il rilascio', () {
    final run = match();
    final target = place(run);
    release(run);
    final barrier = LiteObstacle(17.8, 11.2, .53, 1.5, breakable: true, hp: 99);
    run.obstacles.add(barrier);
    tick(run, .15);
    expect(target.hp, target.maxHp);
    expect(barrier.hp, 99);
    expect(run.clownHammerPose()!.position.x, lessThan(18.45));
  });

  test('rilascio ospite si replica e riprende dal checkpoint una volta', () {
    final run = match(coop: true, hostOwns: false);
    final guest = run.coopFighter('guest')!;
    final enemy = place(run);
    expect(run.clownHammerPose(), isNull);
    expect(run.clownHammerPose(guest), isNotNull);
    release(run, guest: true);
    tick(run, .06);
    final view = LiteRun.fromJson(run.toJson(includeEffects: true));
    final viewGuest = view.coopFighter('guest')!;
    expect(view.clownHammerPose(), isNull);
    expect(
      view
          .clownHammerPose(viewGuest)!
          .position
          .distanceTo(run.clownHammerPose(guest)!.position),
      lessThan(1e-8),
    );
    expect(
      view.clownHammerPose(viewGuest)!.angle,
      closeTo(run.clownHammerPose(guest)!.angle, 1e-8),
    );

    final checkpoint = LiteRun.fromJson(run.toJson());
    tick(run, .15);
    tick(checkpoint, .15);
    final after = enemy.hp;
    expect(after, lessThan(enemy.maxHp));
    expect(checkpoint.enemies.firstWhere((e) => e.id == enemy.id).hp, after);
    final resumed = LiteRun.fromJson(checkpoint.toJson());
    tick(resumed, .17);
    expect(resumed.enemies.firstWhere((e) => e.id == enemy.id).hp, after);
    expect(hammerFrame(resumed), isNull);
  });

  test('Doppie Lame producono una sola orbitata per azione', () {
    final run = match(weapon: LiteWeapon.doppieLame);
    place(run);
    release(run);
    final swings = hammerFrame(run)!['swings'] as List;
    expect(swings, hasLength(1));
    tick(run, .12);
    final later = (hammerFrame(run)!['swings'] as List).single as List;
    expect(later[1], closeTo(.12, 1e-7));
  });

  test('la pistola al massimo non perde il colpo precedente', () {
    final setup =
        LiteRun(
            seed: 251,
            hero: LiteHero.assassino,
            weapon: LiteWeapon.pistolaRicognitore,
            assassinTactical: true,
          )
          ..position = center
          ..obstacles.clear()
          ..fauna.clear()
          ..enemies.clear();
    final run = LiteRun.fromJson(
      setup.toJson()
        ..['secretRelics'] = {
          '': ['clownHammer'],
        }
        ..['supplies'] = {
          'forge': {'pistolaRicognitore': 12},
        },
    );
    final foe = place(run);
    expect(run.pistolRounds(), 12);
    release(run);
    tick(run, .131);
    expect(foe.hp, foe.maxHp);
    release(run);
    expect(hammerFrame(run)!['swings'], hasLength(2));
    tick(run, .015);
    final first = foe.hp;
    expect(first, lessThan(foe.maxHp));
    tick(run, .14);
    expect(foe.hp, lessThan(first));
    final afterBoth = foe.hp;
    tick(run, .22);
    expect(foe.hp, afterBoth);
  });

  testWidgets('l’arena mostra il martello tra preparazione, colpo e recupero', (
    tester,
  ) async {
    final run = match();
    place(run);
    final capture = GlobalKey();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(960, 540);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: capture,
          child: OculumLiteArena(run: run),
        ),
      ),
    );
    await tester.runAsync(() async {
      final fonts = FontLoader('Poppins')
        ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Poppins-SemiBold.ttf'));
      await fonts.load();
      await precacheImage(
        hammerArt,
        tester.element(find.byType(OculumLiteArena)),
      );
    });
    await tester.pumpAndSettle();
    final directory = Platform.environment['OCULUM_CLOWN_HAMMER_CAPTURE'];
    final fingerprints = <int>{};
    const frames = 18;
    for (var i = 0; i < frames; i++) {
      if (i == 2) {
        release(run, removeShots: false);
      } else {
        tick(run, .025);
      }
      tester.element(find.byType(OculumLiteArena)).markNeedsBuild();
      await tester.pump();
      final hash = await tester.runAsync(() async {
        final boundary =
            capture.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!
            .buffer
            .asUint8List();
        image.dispose();
        if (directory != null) {
          final frame = i.toString().padLeft(3, '0');
          await File('$directory/hammer-$frame.png').writeAsBytes(bytes);
        }
        return Object.hashAll(bytes);
      });
      fingerprints.add(hash!);
    }
    expect(fingerprints.length, greaterThan(12));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
