part of '../../main.dart';

// ignore_for_file: invalid_use_of_protected_member, unused_element

/// Keeps a dialog's controllers alive until its exit transition has finished.
Future<T?> oculumShowDialogUntilClosed<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = DialogRoute<T>(
    context: context,
    builder: builder,
    barrierDismissible: barrierDismissible,
    barrierColor: Theme.of(context).dialogTheme.barrierColor ?? Colors.black54,
    themes: InheritedTheme.capture(from: context, to: navigator.context),
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  );
  final result = await navigator.push<T>(route);
  await route.completed;
  return result;
}

double oculumThemeContrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = max(l1, l2);
  final darker = min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

final List<TextInputFormatter> oculumNonNegativeIntegerFormatters =
    List<TextInputFormatter>.unmodifiable(<TextInputFormatter>[
      TextInputFormatter.withFunction((oldValue, newValue) {
        return RegExp(r'^\d*$').hasMatch(newValue.text) ? newValue : oldValue;
      }),
    ]);

Color oculumReadableThemeColor(
  Color color,
  Color background, {
  double minRatio = 4.5,
}) {
  var candidate = color.withValues(alpha: 1);
  if (oculumThemeContrastRatio(
        Color.alphaBlend(color, background),
        background,
      ) >=
      minRatio) {
    return color;
  }

  final backgroundIsLight = background.computeLuminance() > 0.42;
  var hsl = HSLColor.fromColor(candidate);
  for (var i = 0; i < 16; i++) {
    final nextLightness = backgroundIsLight
        ? (hsl.lightness - 0.055).clamp(0.0, 1.0)
        : (hsl.lightness + 0.055).clamp(0.0, 1.0);
    hsl = hsl.withLightness(nextLightness);
    candidate = hsl.toColor();
    if (oculumThemeContrastRatio(candidate, background) >= minRatio) {
      return candidate;
    }
  }

  final blackRatio = oculumThemeContrastRatio(Colors.black, background);
  final whiteRatio = oculumThemeContrastRatio(Colors.white, background);
  return whiteRatio >= blackRatio ? Colors.white : Colors.black;
}

/// Preserves the theme's hue while keeping text readable on page and panel layers.
Color oculumReadableThemeColorOnLayers(
  Color preferred,
  Iterable<Color> backgrounds, {
  double minRatio = 4.5,
}) {
  final layers = backgrounds.toList(growable: false);
  if (layers.isEmpty) return preferred;
  bool readable(Color color) => layers.every(
    (background) =>
        oculumThemeContrastRatio(
          Color.alphaBlend(color, background),
          background,
        ) >=
        minRatio,
  );
  final opaque = preferred.withValues(alpha: 1);
  if (readable(opaque)) return opaque;
  final original = HSLColor.fromColor(opaque);
  for (var step = 1; step <= 20; step++) {
    final delta = step * .025;
    for (final lightness in [
      (original.lightness + delta).clamp(0.0, 1.0),
      (original.lightness - delta).clamp(0.0, 1.0),
    ]) {
      final candidate = original.withLightness(lightness).toColor();
      if (readable(candidate)) return candidate;
    }
  }
  double score(Color color) => layers
      .map((layer) => oculumThemeContrastRatio(color, layer))
      .reduce((left, right) => left < right ? left : right);
  return score(Colors.white) >= score(Colors.black)
      ? Colors.white
      : Colors.black;
}

