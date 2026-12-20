import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'oculum_goth_ornaments.dart';
import 'oculum_theme_presentation.dart';
import 'oculum_theme_relic.dart';
import 'oculum_element_ambient_art.dart';
import 'oculum_theme_identity.dart';
import 'oculum_monster_theme.dart';
import 'oculum_theme_asset_packs.dart';

enum OculumThemeFrameRole { panel, portrait, statistics }

/// Frames are real transparent assets. The reading and touch layer owns layout;
/// the artwork occupies existing margins and cannot change layout or hit-test.
class OculumThemeSheetFrame extends StatelessWidget {
  const OculumThemeSheetFrame({
    super.key,
    required this.child,
    this.role = OculumThemeFrameRole.panel,
    this.sheetId = '',
  });
  final Widget child;
  final OculumThemeFrameRole role;
  final String sheetId;

  @override
  Widget build(BuildContext context) {
    final spec = Theme.of(context).extension<OculumGothOrnaments>();
    if (spec == null || spec.themeId.isEmpty || spec.opacity <= 0) return child;
    return AnimatedBuilder(
      animation: Listenable.merge([
        oculumThemePresentation,
        oculumSheetRelicSelections,
        oculumSheetMonsterThemes,
      ]),
      child: child,
      builder: (context, child) {
        final presentation = oculumThemePresentationForSheet(sheetId);
        final monster = oculumMonsterThemeById(presentation.artPackId);
        final pack = oculumResolveThemeArt(spec, presentation);
        return LayoutBuilder(
          builder: (context, constraints) {
            final mobile = MediaQuery.sizeOf(context).width < 600;
            final compact = role != OculumThemeFrameRole.panel;
            final name = compact
                ? role.name
                : mobile
                ? 'mobile'
                : 'panel';
            const slice = Rect.fromLTRB(128, 64, 896, 448);
            // The fixed corners must fit in the panel's existing gutter.
            // At scale 4 the 128px side occupied 32 logical pixels and
            // crossed labels/bars whose padding is only 14 logical pixels.
            final scale = math.max(
              compact ? 128 / 5 : 128 / 10,
              math.max(
                256 / math.max(1, constraints.maxWidth),
                128 / math.max(1, constraints.maxHeight),
              ),
            );
            final variant = presentation.variant.name;
            return Stack(
              fit: StackFit.passthrough,
              clipBehavior: Clip.none,
              children: [
                child!,
                Positioned.fill(
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: RepaintBoundary(
                        child: Opacity(
                          opacity: presentation.relicOpacity,
                          child: Image.asset(
                            pack.identityFrame,
                            color: monster?.accent,
                            colorBlendMode: monster == null
                                ? null
                                : BlendMode.modulate,
                            key: ValueKey(
                              'theme-sheet-frame-${pack.id}-$name-$variant',
                            ),
                            scale: scale,
                            centerSlice: Rect.fromLTRB(
                              slice.left / scale,
                              slice.top / scale,
                              slice.right / scale,
                              slice.bottom / scale,
                            ),
                            fit: BoxFit.fill,
                            // Keep native pixels for nine-slice geometry. These
                            // shared small PNGs decode once in Flutter's cache.
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class OculumThemeSheetBackdrop extends StatelessWidget {
  const OculumThemeSheetBackdrop({
    super.key,
    required this.child,
    this.sheetId = '',
    this.paintScene = true,
  });
  final Widget child;
  final String sheetId;
  final bool paintScene;
  @override
  Widget build(BuildContext context) => !paintScene
      ? child
      : Stack(
          fit: StackFit.passthrough,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: .30,
                  child: OculumThemeSheetScene(
                    fillArea: true,
                    sheetId: sheetId,
                  ),
                ),
              ),
            ),
            child,
          ],
        );
}

/// Chooses one source before resolving the image, including on rotation.
/// A fight wallpaper is deliberately different: the Master uses the wide art.
class OculumPairedMonsterScene extends StatelessWidget {
  const OculumPairedMonsterScene({super.key, required this.theme});
  final OculumMonsterTheme theme;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final portrait = box.hasBoundedHeight && box.maxHeight > box.maxWidth;
      final cropWide = portrait && theme.hasCenteredPanorama;
      final source = portrait && !cropWide
          ? theme.illustrationMobile
          : theme.illustration;
      if (source == null) return const SizedBox.shrink();
      final focus = portrait ? null : theme.desktopSubjectFocus;
      final dpr = MediaQuery.devicePixelRatioOf(context);
      // A cropped landscape needs more source pixels across the long axis.
      final limit = portrait && !cropWide ? 960 : 1672;
      final extent = cropWide ? box.maxHeight : box.maxWidth;
      final pixels = extent.isFinite
          ? (extent * dpr).ceil().clamp(1, limit)
          : limit;
      return Image(
        image: ResizeImage(
          AssetImage(source),
          width: pixels,
          policy: ResizeImagePolicy.fit,
        ),
        fit: BoxFit.cover,
        alignment: focus == null
            ? Alignment.center
            : Alignment(focus.dx * 2 - 1, focus.dy * 2 - 1),
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    },
  );
}

/// A backdrop scene adds no layout space. The loop spends most of its time
/// motionless and rebuilds only a Transform, never the functional sheet.
class OculumThemeSheetScene extends StatefulWidget {
  const OculumThemeSheetScene({
    super.key,
    this.fillArea = false,
    this.sheetId = '',
  });
  final bool fillArea;
  final String sheetId;
  @override
  State<OculumThemeSheetScene> createState() => _OculumThemeSheetSceneState();
}

class _OculumThemeSheetSceneState extends State<OculumThemeSheetScene>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 28),
  );
  bool foreground = true;
  bool visible = true;
  ScrollPosition? scrollPosition;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    oculumThemePresentation.addListener(_updateMotion);
    oculumSheetRelicSelections.addListener(_updateMotion);
    oculumSheetMonsterThemes.addListener(_updateMotion);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextPosition = Scrollable.maybeOf(context)?.position;
    if (nextPosition != scrollPosition) {
      scrollPosition?.removeListener(_checkVisibility);
      scrollPosition = nextPosition;
      scrollPosition?.addListener(_checkVisibility);
    }
    // Visible image widgets resolve their own correctly sized providers.
    // Legacy warmups retained unused frames and full-resolution scene copies.
    _updateMotion();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    _updateMotion();
  }

  void _updateMotion() {
    if (!mounted) return;
    final spec = Theme.of(context).extension<OculumGothOrnaments>();
    final presentation = oculumThemePresentationForSheet(widget.sheetId);
    final staticScene =
        spec != null &&
        (oculumThemeStoryIds.contains(
              oculumResolveThemeArt(spec, presentation).id,
            ) ||
            oculumMonsterThemeById(presentation.artPackId) != null);
    final enabled =
        !staticScene &&
        spec != null &&
        spec.motion &&
        spec.opacity > 0 &&
        foreground &&
        visible &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context) &&
        oculumThemePresentationForSheet(widget.sheetId).motion !=
            OculumThemeMotion.disabled;
    if (enabled && !clock.isAnimating) clock.repeat();
    if (!enabled && clock.isAnimating) clock.stop();
  }

  void _checkVisibility() {
    final box = context.findRenderObject();
    if (box is RenderBox && box.attached && box.hasSize) {
      final offset = box.localToGlobal(Offset.zero);
      final next =
          offset.dy + box.size.height > 0 &&
          offset.dy < MediaQuery.sizeOf(context).height;
      if (next != visible) {
        visible = next;
        _updateMotion();
      }
    }
  }

  @override
  void dispose() {
    scrollPosition?.removeListener(_checkVisibility);
    oculumThemePresentation.removeListener(_updateMotion);
    oculumSheetRelicSelections.removeListener(_updateMotion);
    oculumSheetMonsterThemes.removeListener(_updateMotion);
    WidgetsBinding.instance.removeObserver(this);
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spec = Theme.of(context).extension<OculumGothOrnaments>();
    if (spec == null || spec.themeId.isEmpty || spec.opacity <= 0) {
      return const SizedBox(height: 8);
    }
    return AnimatedBuilder(
      animation: Listenable.merge([
        oculumThemePresentation,
        oculumSheetRelicSelections,
        oculumSheetMonsterThemes,
      ]),
      builder: (context, _) {
        final sheetPresentation = oculumThemePresentationForSheet(
          widget.sheetId,
        );
        final monster = oculumMonsterThemeById(sheetPresentation.artPackId);
        final selectedPack = oculumResolveThemeArt(spec, sheetPresentation);
        if (monster == null && oculumThemeStoryIds.contains(selectedPack.id)) {
          return SizedBox(
            key: ValueKey('theme-sheet-scene-${selectedPack.id}'),
            height: widget.fillArea ? double.infinity : 8,
          );
        }
        if (monster != null) {
          if (monster.illustration != null) {
            final preserveFraming =
                widget.fillArea && monster.preserveIllustrationFraming;
            return SizedBox(
              key: ValueKey('monster-scene-${monster.id}'),
              height: widget.fillArea ? double.infinity : 112,
              width: double.infinity,
              child: IgnorePointer(
                child:
                    widget.fillArea &&
                        (monster.hasPairedScene || monster.hasCenteredPanorama)
                    ? OculumPairedMonsterScene(theme: monster)
                    : Image.asset(
                        monster.illustration!,
                        fit: widget.fillArea && !preserveFraming
                            ? BoxFit.cover
                            : BoxFit.contain,
                        alignment: preserveFraming
                            ? Alignment.centerRight
                            : Alignment.bottomRight,
                        cacheWidth: 1440,
                      ),
              ),
            );
          }
          return SizedBox(
            key: ValueKey('monster-scene-${monster.id}'),
            height: widget.fillArea ? double.infinity : 112,
            child: IgnorePointer(
              child: Align(
                alignment: Alignment.bottomRight,
                child: Opacity(
                  opacity: sheetPresentation.relicOpacity,
                  child: SizedBox(
                    width: widget.fillArea ? 260 : 110,
                    height: widget.fillArea ? 310 : 112,
                    child: OculumMonsterRelic(theme: monster),
                  ),
                ),
              ),
            ),
          );
        }
        final pack = oculumResolveThemeArt(spec, sheetPresentation);
        final variant = sheetPresentation.variant.name;
        final mobile = MediaQuery.sizeOf(context).width < 600;
        final element = oculumElementForArtPack(pack.id);
        final identity = oculumThemeIdentities[pack.id];
        final animated =
            spec.motion &&
            sheetPresentation.motion != OculumThemeMotion.disabled &&
            !MediaQuery.disableAnimationsOf(context);
        final height = (mobile ? 52.0 : 96.0) * sheetPresentation.relicScale;
        return SizedBox(
          key: ValueKey('theme-sheet-scene-${pack.id}'),
          height: widget.fillArea ? double.infinity : height,
          width: double.infinity,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: ClipRect(
                child: RepaintBoundary(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Image.asset(
                          pack.frame('separator', variant: variant),
                          height: 12,
                          width: double.infinity,
                          fit: BoxFit.fill,
                          cacheWidth: 768,
                          opacity: const AlwaysStoppedAnimation(.3),
                        ),
                      ),
                      AnimatedBuilder(
                        animation: clock,
                        child: Opacity(
                          opacity: sheetPresentation.relicOpacity,
                          child: Image.asset(
                            oculumMonsterArtworkAsset(
                              pack.scene(mobile: mobile, variant: variant),
                            )!,
                            // Wide decorative strips must never be enlarged
                            // to cover a tall sheet: that crops the artwork
                            // into a blurred block behind the reading area.
                            fit: BoxFit.contain,
                            alignment: Alignment.bottomRight,
                            cacheWidth: mobile ? 640 : 1024,
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
                        builder: (context, child) {
                          _checkVisibility();
                          if (element != null) return child!;
                          final phase = clock.value < .78
                              ? 0.0
                              : math.sin((clock.value - .78) / .22 * math.pi);
                          final amount =
                              sheetPresentation.motion ==
                                  OculumThemeMotion.reduced
                              ? .5
                              : 1.5;
                          return Transform.translate(
                            offset: Offset(0, -phase * amount),
                            child: child,
                          );
                        },
                      ),
                      if (animated && identity?.motion != 'none')
                        Positioned.fill(
                          child: CustomPaint(
                            key: ValueKey(
                              'element-ambient-${element ?? pack.id}',
                            ),
                            painter: OculumElementAmbientPainter(
                              clock: clock,
                              element: element ?? pack.id,
                              motion: identity?.motion,
                              color: spec.accent,
                              reduced:
                                  sheetPresentation.motion ==
                                  OculumThemeMotion.reduced,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
