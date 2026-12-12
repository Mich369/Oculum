import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/widgets/oculum_bottom_nav.dart';
import 'package:oculum/widgets/oculum_web_layout.dart';

// The decorative frames are nine-patches. Keep their source dimensions
// while exercising the real buttons with --no-test-assets.
class _NavAssets extends CachingAssetBundle {
  static final _frame = ByteData.sublistView(
    img.encodePng(img.Image(width: 1024, height: 512, numChannels: 4)),
  );

  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') {
      return const StandardMessageCodec().encodeMessage(<String, Object?>{})!;
    }
    if (key.startsWith('assets/themes/')) return _frame;
    return rootBundle.load(key);
  }
}

void main() {
  for (final (size, scale) in [
    (const Size(768, 1024), 0.84),
    (const Size(390, 844), 0.84),
    (const Size(320, 568), 1.0),
    (const Size(844, 390), 1.0),
    (const Size(320, 568), 2.0),
    (const Size(568, 320), 2.5),
  ]) {
    testWidgets('Codex opens every last-row destination at $size x$scale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      final mode = oculumWebViewMode.value;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        oculumWebViewMode.value = mode;
      });
      // Portrait tablets are scaled to 599 logical pixels. In landscape the
      // Codex is reached by explicitly choosing mobile view on the Web.
      oculumWebViewMode.value = size.width > size.height
          ? OculumWebViewMode.mobile
          : OculumWebViewMode.automatic;
      final selected = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => OculumWebLayout(
            child: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: OculumWebLayoutScope.textScalerOf(context, scale),
                ),
                child: child!,
              ),
            ),
          ),
          home: DefaultAssetBundle(
            bundle: _NavAssets(),
            child: Scaffold(
              bottomNavigationBar: OculumBottomNav(
                currentIndex: 9,
                onChanged: selected.add,
                showOnline: true,
              ),
            ),
          ),
        ),
      );
      for (final label in ['Mappa', 'Ricette', 'Online']) {
        await tester.tap(find.text('Menu'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final title = find.text('CODICE DI OCULUM');
        final target = find.text(label);
        final tile = find
            .ancestor(of: target, matching: find.byType(InkWell))
            .first;
        expect(title, findsOneWidget);
        if (size.height < 500 || scale > 1) {
          await tester.ensureVisible(tile);
          await tester.pumpAndSettle();
        }
        final bounds = tester.getRect(tile);
        expect(bounds.top, greaterThanOrEqualTo(-0.1));
        expect(bounds.bottom, lessThanOrEqualTo(size.height + 0.1));
        expect(bounds.left, greaterThanOrEqualTo(-0.1));
        expect(bounds.right, lessThanOrEqualTo(size.width + 0.1));
        expect(target.hitTestable(), findsOneWidget);
        expect(
          tester.renderObject<RenderParagraph>(target).didExceedMaxLines,
          isFalse,
        );
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(title, findsNothing);
        expect(tester.takeException(), isNull);
      }
      expect(selected, [10, 14, 12]);
    });
  }
}
