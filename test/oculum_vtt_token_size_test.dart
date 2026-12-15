import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void main() {
  test('Small token padding stays within adjacent territory rows', () {
    final scene = oculumVttBundledMaps
        .firstWhere((m) => m.isTerritory)
        .createScene(english: false, sortOrder: 0);
    final token = {'sizeMm': 1300};
    final size = scene.tokenDiameterForViewport(token, 320);
    final hit = scene.tokenHitSize(token, size, 320);
    expect(hit, greaterThanOrEqualTo(size));
    expect(hit, lessThanOrEqualTo(scene.gridCellSizeForViewport(320) * .75));
    expect(scene.tokenHitSize(token, 24, 320), 24);
  });

  test('Legacy sizes remain untouched until the editor changes them', () {
    final scene = OculumVttScene.empty()
      ..widthMeters = 30
      ..lastLocalBoardSize = const Size(600, 400);
    final token = <String, dynamic>{'size': 212.5};
    expect(scene.tokenEditorMm(token), 10625);
    expect(scene.tokenDiameterForViewport(token, 320), 212.5);
    expect(token, {'size': 212.5});
    scene.resizeTokenByStep(token, 12);
    expect(token, {'size': 224.5});
    scene.resizeTokenByStep(token, 24);
    expect(token, {'size': 240.0});
  });

  test(
    '1 mm stays precise on all maps, across zoom and save/public round trips',
    () {
      for (final map in oculumVttBundledMaps) {
        final scene = map.createScene(english: false, sortOrder: 0);
        final token = <String, dynamic>{
          'id': 'example',
          'size': 180,
          'sizeMm': 1234,
        };
        scene.tokens.add(token);
        final first = scene.tokenDiameterForViewport(token, 320);
        token['sizeMm'] = 1235;
        final second = scene.tokenDiameterForViewport(token, 320);
        expect(
          second - first,
          closeTo(320 / (1000 * scene.widthMeters), 1e-10),
        );
        expect(
          scene.tokenDiameterForViewport(token, 960),
          closeTo(3 * second, 1e-10),
        );
        for (final private in [true, false]) {
          final data = jsonDecode(
            jsonEncode(scene.toJson(includePrivate: private)),
          );
          final restored = OculumVttScene.fromJson(data);
          final saved = restored.tokens.singleWhere(
            (t) => t['id'] == 'example',
          );
          expect(saved['sizeMm'], 1235);
          expect(saved['size'], 180);
          expect(
            restored.tokenDiameterForViewport(saved, 320),
            closeTo(second, 1e-10),
          );
        }
      }
    },
  );

  test(
    'Coarse commands work on measured tokens and malformed input stays safe',
    () {
      final scene = OculumVttScene.empty()
        ..widthMeters = 20
        ..heightMeters = 10;
      final token = <String, dynamic>{'sizeMm': 1};
      scene.resizeTokenByStep(token, -12);
      expect(token['sizeMm'], 1);
      scene.resizeTokenByStep(token, 8);
      expect(token['sizeMm'], 2);
      scene.resizeTokenByStep(token, double.maxFinite);
      expect(token['sizeMm'], 10000);
      scene.resizeTokenByStep(token, -double.maxFinite);
      expect(token['sizeMm'], 1);
      token['sizeMm'] = 99999999;
      expect(scene.tokenEditorMm(token), 10000);
      expect(scene.tokenDiameterForViewport(token, 600), 300);
      token['sizeMm'] = double.nan;
      expect(scene.tokenDiameterForViewport(token, 600), 64);
    },
  );

  test('zero and non-finite steps never resize or migrate a pawn', () {
    final scene = OculumVttScene.empty();
    for (final token in <Map<String, dynamic>>[
      {'sizeMm': 1234},
      {'size': 30},
      {},
    ]) {
      final before = Map.of(token);
      for (final step in [
        0.0,
        double.infinity,
        double.negativeInfinity,
        double.nan,
      ]) {
        scene.resizeTokenByStep(token, step);
        expect(token, before);
      }
    }
  });

  test('Fallen Eye respects measured radii even on a dense hex board', () {
    final scene = OculumVttScene.empty()
      ..widthMeters = 64
      ..heightMeters = 64
      ..lastLocalBoardSize = const Size(640, 640)
      ..gridType = 'hex'
      ..snapToGrid = true
      ..gridSizePx = 12;
    final owner = <String, dynamic>{'x': .5, 'y': .5, 'sizeMm': 36000};
    final summon = <String, dynamic>{'sizeMm': 6000};
    final result = oculumFallenEyeMapPosition(scene, owner, summon, [owner])!;
    final separation = (result - const Offset(.5, .5)).distance * 640;
    expect(separation, greaterThanOrEqualTo(210));
    expect(separation, lessThan(235));
    summon['sizeMm'] = 64000;
    expect(oculumFallenEyeMapPosition(scene, owner, summon, [owner]), isNull);
  });

  testWidgets(
    'Token properties accept typed mm and ±1 without moving the token',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final token = <String, dynamic>{
        'id': 'mmtest',
        'movementMaxMeters': 12.75,
        'elevationMeters': 2.5,
        'visionMeters': 4.5,
        'auraMeters': 1.5,
        'rotationDegrees': -42.0,
        'name': 'Gambio',
        'side': 'enemy',
        'x': .5,
        'y': .5,
        'size': 64,
        'visible': true,
      };
      state.updateOculumHomeUi(() {
        state.datiCaricati = true;
        state.localMapTokens.add(token);
      });
      final navigation = state.vaiAllaFunzione(page: 10) as Future<void>;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      await navigation;
      await tester.pump();
      Finder keyed(String id) => find.byKey(ValueKey(id));
      Future<void> settle() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }

      final target = keyed('vtt_local_token_mmtest');
      final scroll = find
          .descendant(
            of: find.byKey(state.sheetScrollKey('map') as Key),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(target, 150, scrollable: scroll);
      await Scrollable.ensureVisible(tester.element(target), alignment: .5);
      await tester.pump();
      await tester.longPress(target);
      await settle();
      await tester.tap(
        find.byWidgetPredicate(
          (widget) => widget is PopupMenuItem<String> && widget.value == 'edit',
        ),
      );
      await settle();
      await settle();
      final input = keyed('vtt_token_mm');
      await tester.ensureVisible(input);
      await tester.pump();
      await tester.enterText(input, '1300');
      await tester.pump();
      await tester.tap(keyed('vtt_token_mm_minus'));
      await tester.pump();
      expect(tester.widget<TextField>(input).controller!.text, '1299');
      await tester.tap(keyed('vtt_token_mm_plus'));
      await tester.pump();
      expect(tester.widget<TextField>(input).controller!.text, '1300');
      // Two taps can arrive before StatefulBuilder gets another frame.
      await tester.tap(keyed('vtt_token_mm_plus'));
      await tester.tap(keyed('vtt_token_mm_plus'));
      await tester.pump();
      expect(tester.widget<TextField>(input).controller!.text, '1302');
      expect(token.containsKey('sizeMm'), isFalse);
      for (final entry in {
        'Elevazione m': '1e309',
        'Aura m': 'Infinity',
        'Visione m': 'NaN',
        'Rotazione gradi': '-Infinity',
      }.entries) {
        final field = find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == entry.key,
        );
        await tester.ensureVisible(field);
        await tester.enterText(field, entry.value);
        await tester.pump();
      }
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byIcon(Icons.save),
        ),
      );
      await settle();
      expect(token['sizeMm'], 1302);
      expect(token['movementMaxMeters'], 12.75);
      expect(token['elevationMeters'], 2.5);
      expect(token['visionMeters'], 4.5);
      expect(token['auraMeters'], 1.5);
      expect(token['rotationDegrees'], -42.0);
      expect(token['x'], .5);
      expect(token['y'], .5);
      await closeFixture(tester, p);
    },
  );
}