/// Shared by the sheet and the navigator, including dialogs and popup routes.
ThemeData oculumBuildPaletteTheme({
  required ThemeData base,
  required Color primary,
  required Color secondary,
  required Color accent,
  required Color surface,
  required Color background,
  required String fontFamily,
  OculumGothFamily buttonFamily = OculumGothFamily.none,
  Color buttonInk = Colors.transparent,
  double buttonDecorationOpacity = 0,
  OculumThemeVariant themeVariant = OculumThemeVariant.still,
}) {
  final textLayers = <Color>[surface, background];
  final text = oculumReadableThemeColorOnLayers(primary, textLayers);
  final highlight = oculumReadableThemeColorOnLayers(accent, textLayers);
  final onHighlight = oculumReadableThemeColor(primary, highlight);
  final raisedSurface = Color.lerp(surface, primary, .035)!;
  final onRaisedSurface = oculumReadableThemeColorOnLayers(primary, <Color>[
    raisedSurface,
    background,
  ]);
  final disabledText = oculumReadableThemeColorOnLayers(
    primary.withValues(alpha: .72),
    textLayers,
    minRatio: 3,
  );
  final highlightBorder = oculumReadableThemeColorOnLayers(
    accent,
    textLayers,
    minRatio: 3,
  );
  final controlShape = OculumButtonFrame(
    family: buttonFamily,
    ink: buttonInk,
    accent: highlight,
    opacity: buttonDecorationOpacity,
    variant: themeVariant,
    borderRadius: BorderRadius.circular(10),
  );
  final textControlShape = OculumButtonFrame(
    family: buttonFamily,
    ink: buttonInk,
    accent: highlight,
    opacity: buttonDecorationOpacity,
    variant: themeVariant,
    borderRadius: BorderRadius.circular(10),
  );
  final controlOverlay = WidgetStateProperty.resolveWith<Color?>((states) {
    if (states.contains(WidgetState.disabled)) return Colors.transparent;
    if (states.contains(WidgetState.pressed)) {
      return highlight.withValues(alpha: .18);
    }
    if (states.contains(WidgetState.hovered) ||
        states.contains(WidgetState.focused)) {
      return highlight.withValues(alpha: .10);
    }
    return Colors.transparent;
  });
  final error = oculumReadableThemeColorOnLayers(
    base.colorScheme.error,
    textLayers,
  );
  final scheme = base.colorScheme.copyWith(
    surface: surface,
    surfaceContainerLowest: background,
    surfaceContainerLow: surface,
    surfaceContainer: surface,
    surfaceContainerHigh: raisedSurface,
    surfaceContainerHighest: raisedSurface,
    onSurface: text,
    onSurfaceVariant: text,
    primary: highlight,
    onPrimary: onHighlight,
    primaryContainer: secondary,
    onPrimaryContainer: oculumReadableThemeColor(primary, secondary),
    secondary: highlight,
    onSecondary: onHighlight,
    secondaryContainer: secondary,
    onSecondaryContainer: oculumReadableThemeColor(primary, secondary),
    tertiary: highlight,
    onTertiary: onHighlight,
    outline: highlightBorder,
    outlineVariant: highlightBorder.withValues(alpha: .58),
    surfaceTint: Colors.transparent,
    error: error,
    onError: oculumReadableThemeColor(primary, error),
  );
  final textTheme = base.textTheme.apply(
    fontFamily: fontFamily,
    bodyColor: text,
    displayColor: text,
  );
  final paletteTheme = base.copyWith(
    colorScheme: scheme,
    primaryColor: highlight,
    primaryColorLight: highlight,
    primaryColorDark: secondary,
    secondaryHeaderColor: secondary,
    unselectedWidgetColor: text.withValues(alpha: .7),
    tabBarTheme: base.tabBarTheme.copyWith(
      indicatorColor: highlight,
      labelColor: highlight,
      unselectedLabelColor: text,
      labelStyle: textTheme.labelLarge,
      unselectedLabelStyle: textTheme.labelLarge,
    ),
    scaffoldBackgroundColor: background,
    canvasColor: surface,
    cardColor: surface,
    disabledColor: disabledText,
    focusColor: highlight.withValues(alpha: .16),
    hoverColor: highlight.withValues(alpha: .11),
    dividerColor: highlight.withValues(alpha: .25),
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    iconTheme: IconThemeData(color: text),
    appBarTheme: base.appBarTheme.copyWith(
      backgroundColor: background,
      foregroundColor: text,
      surfaceTintColor: Colors.transparent,
      iconTheme: IconThemeData(color: text),
      actionsIconTheme: IconThemeData(color: highlight),
      titleTextStyle: textTheme.titleLarge,
    ),
    navigationBarTheme: base.navigationBarTheme.copyWith(
      backgroundColor: surface,
      indicatorColor: secondary,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>((states) {
        return textTheme.labelMedium?.copyWith(
          color: states.contains(WidgetState.selected) ? highlight : text,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith<IconThemeData?>((states) {
        return IconThemeData(
          color: states.contains(WidgetState.selected) ? highlight : text,
        );
      }),
    ),
    navigationRailTheme: base.navigationRailTheme.copyWith(
      backgroundColor: background,
      indicatorColor: secondary,
      selectedIconTheme: IconThemeData(color: highlight),
      unselectedIconTheme: IconThemeData(color: text),
      selectedLabelTextStyle: textTheme.labelMedium?.copyWith(color: highlight),
      unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(color: text),
    ),
    drawerTheme: base.drawerTheme.copyWith(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: controlShape,
    ),
    dialogTheme: base.dialogTheme.copyWith(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: textTheme.titleLarge,
      contentTextStyle: textTheme.bodyMedium,
      shape: controlShape.copyWith(
        side: BorderSide(color: highlightBorder.withValues(alpha: .72)),
        borderRadius: BorderRadius.circular(16),
      ),
    ),
    popupMenuTheme: base.popupMenuTheme.copyWith(
      color: surface,
      surfaceTintColor: Colors.transparent,
      textStyle: textTheme.bodyMedium,
      shape: controlShape.copyWith(
        side: BorderSide(color: highlightBorder.withValues(alpha: .72)),
        borderRadius: BorderRadius.circular(12),
      ),
    ),
    bottomSheetTheme: base.bottomSheetTheme.copyWith(
      backgroundColor: surface,
      modalBackgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: controlShape,
    ),
    tooltipTheme: base.tooltipTheme.copyWith(
      decoration: BoxDecoration(
        color: surface,
        border: Border.all(color: highlight),
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: textTheme.bodySmall,
    ),
    snackBarTheme: base.snackBarTheme.copyWith(
      backgroundColor: surface,
      contentTextStyle: textTheme.bodyMedium,
      actionTextColor: highlight,
      shape: controlShape,
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      filled: true,
      fillColor: surface,
      labelStyle: textTheme.bodyMedium,
      hintStyle: textTheme.bodyMedium?.copyWith(color: text),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: highlightBorder.withValues(alpha: .84)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: highlight, width: 1.5),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: highlight,
      selectionColor: highlight.withValues(alpha: .3),
      selectionHandleColor: highlight,
    ),
    dividerTheme: base.dividerTheme.copyWith(
      color: highlight.withValues(alpha: .25),
    ),
    cardTheme: base.cardTheme.copyWith(
      color: surface,
      surfaceTintColor: Colors.transparent,
      shape: controlShape,
    ),
    listTileTheme: base.listTileTheme.copyWith(
      textColor: text,
      iconColor: highlight,
    ),
    expansionTileTheme: base.expansionTileTheme.copyWith(
      textColor: text,
      collapsedTextColor: text,
      iconColor: highlight,
      collapsedIconColor: highlight,
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: surface,
      selectedColor: secondary,
      labelStyle: textTheme.bodyMedium,
      side: BorderSide(color: highlightBorder.withValues(alpha: .84)),
    ),
    checkboxTheme: base.checkboxTheme.copyWith(
      checkColor: WidgetStatePropertyAll<Color>(onHighlight),
      fillColor: WidgetStateProperty.resolveWith<Color?>((states) {
        return states.contains(WidgetState.selected)
            ? highlight
            : Colors.transparent;
      }),
      side: BorderSide(color: highlightBorder, width: 1.25),
    ),
    radioTheme: base.radioTheme.copyWith(
      fillColor: WidgetStateProperty.resolveWith<Color?>((states) {
        return states.contains(WidgetState.selected) ? highlight : text;
      }),
    ),
    switchTheme: base.switchTheme.copyWith(
      thumbColor: WidgetStateProperty.resolveWith<Color?>((states) {
        return states.contains(WidgetState.selected) ? onHighlight : text;
      }),
      trackColor: WidgetStateProperty.resolveWith<Color?>((states) {
        return states.contains(WidgetState.selected)
            ? highlight
            : highlightBorder.withValues(alpha: .35);
      }),
      trackOutlineColor: WidgetStatePropertyAll<Color>(highlightBorder),
    ),
    sliderTheme: base.sliderTheme.copyWith(
      activeTrackColor: highlight,
      inactiveTrackColor: highlightBorder.withValues(alpha: .42),
      thumbColor: highlight,
      overlayColor: highlight.withValues(alpha: .20),
      valueIndicatorColor: highlight,
      valueIndicatorTextStyle: textTheme.labelMedium?.copyWith(
        color: onHighlight,
      ),
    ),
    progressIndicatorTheme: base.progressIndicatorTheme.copyWith(
      color: highlight,
      linearTrackColor: highlightBorder.withValues(alpha: .28),
      circularTrackColor: highlightBorder.withValues(alpha: .28),
    ),
    scrollbarTheme: base.scrollbarTheme.copyWith(
      thumbColor: WidgetStatePropertyAll<Color>(highlightBorder),
      trackColor: WidgetStatePropertyAll<Color>(
        highlightBorder.withValues(alpha: .18),
      ),
      trackBorderColor: WidgetStatePropertyAll<Color>(
        highlightBorder.withValues(alpha: .35),
      ),
      radius: const Radius.circular(8),
      thickness: const WidgetStatePropertyAll<double>(5),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: (base.iconButtonTheme.style ?? const ButtonStyle()).merge(
        ButtonStyle(
          shape: WidgetStatePropertyAll<OutlinedBorder>(controlShape),
          overlayColor: controlOverlay,
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: (base.elevatedButtonTheme.style ?? const ButtonStyle())
          .merge(
            ElevatedButton.styleFrom(
              foregroundColor: onRaisedSurface,
              backgroundColor: raisedSurface,
              shape: controlShape,
              side: BorderSide(color: highlight.withValues(alpha: .4)),
              overlayColor: highlight.withValues(alpha: .12),
              animationDuration: const Duration(milliseconds: 140),
            ),
          )
          .copyWith(
            // ButtonStyle.merge keeps the base weight-only style. Explicitly
            // inherit the user's font for raised controls and their dialogs too.
            textStyle: WidgetStatePropertyAll(
              textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: (base.textButtonTheme.style ?? const ButtonStyle())
          .merge(
            TextButton.styleFrom(
              foregroundColor: highlight,
              textStyle: textTheme.labelLarge,
              shape: textControlShape,
            ),
          )
          .copyWith(textStyle: WidgetStatePropertyAll(textTheme.labelLarge)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: text,
        side: BorderSide(color: highlight.withValues(alpha: .55)),
        shape: controlShape.copyWith(
          side: BorderSide(color: highlight.withValues(alpha: .55)),
        ),
        minimumSize: const Size(44, 40),
        backgroundColor: raisedSurface,
        textStyle: textTheme.labelLarge,
        animationDuration: const Duration(milliseconds: 140),
      ).copyWith(overlayColor: controlOverlay),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: highlight,
        foregroundColor: onHighlight,
        shape: controlShape,
        minimumSize: const Size(44, 40),
        textStyle: textTheme.labelLarge,
        animationDuration: const Duration(milliseconds: 140),
      ),
    ),
  );
  return oculumWithArtButtons(paletteTheme);
}

class _OculumModelTextField extends StatefulWidget {
  const _OculumModelTextField({
    super.key,
    required this.initialValue,
    required this.onChanged,
    required this.onEdited,
    required this.onRefreshRequested,
    required this.decoration,
    required this.style,
    required this.linguaInglese,
    this.maxLines = 1,
    this.enableCommandAutocomplete = true,
    this.liveRefresh = false,
    this.keyboardType,
    this.inputFormatters,
    this.onCommandHelpRequested,
    this.commandPreviewBuilder,
    this.commandSuggestionBuilder,
    this.previewDelay = Duration.zero,
    this.diaryCatalogue,
  });

  final String initialValue;
  final void Function(String) onChanged;
  final VoidCallback onEdited;
  final VoidCallback onRefreshRequested;
  final InputDecoration decoration;
  final TextStyle style;
  final bool linguaInglese;
  final int maxLines;
  final bool enableCommandAutocomplete;
  final bool liveRefresh;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final Future<String?> Function(String currentText)? onCommandHelpRequested;
  final String Function(String text)? commandPreviewBuilder;
  final List<String> Function(String text)? commandSuggestionBuilder;
  final Duration previewDelay;
  final List<DiaryEntity>? diaryCatalogue;

  @override
  State<_OculumModelTextField> createState() => _OculumModelTextFieldState();
}

class _OculumSectionTitle extends StatelessWidget {
  const _OculumSectionTitle({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

class _OculumModelTextFieldState extends State<_OculumModelTextField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  bool _dirtySinceRefresh = false;
  Timer? _previewTimer;
  final Map<String, DiaryEntity> _rememberedDiaryLinks = {};

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
    _rememberDiaryLinks(widget.initialValue);
    _focusNode = FocusNode();
    _focusNode.addListener(_handleFocusChanged);
  }

  @override
  void didUpdateWidget(covariant _OculumModelTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focusNode.hasFocus && widget.initialValue != _controller.text) {
      _controller.text = widget.initialValue;
    }
  }

  @override
  void dispose() {
    _previewTimer?.cancel();
    _focusNode.removeListener(_handleFocusChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _handleFocusChanged() {
    if (!_focusNode.hasFocus && _dirtySinceRefresh) {
      _refreshParent();
    }
  }

  void _refreshParent() {
    _dirtySinceRefresh = false;
    widget.onRefreshRequested();
  }

  void _notifyEdited() {
    if (widget.diaryCatalogue != null) {
      final cursor = _controller.selection.baseOffset.clamp(
        0,
        _controller.text.length,
      );
      _rememberDiaryLinks(
        _controller.text.substring((cursor - 512).clamp(0, cursor), cursor),
      );
    }
    widget.onChanged(_controller.text);
    widget.onEdited();
    _dirtySinceRefresh = true;
    if (mounted &&
        (widget.commandPreviewBuilder != null ||
            widget.commandSuggestionBuilder != null ||
            widget.diaryCatalogue != null)) {
      _previewTimer?.cancel();
      if (widget.previewDelay == Duration.zero) {
        setState(() {});
      } else {
        _previewTimer = Timer(widget.previewDelay, () {
          if (mounted) setState(() {});
        });
      }
    }
    if (widget.liveRefresh) {
      _refreshParent();
    }
  }

  void _insertSuggestion(String suggestion) {
    final value = _controller.value;
    final cursor = value.selection.baseOffset < 0
        ? value.text.length
        : value.selection.baseOffset.clamp(0, value.text.length);
    final before = value.text.substring(0, cursor);
    final atIndex = before.lastIndexOf('@');
    final start = atIndex >= 0 ? atIndex : cursor;
    final nextText = value.text.replaceRange(start, cursor, suggestion);
    _controller.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: start + suggestion.length),
    );
    _notifyEdited();
  }

  void _insertDiarySuggestion(String suggestion) {
    _rememberDiaryLinks(suggestion);
    final inserted = diaryInsertLink(
      _controller.text,
      _controller.selection.baseOffset,
      suggestion,
    );
    if (inserted == null) return;
    _controller.value = TextEditingValue(
      text: inserted.text,
      selection: TextSelection.collapsed(offset: inserted.cursor),
    );
    _notifyEdited();
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (!widget.enableCommandAutocomplete ||
        event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.tab) {
      return KeyEventResult.ignored;
    }

    final completed = oculumApplyCommandAutocomplete(
      _controller,
      linguaInglese: widget.linguaInglese,
    );
    if (!completed) return KeyEventResult.ignored;

    _notifyEdited();
    return KeyEventResult.handled;
  }

  void _rememberDiaryLinks(String text) {
    if (widget.diaryCatalogue == null) return;
    for (final entity in diaryEntitiesFromLinks([text])) {
      _rememberedDiaryLinks[entity.id] = entity;
    }
  }

  @override
  Widget build(BuildContext context) {
    final multiline = widget.maxLines > 1;

    final helpCallback = widget.onCommandHelpRequested;
    final decorated = helpCallback == null
        ? widget.decoration
        : widget.decoration.copyWith(
            suffixIcon: IconButton(
              tooltip: 'Manuale dei comandi',
              icon: const Icon(Icons.menu_book_outlined),
              onPressed: () async {
                final inserted = await helpCallback(_controller.text);
                if (!mounted || inserted == null) return;
                _controller.value = TextEditingValue(
                  text: inserted,
                  selection: TextSelection.collapsed(offset: inserted.length),
                );
                _notifyEdited();
              },
            ),
          );
    final field = Focus(
      onKeyEvent: _handleKey,
      child: TextField(
        controller: _controller,
        focusNode: _focusNode,
        keyboardType:
            widget.keyboardType ??
            (multiline ? TextInputType.multiline : TextInputType.text),
        inputFormatters: widget.inputFormatters,
        textInputAction: multiline ? TextInputAction.newline : null,
        maxLines: widget.maxLines,
        contextMenuBuilder: (context, editable) => widget.diaryCatalogue == null
            ? AdaptiveTextSelectionToolbar.editableText(
                editableTextState: editable,
              )
            : oculumDiaryContextMenu(
                context,
                editable,
                english: widget.linguaInglese,
                catalogue: widget.diaryCatalogue ?? const [],
                onAssigned: (value) {
                  if (!mounted) return;
                  _controller.value = value;
                  _focusNode.requestFocus();
                  _notifyEdited();
                },
              ),
        onChanged: (_) => _notifyEdited(),
        style: widget.style,
        decoration: decorated,
      ),
    );
    final diarySuggestions = widget.diaryCatalogue == null
        ? const <String>[]
        : diaryLinkCompletions(
            _controller.text,
            _controller.selection.baseOffset,
            [..._rememberedDiaryLinks.values, ...widget.diaryCatalogue!],
          );
    final suggestions =
        widget.commandSuggestionBuilder?.call(_controller.text) ??
        const <String>[];
    final preview = widget.commandPreviewBuilder?.call(_controller.text) ?? '';
    if (diarySuggestions.isEmpty && suggestions.isEmpty && preview.isEmpty) {
      return field;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        field,
        if (diarySuggestions.isNotEmpty) ...[
          const SizedBox(height: 6),
          if (diarySuggestions.length >= diaryCreationLinkTypes.length)
            Text(
              widget.linguaInglese
                  ? 'Choose a role for this name'
                  : 'Scegli il ruolo di questo nome',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final suggestion in diarySuggestions)
                ActionChip(
                  avatar: const Icon(Icons.link, size: 15),
                  label: Text(suggestion),
                  onPressed: () => _insertDiarySuggestion(suggestion),
                ),
            ],
          ),
        ],
        if (suggestions.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final suggestion in suggestions.take(8))
                ActionChip(
                  avatar: const Icon(Icons.add, size: 15),
                  label: Text(suggestion),
                  onPressed: () => _insertSuggestion(suggestion),
                ),
            ],
          ),
        ],
        if (preview.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            preview,
            style: TextStyle(
              color: preview.startsWith('!')
                  ? Colors.redAccent
                  : Colors.white70,
              fontSize: 11.5,
              height: 1.25,
            ),
          ),
        ],
      ],
    );
  }
}

extension _OculumHomeColorsAndBaseWidgets on _OculumHomePageState {
  // COLORI / FILTRI / RGB + LUMINOSITÀ + SATURAZIONE + OPACITÀ
  // =====================================================

  Color defaultElementColor(String element) {
    switch (oculumNormalizeElementId(element)) {
      case 'fuoco':
        return const Color(0xFFFF5A3C);
      case 'gelo':
        return const Color(0xFF9BE7FF);
      case 'acqua':
        return const Color(0xFF44A7FF);
      case 'fulmine':
        return const Color(0xFFFFF06A);
      case 'terra':
        return const Color(0xFF8B6B3E);
      case 'fango':
        return const Color(0xFF887047);
      case 'vento':
        return const Color(0xFF7EE7C8);
      case 'veleno':
        return const Color(0xFF78D64B);
      case 'acido':
        return const Color(0xFFB8FF3C);
      case 'oscuro':
        return const Color(0xFF4C3A78);
      case 'sacro':
        return const Color(0xFFFFE3A3);
      case 'lunare':
        return const Color(0xFFD7B9FF);
      case 'solare':
        return const Color(0xFFFFD36A);
      case 'diabolico':
        return const Color(0xFF8F1D2C);
      case 'angelico':
        return const Color(0xFFFFF3C4);
      case 'psichico':
        return const Color(0xFFFF7CE5);
      case 'spirituale':
        return const Color(0xFFAAD7FF);
      case 'necrotico':
        return const Color(0xFF7D8A55);
      case 'sangue':
        return const Color(0xFFC5283D);
      case 'cenere':
        return const Color(0xFF8D8A82);
      case 'osso':
        return const Color(0xFFE8DEC7);
      case 'cristallo':
        return const Color(0xFFA98BFF);
      case 'lava':
        return const Color(0xFFFF7A1A);
      case 'vapium':
        return const Color(0xFFA7AAB8);
      case 'sogno':
        return const Color(0xFFB6A0FF);
      case 'metallo':
        return const Color(0xFF9AA1AE);
      case 'postea':
        return const Color(0xFF8FB7FF);
      case 'radice':
        return const Color(0xFF55B86B);
      case 'slime':
        return const Color(0xFF63D8FF);
      case 'stella':
        return const Color(0xFFFFF0A8);
      case 'corrotto':
        return const Color(0xFFB65A72);
      case 'nonmorto':
        return const Color(0xFF8EA08A);
      case 'magia':
        return const Color(0xFF8B5CF6);
      case 'energia':
        return const Color(0xFF5CC8FF);
      case 'esplosivo':
        return const Color(0xFFFF7A1A);
      case 'sonoro':
        return const Color(0xFFFF8DD8);
      case 'radiazione':
        return const Color(0xFF9DFF4A);
      case 'plasma':
        return const Color(0xFF7CFFFF);
      case 'tecnologia':
        return const Color(0xFF55D7FF);
      case 'proiettile':
        return const Color(0xFF9AA1AE);
      case 'laser':
        return const Color(0xFFFF4F6D);
      case 'gravita':
        return const Color(0xFF7C5CFF);
      case 'tempo':
        return const Color(0xFF8FB7FF);
      case 'spazio':
        return const Color(0xFF223A73);
      case 'vuoto':
        return const Color(0xFF1F2230);
      case 'caos':
        return const Color(0xFFFF4FD8);
      case 'natura':
        return const Color(0xFF55B86B);
      case 'pianta':
        return const Color(0xFF6FD86A);
      case 'bestiale':
        return const Color(0xFFC49A5A);
      case 'maledizione':
        return const Color(0xFF7A2AA8);
      case 'benedizione':
        return const Color(0xFFFFD98A);
      case 'cura':
        return const Color(0xFF6AFFA7);
      case 'vero':
        return const Color(0xFFFFFFFF);
      case 'taglio':
        return const Color(0xFFD8D8E8);
      case 'perforante':
        return const Color(0xFFC9C9D3);
      case 'contundente':
        return const Color(0xFFB0A8A0);
      case 'oculum':
        return oculumStatFormulaColor;
      case 'fisico':
        return const Color(0xFFBFB7DD);
      default:
        return eyeUtilityColor;
    }
  }

