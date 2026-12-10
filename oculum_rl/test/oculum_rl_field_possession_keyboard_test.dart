import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/pages/oculum_lite_page.dart';
import 'package:oculum_rl/services/oculum_lite_saves.dart';
import 'package:oculum_rl/widgets/oculum_lite_appearance.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryOnlyPaths extends PathProviderPlatform {
  @override
  Future<String?> getApplicationSupportPath() async =>
      throw MissingPluginException();
}

void main() {
  testWidgets('R opens the field chase from a saved controlled body', (
    tester,
  ) async {
    final oldPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _MemoryOnlyPaths();
    addTearDown(() => PathProviderPlatform.instance = oldPaths);
    final fresh = List<int>.generate(192, (index) => index + 1)
        .map(
          (seed) => LiteRun(
            seed: seed,
            hero: LiteHero.duplicatore,
            weapon: LiteWeapon.spadaScudo,
            explorationRoutes: true,
            suspendedRoutes: true,
            playerCount: 2,
          ),
        )
        .firstWhere(
          (run) => run.fieldEvent?.kind == LiteFieldEventKind.runawayEcho,
        );
    expect(
      fresh.addCoopFighter(
        'ospite',
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.arco,
      ),
      isTrue,
    );
    final at = fresh.fieldEvent!.position;
    fresh
      ..position = at
      ..hp = 0
      ..enemies.clear()
      ..fauna.clear()
      ..stageClear = true;
    final run = LiteRun.fromJson({
      ...fresh.toJson(includeEffects: true),
      'ghostVictories': ['slime:normal'],
      'ghosts': [
        [0, 12, 0, 0, 0, 0, 0, false, 9],
      ],
    });
    run.enemies.add(LiteEnemy(18001, LiteEnemyKind.slime, at, 85));
    for (var tap = 0; tap < 6; tap++) {
      expect(run.tapGhostPossession(), isTrue);
    }

    SharedPreferences.setMockInitialValues({
      oculumLiteSaveSlotKey(0): OculumLiteSaveSlot(
        run: run,
        name: 'Fuggiasco',
        appearance: const OculumLiteAppearance(),
        attempt: 1,
        startingWeapon: LiteWeapon.spadaScudo,
        startingBiome: LiteBiome.campo,
      ).encode(),
    });
    await tester.pumpWidget(
      const MaterialApp(home: OculumLitePage(suspendUpdates: true)),
    );
    final resume = find.text('Continua');
    for (var frame = 0; frame < 20 && resume.evaluate().isEmpty; frame++) {
      await tester.pump(const Duration(milliseconds: 25));
    }
    expect(resume, findsOneWidget);
    await tester.ensureVisible(resume);
    await tester.tap(resume);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final resumed = tester
        .widget<OculumLiteArena>(find.byType(OculumLiteArena))
        .run;
    expect(resumed.hasControlledGhostBody(), isTrue);
    expect(resumed.canUseFieldEvent(), isTrue);
    expect(resumed.fieldEvent!.phase, LiteFieldEventPhase.ready);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    await tester.pump(const Duration(milliseconds: 50));
    expect(resumed.fieldEvent!.phase, LiteFieldEventPhase.active);
    expect(resumed.hasControlledGhostBody(), isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}
