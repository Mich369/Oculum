import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_smoke_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => oculumSetSmokeStorageActiveForTesting(true));
  tearDownAll(() => oculumSetSmokeStorageActiveForTesting(false));

  test('an interrupted preload releases the startup future', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await expectLater(
      preloadOculumStartupServices(
        onProgress: (_, _) => throw StateError('Preload interrupted'),
      ),
      throwsStateError,
    );
  });

  for (final (role, size) in <(String, Size)>[
    ('Player', const Size(390, 844)),
    ('Master', const Size(1280, 850)),
  ]) {
    testWidgets('$role reaches the home page after choosing a role', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const OculumApp());
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text(role));
      for (var frame = 0; frame < 55; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull, reason: '$role, frame $frame');
      }
      expect(find.byType(OculumHomePage), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }
}