  Color elementColor(String element) {
    final id = oculumNormalizeElementId(element);
    final saved = elementColorOverrides[id];
    return saved == null ? defaultElementColor(id) : Color(saved);
  }

  Color statFormulaColor(String stat) {
    final custom = oculumCustomStatColor(oculumStatKey(stat));
    if (custom != null) return custom;
    switch (oculumStatKey(stat)) {
      case 'volonta':
        return const Color(0xFFE74C3C);
      case 'materia':
        return const Color(0xFF44A7FF);
      case 'resilienza':
        return const Color(0xFF2ECC71);
      case 'oculum':
        return oculumStatFormulaColor;
      default:
        return primaryColor;
    }
  }

  String elementDisplayName(String element) {
    final id = oculumNormalizeElementId(element);
    for (final custom in customDamageTypes) {
      if (oculumNormalizeElementId(custom) == id) {
        return cleanUiText(custom);
      }
    }
    final inferred = inferredDamageTypeLabels()[id];
    if (inferred != null && inferred.trim().isNotEmpty) {
      return inferred;
    }
    return linguaInglese
        ? oculumElementDisplayEn(element)
        : oculumElementDisplayIt(element);
  }

  Map<String, String> inferredDamageTypeLabels() {
    final cached = inferredDamageTypeLabelsCache;
    if (cached != null &&
        inferredDamageTypeLabelsCacheRevision == derivedDataRevision) {
      return cached;
    }

    final found = <String, String>{};
    final vars = formulaValueContext();

    void addLabel(String label) {
      final clean = cleanUiText(label).trim();
      if (clean.isEmpty) return;
      final id = oculumNormalizeElementId(clean);
      if (id.isEmpty || id == 'sconosciuto') return;
      found.putIfAbsent(id, () => clean);
    }

    void scanFormulaText(String text) {
      if (text.trim().isEmpty) return;
      final regex = RegExp(r'@([^\s@,+\-*/();]+)\s*([+-])\s*([^@,;\n]+)');
      for (final match in regex.allMatches(text)) {
        final key = oculumStatKey(match.group(1) ?? '');
        if (key != 'danni' && key != 'difesa') continue;
        final expression = (match.group(3) ?? '').trim();
        final trailing = oculumSplitTrailingElement(expression, vars);
        if (trailing != null && trailing.trim().isNotEmpty) {
          addLabel(trailing);
          continue;
        }
        for (final command in oculumParseFormulaCommands(text, vars)) {
          if (!command.valid) continue;
          if (command.key != 'danni' && command.key != 'difesa') continue;
          if (command.elementId.isNotEmpty) addLabel(command.elementId);
        }
      }
    }

    void scanTitle(OculumTitle titolo) {
      for (final text in [
        titolo.nome,
        titolo.tipo,
        titolo.ottenimento,
        titolo.buff,
        titolo.skill,
        titolo.puntoCieco,
        titolo.richiede,
        titolo.openName,
        titolo.openDescription,
        titolo.openBuff,
        titolo.openSkill,
        for (final open in titolo.openExtra) ...[
          open.nome,
          open.descrizione,
          open.openBuff,
          open.openSkill,
          for (final buff in open.conditionalBuffs) ...[
            buff.nome,
            buff.descrizione,
            buff.condizione,
          ],
        ],
        for (final buff in titolo.titleConditionalBuffs) ...[
          buff.nome,
          buff.descrizione,
          buff.condizione,
        ],
        for (final buff in titolo.openConditionalBuffs) ...[
          buff.nome,
          buff.descrizione,
          buff.condizione,
        ],
      ]) {
        scanFormulaText(text);
      }
    }

    for (final titolo in titoli) {
      scanTitle(titolo);
    }
    for (final tratto in trattiRazziali) {
      scanTitle(tratto);
    }
    for (final item in inventario) {
      addLabel(item.elementoDanno);
      scanFormulaText(item.nome);
      scanFormulaText(item.buff);
      scanFormulaText(item.note);
    }
    for (final skill in skills) {
      for (final text in [
        skill.nome,
        skill.tipo,
        skill.costo,
        skill.cooldown,
        skill.descrizione,
      ]) {
        scanFormulaText(text);
      }
    }
    for (final art in arti) {
      for (final text in [
        art.nome,
        art.tipo,
        art.descrizione,
        art.openName,
        art.openDescription,
        art.openBuff,
        art.openSkill,
        for (final skill in art.skills) ...[
          skill.nome,
          skill.evo1,
          skill.evo2,
          skill.evo3,
        ],
      ]) {
        scanFormulaText(text);
      }
    }

    final result = Map<String, String>.unmodifiable(found);
    inferredDamageTypeLabelsCache = result;
    inferredDamageTypeLabelsCacheRevision = derivedDataRevision;
    return result;
  }

  List<String> allDamageElementIds() {
    final cached = allDamageElementIdsCache;
    if (cached != null &&
        allDamageElementIdsCacheRevision == derivedDataRevision) {
      return cached;
    }

    final ids = <String>[...oculumDefaultElementIds];
    for (final custom in customDamageTypes) {
      final id = oculumNormalizeElementId(custom);
      if (id.isEmpty || ids.contains(id)) continue;
      ids.add(id);
    }
    for (final id in inferredDamageTypeLabels().keys) {
      if (ids.contains(id)) continue;
      ids.add(id);
    }
    final result = List<String>.unmodifiable(ids);
    allDamageElementIdsCache = result;
    allDamageElementIdsCacheRevision = derivedDataRevision;
    return result;
  }

  List<String> elementDropdownValues() {
    return allDamageElementIds().map(elementDisplayName).toList();
  }

  void addCustomDamageTypeFromSettings() {
    final raw = cleanUiText(customDamageTypeController.text).trim();
    if (raw.isEmpty) return;

    final id = oculumNormalizeElementId(raw);
    final alreadyDefault = oculumDefaultElementIds.contains(id);
    final alreadyCustom = customDamageTypes.any(
      (name) => oculumNormalizeElementId(name) == id,
    );

    setState(() {
      if (!alreadyDefault && !alreadyCustom) {
        customDamageTypes.add(raw);
      }
      customDamageTypeController.clear();
      risultato = alreadyDefault || alreadyCustom
          ? t(
              'Tipo di danno gia presente: ${elementDisplayName(raw)}.',
              'Damage type already exists: ${elementDisplayName(raw)}.',
            )
          : t('Tipo di danno aggiunto: $raw.', 'Damage type added: $raw.');
      aggiungiLog(risultato);
    });
    programmaSalvataggio();
  }

  void removeCustomDamageType(String custom) {
    final id = oculumNormalizeElementId(custom);
    setState(() {
      customDamageTypes.removeWhere(
        (name) => oculumNormalizeElementId(name) == id,
      );
      elementColorOverrides.remove(id);
      if (oculumNormalizeElementId(itemElementoDannoController.text) == id) {
        itemElementoDannoController.text = 'Fisico';
      }
      risultato = t(
        'Tipo di danno rimosso: ${cleanUiText(custom)}.',
        'Damage type removed: ${cleanUiText(custom)}.',
      );
      aggiungiLog(risultato);
    });
    programmaSalvataggio();
  }

  void setElementColor(String element, Color color) {
    setState(() {
      elementColorOverrides[oculumNormalizeElementId(element)] = color
          .toARGB32();
      risultato = t(
        'Colore elemento aggiornato: ${elementDisplayName(element)}.',
        'Element color updated: ${elementDisplayName(element)}.',
      );
      aggiungiLog(risultato);
    });
    programmaSalvataggio();
  }

  void resetElementColor(String element) {
    setState(() {
      elementColorOverrides.remove(oculumNormalizeElementId(element));
      risultato = t(
        'Colore elemento ripristinato: ${elementDisplayName(element)}.',
        'Element color restored: ${elementDisplayName(element)}.',
      );
      aggiungiLog(risultato);
    });
    programmaSalvataggio();
  }

  void resetAllElementColors() {
    setState(() {
      elementColorOverrides.clear();
      oculumStatFormulaColor = const Color(0xFF8B5CF6);
      eyeUtilityColor = _OculumHomePageState.defaultEyeUtilityColor;
      risultato = t(
        'Colori elementi ripristinati.',
        'Element colors restored.',
      );
      aggiungiLog(risultato);
    });
    programmaSalvataggio();
  }

  Color coloreConOpacita(Color color, double opacity) {
    return color.withValues(alpha: opacity.clamp(0.05, 1.0));
  }

  double themeContrastRatio(Color a, Color b) {
    return oculumThemeContrastRatio(a, b);
  }

  Color readableOnTheme(
    Color color, {
    Color? background,
    double minRatio = 4.5,
  }) {
    final bg = background ?? backgroundMidColor;
    return oculumReadableThemeColor(color, bg, minRatio: minRatio);
  }

  void normalizzaContrastoTemaAttivo() {
    if (colorPresetSelezionato == 'custom') return;
    final surface = Color.lerp(
      backgroundMidColor,
      backgroundBottomColor,
      0.42,
    )!;
    primaryColor = readableOnTheme(
      primaryColor,
      background: surface,
      minRatio: 4.5,
    );
    tertiaryColor = readableOnTheme(
      tertiaryColor,
      background: surface,
      minRatio: 4.5,
    );
    eyeUtilityColor = readableOnTheme(
      eyeUtilityColor,
      background: surface,
      minRatio: 3.2,
    );
    oculumStatFormulaColor = readableOnTheme(
      oculumStatFormulaColor,
      background: surface,
      minRatio: 4.5,
    );
    eyePupilGlowColor = readableOnTheme(
      eyePupilGlowColor,
      background: surface,
      minRatio: 3.2,
    );
  }

  List<Shadow> readableTextShadow(Color color, {Color? background}) {
    if (lightweightUi) return const <Shadow>[];
    final bg = background ?? backgroundMidColor;
    final shadowBase = color.computeLuminance() > bg.computeLuminance()
        ? Colors.black
        : Colors.white;
    return [
      Shadow(color: shadowBase.withValues(alpha: 0.72), blurRadius: 4),
      Shadow(color: color.withValues(alpha: 0.22), blurRadius: 9),
    ];
  }

  Color cambiaSaturazione(Color color, double saturation) {
    final hsl = HSLColor.fromColor(color);
    return hsl.withSaturation(saturation.clamp(0.0, 1.0)).toColor();
  }

  Color cambiaLuminosita(Color color, double lightness) {
    final hsl = HSLColor.fromColor(color);
    return hsl.withLightness(lightness.clamp(0.0, 1.0)).toColor();
  }

  Color cambiaLuminositaSaturazioneOpacita({
    required Color color,
    required double lightness,
    required double saturation,
    required double opacity,
  }) {
    final hsl = HSLColor.fromColor(color);

    final changed = hsl
        .withLightness(lightness.clamp(0.0, 1.0))
        .withSaturation(saturation.clamp(0.0, 1.0))
        .toColor();

    return changed.withValues(alpha: opacity.clamp(0.05, 1.0));
  }

