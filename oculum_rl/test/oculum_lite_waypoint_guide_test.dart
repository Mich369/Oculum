import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_floor_map.dart';

LiteRun _camp() => LiteRun(
  seed: 251,
  hero: LiteHero.duplicatore,
  weapon: LiteWeapon.guanti,
  biome: LiteBiome.campo,
  difficulty: LiteDifficulty.moltoFacile,
  playerCount: 2,
);

const _entrance = Point<double>(5, 5);
const _unmapped = Point<double>(27, 11);
final _surface = find.byKey(const ValueKey('oculum-floor-map-surface'));

Future<void> _show(WidgetTester tester) async {
  await tester.tap(find.byType(OculumLiteFloorMap));
  await tester.pumpAndSettle();
}

Future<void> _tapPoint(
  WidgetTester tester,
  LiteRun run,
  Point<double> point,
) async {
  final box = tester.getRect(_surface);
  await tester.tapAt(
    box.topLeft +
        Offset(
          point.x / run.width * box.width,
          point.y / run.height * box.height,
        ),
  );
  await tester.pumpAndSettle();
}

Future<void> _close(WidgetTester tester) async {
  await tester.tap(find.text('Chiudi'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('removing the minimap closes its dialog and releases the page', (
    tester,
  ) async {
    final run = _camp();
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    final events = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: visible,
            builder: (_, show, _) => show
                ? Align(
                    child: OculumLiteFloorMap(run: run, onOpen: events.add),
                  )
                : const Text('Nuova arena'),
          ),
        ),
      ),
    );
    await _show(tester);
    expect(find.text('Mappa del piano'), findsOneWidget);
    expect(events, [true]);
    visible.value = false;
    await tester.pumpAndSettle();
    expect(find.text('Mappa del piano'), findsNothing);
    expect(find.text('Nuova arena'), findsOneWidget);
    expect(events, [true, false]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('solo guide keeps the saved mark and follows the arena clock', (
    tester,
  ) async {
    final run = _camp()..position = const Point(2, 5);
    final view = ValueNotifier<int>(0);
    addTearDown(view.dispose);
    var saves = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: OculumLiteFloorMap(
              run: run,
              view: view,
              onMark: () => saves++,
            ),
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.navigation), findsNothing);
    await _show(tester);
    expect(run.hasMapped(LiteMapSector.uscita), isFalse);
    await _tapPoint(tester, run, _unmapped);
    expect(run.mapWaypoint, isNull);
    expect(saves, 0);

    await _tapPoint(tester, run, _entrance);
    final mark = run.mapWaypoint!;
    expect(mark.distanceTo(_entrance), lessThan(.01));
    expect(saves, 1);
    expect(LiteRun.fromJson(run.toJson()).mapWaypoint, mark);
    await _close(tester);
    expect(find.byIcon(Icons.navigation), findsOneWidget);
    final semantics = tester.ensureSemantics();
    try {
      await tester.pump();
      expect(
        find.bySemanticsLabel(RegExp(r'^Segno a est, \d+ metri$')),
        findsOneWidget,
      );
    } finally {
      semantics.dispose();
    }

    run.position = mark;
    view.value++;
    await tester.pump();
    expect(find.text('Sul segno'), findsOneWidget);
    expect(run.mapWaypoint, mark);
    expect(saves, 1);

    await _show(tester);
    await _tapPoint(tester, run, _entrance);
    expect(find.text('Togli segno'), findsNothing);
    expect(run.mapWaypoint, isNull);
    expect(saves, 2);
    await _close(tester);
    expect(find.text('Sul segno'), findsNothing);
  });

  testWidgets('co-op guide follows the guest and keeps the host mark intact', (
    tester,
  ) async {
    final run = _camp()..position = const Point(9, 5);
    run.markMapPoint(const Point(6, 5));
    final hostMark = run.mapWaypoint;
    expect(hostMark, isNotNull);
    expect(
      run.addCoopFighter('guest', 'Guest', LiteHero.ashley, LiteWeapon.guanti),
      isTrue,
    );
    run.coopFighter('guest')!.position = const Point(3.5, 5);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: OculumLiteFloorMap(
              run: run,
              followedAccount: 'guest',
              tiny: true,
            ),
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.navigation), findsNothing);
    await _show(tester);
    await _tapPoint(tester, run, _entrance);
    await _close(tester);
    final semantics = tester.ensureSemantics();
    try {
      await tester.pump();
      expect(find.bySemanticsLabel('Segno a est, 2 metri'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
    expect(run.mapWaypoint, hostMark);
    await _show(tester);
    await tester.tap(find.text('Togli segno'));
    await tester.pumpAndSettle();
    await _close(tester);
    expect(find.byIcon(Icons.navigation), findsNothing);
    expect(run.mapWaypoint, hostMark);
  });
}
