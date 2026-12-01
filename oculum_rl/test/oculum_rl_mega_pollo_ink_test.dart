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
const _bossAt = Point<double>(17, 11);
const _cell = 256;
const _directions = [
  Point<double>(3, 0),
  Point<double>(2.2, 2.2),
  Point<double>(0, 3),
  Point<double>(-2.2, 2.2),
  Point<double>(-3, 0),
  Point<double>(-2.2, -2.2),
  Point<double>(0, -3),
  Point<double>(2.2, -2.2),
];

Future<ui.Image> _decode(AssetImage provider) async {
  final bytes = await rootBundle.load(provider.assetName);
  final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
  final frame = await codec.getNextFrame();
  codec.dispose();
  return frame.image;
}

LiteRun _scene(int direction) {
  final run =
      LiteRun(
          seed: 13,
          biome: LiteBiome.postea,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          difficulty: LiteDifficulty.moltoFacile,
        )
        ..position = _bossAt + _directions[direction]
        ..enemies.clear()
        ..fauna.clear()
        ..obstacles.clear();
  run.enemies.add(
    LiteEnemy(608, LiteEnemyKind.megaPolloBionico, _bossAt, 380)
      ..cooldown = 100,
  );
  run.step(.005);
  return run;
}

void _breakShellWithBow(LiteRun run) {
  final boss = run.enemies.single;
  expect(run.attack(boss.position), isTrue);
  for (var tick = 0; run.projectiles.isEmpty && tick < 240; tick++) {
    run.step(.004);
  }
  final shot = run.projectiles.single;
  boss.hp = boss.maxHp / 2 + shot.damage;
  for (var tick = 0; boss.megaPolloPhase == 1 && tick < 240; tick++) {
    run.step(.004);
  }
  expect(boss.hp, boss.maxHp / 2);
  expect(boss.megaPolloPhase, 2);
  expect(run.megaPolloFragments(boss), hasLength(9));
  // Let the impact flash clear while the two forms share the same ground pose.
  for (var tick = 0; tick < 55; tick++) {
    run.step(.004);
  }
  expect(boss.position, _bossAt);
}

double _worldScale(LiteRun run) =>
    min(_surface.width / run.width, _surface.height / (run.height * .79));

Offset _screenAnchor(LiteRun run) {
  final scale = _worldScale(run);
  return _surface.center(Offset.zero) +
      Offset(
        (_bossAt.x - run.width / 2) * scale,
        (_bossAt.y - run.height / 2) * scale * .79,
      );
}

double _cellError(
  ByteData atlas,
  int cell,
  ByteData arena,
  LiteRun run, {
  bool mirror = false,
}) {
  final anchor = _screenAnchor(run);
  final pixelsPerCellPixel = _worldScale(run) * 1.45 * 2.45 / _cell;
  var total = 0;
  var samples = 0;
  for (var y = 16; y <= 246; y += 7) {
    for (var x = 16; x < 240; x += 7) {
      final source =
          (((cell ~/ 4) * _cell + y) * 1024 + (cell % 4) * _cell + x) * 4;
      if (atlas.getUint8(source + 3) < 247) continue;
      final localX = (x + .5 - 128) * pixelsPerCellPixel;
      final screenX = (anchor.dx + (mirror ? -localX : localX)).floor();
      final screenY = (anchor.dy + (y + .5 - 249) * pixelsPerCellPixel * .79)
          .floor();
      final dest = (screenY * _surface.width.toInt() + screenX) * 4;
      for (var channel = 0; channel < 3; channel++) {
        total +=
            (atlas.getUint8(source + channel) - arena.getUint8(dest + channel))
                .abs();
        samples++;
      }
    }
  }
  return total / samples;
}