  void impostaColoreRgb({
    required String target,
    required int r,
    required int g,
    required int b,
    double? opacity,
  }) {
    final color = Color.fromRGBO(
      r.clamp(0, 255),
      g.clamp(0, 255),
      b.clamp(0, 255),
      opacity?.clamp(0.05, 1.0) ?? 1.0,
    );

    setState(() {
      if (target == 'Primario') {
        primaryColor = color;
      } else if (target == 'Secondario') {
        secondaryColor = color;
      } else {
        tertiaryColor = color;
      }

      risultato = 'Colore $target impostato con RGB($r, $g, $b).';
      aggiungiLog(risultato);
    });

    programmaSalvataggio();
  }

  void impostaColoreAvanzato({required String target, required Color color}) {
    setState(() {
      if (target == 'Primario') {
        primaryColor = color;
      } else if (target == 'Secondario') {
        secondaryColor = color;
      } else {
        tertiaryColor = color;
      }

      risultato = t('Colore $target aggiornato.', '$target color updated.');

      aggiungiLog(risultato);
    });

    programmaSalvataggio();
  }

  List<String> categorieColori() {
    final categorie = palette.map((e) => e.category).toSet().toList();
    categorie.sort();
    return ['Tutti', ...categorie];
  }

  List<ColorOption> coloriFiltrati(String filtro) {
    if (filtro == 'Tutti') return palette;
    return palette.where((c) => c.category == filtro).toList();
  }

  List<int> manualFilteredIndexes() {
    final q = manualSearchText.trim().toLowerCase();
    final cacheKey =
        '$q|$linguaInglese|${activeManualSections.length}|$derivedDataRevision';
    final cached = manualFilteredIndexesCache;
    if (cached != null && manualFilteredIndexesCacheKey == cacheKey) {
      return cached;
    }

    final results = q.isEmpty
        ? List<int>.generate(activeManualSections.length, (index) => index)
        : <int>[];

    if (q.isEmpty) {
      final cachedResults = List<int>.unmodifiable(results);
      manualFilteredIndexesCache = cachedResults;
      manualFilteredIndexesCacheKey = cacheKey;
      return cachedResults;
    }

    for (int i = 0; i < activeManualSections.length; i++) {
      final section = activeManualSections[i];

      if (manualTitle(section).toLowerCase().contains(q) ||
          manualContent(section).toLowerCase().contains(q) ||
          section.titleIt.toLowerCase().contains(q) ||
          section.titleEn.toLowerCase().contains(q) ||
          section.contentIt.toLowerCase().contains(q) ||
          section.contentEn.toLowerCase().contains(q)) {
        results.add(i);
      }
    }

    final cachedResults = List<int>.unmodifiable(results);
    manualFilteredIndexesCache = cachedResults;
    manualFilteredIndexesCacheKey = cacheKey;
    return cachedResults;
  }

  // =====================================================
  // WIDGET BASE / STILE
  // =====================================================

  bool get phoneCompactUi => layoutViewport.shortestSide < 600;

  bool get tabletCompactUi {
    final size = layoutViewport;
    return size.shortestSide >= 600 && size.width < 1100;
  }

  bool get playDenseUi => phoneCompactUi || tabletCompactUi || modalitaDesktop;

  bool get lightweightUi => playDenseUi || modalitaVeloce || modalitaLeggera;

  bool get lowCostVisuals {
    final wideDesktopSurface = layoutViewport.width >= 1000;
    return !oculumGraphicsEnabled.value ||
        modalitaVeloce ||
        modalitaLeggera ||
        phoneCompactUi ||
        tabletCompactUi ||
        modalitaDesktop ||
        wideDesktopSurface;
  }

  double uiScale(double value, [double phoneScale = 0.82]) {
    final userScale = userGuiScale.clamp(0.82, 1.18).toDouble();
    if (phoneCompactUi) return value * (phoneScale * 0.96) * userScale;
    if (tabletCompactUi) return value * 0.92 * userScale;
    if (modalitaDesktop || modalitaVeloce || modalitaLeggera) {
      return value * 0.90 * userScale;
    }
    return value * userScale;
  }

  EdgeInsets scaledInsets(EdgeInsets value, [double phoneScale = 0.80]) {
    final userScale = userGuiScale.clamp(0.82, 1.18).toDouble();
    if (!phoneCompactUi) {
      final factor = modalitaDesktop || tabletCompactUi || modalitaLeggera
          ? 0.70
          : modalitaVeloce
          ? 0.78
          : 1.0;
      return EdgeInsets.fromLTRB(
        value.left * factor * userScale,
        value.top * factor * userScale,
        value.right * factor * userScale,
        value.bottom * factor * userScale,
      );
    }
    return EdgeInsets.fromLTRB(
      value.left * phoneScale * 0.90 * userScale,
      value.top * phoneScale * 0.90 * userScale,
      value.right * phoneScale * 0.90 * userScale,
      value.bottom * phoneScale * 0.90 * userScale,
    );
  }

  InputDecoration fieldDecoration(String label, {String? helper}) {
    if (!temiOldSchool) {
      return InputDecoration(
        labelText: cleanUiText(label),
        helperText: helper == null ? null : cleanUiText(helper),
        helperMaxLines: 3,
        filled: true,
        fillColor: Color.lerp(backgroundMidColor, backgroundBottomColor, .25),
        labelStyle: TextStyle(color: primaryColor, fontWeight: FontWeight.w600),
        floatingLabelStyle: TextStyle(
          color: tertiaryColor,
          fontWeight: FontWeight.w700,
        ),
        helperStyle: TextStyle(
          color: primaryColor.withValues(alpha: .8),
          height: 1.35,
        ),
        contentPadding: scaledInsets(
          const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(OculumDesignTokens.radiusSmall),
          borderSide: BorderSide(color: primaryColor.withValues(alpha: 0.35)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(OculumDesignTokens.radiusSmall),
          borderSide: BorderSide(color: primaryColor.withValues(alpha: 0.32)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(OculumDesignTokens.radiusSmall),
          borderSide: BorderSide(color: tertiaryColor, width: 1.4),
        ),
      );
    }
    final light = lightweightUi;
    final radius = themeFieldRadiusValue(compact: light);
    final fill = themeFieldFillColor();
    final labelColor = readableOnTheme(
      primaryColor,
      background: fill,
      minRatio: 4.5,
    );
    final activeColor = readableOnTheme(
      tertiaryColor,
      background: fill,
      minRatio: 4.5,
    );
    final helperColor = readableOnTheme(
      Colors.grey.shade500,
      background: fill,
      minRatio: 4.5,
    );
    return InputDecoration(
      labelText: cleanUiText(label),
      labelStyle: TextStyle(color: labelColor.withValues(alpha: 0.96)),
      floatingLabelStyle: TextStyle(
        color: activeColor,
        fontWeight: FontWeight.w800,
      ),
      helperText: light || helper == null ? null : cleanUiText(helper),
      helperMaxLines: 2,
      helperStyle: TextStyle(
        color: helperColor,
        fontSize: uiScale(11.5),
        height: 1.15,
      ),
      filled: true,
      fillColor: fill,
      contentPadding: scaledInsets(
        EdgeInsets.symmetric(
          horizontal: light ? 8 : 11,
          vertical: light ? 6 : 10,
        ),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: themeFieldBorderSide(labelColor, compact: light),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: themeFieldBorderSide(labelColor, compact: light),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: themeFieldBorderSide(
          activeColor,
          compact: light,
          focused: true,
        ),
      ),
    );
  }

  Widget campoTesto({
    required String label,
    required TextEditingController controller,
    bool numero = true,
    int maxLines = 1,
    String? helper,
    FocusNode? focusNode,
    bool enableCommandAutocomplete = false,
    ValueChanged<String>? onChanged,
  }) {
    final multiline = !numero && maxLines > 1;
    final shouldAutocomplete = enableCommandAutocomplete || !numero;

    final field = TextField(
      controller: controller,
      focusNode: focusNode,
      keyboardType: numero
          ? const TextInputType.numberWithOptions(signed: true)
          : multiline
          ? TextInputType.multiline
          : TextInputType.text,
      textInputAction: multiline ? TextInputAction.newline : null,
      maxLines: maxLines,
      onEditingComplete: () {
        if (identical(controller, hpTempController)) {
          impostaHpTempTotali(hpTemp());
        }
        scheduleInputUiRefresh(delay: Duration.zero);
        if (autosaveTimer?.isActive ?? false) {
          programmaSalvataggio(
            deferCacheInvalidation: true,
            delay: const Duration(milliseconds: 260),
          );
        }
      },
      onTapOutside: (_) {
        if (identical(controller, hpTempController)) {
          impostaHpTempTotali(hpTemp());
        }
        FocusManager.instance.primaryFocus?.unfocus();
        scheduleInputUiRefresh(delay: Duration.zero);
        if (autosaveTimer?.isActive ?? false) {
          programmaSalvataggio(
            deferCacheInvalidation: true,
            delay: const Duration(milliseconds: 260),
          );
        }
      },
      onChanged: (value) {
        onChanged?.call(value);
        var needsRefresh = campoTestoNeedsLiveRefresh(controller);

        if (controller == manualSearchController) {
          manualSearchText = manualSearchController.text.trim().toLowerCase();
          needsRefresh = true;
        }

        if (controller == currentOculumController ||
            controller == oculumController) {
          scheduleRealtimeOculumChanged();
        }

        if (identical(controller, nomeController)) {
          needsRefresh =
              ensureSecretThemeUnlocks(announce: true) || needsRefresh;
        }

        if (identical(controller, livelloController)) {
          notifyExperienceChanged();
        }
        if (identical(controller, expController)) {
          notifyExperienceChanged();
        }
        final affectsOculum =
            identical(controller, oculumController) ||
            identical(controller, currentOculumController) ||
            identical(controller, visibleCurrentOculumController);
        if (affectsOculum) {
          notifyOculumResourceChanged();
        } else if (campoTestoAffectsActiveSheetSummary(controller)) {
          notifyActiveSheetSummaryChanged();
        }
        if (campoTestoAffectsHiddenEyeDerivedStats(controller)) {
          invalidateHiddenEyeDerivedCaches(notifyCards: false);
          scheduleHiddenEyeDerivedCardsRefresh();
        }

        if (needsRefresh) {
          invalidateDerivedDataCaches(notifyHiddenEyeCards: false);
          scheduleInputUiRefresh();
          programmaSalvataggio(invalidateCaches: false);
        } else {
          final narrativeField =
              identical(controller, backgroundController) ||
              identical(controller, notePersonaggioController);
          // Le note narrative sono spesso scritte per molto tempo: una coda
          // più breve riduce la finestra in cui un cambio app o una chiusura
          // può arrivare prima della fotografia persistita.
          programmaSalvataggio(
            deferCacheInvalidation: true,
            delay: narrativeField
                ? const Duration(milliseconds: 420)
                : const Duration(milliseconds: 1800),
          );
        }
      },
      style: TextStyle(
        fontSize: uiScale(16),
        color: readableOnTheme(Colors.white, background: themeFieldFillColor()),
      ),
      decoration: fieldDecoration(label, helper: helper),
    );

    Widget wrapped = field;

    if (shouldAutocomplete) {
      wrapped = Focus(
        onKeyEvent: (node, event) {
          if (event is! KeyDownEvent ||
              event.logicalKey != LogicalKeyboardKey.tab) {
            return KeyEventResult.ignored;
          }

          final completed = oculumApplyCommandAutocomplete(
            controller,
            linguaInglese: linguaInglese,
          );
          if (!completed) return KeyEventResult.ignored;

          if (controller == manualSearchController) {
            manualSearchText = manualSearchController.text.trim().toLowerCase();
            invalidateDerivedDataCaches(notifyHiddenEyeCards: false);
            scheduleInputUiRefresh(delay: Duration.zero);
            programmaSalvataggio(
              invalidateCaches: false,
              delay: const Duration(milliseconds: 300),
            );
          } else {
            programmaSalvataggio(
              deferCacheInvalidation: true,
              delay: const Duration(milliseconds: 300),
            );
          }
          return KeyEventResult.handled;
        },
        child: field,
      );
    }

    if (!multiline) return wrapped;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        wrapped,
        const SizedBox(height: 7),
        textAttachmentsPanel(attachmentFieldIdForController(controller, label)),
      ],
    );
  }

