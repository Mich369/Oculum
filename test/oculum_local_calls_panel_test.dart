import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/services/oculum_local_calls.dart';
import 'package:oculum/widgets/oculum_local_calls_panel.dart';

class _Calls extends OculumLocalCalls {
  int opened = 0;
  int stopped = 0;

  @override
  bool running = false;
  @override
  bool busy = false;
  @override
  bool failed = false;

  @override
  Future<void> open() async {
    opened++;
    busy = true;
    failed = false;
    notifyListeners();
  }

  void finishOpen({bool success = true}) {
    busy = false;
    failed = !success;
    if (success) running = true;
    notifyListeners();
  }

  @override
  Future<void> stop() async {
    stopped++;
    running = false;
    failed = false;
    notifyListeners();
  }
}

void main() {
  Future<void> mount(
    WidgetTester tester,
    _Calls calls, {
    required double width,
    bool english = false,
    double scale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: OculumLocalCallsPanel(
                controller: calls,
                t: (it, en) => english ? en : it,
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('Narrow Friends panel wraps controls and survives navigation', (
    tester,
  ) async {
    final calls = _Calls();
    addTearDown(calls.dispose);
    await mount(tester, calls, width: 280, scale: 1.3);
    expect(find.text('Salotto locale'), findsOneWidget);
    expect(find.textContaining('solo su questo PC'), findsOneWidget);
    expect(find.textContaining('temporanee e senza account'), findsOneWidget);
    expect(
      find.textContaining('Microfono e webcam restano spenti'),
      findsOneWidget,
    );
    expect(find.text('Arresta'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Apri Salotto'));
    await tester.pump();
    expect(calls.opened, 1);
    expect(find.text('Attendi…'), findsOneWidget);
    await tester.tap(find.text('Attendi…'));
    expect(calls.opened, 1);
    calls.finishOpen();
    await tester.pumpAndSettle();
    expect(find.text('Salotto locale attivo'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Arresta')).dy,
      greaterThan(tester.getTopLeft(find.text('Riapri')).dy),
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(calls.stopped, 0);
    expect(calls.running, isTrue);
    await mount(tester, calls, width: 280, scale: 1.3);
    await tester.tap(find.text('Riapri'));
    await tester.pump();
    expect(calls.opened, 2);
    calls.finishOpen();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Arresta'));
    await tester.pumpAndSettle();
    expect(calls.stopped, 1);
    expect(find.text('Apri Salotto'), findsOneWidget);
    expect(find.text('Arresta'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Wide English panel handles launch and reopen failures', (
    tester,
  ) async {
    final calls = _Calls();
    addTearDown(calls.dispose);
    await mount(tester, calls, width: 980, english: true);
    expect(find.textContaining('on this PC only'), findsOneWidget);
    expect(find.textContaining('require no account'), findsOneWidget);
    await tester.tap(find.text('Open lounge'));
    calls.finishOpen(success: false);
    await tester.pumpAndSettle();
    final warning = find.text('The action failed. Try again.');
    expect(warning, findsOneWidget);
    expect(find.text('Stop'), findsNothing);
    await tester.tap(find.text('Open lounge'));
    calls.finishOpen();
    await tester.pumpAndSettle();
    expect(warning, findsNothing);
    expect(find.text('Local lounge active'), findsOneWidget);
    expect(
      tester.getCenter(find.text('Stop')).dy,
      closeTo(tester.getCenter(find.text('Reopen')).dy, 1),
    );
    await tester.tap(find.text('Reopen'));
    await tester.pump();
    await tester.tap(find.text('Stop'));
    expect(calls.stopped, 0);
    calls.finishOpen(success: false);
    await tester.pumpAndSettle();
    expect(warning, findsOneWidget);
    expect(find.text('Reopen'), findsOneWidget);
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(calls.stopped, 1);
    expect(warning, findsNothing);
    expect(find.text('Open lounge'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
