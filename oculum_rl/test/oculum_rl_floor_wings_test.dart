import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

import '../tool/verifica-ali-sospese.dart' as verification;

const northIds = {
  'habitat_isole_razza_del_cielo_basso',
  'habitat_isole_falena_dei_cristalli_di_pioggia',
};
const southIds = {
  'base_affogato_04',
  'habitat_affogato_granchio_delle_anfore',
  'eiva_razza_cisterne_variante_natura',
};

void main() {
  test('Dust is awarded after the last wing defender across a checkpoint', () {
    var run = verification.openRun(196, LiteBiome.dungeon);
    run.position = verification.endOf(run, LiteMapSector.alaAlta);
    run.step(.015);
    List<LiteEnemy> defenders() =>
        run.enemies.where(run.isFloorWingEnemy).toList();

    void strike(LiteEnemy target) {
      run.projectiles.add(
        LiteProjectile(
          position: target.position,
          direction: const Point(1, 0),
          speed: 6,
          remaining: .2,
          damage: 10000,
          ownerCanHeal: true,
        ),
      );
      run.step(.04);
    }

    expect(defenders(), hasLength(3));
    strike(defenders().first);
    expect(defenders(), hasLength(2));
    expect(run.ascensionDustOf(), 0);
    run = LiteRun.fromJson(run.toJson(includeEffects: true));
    strike(defenders().first);
    expect(run.ascensionDustOf(), 0);
    strike(defenders().single);
    expect(defenders(), isEmpty);
    expect(run.ascensionDustOf(), 1);
    expect(run.stageClear, isFalse);
    run.step(.2);
    expect(run.ascensionDustOf(), 1);
  });

  test(
    'superficie, due percorsi fisici e frame co-op condiviso',
    verification.main,
  );

  test('seed 196 contiene il sottoinsieme canonico di entrambi i biomi', () {
    final run = verification.openRun(196, LiteBiome.dungeon);
    for (final (sector, terrain, ids) in [
      (LiteMapSector.alaAlta, LiteFloorWingTerrain.flyingIslands, northIds),
      (LiteMapSector.alaBassa, LiteFloorWingTerrain.drownedRealm, southIds),
    ]) {
      run.position = verification.endOf(run, sector);
      expect(run.floorWingTerrainAt(run.position), terrain);
      run.step(.015);
      final local = run.enemies
          .where(
            (enemy) =>
                run.isFloorWingEnemy(enemy) &&
                run.floorWingTerrainAt(enemy.position) == terrain,
          )
          .toList();
      expect(local, hasLength(3));
      final species = local.map(run.secretEnemyId).toSet();
      expect(species, ids);
      for (final enemy in local) {
        expect(run.secretRosterMoves(enemy), isNotEmpty);
        expect(run.secretRosterVisual(enemy)?.holdsWeapon, isFalse);
        expect(enemy.kind.boss || enemy.kind.elite, isFalse);
      }
      final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
      expect(restored.floorWingTerrainAt(restored.position), terrain);
      expect(
        restored.enemies
            .where((enemy) => local.any((old) => old.id == enemy.id))
            .map(restored.secretEnemyId)
            .toSet(),
        species,
      );
    }

    final quiet = verification.openRun(202, LiteBiome.dungeon);
    for (final sector in [LiteMapSector.alaAlta, LiteMapSector.alaBassa]) {
      quiet.position = verification.endOf(quiet, sector);
      quiet.step(.015);
    }
    expect(quiet.enemies.where(quiet.isFloorWingEnemy), isEmpty);
  });

  test('nine optional defenders survive a shared checkpoint', () {
    var run = verification.openRun(204, LiteBiome.dungeon, 2);
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.ashley, LiteWeapon.guanti),
      isTrue,
    );
    final mainIds = run.enemies.map((enemy) => enemy.id).toSet();
    for (final (index, sector) in [
      LiteMapSector.alaAlta,
      LiteMapSector.alaBassa,
      LiteMapSector.corteEst,
    ].indexed) {
      final center = verification.endOf(run, sector);
      if (index == 1) {
        run.coopFighter('guest')!.position = center;
        expect(
          run.setCoopControls(
            'guest',
            const Point(0, 0),
            center,
            attack: false,
          ),
          isTrue,
        );
      } else {
        run.position = center;
      }
      run.step(.015);
      final group = run.enemies
          .where(
            (enemy) =>
                run.isFloorWingEnemy(enemy) &&
                run.floorSectorAt(enemy.position) == sector,
          )
          .toList();
      expect(group, hasLength(3), reason: 'Wing ${sector.name}');
      for (final (i, enemy) in group.indexed) {
        expect(enemy.position.distanceTo(center), lessThan(4));
        for (final other in group.skip(i + 1)) {
          expect(
            enemy.position.distanceTo(other.position),
            greaterThan(enemy.radius + other.radius),
          );
        }
      }
    }
    final defenders = run.enemies.where(run.isFloorWingEnemy);
    final ids = defenders.map((enemy) => enemy.id).toSet();
    expect(ids, hasLength(9));
    run = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(
      run.enemies.where(run.isFloorWingEnemy).map((enemy) => enemy.id).toSet(),
      ids,
    );
    expect(
      run.enemies
          .where((enemy) => !run.isFloorWingEnemy(enemy))
          .map((enemy) => enemy.id)
          .toSet(),
      mainIds,
    );
    run.step(.05);
    expect(
      run.enemies.where(run.isFloorWingEnemy).map((enemy) => enemy.id).toSet(),
      ids,
    );
    expect(run.stageClear, isFalse);
  });

  testWidgets('l’arena reale disegna i due terreni e i mostri completi', (
    tester,
  ) async {
    final run = verification.openRun(196, LiteBiome.dungeon);
    run.position = verification.endOf(run, LiteMapSector.alaAlta);
    run.step(.01);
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
      await (FontLoader('Poppins')
            ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'))
            ..addFont(rootBundle.load('assets/fonts/Poppins-SemiBold.ttf')))
          .load();
      final context = tester.element(find.byType(OculumLiteArena));
      for (final asset in [
        'terreno-ali-isole.webp',
        'terreno-ali-affogato.webp',
        'accessori-ali-canonici.webp',
        'secret/falena-cristalli-pioggia.webp',
        'secret/razza-cielo-basso.webp',
        'secret/carpa-lanterna.webp',
        'secret/granchio-anfore.webp',
      ]) {
        await precacheImage(AssetImage('assets/oculum/lite/$asset'), context);
      }
    });
    await tester.pumpAndSettle();
    final directory = Platform.environment['OCULUM_WING_CAPTURE'];
    for (final sector in [LiteMapSector.alaAlta, LiteMapSector.alaBassa]) {
      run.position = verification.endOf(run, sector);
      for (var i = 0; i < 4; i++) run.step(.025);
      tester.element(find.byType(OculumLiteArena)).markNeedsBuild();
      await tester.pump();
      await tester.runAsync(() async {
        final boundary =
            capture.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final pixels = (await image.toByteData())!;
        final sampled = <int>{};
        for (var x = 240; x < 720; x += 18) {
          for (var y = 150; y < 385; y += 18) {
            sampled.add(pixels.getUint32((y * image.width + x) * 4));
          }
        }
        expect(sampled.length, greaterThan(55));
        if (directory != null) {
          final file = File('$directory/${sector.name}.png');
          await file.writeAsBytes(
            (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
                .asUint8List(),
          );
        }
        image.dispose();
      });
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
