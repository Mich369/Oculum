import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:oculum/services/oculum_diary_memory.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'oculum_theme_effects_portrait_test.dart' show mountSheet;
import 'oculum_october27_resources_test.dart' show closeFixture;

void _stubArtwork(WidgetTester tester) {
  // This fixture only checks interaction. The artwork lives in the asset bundle.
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
      if (key == "AssetManifest.bin") {
        return const StandardMessageCodec().encodeMessage(<String, dynamic>{});
      }
      if (key.endsWith('.png')) return ByteData.sublistView(png);
      return null;
    },
  );
}

Future<void> _waitFor(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 70 && !ready(); i++) {
    await tester.runAsync(
      () async => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 25));
  }
}

/// A connected authoritative Master transport with an in-memory outbox.
/// Production sender paths run; no live room, HTTP or database is used.
class _ConnectedMaster extends OculumRealtimeService {
  _ConnectedMaster()
    : super(
        roomId: 'private-recipients-fixture',
        playerName: 'Master',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = 'master';
  }
  @override
  bool get isConnected => true;
  final deliveries = <List<String>>[];
  final edits = <Map<String, dynamic>>[];
  @override
  Future<bool> sendSharedSheetConfirmed({
    required Map<String, dynamic> sheet,
    required String campaignId,
    required String campaignName,
    required String sheetId,
    required String sheetName,
    required String ownerTag,
    required String senderRole,
    required String targetAudience,
    required bool fromMaster,
    required bool masterParty,
    List<String> targetTags = const [],
    List<String> allowClearFields = const [],
    String deliveryId = '',
  }) async {
    deliveries.add(List.of(targetTags));
    if (senderRole == 'sheetEdit') edits.add(sheet);
    return true;
  }
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await Scrollable.ensureVisible(tester.element(target), alignment: .5);
  await tester.pump();
  expect(target.hitTestable(), findsOneWidget);
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

const wolf = 'WolfOcu:3690AA01';
const bear = 'BearOcu:3690AA02';
const lynx = 'LynxOcu:3690AA03';
const fox = 'FoxOcu:3690AA04';

Map<String, dynamic> _sheet(String tag) => {
  'id': tag,
  'sheetTag': tag,
  'nome': tag.split('Ocu').first,
  'inventario': <dynamic>[],
  'skills': <dynamic>[],
  'titoli': <dynamic>[],
  'arti': <dynamic>[],
};

Future<(dynamic, OculumPerformanceProbe)> _setup(
  WidgetTester tester, {
  bool single = false,
}) async {
  _stubArtwork(tester);
  final state = await mountSheet(tester, const Size(390, 844));
  await _waitFor(tester, () => state.campagneOculum.isNotEmpty as bool);
  expect(state.campagneOculum, isNotEmpty);
  final p = OculumPerformanceProbe(state);
  p.ensureSheetTags();
  p.cancelPendingSave();
  state.datiCaricati = false;
  expect(state.schedePersonaggio, hasLength(1));
  if (!single) {
    state.schedePersonaggio.add(_sheet(wolf));
    state.schedePersonaggio.add(_sheet(bear));
  }
  return (state, p);
}

Finder _recipient(String tag) => find.byKey(ValueKey('content-target-$tag'));
Finder get _all => find.byKey(const ValueKey('content-toggle-all'));
Finder get _send => find.byKey(const ValueKey('content-send'));
VoidCallback? _submit(WidgetTester tester) =>
    tester.widget<ButtonStyleButton>(_send).onPressed;
bool _checked(WidgetTester tester, String tag) =>
    tester.widget<CheckboxListTile>(_recipient(tag)).value!;

Future<void> _frame(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pump();
}

void main() {
  for (final section in ['skills', 'inventario', 'titoli', 'arti']) {
    testWidgets(
      '$section · nessuna preselezione, toggle reversibile, invio mirato su telefono',
      (tester) async {
        final (state, p) = await _setup(tester);
        const data = {'nome': 'Aurora'};
        Future<void> open() => switch (section) {
          'skills' => p.copySkill(CharacterSkill.fromJson(data)),
          'inventario' => p.copyItem(InventoryItem.fromJson(data)),
          'titoli' => p.copyTitle(OculumTitle.fromJson(data)),
          _ => p.copyArt(CharacterArt.fromJson(data)),
        };
        final owner = p.ownerTag();
        final first = open();
        await _frame(tester);
        expect(find.text('Seleziona tutti'), findsOneWidget);
        expect(_submit(tester), isNull);
        for (final tag in [owner, wolf, bear]) {
          expect(_checked(tester, tag), isFalse);
        }
        await _tap(tester, _all);
        expect(find.text('Deseleziona tutti'), findsOneWidget);
        expect(_submit(tester), isNotNull);
        for (final tag in [owner, wolf, bear]) {
          expect(_checked(tester, tag), isTrue);
        }
        await _tap(tester, _recipient(owner));
        expect(find.text('Seleziona tutti'), findsOneWidget);
        await _tap(tester, _recipient(owner));
        expect(find.text('Deseleziona tutti'), findsOneWidget);
        await _tap(tester, _all);
        expect(_submit(tester), isNull);
        await _tap(tester, _recipient(bear));
        await _tap(tester, find.text('Annulla').last);
        await first;
        final second = open();
        await _frame(tester);
        expect(_submit(tester), isNull);
        expect(_checked(tester, bear), isFalse);
        await _tap(tester, _recipient(wolf));
        await _tap(tester, _send);
        await second;
        expect(state.schedePersonaggio[1][section], hasLength(1));
        expect(state.schedePersonaggio[1][section].single['nome'], 'Aurora');
        expect(state.schedePersonaggio[2][section], isEmpty);
        expect(tester.takeException(), isNull);
        await closeFixture(tester, p);
      },
    );
  }

  testWidgets('scheda unica · richiede sempre una scelta esplicita', (
    tester,
  ) async {
    final (state, p) = await _setup(tester, single: true);
    final original = state.skills.length as int;
    final dialog = p.copySkill(CharacterSkill.fromJson({'nome': 'Faro'}));
    await _frame(tester);
    expect(_submit(tester), isNull);
    await _tap(tester, _recipient(p.ownerTag()));
    expect(find.text('Deseleziona tutti'), findsOneWidget);
    await _tap(tester, _send);
    await dialog;
    expect(state.skills.length, original + 1);
    expect(state.skills.last.nome, 'Faro');
    await closeFixture(tester, p);
  });

  testWidgets('riordino e arrivi live non spostano o estendono una scelta', (
    tester,
  ) async {
    final (state, p) = await _setup(tester);
    final sheets = state.schedePersonaggio as List<Map<String, dynamic>>;
    final dialog = p.copySkill(CharacterSkill.fromJson({'nome': 'Faro'}));
    await _frame(tester);
    await _tap(tester, _all);
    sheets.insert(1, _sheet(lynx));
    await _frame(tester);
    expect(_checked(tester, lynx), isFalse);
    expect(find.text('Seleziona tutti'), findsOneWidget);
    await _tap(tester, _all);
    await _tap(tester, _all);
    await _tap(tester, _recipient(wolf));
    final submit = _submit(tester)!;
    sheets.add(sheets.removeAt(2));
    submit();
    await _frame(tester);
    await dialog;
    expect(sheets.last['sheetTag'], wolf);
    expect(sheets.last['skills'], hasLength(1));
    expect(sheets[2]['skills'], isEmpty);
    expect(sheets[1]['skills'], isEmpty);
    await closeFixture(tester, p);
  });

  testWidgets(
    'revoca prima del tocco o tra due frame impedisce invii parziali e riassegnazioni',
    (tester) async {
      final (state, p) = await _setup(tester);
      final sheets = state.schedePersonaggio as List<Map<String, dynamic>>;
      final dialog = p.copySkill(CharacterSkill.fromJson({'nome': 'Faro'}));
      await _frame(tester);
      await _tap(tester, _recipient(wolf));
      await _tap(tester, _recipient(bear));
      final submit = _submit(tester)!;
      sheets[1] = _sheet(fox);
      submit();
      await _frame(tester);
      expect(sheets[1]['skills'], isEmpty);
      expect(sheets[2]['skills'], isEmpty);
      expect(_checked(tester, fox), isFalse);
      expect(_checked(tester, bear), isTrue);
      sheets[2]['realtimeReadOnlyByMaster'] = true;
      await _frame(tester);
      expect(_recipient(bear), findsNothing);
      expect(_submit(tester), isNull);
      sheets[2].remove('realtimeReadOnlyByMaster');
      await _frame(tester);
      expect(_checked(tester, bear), isFalse);
      sheets.first['realtimeRestrictedByMaster'] = true;
      await _frame(tester);
      await dialog;
      expect(_send, findsNothing);
      await closeFixture(tester, p);
    },
  );

  testWidgets('donazione singola · una revoca non consuma l’oggetto', (
    tester,
  ) async {
    final (state, p) = await _setup(tester);
    final item = InventoryItem.fromJson({'nome': 'Erba', 'quantita': 3});
    state.inventario.add(item);
    final dialog = p.donateItem(item);
    await _frame(tester);
    expect(_all, findsNothing);
    expect(_submit(tester), isNull);
    await _tap(tester, _recipient(wolf));
    await _tap(tester, _recipient(bear));
    expect(_checked(tester, wolf), isFalse);
    final submit = _submit(tester)!;
    state.schedePersonaggio[2]['realtimeRestrictedByMaster'] = true;
    submit();
    await _frame(tester);
    expect(_submit(tester), isNull);
    expect(item.quantita, 3);
    await _tap(tester, _recipient(wolf));
    await _tap(tester, _send);
    await dialog;
    expect(item.quantita, 2);
    expect(state.schedePersonaggio[1]['inventario'].single['quantita'], 1);
    expect(state.schedePersonaggio[2]['inventario'], isEmpty);
    await closeFixture(tester, p);
  });

  testWidgets(
    'scheda condivisa · un cambio di ruolo rende inerte il tasto visibile',
    (tester) async {
      final (state, p) = await _setup(tester);
      final transport = _ConnectedMaster();
      state.modalitaMaster = true;
      state.realtimeService = transport;
      final destination = state.schedePersonaggio[1] as Map<String, dynamic>;
      destination.addAll({
        'realtimeSharedSheet': true,
        'realtimeOwnerTag': wolf,
        'realtimeSourceSheetTag': wolf,
        'realtimeSourceKey': 'remote:$wolf',
      });
      final dialog = p.copySkill(CharacterSkill.fromJson({'nome': 'Faro'}));
      await _frame(tester);
      await _tap(tester, _all);
      final submit = _submit(tester)!;
      transport.authenticatedRole = 'player';
      submit();
      await _frame(tester);
      await dialog;
      expect(destination['skills'], isEmpty);
      expect(destination['realtimeDirtyLocal'], isNot(true));
      expect(transport.deliveries, isEmpty);
      final second = p.copySkill(CharacterSkill.fromJson({'nome': 'Faro'}));
      await _frame(tester);
      expect(find.text('2. Wolf'), findsNothing);
      expect(_checked(tester, bear), isFalse);
      await _tap(tester, find.text('Annulla').last);
      await second;
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Master · la modifica salvata arriva solo al proprietario scelto',
    (tester) async {
      final (state, p) = await _setup(tester);
      final transport = _ConnectedMaster();
      state.modalitaMaster = true;
      state.realtimeService = transport;
      final sheets = state.schedePersonaggio as List<Map<String, dynamic>>;
      for (final sheet in sheets) {
        sheet['inMasterParty'] = false;
      }
      for (final sheet in sheets.skip(1)) {
        final tag = sheet['sheetTag'] as String;
        state.realtimeSharedSheets.add(<String, dynamic>{
          'key': 'remote:$tag',
          'sheet': _sheet(tag),
        });
        sheet.addAll({
          'realtimeSharedSheet': true,
          'realtimeOwnerTag': tag,
          'realtimeSourceSheetTag': tag,
          'realtimeSourceKey': 'remote:$tag',
        });
      }
      sheets.last['realtimeDirtyLocal'] = true;
      sheets.last['inventario'] = [
        {'nome': 'Modifica in attesa'},
      ];
      final dialog = p.copySkill(CharacterSkill.fromJson({'nome': 'Faro'}));
      await _frame(tester);
      final revision = state.salvataggioRevisione as int;
      expect(_submit(tester), isNull);
      await _tap(tester, find.text('2. Wolf'));
      // Exercise the real durable save against the fixture's temporary path.
      state.datiCaricati = true;
      await _tap(tester, _send);
      await _waitFor(tester, () => transport.edits.isNotEmpty);
      expect(state.salvataggioRevisione, greaterThan(revision));
      expect(transport.deliveries, [
        [wolf],
      ]);
      expect(transport.edits.single['skills'].single['nome'], 'Faro');
      expect(sheets[2]['skills'], isEmpty);
      expect(sheets[2]['realtimeDirtyLocal'], true);
      await _waitFor(
        tester,
        () => (state.salvataggioRevisione as int) > revision + 1,
      );
      await dialog;
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Occhio Caduto · copia locale solo ai selezionati, nessuna evocazione',
    (tester) async {
      final (state, p) = await _setup(tester);
      final eye = <String, dynamic>{
        'id': 'eye-test',
        'ownerSheetId': p.ownerTag(),
        'name': 'Ala',
        'sheetData': _sheet(fox),
        'bond': 310,
        'rebirthsUsed': 1,
        'active': true,
      };
      state.occhiCaduti.add(eye);
      final dialog = p.copyEye(eye);
      await _frame(tester);
      expect(_submit(tester), isNull);
      await _tap(tester, _all);
      expect(find.text('Deseleziona tutti'), findsOneWidget);
      await _tap(tester, _all);
      expect(_submit(tester), isNull);
      await _tap(tester, _recipient(wolf));
      await _tap(tester, _send);
      await dialog;
      expect(state.occhiCaduti, hasLength(2));
      expect(state.occhiCaduti.last['ownerSheetId'], wolf);
      expect(state.occhiCaduti.last['active'], false);
      expect(state.occhiCaduti.last['rebirthsUsed'], 1);
      expect(eye['active'], true);
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Occhio Caduto · invio simulato, blocco e nuovo amico durante il dialogo',
    (tester) async {
      final (state, p) = await _setup(tester, single: true);
      final transport = _ConnectedMaster();
      state.realtimeService = transport;
      final eye = <String, dynamic>{
        'id': 'eye-test',
        'ownerSheetId': p.ownerTag(),
        'name': 'Ala',
        'sheetData': _sheet(fox),
        'bond': 310,
        'rebirthsUsed': 1,
        'active': true,
      };
      state.occhiCaduti.add(eye);
      state.amiciOculum.add(<String, dynamic>{'tag': wolf});
      state.amiciOculum.add(<String, dynamic>{'tag': bear});
      state.amiciOculum.add(<String, dynamic>{'tag': fox});
      state.schedePersonaggio.first['realtimeRevokedAccessTags'] = [fox];
      final dialog = p.shareEye(eye);
      await _frame(tester);
      expect(transport.deliveries, isEmpty);
      expect(_recipient(fox), findsNothing);
      expect(_submit(tester), isNull);
      await _tap(tester, _all);
      expect(find.text('Deseleziona tutti'), findsOneWidget);
      state.amiciOculum.add(<String, dynamic>{'tag': lynx});
      await _frame(tester);
      expect(_checked(tester, lynx), isFalse);
      final submit = _submit(tester)!;
      state.blockedOculumFriends.add(<String, dynamic>{'tag': wolf});
      submit();
      await _frame(tester);
      expect(transport.deliveries, isEmpty);
      expect(_recipient(wolf), findsNothing);
      expect(_checked(tester, bear), isTrue);
      await _tap(tester, _send);
      expect(await dialog, isTrue);
      expect(transport.deliveries, [
        [bear],
      ]);
      expect(state.occhiCaduti, hasLength(1));
      expect(eye['active'], true);
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Diario · party aggiornato, campi separati e annullamento su perdita del ruolo',
    (tester) async {
      final (state, p) = await _setup(tester, single: true);
      final transport = _ConnectedMaster();
      state.realtimeService = transport;
      for (final tag in [wolf, bear]) {
        state.realtimeUsers.add(<String, dynamic>{
          'activeSheetTag': tag,
          'playerName': tag,
          'role': 'player',
        });
      }
      final dialog = p.shareDiaryCorrection(
        const DiaryEntity('d1', 'Mascotte', 'npc'),
      );
      await _frame(tester);
      expect(_submit(tester), isNull);
      await _tap(tester, _all);
      expect(find.text('Deseleziona tutti'), findsOneWidget);
      expect(_checked(tester, wolf.toUpperCase()), isTrue);
      await _tap(tester, _all);
      expect(_submit(tester), isNull);
      await _tap(tester, _recipient(wolf.toUpperCase()));
      state.realtimeUsers.removeAt(0);
      await _frame(tester);
      expect(_submit(tester), isNull);
      await _tap(tester, _all);
      expect(_submit(tester), isNotNull);
      final submit = _submit(tester)!;
      transport.authenticatedRole = 'coMaster';
      submit();
      await _frame(tester);
      await dialog;
      expect(state.diaryKnowledgeSync.outbox, isEmpty);
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );
}
