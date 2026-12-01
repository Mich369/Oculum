import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oculum_rl/game/oculum_lite_gamepad.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/game/oculum_lite_tct_match.dart';
import 'package:oculum_rl/pages/oculum_lite_page.dart';
import 'package:oculum_rl/pages/oculum_lite_tct_local_page.dart';
import 'package:oculum_rl/services/oculum_lite_progress.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _VolatilePaths extends PathProviderPlatform {
  @override
  Future<String?> getApplicationSupportPath() async =>
      throw MissingPluginException();
}

class _Gamepads implements LiteGamepadBackend {
  List<LiteRawGamepad> frames = [
    const LiteRawGamepad(playerIndex: 0),
    const LiteRawGamepad(playerIndex: 1),
  ];

  @override
  Future<Iterable<LiteRawGamepad>> read() async => frames;
}

void main() {
  testWidgets('main menu opens the separate local and online mode choices', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final oldPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _VolatilePaths();
    addTearDown(() => PathProviderPlatform.instance = oldPaths);
    var selected = -1;
    await tester.pumpWidget(
      MaterialApp(
        home: OculumLitePage(
          suspendUpdates: true,
          openTctRoom: (slot) async {
            selected = slot;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    final mode = find.byKey(const ValueKey('oculum-lite-tct'));
    expect(mode, findsOneWidget);
    await tester.ensureVisible(mode);
    await tester.tap(mode);
    await tester.pumpAndSettle();
    expect(find.text('Locale con controller'), findsOneWidget);
    await tester.tap(find.text('Stanza online'));
    await tester.pumpAndSettle();
    expect(selected, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a pair of controllers can play in independent local slots', (
    tester,
  ) async {
    final backend = _Gamepads();
    tester.view.physicalSize = const Size(1024, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        home: OculumLiteTctLocalPage(
          profiles: const [
            OculumLiteProgress(),
            OculumLiteProgress(bestClearedFloor: 0),
          ],
          initialProfile: 0,
          heroNames: const {},
          gamepads: backend,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 16));
    await tester.tap(find.widgetWithText(FilterChip, 'Tastiera e mouse'));
    await tester.tap(find.widgetWithText(FilterChip, 'Controller 1'));
    await tester.tap(find.widgetWithText(FilterChip, 'Controller 2'));
    await tester.pump();
    await tester.tap(find.text('Inizia il primo fight'));
    await tester.pump();
    expect(find.text('Fight 1/3'), findsOneWidget);
    final arena = tester.widget<OculumLiteArena>(find.byType(OculumLiteArena));
    final run = arena.run;
    expect(arena.wholeArena, isTrue);
    expect(run.tctMatch!.mode, LiteTctMode.local);
    expect(run.tctMatch!.hostSlot, 'controller-1');
    final guest = run.coopFighter('controller-2')!;
    final hostStart = run.position;
    final guestStart = guest.position;
    backend.frames = [
      const LiteRawGamepad(playerIndex: 0, leftX: -32768),
      const LiteRawGamepad(playerIndex: 1, leftY: -32768),
    ];
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(run.position.x, lessThan(hostStart.x));
    expect(guest.position.y, greaterThan(guestStart.y));
    backend.frames = const [LiteRawGamepad(playerIndex: 0)];
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final stopped = guest.position;
    await tester.pump(const Duration(milliseconds: 16));
    expect(guest.position, stopped);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