Future<void> _exportBoard(
  Directory output,
  List<ui.Image> frames,
  Offset anchor,
) async {
  const width = 216;
  const height = 184;
  final recording = ui.PictureRecorder();
  final board = Canvas(recording);
  board.drawColor(const Color(0xff19171a), BlendMode.src);
  const labels = ['E', 'SE', 'S', 'SO', 'O', 'NO', 'N', 'NE'];
  for (var i = 0; i < frames.length; i++) {
    final sector = i % 8;
    final phase = i ~/ 8;
    final offset = Offset(sector * width.toDouble(), phase * height.toDouble());
    final frame = frames[i];
    final raw = (await frame.toByteData(format: ui.ImageByteFormat.png))!;
    await File('${output.path}/${phase + 1}-${labels[sector]}.png')
        .writeAsBytes(raw.buffer.asUint8List());
    board.drawImageRect(
      frame,
      Rect.fromLTWH(anchor.dx - 104, anchor.dy - 128, 208, 156),
      Rect.fromLTWH(offset.dx + 4, offset.dy + 24, 208, 156),
      Paint(),
    );
    final caption = TextPainter(
      text: TextSpan(
        text: '${phase == 0 ? 'CORAZZA' : 'NUCLEO'} · ${labels[sector]}',
        style: const TextStyle(color: Colors.white, fontSize: 13),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    caption.paint(board, offset + const Offset(8, 4));
    caption.dispose();
  }
  final picture = recording.endRecording();
  final image = await picture.toImage(8 * width, 2 * height);
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
  await File('${output.path}/MEGA-POLLO-16-POSE-IN-GIOCO.png')
      .writeAsBytes(bytes.buffer.asUint8List());
  picture.dispose();
  image.dispose();
}

void main() {
  testWidgets(
    'the bundled atlas cel matches all 16 in-game phase and facing pairs',
    (tester) async {
      await tester.binding.setSurfaceSize(_surface);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final atlases = <ByteData>[];
      await tester.runAsync(() async {
        for (final provider in [
          OculumLiteArena.megaPolloArmoredArt,
          OculumLiteArena.megaPolloFracturedArt,
        ]) {
          final atlas = await _decode(provider);
          expect((atlas.width, atlas.height), (1024, 512));
          atlases.add(
            (await atlas.toByteData(format: ui.ImageByteFormat.rawRgba))!,
          );
          atlas.dispose();
        }
      });
      final phases = List.generate(2, (_) => <ui.Image>[]);
      final captureDirectory = Platform.environment['OCULUM_MEGA_CAPTURE_DIR'];
      final key = GlobalKey();
      Future<ui.Image> capture(LiteRun run) async {
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: key,
              child: OculumLiteArena(run: run, wholeArena: true),
            ),
          ),
        );
        await tester.pump();
        final frame = await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          return boundary.toImage();
        });
        return frame!;
      }

      Offset? anchor;
      for (var facing = 0; facing < 8; facing++) {
        var run = _scene(facing);
        anchor = _screenAnchor(run);
        for (var phase = 0; phase < 2; phase++) {
          if (phase == 1) {
            _breakShellWithBow(run);
            run = LiteRun.fromJson(run.toJson(includeEffects: true));
          }
          final boss = run.enemies.single;
          expect(boss.posteaBossFacing?.index, facing);
          expect(boss.megaPolloPhase, phase + 1);
          if (facing == 0 && phase == 0) {
            final initial = await capture(run);
            initial.dispose();
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 450)),
            );
          }
          final frame = await capture(run);
          final raw = (await tester.runAsync(
            () => frame.toByteData(format: ui.ImageByteFormat.rawRgba),
          ))!;
          final matching = _cellError(atlases[phase], facing, raw, run);
          final rival = [
            for (var other = 0; other < 8; other++)
              if (other != facing) _cellError(atlases[phase], other, raw, run),
            _cellError(atlases[1 - phase], facing, raw, run),
            _cellError(atlases[phase], facing, raw, run, mirror: true),
          ].reduce(min);
          expect(matching, lessThan(27), reason: 'phase $phase sector $facing');
          expect(
            matching,
            lessThan(rival),
            reason: 'phase $phase sector $facing',
          );
          if (captureDirectory != null) {
            phases[phase].add(frame);
          } else {
            frame.dispose();
          }
        }
      }
      if (captureDirectory != null) {
        final frames = phases.expand((phase) => phase).toList();
        await tester.runAsync(
          () => _exportBoard(Directory(captureDirectory), frames, anchor!),
        );
        for (final frame in frames) {
          frame.dispose();
        }
      }
      expect(tester.takeException(), isNull);
    },
  );
}
