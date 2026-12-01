import 'dart:js_interop';

import '../game/oculum_lite_gamepad.dart';
import 'oculum_lite_browser_gamepad.dart';

@JS('window')
external _BrowserWindow? get _window;

extension type _BrowserWindow(JSObject _) implements JSObject {
  external _BrowserDocument? get document;
  external _BrowserNavigator? get navigator;
}

extension type _BrowserDocument(JSObject _) implements JSObject {
  external String get visibilityState;
  external bool hasFocus();
}

extension type _BrowserNavigator(JSObject _) implements JSObject {
  external JSArray<_BrowserGamepad?> getGamepads();
}

extension type _BrowserGamepad(JSObject _) implements JSObject {
  external int get index;
  external bool get connected;
  external String get mapping;
  external double get timestamp;
  external JSArray<JSNumber> get axes;
  external JSArray<_BrowserButton> get buttons;
}

extension type _BrowserButton(JSObject _) implements JSObject {
  external bool get pressed;
  external double get value;
}

Future<Iterable<LiteRawGamepad>> readGamepads() =>
    const LiteBrowserGamepadBackend(_poll).read();

List<LiteBrowserGamepadSample> _poll() {
  try {
    final window = _window;
    final document = window?.document;
    if (document == null ||
        document.visibilityState != 'visible' ||
        !document.hasFocus()) {
      return const [];
    }
    final navigator = window?.navigator;
    if (navigator == null) return const [];
    return [
      for (final pad in navigator.getGamepads().toDart)
        if (pad != null &&
            pad.connected &&
            pad.mapping == 'standard' &&
            pad.index >= 0 &&
            pad.index < 4)
          (
            index: pad.index,
            connected: pad.connected,
            mapping: pad.mapping,
            timestamp: pad.timestamp,
            axes: pad.axes.toDart.map((value) => value.toDartDouble).toList(),
            buttons: [
              for (final button in pad.buttons.toDart)
                (pressed: button.pressed, value: button.value),
            ],
          ),
    ];
  } catch (_) {
    // Missing APIs and blocked Permissions Policy behave like a disconnect.
    return const [];
  }
}
