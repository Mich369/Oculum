import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_vtt_controls_test.dart' show openVttMap;

void _art(WidgetTester tester) {
  final bytes = ByteData.sublistView(
    img.encodePng(img.Image(width: 8, height: 8)),
  );
  tester.binding.defaultBinaryMessenger.setMockMessageHandler(
    'flutter/assets',
    (message) async {
      final name = utf8.decode(
        message!.buffer.asUint8List(
          message.offsetInBytes,
          message.lengthInBytes,
        ),
      );
      if (name == 'AssetManifest.bin') {
        return const StandardMessageCodec().encodeMessage(<String, dynamic>{});
      }
      if (const ['.png', '.webp', '.jpg'].any(name.endsWith)) return bytes;
      return null;
    },
  );
}

class _Transport extends OculumRealtimeService {
  _Transport()
    : super(
        roomId: 'vtt-test',
        playerName: 'Local',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = 'master';
  }

  @override
  bool get isConnected => true;

  @override
  Future<void> disconnect({bool notify = true}) async {}

  Completer<bool>? delivery;
  final scenes = <String>[];
  final chunks = <String>[];
  @override
  Future<bool> sendVttSceneSnapshot({
    required Map<String, dynamic> snapshot,
    required String campaignId,
    required String campaignName,
    required String assetId,
    required int assetChunkCount,
    String targetTag = '',
  }) async {
    scenes.add(campaignId);
    final waiting = delivery;
    if (waiting != null) return waiting.future;
    return true;
  }

  @override
  Future<bool> sendVttAssetChunk({
    required String assetId,
    required int chunkIndex,
    required int chunkCount,
    required String data,
    String targetTag = '',
  }) async {
    chunks.add(data);
    return true;
  }
}

