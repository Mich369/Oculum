import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

import '../tool/verifica-ali-sospese.dart' as verification;

const _tiles = {
  LiteBiome.campo: 'assets/oculum/lite/terreno-campo-tile-ink.webp',
  LiteBiome.foresta: 'assets/oculum/lite/terreno-foresta-tile-ink.webp',
  LiteBiome.dungeon: 'assets/oculum/lite/terreno-sotterraneo-tile-ink.webp',
  LiteBiome.postea: 'assets/oculum/lite/terreno-postea-tile-ink.webp',
  LiteBiome.deserto: 'assets/oculum/lite/terreno-deserto-tile-ink.webp',
  LiteBiome.orea: 'assets/oculum/lite/terreno-orea-tile-ink.webp',
};

const _secretTiles = {
  'affogato': (
    'assets/oculum/lite/terreno-ali-affogato.webp',
    'assets/oculum/lite/terreno-segreto-affogato-tile-ink.webp',
  ),
  'isole': (
    'assets/oculum/lite/terreno-ali-isole.webp',
    'assets/oculum/lite/terreno-segreto-isole-tile-ink.webp',
  ),
};

class _TerrainAuditBundle extends CachingAssetBundle {
  _TerrainAuditBundle({this.wingOverride});

  final ByteData? wingOverride;
  final requested = <String>{};

  @override
  Future<ByteData> load(String key) {
    if (_tiles.containsValue(key) ||
        _secretTiles.values.any((pair) => pair.$1 == key || pair.$2 == key)) {
      requested.add(key);
    }
    if (wingOverride case final pixels? when key == _flyingWingAsset) {
      return Future.value(pixels);
    }
    return rootBundle.load(key);
  }
}

const _flyingWingAsset = 'assets/oculum/lite/terreno-ali-isole.webp';

