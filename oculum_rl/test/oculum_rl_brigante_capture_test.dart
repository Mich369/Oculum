import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

Iterable<LiteClone> followers(LiteRun run) =>
    run.clones.where((ally) => ally.capturedMonster != null);

LiteRun room({LiteHero hero = LiteHero.brigantePet, bool coop = false}) =>
    LiteRun(
        seed: 991,
        hero: hero,
        weapon: LiteWeapon.spadoneBrigante,
        playerCount: coop ? 2 : 1,
        explorationRoutes: false,
      )
      ..position = const Point(7, 11)
      ..obstacles.clear()
      ..fauna.clear()
      ..enemies.clear();

LiteEnemy target(
  LiteRun run,
  int id,
  Point<double> near, {
  LiteEnemyKind kind = LiteEnemyKind.rasvyr,
}) {
  final actor = LiteEnemy(id, kind, near + const Point<double>(1.65, 0), 80)
    ..hp = 1
    ..cooldown = 120;
  run.stageClear = false;
  run.enemies.add(actor);
  return actor;
}

void resolve(LiteRun run, LiteEnemy victim) {
  for (var i = 0; i < 110 && victim.hp > 0; i++) {
    run.step(.012);
  }
  expect(victim.hp, 0);
}

void enterActRoom(LiteRun run, LiteRealm realm, int roomNumber) {
  run
    ..stage = LiteRun.secondActEntranceFloor
    ..restHub = true
    ..stageClear = true
    ..position = run.portalPosition;
  expect(run.enterSecondAct(realm), isTrue);
  while (run.actRoom < roomNumber) {
    run
      ..stageClear = true
      ..position = run.portalPosition;
    expect(run.advanceActTwo(), isTrue);
  }
  run.obstacles.clear();
}

Map<String, dynamic> captureFrame(LiteRun run, {bool legacy = false}) {
  final frame = jsonDecode(
    jsonEncode(run.toJson(includeEffects: true)),
  ) as Map<String, dynamic>;
  if (legacy) {
    for (final clone in frame['clones'] as List) {
      if (clone['capturedMonster'] case final Map creature) {
        creature
          ..remove('fiveFlames')
          ..remove('patalpaMeals');
      }
    }
  }
  return frame;
}

List<LiteRun> guestFollowerFrames(LiteRun run, String account) {
  final replica = OculumLiteCoop(
    runId: 'brigante-varianti',
    localAccount: account,
    send: (_) async => true,
  );
  addTearDown(replica.dispose);
  final frames = <LiteRun>[];
  for (final (index, legacy) in [false, true].indexed) {
    replica.receive(
      {
        'kind': 'playState',
        'runId': replica.runId,
        'frame': index + 1,
        'world': captureFrame(run, legacy: legacy),
      },
      account: 'master',
      sessionId: 'master-transport',
      verifiedMaster: true,
    );
    frames.add(replica.run!);
  }
  return frames;
}

