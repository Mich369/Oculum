import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/pages/oculum_lite_coop_page.dart';
import 'package:oculum_rl/pages/oculum_lite_page.dart';
import 'package:oculum_rl/services/oculum_lite_saves.dart';
import 'package:oculum_rl/widgets/oculum_lite_appearance.dart';
import 'package:oculum_rl/widgets/oculum_rl_run_report.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _IsolatedPaths extends PathProviderPlatform {
  @override
  Future<String?> getApplicationSupportPath() async =>
      throw MissingPluginException();
}

LiteRun _world({int players = 1}) => LiteRun(
  seed: 251,
  hero: LiteHero.scostubandito,
  weapon: LiteWeapon.fucileScostubandito,
  difficulty: LiteDifficulty.medio,
  biome: LiteBiome.campo,
  playerCount: players,
);

void main() {
  String? clipboard;
  bool denyClipboard = false;
  setUp(() {
    final paths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _IsolatedPaths();
    addTearDown(() => PathProviderPlatform.instance = paths);
    clipboard = null;
    denyClipboard = false;
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        if (denyClipboard) throw PlatformException(code: 'clipboard-denied');
        clipboard = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
  });

  testWidgets('copies the Bandit run from the loaded slot and pause menu', (
    tester,
  ) async {
    final run = _world()..position = const Point(8, 11);
    SharedPreferences.setMockInitialValues({
      oculumLiteSaveSlotKey(0): OculumLiteSaveSlot(
        run: run,
        name: 'nome-privato-di-prova',
        appearance: oculumLiteDefaultAppearance(run.hero),
        attempt: 1,
        startingWeapon: run.weapon,
        startingBiome: run.biome,
      ).encode(),
    });
    await tester.pumpWidget(
      const MaterialApp(home: OculumLitePage(suspendUpdates: true)),
    );
    await tester.pumpAndSettle();
    final resume = find.text('Continua');
    await tester.ensureVisible(resume);
    await tester.tap(resume);
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byTooltip('Impostazioni · Esc'));
    await tester.pumpAndSettle();
    final copy = find.text('Copia dati partita');
    await tester.ensureVisible(copy);
    await tester.tap(copy);
    await tester.pump();
    expect(clipboard, contains('Seed: 251'));
    expect(clipboard, contains('Piano: 0'));
    expect(clipboard, contains('Stanza:'));
    expect(clipboard, contains('Personaggio: scostubandito'));
    expect(clipboard, contains('Ruolo: Singolo'));
    expect(clipboard, isNot(contains('nome-privato-di-prova')));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'guest settings copy the local fighter, never account/session data',
    (tester) async {
      const account = 'account-privato-di-prova';
      final run = _world(players: 2);
      expect(
        run.addCoopFighter(
          account,
          'Nome privato',
          LiteHero.ashley,
          LiteWeapon.guanti,
        ),
        isTrue,
      );
      final guest = OculumLiteCoop(
        runId: 'codice-stanza-privato',
        localAccount: account,
        localSessionId: 'sessione-privata',
        send: (_) async => true,
      );
      addTearDown(guest.dispose);
      guest.receive(
        {
          'kind': 'playState',
          'runId': guest.runId,
          'frame': 1,
          'world': run.toJson(includeEffects: true),
        },
        account: 'master',
        sessionId: 'sessione-master',
        verifiedMaster: true,
      );
      await tester.pumpWidget(
        MaterialApp(home: OculumLiteCoopPage(session: guest)),
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Impostazioni · Esc'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copia dati partita'));
      await tester.pump();
      expect(clipboard, contains('Personaggio: ashley'));
      expect(clipboard, contains('Ruolo: Ospite'));
      for (final marker in [
        account,
        guest.runId,
        'sessione-privata',
        'Nome privato',
      ]) {
        expect(clipboard, isNot(contains(marker)));
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('clipboard denial leaves a selectable Master report', (
    tester,
  ) async {
    denyClipboard = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OculumRlCopyRunReport(
            run: _world(players: 2),
            role: OculumRlReportRole.host,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Copia dati partita'));
    await tester.pumpAndSettle();
    final text = tester
        .widget<SelectableText>(find.byType(SelectableText))
        .data;
    expect(text, contains('Ruolo: Master'));
    expect(text, contains('Versione:'));
  });
}
