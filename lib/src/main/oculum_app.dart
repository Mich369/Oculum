part of '../../main.dart';

final ThemeData oculumBaseTheme = ThemeData(
  brightness: Brightness.dark,
  visualDensity: VisualDensity.compact,
  scaffoldBackgroundColor: const Color(0xFF050408),
  colorScheme: const ColorScheme.dark(
    surface: Color(0xFF09070D),
    primary: Color(0xFFE6D8BD),
    secondary: Color(0xFF9E6B2F),
    tertiary: Color(0xFF8F1D2C),
  ),
  useMaterial3: true,
  fontFamily: 'Segoe UI',
  splashFactory: NoSplash.splashFactory,
  cardTheme: const CardThemeData(
    elevation: 0,
    margin: EdgeInsets.symmetric(vertical: 6),
  ),
  dividerTheme: const DividerThemeData(
    thickness: 1,
    space: 24,
    color: Color(0xFF302D37),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: const Color(0xFF131118),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: Color(0xFF36313D)),
    ),
  ),
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      minimumSize: const Size(36, 36),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      textStyle: const TextStyle(fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(34, 34),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      textStyle: const TextStyle(fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      minimumSize: const Size(32, 32),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      textStyle: const TextStyle(fontWeight: FontWeight.w600),
    ),
  ),
  chipTheme: ChipThemeData(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    labelPadding: const EdgeInsets.symmetric(horizontal: 4),
    side: const BorderSide(color: Color(0x669E6B2F)),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
  ),
  listTileTheme: const ListTileThemeData(
    dense: true,
    minLeadingWidth: 24,
    horizontalTitleGap: 8,
    contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 0),
  ),
  expansionTileTheme: const ExpansionTileThemeData(
    tilePadding: EdgeInsets.symmetric(horizontal: 10, vertical: 0),
    childrenPadding: EdgeInsets.fromLTRB(10, 0, 10, 8),
  ),
);
final ValueNotifier<ThemeData?> oculumActiveTheme = ValueNotifier(null);

typedef _OculumAppFeedbackPresentation = ({
  ValueNotifier<OculumSheetFeedback?> events,
  OculumFeedbackTarget target,
  ThemeData theme,
  bool visible,
});

class _OculumAppFeedbackScope extends InheritedWidget {
  const _OculumAppFeedbackScope({required this.host, required super.child});

  final _OculumAppFeedbackHostState host;

  @override
  bool updateShouldNotify(_OculumAppFeedbackScope oldWidget) =>
      !identical(host, oldWidget.host);
}

class _OculumAppFeedbackHost extends StatefulWidget {
  const _OculumAppFeedbackHost({required this.child});

  final Widget child;

  @override
  State<_OculumAppFeedbackHost> createState() => _OculumAppFeedbackHostState();
}

class _OculumAppFeedbackHostState extends State<_OculumAppFeedbackHost> {
  _OculumAppFeedbackPresentation? _current;
  _OculumAppFeedbackPresentation? _next;
  bool _pending = false;

