import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

final _art = OculumLiteArena.bestiaryBodies[LiteEnemyKind.pustryth]!;

class _DelayedBestiary extends CachingAssetBundle {
  _DelayedBestiary({this.broken = false});

  final bool broken;
  final release = Completer<void>();

  @override
  Future<ByteData> load(String key) async {
    if (key == _art.assetName) {
      await release.future;
      if (broken) throw StateError('Test asset failed to load');
    }
    return rootBundle.load(key);
  }
}

LiteRun _scene() =>
    LiteRun(
        seed: 3,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        biome: LiteBiome.dungeon,
      )
      ..enemies.clear()
      ..enemies.add(
        LiteEnemy(777, LiteEnemyKind.pustryth, const Point(11, 11), 100),
      );

Finder _arenaPainter() => find.descendant(
  of: find.byType(OculumLiteArena),
  matching: find.byType(CustomPaint),
);

void main() {
  testWidgets('a cold bestiary scene does not show shadows without bodies', (
    tester,
  ) async {
    final bundle = _DelayedBestiary();
    await tester.pumpWidget(
      MaterialApp(
        home: DefaultAssetBundle(
          bundle: bundle,
          child: OculumLiteArena(run: _scene()),
        ),
      ),
    );
    expect(find.text('Caricamento delle illustrazioni…'), findsOneWidget);
    expect(_arenaPainter(), findsNothing);

    final context = tester.element(find.byType(OculumLiteArena));
    await tester.runAsync(() async {
      bundle.release.complete();
      await precacheImage(_art, context, onError: (error, _) => throw error);
    });
    await tester.pumpAndSettle();
    expect(find.text('Caricamento delle illustrazioni…'), findsNothing);
    expect(_arenaPainter(), findsOneWidget);
  });

  testWidgets('a broken bestiary asset stops reporting it is still loading', (
    tester,
  ) async {
    final bundle = _DelayedBestiary(broken: true);
    await tester.pumpWidget(
      MaterialApp(
        home: DefaultAssetBundle(
          bundle: bundle,
          child: OculumLiteArena(run: _scene()),
        ),
      ),
    );
    expect(find.text('Caricamento delle illustrazioni…'), findsOneWidget);
    final context = tester.element(find.byType(OculumLiteArena));
    await tester.runAsync(() async {
      bundle.release.complete();
      await precacheImage(_art, context, onError: (_, _) {});
    });
    await tester.pumpAndSettle();
    expect(
      find.text('Illustrazione della creatura non disponibile.'),
      findsOneWidget,
    );
    expect(_arenaPainter(), findsNothing);
  });
}
