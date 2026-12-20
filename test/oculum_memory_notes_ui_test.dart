import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:oculum/main.dart';
import 'package:oculum/pages/oculum_memory_notes_page.dart';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'package:oculum/services/oculum_memory_notes.dart';
import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_theme_effects_portrait_test.dart' show mountSheet;

class _MemorySession extends OculumRealtimeService {
  _MemorySession()
    : super(
        roomId: 'memory-fixture',
        playerName: 'Mira',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      );
  int refreshes = 0;
  @override
  bool get isConnected => true;
  @override
  String get authenticatedUserId => 'owner-1';
  @override
  Future<void> refreshPresence() async {
    refreshes++;
  }
}

void _installSyntheticArt(WidgetTester tester) {
  // Interaction test only. Use synthetic art in the isolated app fixture.
  final png = img.encodePng(img.Image(width: 2, height: 2));
  tester.binding.defaultBinaryMessenger.setMockMessageHandler(
    'flutter/assets',
    (message) async {
      final key = utf8.decode(
        message!.buffer.asUint8List(
          message.offsetInBytes,
          message.lengthInBytes,
        ),
      );
      if (key == 'AssetManifest.bin') {
        return const StandardMessageCodec().encodeMessage(<String, dynamic>{});
      }
      if (key.endsWith('.png')) return ByteData.sublistView(png);
      return null;
    },
  );
}

Future<void> _waitFor(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 180 && !done(); i++) {
    await tester.runAsync(
      () async => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 25));
  }
}

