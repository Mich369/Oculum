import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const _surface = Size(1280, 720);
const _isometricY = .79;
const _dt = 1 / 120;
const _minor = LiteEnemyKind.guardiaMinorePostea;
const _elite = LiteEnemyKind.guardiaElitePostea;

LiteRun _scene(LiteEnemyKind kind, {bool close = false}) {
  final run =
      LiteRun(
          seed: 72241,
          biome: LiteBiome.postea,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          explorationRoutes: true,
          suspendedRoutes: true,
        )
        ..stageClear = true
        ..enemies.clear()
        ..projectiles.clear()
        ..achievements.add(LiteMegaPolloCombat.defeatKey);
  run.position = run.posteaOrganizationEntrance!;
  expect(run.interactPosteaOrganization(), isTrue);
  final guard = run.enemies.firstWhere((enemy) => enemy.kind == kind)
    ..position = kind == _elite
        ? const Point(170, 38.2)
        : const Point(157.8, 15.8)
    ..cooldown = 100;
  run.enemies.retainWhere((enemy) => enemy == guard);
  run.position = kind == _minor
      ? const Point(162.6, 18.5)
      : close
      ? const Point(168.4, 38.2)
      : const Point(165.8, 38.2);
  return run;
}

void _stepUntil(LiteRun run, bool Function() condition) {
  for (var tick = 0; tick < 180 && !condition(); tick++) {
    run.advanceFrame(_dt);
  }
  expect(condition(), isTrue);
}

double _cellError(
  ByteData atlas,
  int cell,
  ByteData pixels,
  LiteRun run, {
  bool recoil = false,
}) {
  final guard = run.enemies.single;
  final elite = guard.kind == _elite;
  final mark = guard.attackTarget;
  final facingRight = mark != null
      ? mark.x >= guard.position.x
      : guard.bodyFacingRight ?? run.position.x >= guard.position.x;
  final scale = max(_surface.width / 32, _surface.height / (21 * _isometricY));
  final halfX = _surface.width / (2 * scale);
  final halfY = _surface.height / (2 * scale * _isometricY);
  final center = Point<double>(
    run.position.x.clamp(halfX, run.width - halfX),
    run.position.y.clamp(halfY, run.height - halfY),
  );
  final foot =
      _surface.center(Offset.zero) +
      Offset(
        (guard.position.x - center.x) * scale,
        (guard.position.y - center.y) * scale * _isometricY,
      );
  final unit = (elite ? 1.14 * 2.30 : .98 * 2.20) * scale / 256;
  final angle = recoil ? -.07 * (guard.strikePose / .23).clamp(0.0, 1.0) : 0.0;
  var total = 0;
  var samples = 0;
  for (var y = 18; y < 246; y += 7) {
    for (var x = 16; x < 248; x += 7) {
      final source =
          (((cell ~/ 4) * 256 + y) * 1024 + (cell % 4) * 256 + x) * 4;
      if (atlas.getUint8(source + 3) < 247) continue;
      final localX = (x + .5 - 128) * unit;
      final localY = (y + .5 - 249) * unit;
      final rotatedX = cos(angle) * localX - sin(angle) * localY;
      final rotatedY = sin(angle) * localX + cos(angle) * localY;
      final screenX = (foot.dx + (facingRight ? rotatedX : -rotatedX)).floor();
      final screenY = (foot.dy + rotatedY * _isometricY).floor();
      final target = (screenY * _surface.width.toInt() + screenX) * 4;
      for (var c = 0; c < 3; c++) {
        total += (atlas.getUint8(source + c) - pixels.getUint8(target + c))
            .abs();
        samples++;
      }
    }
  }
  return total / samples;
}

void main() {
  testWidgets('the eight guard cels follow the real guard attacks and motion', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(_surface);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final atlas = (await tester.runAsync(() async {
      final font = FontLoader('Poppins')
        ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'));
      await font.load();
      final png = await rootBundle.load(
        OculumLiteArena.posteaGuardsInk.assetName,
      );
      final decoder = await ui.instantiateImageCodec(png.buffer.asUint8List());
      final image = (await decoder.getNextFrame()).image;
      expect((image.width, image.height), (1024, 512));
      final raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      decoder.dispose();
      image.dispose();
      return raw;
    }))!;
    final key = GlobalKey();
    final output = Platform.environment['OCULUM_POSTEA_GUARD_CAPTURE_DIR'];

    Future<ByteData> render(LiteRun run, String label) async {
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: key,
            child: OculumLiteArena(run: run),
          ),
        ),
      );
      await tester.pump();
      return (await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final frame = await boundary.toImage();
        final raw = await frame.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (output != null && label.isNotEmpty) {
          final png = (await frame.toByteData(format: ui.ImageByteFormat.png))!;
          await File('$output/$label.png')
              .writeAsBytes(png.buffer.asUint8List());
        }
        frame.dispose();
        return raw;
      }))!;
    }

    Future<void> check(
      LiteRun run,
      int cell,
      String label, {
      bool recoil = false,
    }) async {
      final frame = await render(run, label);
      final match = _cellError(atlas, cell, frame, run, recoil: recoil);
      expect(match, lessThan(29), reason: label);
      for (var rival = 0; rival < 8; rival++) {
        if (rival == cell) continue;
        expect(
          match,
          lessThan(_cellError(atlas, rival, frame, run, recoil: recoil)),
          reason: '$label vs $rival',
        );
      }
      if (recoil) {
        expect(match, lessThan(_cellError(atlas, cell, frame, run)));
      }
    }

    final minor = _scene(_minor);
    await render(minor, '');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 450)),
    );
    await check(minor, 0, '1-minore-riposo');
    final first = minor.enemies.single;
    _stepUntil(minor, () => first.stride.speed > .12);
    await check(minor, 1, '2-minore-passo');
    first.cooldown = 0;
    _stepUntil(
      minor,
      () => minor.posteaGuardWarning(first)?.label == 'Raffica',
    );
    await check(minor, 2, '3-minore-mira');
    _stepUntil(
      minor,
      () => minor.projectiles.any((shot) => shot.sourceCloneId == first.id),
    );
    expect(first.strikePose, greaterThan(0));
    await check(minor, 3, '4-minore-rinculo');

    final elite = _scene(_elite);
    final second = elite.enemies.single;
    await check(elite, 4, '5-elite-riposo');
    _stepUntil(elite, () => second.stride.speed > .12);
    await check(elite, 5, '6-elite-passo');
    second.cooldown = 0;
    _stepUntil(
      elite,
      () => elite.posteaGuardWarning(second)?.label == 'Ventaglio',
    );
    await check(elite, 6, '7-elite-mira');
    _stepUntil(
      elite,
      () => elite.projectiles.any((shot) => shot.sourceCloneId == second.id),
    );
    expect(
      elite.projectiles.where((shot) => shot.sourceCloneId == second.id),
      hasLength(5),
    );
    expect(elite.posteaGuardKicking(second), isFalse);
    await check(elite, 6, '8-elite-rinculo-ventaglio', recoil: true);

    final close = _scene(_elite, close: true);
    final closeGuard = close.enemies.single..cooldown = 0;
    _stepUntil(close, () => close.posteaGuardKicking(closeGuard));
    await check(close, 7, '9-elite-anticipo-calcio');
    _stepUntil(close, () => close.night.stun > 0);
    expect(close.posteaGuardKicking(closeGuard), isTrue);
    await check(close, 7, '10-elite-rilascio-calcio');
    expect(tester.takeException(), isNull);
  });
}
