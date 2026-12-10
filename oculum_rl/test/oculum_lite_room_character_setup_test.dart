import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/pages/oculum_rl_room_page.dart';
import 'package:oculum_rl/widgets/oculum_lite_appearance.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';
import 'package:oculum_rl/widgets/oculum_lite_ink_finishes.dart';
import 'package:oculum_rl/widgets/oculum_lite_room_character_setup.dart';

void main() {
  testWidgets(
    'online selection shows selected full-body figure on desktop and phone',
    (tester) async {
      const room = OculumRlRoomPage();
      expect(room.initialSlot, 0);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      const heroChooser = Key('hero-chooser');
      const outfitButton = Key('outfit-button');
      var look = const OculumLiteAppearance(
        outfit: OculumLiteOutfit.duelist,
        cloth: Color(0xff9f3248),
        accent: Color(0xffd9ba84),
        inkFinish: LiteInkFinish.cremisi,
      );
      var hero = LiteHero.duplicatore;
      var weapon = LiteWeapon.spadaScudo;
      bool showPreview = true;
      late StateSetter update;
      late BuildContext assetContext;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              assetContext = context;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.runAsync(() async {
        await (FontLoader('Poppins')
              ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'))
              ..addFont(rootBundle.load('assets/fonts/Poppins-SemiBold.ttf')))
            .load();
        for (final asset in [
          OculumLiteArena.duplicatorWeaponPoses,
          OculumLiteArena.duplicatorHeads,
          OculumLiteArena.evasorFrames,
          OculumLiteArena.weaponArt(weapon)!,
          OculumLiteArena.weaponArt(LiteWeapon.piccaOssidiana)!,
        ]) {
          await precacheImage(
            asset,
            assetContext,
          ).timeout(const Duration(seconds: 8));
        }
      });
      Future<void> run(Size size) async {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              brightness: Brightness.dark,
              colorSchemeSeed: const Color(0xffa07954),
              splashFactory: InkRipple.splashFactory,
              fontFamily: 'Poppins',
            ),
            home: Scaffold(
              body: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        StatefulBuilder(
                          builder: (context, change) {
                            update = change;
                            return OculumLiteRoomCharacterSetup(
                              hero: hero,
                              weapon: weapon,
                              appearance: look,
                              showPreview: showPreview,
                              selection: DropdownButtonFormField<LiteHero>(
                                key: heroChooser,
                                isExpanded: true,
                                initialValue: hero,
                                items: const [
                                  DropdownMenuItem(
                                    value: LiteHero.duplicatore,
                                    child: Text('Duplicatore'),
                                  ),
                                  DropdownMenuItem(
                                    value: LiteHero.evasore,
                                    child: Text('Evasore'),
                                  ),
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Personaggio',
                                ),
                                onChanged: (value) => change(() {
                                  hero = value!;
                                  look = oculumLiteDefaultAppearance(hero);
                                  weapon = LiteWeapon.arco;
                                }),
                              ),
                              options: [
                                OutlinedButton(
                                  key: outfitButton,
                                  onPressed: () => change(() {
                                    look = look.copyWith(
                                      outfit: OculumLiteOutfit.lamellar,
                                    );
                                  }),
                                  child: const Text('Personalizza in 2D'),
                                ),
                                OculumLiteInkFinishPicker(
                                  selected: look.inkFinish,
                                  onChanged: (finish) => change(() {
                                    look = look.copyWith(inkFinish: finish);
                                  }),
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 8),
                        FilledButton(
                          onPressed: () {},
                          child: const Text('Pronto'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final previewFinder = find.byType(OculumLiteHeroPreview);
        final preview = tester.widget<OculumLiteHeroPreview>(previewFinder);
        expect(preview.hero, hero);
        expect(preview.weapon, weapon);
        expect(preview.appearance?.outfit, look.outfit);
        expect(preview.appearance?.inkFinish, look.inkFinish);
        final portrait = tester.getRect(previewFinder);
        final chooser = tester.getRect(find.byKey(heroChooser));
        final custom = tester.getRect(find.byKey(outfitButton));
        if (size.width > 600) {
          expect(portrait.center.dx, greaterThan(chooser.right));
          expect(portrait.center.dy, greaterThan(chooser.center.dy));
          expect(portrait.height, closeTo(220 * 1.28, 1));
        } else {
          expect(portrait.center.dy, greaterThan(chooser.bottom));
          expect(portrait.bottom, lessThan(custom.top));
          expect(portrait.height, closeTo(192 * 1.40, 1));
        }
        expect(portrait.center.dx, greaterThanOrEqualTo(0));
        expect(portrait.center.dx, lessThanOrEqualTo(size.width));
        expect(tester.takeException(), isNull);
      }

      await run(const Size(1120, 740));
      await tester.tap(find.byKey(outfitButton));
      await tester.pump();
      expect(
        tester
            .widget<OculumLiteHeroPreview>(find.byType(OculumLiteHeroPreview))
            .appearance
            ?.outfit,
        OculumLiteOutfit.lamellar,
      );
      update(() => weapon = LiteWeapon.piccaOssidiana);
      await tester.pump();
      await run(const Size(1120, 740));
      update(() => weapon = LiteWeapon.spadaScudo);
      await tester.pump();
      await run(const Size(390, 844));
      await tester.tap(find.byKey(heroChooser));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Evasore').last);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<OculumLiteHeroPreview>(find.byType(OculumLiteHeroPreview))
            .hero,
        LiteHero.evasore,
      );
      expect(tester.takeException(), isNull);
      update(() => showPreview = false);
      await tester.pump();
      expect(find.byType(OculumLiteHeroPreview), findsNothing);
      expect(find.byKey(heroChooser), findsOneWidget);
      expect(find.text('Pronto'), findsOneWidget);
    },
  );
}