void main() {
  testWidgets('open from the diary and persist a local memory with its sheet', (
    tester,
  ) async {
    _installSyntheticArt(tester);
    final dynamic state = await mountSheet(tester, const Size(1440, 1000));
    final probe = OculumPerformanceProbe(state);
    try {
      await _waitFor(tester, () => state.campagneOculum.isNotEmpty as bool);
      final String campaign = state.activeCampaignId;
      expect(campaign, isNotEmpty);
      final tag = probe.ownerTag();
      final before = jsonEncode(state.memoryInspiration.toJson());
      state.updateOculumHomeUi(() {
        state.paginaCorrente = 5;
        state.referenceStoryTab = 'links';
        state.modalitaMaster = false;
      });
      Future<void> paint() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
      }

      await paint();
      final button = find.text('Occhi dei Ricordi').first;
      await tester.ensureVisible(button);
      await tester.pump();
      await tester.tap(button);
      await paint();
      await tester.tap(find.byTooltip('Aggiungi ricordo'));
      await paint();
      const text = 'Il cerchio si apre al tramonto.';
      await tester.enterText(find.byType(TextFormField), text);
      await paint();
      await tester.runAsync(() async {
        await tester.tap(find.text('Salva'));
        await Future<void>.delayed(const Duration(milliseconds: 350));
      });
      await paint();
      await _waitFor(
        tester,
        () =>
            (state.ultimoRawSalvataggioConfermato as String?)?.contains(text) ==
            true,
      );
      final data = jsonDecode(state.ultimoRawSalvataggioConfermato as String);
      final saved = (data['campaigns'] as List).singleWhere(
        (c) => c['id'] == campaign,
      );
      final owner = (saved['schedePersonaggio'] as List).singleWhere(
        (s) => s['sheetTag'] == tag,
      );
      expect(readEyeNotes(owner, campaign).single.text, text);
      expect(readEyeNotes(owner, 'other'), isEmpty);
      expect(jsonEncode(state.memoryInspiration.toJson()), before);
      final remote = oculumRealtimeMergeSheetPatch(
        Map<String, dynamic>.from(owner),
        {'eyeMemoryNotes': [], 'alchemyPetOwnerTag': 'not-me'},
      );
      expect(readEyeNotes(remote, campaign).single.text, text);
      expect(remote['alchemyPetOwnerTag'], isNull);
      await _waitFor(tester, () => find.text(text).evaluate().isNotEmpty);
      expect(
        find.text(text),
        findsOneWidget,
        reason: tester
            .widgetList<Text>(find.byType(Text))
            .map((w) => w.data)
            .join(' / '),
      );
    } finally {
      await closeFixture(tester, probe);
    }
  });
  testWidgets(
    'only the authenticated Master can delegate and a live revocation locks the editor',
    (tester) async {
      _installSyntheticArt(tester);
      final dynamic state = await mountSheet(tester, const Size(1440, 1000));
      final probe = OculumPerformanceProbe(state);
      final service = _MemorySession();
      Future<void> paint() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
      }

      try {
        await _waitFor(tester, () => state.campagneOculum.isNotEmpty as bool);
        final tag = probe.ownerTag();
        final campaign = state.activeCampaignId as String;
        expect(campaign, isNotEmpty);
        final master = <String, dynamic>{
          'userId': 'owner-1',
          'role': 'master',
          'campaignId': campaign,
          'sessionId': service.roomSessionId,
          'playerName': 'Master',
          'localSheetTags': [tag.toUpperCase()],
        };
        final assistant = <String, dynamic>{
          'userId': 'owner-2',
          'role': 'coMaster',
          'campaignId': campaign,
          'sessionId': 'guest',
          'playerName': 'Mira',
        };
        service.authenticatedRole = 'master';
        state.updateOculumHomeUi(() {
          state.realtimeService = service;
          state.realtimeUsers = <Map<String, dynamic>>[master, assistant];
          state.paginaCorrente = 11;
          state.settingsCategory = 'session';
          state.modalitaMaster = true;
        });
        await paint();
        final toggle = find.text('Occhi dei Ricordi · Mira');
        expect(toggle, findsOneWidget);
        await tester.ensureVisible(toggle);
        await paint();
        final tile = find.ancestor(
          of: toggle,
          matching: find.byType(SwitchListTile),
        );
        expect(tester.widget<SwitchListTile>(tile).value, isFalse);
        await tester.tap(toggle);
        await paint();
        expect(tester.widget<SwitchListTile>(tile).value, isTrue);
        expect(service.refreshes, 1);

        // Change role without clearing the stale local Master switch.
        service.authenticatedRole = 'coMaster';
        master['role'] = 'coMaster';
        assistant['role'] = 'master';
        state.updateOculumHomeUi(() {});
        await paint();
        expect(toggle, findsNothing);
        state.updateOculumHomeUi(() {
          state.paginaCorrente = 5;
          state.referenceStoryTab = 'links';
        });
        await paint();
        final campaignButton = find.text('Costellazione della campagna');
        expect(campaignButton, findsNothing);
        state.updateOculumHomeUi(() {
          assistant['memoryEditors'] = [service.roomSessionId];
        });
        await paint();
        expect(campaignButton, findsOneWidget);

        final button = find.text('Occhi dei Ricordi').first;
        await tester.ensureVisible(button);
        await paint();
        await tester.tap(button);
        await paint();
        final page = tester.widget<OculumMemoryNotesPage>(
          find.byType(OculumMemoryNotesPage),
        );
        expect(page.readBook()!.writable, contains(tag));
        await tester.tap(find.byTooltip('Aggiungi ricordo'));
        await paint();
        await tester.enterText(find.byType(TextFormField), 'Bozza privata');
        await paint();
        assistant.remove('memoryEditors');
        state.diaryKnowledgeRevision.value++;
        await paint();
        expect(find.text('La scheda non è più modificabile.'), findsOneWidget);
        expect(page.readBook(), isNull);
        final old = (
          campaign: campaign,
          tag: tag,
          id: 'note:delayed',
          revision: 0,
          text: '',
        );
        expect(await page.save(old, 'Bozza privata'), isFalse);
        expect(
          readEyeNotes(state.schedePersonaggio[state.schedaCorrente], campaign),
          isEmpty,
        );
      } finally {
        state.realtimeService = null;
        await service.dispose();
        await closeFixture(tester, probe);
      }
    },
  );
}
