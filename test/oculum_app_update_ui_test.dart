import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart' show oculumConfirmAppUpdate;
import 'package:oculum/services/oculum_android_update_lifecycle.dart';

const _openDialog = 'Apri aggiornamento';

Future<bool? Function()> _mountUpdateDialog(
  WidgetTester tester, {
  bool incremental = false,
  String? fullArchiveSize,
  ValueChanged<bool>? onAndroidDownloadMode,
}) async {
  bool? confirmed;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              confirmed = await oculumConfirmAppUpdate(
                context,
                description: 'Versione verificata per la prova.',
                incremental: incremental,
                fullArchiveSize: fullArchiveSize,
                onAndroidDownloadMode: onAndroidDownloadMode,
              );
            },
            child: const Text(_openDialog),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text(_openDialog));
  await tester.pumpAndSettle();
  return () => confirmed;
}

void main() {
  testWidgets('Windows with a plan only offers the incremental update', (
    tester,
  ) async {
    final decision = await _mountUpdateDialog(tester, incremental: true);
    expect(find.text('Dopo'), findsOneWidget);
    expect(
      find.widgetWithText(FilledButton, 'Scarica le modifiche'),
      findsOneWidget,
    );
    expect(find.textContaining('Pacchetto intero'), findsNothing);
    expect(find.text('Aggiorna ora'), findsNothing);

    await tester.tap(find.text('Scarica le modifiche'));
    await tester.pumpAndSettle();
    expect(decision(), isTrue);
  });

  testWidgets('Without a plan the full archive requires an explicit choice', (
    tester,
  ) async {
    final decision = await _mountUpdateDialog(
      tester,
      fullArchiveSize: '320.50 MB',
    );
    const fullLabel = 'Pacchetto intero (320.50 MB)';
    final later = find.widgetWithText(TextButton, 'Dopo');
    final full = find.widgetWithText(TextButton, fullLabel);
    expect(later, findsOneWidget);
    expect(full, findsOneWidget);
    expect(tester.widget<TextButton>(later).autofocus, isTrue);
    expect(tester.widget<TextButton>(full).autofocus, isFalse);
    expect(find.byType(FilledButton), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(decision(), isFalse);

    await tester.tap(find.text(_openDialog));
    await tester.pumpAndSettle();
    await tester.tap(full);
    await tester.pumpAndSettle();
    expect(decision(), isTrue);
  });

  testWidgets('other platforms keep their normal confirmation', (tester) async {
    final decision = await _mountUpdateDialog(tester);
    expect(find.widgetWithText(FilledButton, 'Aggiorna ora'), findsOneWidget);
    expect(find.textContaining('Pacchetto intero'), findsNothing);
    await tester.tap(find.text('Dopo'));
    await tester.pumpAndSettle();
    expect(decision(), isFalse);
  });

  testWidgets(
    'Android pauses by default and accepts an explicit background choice',
    (tester) async {
      final modes = <bool>[];
      final decision = await _mountUpdateDialog(
        tester,
        incremental: true,
        onAndroidDownloadMode: modes.add,
      );
      expect(find.text('Metti in pausa quando esco dall’app.'), findsOneWidget);
      await tester.tap(find.text('Scarica le modifiche'));
      await tester.pumpAndSettle();
      expect(decision(), isTrue);
      expect(modes, [false]);

      await tester.tap(find.text(_openDialog));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continua in background'));
      await tester.pumpAndSettle();
      expect(
        find.text('L’installazione si apre al rientro in Oculum.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Dopo'));
      await tester.pumpAndSettle();
      expect(decision(), isFalse);
      expect(modes, [false]);

      await tester.tap(find.text(_openDialog));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continua in background'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Scarica le modifiche'));
      await tester.pumpAndSettle();
      expect(decision(), isTrue);
      expect(modes, [false, true]);
    },
  );

  testWidgets(
    'Android lifecycle holds ranges and requires foreground for installation',
    (tester) async {
      var running = true;
      final lifecycle = OculumAndroidUpdateLifecycle(
        binding: tester.binding,
        backgroundServiceRunning: () async => running,
      );
      addTearDown(lifecycle.dispose);

      lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
      var ranges = 0;
      var installerReady = false;
      final restrictedRange = lifecycle.beforeNetwork().then((_) => ranges++);
      final installer = lifecycle.beforeInstaller().then(
        (_) => installerReady = true,
      );
      await tester.pump();
      expect(ranges, 0);
      expect(installerReady, isFalse);

      lifecycle.backgroundEnabled = true;
      await lifecycle.beforeNetwork();
      expect(installerReady, isFalse);
      running = false;
      final newRange = lifecycle.beforeNetwork().then((_) => ranges++);
      await tester.pump();
      expect(ranges, 0);

      lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future.wait([restrictedRange, installer, newRange]);
      expect(ranges, 2);
      expect(installerReady, isTrue);
    },
  );
}