void main() {
  testWidgets('secret tiles preserve opacity and soften both wrap seams', (
    tester,
  ) async {
    await tester.runAsync(() async {
      for (final (source, baked) in _secretTiles.values) {
        final before = await _secretTileEdges(source);
        final after = await _secretTileEdges(baked);
        expect(after.$1, lessThan(before.$1 * .85), reason: '$baked x join');
        expect(after.$2, lessThan(before.$2 * .85), reason: '$baked y join');
      }
    });
  });

  testWidgets('expanded secret floors switch to their own baked tiles', (
    tester,
  ) async {
    final run = LiteRun.fromJson(
      LiteRun(
          seed: 251,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          difficulty: LiteDifficulty.difficile,
        ).toJson()
        ..['stage'] = LiteRun.finalStage
        ..['thirdRoom'] = LiteThirdAct.rooms.length
        ..['thirdRoute'] = 2
        ..['stageClear'] = true
        ..['victorious'] = true
        ..['achievements'] = ['campagna-completata', 'atto-iii-completato'],
    );
    expect(run.enterSecretAct(), isTrue);
    final bundle = _TerrainAuditBundle();
    final expected = <String>{};
    for (final (depth, plane) in [(7, 'affogato'), (10, 'isole')]) {
      while (run.secretDepth < depth) {
        run
          ..stageClear = true
          ..position = run.portalPosition;
        expect(run.advanceSecretAct(), isTrue);
      }
      expect(run.secretFloor?.plane, plane);
      expect(run.usesExpandedSecretFloor, isTrue);
      final asset = _secretTiles[plane]!.$2;
      await tester.pumpWidget(
        MaterialApp(
          home: DefaultAssetBundle(
            bundle: bundle,
            child: OculumLiteArena(run: run),
          ),
        ),
      );
      for (var i = 0; i < 16 && !bundle.requested.contains(asset); i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(bundle.requested, expected..add(asset), reason: 'floor $depth');
    }
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('wing material keeps square marks after camera projection', (
    tester,
  ) async {
    final marker = (await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder)
        ..drawRect(
          const Rect.fromLTWH(0, 0, 96, 48),
          Paint()..color = const Color(0xff191821),
        )
        ..drawRect(
          const Rect.fromLTWH(24, 16, 12, 12),
          Paint()..color = const Color(0xffff00ff),
        );
      final picture = recorder.endRecording();
      final image = await picture.toImage(96, 48);
      final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      image.dispose();
      picture.dispose();
      return data;
    }))!;
    final run = verification.openRun(196);
    final wing = [LiteMapSector.alaAlta, LiteMapSector.alaBassa].singleWhere(
      (sector) =>
          run.floorWingTerrain(sector) == LiteFloorWingTerrain.flyingIslands,
    );
    run.position = verification.endOf(run, wing);
    final key = GlobalKey();
    tester.view.physicalSize = const Size(960, 540);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: DefaultAssetBundle(
          bundle: _TerrainAuditBundle(wingOverride: marker),
          child: RepaintBoundary(
            key: key,
            child: OculumLiteArena(run: run),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage(_flyingWingAsset),
        key.currentContext!,
      );
    });
    await tester.pumpAndSettle();
    final sides = (await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final pixels = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      bool magenta(int x, int y) {
        final i = (y * image.width + x) * 4;
        return pixels.getUint8(i) > 160 &&
            pixels.getUint8(i + 1) < 70 &&
            pixels.getUint8(i + 2) > 160;
      }

      int peak({required bool vertical}) {
        final cross = vertical ? image.width : image.height;
        final along = vertical ? image.height : image.width;
        var peak = 0;
        for (var fixed = 0; fixed < cross; fixed++) {
          var streak = 0;
          for (var position = 0; position < along; position++) {
            final visible = vertical
                ? magenta(fixed, position)
                : magenta(position, fixed);
            streak = visible ? streak + 1 : 0;
            peak = math.max(peak, streak);
          }
        }
        return peak;
      }

      final result = (peak(vertical: false), peak(vertical: true));
      image.dispose();
      return result;
    }))!;
    expect(sides.$1, greaterThan(8));
    expect(sides.$2, closeTo(sides.$1, 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('native ground tiles have no transparent texels', (tester) async {
    await tester.runAsync(() async {
      for (final name in _tiles.values) {
        final source = await rootBundle.load(name);
        final codec = await ui.instantiateImageCodec(
          Uint8List.sublistView(source),
        );
        try {
          final image = (await codec.getNextFrame()).image;
          try {
            final raw = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!;
            var transparent = 0;
            for (var index = 3; index < raw.lengthInBytes; index += 4) {
              if (raw.getUint8(index) != 255) transparent++;
            }
            expect(transparent, 0, reason: name);
          } finally {
            image.dispose();
          }
        } finally {
          codec.dispose();
        }
      }
    });
  });

  testWidgets(
    'the arena switches ground and keeps paint fixed while following',
    (tester) async {
      final key = GlobalKey();
      final bundle = _TerrainAuditBundle();
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final materialSamples = <int>[];
      final expectedLoads = <String>{};
      await tester.runAsync(() async {
        await (FontLoader('Poppins')
              ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'))
              ..addFont(rootBundle.load('assets/fonts/Poppins-SemiBold.ttf')))
            .load();
      });

      Future<void> show(LiteRun run) async {
        await tester.pumpWidget(
          MaterialApp(
            home: DefaultAssetBundle(
              bundle: bundle,
              child: RepaintBoundary(
                key: key,
                child: OculumLiteArena(run: run),
              ),
            ),
          ),
        );
      }

      for (final MapEntry(key: biome, value: asset) in _tiles.entries) {
        final run =
            LiteRun(
                seed: 196,
                hero: LiteHero.evasore,
                weapon: LiteWeapon.arco,
                biome: biome,
                explorationRoutes: false,
                suspendedRoutes: false,
              )
              ..enemies.clear()
              ..fauna.clear()
              ..obstacles.clear()
              ..loot.clear();

        for (final size in const [Size(960, 540), Size(480, 320)]) {
          tester.view.physicalSize = size;
          run.position = const math.Point(14, 11);
          await show(run);
          if (expectedLoads.add(asset)) {
            for (var i = 0; i < 16 && !bundle.requested.contains(asset); i++) {
              await tester.pump(const Duration(milliseconds: 16));
            }
            expect(bundle.requested, expectedLoads);
          }
          await tester.runAsync(() async {
            await precacheImage(AssetImage(asset), key.currentContext!);
          });
          await tester.pumpAndSettle();
          final before = (await tester.runAsync(
            () => _capture(key, run, size, 'prima'),
          ))!;

          run.position = const math.Point(18, 11);
          await show(run);
          await tester.pump();
          final after = (await tester.runAsync(
            () => _capture(key, run, size, 'dopo'),
          ))!;
          expect(after.centerX, greaterThan(before.centerX + 1));
          expect(
            _pixelDistance(before.pixels, after.pixels),
            lessThan(18),
            reason: '${biome.name} at ${size.width.toInt()} px',
          );
          if (size.width == 960) materialSamples.addAll(after.pixels);
        }
      }

      final sampleCount = materialSamples.length ~/ _tiles.length;
      for (var i = 1; i < _tiles.length; i++) {
        expect(
          _pixelDistance(
            materialSamples.sublist(0, sampleCount),
            materialSamples.sublist(i * sampleCount, (i + 1) * sampleCount),
          ),
          greaterThan(8),
        );
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

Future<(double, double)> _secretTileEdges(String asset) async {
  final bytes = await rootBundle.load(asset);
  final codec = await ui.instantiateImageCodec(Uint8List.sublistView(bytes));
  try {
    final image = (await codec.getNextFrame()).image;
    try {
      final width = image.width;
      final height = image.height;
      expect((width, height), (768, 768), reason: asset);
      final raw = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      var transparent = 0;
      for (var i = 3; i < raw.lengthInBytes; i += 4) {
        if (raw.getUint8(i) != 255) transparent++;
      }
      expect(transparent, 0, reason: asset);

      int distance(int first, int last) {
        var sum = 0;
        for (var channel = 0; channel < 3; channel++) {
          sum +=
              (raw.getUint8(first * 4 + channel) -
                      raw.getUint8(last * 4 + channel))
                  .abs();
        }
        return sum;
      }

      var acrossX = 0;
      var acrossY = 0;
      for (var y = 0; y < height; y++) {
        acrossX += distance(y * width, (y + 1) * width - 1);
      }
      for (var x = 0; x < width; x++) {
        acrossY += distance(x, (height - 1) * width + x);
      }
      return (acrossX / (3 * height), acrossY / (3 * width));
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

Future<({double centerX, List<int> pixels})> _capture(
  GlobalKey key,
  LiteRun run,
  Size size,
  String label,
) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage();
  try {
    final raw = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    const isoY = .79;
    final compact = size.width < 580;
    final scale = math.max(
      size.width / (compact ? 16.5 : 30),
      size.height / ((compact ? run.height : 19) * isoY),
    );
    final halfX = size.width / (2 * scale);
    final halfY = size.height / (2 * scale * isoY);
    final centerX = _clampedFocus(run.position.x, halfX, run.width);
    final centerY = _clampedFocus(run.position.y, halfY, run.height);
    final pixels = <int>[];
    for (var x = 14.25; x < 19; x += .5) {
      for (var y = 4.25; y < 8; y += .5) {
        final px = ((x - centerX) * scale + size.width / 2).round();
        final py = ((y - centerY) * scale * isoY + size.height / 2).round();
        pixels.add(raw.getUint32((py * image.width + px) * 4));
      }
    }
    expect(pixels.every((rgba) => (rgba & 255) == 255), isTrue);
    expect(pixels.toSet().length, greaterThan(12));

    final output = Platform.environment['OCULUM_TERRAIN_CAPTURE'];
    if (output != null) {
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      final name = '${run.biome.name}-${size.width.toInt()}-$label.png';
      await File('$output/$name').writeAsBytes(Uint8List.sublistView(png));
    }
    return (centerX: centerX, pixels: pixels);
  } finally {
    image.dispose();
  }
}

double _clampedFocus(double location, double halfSpan, double limit) =>
    halfSpan * 2 >= limit
    ? limit / 2
    : location.clamp(halfSpan, limit - halfSpan).toDouble();

double _pixelDistance(List<int> first, List<int> second) {
  var distance = 0;
  for (var i = 0; i < first.length; i++) {
    for (final shift in const [8, 16, 24]) {
      distance += (((first[i] >> shift) & 255) - ((second[i] >> shift) & 255))
          .abs();
    }
  }
  return distance / first.length;
}
