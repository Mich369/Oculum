import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_appearance.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

class _CoreMotionCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

Future<List<(ui.Image, Rect, Rect)>> _arenaAtlasDraws(
  WidgetTester tester,
  LiteRun run,
  List<AssetImage> assets,
) async {
  await tester.pumpWidget(MaterialApp(home: OculumLiteArena(run: run)));
  final arena = find.byType(OculumLiteArena);
  await tester.runAsync(() async {
    final context = tester.element(arena);
    for (final asset in assets) {
      await precacheImage(asset, context);
    }
  });
  await tester.pumpAndSettle();
  final painter = tester
      .widget<CustomPaint>(
        find.descendant(of: arena, matching: find.byType(CustomPaint)),
      )
      .painter!;
  final canvas = _CoreMotionCanvas();
  painter.paint(canvas, const Size(800, 600));
  return [
    for (final call in canvas.invocations)
      if (call.invocation.memberName == #drawImageRect)
        (
          call.invocation.positionalArguments[0] as ui.Image,
          call.invocation.positionalArguments[1] as Rect,
          call.invocation.positionalArguments[2] as Rect,
        ),
  ];
}

const _curatoreCorvino = 'curatore-corvino-pose-ink.webp';

const _directionView = Size(1280, 720);

double _archerCelError(ByteData atlas, int cell, ByteData raster, LiteRun run) {
  const edge = 256;
  const vertical = .79;
  final metre = min(
    _directionView.width / run.width,
    _directionView.height / (run.height * vertical),
  );
  final foot =
      _directionView.center(Offset.zero) +
      Offset(
        (run.position.x - run.width / 2) * metre,
        (run.position.y - run.height / 2) * metre * vertical,
      );
  final pixelScale = metre * 2.28 / edge;
  var difference = 0, samples = 0;
  for (var y = 16; y < 234; y += 6) {
    for (var x = 16; x < 240; x += 6) {
      final source = ((cell ~/ 4 * edge + y) * 1024 + cell % 4 * edge + x) * 4;
      if (atlas.getUint8(source + 3) < 247) continue;
      final screenX = (foot.dx + (x + .5 - 128) * pixelScale).floor();
      final screenY = (foot.dy + (y + .5 - 249) * pixelScale * vertical)
          .floor();
      final pixel = (screenY * _directionView.width.toInt() + screenX) * 4;
      for (var channel = 0; channel < 3; channel++) {
        difference +=
            (atlas.getUint8(source + channel) -
                    raster.getUint8(pixel + channel))
                .abs();
        samples++;
      }
    }
  }
  expect(samples, greaterThan(60));
  return difference / samples;
}

void main() {
  testWidgets('Scostubandito uses six anchored poses for each stride', (
    tester,
  ) async {
    final initial =
        LiteRun(
            seed: 251,
            hero: LiteHero.scostubandito,
            weapon: LiteWeapon.fucileScostubandito,
          )
          ..obstacles.clear()
          ..enemies.clear()
          ..position = const Point(13, 10);
    final state = initial.toJson();
    const gait = OculumLiteArena.banditGaits;
    for (final (walking, cycle, speed) in [
      (true, 1.52, 1.7),
      (false, 2.68, 3.7),
    ]) {
      double? anchorX;
      for (var index = 0; index <= 6; index++) {
        final run = LiteRun.fromJson({
          ...state,
          'stride': [cycle * (index + .25) / 6, 1.0, speed],
          'strideFacing': LiteActorFacing.east.index,
          'strideWalking': walking,
        });
        final draws = await _arenaAtlasDraws(tester, run, [gait]);
        final (_, source, destination) = draws.singleWhere(
          (entry) => entry.$1.width == 1920 && entry.$1.height == 640,
        );
        expect(
          source,
          Rect.fromLTWH(index % 6 * 320.0, walking ? 0 : 320, 320, 320),
        );
        expect(
          destination.top + destination.height * 296 / 320,
          closeTo(0, .001),
        );
        anchorX ??= destination.left;
        expect(destination.left, anchorX);
      }
    }
  });

  testWidgets('Evasore uses signed idle views and both walking contacts', (
    tester,
  ) async {
    final initial =
        LiteRun(seed: 251, hero: LiteHero.evasore, weapon: LiteWeapon.arco)
          ..obstacles.clear()
          ..enemies.clear()
          ..fauna.clear()
          ..position = const Point(13, 10);
    final state = initial.toJson(includeEffects: true);
    tester.view.physicalSize = _directionView;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final boundary = GlobalKey();

    Future<void> show(LiteRun run) => tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: boundary,
          child: OculumLiteArena(run: run, wholeArena: true),
        ),
      ),
    );

    await show(initial);
    const idle = OculumLiteArena.evasorDirections;
    const walkingA = OculumLiteArena.evasorStepA;
    const walkingB = OculumLiteArena.evasorStepB;
    final sources = <AssetImage, ByteData>{};
    await tester.runAsync(() async {
      final context = boundary.currentContext!;
      if (Platform.environment.containsKey('OCULUM_DIRECTIONS_CAPTURE')) {
        await (FontLoader(
          'Poppins',
        )..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'))).load();
      }
      for (final provider in [idle, walkingA, walkingB]) {
        final bytes = await rootBundle.load(provider.assetName);
        final codec = await ui.instantiateImageCodec(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        );
        final image = (await codec.getNextFrame()).image;
        codec.dispose();
        expect((image.width, image.height), (1024, 512));
        sources[provider] = (await image.toByteData())!;
        image.dispose();
        await precacheImage(provider, context);
      }
    });
    await tester.pumpAndSettle();

    for (final facing in LiteActorFacing.values) {
      for (final (pose, provider, distance) in [
        ('riposo', idle, null),
        ('passo-a', walkingA, .28),
        ('passo-b', walkingB, .81),
      ]) {
        final label = '$pose-${facing.name}';
        final run = LiteRun.fromJson({
          ...state,
          'aim': distance == null
              ? [facing.direction.x, facing.direction.y]
              : const [1.0, 0.0],
          if (distance != null) ...{
            'stride': [distance, 1.0, 1.7],
            'strideFacing': facing.index,
            'strideWalking': true,
          },
        });
        await show(run);
        await tester.pump();
        final raster = (await tester.runAsync(() async {
          final repaint =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await repaint.toImage();
          final bytes = (await image.toByteData())!;
          if (Platform.environment['OCULUM_DIRECTIONS_CAPTURE']
              case final dir?) {
            final png = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            await File('$dir/evasore-$label.png').writeAsBytes(
              png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
            );
          }
          image.dispose();
          return bytes;
        }))!;
        final scores = [
          for (final candidate in LiteActorFacing.values)
            _archerCelError(sources[provider]!, candidate.index, raster, run),
        ];
        final error = scores[facing.index];
        expect(error, lessThan(24), reason: '$label $scores');
        expect(scores.indexOf(scores.reduce(min)), facing.index, reason: label);
        if (distance != null) {
          final alternative = provider == walkingA ? walkingB : walkingA;
          expect(
            error,
            lessThan(
              _archerCelError(sources[alternative]!, facing.index, raster, run),
            ),
            reason: 'alternating planted feet',
          );
        }
      }
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Curatore drops the baked Scettro pose after equipping Bobina', (
    tester,
  ) async {
    const scettro = LiteWeapon.scettro;
    const bobina = LiteWeapon.bobinaPostea;
    const account = 'ospite';
    const atlas = AssetImage('assets/oculum/lite/curatore-peste-pose-ink.webp');
    final run =
        LiteRun(
            seed: 251,
            hero: LiteHero.curatorePeste,
            weapon: scettro,
            playerCount: 2,
          )
          ..stage = 6
          ..restHub = true
          ..stageClear = true
          ..obstacles.clear()
          ..enemies.clear()
          ..fauna.clear()
          ..obser = 200;
    expect(run.addCoopFighter(account, 'Ospite', run.hero, scettro), isTrue);
    final friend = run.coopFighters.single..obser = 200;
    for (final gear in [run.supply, friend.supply]) {
      gear.restore({
        ...gear.frame,
        'inventoryGrid': {'dimensionRank': 1},
      });
    }
    expect(run.buySignature(bobina), isTrue, reason: run.message);
    expect(run.buySignature(bobina, friend), isTrue, reason: run.message);
    expect(run.assignQuickWeapon(1, bobina), isTrue);
    expect(run.assignQuickWeapon(1, bobina, friend), isTrue);

    Future<int> scettroCels(LiteRun world) async {
      final drawn = await _arenaAtlasDraws(tester, world, [atlas]);
      return drawn
          .where(
            (cel) =>
                cel.$1.width == 864 &&
                cel.$1.height == 864 &&
                cel.$2.width == 288,
          )
          .length;
    }

    expect(await scettroCels(run), 2);
    expect(run.switchCombatWeapon(1), isTrue);
    expect(run.weapon, bobina);
    expect(friend.weapon, scettro);
    expect(await scettroCels(run), 1);

    expect(run.switchCombatWeapon(1, friend), isTrue);
    expect(friend.weapon, bobina);
    final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(restored.weapon, bobina);
    expect(restored.coopFighters.single.weapon, bobina);
    expect(await scettroCels(restored), 0);

    expect(restored.switchCombatWeapon(-1), isTrue);
    expect(
      restored.switchCombatWeapon(-1, restored.coopFighters.single),
      isTrue,
    );
    expect(await scettroCels(restored), 2);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Gran Scostumato poses follow the equipped weapon while idle', (
    tester,
  ) async {
    const cannon = LiteWeapon.carabinaImpulsi;
    const sword = LiteWeapon.spadaScudo;
    const atlas = AssetImage(
      'assets/oculum/lite/gran-scostumato-pose-ink.webp',
    );
    final run =
        LiteRun(
            seed: 251,
            hero: LiteHero.granScostumato,
            weapon: cannon,
            playerCount: 2,
          )
          ..obstacles.clear()
          ..enemies.clear()
          ..fauna.clear()
          ..stageClear = true
          ..ownedWeapons.add(sword);
    expect(run.addCoopFighter('ospite', 'Ospite', run.hero, cannon), isTrue);
    final friend = run.coopFighters.single..ownedWeapons.add(sword);
    expect(run.assignQuickWeapon(1, sword), isTrue);
    expect(run.assignQuickWeapon(1, sword, friend), isTrue);

    Future<(int, int)> cannonCels(LiteRun world) async {
      final drawn = await _arenaAtlasDraws(tester, world, [
        atlas,
        OculumLiteArena.idleScenes,
      ]);
      return (
        drawn
            .where(
              (cel) =>
                  cel.$1.width == 1024 &&
                  cel.$1.height == 512 &&
                  cel.$2.size == const Size.square(256) &&
                  (cel.$3.top + cel.$3.height * 240 / 256).abs() < 1e-8,
            )
            .length,
        drawn.where((cel) => cel.$3.width == 3.16).length,
      );
    }

    expect(await cannonCels(run), (2, 0));
    expect(run.switchCombatWeapon(1), isTrue);
    expect(run.weapon, sword);
    expect(friend.weapon, cannon);
    expect(await cannonCels(run), (1, 0));

    expect(run.switchCombatWeapon(-1), isTrue);
    for (var tick = 0; tick < 64; tick++) {
      run.setCoopControls(
        friend.account,
        const Point(0, 0),
        friend.position + const Point(1, 0),
        attack: false,
      );
      run.advanceFrame(.1);
    }
    expect(run.idleSceneAge(0), isNotNull);
    expect(run.idleSceneAge(friend.id), isNotNull);
    expect(await cannonCels(run), (0, 2));

    expect(run.switchCombatWeapon(1), isTrue);
    expect(run.switchCombatWeapon(1, friend), isTrue);
    expect(friend.weapon, sword);
    expect(await cannonCels(run), (0, 0));
    final restored = LiteRun.fromJson(run.toJson(includeEffects: true));
    expect(await cannonCels(restored), (0, 0));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  const roster = {
    LiteHero.evasore: (LiteWeapon.arco, 'evasore-arco-pose-v2-ink.webp'),
    LiteHero.duplicatore: (
      LiteWeapon.spadaScudo,
      'duplicatore-spada-pose-ink.webp',
    ),
    LiteHero.curatorePeste: (
      LiteWeapon.scettro,
      'curatore-peste-pose-ink.webp',
    ),
    LiteHero.cavaliereLunare: (
      LiteWeapon.spadaScudo,
      'cavaliere-lunare-pose-ink.webp',
    ),
    LiteHero.reGoblin: (LiteWeapon.spadaScudo, 're-goblin-pose-ink.webp'),
    LiteHero.slimeBlu: (LiteWeapon.guanti, 'slime-blu-pose-ink.webp'),
    LiteHero.pollo: (LiteWeapon.guanti, 'pollo-pose-ink.webp'),
    LiteHero.raganella: (LiteWeapon.guanti, 'raganella-pose-ink.webp'),
    LiteHero.pipistrello: (LiteWeapon.guanti, 'pipistrello-pose-ink.webp'),
    LiteHero.polloMeccanico: (
      LiteWeapon.guanti,
      'pollo-meccanico-pose-ink.webp',
    ),
  };
  for (final entry in roster.entries) {
    final hero = entry.key;
    final (weapon, file) = entry.value;
    testWidgets(hero.name + ' shares distinct poses between host and guest', (
      tester,
    ) async {
      final field =
          LiteRun(seed: 251, hero: hero, weapon: weapon, playerCount: 2)
            ..obstacles.clear()
            ..enemies.clear()
            ..fauna.clear()
            ..position = const Point(13, 10);
      expect(field.addCoopFighter('guest', 'Ospite', hero, weapon), isTrue);
      field.coopFighters.single.position = const Point(14, 12);
      field.time = 7;
      final state = field.toJson(includeEffects: true);
      final guest = (state['fighters'] as List).single as Map;

      Future<List<(int, double)>> draw({
        OculumLiteAppearance? look,
        String art = '',
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            home: OculumLiteArena(
              run: LiteRun.fromJson(state),
              appearance: look,
            ),
          ),
        );
        final arena = find.byType(OculumLiteArena);
        await tester.runAsync(() async {
          final context = tester.element(arena);
          final asset = AssetImage(
            'assets/oculum/lite/' + (art.isEmpty ? file : art),
          );
          await precacheImage(asset, context);
          if (hero == LiteHero.evasore) {
            await precacheImage(OculumLiteArena.evasorDirections, context);
          }
        });
        await tester.pumpAndSettle();
        final painter = tester
            .widget<CustomPaint>(
              find.descendant(of: arena, matching: find.byType(CustomPaint)),
            )
            .painter!;
        final canvas = _CoreMotionCanvas();
        painter.paint(canvas, const Size(800, 600));
        final rendered = <(int, double)>[];
        for (final invocation in canvas.invocations.map(
          (call) => call.invocation,
        )) {
          if (invocation.memberName != #drawImageRect) continue;
          final image = invocation.positionalArguments[0] as ui.Image;
          final source = invocation.positionalArguments[1] as Rect;
          final destination = invocation.positionalArguments[2] as Rect;
          if (image.width != 864 ||
              image.height != 864 ||
              source.width != 288) {
            continue;
          }
          expect(
            destination.top + destination.height * 265 / 288,
            closeTo(0, 1e-8),
          );
          rendered.add((
            source.top ~/ 288 * 3 + source.left ~/ 288,
            destination.height,
          ));
        }
        return rendered;
      }

      Future<List<int>> poses() async =>
          (await draw()).map((pose) => pose.$1).toList();
      expect(await poses(), hero == LiteHero.evasore ? <int>[] : [0, 0]);
      state
        ..['stride'] = [.24, 1.0, 1.7]
        ..['strideWalking'] = true;
      guest
        ..['stride'] = [.94, 1.0, 4.5]
        ..['strideWalking'] = false;
      expect(await poses(), [1, 4]);
      state
        ..['stride'] = [.61, 1.0, 1.7]
        ..['strideWalking'] = true;
      guest
        ..['stride'] = [.43, 1.0, 4.5]
        ..['strideWalking'] = false;
      expect(await poses(), [2, 3]);

      state['burstTime'] = .12;
      guest['dashRemaining'] = .11;
      expect(await poses(), [5, 5]);
      state
        ..remove('burstTime')
        ..['weaponReleasedAt'] = 7;
      guest
        ..remove('dashRemaining')
        ..['weaponReleasedAt'] = 7;
      expect(await poses(), [6, 6]);
      if (hero == LiteHero.evasore) {
        state['weaponReleasedAt'] = 6.88;
        guest['weaponReleasedAt'] = 6.88;
        expect(await poses(), [8, 8], reason: 'Hands settle after release');
        state['weaponReleasedAt'] = 7;
        guest['weaponReleasedAt'] = 7;
      }

      state['openCooldown'] = LiteRun.openRecoveryFor(field.openGrade) - .05;
      guest['openCooldown'] =
          LiteRun.openRecoveryFor(field.coopFighters.single.openGrade) - .05;
      expect(await poses(), [8, 8]);
      state.remove('openCooldown');
      guest.remove('openCooldown');

      if (hero == LiteHero.curatorePeste) {
        final standardHeight = (await draw()).first.$2;
        state['plagueForm'] = LiteRun.plagueDurationFor(field.openGrade) / 2;
        guest['plagueForm'] =
            LiteRun.plagueDurationFor(field.coopFighters.single.openGrade) / 2;
        final transformed = await draw(art: _curatoreCorvino);
        expect(transformed.map((value) => value.$1), [6, 6]);
        expect(transformed.first.$2, greaterThan(standardHeight));
        expect(transformed.last.$2, transformed.first.$2);
      }
      if (hero == LiteHero.slimeBlu) {
        state['night'] = [0, 0, .5, 0, 0, 0, 0, 0, -1];
        expect(await poses(), [
          6,
        ], reason: 'only the visible guest still draws');
        guest['night'] = [0, 0, .5, 0, 0, 0, 0, 0, -1];
        expect(await poses(), isEmpty);
        state['night'] = [0, 0, 0, 1.2, 0, 0, 0, 0, -1];
        guest['night'] = [0, 0, 0, .7, 0, 0, 0, 0, -1];
        state.remove('weaponReleasedAt');
        guest.remove('weaponReleasedAt');
        expect(await poses(), [6, 6], reason: 'absorption uses own attack cel');
      }
      if (hero == LiteHero.polloMeccanico) {
        final canonical = (await draw()).first.$2;
        final restored = oculumLiteDefaultAppearance(hero)
            .copyWith(inkFinish: LiteInkFinish.patina);
        final tinted = await draw(
          look: restored,
          art: 'pollo-meccanico-patina-pose-ink.webp',
        );
        expect(tinted.map((frame) => frame.$1), [6, 6]);
        expect(
          tinted.first.$2,
          lessThan(canonical),
          reason: 'host loads the hand-painted patina atlas',
        );
        expect(tinted.last.$2, closeTo(canonical, 1e-8));
      }
      if (hero == LiteHero.evasore || hero == LiteHero.duplicatore) {
        final custom = oculumLiteDefaultAppearance(hero)
            .copyWith(hairstyle: OculumLiteHair.highPony);
        expect((await draw(look: custom)).map((value) => value.$1), [6]);
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
}
