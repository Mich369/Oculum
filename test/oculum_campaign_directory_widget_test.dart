import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oculum/services/oculum_campaign_directory.dart';
import 'package:oculum/services/oculum_campaign_directory_ui.dart';
import 'package:oculum/services/oculum_cloud_save_service.dart';

final _refresh = find.byKey(const ValueKey('campaign-directory-refresh'));

OculumCloudSaveSummary _backup(String id) => OculumCloudSaveSummary.fromJson({
  'id': id,
  'updated_at': '2026-11-01T19:00:00Z',
  'device_origin': 'android',
});

Future<void> _openRecoveryPicker(
  WidgetTester tester,
  ValueNotifier<bool> account,
  Future<List<OculumCloudSaveSummary>> Function(int) load,
  void Function(String?) selected,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => selected(
              await showOculumCampaignRecoveryCopyDialog(
                context: context,
                accountChanges: account,
                stillAuthorized: () => account.value,
                load: load,
                campaignName: 'Foresta lunare',
                english: false,
              ),
            ),
            child: const Text('Apri copie'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Apri copie'));
  await tester.pump();
}

OculumSharedCampaign _share({
  String ownerName = 'Master Ombra',
  String roomCode = 'approved-code',
}) => OculumSharedCampaign(
  roomId: 'room-stable-id',
  roomCode: roomCode,
  ownerId: 'master-stable-id',
  ownerName: ownerName,
  campaignId: 'shared-stable-id',
  campaignName: 'Foresta lunare',
);

Future<void> _mount(
  WidgetTester tester,
  ValueNotifier<String?> account,
  Future<OculumCampaignDirectory> Function(String) load, {
  Future<bool> Function(String)? publishOwn,
  Future<void> Function(String)? linkLocal,
  Future<void> Function(String, OculumSharedCampaign)? openShared,
  Future<void> Function(String, OculumOtherDeviceCampaign)? openOwn,
}) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            const Text('Campagna locale sempre disponibile'),
            OculumCampaignDirectoryPanel(
              accountChanges: account,
              currentAccountId: () => account.value,
              load: load,
              publishOwn: publishOwn,
              linkLocal: linkLocal,
              openOwn: openOwn ?? (_, _) async {},
              openShared: openShared ?? (_, _) async {},
              english: false,
              accent: Colors.deepOrange,
            ),
          ],
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('campaign recovery can select a backup beyond the first page', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 520));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final account = ValueNotifier(true);
    final offsets = <int>[];
    String? selected;
    const pageSize = OculumCloudSaveService.folderPageSize;
    await _openRecoveryPicker(tester, account, (offset) async {
      offsets.add(offset);
      return offset == 0
          ? [for (var i = 0; i < pageSize; i++) _backup('backup-$i')]
          : [_backup('older-backup')];
    }, (id) => selected = id);
    await tester.pumpAndSettle();
    expect(offsets, [0]);
    final more = find.text('Carica altre copie');
    await tester.ensureVisible(more);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(offsets, [0, pageSize]);
    expect(more, findsNothing);
    final older = find.byKey(const ValueKey('older-backup'));
    await tester.ensureVisible(older);
    await tester.tap(older);
    await tester.pumpAndSettle();
    expect(selected, 'older-backup');
  });

  testWidgets(
    'campaign recovery stays closed to a session that left and returned',
    (tester) async {
      final account = ValueNotifier(true);
      final page = Completer<List<OculumCloudSaveSummary>>();
      await _openRecoveryPicker(tester, account, (_) => page.future, (
        selected,
      ) {
        expect(selected, isNull);
      });
      account.value = false;
      account.value = true;
      page.complete([_backup('previous-session-copy')]);
      await tester.pumpAndSettle();
      expect(find.textContaining('L’account è cambiato'), findsOneWidget);
      expect(find.byKey(const ValueKey('previous-session-copy')), findsNothing);
    },
  );

  testWidgets(
    'refresh waits for name sync and a failed sync leaves shared access visible',
    (tester) async {
      final account = ValueNotifier<String?>('owner');
      var publication = Completer<bool>();
      var reads = 0;
      await _mount(tester, account, (_) async {
        reads++;
        return OculumCampaignDirectory(shared: [_share()]);
      }, publishOwn: (_) => publication.future);
      expect(reads, 0);
      publication.complete(false);
      await tester.pumpAndSettle();
      expect(reads, 1);
      expect(
        find.textContaining('non sono stati sincronizzati'),
        findsOneWidget,
      );
      expect(find.text('Master Ombra'), findsOneWidget);
      expect(
        find.textContaining('Elenco online non disponibile'),
        findsNothing,
      );
      publication = Completer<bool>();
      await tester.tap(_refresh);
      await tester.pump();
      expect(reads, 1);
      publication.complete(true);
      await tester.pumpAndSettle();
      expect(reads, 2);
      expect(find.textContaining('non sono stati sincronizzati'), findsNothing);
    },
  );

  testWidgets(
    'private local linking is available without a share room and is opt-in per campaign',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 520));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final account = ValueNotifier<String?>('owner');
      final navigator = GlobalKey<NavigatorState>();
      Set<String>? result;
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: Scaffold(
            body: SingleChildScrollView(
              child: OculumCampaignDirectoryPanel(
                accountChanges: account,
                currentAccountId: () => account.value,
                load: (_) async => const OculumCampaignDirectory(),
                linkLocal: (_) async {
                  result = await showOculumLocalCampaignLinkDialog(
                    context: navigator.currentContext!,
                    english: false,
                    campaigns: {
                      'legacy-a': 'Postea',
                      'legacy-b': 'Master Luna',
                      'local-c': 'Master Rame',
                      for (var index = 0; index < 12; index++)
                        'extra-$index': 'Altra campagna $index',
                    },
                  );
                },
                openOwn: (_, _) async {},
                openShared: (_, _) async {},
                english: false,
                accent: Colors.deepOrange,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final link = find.text('Collega campagne al tuo account');
      expect(find.text('Condividi campagna della stanza'), findsNothing);
      await tester.tap(find.text('Altri dispositivi'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Sul dispositivo dove si trova'),
        findsOneWidget,
      );
      await tester.tap(link);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final confirm = find.widgetWithText(FilledButton, 'Collega');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.ensureVisible(find.text('Postea'));
      await tester.tap(find.text('Postea'));
      await tester.ensureVisible(find.text('Master Rame'));
      await tester.tap(find.text('Master Rame'));
      await tester.pump();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(result, {'legacy-a', 'local-c'});
      await tester.tap(link);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.tap(find.text('Annulla'));
      await tester.pumpAndSettle();
      expect(result, isNull);
    },
  );

  testWidgets(
    'switching accounts during publication skips stale directory reads',
    (tester) async {
      final account = ValueNotifier<String?>('old');
      final oldPublication = Completer<bool>();
      final reads = <String>[];
      await _mount(
        tester,
        account,
        (id) async {
          reads.add(id);
          return const OculumCampaignDirectory();
        },
        publishOwn: (id) =>
            id == 'old' ? oldPublication.future : Future.value(true),
      );
      account.value = 'current';
      await tester.pumpAndSettle();
      oldPublication.complete(false);
      await tester.pumpAndSettle();
      expect(reads, ['current']);
      expect(find.textContaining('non sono stati sincronizzati'), findsNothing);
    },
  );

  testWidgets('guest has no access and sends no directory request', (
    tester,
  ) async {
    final account = ValueNotifier<String?>(null);
    var calls = 0;
    await _mount(tester, account, (_) async {
      calls++;
      return OculumCampaignDirectory(shared: [_share()]);
    }, linkLocal: (_) async => fail('guest cannot link local campaigns'));
    expect(calls, 0);
    expect(find.text('Master Ombra'), findsNothing);
    expect(find.text('Campagna locale sempre disponibile'), findsOneWidget);
    expect(find.textContaining('Accedi per vedere'), findsOneWidget);
    expect(find.text('Collega campagne al tuo account'), findsNothing);
  });

  testWidgets(
    'device folder and Master folders have stable keys and updated names',
    (tester) async {
      final account = ValueNotifier<String?>('owner');
      var name = 'Master Ombra';
      const device = OculumOtherDeviceCampaign(
        deviceId: 'a-device',
        campaignId: 'my-campaign',
        campaignName: 'Campagna del telefono',
        platform: 'android',
      );
      await _mount(
        tester,
        account,
        (_) async => OculumCampaignDirectory(
          otherDevices: [device],
          shared: [_share(ownerName: name)],
        ),
      );
      await tester.pumpAndSettle();
      final devices = tester.getTopLeft(find.text('Altri dispositivi')).dy;
      final shared = tester.getTopLeft(find.text('Master Ombra')).dy;
      expect(devices, lessThan(shared));
      await tester.tap(find.text('Altri dispositivi'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey(('a-device', 'my-campaign'))),
        findsOneWidget,
      );
      expect(find.text('Android'), findsOneWidget);
      name = 'Master Rame';
      await tester.tap(_refresh);
      await tester.pumpAndSettle();
      expect(find.text('Master Ombra'), findsNothing);
      expect(find.text('Master Rame'), findsOneWidget);
      expect(
        find.byKey(
          const PageStorageKey((
            'campaign-master',
            'owner',
            'master-stable-id',
          )),
        ),
        findsOneWidget,
      );
      expect(find.text('approved-code'), findsNothing);
    },
  );

  testWidgets('refresh removes access that has been revoked', (tester) async {
    final account = ValueNotifier<String?>('guest-with-access');
    var active = true;
    await _mount(
      tester,
      account,
      (_) async => OculumCampaignDirectory(shared: active ? [_share()] : []),
    );
    await tester.pumpAndSettle();
    expect(find.text('Master Ombra'), findsOneWidget);
    active = false;
    await tester.tap(_refresh);
    await tester.pumpAndSettle();
    expect(find.text('Master Ombra'), findsNothing);
    expect(find.text('Nessuna campagna condivisa con te.'), findsOneWidget);
  });

  testWidgets('opening a stale shared entry only uses a fresh grant', (
    tester,
  ) async {
    final account = ValueNotifier<String?>('access');
    var result = OculumCampaignDirectory(shared: [_share()]);
    final opened = <String>[];
    await _mount(
      tester,
      account,
      (_) async => result,
      openShared: (id, row) async => opened.add('$id:${row.roomCode}'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Master Ombra'));
    await tester.pumpAndSettle();
    result = OculumCampaignDirectory(shared: [_share(roomCode: 'fresh-code')]);
    await tester.tap(find.text('Foresta lunare'));
    await tester.pumpAndSettle();
    expect(opened, ['access:fresh-code']);
    result = const OculumCampaignDirectory();
    await tester.tap(find.text('Foresta lunare'));
    await tester.pumpAndSettle();
    expect(opened, ['access:fresh-code']);
    expect(
      find.text('La campagna non è più condivisa con te.'),
      findsOneWidget,
    );
  });

  testWidgets('changing accounts clears directory and rejects late responses', (
    tester,
  ) async {
    final account = ValueNotifier<String?>('first');
    final first = Completer<OculumCampaignDirectory>();
    final second = Completer<OculumCampaignDirectory>();
    await _mount(
      tester,
      account,
      (id) => id == 'first' ? first.future : second.future,
    );
    account.value = 'second';
    await tester.pump();
    second.complete(
      OculumCampaignDirectory(shared: [_share(ownerName: 'Secondo Master')]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Secondo Master'), findsOneWidget);
    first.complete(
      OculumCampaignDirectory(
        shared: [_share(ownerName: 'Nome privato primo account')],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Secondo Master'), findsOneWidget);
    expect(find.text('Nome privato primo account'), findsNothing);
    account.value = null;
    await tester.pumpAndSettle();
    expect(find.text('Secondo Master'), findsNothing);
    expect(find.text('Campagna locale sempre disponibile'), findsOneWidget);
  });
}
