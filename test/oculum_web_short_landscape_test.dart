import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/widgets/oculum_update_log_dialog.dart';
import 'package:oculum/widgets/oculum_web_layout.dart';

void main() {
  testWidgets('short automatic desktop fills the screen and keeps log text readable', (
    tester,
  ) async {
    final previousMode = oculumWebViewMode.value;
    oculumWebViewMode.value = OculumWebViewMode.automatic;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(844, 390);
    addTearDown(() {
      oculumWebViewMode.value = previousMode;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final canvas = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, navigator) => OculumWebLayout(
          child: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: OculumWebLayoutScope.textScalerOf(context, .95),
              ),
              child: navigator!,
            ),
          ),
        ),
        home: SizedBox.expand(key: canvas),
      ),
    );

    final context = canvas.currentContext!;
    final box = context.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero);
    final end = box.localToGlobal(box.size.bottomRight(Offset.zero));
    expect(OculumWebLayoutScope.desktopOf(context), isTrue);
    expect(box.size.height, 600);
    expect(origin.distance, lessThan(.01));
    expect(end.dx, closeTo(844, .01));
    expect(end.dy, closeTo(390, .01));
    final fit = (end.dy - origin.dy) / box.size.height;
    // The creation wizard uses an 11 px subtitle.
    expect(MediaQuery.textScalerOf(context).scale(11) * fit, closeTo(10.45, .01));
    final closed = oculumShowVersionLogDialog(
      context,
      List.filled(90, '- Una novità della versione per i giocatori.').join('\n'),
      '123456789',
    );
    await tester.pumpAndSettle();
    final log = tester.element(find.byType(SelectableText));
    expect(MediaQuery.textScalerOf(log).scale(14) * fit, closeTo(13.3, .01));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Chiudi log'));
    await tester.pumpAndSettle();
    await closed;
    expect(find.byType(SelectableText), findsNothing);

    oculumWebViewMode.value = OculumWebViewMode.desktop;
    await tester.pump();
    expect(MediaQuery.sizeOf(context), const Size(1100, 600));
    expect(MediaQuery.textScalerOf(context).scale(11), closeTo(10.45, .01));
    oculumWebViewMode.value = OculumWebViewMode.mobile;
    await tester.pump();
    expect(OculumWebLayoutScope.desktopOf(context), isFalse);
    expect(MediaQuery.sizeOf(context).width, 599);
    expect(MediaQuery.textScalerOf(context).scale(11), closeTo(10.45, .01));

    oculumWebViewMode.value = OculumWebViewMode.automatic;
    for (final viewport in const [
      Size(390, 844),
      Size(1194, 834),
      Size(1920, 1080),
    ]) {
      tester.view.physicalSize = viewport;
      await tester.pump();
      expect(MediaQuery.sizeOf(context), viewport);
      expect(MediaQuery.textScalerOf(context).scale(11), closeTo(10.45, .01));
    }
    expect(tester.takeException(), isNull);
  });
}
