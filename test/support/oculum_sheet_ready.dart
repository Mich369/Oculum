import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart' show OculumPerformanceProbe;

/// The initial sheet uses disk IO as well as continuations scheduled by
/// the frame that mounted the UI. Neither a fixed real delay nor advancing
/// the fake clock alone tells us when we may safely edit the first sheet.
Future<void> waitForInitialOculumSheet(
  WidgetTester tester,
  OculumPerformanceProbe probe,
) async {
  var ready = false;
  final watch = Stopwatch()..start();
  probe.initialSheetLoad().then<void>((_) {
    ready = true;
  });
  while (!ready) {
    await tester.pump(const Duration(milliseconds: 20));
    if (ready) break;
    if (watch.elapsed > const Duration(seconds: 30)) {
      fail('Initial sheet load did not finish in 30 seconds.');
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
}
