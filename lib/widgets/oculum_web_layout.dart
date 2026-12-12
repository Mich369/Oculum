import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum OculumWebViewMode { automatic, desktop, mobile }

final oculumWebViewMode = ValueNotifier(OculumWebViewMode.automatic);

Future<void> loadOculumWebViewMode() async {
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getString('oculum.webViewMode');
  oculumWebViewMode.value = OculumWebViewMode.values.firstWhere(
    (mode) => mode.name == saved,
    orElse: () => OculumWebViewMode.automatic,
  );
}

Future<void> setOculumWebViewMode(OculumWebViewMode mode) async {
  oculumWebViewMode.value = mode;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('oculum.webViewMode', mode.name);
}

bool oculumWebUsesDesktop(Size size, OculumWebViewMode mode) => switch (mode) {
  OculumWebViewMode.desktop => true,
  OculumWebViewMode.mobile => false,
  OculumWebViewMode.automatic => size.width > size.height,
};

class OculumWebLayoutScope extends InheritedWidget {
  const OculumWebLayoutScope({
    super.key,
    required this.desktop,
    this.textMagnification = 1,
    required super.child,
  });
  final bool desktop;
  final double textMagnification;

  static bool desktopOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<OculumWebLayoutScope>()
          ?.desktop ??
      false;

  static TextScaler textScalerOf(BuildContext context, double base) {
    final layout = context
        .dependOnInheritedWidgetOfExactType<OculumWebLayoutScope>();
    return TextScaler.linear(base * (layout?.textMagnification ?? 1));
  }

  @override
  bool updateShouldNotify(OculumWebLayoutScope oldWidget) =>
      desktop != oldWidget.desktop ||
      textMagnification != oldWidget.textMagnification;
}

/// Use the existing desktop/mobile Flutter pages at a consistent logical width.
/// Insets are transformed too, so iPad keyboards and safe areas stay usable.
class OculumWebLayout extends StatelessWidget {
  const OculumWebLayout({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<OculumWebViewMode>(
        valueListenable: oculumWebViewMode,
        builder: (context, mode, _) => LayoutBuilder(
          builder: (context, constraints) {
            final media = MediaQuery.of(context);
            final size = Size(constraints.maxWidth, constraints.maxHeight);
            if (size.isEmpty || !size.isFinite) return child;
            final desktop = oculumWebUsesDesktop(size, mode);
            final shortLandscape =
                mode == OculumWebViewMode.automatic &&
                desktop &&
                size.height < 600;
            final minimumWidth =
                (desktop
                        ? size.width.clamp(1100, double.infinity)
                        : size.width.clamp(1, 599))
                    .toDouble();
            final height = desktop
                ? (size.height * minimumWidth / size.width)
                      .clamp(600, double.infinity)
                      .toDouble()
                : size.height * minimumWidth / size.width;
            // Keep the 600 px desktop canvas but reclaim the side margins
            // when the height, rather than the width, determines the fit.
            final width = shortLandscape
                ? height * size.aspectRatio
                : minimumWidth;
            final scale = size.width / width < size.height / height
                ? size.width / width
                : size.height / height;
            if (!scale.isFinite || scale <= 0) return child;
            final virtualSize = Size(width, height);
            return FittedBox(
              fit: BoxFit.contain,
              child: SizedBox.fromSize(
                size: virtualSize,
                child: OculumWebLayoutScope(
                  desktop: desktop,
                  // Undo the fit for text only. Bound the compensation when
                  // the keyboard or browser chrome leaves very little height.
                  textMagnification: shortLandscape
                      ? (1 / scale).clamp(1.0, 1.6).toDouble()
                      : 1,
                  child: MediaQuery(
                    data: media.copyWith(
                      size: virtualSize,
                      padding: media.padding / scale,
                      viewPadding: media.viewPadding / scale,
                      viewInsets: media.viewInsets / scale,
                    ),
                    child: child,
                  ),
                ),
              ),
            );
          },
        ),
      );
}
