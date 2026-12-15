import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

void main() {
  test('Custom rectangular board uses its local height for summoning', () {
    final scene = OculumVttScene.empty()
      ..snapToGrid = true
      ..gridType = 'hex'
      ..gridSizePx = 40
      ..lastLocalBoardSize = const Size(640, 320);
    final owner = <String, dynamic>{'x': .5, 'y': .5, 'size': 24};
    final next = oculumFallenEyeMapPosition(scene, owner, {'size': 24}, [owner])!;
    final point = Offset(next.dx * 640, next.dy * 320);
    final snapped = oculumVttSnapPoint(point, gridType: 'hex', cellSize: 40);
    expect((point - snapped).distance, lessThan(1e-8));
    expect(scene.toJson().containsKey('lastLocalBoardSize'), isFalse);
  });

  test('Territory snap and ruler follow painted subpixel hexes', () {
    final map = oculumVttBundledMaps.firstWhere((m) => m.isTerritory);
    final scene = map.createScene(english: false, sortOrder: 0);
    final cell = scene.gridCellSizeForViewport(120);
    expect(cell, lessThan(1));
    final center = Offset(math.sqrt(3) * cell / 2, 0);
    final snapped = oculumVttSnapPoint(center, gridType: 'hex', cellSize: cell);
    expect((center - snapped).distance, lessThan(1e-8));
    expect(
      oculumVttDistanceCells(
        Offset.zero,
        center,
        gridType: 'hex',
        cellSize: cell,
      ),
      closeTo(1, 1e-8),
    );
  });

  test('A remote snap cannot cross a closed wall or move a blocked drag', () {
    final scene = OculumVttScene.empty()
      ..snapToGrid = true
      ..gridType = 'square'
      ..gridSizePx = 20;
    scene.walls.add({
      'type': 'door',
      'a': {'x': .58, 'y': 0},
      'b': {'x': .58, 'y': 1},
    });
    const origin = Offset(.41, .4);
    Offset drop(Offset point) => oculumVttRemoteDrop(
      origin: origin,
      end: point,
      board: const Size.square(100),
      scene: scene,
      wallsEnabled: true,
    );
    expect(drop(origin), origin);
    const before = Offset(.55, .4);
    expect(drop(before), before);
    expect(drop(const Offset(.71, .4)), origin);
    scene.walls.single['open'] = true;
    expect(drop(before), const Offset(.6, .4));
  });

  for (final territory in [false, true]) {
    test('Summon occupies a free adjacent hex, territory=$territory', () {
      final map = oculumVttBundledMaps.firstWhere(
        (m) => m.isTerritory == territory,
      );
      final scene = map.createScene(english: false, sortOrder: 0);
      scene.walls.clear();
      const width = OculumVttBundledMap.referenceWidth;
      const height = width / OculumVttBundledMap.aspectRatio;
      final cell = scene.gridCellSizeForViewport(width);
      final center = oculumVttSnapPoint(
        const Offset(width / 2, height / 2),
        gridType: 'hex',
        cellSize: cell,
      );
      final owner = <String, dynamic>{
        'x': center.dx / width,
        'y': center.dy / height,
      };
      scene.walls.add({
        'a': {'x': 0, 'y': (center.dy - cell / 2) / height},
        'b': {'x': 1, 'y': (center.dy - cell / 2) / height},
      });
      final tokens = [owner];
      for (var i = 0; i < 4; i++) {
        final next = oculumFallenEyeMapPosition(scene, owner, {}, tokens)!;
        final point = Offset(next.dx * width, next.dy * height);
        final snapped = oculumVttSnapPoint(
          point,
          gridType: 'hex',
          cellSize: cell,
        );
        expect((point - snapped).distance, lessThan(1e-8));
        expect(point.dy, greaterThanOrEqualTo(center.dy - 1e-8));
        expect(
          (point - center).distance,
          closeTo(math.sqrt(3) * cell / 2, 1e-8),
        );
        expect(
          tokens.any((t) => t['x'] == next.dx && t['y'] == next.dy),
          isFalse,
        );
        tokens.add({'x': next.dx, 'y': next.dy});
      }
    });
  }
}
