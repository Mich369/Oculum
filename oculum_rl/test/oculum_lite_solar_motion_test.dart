import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const _guardian = 'assets/oculum/lite/guardiano-solare-pose-ink.webp';
const _aberration = 'assets/oculum/lite/aberrazione-solare-pose-ink.webp';
const _mace = 'assets/oculum/lite/guardiano-solare-mazza-pose-ink.webp';

class _SolarCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

Future<int> _imageSignature(ui.Image image) async {
  final pixels = (await image.toByteData())!.buffer.asUint32List();
  return Object.hashAll(
    Iterable.generate(pixels.length ~/ 97, (index) => pixels[index * 97]),
  );
}

void main() {
  testWidgets('solar host, guest and enemies select grounded ink cels', (
    tester,
  ) async {
    final simulation =
        LiteRun(
            seed: 251,
            hero: LiteHero.guardianoSolare,
            weapon: LiteWeapon.arco,
            playerCount: 2,
          )
          ..enemies.clear()
          ..fauna.clear()
          ..obstacles.clear()
          ..position = const Point(14, 11);
    simulation.addCoopFighter(
      'guest',
      'Ospite',
      LiteHero.aberrazioneSolare,
      LiteWeapon.guanti,
    );
    simulation.time = 7;
    simulation.coopFighters.single.position = const Point(16, 11);
    simulation.enemies.addAll([
      LiteEnemy(501, LiteEnemyKind.guardianoSolare, const Point(18, 9), 100),
      LiteEnemy(502, LiteEnemyKind.aberrazioneSolare, const Point(19, 12), 100),
    ]);
    final state = simulation.toJson(includeEffects: true);
    final guest = (state['fighters'] as List).single as Map;
    final enemies = state['enemies'] as List;
    final enemy = enemies.last as Map;

    final signatures = <String, int>{};
    await tester.runAsync(() async {
      for (final path in [_guardian, _aberration, _mace]) {
        final contents = await rootBundle.load(path);
        final codec = await ui.instantiateImageCodec(
          contents.buffer.asUint8List(
            contents.offsetInBytes,
            contents.lengthInBytes,
          ),
        );
        final image = (await codec.getNextFrame()).image;
        signatures[path] = await _imageSignature(image);
        image.dispose();
        codec.dispose();
      }
    });
    expect(signatures.values.toSet(), hasLength(3));

    Future<Map<double, (int, int)>> paint() async {
      await tester.pumpWidget(
        MaterialApp(home: OculumLiteArena(run: LiteRun.fromJson(state))),
      );
      final arena = find.byType(OculumLiteArena);
      await tester.runAsync(() async {
        final context = tester.element(arena);
        for (final asset in [_guardian, _aberration, _mace]) {
          await precacheImage(AssetImage(asset), context);
        }
      });
      await tester.pumpAndSettle();
      final painter = tester
          .widget<CustomPaint>(
            find.descendant(of: arena, matching: find.byType(CustomPaint)),
          )
          .painter!;
      final canvas = _SolarCanvas();
      painter.paint(canvas, const Size(800, 600));
      final found = <double, (int, int)>{};
      await tester.runAsync(() async {
        for (final call in canvas.invocations.map(
          (entry) => entry.invocation,
        )) {
          if (call.memberName != #drawImageRect) continue;
          final image = call.positionalArguments[0] as ui.Image;
          final source = call.positionalArguments[1] as Rect;
          final target = call.positionalArguments[2] as Rect;
          if (image.width != 864 ||
              image.height != 864 ||
              source.width != 288) {
            continue;
          }
          const heights = [3.12, 3.05, 3.36, 2.88];
          if (!heights.contains(target.height)) continue;
          final pose = source.top ~/ 288 * 3 + source.left ~/ 288;
          expect(target.top + 265 / 288 * target.height, closeTo(0, 1e-8));
          expect(found.containsKey(target.height), isFalse);
          found[target.height] = (pose, await _imageSignature(image));
        }
      });
      expect(found, hasLength(4));
      return found;
    }

    Map<double, (int, int)> rendered = await paint();
    expect(rendered[3.12], (0, signatures[_guardian]));
    expect(rendered[3.05], (0, signatures[_aberration]));
    expect(rendered[3.36], (0, signatures[_guardian]));
    expect(rendered[2.88], (0, signatures[_aberration]));

    state
      ..['stride'] = [.56, 1.0, 1.8]
      ..['strideWalking'] = true;
    guest
      ..['stride'] = [.98, 1.0, 4.9]
      ..['strideWalking'] = false;
    rendered = await paint();
    expect(rendered[3.12], (2, signatures[_guardian]));
    expect(rendered[3.05], (4, signatures[_aberration]));

    state['burstTime'] = .13;
    guest['dashRemaining'] = .12;
    enemy['clashRemaining'] = .1;
    rendered = await paint();
    expect(rendered[3.12], (5, signatures[_guardian]));
    expect(rendered[3.05], (5, signatures[_aberration]));
    expect(rendered[2.88], (5, signatures[_aberration]));

    state
      ..remove('burstTime')
      ..['weaponReleasedAt'] = 7;
    guest
      ..remove('dashRemaining')
      ..['weaponReleasedAt'] = 7;
    enemy
      ..remove('clashRemaining')
      ..['hitFlash'] = .12;
    rendered = await paint();
    expect(rendered[3.12], (6, signatures[_guardian]));
    expect(rendered[3.05], (6, signatures[_aberration]));
    expect(rendered[2.88], (7, signatures[_aberration]));

    state['night'] = [0, 0, 0, 0, 0, 0, 0, 0, -1, 0, 0, 9, 0];
    rendered = await paint();
    expect(rendered[3.12], (6, signatures[_mace]));
    state
      ..remove('weaponReleasedAt')
      ..['burstTime'] = .15;
    rendered = await paint();
    expect(rendered[3.12], (5, signatures[_mace]));

    final enemyGuardian = enemies.first as Map;
    enemyGuardian
      ..['strikePose'] = .16
      ..['combatCycle'] = 3;
    guest
      ..remove('weaponReleasedAt')
      ..remove('stride')
      ..['night'] = [0, 0, 0, 0, 0, 0, 0, 0, -1, 0, 0, 0, 2];
    rendered = await paint();
    expect(rendered[3.36], (6, signatures[_mace]));
    expect(rendered[3.05], (8, signatures[_aberration]));

    await tester.pumpWidget(const SizedBox());
  });
}
