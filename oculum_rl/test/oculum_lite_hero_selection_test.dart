import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/pages/oculum_lite_page.dart';
import 'package:oculum_rl/services/oculum_lite_saves.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

const _start = ValueKey('oculum-lite-start-run');
const _play = ValueKey('oculum-lite-play');
const _artFrame = ValueKey('oculum-lite-character-portrait');

class _MemoryOnlyPaths extends PathProviderPlatform {
  @override
  Future<String?> getApplicationSupportPath() async =>
      throw MissingPluginException();
}

void main() {
  testWidgets('wide character selection shows the artwork, build and CTA', (
    tester,
  ) async {
    await _open(tester, const Size(1280, 800));
    final portrait = find.byType(OculumLiteHeroPreview);
    final difficulty = find.byType(DropdownButtonFormField<LiteDifficulty>);
    final weapon = find.byType(DropdownButtonFormField<LiteWeapon>);
    expect(tester.getSize(portrait).height, greaterThan(320));
    expect(
      tester.getTopLeft(difficulty).dx,
      greaterThan(tester.getTopRight(find.byKey(_artFrame)).dx),
    );
    expect(find.byKey(_start).hitTestable(), findsOneWidget);

    await tester.tap(weapon);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Boomerang in legno').last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<OculumLiteHeroPreview>(portrait).weapon,
      LiteWeapon.boomerang,
    );

    await tester.tap(difficulty);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Difficile').last);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: difficulty, matching: find.text('Difficile')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'phone shows the full-body portrait before the chooser and keeps the editor',
    (tester) async {
      await _open(tester, const Size(390, 844));
      final portrait = find.byType(OculumLiteHeroPreview);
      final hero = find.widgetWithText(ChoiceChip, 'Duplicatore');
      expect(tester.getSize(portrait).height, greaterThan(220));
      expect(
        tester.getBottomLeft(portrait).dy,
        lessThan(tester.getTopLeft(hero).dy),
      );
      expect(find.byKey(_start).hitTestable(), findsOneWidget);
      final difficulty = find.byType(DropdownButtonFormField<LiteDifficulty>);
      expect(
        tester.getBottomLeft(difficulty).dy,
        lessThanOrEqualTo(tester.getBottomLeft(find.byType(ListView).first).dy),
      );

      await tester.tap(hero);
      await tester.pumpAndSettle();
      expect(
        tester.widget<OculumLiteHeroPreview>(portrait).hero,
        LiteHero.duplicatore,
      );
      expect(tester.widget<OculumLiteHeroPreview>(portrait).showClone, isTrue);
      final creator = find.text('Personalizza in 2D');
      await tester.ensureVisible(creator);
      await tester.tap(creator);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('Usa questo aspetto'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'a large roster can be searched without granting locked characters',
    (tester) async {
      final progress = OculumLiteProgress(
        unlockedHeroes: LiteHero.values
            .where((hero) => hero != LiteHero.aerovyr)
            .toSet(),
      );
      SharedPreferences.setMockInitialValues({});
      final store = OculumLiteSaveStore(await SharedPreferences.getInstance());
      await store.writeSlotProgress(0, progress);
      await _open(tester, const Size(1280, 800), keepProgress: true);
      final search = find.widgetWithText(TextField, 'Cerca un personaggio');
      expect(search, findsOneWidget);
      await tester.enterText(search, 'Aerovyr');
      await tester.pumpAndSettle();
      expect(
        find.text('Nessun personaggio sbloccato corrisponde alla ricerca.'),
        findsOneWidget,
      );
      expect(find.widgetWithText(ChoiceChip, 'Aerovyr'), findsNothing);
      await tester.enterText(search, '  HIRES ');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Hires'));
      await tester.pumpAndSettle();
      final chosen = tester.widget<OculumLiteHeroPreview>(
        find.byType(OculumLiteHeroPreview),
      );
      expect(chosen.hero, LiteHero.hires);
      expect(chosen.weapon, LiteWeapon.spadoneHires);
      expect(find.text('Spadone di Hires · Arma iniziale'), findsOneWidget);
      await tester.tap(find.byTooltip('Azzera la ricerca'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ChoiceChip, 'Duplicatore'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

Future<void> _open(
  WidgetTester tester,
  Size size, {
  bool keepProgress = false,
}) async {
  final platform = PathProviderPlatform.instance;
  PathProviderPlatform.instance = _MemoryOnlyPaths();
  addTearDown(() => PathProviderPlatform.instance = platform);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  if (!keepProgress) SharedPreferences.setMockInitialValues({});
  await tester.runAsync(() async {
    for (final (family, asset) in [
      ('Poppins', 'Poppins-Regular.ttf'),
      ('Garamond', 'EBGaramond.ttf'),
    ]) {
      final font = FontLoader(family)
        ..addFont(rootBundle.load('assets/fonts/$asset'));
      await font.load();
    }
  });
  await tester.pumpWidget(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: OculumLitePage(suspendUpdates: true),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(_play));
  await tester.pumpAndSettle();
  final portrait = tester.element(find.byType(OculumLiteHeroPreview));
  await tester.runAsync(() async {
    await Future.wait([
      precacheImage(OculumLiteArena.evasorFrames, portrait),
      precacheImage(OculumLiteArena.weaponArt(LiteWeapon.arco)!, portrait),
      precacheImage(
        const ResizeImage(
          AssetImage('assets/oculum/lite/terreno-campo-tile-ink.webp'),
          width: 640,
        ),
        portrait,
      ),
    ]);
  });
  await tester.pumpAndSettle();
  expect(find.text('Scegli il personaggio'), findsOneWidget);
}
