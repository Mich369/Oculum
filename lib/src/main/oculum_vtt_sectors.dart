part of '../../main.dart';

void seedForestRegion(OculumVttScene scene) {
  // Leave the road and all three bridges open. Only rock ridges block movement.
  void ridge(List<int> coords) {
    List<double> at(int i) => [coords[i] / 1586, coords[i + 1] / 992];
    for (int i = 2; i < coords.length; i += 2) {
      scene.walls.add(<String, dynamic>{
        'id': 'forest-cliff-$i-${scene.walls.length}',
        'a': at(i - 2),
        'b': at(i),
        'type': 'wall',
        'blocksMovement': true,
        'blocksVision': true,
      });
    }
  }

  ridge([352, 397, 427, 375, 476, 318]);
  ridge([
    1119,
    40,
    1218,
    76,
    1257,
    118,
    1211,
    207,
    1185,
    267,
    1225,
    315,
    1286,
    339,
  ]);
  ridge([1385, 335, 1466, 310, 1493, 260, 1585, 239]);
  ridge([565, 682, 634, 718, 729, 700, 745, 611, 801, 590]);
  ridge([846, 936, 805, 873, 744, 856]);
  ridge([2, 608, 123, 679, 73, 712]);
  for (final (x, y, color) in [
    (156, 79, 0xffff8426),
    (428, 854, 0xffd591ff),
    (1361, 84, 0xff57ceff),
    (1350, 845, 0xff6afffa),
    (259, 269, 0xffffe7a5),
  ]) {
    scene.lights.add(<String, dynamic>{
      'id': 'forest-glow-$x',
      'point': [x / 1586, y / 992],
      'radius': 18,
      'intensity': .72,
      'colorArgb': color,
      'enabled': true,
    });
  }
}

Matrix4 oculumVttSectorView(Size board, int index) {
  RangeError.checkValueInInterval(index, 0, 48);
  return Matrix4.identity()
    ..translateByDouble(
      -(index % 7) * board.width,
      -(index ~/ 7) * board.height,
      0,
      1,
    )
    ..scaleByDouble(7, 7, 1, 1);
}

extension _OculumSectorControls on _OculumHomePageState {
  Widget vttSectorControls(
    OculumVttScene scene,
    Size board,
    bool guides,
    ValueChanged<double> zoom,
  ) {
    final controller = mapTransformationController;
    final title = t('Settori', 'Sectors');
    Future<void> choose() async {
      final result = await showDialog<int>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          insetPadding: const EdgeInsets.all(8),
          contentPadding: const EdgeInsets.all(8),
          content: SizedBox(
            width: 350,
            height: min(350.0, MediaQuery.sizeOf(ctx).height * .65),
            child: GridView.count(
              crossAxisCount: 7,
              children: List.generate(49, (i) {
                final name =
                    String.fromCharCode(65 + i % 7) + (1 + i ~/ 7).toString();
                return TextButton(
                  key: ValueKey('vtt-sector-$name'),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: () => Navigator.pop(ctx, i),
                  child: Text(name),
                );
              }),
            ),
          ),
        ),
      );
      if (result != null && mounted && scene.id == vttSceneForDisplay().id) {
        controller.value = oculumVttSectorView(board, result);
      }
    }

    return SizedBox(
      height: 48,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            TextButton.icon(
              key: const ValueKey('vtt-sectors'),
              onPressed: choose,
              icon: const Icon(Icons.grid_view),
              label: ValueListenableBuilder<Matrix4>(
                valueListenable: controller,
                builder: (_, matrix, _) {
                  final scale = matrix.getMaxScaleOnAxis();
                  if (scale <= 1.01 || board.isEmpty) return Text(title);
                  final center = controller.toScene(board.center(Offset.zero));
                  final col = (center.dx * 7 / board.width).floor().clamp(0, 6);
                  final row = (center.dy * 7 / board.height).floor().clamp(
                    0,
                    6,
                  );
                  return Text(
                    '${String.fromCharCode(65 + col)}${row + 1} · ${scale.toStringAsFixed(1)}×',
                  );
                },
              ),
            ),
            IconButton(
              tooltip: t('Panoramica', 'Overview'),
              icon: const Icon(Icons.fit_screen),
              onPressed: () => controller.value = Matrix4.identity(),
            ),
            IconButton(
              key: const ValueKey('vtt-guides'),
              tooltip: t('Griglia e muri', 'Grid and walls'),
              icon: Icon(guides ? Icons.grid_on : Icons.grid_off),
              onPressed: () {
                if (guides) {
                  vttDetailOverrides.remove(scene.id);
                } else {
                  vttDetailOverrides.add(scene.id);
                }
                vttCanvasRevision.value++;
              },
            ),
            IconButton(
              tooltip: t('Avvicina', 'Zoom in'),
              icon: const Icon(Icons.zoom_in),
              onPressed: () => zoom(1.6),
            ),
            IconButton(
              tooltip: t('Allontana', 'Zoom out'),
              icon: const Icon(Icons.zoom_out),
              onPressed: () => zoom(1 / 1.6),
            ),
          ],
        ),
      ),
    );
  }
}

// The drag already paid for its full path. Only charge additional progress.
double oculumVttSnapAdvanceMeters(
  Offset drag,
  Offset snap, {
  required Size canvasSize,
  required Size mapMeters,
}) {
  double distance(Offset delta) => oculumVttDistanceMetersForDelta(
    delta,
    canvasWidth: canvasSize.width,
    canvasHeight: canvasSize.height,
    mapWidthMeters: mapMeters.width,
    mapHeightMeters: mapMeters.height,
  );
  return max(0.0, distance(drag + snap) - distance(drag));
}

Matrix4 oculumVttFocusAt(Size board, Offset point, double scale) {
  final dx = (board.width / 2 - point.dx * scale).clamp(
    board.width * (1 - scale),
    0.0,
  );
  final dy = (board.height / 2 - point.dy * scale).clamp(
    board.height * (1 - scale),
    0.0,
  );
  return Matrix4.identity()
    ..translateByDouble(dx, dy, 0, 1)
    ..scaleByDouble(scale, scale, 1, 1);
}