Map<String, dynamic> _campaign(OculumPerformanceProbe p, String id) {
  final a = id == 'A';
  return {
    'id': id,
    'name': 'Tavolo $id',
    'schedePersonaggio': [p.snapshot()],
    'mapSplitPanelCount': a ? 2 : 1,
    'mapSplitPanels': [
      {'kind': 'sheet', 'sheetTag': '$id-pg'},
    ],
    'vttState': {
      'activeSceneId': 'identica',
      'graphicsQuality': a ? 'low' : 'high',
      'modules': {'fog': true, 'ping': a},
      'permissions': {
        'player': {'tools': a},
      },
      'scenes': [
        {
          'id': 'identica',
          'name': id,
          'gridType': a ? 'hex' : 'square',
          'gridSizePx': a ? 33 : 61,
          'snapToGrid': a,
          'showGrid': !a,
          'notes': 'appunti $id',
          'tokens': [
            {'id': 'pedina', 'name': '$id-pg', 'x': .4, 'y': .42},
          ],
          'sharedData': {
            'mapTokenSize': a ? '71' : '96',
            'mapFreeTokenMovement': a ? '9' : '3',
          },
          'imageName': '$id.png',
        },
        {
          'id': 'seconda',
          'name': 'tana $id',
          'imagePath': oculumVttBundledMaps.first.imagePath,
        },
      ],
    },
  };
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await Scrollable.ensureVisible(tester.element(target), alignment: .45);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

String _artMap(String id) => base64Encode(
  img.encodePng(img.Image(width: id == 'A' ? 12 : 16, height: 10)),
);

void main() {
  testWidgets(
    'A → B → A retains private map data and resets transient controls',
    (tester) async {
      _art(tester);
      final (state, p) = await mountFight(tester);
      try {
        final a = _campaign(p, 'A'), b = _campaign(p, 'B');
        void check(String id) {
          final first = id == 'A';
          final scene = state.vttState.activeScene as OculumVttScene;
          expect(scene.name, id);
          expect(scene.gridType, first ? 'hex' : 'square');
          expect(scene.gridSizePx, first ? 33 : 61);
          expect(scene.snapToGrid, first);
          expect(scene.showGrid, !first);
          expect(scene.imageName, '$id.png');
          expect(scene.imageDataBase64, _artMap(id));
          expect(
            state.vttState.scenes.last.bundledMap,
            oculumVttBundledMaps.first,
          );
          expect(state.vttState.graphicsQuality, first ? 'low' : 'high');
          expect(state.vttState.modules['ping'], first);
          expect(state.vttState.permissions['player']['tools'], first);
          expect(state.mapSplitPanelCount, first ? 2 : 1);
          expect(state.mapSplitPanels.first['sheetTag'], '$id-pg');
          expect(state.mapTokenSizeController.text, first ? '71' : '96');
          expect(state.mapFreeTokenMovementController.text, first ? '9' : '3');
          expect(state.mapNotesController.text, 'appunti $id');
          expect(state.localMapTokens.single['name'], '$id-pg');
        }

        for (final campaign in [a, b]) {
          campaign['vttState']['scenes'][0]['imageDataBase64'] = _artMap(
            campaign['id'],
          );
        }
        p.loadCampaign(a);
        check('A');
        state.vttTool = OculumVttTool.halfWall;
        state.vttFogAudience = 'A-PG';
        state.vttDetailOverrides.add('identica');
        state.movedFxTokens.add('pedina');
        state.vttUndoHistory.add('A');
        state.vttMeasurePoints.add(Offset.zero);
        state.vttPendingSceneRequesters.add('A-PG');
        state.realtimeVisibleVttSnapshot = <String, dynamic>{'campaignId': 'A'};
        state.realtimeVisibleVttScene = OculumVttScene.empty();
        state.realtimeVisibleVttImageBytes = base64Decode('AQID');
        state.realtimeVisibleVttAssetId = 'A';
        final savedA = p.campaignSnapshot();
        p.loadCampaign(b);
        check('B');
        final savedB = p.campaignSnapshot();
        p.loadCampaign(savedA);
        check('A');
        p.loadCampaign(savedB);
        check('B');
        expect(state.vttUndoHistory, isEmpty);
        expect(state.vttMeasurePoints, isEmpty);
        expect(state.vttTool, OculumVttTool.pan);
        expect(state.vttFogAudience, 'party');
        expect(state.vttDetailOverrides, isEmpty);
        expect(state.movedFxTokens, isEmpty);
        expect(state.vttPendingSceneRequesters, isEmpty);
        expect(state.realtimeVisibleVttScene, isNull);
        expect(state.realtimeVisibleVttImageBytes, isNull);
        expect(state.realtimeVisibleVttAssetId, isEmpty);
        expect(state.realtimeVisibleVttSnapshot, isEmpty);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets(
    'A pending VTT publish must never send B on pause, even with reused scene IDs',
    (tester) async {
      _art(tester);
      final (state, p) = await mountFight(tester);
      final transport = _Transport();
      try {
        final a = _campaign(p, 'A'), b = _campaign(p, 'B');
        p.loadCampaign(a);
        state.modalitaMaster = true;
        await openVttMap(tester, state);
        final toggle = find.text(
          'I player possono mettere/togliere il proprio token',
        );
        final scroll = find
            .descendant(
              of: find.byKey(state.sheetScrollKey('map') as Key),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(toggle, -180, scrollable: scroll);
        await Scrollable.ensureVisible(tester.element(toggle), alignment: .45);
        await tester.pumpAndSettle();
        state.realtimeService = transport;
        await tester.tap(toggle);
        p.cancelPendingSave();
        expect(state.vttRealtimeDebounceTimer?.isActive, isTrue);
        state.datiCaricati = false;
        p.loadCampaign(b);
        state.didChangeAppLifecycleState(AppLifecycleState.paused);
        await tester.pump(const Duration(milliseconds: 500));
        expect(transport.scenes, isEmpty);
        expect(transport.chunks, isEmpty);
      } finally {
        state.realtimeService = null;
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets('A duplicate dialog cannot create a scene in another campaign', (
    tester,
  ) async {
    _art(tester);
    final (state, p) = await mountFight(tester);
    try {
      final a = _campaign(p, 'A'), b = _campaign(p, 'B');
      p.loadCampaign(a);
      state.modalitaMaster = true;
      await openVttMap(tester, state);
      await _tap(tester, find.byTooltip('Duplica scena'));
      p.loadCampaign(b);
      state.modalitaMaster = true;
      await _tap(tester, find.text('Crea').last);
      p.cancelPendingSave();
      expect(state.vttState.scenes, hasLength(2));
      expect(state.vttState.activeScene.name, 'B');
      expect(tester.takeException(), isNull);
    } finally {
      await closeFixture(tester, p);
    }
  });

  testWidgets('A pending paste cannot insert a private token in B', (
    tester,
  ) async {
    _art(tester);
    final (state, p) = await mountFight(tester);
    try {
      final a = _campaign(p, 'A'), b = _campaign(p, 'B');
      a['vttState']['scenes'][0]['imageDataBase64'] = _artMap('A');
      p.loadCampaign(a);
      state.modalitaMaster = true;
      await openVttMap(tester, state);
      final read = Completer<Uint8List>();
      var pending = false;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('pasteboard'),
        (call) async {
          pending = true;
          return read.future;
        },
      );
      final button = find.text('Incolla token');
      final scroll = find
          .descendant(
            of: find.byKey(state.sheetScrollKey('map') as Key),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(button, -180, scrollable: scroll);
      await _tap(tester, button);
      expect(pending, isTrue);
      p.loadCampaign(b);
      state.modalitaMaster = true;
      read.complete(base64Decode(_artMap('A')));
      await tester.pump();
      p.cancelPendingSave();
      expect(state.localMapTokens, hasLength(1));
      expect(state.localMapTokens.single['name'], 'B-pg');
      expect(tester.takeException(), isNull);
    } finally {
      await closeFixture(tester, p);
    }
  });

  testWidgets(
    'A late acknowledgement cannot publish or clear the next room’s image',
    (tester) async {
      _art(tester);
      final (state, p) = await mountFight(tester);
      final old = _Transport()..delivery = Completer<bool>();
      final fresh = _Transport()..delivery = Completer<bool>();
      try {
        final a = _campaign(p, 'A'), b = _campaign(p, 'B');
        for (final item in [a, b]) {
          item['vttState']['scenes'][0]['imageDataBase64'] = _artMap(
            item['id'],
          );
        }
        Future<void> request(String id) async {
          p.receiveRealtime('vtt_scene_request', {
            'id': id,
            'requesterTag': 'Hero',
            'senderRole': 'player',
          });
          await tester.pump();
        }

        p.loadCampaign(a);
        state.modalitaMaster = true;
        state.realtimeService = old;
        await request('request-A');
        expect(old.scenes, ['A']);
        expect(state.vttPublishing, isTrue);
        p.loadCampaign(b);
        state.modalitaMaster = true;
        state.realtimeService = fresh;
        expect(state.vttPublishing, isFalse);
        await request('request-B');
        expect(fresh.scenes, ['B']);
        old.delivery!.complete(true);
        await tester.pump();
        expect(old.chunks, isEmpty);
        expect(state.vttPublishing, isTrue);
        fresh.delivery!.complete(true);
        await tester.pump();
        expect(fresh.chunks.join(), _artMap('B'));
        expect(state.vttPublishing, isFalse);
        expect(tester.takeException(), isNull);
      } finally {
        state.realtimeService = null;
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets('A → B → A invalidates an old grid editor while new edits work', (
    tester,
  ) async {
    _art(tester);
    final (state, p) = await mountFight(tester);
    try {
      final a = _campaign(p, 'A'), b = _campaign(p, 'B');
      p.loadCampaign(a);
      state.modalitaMaster = true;
      await openVttMap(tester, state);
      final grid = find.byTooltip('Griglia e scala');
      final toggle = find.byKey(const ValueKey('vtt-grid-visibility'));
      await _tap(tester, grid);
      await _tap(tester, toggle);
      p.loadCampaign(b);
      p.loadCampaign(a);
      state.modalitaMaster = true;
      await _tap(tester, find.text('Applica').last);
      expect(state.vttState.activeScene.showGrid, isFalse);
      await _tap(tester, grid);
      await _tap(tester, toggle);
      await _tap(tester, find.text('Applica').last);
      p.cancelPendingSave();
      expect(state.vttState.activeScene.showGrid, isTrue);
      expect(state.vttState.activeScene.gridType, 'hex');
      expect(state.vttState.activeScene.snapToGrid, isTrue);
      expect(tester.takeException(), isNull);
    } finally {
      await closeFixture(tester, p);
    }
  });

  testWidgets(
    'Maps from before VTT retain the movement lock and session choices',
    (tester) async {
      _art(tester);
      final (state, p) = await mountFight(tester);
      try {
        final a = _campaign(p, 'A'), b = _campaign(p, 'B')..remove('vttState');
        b.addAll({
          'mapTokenSize': '42',
          'mapFreeTokenMovement': '3',
          'mapPlayersCanManageOwnToken': false,
          'mapSaveSession': true,
          'mapSessionChoiceAsked': true,
          'mapImageDataBase64': _artMap('B'),
          'mapImageName': 'B.png',
          'localMapTokens': [
            {'id': 'beta', 'x': .19, 'y': .32},
          ],
        });
        void check() {
          expect(state.mapPlayersCanManageOwnToken, isFalse);
          expect(state.mapSaveSession, isTrue);
          expect(state.mapSessionChoiceAsked, isTrue);
          expect(state.mapTokenSizeController.text, '42');
          expect(state.mapFreeTokenMovementController.text, '3');
          expect(state.vttState.activeScene.imageDataBase64, _artMap('B'));
          expect(state.localMapTokens.single['id'], 'beta');
        }

        p.loadCampaign(a);
        p.loadCampaign(b);
        check();
        final savedB = p.campaignSnapshot();
        p.loadCampaign(a);
        p.loadCampaign(savedB);
        check();
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets(
    'An embedded image wins over a remembered inactive URL after a round trip',
    (tester) async {
      _art(tester);
      final (state, p) = await mountFight(tester);
      try {
        final a = _campaign(p, 'A'), b = _campaign(p, 'B');
        const url = 'https://example.invalid/board';
        p.loadCampaign(a);
        state.mapMode = 'image';
        state.mapUrlController.text = url;
        state.vttState.activeScene.imageDataBase64 = _artMap('A');
        final saved = p.campaignSnapshot();
        p.loadCampaign(b);
        p.loadCampaign(saved);
        expect(state.mapMode, 'image');
        expect(state.mapUrlController.text, url);
        expect(state.vttState.activeScene.imageDataBase64, _artMap('A'));
        final old = _campaign(p, 'C')..remove('vttState');
        old['mapUrl'] = url;
        p.loadCampaign(old);
        expect(state.mapMode, 'online');
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
}
