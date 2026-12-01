import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_appearance.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

class _CoreMotionCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

const _curatoreCorvino = 'curatore-corvino-pose-ink.webp';

void main() {
  const roster = {
    LiteHero.evasore: (LiteWeapon.arco, 'evasore-arco-pose-ink.webp'),
    LiteHero.duplicatore: (
      LiteWeapon.spadaScudo,
      'duplicatore-spada-pose-ink.webp',
    ),
    LiteHero.curatorePeste: (
      LiteWeapon.scettro,
      'curatore-peste-pose-ink.webp',
    ),
    LiteHero.cavaliereLunare: (
      LiteWeapon.spadaScudo,
      'cavaliere-lunare-pose-ink.webp',
    ),
    LiteHero.reGoblin: (LiteWeapon.spadaScudo, 're-goblin-pose-ink.webp'),
    LiteHero.slimeBlu: (LiteWeapon.guanti, 'slime-blu-pose-ink.webp'),
    LiteHero.pollo: (LiteWeapon.guanti, 'pollo-pose-ink.webp'),
    LiteHero.raganella: (LiteWeapon.guanti, 'raganella-pose-ink.webp'),
    LiteHero.pipistrello: (LiteWeapon.guanti, 'pipistrello-pose-ink.webp'),
    LiteHero.polloMeccanico: (
      LiteWeapon.guanti,
      'pollo-meccanico-pose-ink.webp',
    ),
  };
  for (final entry in roster.entries) {
    final hero = entry.key;
    final (weapon, file) = entry.value;
    testWidgets(hero.name + ' shares distinct poses between host and guest', (
      tester,
    ) async {
      final field =
          LiteRun(seed: 251, hero: hero, weapon: weapon, playerCount: 2)
            ..obstacles.clear()
            ..enemies.clear()
            ..fauna.clear()
            ..position = const Point(13, 10);
      expect(field.addCoopFighter('guest', 'Ospite', hero, weapon), isTrue);
      field.coopFighters.single.position = const Point(14, 12);
      field.time = 7;
      final state = field.toJson(includeEffects: true);
      final guest = (state['fighters'] as List).single as Map;

      Future<List<(int, double)>> draw({
        OculumLiteAppearance? look,
        String art = '',
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            home: OculumLiteArena(
              run: LiteRun.fromJson(state),
              appearance: look,
            ),
          ),
        );
        final arena = find.byType(OculumLiteArena);
        await tester.runAsync(() async {
          final context = tester.element(arena);
          final asset = AssetImage(
            'assets/oculum/lite/' + (art.isEmpty ? file : art),
          );
          await precacheImage(asset, context);
        });
        await tester.pumpAndSettle();
        final painter = tester
            .widget<CustomPaint>(
              find.descendant(of: arena, matching: find.byType(CustomPaint)),
            )
            .painter!;
        final canvas = _CoreMotionCanvas();
        painter.paint(canvas, const Size(800, 600));
        final rendered = <(int, double)>[];
        for (final invocation in canvas.invocations.map(
          (call) => call.invocation,
        )) {
          if (invocation.memberName != #drawImageRect) continue;
          final image = invocation.positionalArguments[0] as ui.Image;
          final source = invocation.positionalArguments[1] as Rect;
          final destination = invocation.positionalArguments[2] as Rect;
          if (image.width != 864 ||
              image.height != 864 ||
              source.width != 288) {
            continue;
          }
          expect(
            destination.top + destination.height * 265 / 288,
            closeTo(0, 1e-8),
          );
          rendered.add((
            source.top ~/ 288 * 3 + source.left ~/ 288,
            destination.height,
          ));
        }
        return rendered;
      }

      Future<List<int>> poses() async =>
          (await draw()).map((pose) => pose.$1).toList();
      expect(await poses(), [0, 0]);
      state
        ..['stride'] = [.24, 1.0, 1.7]
        ..['strideWalking'] = true;
      guest
        ..['stride'] = [.94, 1.0, 4.5]
        ..['strideWalking'] = false;
      expect(await poses(), [1, 4]);
      state
        ..['stride'] = [.61, 1.0, 1.7]
        ..['strideWalking'] = true;
      guest
        ..['stride'] = [.43, 1.0, 4.5]
        ..['strideWalking'] = false;
      expect(await poses(), [2, 3]);

      state['burstTime'] = .12;
      guest['dashRemaining'] = .11;
      expect(await poses(), [5, 5]);
      state
        ..remove('burstTime')
        ..['weaponReleasedAt'] = 7;
      guest
        ..remove('dashRemaining')
        ..['weaponReleasedAt'] = 7;
      expect(await poses(), [6, 6]);

      state['openCooldown'] = LiteRun.openRecoveryFor(field.openGrade) - .05;
      guest['openCooldown'] =
          LiteRun.openRecoveryFor(field.coopFighters.single.openGrade) - .05;
      expect(await poses(), [8, 8]);
      state.remove('openCooldown');
      guest.remove('openCooldown');

      if (hero == LiteHero.curatorePeste) {
        final standardHeight = (await draw()).first.$2;
        state['plagueForm'] = LiteRun.plagueDurationFor(field.openGrade) / 2;
        guest['plagueForm'] =
            LiteRun.plagueDurationFor(field.coopFighters.single.openGrade) / 2;
        final transformed = await draw(art: _curatoreCorvino);
        expect(transformed.map((value) => value.$1), [6, 6]);
        expect(transformed.first.$2, greaterThan(standardHeight));
        expect(transformed.last.$2, transformed.first.$2);
      }
      if (hero == LiteHero.slimeBlu) {
        state['night'] = [0, 0, .5, 0, 0, 0, 0, 0, -1];
        expect(await poses(), [
          6,
        ], reason: 'only the visible guest still draws');
        guest['night'] = [0, 0, .5, 0, 0, 0, 0, 0, -1];
        expect(await poses(), isEmpty);
        state['night'] = [0, 0, 0, 1.2, 0, 0, 0, 0, -1];
        guest['night'] = [0, 0, 0, .7, 0, 0, 0, 0, -1];
        state.remove('weaponReleasedAt');
        guest.remove('weaponReleasedAt');
        expect(await poses(), [6, 6], reason: 'absorption uses own attack cel');
      }
      if (hero == LiteHero.polloMeccanico) {
        final canonical = (await draw()).first.$2;
        final restored = oculumLiteDefaultAppearance(hero)
            .copyWith(inkFinish: LiteInkFinish.patina);
        final tinted = await draw(
          look: restored,
          art: 'pollo-meccanico-patina-pose-ink.webp',
        );
        expect(tinted.map((frame) => frame.$1), [6, 6]);
        expect(
          tinted.first.$2,
          lessThan(canonical),
          reason: 'host loads the hand-painted patina atlas',
        );
        expect(tinted.last.$2, closeTo(canonical, 1e-8));
      }
      if (hero == LiteHero.evasore || hero == LiteHero.duplicatore) {
        final custom = oculumLiteDefaultAppearance(hero)
            .copyWith(hairstyle: OculumLiteHair.highPony);
        expect((await draw(look: custom)).map((value) => value.$1), [6]);
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
}