  bool campoTestoNeedsLiveRefresh(TextEditingController controller) {
    return identical(controller, nomeController) ||
        identical(controller, tipoSchedaController) ||
        identical(controller, razzaController) ||
        identical(controller, livelloController) ||
        identical(controller, gradoController) ||
        identical(controller, expController) ||
        identical(controller, resilienzaController) ||
        identical(controller, volontaController) ||
        identical(controller, materiaController) ||
        identical(controller, oculumController) ||
        identical(controller, currentResilienzaController) ||
        identical(controller, currentVolontaController) ||
        identical(controller, currentMateriaController) ||
        identical(controller, currentOculumController) ||
        identical(controller, visibleCurrentResilienzaController) ||
        identical(controller, visibleCurrentVolontaController) ||
        identical(controller, visibleCurrentMateriaController) ||
        identical(controller, visibleCurrentOculumController) ||
        identical(controller, currentHpController) ||
        identical(controller, hpTempController) ||
        identical(controller, scudoController) ||
        identical(controller, scudoCriticoController) ||
        identical(controller, scudoOculumController) ||
        identical(controller, scudoOculumMaxController) ||
        identical(controller, attaccoRapidoController) ||
        identical(controller, vcRapidoController) ||
        identical(controller, cmRapidoController) ||
        identical(controller, difesaRapidaController) ||
        identical(controller, difficoltaTiroController) ||
        identical(controller, buffMalusRapidiController) ||
        identical(controller, karmaController) ||
        identical(controller, cenereController);
  }

  bool campoTestoAffectsActiveSheetSummary(TextEditingController controller) {
    return identical(controller, nomeController) ||
        identical(controller, tipoSchedaController) ||
        identical(controller, razzaController) ||
        identical(controller, livelloController) ||
        identical(controller, gradoController) ||
        identical(controller, resilienzaController) ||
        identical(controller, volontaController) ||
        identical(controller, materiaController) ||
        identical(controller, oculumController) ||
        identical(controller, currentResilienzaController) ||
        identical(controller, currentVolontaController) ||
        identical(controller, currentMateriaController) ||
        identical(controller, currentOculumController) ||
        isVisibleCurrentStatController(controller) ||
        identical(controller, karmaController) ||
        identical(controller, obserController) ||
        identical(controller, oculumCurrentDayController);
  }

  bool campoTestoAffectsHiddenEyeDerivedStats(
    TextEditingController controller,
  ) {
    return identical(controller, livelloController) ||
        identical(controller, gradoController) ||
        identical(controller, resilienzaController) ||
        identical(controller, volontaController) ||
        identical(controller, materiaController) ||
        identical(controller, oculumController) ||
        identical(controller, currentResilienzaController) ||
        identical(controller, currentVolontaController) ||
        identical(controller, currentMateriaController) ||
        identical(controller, currentOculumController) ||
        isVisibleCurrentStatController(controller);
  }