  void present(_OculumAppFeedbackPresentation? next) {
    if (!mounted || _next == next) return;
    _next = next;
    if (_pending) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      if (mounted && _current != _next) setState(() => _current = _next);
    });
  }

  void detach(ValueNotifier<OculumSheetFeedback?> owner) {
    if (identical(_next?.events, owner)) present(null);
  }

  @override
  Widget build(BuildContext context) {
    final feedback = _current;
    return _OculumAppFeedbackScope(
      host: this,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (feedback != null && feedback.visible)
            Positioned.fill(
              child: ValueListenableBuilder<bool>(
                valueListenable: oculumGraphicsEnabled,
                builder: (context, graphics, _) {
                  if (!graphics ||
                      oculumThemePresentation.value.motion !=
                          OculumThemeMotion.complete ||
                      MediaQuery.maybeOf(context)?.disableAnimations == true) {
                    return const SizedBox.shrink();
                  }
                  return Theme(
                    data: feedback.theme,
                    child: OculumSheetFeedbackLayer(
                      events: feedback.events,
                      target: feedback.target,
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class OculumThemeScope extends StatelessWidget {
  const OculumThemeScope({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeData?>(
    valueListenable: oculumActiveTheme,
    child: child,
    builder: (context, activeTheme, child) {
      final theme = oculumWithArtButtons(activeTheme ?? oculumBaseTheme);
      final ornaments = theme.extension<OculumGothOrnaments>();
      return Theme(
        data: theme,
        child: ValueListenableBuilder<OculumThemePresentation>(
          valueListenable: oculumThemePresentation,
          child: child,
          builder: (context, presentation, child) =>
              ValueListenableBuilder<OculumCombatThemeState>(
                valueListenable: oculumCombatTheme,
                child: child,
                builder: (context, combat, child) {
                  final combatFamily = combat.automatic
                      ? combat.activeFamily
                      : null;
                  final selectedOrnaments = ornaments?.copyWith(
                    family: combatFamily ?? ornaments.family,
                    themeId: combatFamily == null
                        ? ornaments.themeId
                        : 'element_${combat.elementId}',
                    motion:
                        ornaments.motion &&
                        presentation.motion != OculumThemeMotion.disabled,
                    variant: presentation.variant,
                  );
                  final spec =
                      selectedOrnaments ??
                      const OculumGothOrnaments(
                        family: OculumGothFamily.none,
                        ink: Colors.transparent,
                        accent: Colors.transparent,
                        opacity: 0,
                      );
                  return _OculumAppFeedbackHost(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        OculumGothAmbience(
                          spec: spec,
                          child: Theme(
                            data: theme.copyWith(
                              extensions: [
                                for (final extension in theme.extensions.values)
                                  if (extension is! OculumGothOrnaments)
                                    extension,
                                ?selectedOrnaments,
                              ],
                            ),
                            child: child!,
                          ),
                        ),
                        const Positioned.fill(
                          child: OculumCustomArtworkLayer(),
                        ),
                        Positioned.fill(
                          child: OculumCombatReactionHost(
                            state: combat,
                            transitionDuration: switch (presentation.motion) {
                              OculumThemeMotion.complete => const Duration(
                                milliseconds: 120,
                              ),
                              OculumThemeMotion.reduced => const Duration(
                                milliseconds: 80,
                              ),
                              OculumThemeMotion.disabled => Duration.zero,
                            },
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
        ),
      );
    },
  );
}

final ValueNotifier<bool> oculumGraphicsEnabled = ValueNotifier(false);

// Both start conservatively until the device preference has been read.
// Missing = Fight only, true = sheet and Fight, false = neither.
final ValueNotifier<bool> oculumFightGraphicsEnabled = ValueNotifier(false);
const _graphicsPreferenceKey = 'oculum.graphicsEnabled';
int _graphicsPreferenceRevision = 0;

void _applyOculumGraphicsPreference(bool? choice) {
  oculumGraphicsEnabled.value = choice ?? false;
  oculumFightGraphicsEnabled.value = choice ?? true;
}

Future<void> loadOculumGraphicsPreference() async {
  final revision = _graphicsPreferenceRevision;
  Object? saved;
  try {
    saved = (await SharedPreferences.getInstance()).get(_graphicsPreferenceKey);
  } catch (_) {
    // An unreadable preference may contain an explicit opt-out.
    return;
  }
  // Startup can continue after a storage timeout. A late read must never
  // undo a choice made in the meantime, or enable effects on malformed data.
  if (revision == _graphicsPreferenceRevision) {
    _applyOculumGraphicsPreference(saved == null ? null : saved == true);
  }
  await loadOculumThemePresentation();
  await oculumCombatTheme.loadPreference();
}

Future<bool> setOculumGraphicsPreference(bool? enabled) async {
  final revision = ++_graphicsPreferenceRevision;
  _applyOculumGraphicsPreference(enabled);
  _configureOculumRuntimeCaches();
  try {
    final prefs = await SharedPreferences.getInstance();
    if (revision != _graphicsPreferenceRevision) return true;
    return enabled == null
        ? await prefs.remove(_graphicsPreferenceKey)
        : await prefs.setBool(_graphicsPreferenceKey, enabled);
  } catch (_) {
    return false;
  }
}

class OculumApp extends StatelessWidget {
  const OculumApp({super.key});

  static final _navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: oculumGraphicsEnabled,
      builder: (context, graphics, _) => MaterialApp(
        title: 'Oculum',
        navigatorKey: _navigatorKey,
        debugShowCheckedModeBanner: false,
        scrollBehavior: const _OculumAdaptiveScrollBehavior(),
        builder: (context, child) {
          Widget typographyContent(BuildContext contentContext) {
            final media = MediaQuery.of(contentContext);
            final compactPhone = media.size.shortestSide < 600;
            final tablet =
                media.size.shortestSide >= 600 && media.size.width < 1100;
            final baseScale = compactPhone
                ? 0.84
                : tablet
                ? 0.92
                : 0.95;
            return MediaQuery(
              data: media.copyWith(
                textScaler: kIsWeb
                    ? OculumWebLayoutScope.textScalerOf(contentContext, baseScale)
                    : TextScaler.linear(baseScale),
              ),
              child: eiva_probe.FightMotionScope(
                sheetGraphics: graphics,
                fightGraphics: oculumFightGraphicsEnabled,
                child: child ?? const SizedBox.shrink(),
              ),
            );
          }

          final content = kIsWeb
              ? OculumWebLayout(child: Builder(builder: typographyContent))
              : typographyContent(context);
          return OculumThemeScope(
            child: OculumPasswordRecoveryHost(
              auth: OculumAuthService.instance,
              navigatorKey: _navigatorKey,
              child: content,
            ),
          );
        },
        theme: oculumWithArtButtons(oculumBaseTheme),
        home: const OculumStartupPreloader(),
      ),
    );
  }
}

class OculumStartupPreloader extends StatefulWidget {
  const OculumStartupPreloader({super.key});

  @override
  State<OculumStartupPreloader> createState() => _OculumStartupPreloaderState();
}

class _OculumStartupPreloaderState extends State<OculumStartupPreloader>
    with SingleTickerProviderStateMixin {
  double progress = 0.02;
  String label = 'Preparazione Oculum...';
  bool ready = false;
  bool preloadStarted = false;
  OculumStartupRole? selectedRole;
  OculumStartupRole? hoveredRole;
  late final AnimationController _homeArtworkAnimation;

  @override
  void initState() {
    super.initState();
    _homeArtworkAnimation = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 30),
    )..repeat();
  }

  @override
  void dispose() {
    _homeArtworkAnimation.dispose();
    super.dispose();
  }

  Future<void> startPreload() async {
    if (selectedRole == null || preloadStarted) return;
    preloadStarted = true;
    oculumProfileMark('startup_preload');
    try {
      await preloadOculumStartupServices(
        onProgress: (nextProgress, nextLabel) {
          if (!mounted) return;
          setState(() {
            progress = nextProgress.clamp(0.0, 1.0).toDouble();
            label = nextLabel;
          });
        },
      );
    } catch (error, stackTrace) {
      debugPrint('Oculum startup preload recovered: $error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        progress = 0.94;
        label = 'Avvio in modalita locale...';
      });
    }

    if (!mounted) return;
    _homeArtworkAnimation.stop();
    setState(() {
      progress = 1;
      label = 'Apertura scheda...';
    });
    await Future<void>.delayed(const Duration(milliseconds: 80));
    if (!mounted) return;
    oculumProfileMark('home_initial_build');
    setState(() => ready = true);
  }

  @override
  Widget build(BuildContext context) {
    if (ready) return const OculumHomePage();
    if (selectedRole == null) return startupRoleChoice(context);

    final percent = (progress * 100).clamp(0, 100).round();
    return Scaffold(
      backgroundColor: const Color(0xFF050408),
      body: RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            OculumWatchingEyes(
              animation: _homeArtworkAnimation,
              reverseGaze: selectedRole == OculumStartupRole.master,
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.remove_red_eye,
                        color: Color(0xFFE6D8BD),
                        size: 48,
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'OCULUM',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFFE6D8BD),
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TweenAnimationBuilder<double>(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        tween: Tween<double>(end: progress),
                        builder: (context, value, _) {
                          return LinearProgressIndicator(
                            value: value,
                            minHeight: 8,
                            color: const Color(0xFFC9A44C),
                            backgroundColor: const Color(0xFF2A241E),
                            borderRadius: BorderRadius.circular(8),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '$percent%',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFC9A44C),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 140),
                        child: Text(
                          label,
                          key: ValueKey<String>(label),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFE8DCC2),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget startupRoleChoice(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050408),
      body: Stack(
        fit: StackFit.expand,
        children: [
          OculumWatchingEyes(
            animation: _homeArtworkAnimation,
            reverseGaze: selectedRole == OculumStartupRole.master,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.remove_red_eye,
                        color: Color(0xFFE6D8BD),
                        size: 54,
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'OCULUM',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFFE6D8BD),
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0,
                        ),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        onPressed: () {
                          setState(() {
                            selectedRole = OculumStartupRole.player;
                            oculumStartupRole = OculumStartupRole.player;
                          });
                          unawaited(startPreload());
                        },
                        icon: const Icon(Icons.person),
                        label: const Text('Player'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFE6D8BD),
                          foregroundColor: const Color(0xFF050408),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 10),
                      MouseRegion(
                        onEnter: (_) => setState(
                          () => hoveredRole = OculumStartupRole.master,
                        ),
                        onExit: (_) => setState(() => hoveredRole = null),
                        child: OutlinedButton.icon(
                          onPressed: () {
                            setState(() {
                              selectedRole = OculumStartupRole.master;
                              oculumStartupRole = OculumStartupRole.master;
                            });
                            unawaited(startPreload());
                          },
                          icon: const Icon(Icons.auto_awesome),
                          label: const Text('Master'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFE6D8BD),
                            side: const BorderSide(color: Color(0xFFE6D8BD)),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OculumAdaptiveScrollBehavior extends MaterialScrollBehavior {
  const _OculumAdaptiveScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const <PointerDeviceKind>{
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.unknown,
  };

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    final platform = getPlatform(context);
    if (platform == TargetPlatform.windows ||
        platform == TargetPlatform.macOS ||
        platform == TargetPlatform.linux) {
      return const ClampingScrollPhysics();
    }
    return const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  }
}

// =====================================================
