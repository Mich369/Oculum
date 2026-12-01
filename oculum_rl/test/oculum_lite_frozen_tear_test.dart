import 'dart:convert';
import 'dart:math';

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_inventory_panel.dart';

const stall = LiteRestStation.relics;
const tear = LiteRestItem.lacrimaCongelata;
const target = Point<double>(17, 12);

void check(bool value, String evidence) {
  expect(value, isTrue, reason: evidence);
}

LiteRun candidate([int players = 1]) => Iterable.generate(100, (seed) {
  final run = LiteRun(
    seed: seed,
    hero: LiteHero.duplicatore,
    weapon: LiteWeapon.spadaScudo,
    biome: LiteBiome.dungeon,
    playerCount: players,
    explorationRoutes: true,
  );
  if (players == 2) {
    check(run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco), 'Guest enters');
  }
  return run..stage = 4;
}).firstWhere((run) => run.restStations.contains(stall));

LiteEnemy practice(LiteRun run) {
  run
    ..obstacles.clear()
    ..enemies.clear()
    ..fauna.clear()
    ..position = const Point(11, 12);
  final dummy = LiteEnemy(5000, LiteEnemyKind.slime, target, 9000)
    ..cooldown = 100
    ..stunned = 100;
  run.enemies.add(dummy);
  return dummy;
}

void hit(LiteRun run, {int? guest, int count = 1}) {
  for (var index = 0; index < count; index++) {
    run.projectiles.add(LiteProjectile(
      position: target - const Point(.95, 0),
      direction: const Point(1, 0),
      speed: 20,
      remaining: 3,
      damage: 1,
      ownerCanHeal: guest == null,
      sourceCloneId: guest,
    ));
  }
  advance(run, .08);
}

void advance(LiteRun run, double seconds) {
  while (seconds > 1e-8) {
    final delta = min(.02, seconds);
    run.step(delta);
    seconds -= delta;
  }
}

void main() {
  test('Lacrima holds grid space and times out independent stacks', () {
  final solo = candidate()..obser = 200;
  solo.position = solo.restStationPoint(stall);
  check(solo.buyRestItem(tear), 'Dedicated merchant purchase');
  check(solo.obser == 128, 'One price charged');
  check(!solo.buyRestItem(tear), 'Only one copy per inventory');
  check(solo.inventoryGrid().entries.any((entry) =>
      entry.item.id == LiteFrozenTear.itemId && entry.placement != null),
      'Physical purchase takes actual grid cells');
  final enemy = practice(solo);
  hit(solo);
  check(enemy.frozenTearPace(solo.time) == .995, 'One hit slows by exactly 0.5%');
  advance(solo, .5);
  hit(solo, count: 25);
  check(enemy.frozenTearStacks(solo.time) == 20, 'Maximum of 20 independent stacks');
  check(enemy.frozenTearPace(solo.time) == .90, 'Pack cannot exceed 10% slow');
  final restored = LiteRun.fromJson(jsonDecode(jsonEncode(solo.toJson())) as Map<String, dynamic>);
  final saved = restored.enemies.single;
  check(saved.frozenTearStacks(restored.time) == 20, 'Checkpoint retains independent expiry times');
  advance(restored, 2.45);
  check(saved.frozenTearStacks(restored.time) == 19, 'The first stack expires alone');
  advance(restored, .57);
  check(saved.frozenTearStacks(restored.time) == 0, 'No permanent reduction');

  });
  test('Lacrima purchase and projectile effects stay with the guest', () {
  final coop = candidate(2);
  final guest = coop.coopFighters.single
    ..obser = 100
    ..position = coop.restStationPoint(stall);
  check(coop.buyRestItem(tear, fighter: guest), 'Guest can buy independently');
  check(coop.obser == 0 && guest.obser == 28, 'Only the purchaser pays');
  final other = practice(coop);
  hit(coop);
  check(other.frozenTearStacks(coop.time) == 0, 'Host does not inherit a guest relic');
  hit(coop, guest: guest.id);
  check(other.frozenTearStacks(coop.time) == 1, 'Remote shot uses its owner inventory');
  });

  testWidgets('Lacrima uses its RGBA sprite on the real inventory grid', (tester) async {
    await tester.runAsync(() async {
      final font = FontLoader('Poppins')
        ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'));
      await font.load();
    });
    final run = candidate()..obser = 200;
    run.position = run.restStationPoint(stall);
    expect(run.buyRestItem(tear), isTrue);
    final refresh = ValueNotifier<int>(0);
    addTearDown(refresh.dispose);
    final capture = GlobalKey();
    tester.view.physicalSize = const Size(540, 550);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(RepaintBoundary(
      key: capture,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(useMaterial3: true).copyWith(
          textTheme: ThemeData.dark().textTheme.apply(fontFamily: 'Poppins'),
        ),
        home: Scaffold(body: Builder(builder: (context) => FilledButton(
          onPressed: () => showLiteInventoryGrid(
            context,
            refresh: refresh,
            read: run.inventoryGrid,
            canEdit: () => true,
            onPlace: run.placeInventoryItem,
          ),
          child: const Text('Inventario'),
        ))),
      ),
    ));
    await tester.tap(find.text('Inventario'));
    await tester.pumpAndSettle();
    final artwork = find.byWidgetPredicate((widget) {
      if (widget is! Image) return false;
      final provider = widget.image;
      final source = provider is ResizeImage ? provider.imageProvider : provider;
      return source is AssetImage &&
          source.assetName == LiteFrozenTear.item.artwork;
    });
    expect(artwork, findsNWidgets(2));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 350));
    });
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final output = Platform.environment['OCULUM_TEAR_CAPTURE'];
    if (output != null) {
      await tester.runAsync(() async {
        final image = await (capture.currentContext!.findRenderObject()!
            as RenderRepaintBoundary).toImage();
        try {
          final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
          await File(output).writeAsBytes(data.buffer.asUint8List());
        } finally {
          image.dispose();
        }
      });
    }
  });
}
