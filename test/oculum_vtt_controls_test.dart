import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

Future<void> openVttMap(WidgetTester tester, dynamic state) async {
  state.updateOculumHomeUi(() {
    state.datiCaricati = true;
    state.linguaInglese = false;
    state.modalitaLeggera = true;
    state.modalitaDesktop = true;
  });
  final navigation = state.vaiAllaFunzione(page: 10) as Future<void>;
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 80));
  await navigation;
  await tester.pumpAndSettle();
  final scroll = find
      .descendant(
        of: find.byKey(state.sheetScrollKey('map') as Key),
        matching: find.byType(Scrollable),
      )
      .first;
  await tester.scrollUntilVisible(
    find.byKey(const ValueKey('board-zoom-in')),
    180,
    scrollable: scroll,
  );
  await Scrollable.ensureVisible(
    tester.element(find.byKey(const ValueKey('vtt-board-canvas'))),
    alignment: .45,
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await Scrollable.ensureVisible(tester.element(target), alignment: .45);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  test('Hidden grids retain geometry and legacy scenes default to visible', () {
    final scene = OculumVttScene.fromJson({
      'gridType': 'square',
      'gridSizePx': 20,
      'snapToGrid': true,
      'privateFutureProperty': 'kept',
    });
    expect(scene.gridVisible, isTrue);
    scene.showGrid = false;
    expect(scene.duplicate().gridVisible, isFalse);
    expect(scene.toJson()['privateFutureProperty'], 'kept');
    expect(
      scene.toJson(includePrivate: false).containsKey('privateFutureProperty'),
      isFalse,
    );
    final remote = OculumVttScene.fromJson(scene.toJson(includePrivate: false));
    expect(remote.gridVisible, isFalse);
    expect(remote.snapToGrid, isTrue);
    const end = Offset(.36, .51);
    Offset drop() => oculumVttRemoteDrop(
      origin: Offset.zero,
      end: end,
      board: const Size(100, 100),
      scene: remote,
      wallsEnabled: true,
    );
    expect(drop(), const Offset(.4, .6));
    remote.snapToGrid = false;
    expect(drop(), end);
    remote
      ..snapToGrid = true
      ..gridType = 'none'
      ..showGrid = true;
    expect(remote.gridVisible, isFalse);
    expect(drop(), end);
  });

  test('Private drafts and fog layers stay on the Master scene', () {
    final scene = OculumVttScene.empty()
      ..drawings.addAll([
        {'id': 'private', 'visibleToPlayers': false},
        {'id': 'public'},
      ])
      ..lights.add({'id': 'secret-light', 'visibleToPlayers': false})
      ..fogLayers['HERO'] = [
        {'id': 'secret'},
      ];
    final remote = OculumVttScene.fromJson(scene.toJson(includePrivate: false));
    expect(remote.drawings.single['id'], 'public');
    expect(remote.lights, isEmpty);
    expect(remote.fogLayers.containsKey('HERO'), isFalse);
    final restored = OculumVttScene.fromJson(scene.toJson());
    expect(restored.drawings, hasLength(2));
    expect(restored.lights, hasLength(1));
    expect(restored.fogLayers['HERO'], hasLength(1));
  });

  test('Malformed coordinates and scale never poison the painter', () {
    final scene = OculumVttScene.fromJson({
      'gridSizePx': 'NaN',
      'distancePerCell': 'Infinity',
      'revision': double.nan,
      'widthMeters': double.infinity,
    });
    expect(scene.gridSizePx, 64);
    expect(scene.distancePerCell, 1);
    expect(scene.revision, 0);
    expect(scene.widthMeters, 30);
    expect(OculumVttPoint.fromJson(['NaN', 'Infinity']).x, 0);
  });

  testWidgets('Grid controls leave camera, notes and live tokens untouched', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    try {
      final scene = state.vttState.activeScene as OculumVttScene;
      scene
        ..gridType = 'square'
        ..gridSizePx = 300
        ..snapToGrid = false;
      state.mapNotesController.text = 'Bozza';
      final token = <String, dynamic>{
        'id': 'probe',
        'x': .55,
        'y': .51,
        'visible': true,
      };
      state.localMapTokens.add(token);
      await openVttMap(tester, state);
      await _tap(tester, find.byKey(const ValueKey('board-zoom-in')));
      await _tap(tester, find.byTooltip('Griglia e scala'));
      await _tap(tester, find.byKey(const ValueKey('vtt-grid-visibility')));
      await _tap(tester, find.byKey(const ValueKey('vtt-grid-snap')));
      await _tap(tester, find.text('Applica').last);
      probe.cancelPendingSave();
      expect(scene.gridVisible, isFalse);
      expect(scene.snapToGrid, isTrue);
      expect(scene.gridSizePx, 300);
      expect(state.mapNotesController.text, 'Bozza');
      expect(identical(state.localMapTokens.first, token), isTrue);
      expect(
        state.mapTransformationController.value.getMaxScaleOnAxis(),
        closeTo(1.6, .001),
      );
      expect(tester.takeException(), isNull);
    } finally {
      await closeFixture(tester, probe);
    }
  });

  testWidgets('Phone grid dialog rejects invalid scale and can be cancelled', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    try {
      final scene = state.vttState.activeScene as OculumVttScene;
      scene.gridType = 'hex';
      await openVttMap(tester, state);
      await _tap(tester, find.byTooltip('Griglia e scala'));
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      final dialog = find.byType(AlertDialog);
      final distance = find
          .descendant(of: dialog, matching: find.byType(TextFormField))
          .first;
      await tester.ensureVisible(distance);
      await tester.enterText(distance, 'NaN');
      await _tap(tester, find.text('Applica').last);
      expect(dialog, findsOneWidget);
      await _tap(tester, find.text('Annulla').last);
      expect(dialog, findsNothing);
      expect(scene.distancePerCell, 1);
    } finally {
      await closeFixture(tester, probe);
    }
  });

  testWidgets('A half wall blocks crossing and preserves line of sight', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    try {
      await openVttMap(tester, state);
      final canvas = find.byKey(const ValueKey('vtt-board-canvas'));
      await _tap(tester, find.byTooltip('Mezzo muro'));
      await Scrollable.ensureVisible(tester.element(canvas), alignment: .45);
      await tester.pumpAndSettle();
      expect(state.vttTool, OculumVttTool.halfWall);
      await tester.dragFrom(tester.getCenter(canvas), const Offset(140, 0));
      await tester.pump();
      probe.cancelPendingSave();
      final scene = state.vttState.activeScene as OculumVttScene;
      final shared = OculumVttScene.fromJson(
        scene.toJson(includePrivate: false),
      );
      final wall = shared.walls.single;
      expect(wall['type'], 'halfWall');
      expect(wall['blocksShots'], isFalse);
      expect(wall['halfHeight'], isTrue);
      expect(wall['blocksVision'], isFalse);
      final a = OculumVttPoint.fromJson(wall['a']);
      final b = OculumVttPoint.fromJson(wall['b']);
      final x = (a.x + b.x) / 2;
      expect(
        oculumVttMovementBlocked(Offset(x, 0), Offset(x, 1), shared.walls),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    } finally {
      await closeFixture(tester, probe);
    }
  });

  testWidgets(
    'Shared ruler measures through tokens, clears and respects revocation',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      try {
        state.modalitaMaster = false;
        final scene = OculumVttScene.empty();
        scene.tokens.add({'id': 'center', 'x': .5, 'y': .5, 'visible': true});
        var serial = 0;
        void share({bool view = true, bool tools = true}) {
          probe.receiveRealtime('vtt_scene_shared', {
            'senderRole': 'master',
            'id': 'scene-${++serial}',
            'snapshot': {
              'scene': scene.toJson(includePrivate: false),
              'permissions': {
                'player': {'view': view, 'tools': tools, 'map': true},
              },
            },
          });
        }

        share();
        await openVttMap(tester, state);
        expect(find.byKey(const ValueKey('board-tools')), findsNothing);
        expect(
          tester
              .widget<IconButton>(
                find.ancestor(
                  of: find.byTooltip('Griglia e scala'),
                  matching: find.byType(IconButton),
                ),
              )
              .onPressed,
          isNull,
        );
        await _tap(tester, find.byTooltip('Righello').last);
        final surface = find.byKey(const ValueKey('vtt-ruler-surface'));
        await _tap(tester, surface);
        expect(state.vttMeasurePoints, hasLength(1));
        expect((state.vttMeasurePoints.first as Offset).dx, closeTo(.5, .003));
        await _tap(tester, find.byTooltip('Cancella misura').last);
        expect(state.vttMeasurePoints, isEmpty);
        await _tap(tester, surface);
        share(tools: false);
        await tester.pumpAndSettle();
        expect(state.vttMeasurePoints, isEmpty);
        expect(state.vttTool, OculumVttTool.pan);
        expect(surface, findsNothing);
        share(view: false);
        await tester.pumpAndSettle();
        expect(find.text('Mappa riservata'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        await closeFixture(tester, probe);
      }
    },
  );

  testWidgets('Master rejects unauthorized movement and secret door changes', (
    tester,
  ) async {
    final (state, probe) = await mountFight(tester);
    try {
      final scene = state.vttState.activeScene as OculumVttScene;
      final permissions =
          (state.vttState as OculumVttState).permissions['player']!;
      final token = <String, dynamic>{
        'id': 'hero',
        'x': .3,
        'y': .4,
        'sheetTag': 'HERO',
        'ownerTag': '',
        'visible': true,
        'movementMaxMeters': 50,
      };
      state.localMapTokens.add(token);
      final door = <String, dynamic>{
        'type': 'door',
        'id': 'gate',
        'open': false,
        'secret': true,
      };
      scene.walls.add(door);
      var serial = 0;
      void send({bool move = true, String owner = 'HERO'}) {
        probe.receiveRealtime(move ? 'vtt_token_patch' : 'vtt_door_patch', {
          'id': 'patch-${++serial}',
          'senderRole': 'player',
          'senderTag': owner,
          'sceneId': scene.id,
          'tokenId': 'hero',
          'x': .31,
          'y': .4,
          'doorId': 'gate',
          'open': true,
        });
      }

      permissions
        ..['view'] = false
        ..['tokens'] = true
        ..['doors'] = true;
      send();
      expect(token['x'], .3);
      permissions['view'] = true;
      send(owner: 'OTHER');
      expect(token['x'], .3);
      send(move: false);
      expect(door['open'], isFalse);
      door['secret'] = false;
      send(move: false);
      expect(door['open'], isTrue);
      state.mapPlayersCanManageOwnToken = false;
      send();
      expect(token['x'], .3);
      state.realtimeCoMasterTags.add('OTHER');
      send(owner: 'OTHER');
      expect(token['x'], closeTo(.31, .0001));
      token['x'] = .3;
      state.mapPlayersCanManageOwnToken = true;
      send();
      expect(token['x'], closeTo(.31, .0001));
      probe.cancelPendingSave();
    } finally {
      await closeFixture(tester, probe);
    }
  });
}
