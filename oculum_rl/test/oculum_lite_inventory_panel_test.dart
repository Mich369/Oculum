import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_inventory_panel.dart';

const _sword = 'weapon:spadaScudo';
const _scroll = 'scroll:velo';
const _swordChip = ValueKey('inventory-item-$_sword');
const _scrollChip = ValueKey('inventory-item-$_scroll');
const _rotate = ValueKey('inventory-grid-rotate');
const _board = ValueKey('inventory-grid-cells');

LiteRun _run() =>
    LiteRun(seed: 251, hero: LiteHero.evasore, weapon: LiteWeapon.spadaScudo);

Future<void> _open(
  WidgetTester tester,
  LiteRun run,
  ChangeNotifier refresh, {
  required bool Function() canEdit,
  required bool Function(String, LiteInventoryPlacement) place,
  bool Function(String)? drop,
  bool Function(int)? pickUp,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData.dark().copyWith(splashFactory: InkRipple.splashFactory),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showLiteInventoryGrid(
              context,
              refresh: refresh,
              read: run.inventoryGrid,
              canEdit: canEdit,
              onPlace: place,
              onDrop: drop,
              onPickUp: pickUp,
            ),
            child: const Text('Apri'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Apri'));
  await tester.pumpAndSettle();
}

Offset _at(WidgetTester tester, LiteRun run, int x, int y) {
  final rect = tester.getRect(find.byKey(_board));
  final cell = rect.width / run.inventoryGrid().side;
  return rect.topLeft + Offset((x + .5) * cell, (y + .5) * cell);
}

Future<void> _close(WidgetTester tester) async {
  await tester.tap(find.text('Chiudi'));
  await tester.pumpAndSettle();
}

Future<void> _drag(
  WidgetTester tester,
  Offset source,
  Offset target,
  PointerDeviceKind kind,
) async {
  final gesture = await tester.startGesture(source, kind: kind);
  for (var step = 1; step <= 8; step++) {
    await gesture.moveTo(Offset.lerp(source, target, step / 8)!);
    await tester.pump(const Duration(milliseconds: 31));
  }
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a touch menu leaves a stack on the floor and picks it back up', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final run = _run()..obstacles.clear();
    run.scrolls[LiteScroll.velo.index] = 4;
    final refresh = ChangeNotifier();
    addTearDown(refresh.dispose);
    await _open(
      tester,
      run,
      refresh,
      canEdit: () => true,
      place: run.placeInventoryItem,
      drop: (item) {
        final dropped = run.dropInventoryItem(item);
        refresh.notifyListeners();
        return dropped;
      },
      pickUp: (id) {
        final collected = run.pickUpInventoryDrop(id);
        refresh.notifyListeners();
        return collected;
      },
    );
    await tester.tap(find.byKey(_scrollChip));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Azioni oggetto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lascia a terra qui'));
    await tester.pumpAndSettle();
    expect(find.byKey(_scrollChip), findsNothing);
    final drop = run.inventoryDrops.single;
    expect(drop.item.quantity, 4);
    final pickup = find.byKey(ValueKey('inventory-pickup-${drop.id}'));
    await tester.ensureVisible(pickup);
    await tester.tap(pickup);
    await tester.pumpAndSettle();
    expect(run.inventoryDrops, isEmpty);
    expect(run.scrolls[LiteScroll.velo.index], 4);
    expect(find.byKey(_scrollChip), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  testWidgets('the context menu drops and recovers both fused weapons', (
    tester,
  ) async {
    final seed = _run()
      ..obstacles.clear()
      ..ownedWeapons.addAll([LiteWeapon.stareyes, LiteWeapon.doppieLame]);
    final frame = seed.toJson();
    frame['supplies'] = {
      'fusion': ['stareyes', 'doppieLame'],
    };
    final run = LiteRun.fromJson(frame);
    final refresh = ChangeNotifier();
    addTearDown(refresh.dispose);
    await _open(
      tester,
      run,
      refresh,
      canEdit: () => true,
      place: run.placeInventoryItem,
      drop: (item) {
        final dropped = run.dropInventoryItem(item);
        refresh.notifyListeners();
        return dropped;
      },
      pickUp: (id) {
        final collected = run.pickUpInventoryDrop(id);
        refresh.notifyListeners();
        return collected;
      },
    );
    final stareyes = find.byKey(
      const ValueKey('inventory-item-weapon:stareyes'),
    );
    final blades = find.byKey(
      const ValueKey('inventory-item-weapon:doppieLame'),
    );
    await tester.tap(blades);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Azioni oggetto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lascia a terra entrambe le armi fuse'));
    await tester.pumpAndSettle();
    expect(stareyes, findsNothing);
    expect(blades, findsNothing);
    final drop = run.inventoryDrops.single;
    final pickup = find.byKey(ValueKey('inventory-pickup-${drop.id}'));
    expect(find.text('Raccogli ${drop.item.label}'), findsOneWidget);
    await tester.ensureVisible(pickup);
    await tester.tap(pickup);
    await tester.pumpAndSettle();
    expect(run.weaponFusion()?.frame, ['stareyes', 'doppieLame']);
    expect(stareyes, findsOneWidget);
    expect(blades, findsOneWidget);
    expect(pickup, findsNothing);
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  testWidgets('touch rotation, collision feedback, and accepted relocation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final run = _run();
    run.scrolls[LiteScroll.velo.index] = 2;
    final refresh = ChangeNotifier();
    addTearDown(refresh.dispose);
    var edits = 0;
    await _open(
      tester,
      run,
      refresh,
      canEdit: () => true,
      place: (id, spot) {
        edits++;
        final placed = run.placeInventoryItem(id, spot);
        refresh.notifyListeners();
        return placed;
      },
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(_swordChip));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_rotate));
    await tester.pumpAndSettle();
    expect(find.text('Ruota · 90°'), findsOneWidget);

    await tester.tapAt(_at(tester, run, 0, 0));
    await tester.pumpAndSettle();
    expect(
      find.text('La forma non entra nella posizione scelta.'),
      findsOneWidget,
    );
    expect(edits, 0);

    await tester.tapAt(_at(tester, run, 0, 2));
    await tester.pumpAndSettle();
    expect(edits, 1);
    expect(run.inventoryGrid().occupied[const Point(2, 2)], _sword);
    expect(
      run
          .inventoryGrid()
          .entries
          .singleWhere((e) => e.item.id == _sword)
          .placement,
      (x: 0, y: 2, turns: 1),
    );
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  testWidgets('overflow stays visible and a dropped item waits for authority', (
    tester,
  ) async {
    final run = _run();
    run.ownedWeapons.add(LiteWeapon.scettro);
    run.scrolls[LiteScroll.velo.index] = 2;
    final refresh = ChangeNotifier();
    addTearDown(refresh.dispose);
    var writable = false;
    ({String id, LiteInventoryPlacement spot})? sent;
    await _open(
      tester,
      run,
      refresh,
      canEdit: () => writable,
      place: (id, spot) {
        sent = (id: id, spot: spot);
        return true;
      },
    );
    expect(find.text('Fuori griglia'), findsOneWidget);
    expect(find.text(LiteWeapon.scettro.label), findsOneWidget);
    expect(find.text('Spostamenti non disponibili.'), findsOneWidget);
    const scrollKey = _scrollChip;
    await tester.tap(find.byKey(scrollKey));
    await tester.pumpAndSettle();
    await tester.tapAt(_at(tester, run, 2, 2));
    expect(sent, isNull);

    writable = true;
    refresh.notifyListeners();
    await tester.pumpAndSettle();
    final source = tester.getCenter(find.byKey(scrollKey));
    final target = _at(tester, run, 2, 2);
    await _drag(tester, source, target, PointerDeviceKind.mouse);
    expect(sent, (id: _scroll, spot: (x: 2, y: 2, turns: 0)));
    expect(find.text('In attesa di conferma…'), findsOneWidget);
    expect(
      run
          .inventoryGrid()
          .entries
          .singleWhere((e) => e.item.id == _scroll)
          .placement,
      (x: 1, y: 0, turns: 0),
    );

    expect(run.placeInventoryItem(sent!.id, sent!.spot), isTrue);
    refresh.notifyListeners();
    await tester.pumpAndSettle();
    expect(find.text('In attesa di conferma…'), findsNothing);
    expect(find.text('Fuori griglia'), findsOneWidget);
    await _drag(
      tester,
      tester.getCenter(find.byKey(const ValueKey('inventory-shape-$_scroll'))),
      _at(tester, run, 2, 1),
      PointerDeviceKind.touch,
    );
    expect(sent, (id: _scroll, spot: (x: 2, y: 1, turns: 0)));
    expect(tester.takeException(), isNull);
    await _close(tester);
  });
}