({LiteRun run, double scale}) captureGrownPatalpa({bool coop = false}) {
  final run = room(coop: coop);
  if (coop) {
    expect(
      run.addCoopFighter('ospite', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
  }
  enterActRoom(run, LiteRealm.caramella, 2);
  final foe = run.enemies.singleWhere(
    (enemy) => enemy.kind == LiteEnemyKind.patalpa,
  );
  final prey = run.fauna.singleWhere(
    (animal) => animal.kind == LiteEnemyKind.pollo,
  );
  run.enemies.retainWhere((enemy) => enemy == foe);
  run.fauna.retainWhere((animal) => animal == prey);
  run.position = const Point(7, 11);
  if (coop) run.coopFighters.single.position = const Point(7, 8);
  foe.position = const Point(14, 11);
  prey.position = const Point(14.55, 11);
  for (var tick = 0; tick < 220 && foe.patalpaMeals == 0; tick++) {
    run.step(.012);
  }
  expect(prey.hp, 0);
  expect(foe.patalpaMeals, 1);
  expect(foe.patalpaScale, greaterThan(1));
  run.position = const Point(12.35, 11);
  foe
    ..cooldown = 120
    ..hp = 1;
  expect(run.attack(foe.position), isTrue);
  resolve(run, foe);
  run.enemies.clear();
  return (run: run, scale: foe.patalpaScale);
}

void expectPatalpaFollower(
  LiteRun run, {
  required int meals,
  required double scale,
}) {
  final follower = followers(run).single;
  expect(follower.ownerId, 0);
  final visual = follower.capturedMonster!.visualActor(follower);
  expect(visual.kind, LiteEnemyKind.patalpa);
  expect(visual.patalpaMeals, meals);
  expect(visual.patalpaScale, scale);
  expect(visual.patalpaPose, LitePatalpaPose.bipede);
}

List<({int tick, double damage})> followerAttacks(LiteRun run) {
  final follower = followers(run).single;
  final guest = follower.ownerId == 0 ? null : run.coopFighters.single;
  final owner = guest?.position ?? run.position;
  follower
    ..position = owner
    ..cooldown = 0;
  final dummy = target(run, 7200, owner)
    ..hp = 80
    ..stunned = 10;
  final strikes = <({int tick, double damage})>[];
  for (var tick = 0; tick < 140; tick++) {
    if (guest != null) {
      run.setCoopControls(
        guest.account,
        const Point(0, 0),
        dummy.position,
        attack: false,
      );
    }
    final previous = dummy.hp;
    run.step(.012);
    if (dummy.hp < previous) {
      strikes.add((tick: tick, damage: previous - dummy.hp));
    }
  }
  expect(strikes.length, greaterThanOrEqualTo(2));
  return strikes;
}

class _CaptureCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

Future<void> expectArenaUsesAtlas(
  WidgetTester tester,
  LiteRun run,
  String atlasPath,
) async {
  final finder = find.byType(OculumLiteArena);
  await tester.pumpWidget(MaterialApp(home: OculumLiteArena(run: run)));
  final atlas = (await tester.runAsync(() async {
    final stream = AssetImage(atlasPath)
        .resolve(createLocalImageConfiguration(tester.element(finder)));
    final image = Completer<ImageInfo>();
    final listener = ImageStreamListener((frame, _) => image.complete(frame));
    stream.addListener(listener);
    final result = await image.future;
    stream.removeListener(listener);
    return result;
  }))!;
  await tester.pumpAndSettle();
  final painter = tester
      .widget<CustomPaint>(
        find.descendant(of: finder, matching: find.byType(CustomPaint)),
      )
      .painter!;
  final canvas = _CaptureCanvas();
  painter.paint(canvas, const Size(800, 600));
  final used = canvas.invocations.any(
    (draw) =>
        draw.invocation.memberName == #drawImageRect &&
        (draw.invocation.positionalArguments.first as ui.Image).isCloneOf(
          atlas.image,
        ),
  );
  atlas.dispose();
  await tester.pumpWidget(const SizedBox());
  expect(used, isTrue);
}

void main() {
  test('an ordinary captured monster has the same eight aiming sectors', () {
    final run = room();
    final victim = target(
      run,
      408,
      run.position,
      kind: LiteEnemyKind.scostubandito,
    );
    expect(run.attack(victim.position), isTrue);
    resolve(run, victim);
    final follower = followers(run).single;
    for (final direction in LiteActorFacing.values) {
      final frame = captureFrame(run);
      final clone = (frame['clones'] as List)
          .cast<Map<String, dynamic>>()
          .singleWhere((actor) => actor['id'] == follower.id);
      clone['poseAim'] = [direction.direction.x, direction.direction.y];
      final restored = LiteRun.fromJson(frame);
      final copy = followers(restored).single;
      expect(copy.capturedMonster!.visualActor(copy).poseFacing, direction);
    }
  });

  test('the fourth capture stays blocked after a death and checkpoint', () {
    var run = room();
    final kinds = [
      LiteEnemyKind.rasvyr,
      LiteEnemyKind.bunnys,
      LiteEnemyKind.miruscyrus,
      LiteEnemyKind.costrutto,
      LiteEnemyKind.solrel,
    ];
    for (var i = 0; i < kinds.length; i++) {
      if (i == 4) {
        followers(run).first.hp = 0;
        run = LiteRun.fromJson(captureFrame(run));
        run.obstacles.clear();
      }
      for (final follower in followers(run)) {
        follower.cooldown = 500;
      }
      final foe = target(run, 5600 + i, run.position, kind: kinds[i]);
      run.attack(foe.position);
      resolve(run, foe);
      for (var tick = 0; tick < 85; tick++) {
        run.step(.012);
      }
      expect(run.briganteCapturesOnFloor(), min(i + 1, 3));
      expect(followers(run).where((follower) => follower.hp > 0).length,
          i == 4 ? 2 : min(i + 1, 3), reason: 'kill $i');
    }
    expect(followers(run).map((follower) => follower.capturedMonster!.kind), [
      LiteEnemyKind.bunnys,
      LiteEnemyKind.miruscyrus,
    ]);
    final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(
      followers(restored).map((follower) => follower.capturedMonster!.kind),
      followers(run).map((follower) => follower.capturedMonster!.kind),
    );
    expect(restored.clones.map((ally) => ally.ownerId), everyElement(0));
  });

  test('left click fires beyond the old 13 m pistol reach', () {
    final run = room();
    final foe = LiteEnemy(5600, LiteEnemyKind.costrutto, const Point(22, 11), 80)
      ..hp = 1
      ..stunned = 10;
    run.enemies.add(foe);
    expect(run.attack(foe.position), isTrue);
    resolve(run, foe);
    expect(followers(run).single.capturedMonster!.kind, LiteEnemyKind.costrutto);
  });

  test('a captured Archon prepares and resolves its own impact', () {
    final run = room();
    final boss = target(run, 5601, run.position, kind: LiteEnemyKind.arconte);
    expect(run.attack(boss.position), isTrue);
    resolve(run, boss);
    final ally = followers(run).single..position = run.position;
    final dummy = target(run, 5602, run.position)..hp = 80..stunned = 10;
    final life = dummy.hp;
    for (var i = 0; i < 300 && dummy.hp == life; i++) {
      run.step(.012);
    }
    expect(dummy.hp, lessThan(life));
    expect(run.hp, run.maxHp);
    final savedAlly = (run.toJson()['clones'] as List)
        .whereType<Map>().firstWhere((row) => row['id'] == ally.id);
    expect(savedAlly['capturedMove'], 1);
  });

  test('captured Archon keeps its attack mark and full windup across saves', () {
    final run = room();
    final boss = target(run, 5610, run.position, kind: LiteEnemyKind.arconte);
    expect(run.attack(boss.position), isTrue);
    resolve(run, boss);
    final ally = followers(run).single
      ..position = run.position
      ..cooldown = 0;
    const mark = Point<double>(7, 9.5);
    final dummy = target(run, 5611, run.position)
      ..position = mark
      ..hp = 80
      ..stunned = 10;
    run.step(1 / 120);
    expect(ally.preparingPose, closeTo(LiteArchonAttack.impact.windup, 1e-8));
    expect(ally.capturedMonster!.visualActor(ally).attackTarget, mark);
    // The enemy can leave the marked area; the committed attack must not
    // follow them, including if the owner reloads during the windup.
    dummy.position = const Point(15, 10);

    for (final effects in [false, true]) {
      final restored = LiteRun.fromJson(run.toJson(includeEffects: effects));
      final loaded = followers(restored).single;
      expect(loaded.preparingPose, ally.preparingPose);
      expect(loaded.capturedMonster!.visualActor(loaded).attackTarget, mark);
      for (var i = 0; i < 150; i++) {
        restored.step(1 / 120);
      }
      expect(loaded.preparingPose, greaterThan(0));
      for (var i = 0; i < 16; i++) {
        restored.step(1 / 120);
      }
      expect(restored.combatImpacts.where((effect) =>
          effect.target == LiteImpactTarget.verdict && effect.position == mark),
          hasLength(1));
      expect(restored.enemies.singleWhere((foe) => foe.id == dummy.id).hp, 80);
    }
  });

  test('captured directional bosses take all eight facing values after a frame', () {
    final run = room();
    final foe = target(run, 5603, run.position, kind: LiteEnemyKind.baghest);
    expect(run.attack(foe.position), isTrue);
    resolve(run, foe);
    for (final facing in LiteActorFacing.values) {
      final checkpoint = captureFrame(run);
      final clone = (checkpoint['clones'] as List).cast<Map>().singleWhere(
        (row) => row.containsKey('capturedMonster'),
      );
      clone['poseAim'] = [-facing.direction.x, -facing.direction.y];
      clone['stride'] = [0.0, 1.0, 2.0];
      clone['heading'] = facing.index;
      clone['strideFacing'] = facing.index;
      final moving = followers(LiteRun.fromJson(checkpoint)).single;
      expect(moving.capturedMonster!.visualActor(moving).bossFacing, facing);

      clone['poseAim'] = [facing.direction.x, facing.direction.y];
      clone['preparingPose'] = .5;
      clone['strideFacing'] = (facing.index + 4) % 8;
      final charging = followers(LiteRun.fromJson(checkpoint)).single;
      expect(charging.capturedMonster!.visualActor(charging).bossFacing, facing);
    }
  });

  test('guest final blows use the guest owner, an ally final blow creates no follower', () {
    final run = room(hero: LiteHero.evasore, coop: true);
    expect(
      run.addCoopFighter(
        'brigante',
        'Brigante',
        LiteHero.brigantePet,
        LiteWeapon.spadoneBrigante,
      ),
      isTrue,
    );
    final guest = run.coopFighter('brigante')!;
    guest.position = const Point(13, 11);
    final foe = target(
      run,
      6500,
      guest.position,
      kind: LiteEnemyKind.costrutto,
    );
    expect(
      run.setCoopControls(
        'brigante',
        const Point(0, 0),
        foe.position,
        attack: true,
      ),
      isTrue,
    );
    resolve(run, foe);
    final claimed = followers(run).single;
    expect(claimed.ownerId, guest.id);
    expect(claimed.capturedMonster!.kind, LiteEnemyKind.costrutto);
    final second = target(run, 6501, guest.position);
    run.projectiles.add(
      LiteProjectile(
        position: second.position - const Point<double>(1.15, 0),
        direction: const Point(1, 0),
        speed: 20,
        remaining: 3,
        damage: 90,
        ownerCanHeal: false,
        sourceCloneId: claimed.id,
      ),
    );
    resolve(run, second);
    expect(followers(run).map((ally) => ally.id), [claimed.id]);
  });

  test(
    'the guest captures the true Five Flames variant in the final Inferno room',
    () {
      final run = room(hero: LiteHero.evasore, coop: true);
      expect(
        run.addCoopFighter(
          'brigante',
          'Brigante',
          LiteHero.brigantePet,
          LiteWeapon.spadoneBrigante,
        ),
        isTrue,
      );
      enterActRoom(run, LiteRealm.inferno, LiteSecondAct.actTwoRooms);
      final foe = run.enemies.singleWhere((enemy) => enemy.fiveFlames);
      expect(foe.kind, LiteEnemyKind.diavolo);
      run.enemies.retainWhere((enemy) => enemy == foe);
      run.fauna.clear();
      run.position = const Point(7, 8);
      final guest = run.coopFighter('brigante')!..position = const Point(7, 11);
      foe
        ..chamberSeat = null
        ..position = const Point(8.65, 11)
        ..livery = LiteEnemyLivery.braci
        ..cooldown = 120
        ..hp = 1;
      expect(
        run.setCoopControls(
          'brigante',
          const Point(0, 0),
          foe.position,
          attack: true,
        ),
        isTrue,
      );
      resolve(run, foe);
      run.setCoopControls(
        'brigante',
        const Point(0, 0),
        foe.position,
        attack: false,
      );
      run.enemies.clear();

      void expectVariant(LiteRun world, {required bool crowned}) {
        final follower = followers(world).single;
        final creature = follower.capturedMonster!;
        expect(follower.ownerId, guest.id);
        expect(creature.kind, foe.kind);
        expect(creature.livery, LiteEnemyLivery.braci);
        expect(creature.visualActor(follower).fiveFlames, crowned);
        expect(
          creature.name,
          crowned ? 'Diavolo delle Cinque Fiamme' : LiteEnemyKind.diavolo.label,
        );
      }

      expectVariant(run, crowned: true);
      expectVariant(LiteRun.fromJson(captureFrame(run)), crowned: true);
      final [current, legacy] = guestFollowerFrames(run, 'brigante');
      expectVariant(current, crowned: true);
      expectVariant(legacy, crowned: false);
      expect(
        followerAttacks(LiteRun.fromJson(captureFrame(run))),
        followerAttacks(LiteRun.fromJson(captureFrame(run, legacy: true))),
      );
    },
  );

  test(
    'guest replays a grown Patalpa and the legacy frame keeps its base size',
    () {
      final (:run, :scale) = captureGrownPatalpa(coop: true);
      final [current, legacy] = guestFollowerFrames(run, 'ospite');
      expectPatalpaFollower(current, meals: 1, scale: scale);
      expectPatalpaFollower(legacy, meals: 0, scale: 1);
    },
  );

  testWidgets('Patalpa carries its real meal growth into the follower atlas', (
    tester,
  ) async {
    final (:run, :scale) = captureGrownPatalpa();
    final restored = LiteRun.fromJson(captureFrame(run));
    expectPatalpaFollower(run, meals: 1, scale: scale);
    expectPatalpaFollower(restored, meals: 1, scale: scale);
    final legacy = LiteRun.fromJson(captureFrame(run, legacy: true));
    expectPatalpaFollower(legacy, meals: 0, scale: 1);
    expect(
      followerAttacks(LiteRun.fromJson(captureFrame(run))),
      followerAttacks(legacy),
    );

    expect(restored.enemies, isEmpty);
    await expectArenaUsesAtlas(
      tester,
      restored,
      'assets/oculum/lite/patalpa-12-pose.png',
    );
  });

  testWidgets(
    'a secret follower retains the original atlas and world identity',
    (tester) async {
      final seed = room();
      final frame = seed.toJson()
        ..['stage'] = LiteRun.finalStage
        ..['difficulty'] = LiteDifficulty.difficile.name
        ..['thirdRoom'] = LiteThirdAct.rooms.length
        ..['thirdRoute'] = 2
        ..['stageClear'] = true
        ..['victorious'] = true
        ..['achievements'] = ['campagna-completata', 'atto-iii-completato'];
      var run = LiteRun.fromJson(frame);
      expect(run.enterSecretAct(), isTrue);
      const identity = 'habitat_foresta_elementale_mantide_dell_aureola';
      final foe = run.enemies.singleWhere(
        (enemy) => run.secretEnemyId(enemy) == identity,
      );
      run.enemies.removeWhere((enemy) => enemy.id != foe.id);
      run.obstacles.clear();
      run.position = const Point(65, 27);
      foe
        ..position = const Point(66.5, 27)
        ..cooldown = 120
        ..hp = 1;
      run.attack(foe.position);
      resolve(run, foe);
      final captured = followers(run).single;
      expect(captured.capturedMonster!.secretId, identity);
      expect(captured.capturedMonster!.name, 'Mantide dell’aureola');
      for (var wave = 0; !run.stageClear && wave < 5; wave++) {
        for (final remaining in run.enemies) {
          remaining.hp = 0;
        }
        run.step(.05);
      }
      run.position = LiteSecretAct.exit;
      expect(run.advance(), isTrue);
      run = LiteRun.fromJson(run.toJson(includeEffects: true));
      final restored = followers(run).single;
      expect(restored.capturedMonster!.secretId, identity);
      expect(restored.capturedMonster!.visualActor(restored).kind, foe.kind);
      run.position = const Point(65, 27);
      restored.position = const Point(67, 27);
      await expectArenaUsesAtlas(
        tester,
        run,
        'assets/oculum/lite/secret/mantide-aureola.webp',
      );
    },
  );
}