  Widget campoModello({
    required String label,
    required String initialValue,
    required void Function(String) onChanged,
    Key? fieldKey,
    int maxLines = 1,
    String? helper,
    bool enableCommandAutocomplete = true,
    bool liveRefresh = false,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    bool showCommandHelp = false,
    bool draftOnly = false,
    bool narrativeText = false,
    List<DiaryEntity>? diaryCatalogue,
  }) {
    final field = _OculumModelTextField(
      key: fieldKey,
      initialValue: initialValue,
      maxLines: maxLines,
      onChanged: onChanged,
      onEdited: () {
        if (draftOnly) return;
        programmaSalvataggio(
          invalidateCaches: liveRefresh,
          deferCacheInvalidation: !liveRefresh,
          delay: Duration(milliseconds: narrativeText ? 2600 : 1800),
        );
      },
      onRefreshRequested: () {
        if (draftOnly) return;
        if (!liveRefresh) {
          invalidateDerivedDataCaches(notifyHiddenEyeCards: false);
        }
        scheduleInputUiRefresh();
      },
      linguaInglese: linguaInglese,
      enableCommandAutocomplete: enableCommandAutocomplete,
      liveRefresh: liveRefresh,
      previewDelay: narrativeText
          ? const Duration(milliseconds: 320)
          : Duration.zero,
      diaryCatalogue: diaryCatalogue,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      onCommandHelpRequested: showCommandHelp
          ? (text) => showCommandManualInsertDialog(text)
          : null,
      commandPreviewBuilder: enableCommandAutocomplete
          ? commandNaturalPreview
          : null,
      commandSuggestionBuilder: showCommandHelp
          ? commandSuggestionsForText
          : null,
      style: TextStyle(
        fontSize: uiScale(16),
        color: readableOnTheme(Colors.white, background: themeFieldFillColor()),
      ),
      decoration: fieldDecoration(label, helper: helper),
    );

    if (maxLines <= 1 || draftOnly) return field;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        field,
        const SizedBox(height: 7),
        textAttachmentsPanel(attachmentFieldIdFromKey(fieldKey, label)),
      ],
    );
  }

  Widget sectionTitle(String text) {
    final cleanText = cleanUiText(text);
    final light = lightweightUi;
    final surface = Color.lerp(
      backgroundMidColor,
      backgroundBottomColor,
      0.36,
    )!;
    final titleColor = readableOnTheme(
      primaryColor,
      background: surface,
      minRatio: 4.5,
    );
    final markerColor = readableOnTheme(
      tertiaryColor,
      background: surface,
      minRatio: 3.0,
    );
    return themeSectionTitleShell(
      text: cleanText,
      compact: light,
      child: Padding(
        padding: scaledInsets(
          EdgeInsets.only(bottom: light ? 3 : 7, top: light ? 7 : 16),
        ),
        child: Row(
          children: [
            OculumMemoryEye(
              role: 'unknown',
              size: uiScale(light ? 18 : 22),
              color: markerColor,
            ),
            SizedBox(width: uiScale(10)),
            Expanded(
              child: Text(
                cleanText,
                style: TextStyle(
                  fontSize: uiScale(18),
                  fontWeight: FontWeight.w900,
                  color: titleColor,
                  shadows: light
                      ? const []
                      : [
                          Shadow(
                            color: titleColor.withValues(alpha: 0.18),
                            blurRadius: 8,
                          ),
                        ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget gothicPanel({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(14),
    Color? borderColor,
    bool actionGroup = false,
  }) => OculumHoverSurface(
    actionGroup: actionGroup,
    secondaryControls: actionGroup,
    builder: (context, opacity) => Theme(
      data: oculumWithArtButtons(
        Theme.of(context),
        highlightAll: OculumSurfaceScope.maybeOf(context)?.highlightAll == true,
        secondaryControls: actionGroup,
      ),
      child: _gothicPanelBody(
        child: child,
        padding: padding,
        borderColor: borderColor,
        surfaceOpacity: opacity,
        animationDuration: oculumSurfaceAnimationDurationOf(context),
      ),
    ),
  );

  Widget _gothicPanelBody({
    required Widget child,
    required EdgeInsets padding,
    Color? borderColor,
    required double surfaceOpacity,
    required Duration animationDuration,
  }) {
    if (!temiOldSchool) {
      final reference = referenceCampaignStyle;
      final accent =
          reference &&
              (borderColor == null ||
                  borderColor == primaryColor ||
                  borderColor == tertiaryColor)
          ? readableOnTheme(
              narrativeInterfaceAccent ?? tertiaryColor,
              background: narrativeInterfaceSurface ?? backgroundMidColor,
              minRatio: 3,
            )
          : borderColor ?? primaryColor;
      final surface = narrativeInterfaceSurface ?? backgroundMidColor;
      final panel = AnimatedContainer(
        duration: animationDuration,
        curve: Curves.easeInOut,
        margin: const EdgeInsets.symmetric(vertical: OculumDesignTokens.space4),
        padding: scaledInsets(padding),
        decoration: oculumSurfaceDecoration(
          OculumDesignTokens.panelDecoration(
            accent: accent,
            background: surface,
            elevated: !modalitaLeggera,
            decorationIntensity: modalitaLeggera ? 0 : 0.75,
            style: nuovoDesignOculum,
          ),
          surfaceOpacity,
        ),
        child: CustomPaint(
          foregroundPainter: modalitaLeggera || reference
              ? null
              : OculumPanelEngraving(accent: accent),
          child: Material(
            type: MaterialType.transparency,
            child: DefaultTextStyle.merge(
              style: TextStyle(
                color: readableOnTheme(
                  primaryColor,
                  background: surface,
                  minRatio: 4.5,
                ),
                height: 1.3,
              ),
              child: child,
            ),
          ),
        ),
      );
      return RepaintBoundary(
        child: reference && !modalitaLeggera
            ? OculumReferenceFrame(child: panel)
            : OculumThemePanelArtwork(child: panel),
      );
    }
    final panelSurface = Color.lerp(
      backgroundMidColor,
      backgroundBottomColor,
      0.42,
    )!;
    final color = readableOnTheme(
      borderColor ?? narrativeInterfaceAccent ?? primaryColor,
      background: panelSurface,
      minRatio: 2.6,
    );
    final compact = lightweightUi;
    final spec = currentThemeDecorationSpec();
    final gui = currentThemeVisualIdentity().mainSheetGuiStyle;
    final guiStyle = gui.id;
    final panelMood = gui.panelMood;
    final appModePanel = <String>{
      'arcade_party_hud',
      'tactical_command_board',
      'combat_first_console',
      'indexed_grimoire',
    }.contains(panelMood);
    final clipped = <String>{
      'phobia',
      'postea',
      'kingi',
      'medieval',
      'rank_hud',
      'sigil',
      'archive',
      'relic',
    }.contains(guiStyle);
    final radius = BorderRadius.circular(
      themePanelRadiusValue(compact: compact),
    );
    if (modalitaLeggera || modalitaVeloce) {
      return RepaintBoundary(
        child: AnimatedContainer(
          duration: animationDuration,
          curve: Curves.easeInOut,
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            gradient: oculumSurfaceDecoration(
              BoxDecoration(
                gradient: themePanelSurfaceGradient(color, compact: true),
              ),
              surfaceOpacity,
            ).gradient,
            borderRadius: radius,
            border: Border.all(
              color: color.withValues(alpha: 0.50),
              width: themePanelBorderWidth(compact: true),
            ),
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Padding(
              padding: scaledInsets(padding),
              child: Material(type: MaterialType.transparency, child: child),
            ),
          ),
        ),
      );
    }

    final panelStack = Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(child: themePanelDecoration(color)),
        ),
        if (appModePanel)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _OculumGuiModePanelPainter(
                  spec: spec,
                  panelMood: panelMood,
                  borderColor: color,
                  compact: compact,
                ),
                isComplex: true,
                willChange: false,
              ),
            ),
          ),
        Padding(
          padding: scaledInsets(padding),
          child: Material(type: MaterialType.transparency, child: child),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _OculumThemePanelChromePainter(
                spec: spec,
                guiStyle: guiStyle,
                borderColor: color,
                compact: compact,
                clipped: clipped,
              ),
              isComplex: true,
              willChange: false,
            ),
          ),
        ),
      ],
    );

    if (clipped) {
      return RepaintBoundary(
        child: Container(
          margin: EdgeInsets.symmetric(vertical: compact ? 2 : 4),
          decoration: BoxDecoration(
            boxShadow: themePanelBoxShadows(color, compact: compact),
          ),
          child: ClipPath(
            clipper: _OculumThemePanelClipper(
              guiStyle: guiStyle,
              compact: compact,
            ),
            child: AnimatedContainer(
              duration: animationDuration,
              curve: Curves.easeInOut,
              decoration: BoxDecoration(
                gradient: oculumSurfaceDecoration(
                  BoxDecoration(
                    gradient: themePanelSurfaceGradient(
                      color,
                      compact: compact,
                    ),
                  ),
                  surfaceOpacity,
                ).gradient,
              ),
              child: panelStack,
            ),
          ),
        ),
      );
    }

    return RepaintBoundary(
      child: AnimatedContainer(
        duration: animationDuration,
        curve: Curves.easeInOut,
        margin: EdgeInsets.symmetric(vertical: compact ? 2 : 4),
        decoration: BoxDecoration(
          gradient: oculumSurfaceDecoration(
            BoxDecoration(
              gradient: themePanelSurfaceGradient(color, compact: compact),
            ),
            surfaceOpacity,
          ).gradient,
          borderRadius: radius,
          border: Border.all(
            color: color.withValues(alpha: compact ? 0.60 : 0.78),
            width: themePanelBorderWidth(compact: compact),
          ),
          boxShadow: themePanelBoxShadows(color, compact: compact),
        ),
        child: ClipRRect(borderRadius: radius, child: panelStack),
      ),
    );
  }

  int responsivePageColumnCount(
    double width, {
    int maxColumns = 3,
    double minColumnWidth = 360,
  }) {
    if (width < 680 || phoneCompactUi) return 1;

    final effectiveMaxColumns = modalitaDesktop || width >= 940
        ? maxColumns
        : min(maxColumns, 2);
    final horizontalPadding = phoneCompactUi ? 18.0 : 24.0;
    final effectiveWidth = max(0.0, width - horizontalPadding);
    final columns = ((effectiveWidth + 10) / (minColumnWidth + 10))
        .floor()
        .clamp(1, effectiveMaxColumns)
        .toInt();
    return columns;
  }

  EdgeInsets responsivePagePadding() {
    if (phoneCompactUi) return const EdgeInsets.fromLTRB(7, 6, 7, 9);
    return scaledInsets(const EdgeInsets.all(10));
  }

  List<List<int>> responsiveBuilderRows({
    required int itemCount,
    required int columns,
    Set<int> fullWidthIndexes = const <int>{},
  }) {
    final rows = <List<int>>[];
    var index = 0;

    while (index < itemCount) {
      if (fullWidthIndexes.contains(index)) {
        rows.add(<int>[index]);
        index++;
        continue;
      }

      final row = <int>[];
      while (index < itemCount &&
          row.length < columns &&
          !fullWidthIndexes.contains(index)) {
        row.add(index);
        index++;
      }
      if (row.isNotEmpty) rows.add(row);
    }

    return rows;
  }

  Widget responsivePageBuilder({
    required String pageKey,
    required List<WidgetBuilder> builders,
    Set<int> fullWidthIndexes = const <int>{},
    int maxColumns = 3,
    double minColumnWidth = 360,
    double cacheExtent = 420,
    ScrollPhysics? physics,
    bool? primary,
    bool respectKeyboardInsets = false,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = responsivePageColumnCount(
          constraints.maxWidth,
          maxColumns: maxColumns,
          minColumnWidth: minColumnWidth,
        );
        var padding = responsivePagePadding();
        if (respectKeyboardInsets) {
          final media = MediaQuery.of(context);
          padding = EdgeInsets.fromLTRB(
            padding.left,
            padding.top,
            padding.right,
            padding.bottom +
                max(media.viewPadding.bottom, media.viewInsets.bottom),
          );
        }

        if (columns <= 1) {
          return ListView.builder(
            // ignore: deprecated_member_use
            cacheExtent: cacheExtent,
            key: sheetScrollKey(pageKey),
            padding: padding,
            primary: primary,
            physics: physics,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: builders.length,
            itemBuilder: (context, index) => builders[index](context),
          );
        }

        final rows = responsiveBuilderRows(
          itemCount: builders.length,
          columns: columns,
          fullWidthIndexes: fullWidthIndexes,
        );

        return ListView.builder(
          // ignore: deprecated_member_use
          cacheExtent: cacheExtent,
          key: sheetScrollKey(pageKey),
          padding: padding,
          primary: primary,
          physics: physics,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          itemCount: rows.length,
          itemBuilder: (context, rowIndex) {
            final row = rows[rowIndex];
            final isFullWidth =
                row.length == 1 && fullWidthIndexes.contains(row.first);
            if (isFullWidth) return builders[row.first](context);

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < row.length; i++) ...[
                  Expanded(child: builders[row[i]](context)),
                  if (i < row.length - 1) const SizedBox(width: 8),
                ],
              ],
            );
          },
        );
      },
    );
  }

  Widget responsivePageList({
    required String pageKey,
    required List<Widget> children,
    Set<int> fullWidthIndexes = const <int>{},
    int maxColumns = 3,
    double minColumnWidth = 360,
    double cacheExtent = 420,
    bool masonryColumns = false,
  }) {
    bool isFullWidthSection(Widget child) {
      if (child is _OculumSectionTitle) return true;
      if (child is KeyedSubtree) return isFullWidthSection(child.child);
      return false;
    }

    if (masonryColumns) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final columns = responsivePageColumnCount(
            constraints.maxWidth,
            maxColumns: maxColumns,
            minColumnWidth: minColumnWidth,
          );
          final padding = responsivePagePadding();
          if (columns <= 1) {
            return ListView.builder(
              // ignore: deprecated_member_use
              cacheExtent: cacheExtent,
              key: sheetScrollKey(pageKey),
              padding: padding,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: children.length,
              itemBuilder: (context, index) => children[index],
            );
          }

          var contentStart = 0;
          while (contentStart < children.length &&
              fullWidthIndexes.contains(contentStart)) {
            contentStart++;
          }

          final groups = <List<Widget>>[];
          var index = contentStart;
          while (index < children.length) {
            final child = children[index];
            if (!isFullWidthSection(child)) {
              groups.add(<Widget>[child]);
              index++;
              continue;
            }

            final group = <Widget>[child];
            index++;
            while (index < children.length &&
                !isFullWidthSection(children[index]) &&
                !fullWidthIndexes.contains(index)) {
              group.add(children[index]);
              index++;
            }
            groups.add(group);
          }

          final columnGroups = List<List<List<Widget>>>.generate(
            columns,
            (_) => <List<Widget>>[],
          );
          final columnWeights = List<int>.filled(columns, 0);
          for (final group in groups) {
            var target = 0;
            for (var column = 1; column < columns; column++) {
              if (columnWeights[column] < columnWeights[target]) {
                target = column;
              }
            }
            columnGroups[target].add(group);
            columnWeights[target] +=
                group.length + (isFullWidthSection(group.first) ? 1 : 0);
          }

          return ListView(
            // ignore: deprecated_member_use
            cacheExtent: cacheExtent,
            key: sheetScrollKey(pageKey),
            padding: padding,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              for (var i = 0; i < contentStart; i++) children[i],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var column = 0; column < columns; column++) ...[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final group in columnGroups[column]) ...group,
                        ],
                      ),
                    ),
                    if (column < columns - 1) const SizedBox(width: 10),
                  ],
                ],
              ),
            ],
          );
        },
      );
    }

    final effectiveFullWidthIndexes = <int>{...fullWidthIndexes};
    for (var i = 0; i < children.length; i++) {
      if (isFullWidthSection(children[i])) effectiveFullWidthIndexes.add(i);
    }

    return responsivePageBuilder(
      pageKey: pageKey,
      builders: [for (final child in children) (_) => child],
      fullWidthIndexes: effectiveFullWidthIndexes,
      maxColumns: maxColumns,
      minColumnWidth: minColumnWidth,
      cacheExtent: cacheExtent,
    );
  }

  Widget smallInfoText(String text, {Color? color}) {
    // Il testo informativo vive quasi sempre nelle card gotiche, non sullo
    // sfondo pagina. Calcolare il contrasto sul fondale dorato poteva scegliere
    // il nero e renderlo illeggibile dentro pannelli scuri.
    const surface = Color(0xFF11131A);
    final resolvedColor = readableOnTheme(
      color ?? Colors.grey.shade300,
      background: surface,
      minRatio: 4.5,
    );
    return Text(
      cleanUiText(text),
      style: TextStyle(
        color: resolvedColor,
        fontSize: uiScale(12.5),
        height: lightweightUi ? 1.22 : 1.32,
      ),
    );
  }

  Widget guidedExplanation({
    required String title,
    required String explanation,
    String? example,
    IconData icon = Icons.menu_book_rounded,
  }) {
    if (modalitaVeloce) return const SizedBox.shrink();
    return Semantics(
      container: true,
      label: '$title. $explanation',
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(phoneCompactUi ? 10 : 13),
        decoration:
            OculumDesignTokens.panelDecoration(
              accent: tertiaryColor,
              decorationIntensity: 0.72,
              style: nuovoDesignOculum,
            ).copyWith(
              color: const Color(0xFF111523).withValues(alpha: 0.96),
              border: Border.all(color: tertiaryColor.withValues(alpha: 0.55)),
            ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: tertiaryColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: tertiaryColor.withValues(alpha: 0.5)),
              ),
              child: Icon(icon, color: tertiaryColor, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cleanUiText(title),
                    style: TextStyle(
                      color: tertiaryColor,
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    cleanUiText(explanation),
                    style: const TextStyle(
                      color: Color(0xFFE8E3D8),
                      height: 1.35,
                      fontSize: 13,
                    ),
                  ),
                  if (example != null && example.trim().isNotEmpty) ...[
                    const SizedBox(height: 7),
                    Text(
                      cleanUiText(example),
                      style: TextStyle(
                        color: secondaryColor.withValues(alpha: 0.95),
                        height: 1.3,
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget infoBox(String titolo, String valore) {
    final cleanTitle = cleanUiText(titolo);
    final cleanValue = cleanUiText(valore);
    final compactValue = cleanValue.length > 28;

    return Expanded(
      child: gothicPanel(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Text(
              cleanTitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: primaryColor.withValues(alpha: 0.95),
                letterSpacing: 0.7,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              cleanValue,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: compactValue ? 13.5 : 23,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                height: compactValue ? 1.18 : 1.0,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget statChip(String label, int value) {
    final active = value != 0;
    final cleanLabel = cleanUiText(label);
    final compact = lightweightUi;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 10,
        vertical: compact ? 3 : 6,
      ),
      decoration: BoxDecoration(
        color: active ? tertiaryColor.withValues(alpha: 0.16) : Colors.black26,
        borderRadius: BorderRadius.circular(compact ? 12 : 20),
        border: Border.all(
          color: active ? tertiaryColor : Colors.grey.shade800,
        ),
      ),
      child: Text(
        '$cleanLabel ${value > 0 ? '+' : ''}$value',
        style: TextStyle(
          color: active ? tertiaryColor : Colors.grey.shade500,
          fontWeight: active ? FontWeight.bold : FontWeight.normal,
          fontSize: compact ? 11 : null,
        ),
      ),
    );
  }

  Widget titleQuickCommandChips(OculumTitle titolo) {
    final detected = titleQuickBonuses(titolo);
    if (detected.isEmpty) return const SizedBox.shrink();

    final active = titolo.equipaggiato;
    final entries = detected.entries.toList()
      ..sort(
        (a, b) => quickCommandSortIndex(
          a.key,
        ).compareTo(quickCommandSortIndex(b.key)),
      );

    return Wrap(
      spacing: lightweightUi ? 5 : 8,
      runSpacing: lightweightUi ? 5 : 8,
      children: [
        for (final entry in entries)
          Tooltip(
            message: quickCommandDetailsForTexts(
              activeTitleQuickTexts(titolo),
              entry.key,
            ).join('\n'),
            child: Chip(
              label: Text(
                '@${entry.key} ${entry.value >= 0 ? '+' : ''}${entry.value}',
              ),
              avatar: Icon(
                active ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 17,
              ),
              backgroundColor: active
                  ? tertiaryColor.withValues(alpha: 0.18)
                  : Colors.black26,
              side: BorderSide(
                color: active ? tertiaryColor : Colors.grey.shade700,
              ),
              labelStyle: TextStyle(
                color: active ? tertiaryColor : Colors.grey.shade300,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
      ],
    );
  }

  Widget titleQuickCombatLine(OculumTitle titolo) {
    final detected = titleQuickBonuses(titolo);
    final values = <String, int>{
      'Danni': detected['danni'] ?? 0,
      'Difesa': detected['difesa'] ?? 0,
      'VC': detected['vc'] ?? 0,
    };

    if (values.values.every((value) => value == 0)) {
      return const SizedBox.shrink();
    }

    final active = titolo.equipaggiato;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in values.entries)
          if (entry.value != 0)
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: lightweightUi ? 7 : 9,
                vertical: lightweightUi ? 3 : 5,
              ),
              decoration: BoxDecoration(
                color: active
                    ? tertiaryColor.withValues(alpha: 0.18)
                    : Colors.black26,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: active ? tertiaryColor : Colors.grey.shade700,
                ),
              ),
              child: Text(
                '${entry.key} ${entry.value > 0 ? '+' : ''}${entry.value}',
                style: TextStyle(
                  color: active ? tertiaryColor : Colors.grey.shade300,
                  fontWeight: FontWeight.w900,
                  fontSize: uiScale(12),
                ),
              ),
            ),
      ],
    );
  }

  Color titleCategoryColor(String category) {
    return switch (category) {
      'Titoli del Fato' => const Color(0xFFFFD166),
      'Titolo Azione' => const Color(0xFFFF6B6B),
      'Titolo Item' => const Color(0xFF5DADE2),
      'Titolo Malanno' => const Color(0xFFA569BD),
      'Titolo Benessere' => const Color(0xFF58D68D),
      'Titoli Di Apprendimento' => const Color(0xFF48C9B0),
      'Titolo Chaos' => const Color(0xFFFF8C42),
      'Titoli Alchimia/Magia' => const Color(0xFFC39BD3),
      'Titoli Attributo' => const Color(0xFF4DD0E1),
      _ => const Color(0xFFB0BEC5),
    };
  }

  IconData titleCategoryIcon(String category) {
    return switch (category) {
      'Titoli del Fato' => Icons.auto_awesome,
      'Titolo Azione' => Icons.bolt,
      'Titolo Item' => Icons.inventory_2,
      'Titolo Malanno' => Icons.coronavirus,
      'Titolo Benessere' => Icons.spa,
      'Titoli Di Apprendimento' => Icons.menu_book,
      'Titolo Chaos' => Icons.shuffle,
      'Titoli Alchimia/Magia' => Icons.science,
      'Titoli Attributo' => Icons.tune,
      _ => Icons.style,
    };
  }

  Widget titleCategoryHeader(String category, int count) {
    final categoryColor = titleCategoryColor(category);
    final visibleColor = count > 0
        ? categoryColor
        : categoryColor.withValues(alpha: 0.48);
    return gothicPanel(
      borderColor: visibleColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(titleCategoryIcon(category), color: visibleColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  category,
                  style: TextStyle(
                    color: visibleColor,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '$count',
                style: TextStyle(
                  color: visibleColor,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          smallInfoText(titleCategoryRules(category)),
        ],
      ),
    );
  }

  Widget restStatBox(String label, int value, Color color) {
    final positive = value > 0;
    final negative = value < 0;
    final cleanLabel = cleanUiText(label);

    return Expanded(
      child: gothicPanel(
        borderColor: color,
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            Text(
              cleanLabel,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${positive ? '+' : ''}$value',
              style: TextStyle(
                color: negative
                    ? Colors.redAccent
                    : positive
                    ? Colors.greenAccent
                    : Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget restButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    final cleanLabel = cleanUiText(label);
    final compact = lightweightUi;
    final foreground = readableOnTheme(
      Colors.white,
      background: color,
      minRatio: 4.5,
    );

    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: compact ? 16 : 19),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: foreground,
        minimumSize: Size.fromHeight(compact ? 34 : 42),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 12,
          vertical: compact ? 6 : 9,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(compact ? 9 : 12),
        ),
      ),
      label: Text(
        cleanLabel,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: compact ? 12 : null,
        ),
      ),
    );
  }

  Widget specialRollBox(
    String titolo,
    String valore,
    VoidCallback onRoll, {
    VoidCallback? onTap,
  }) {
    final cleanTitle = cleanUiText(titolo);

    final panel = gothicPanel(
      borderColor: tertiaryColor,
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Text(
            cleanTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 19,
              color: tertiaryColor,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            valore,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: onRoll,
            style: ElevatedButton.styleFrom(
              backgroundColor: tertiaryColor,
              foregroundColor: tertiaryColor.computeLuminance() > 0.45
                  ? Colors.black
                  : Colors.white,
              minimumSize: const Size.fromHeight(40),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              t('Tira', 'Roll'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    return Expanded(
      child: onTap == null
          ? panel
          : Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onTap,
                child: panel,
              ),
            ),
    );
  }

  Widget statCard(
    String nome,
    int valore,
    int buff,
    int temp,
    VoidCallback onRoll, {
    int? massimo,
    int bonusSkillForma = 0,
    VoidCallback? onTap,
  }) {
    final bonus = valore ~/ 2 + bonusLivelloGrado();
    final cleanName = cleanUiText(nome);

    final panel = gothicPanel(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cleanName,
                  style: TextStyle(
                    color: primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  massimo == null ? '$valore' : '$valore/$massimo',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (buff != 0)
                  Text(
                    '${t('Buff titoli', 'Title buffs')}: ${buff > 0 ? '+' : ''}$buff',
                    style: TextStyle(color: tertiaryColor, fontSize: 12),
                  ),
                if (temp != 0)
                  Text(
                    '${t('Temp', 'Temp')}: ${temp > 0 ? '+' : ''}$temp',
                    style: TextStyle(
                      color: temp > 0 ? Colors.greenAccent : Colors.redAccent,
                      fontSize: 12,
                    ),
                  ),
                if (bonusSkillForma != 0)
                  Text(
                    '${t('Skill/Forme', 'Skills/Forms')}: ${bonusSkillForma > 0 ? '+' : ''}$bonusSkillForma',
                    style: TextStyle(color: primaryColor, fontSize: 12),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '1d20',
                style: TextStyle(
                  fontSize: 12,
                  color: tertiaryColor,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '+$bonus',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          ElevatedButton(
            onPressed: onRoll,
            style: ElevatedButton.styleFrom(
              backgroundColor: secondaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              t('Tira', 'Roll'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return panel;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: panel,
      ),
    );
  }

  Widget statDropdown({
    required String label,
    required String value,
    required void Function(String) onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: statsLevelUp.contains(value) ? value : statsLevelUp.first,
      dropdownColor: const Color(0xFF11131A),
      decoration: fieldDecoration(label),
      items: statsLevelUp
          .map(
            (stat) => DropdownMenuItem<String>(
              value: stat,
              enabled: stat != 'Oculum' || oculumTotale() > 0,
              child: Text(cleanUiText(stat)),
            ),
          )
          .toList(),
      onChanged: (nuovoValore) {
        if (nuovoValore == null) return;

        setState(() {
          onChanged(nuovoValore);
        });

        programmaSalvataggio();
      },
    );
  }

  Widget tipoSchedaDropdown({
    required String value,
    required void Function(String) onChanged,
  }) {
    final safeValue = tipiScheda.contains(value) ? value : 'Personaggio';

    return DropdownButtonFormField<String>(
      initialValue: safeValue,
      isExpanded: true,
      dropdownColor: const Color(0xFF11131A),
      decoration: fieldDecoration(t('Tipo Scheda', 'Sheet Type')),
      items: tipiScheda
          .map(
            (tipo) => DropdownMenuItem<String>(
              value: tipo,
              child: Text(cleanUiText(tipo)),
            ),
          )
          .toList(),
      onChanged: (nuovoValore) {
        if (nuovoValore == null) return;
        onChanged(nuovoValore);
      },
    );
  }

  Widget pageDropdown() {
    final labels = linguaInglese ? pageNamesEn : pageNamesIt;
    final indexes = visiblePageIndexes();
    final safeValue = indexes.contains(paginaCorrente)
        ? paginaCorrente
        : indexes.first;

    return DropdownButtonFormField<int>(
      initialValue: safeValue,
      isExpanded: true,
      dropdownColor: const Color(0xFF11131A),
      decoration: fieldDecoration(t('Pagina', 'Page')),
      items: [
        for (final i in indexes)
          DropdownMenuItem<int>(value: i, child: Text(cleanUiText(labels[i]))),
      ],
      onChanged: (index) {
        if (index == null) return;

        vaiAllaFunzione(page: index, logTitle: labels[index]);
      },
    );
  }

  void mostraMenuModificatoriDanno() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF11131A),
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              t('Preset danno ricevuto', 'Incoming damage presets'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            for (final option in modificatoriDanno)
              ListTile(
                title: Text(cleanUiText(option.name)),
                subtitle: Text(damageDescription(option)),
                trailing:
                    option.name ==
                        canonicalDamageModifierName(
                          configuredIncomingDamagePreset(),
                        )
                    ? const Icon(Icons.check, color: Colors.lightBlueAccent)
                    : null,
                onTap: () {
                  setState(() {
                    modificatoreDannoSelezionato = canonicalDamageModifierName(
                      option.name,
                    );
                    incomingDamagePresets[selectedIncomingDamageElement()] =
                        modificatoreDannoSelezionato;
                    dannoSubitoPercentController.clear();
                    dannoSubitoPercentPerTipo.remove(
                      selectedIncomingDamageElement(),
                    );
                    aggiungiLog(
                      'Modificatore danno selezionato: ${option.name}.',
                    );
                  });
                  programmaSalvataggio();
                  Navigator.of(sheetContext).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget damageModifierDropdown() {
    final safeValue = configuredIncomingDamagePreset();
    final activeDamageType = selectedIncomingDamageElement();
    final activePercent = configuredIncomingDamagePercentForType(
      activeDamageType,
    );

    // Se cambia il tipo dominante (per esempio cambiando arma), il campo
    // mostra il valore del nuovo tipo invece di trascinare quello precedente.
    if (dannoSubitoPercentController.text != activePercent) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && dannoSubitoPercentController.text != activePercent) {
          dannoSubitoPercentController.text = activePercent;
        }
      });
    }

    final selected = modificatoriDanno.firstWhere(
      (x) => x.name == safeValue,
      orElse: () => modificatoriDanno.first,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: dannoSubitoPercentController,
          keyboardType: const TextInputType.numberWithOptions(
            signed: true,
            decimal: true,
          ),
          decoration:
              fieldDecoration(
                'Danno subito in più / meno (%) — ${elementDisplayName(selectedIncomingDamageElement())}',
              ).copyWith(
                hintText: '+25% oppure -20%',
                suffixIcon: IconButton(
                  tooltip: 'Apri resistenze, fragilità e rigenerazione',
                  icon: const Icon(Icons.visibility_outlined),
                  onPressed: mostraMenuModificatoriDanno,
                ),
              ),
          onChanged: (value) {
            dannoSubitoPercentPerTipo[activeDamageType] = value.trim();
            dannoSubitoPercentPerTipo.removeWhere(
              (type, configured) => type.isEmpty || configured.isEmpty,
            );
            programmaSalvataggio(invalidateCaches: false);
          },
        ),
        const SizedBox(height: 8),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: dannoSubitoPercentController,
          builder: (context, value, _) {
            final multiplier = oculumIncomingDamagePercentMultiplier(
              value.text,
            );
            if (value.text.trim().isNotEmpty && multiplier == null) {
              return smallInfoText(
                'Scrivi una percentuale valida, ad esempio +25% o -20%.',
                color: Colors.orangeAccent,
              );
            }
            if (multiplier != null) {
              final shown = ((multiplier - 1) * 100).toStringAsFixed(0);
              return smallInfoText(
                'Valore libero attivo: $shown% (${(multiplier * 100).toStringAsFixed(0)}% del danno in arrivo).',
              );
            }
            return smallInfoText(damageDescription(selected));
          },
        ),
        const SizedBox(height: 6),
        smallInfoText(
          t(
            'Critico: scegli difficoltà e livello del nemico. Bonus per livello: Facile +3, Normale +2, Difficile +1; Oculum +1 ogni due livelli. Peggiora lo stadio di uno: Rigenerazione → Resistenze → Normale → Fragilità. Poi applica Difesa, modificatore e Scudo Critico.',
            'Critical: choose enemy difficulty and level. Bonus per level: Easy +3, Normal +2, Hard +1; Oculum +1 per two levels. Worsens the stage by one: Regeneration → Resistances → Normal → Fragility. Then Defense, modifier and Critical Shield apply.',
          ),
          color: tertiaryColor,
        ),
      ],
    );
  }

  void _setRollAdvantage(String value) {
    final canonical = canonicalVantaggioTiroName(value);
    if (canonical == vantaggioTiroSelezionato) return;
    setState(() {
      vantaggioTiroSelezionato = canonical;
      invalidateDerivedDataCaches();
      aggiungiLog('Modificatore tiri selezionato: $canonical.');
    });
    programmaSalvataggio();
  }

  String _rollAdvantageNumber(int value) => value > 0
      ? '+$value'
      : value < 0
      ? '−${-value}'
      : '0';

  Widget advantageQuickStatTile() {
    final bonus = vantaggioTiroBonus();
    return quickStatTile(
      label: t('Vantaggio', 'Advantage'),
      value: _rollAdvantageNumber(bonus),
      valueBuilder: () => _rollAdvantageNumber(vantaggioTiroBonus()),
      icon: Icons.balance_rounded,
      color: bonus < 0 ? Colors.redAccent : _dodgeCopper,
      onTap: puoModificareSchivateOculum ? _chooseRollAdvantage : null,
    );
  }

  Widget advantageActionButton() {
    final bonus = vantaggioTiroBonus();
    final color = bonus < 0 ? const Color(0xFFF29A96) : _dodgeCopper;
    return OutlinedButton.icon(
      key: const ValueKey('mobile-advantage'),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        backgroundColor: _dodgeInk,
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: .72)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      onPressed: puoModificareSchivateOculum ? _chooseRollAdvantage : null,
      icon: const Icon(Icons.balance_rounded),
      label: Text(
        '${t('Vantaggio', 'Advantage')} ${_rollAdvantageNumber(bonus)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Future<void> _chooseRollAdvantage() async {
    final origin = _dodgeSheet;
    final current = canonicalVantaggioTiroName(vantaggioTiroSelezionato);
    final choice = await _openDodgeDialog<String>(
      (dialogContext) => _OculumDodgeDialog(
        title: t('Vantaggio e svantaggio', 'Advantage and disadvantage'),
        subtitle: t(
          'Tiri di statistica, VC, CM e Iniziativa',
          'Stat rolls, VC, CM and Initiative',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final option in vantaggioTiroOptions())
              ListTile(
                dense: true,
                selected: option.key == current,
                selectedColor: _dodgeCopper,
                title: Text(option.key),
                leading: option.key == current
                    ? const Icon(Icons.check, size: 17)
                    : null,
                trailing: Text(
                  _rollAdvantageNumber(option.value),
                  style: TextStyle(
                    color: option.value < 0 ? Colors.redAccent : _dodgeCopper,
                  ),
                ),
                onTap: () {
                  if (ModalRoute.of(dialogContext)?.isCurrent == true) {
                    Navigator.of(dialogContext).pop(option.key);
                  }
                },
              ),
          ],
        ),
      ),
    );
    if (choice != null && _dodgeSheetStillCurrent(origin)) {
      _setRollAdvantage(choice);
    }
  }

  Widget advantageModifierDropdown() {
    final safeValue = canonicalVantaggioTiroName(vantaggioTiroSelezionato);
    final selected = vantaggioTiroOptions().firstWhere(
      (option) => option.key == safeValue,
      orElse: () => const MapEntry('Normale', 0),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey(safeValue),
          initialValue: safeValue,
          isExpanded: true,
          dropdownColor: const Color(0xFF11131A),
          decoration: fieldDecoration(
            t('Vantaggio / Svantaggio tiri', 'Roll Advantage / Disadvantage'),
          ),
          items: [
            for (final option in vantaggioTiroOptions())
              DropdownMenuItem<String>(
                value: option.key,
                child: Text(
                  option.value == 0
                      ? option.key
                      : '${option.key} (${option.value > 0 ? '+' : ''}${option.value})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: puoModificareSchivateOculum
              ? (value) {
                  if (value != null) _setRollAdvantage(value);
                }
              : null,
        ),
        const SizedBox(height: 8),
        smallInfoText(
          selected.value == 0
              ? t('Nessun bonus o malus ai tiri.', 'No roll bonus or penalty.')
              : t(
                  'Si applica ai tiri di statistica, VC, CM e iniziativa: ${selected.value > 0 ? '+' : ''}${selected.value}.',
                  'Applies to stat rolls, VC, CM and initiative: ${selected.value > 0 ? '+' : ''}${selected.value}.',
                ),
          color: selected.value >= 0 ? tertiaryColor : Colors.redAccent,
        ),
      ],
    );
  }

  Widget rollDifficultyField({bool compact = false}) {
    return campoTesto(
      label: 'DT (${t('Difficolta Tiro', 'Roll Difficulty')})',
      controller: difficoltaTiroController,
      helper: compact
          ? null
          : t(
              '0 e neutro. Un valore positivo viene sottratto a tutti i tiri; un valore negativo li rende piu facili. I critici naturali restano invariati.',
              '0 is neutral. A positive value is subtracted from every roll; a negative value makes rolls easier. Natural criticals remain unchanged.',
            ),
    );
  }

  Widget dadoOverlayCentrale({bool fight = false}) {
    return ValueListenableBuilder<int>(
      valueListenable: diceOverlayRevision,
      builder: (context, revision, child) {
        final overlayResultColor = overlayCriticoUno
            ? Colors.redAccent
            : overlayCriticoVenti
            ? tertiaryColor
            : primaryColor;

        return IgnorePointer(
          ignoring: !mostraOverlayDado || !dadoOverlayDismissibile,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: dadoOverlayDismissibile
                ? () {
                    dadoOverlayTimer?.cancel();
                    dadoOverlayRevealTimer?.cancel();
                    mostraOverlayDado = false;
                    dadoOverlayMostraRisultato = false;
                    dadoOverlayDismissibile = false;
                    notifyDiceOverlayChanged();
                  }
                : null,
            child: AnimatedOpacity(
              opacity: mostraOverlayDado ? 1 : 0,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              child: Center(
                child: AnimatedScale(
                  scale: mostraOverlayDado ? 1.0 : 0.55,
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  child: slotMachineRollsEnabled
                      ? _slotMachineDiceOverlay(overlayResultColor)
                      : Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.20),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: overlayCriticoVenti
                                    ? tertiaryColor.withValues(alpha: 0.14)
                                    : primaryColor.withValues(alpha: 0.10),
                                blurRadius: overlayCriticoVenti ? 12 : 7,
                                spreadRadius: overlayCriticoVenti ? 1.5 : 0.5,
                              ),
                            ],
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              TweenAnimationBuilder<double>(
                                key: ValueKey('dice_spin_$dadoOverlaySpinSeed'),
                                tween: Tween<double>(begin: 0, end: 2 * pi),
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 900),
                                curve: Curves.easeOutCubic,
                                builder: (context, angle, child) =>
                                    Transform.rotate(
                                      key: const ValueKey(
                                        'dice_silhouette_rotation',
                                      ),
                                      angle: angle,
                                      child: child,
                                    ),
                                child: RepaintBoundary(
                                  child: D20Widget(
                                    text: '',
                                    fillColor: secondaryColor,
                                    textColor: overlayResultColor,
                                    glow: overlayCriticoVenti,
                                    tertiaryColor: tertiaryColor,
                                    faces: dadoOverlayFacce,
                                  ),
                                ),
                              ),
                              AnimatedOpacity(
                                opacity: dadoOverlayMostraRisultato ? 1 : 0,
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 120),
                                child: ConstrainedBox(
                                  constraints: fight
                                      ? switch (dadoOverlayFacce) {
                                          3 => const BoxConstraints(
                                            maxWidth: 42,
                                            maxHeight: 30,
                                          ),
                                          4 => const BoxConstraints(
                                            maxWidth: 58,
                                            maxHeight: 36,
                                          ),
                                          _ => const BoxConstraints(
                                            maxWidth: 74,
                                            maxHeight: 44,
                                          ),
                                        }
                                      : const BoxConstraints(maxWidth: 104),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      dadoOverlay,
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      style: TextStyle(
                                        color: overlayResultColor,
                                        fontSize: dadoOverlay.length > 8
                                            ? 22
                                            : dadoOverlay.length > 4
                                            ? 28
                                            : 40,
                                        fontWeight: FontWeight.w900,
                                        decoration: TextDecoration.none,
                                        shadows: [
                                          Shadow(
                                            color: Colors.black.withValues(
                                              alpha: 0.92,
                                            ),
                                            blurRadius: 5,
                                          ),
                                          Shadow(
                                            color: tertiaryColor.withValues(
                                              alpha: 0.32,
                                            ),
                                            blurRadius: 8,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _slotMachineDiceOverlay(Color resultColor) {
    final reels = dadoOverlay
        .split('|')
        .map((value) => value.trim().split('\n').first)
        .where((value) => value.isNotEmpty)
        .toList(growable: false);
    final shown = reels.length == 3 ? reels : const <String>['?', '?', '?'];
    return Container(
      width: 420,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF14111E),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: resultColor, width: 3),
        boxShadow: <BoxShadow>[
          BoxShadow(color: resultColor.withValues(alpha: .35), blurRadius: 22),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            'OCULUM SLOT',
            style: TextStyle(
              color: resultColor,
              fontWeight: FontWeight.w900,
              letterSpacing: 3,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              for (var i = 0; i < 3; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: i == 2 ? 0 : 8),
                    child: AnimatedContainer(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : Duration(milliseconds: 220 + i * 160),
                      curve: Curves.easeOutBack,
                      height: 104,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: .65),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: resultColor.withValues(alpha: .8),
                          width: 2,
                        ),
                      ),
                      child: AnimatedOpacity(
                        opacity: dadoOverlayMostraRisultato ? 1 : .18,
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 180),
                        child: Text(
                          shown[i],
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: TextStyle(
                            color: resultColor,
                            fontWeight: FontWeight.w900,
                            fontSize: shown[i].length > 10 ? 16 : 20,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            overlayCriticoUno
                ? t('CRITICO NEGATIVO', 'NEGATIVE CRITICAL')
                : overlayCriticoVenti
                ? t('CRITICO POSITIVO', 'POSITIVE CRITICAL')
                : t('Tocca per chiudere', 'Tap to close'),
            style: TextStyle(color: resultColor, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  Widget aggiustaNucleoResultPanel(OculumAggiustaNucleoResult result) {
    final maximum = max(1, result.integrityMaximum);
    final fraction = (result.integrityAfter / maximum).clamp(0.0, 1.0);
    final recoveryColor = result.effectiveRecovery > 0
        ? Colors.greenAccent
        : Colors.orangeAccent;

    return gothicPanel(
      borderColor: tertiaryColor,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: tertiaryColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: tertiaryColor.withValues(alpha: 0.65),
                  ),
                ),
                child: Icon(Icons.build_circle_outlined, color: tertiaryColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('Aggiusta nucleo completato', 'Repair core completed'),
                      style: TextStyle(
                        color: tertiaryColor,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      cleanUiText(result.artName),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.lock, color: Colors.grey.shade400, size: 18),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.28),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: tertiaryColor.withValues(alpha: 0.32)),
            ),
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${result.d10}',
                          style: TextStyle(color: primaryColor),
                        ),
                        TextSpan(
                          text: result.medicine >= 0
                              ? '  +  ${result.medicine}'
                              : '  −  ${result.medicine.abs()}',
                          style: const TextStyle(color: Colors.lightBlueAccent),
                        ),
                        const TextSpan(
                          text: '  =  ',
                          style: TextStyle(color: Colors.white70),
                        ),
                        TextSpan(
                          text: '${result.rawTotal}',
                          style: const TextStyle(color: Colors.white),
                        ),
                        const TextSpan(
                          text: '   →   ',
                          style: TextStyle(color: Colors.white54),
                        ),
                        TextSpan(
                          text: '${result.roundedTotal}',
                          style: TextStyle(color: tertiaryColor),
                        ),
                      ],
                      style: const TextStyle(
                        fontSize: 26,
                        height: 1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${t('d10', 'd10')}  +  ${t('Medicina', 'Medicine')}  =  '
                  '${t('totale', 'total')}  →  ${t('arrotondato', 'rounded')}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey.shade400,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: recoveryColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: recoveryColor.withValues(alpha: 0.55)),
            ),
            child: Column(
              children: [
                Text(
                  result.effectiveRecovery > 0
                      ? '+${result.effectiveRecovery}'
                      : '0',
                  style: TextStyle(
                    color: recoveryColor,
                    fontSize: 42,
                    height: 1,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  t(
                    'Integrità Art recuperata',
                    'Art Integrity actually recovered',
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 9,
                    color: artIntegrityColorForValue(
                      result.integrityAfter,
                      maximum,
                    ),
                    backgroundColor: Colors.black45,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  '${result.integrityBefore} → '
                  '${result.integrityAfter} / $maximum',
                  style: TextStyle(
                    color: Colors.grey.shade200,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          if (result.lostRecovery > 0) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: Colors.orangeAccent.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Colors.orangeAccent.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline,
                    color: Colors.orangeAccent,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      t(
                        '${result.lostRecovery} punti non applicati perché l’Art ha raggiunto il massimo.',
                        '${result.lostRecovery} points were not applied because the Art reached its maximum.',
                      ),
                      style: const TextStyle(
                        color: Colors.orangeAccent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            t(
              'Utilizzo registrato · disponibile di nuovo dopo il prossimo riposo lungo.',
              'Use recorded: the command is locked on every Art until the next long rest.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.grey.shade400,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget diceResultPanel() {
    return ValueListenableBuilder<int>(
      valueListenable: diceResultRevision,
      builder: (context, revision, child) {
        final review = sheetRollReview;
        if (review != null) return sheetRollReviewPanel(review);
        final coreRepairResult = ultimoRisultatoAggiustaNucleo;
        if (coreRepairResult != null && coreRepairResult.message == risultato) {
          return aggiustaNucleoResultPanel(coreRepairResult);
        }
        return gothicPanel(
          borderColor: tiroCriticoVenti
              ? tertiaryColor
              : tiroCriticoUno
              ? Colors.redAccent
              : primaryColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                t('Risultato', 'Result'),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: primaryColor,
                ),
              ),
              const SizedBox(height: 16),
              if (dadoMostrato.isNotEmpty)
                RepaintBoundary(
                  child: D20Widget(
                    text: dadoMostrato,
                    fillColor: secondaryColor,
                    textColor: tiroCriticoUno
                        ? Colors.redAccent
                        : tiroCriticoVenti
                        ? tertiaryColor
                        : primaryColor,
                    glow: tiroCriticoVenti,
                    tertiaryColor: tertiaryColor,
                    faces: dadoMostratoFacce,
                  ),
                ),
              if (dadoMostrato.isNotEmpty) const SizedBox(height: 18),
              combatLogText(
                cleanUiText(risultato),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              sheetWeakPointSummary(),
            ],
          ),
        );
      },
    );
  }

  Widget compactSlider({
    required String label,
    required double value,
    required double min,
    required double max,
    int? divisions,
    required String valueText,
    required void Function(double) onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 34,
          child: Text(
            label,
            style: TextStyle(
              color: primaryColor,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            label: valueText,
            activeColor: tertiaryColor,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 48,
          child: Text(
            valueText,
            textAlign: TextAlign.right,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          ),
        ),
      ],
    );
  }

  // =====================================================
}
