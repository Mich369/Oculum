part of 'stage.dart';

final _editorStyle = ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: mint,
    brightness: Brightness.dark,
    primary: mint,
    surface: const Color(0xff081d26),
  ),
);

class _FieldEditor extends StatefulWidget {
  const _FieldEditor({
    required this.value,
    required this.selected,
    required this.onSelect,
    required this.comparing,
    required this.compare,
    required this.teams,
    required this.own,
    required this.teamKey,
    required this.mode,
    required this.tint,
    required this.hasMaster,
    required this.hasMonster,
    required this.change,
    required this.save,
    required this.cancel,
    required this.horizontal,
    required this.sample,
    required this.temporary,
  });
  final FieldInk value;
  final bool comparing;
  final ValueChanged<bool> compare;
  final String? selected, own;
  final ValueChanged<String?> onSelect;
  final List<Fighter> teams;
  final String Function(String) teamKey;
  final String mode;
  final Color tint;
  final bool hasMaster, hasMonster, horizontal, sample, temporary;
  final ValueChanged<FieldInk> change;
  final VoidCallback save, cancel;
  @override
  State<_FieldEditor> createState() => _FieldEditorState();
}

const _pip = Color(0xff9ec2c4);
const _inkLine = Color(0xff305159);
const _inkCard = Color(0xff102f37);
const _jewels = [
  ('Marea', 0xff65f6cf, 0xff086dbe),
  ('Tramonto', 0xffffbb51, 0xffc31244),
  ('Iris', 0xffdba8ff, 0xff4737bc),
  ('Aurora', 0xffe6f681, 0xff149576),
  ('Corallo', 0xffff767a, 0xff9e237b),
  ('Ghiaccio', 0xffb2ecff, 0xff3769d4),
  ('Ambra', 0xffffe599, 0xffbe5b22),
];
const _landscapes = [
  ('Abissi', 0xff076d7e, 0xff091332),
  ('Vespro', 0xff7c3040, 0xff261432),
  ('Sogno', 0xff504990, 0xff1a1733),
  ('Foresta', 0xff36855e, 0xff08232a),
  ('Melograno', 0xff982745, 0xff2e0e22),
  ('Artico', 0xff307fc3, 0xff101839),
  ('Rame', 0xff916135, 0xff341725),
];
const _directions = [
  Icons.south_east_rounded,
  Icons.east_rounded,
  Icons.south_rounded,
  Icons.radar_outlined,
];

String _hex(Color color) =>
    color.toARGB32().toRadixString(16).substring(2).toUpperCase();
TextStyle _caption([Color color = _pale, double size = 12]) => TextStyle(
  color: color,
  fontSize: size,
  fontWeight: FontWeight.w600,
  letterSpacing: .2,
);

class _FieldEditorState extends State<_FieldEditor> {
  final ScrollController _scroll = ScrollController();
  FightPanels _hexPanels = FightPanels();
  bool end = false;
  // History is private to this editor route. One drag makes one entry.
  // Never save previous colours alongside the applied palette.
  final _undo = <FieldInk>[], _redo = <FieldInk>[];
  final _touches = <int>{};
  bool _newTouch = false;

  void _edit(FieldInk next) {
    final old = widget.value;
    if (old.base == next.base &&
        old.source == next.source &&
        mapEquals(old.teams, next.teams)) {
      if (widget.comparing) widget.compare(false);
      return;
    }
    if (_touches.isEmpty || _newTouch) {
      _newTouch = false;
      if (_undo.length >= 32) _undo.removeAt(0);
      _undo.add(old);
    }
    _redo.clear();
    widget.change(next);
  }

  void _recall({bool redo = false}) {
    final history = redo ? _redo : _undo;
    if (history.isEmpty || _touches.isNotEmpty) return;
    (redo ? _undo : _redo).add(widget.value);
    _hue = null;
    _strengths.clear();
    widget.change(history.removeLast());
  }

  Widget _gesture(Widget child) => Listener(
    onPointerDown: (e) {
      if (_touches.isEmpty) _newTouch = true;
      _touches.add(e.pointer);
    },
    onPointerCancel: (e) => _touches.remove(e.pointer),
    onPointerUp: (e) => _touches.remove(e.pointer),
    child: child,
  );

  double? _hue;
  bool get field => widget.selected == null;
  String? get slot => field ? null : widget.teamKey(widget.selected!);
  String get source => widget.value.source ?? widget.mode;
  Fighter? get group =>
      widget.teams.where((a) => a.team == widget.selected).firstOrNull;
  InkRamp? get chosen => field ? widget.value.base : widget.value.teams[slot];
  InkRamp get ink {
    final current = chosen;
    if (current != null) return current;
    final primary = group?.color ?? widget.tint;
    if (field) {
      return InkRamp(primary, primary, strength: source == 'colour' ? 1 : .45);
    }
    final lower = HSLColor.fromColor(primary);
    return InkRamp(
      primary,
      lower
          .withLightness(min(.37, lower.lightness * .6))
          .withHue((lower.hue + 28) % 360)
          .toColor(),
    );
  }

  Color get current => end ? ink.last : ink.first;
  HSVColor get hsv {
    final value = HSVColor.fromColor(current);
    return value.withHue(_hue ?? value.hue);
  }

  void set(InkRamp? paint, {bool keepHue = false}) {
    if (paint == null && field) _strengths.clear();
    if (!keepHue) _hue = null;
    _edit(
      field
          ? widget.value.field(paint, paint == null ? null : source)
          : widget.value.team(slot!, paint),
    );
  }

  void put(Color c, {bool keepHue = false}) => set(
    end ? ink.withChange(last: c) : ink.withChange(first: c),
    keepHue: keepHue,
  );
  void setHSV(HSVColor next) {
    _hue = next.hue;
    put(next.toColor(), keepHue: true);
  }

  void pick(bool second) => setState(() {
    end = second;
    _hue = null;
  });
  @override
  void didUpdateWidget(_FieldEditor old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) {
      _hexPanels.close();
      _hexPanels = FightPanels();
      end = false;
      _hue = null;
      if (_scroll.hasClients) _scroll.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _hexPanels.close();
    _scroll.dispose();
    super.dispose();
  }

  /// A dismissed or invalidated stage never applies input from the old view.
  Future<void> exact() async {
    final panels = _hexPanels;
    final value = await showDialog<Color>(
      context: context,
      builder: (context) => panels.track(context)
          ? Theme(data: _editorStyle, child: _InkHexDialog(current))
          : const SizedBox.shrink(),
    );
    if (mounted && !panels.closed && value != null) put(value);
  }

  Widget action(
    String label,
    IconData icon,
    VoidCallback onTap, {
    Color color = _pale,
  }) => IconButton(
    tooltip: label,
    onPressed: onTap,
    icon: Icon(icon, color: color, size: 20),
    visualDensity: VisualDensity.compact,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 40, height: 40),
  );

  Widget pill(
    String text,
    bool selected,
    VoidCallback onTap, {
    Widget? icon,
    String? hint,
    Gradient? line,
    String? key,
    double height = 40,
  }) {
    final color = selected ? gold : _pale;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Semantics(
        selected: selected,
        button: true,
        child: Tooltip(
          message: hint ?? text,
          child: Material(
            color: selected ? const Color(0xff293a39) : _inkCard,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(7),
              side: BorderSide(color: selected ? gold : _inkLine),
            ),
            child: InkWell(
              key: key == null ? null : ValueKey(key),
              onTap: onTap,
              child: SizedBox(
                height: height,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: widget.teams.length > 3 && line != null
                            ? 3
                            : 6,
                        vertical: line == null ? 2 : 6,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ?icon,
                          if (icon != null && text.isNotEmpty)
                            const SizedBox(width: 4),
                          if (text.isNotEmpty)
                            Flexible(
                              child: Text(
                                text,
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: _caption(color, 12.5),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (line != null)
                      Positioned(
                        left: 1,
                        right: 1,
                        bottom: 1,
                        height: 4,
                        child: DecoratedBox(
                          decoration: BoxDecoration(gradient: line),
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
  }

  Widget targets() {
    final entries = [
      for (final f in widget.teams)
        pill(
          f.teamName.trim().isEmpty ? 'Gruppo' : f.teamName,
          f.team == widget.selected,
          () => widget.onSelect(f.team),
          key: 'ink_team_${f.team}',
          hint: f.team == widget.own
              ? 'La tua squadra · ${f.teamName}'
              : f.teamName,
          icon: f.team == widget.own
              ? const Icon(Icons.person, size: 15, color: gold)
              : null,
          line:
              (widget.value.teams[widget.teamKey(f.team)] ??
                      InkRamp(f.color, f.color))
                  .gradient(edge: true),
        ),
    ];
    final ground = pill(
      'Campo',
      field,
      () => widget.onSelect(null),
      key: 'ink_field',
      line: widget.value.base?.gradient(edge: true),
    );
    return LayoutBuilder(
      builder: (context, box) {
        final enlarged = MediaQuery.textScalerOf(context).scale(12.5) > 14;
        final narrow =
            (box.maxWidth < 344 && entries.length > 3) ||
            (enlarged && entries.length > 2);
        if (entries.length > 4 || narrow) {
          return Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final s in entries)
                        SizedBox(width: enlarged ? 135 : 106, child: s),
                    ],
                  ),
                ),
              ),
              SizedBox(width: 77, child: ground),
            ],
          );
        }
        return Row(
          children: [
            for (final (i, c) in entries.indexed)
              Expanded(
                flex: entries.length > 2 && widget.teams[i].team == widget.own
                    ? 13
                    : 10,
                child: c,
              ),
            Expanded(flex: 10, child: ground),
          ],
        );
      },
    );
  }

  Widget endpoint(bool second) {
    final value = second ? ink.last : ink.first;
    final selected = end == second;
    return Semantics(
      selected: selected,
      button: true,
      child: Tooltip(
        message: second ? 'Secondo colore' : 'Primo colore',
        child: Material(
          color: _inkCard,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9),
            side: BorderSide(
              color: selected ? gold : _inkLine,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: InkWell(
            key: ValueKey('ink_end_${second ? 1 : 0}'),
            onTap: () => pick(second),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  const SizedBox(width: 8),
                  SizedBox.square(
                    dimension: 28,
                    child: CustomPaint(
                      foregroundPainter: TokenBezel(value),
                      child: ClipPath(
                        clipper: const _Seal(6),
                        child: ColoredBox(color: value),
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            second ? 'Fine' : 'Inizio',
                            style: _caption(selected ? gold : _pip, 10),
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '#${_hex(value)}',
                            style: _caption(ivory, 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget colours() => Row(
    children: [
      Expanded(child: endpoint(false)),
      action(
        'Inverti i colori',
        Icons.swap_horiz_rounded,
        () => set(ink.reversed),
        color: gold,
      ),
      Expanded(child: endpoint(true)),
    ],
  );

  Widget jewels() => Row(
    children: [
      for (final (label, a, b) in (field ? _landscapes : _jewels))
        Expanded(
          child: Tooltip(
            message: label,
            child: Semantics(
              button: true,
              selected: ink.first == Color(a) && ink.last == Color(b),
              child: InkWell(
                key: ValueKey('ink_pair_$label'),
                onTap: () => set(
                  InkRamp(
                    Color(a),
                    Color(b),
                    strength:
                        chosen?.strength ??
                        (field ? (source == 'colour' ? .96 : .44) : .72),
                    flow: ink.flow,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 3,
                  ),
                  child: Container(
                    height: 29,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(a), Color(b)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(
                        color: (ink.first == Color(a) && ink.last == Color(b))
                            ? ivory
                            : const Color(0x33ffffff),
                        width: ink.first == Color(a) && ink.last == Color(b)
                            ? 2
                            : 1,
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: (ink.first == Color(a) && ink.last == Color(b))
                        ? const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            shadows: [
                              Shadow(color: Colors.black, blurRadius: 4),
                            ],
                            size: 18,
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget chooseSource() {
    final mode = source;
    void change(String selection) {
      final current = chosen;
      if (current != null) _strengths[mode] = current.strength;
      _edit(
        widget.value.switchSource(
          selection,
          fallback: widget.mode,
          remembered: _strengths[selection],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        Row(
          children: [
            for (final (id, name) in const [
              ('master', 'Master'),
              ('monster', 'Mostro'),
              ('colour', 'Colore'),
            ])
              Expanded(
                child: pill(
                  name,
                  id == mode,
                  () => change(id),
                  key: 'ink_source_$id',
                  hint: switch (id) {
                    'master' => 'Sfondo scelto dal Master',
                    'monster' => 'Immagine del mostro più forte',
                    _ => 'Solo la sfumatura',
                  },
                ),
              ),
          ],
        ),
        if ((mode == 'master' && !widget.hasMaster) ||
            (mode == 'monster' && !widget.hasMonster))
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              widget.hasMonster
                  ? 'Sfondo del Master assente. Vedi il mostro più forte.'
                  : widget.hasMaster
                  ? 'Nessun mostro visibile. Vedi lo sfondo del Master.'
                  : 'Nessuna immagine disponibile. Vedi i colori del campo.',
              style: _caption(_pip, 11),
            ),
          ),
      ],
    );
  }

  Widget flowRow() => Row(
    children: [
      Expanded(
        flex: 8,
        child: Row(
          children: [
            for (final direction in InkFlow.values)
              Expanded(
                child: pill(
                  '',
                  ink.flow == direction,
                  () => set(ink.withChange(flow: direction)),
                  key: 'ink_flow_${direction.name}',
                  icon: Icon(
                    _directions[direction.index],
                    size: 18,
                    color: ink.flow == direction ? gold : ivory,
                  ),
                  hint: direction.title,
                ),
              ),
          ],
        ),
      ),
      const SizedBox(width: 5),
      Expanded(
        flex: 3,
        child: pill(
          'Uniforme',
          ink.first == ink.last,
          () => set(ink.withChange(first: current, last: current)),
          hint: 'Tinta unita',
        ),
      ),
    ],
  );

  Widget strength() {
    final level =
        chosen?.strength ??
        (field
            ? source == 'colour'
                  ? 1.0
                  : 0.0
            : 0.0);
    final percent = '${(level * 100).round()}%';
    final label = field ? 'Intensità del campo' : 'Alone di squadra';
    return Row(
      children: [
        Flexible(
          flex: 4,
          child: Text(label, style: _caption(_pale), maxLines: 2),
        ),
        Expanded(
          flex: 6,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 5,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 15),
              activeTrackColor: gold,
              inactiveTrackColor: const Color(0xff34545c),
              thumbColor: ivory,
            ),
            child: Semantics(
              label: label,
              child: Slider(
                key: const ValueKey('ink_strength'),
                value: level,
                label: percent,
                semanticFormatterCallback: (n) => '${(n * 100).round()}%',
                onChanged: (v) => set(
                  ink.withChange(strength: (v * 100).round() / 100),
                  keepHue: true,
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          width: 41,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(percent, style: _caption(gold, 13)),
          ),
        ),
      ],
    );
  }

  static const collections = [
    ('Laguna', 0, [0, 1, 2, 5]),
    ('Eclissi', 2, [6, 2, 0, 4]),
    ('Selva', 3, [3, 4, 5, 6]),
  ];
  final _strengths = <String, double>{};

  void _replace(FieldInk value) {
    _strengths.clear();
    _hue = null;
    _edit(value);
  }

  void _collection(int land, List<int> indices) {
    final (_, a, b) = _landscapes[land];
    final base = InkRamp(
      Color(a),
      Color(b),
      flow: InkFlow.vertical,
      strength: source == 'colour' ? 1 : .40,
    );
    var result = widget.value.field(base, source);
    var i = 0;
    for (final team in widget.teams) {
      final (_, first, last) = _jewels[indices[i % indices.length]];
      final neutral = team.neutral;
      final paint = neutral
          ? const InkRamp(Color(0xffe6eff1), Color(0xff8b8ba3), strength: .29)
          : InkRamp(
              Color(first),
              Color(last),
              strength: .67,
              flow: i.isEven ? InkFlow.diagonal : InkFlow.vertical,
            );
      if (!neutral) i++;
      result = result.team(widget.teamKey(team.team), paint);
    }
    _replace(result);
  }

  Widget palettes() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Divider(color: _inkLine, height: 13),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('Palette complete', style: _caption(ivory, 13)),
          TextButton(
            onPressed: widget.value.empty
                ? null
                : () => _replace(const FieldInk()),
            style: TextButton.styleFrom(
              foregroundColor: _pip,
              disabledForegroundColor: _inkLine,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              visualDensity: VisualDensity.compact,
            ),
            child: const Text(
              'Colori originali',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
      Row(
        children: [
          for (final (name, land, indices) in collections)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Material(
                  color: _inkCard,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    side: const BorderSide(color: _inkLine),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: InkWell(
                    key: ValueKey('ink_scene_$name'),
                    onTap: () => _collection(land, indices),
                    child: Column(
                      children: [
                        SizedBox(
                          height: 29,
                          width: double.infinity,
                          child: CustomPaint(
                            painter: _PaletteSeal(land, indices),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(name, style: _caption(ivory, 12)),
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
      const SizedBox(height: 12),
    ],
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final low = box.maxHeight < 520;
      final tiny = box.maxHeight < 345;
      final micro = box.maxHeight < 235;
      final margin = box.maxWidth < 345 ? 10.0 : 17.0;
      final own = widget.own != null && widget.selected == widget.own;
      final reset = chosen != null || (field && widget.value.source != null);
      final editing = field
          ? 'Campo'
          : own
          ? 'La tua squadra'
          : group?.neutral == true
          ? 'Neutrali'
          : group?.teamName ?? 'Squadra';
      final title = Row(
        children: [
          if (!tiny && box.maxWidth >= 365)
            SizedBox.square(
              dimension: 33,
              child: CustomPaint(
                painter: _Compass(gold, active: true),
                child: const Center(
                  child: Icon(Icons.palette_outlined, size: 16, color: gold),
                ),
              ),
            ),
          if (!tiny && box.maxWidth >= 365) const SizedBox(width: 9),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!low)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      widget.sample
                          ? 'PROVA    /    SOLO PER TE'
                          : 'OCULUM    /    SOLO PER TE',
                      style: const TextStyle(
                        color: _pip,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.75,
                      ),
                    ),
                  ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    children: [
                      Text(
                        'Colori del Fight',
                        style: TextStyle(
                          color: ivory,
                          fontFamily: 'serif',
                          fontSize: low ? 19 : 24,
                          height: 1.25,
                        ),
                      ),
                      if (low)
                        Text('    SOLO PER TE', style: _caption(gold, 9)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          for (final redo in [false, true])
            IconButton(
              key: ValueKey(redo ? 'ink_redo' : 'ink_undo'),
              tooltip: redo ? 'Ripeti modifica' : 'Annulla modifica',
              onPressed: (redo ? _redo : _undo).isEmpty
                  ? null
                  : () => _recall(redo: redo),
              color: _pale,
              disabledColor: const Color(0xff54727a),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 38, height: 40),
              icon: Icon(redo ? Icons.redo : Icons.undo, size: 20),
            ),
          action('Annulla', Icons.close, widget.cancel),
        ],
      );
      final toolbar = widget.comparing
          ? Semantics(
              liveRegion: true,
              child: TextButton.icon(
                key: const ValueKey('ink_return'),
                onPressed: () => widget.compare(false),
                style: TextButton.styleFrom(
                  backgroundColor: const Color(0xff263a39),
                  foregroundColor: gold,
                ),
                icon: const Icon(Icons.compare_outlined),
                label: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Originale  ·  Torna ai tuoi colori'),
                ),
              ),
            )
          : Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const ValueKey('ink_reset'),
                      style: TextButton.styleFrom(
                        foregroundColor: _pale,
                        disabledForegroundColor: _pip.withValues(alpha: .62),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      icon: const Icon(Icons.restart_alt, size: 19),
                      onPressed: reset ? () => set(null) : null,
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Ripristina'),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('ink_compare'),
                  tooltip: 'Confronta con i colori originali',
                  onPressed: widget.value.empty
                      ? null
                      : () => widget.compare(true),
                  color: _pale,
                  icon: const Icon(Icons.compare_outlined, size: 21),
                ),
                Expanded(
                  child: FilledButton.icon(
                    key: const ValueKey('ink_apply'),
                    onPressed: widget.save,
                    style: FilledButton.styleFrom(
                      backgroundColor: gold,
                      foregroundColor: _night,
                      minimumSize: const Size(0, 43),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                    ),
                    icon: const Icon(Icons.done_rounded, size: 19),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Applica',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
      final content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (micro) title,
          if (micro) targets(),
          if (field) chooseSource(),
          SizedBox(height: low ? 6 : 11),
          Row(
            children: [
              Expanded(
                child: Text(
                  editing,
                  style: _caption(gold, 14),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
              Flexible(
                flex: 1,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    key: const ValueKey('ink_hex'),
                    onPressed: exact,
                    style: TextButton.styleFrom(
                      foregroundColor: _pale,
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 15),
                    label: const Text('Codice HEX'),
                  ),
                ),
              ),
            ],
          ),
          colours(),
          const SizedBox(height: 7),
          Container(
            height: 9,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              gradient: ink.gradient(edge: true),
            ),
          ),
          const SizedBox(height: 4),
          jewels(),
          const SizedBox(height: 6),
          _gesture(
            _InkPicker(
              value: hsv,
              change: setHSV,
              height: box.maxHeight > 700
                  ? 148
                  : low
                  ? 88
                  : 112,
            ),
          ),
          const SizedBox(height: 12),
          flowRow(),
          _gesture(strength()),
          palettes(),
          if (!low) const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2, right: 7),
                child: Icon(Icons.visibility_outlined, size: 15, color: _pip),
              ),
              Expanded(
                child: Text(
                  widget.temporary
                      ? 'Preferenze non disponibili. Colori temporanei.'
                      : widget.sample
                      ? 'Anteprima privata. Ricaricando la pagina torni ai colori iniziali.'
                      : 'Solo su questo dispositivo, per la scheda corrente. Le altre visuali restano invariate.',
                  style: const TextStyle(
                    color: _pip,
                    fontSize: 12,
                    height: 1.32,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
      );
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): widget.comparing
              ? () => widget.compare(false)
              : widget.cancel,
          for (final meta in [false, true]) ...{
            SingleActivator(
              LogicalKeyboardKey.keyZ,
              control: !meta,
              meta: meta,
            ): () =>
                _recall(),
            SingleActivator(
              LogicalKeyboardKey.keyZ,
              control: !meta,
              meta: meta,
              shift: true,
            ): () =>
                _recall(redo: true),
          },
          const SingleActivator(LogicalKeyboardKey.keyY, control: true): () =>
              _recall(redo: true),
        },
        child: Focus(
          autofocus: true,
          child: Material(
            color: const Color(0xff081d26),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: widget.horizontal
                    ? const Border(left: BorderSide(color: _inkLine))
                    : const Border(top: BorderSide(color: _inkLine)),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xff10303a),
                    Color(0xff071b24),
                    Color(0xff04151d),
                  ],
                  stops: [0, .48, 1],
                ),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: margin),
                child: Column(
                  children: [
                    if (!micro) SizedBox(height: low ? 48 : 73, child: title),
                    if (!micro) targets(),
                    Expanded(
                      child: Scrollbar(
                        controller: _scroll,
                        child: SingleChildScrollView(
                          controller: _scroll,
                          key: const ValueKey('ink_scroll'),
                          child: content,
                        ),
                      ),
                    ),
                    const Divider(height: 1, color: _inkLine),
                    SizedBox(
                      height: tiny
                          ? 48
                          : low
                          ? 57
                          : 69,
                      child: toolbar,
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

class _InkPicker extends StatelessWidget {
  const _InkPicker({
    required this.value,
    required this.change,
    required this.height,
  });
  final HSVColor value;
  final ValueChanged<HSVColor> change;
  final double height;

  @override
  Widget build(BuildContext context) {
    final hue = value.withSaturation(1).withValue(1).toColor();
    Widget control(bool spectrum) {
      final label = spectrum ? 'Tonalità' : 'Saturazione e luminosità';
      String description(HSVColor color) => spectrum
          ? '${color.hue.round()}°'
          : '${(color.saturation * 100).round()}% · ${(color.value * 100).round()}%';
      HSVColor adjusted(double amount) => spectrum
          ? value.withHue((value.hue + amount * 360) % 360)
          : value.withValue((value.value + amount).clamp(0, 1));
      final more = adjusted(.04), less = adjusted(-.04);

      return LayoutBuilder(
        builder: (context, box) {
          const knob = 16.0;
          final w = box.maxWidth;
          final h = box.maxHeight;
          final x = spectrum ? w * .5 : w * value.saturation;
          final y = spectrum ? h * value.hue / 360 : h * (1 - value.value);
          void handle(Offset local) {
            if (w <= 0 || h <= 0) return;
            final a = unit(local.dx / w), b = unit(local.dy / h);
            if (spectrum) {
              change(value.withHue(min(359.99, b * 360)));
            } else {
              change(value.withSaturation(a).withValue(1 - b));
            }
          }

          return Semantics(
            label: label,
            value: description(value),
            increasedValue: description(more),
            decreasedValue: description(less),
            onIncrease: () => change(more),
            onDecrease: () => change(less),
            child: GestureDetector(
              key: ValueKey(spectrum ? 'ink_hue' : 'ink_matrix'),
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => handle(d.localPosition),
              onPanStart: (d) => handle(d.localPosition),
              onPanUpdate: (d) => handle(d.localPosition),
              child: MouseRegion(
                cursor: SystemMouseCursors.precise,
                child: Stack(
                  fit: StackFit.expand,
                  clipBehavior: Clip.none,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: spectrum
                          ? const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0xffff0000),
                                    Color(0xffffff00),
                                    Color(0xff00ff00),
                                    Color(0xff00ffff),
                                    Color(0xff0000ff),
                                    Color(0xffff00ff),
                                    Color(0xffff0000),
                                  ],
                                ),
                              ),
                            )
                          : DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [Colors.white, hue],
                                ),
                              ),
                              child: const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [Color(0x00000000), Colors.black],
                                  ),
                                ),
                              ),
                            ),
                    ),
                    Positioned(
                      left: spectrum
                          ? -2
                          : x.clamp(6.0, max(6, w - 6)) - knob * .5,
                      top:
                          y.clamp(4.0, max(4, h - 4)) -
                          (spectrum ? 4 : knob * .5),
                      width: spectrum ? w + 4 : knob,
                      height: spectrum ? 8 : knob,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(
                              spectrum ? 3 : 12,
                            ),
                            color: spectrum ? null : value.toColor(),
                            border: Border.all(width: 2.2, color: Colors.white),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black54,
                                spreadRadius: 1,
                                blurRadius: 3,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    }

    return SizedBox(
      height: height,
      child: Row(
        children: [
          Expanded(child: control(false)),
          const SizedBox(width: 13),
          SizedBox(width: 34, child: control(true)),
          const SizedBox(width: 3),
        ],
      ),
    );
  }
}

class _InkHexDialog extends StatefulWidget {
  const _InkHexDialog(this.original);
  final Color original;
  @override
  State<_InkHexDialog> createState() => _InkHexState();
}

class _InkHexState extends State<_InkHexDialog> {
  late final text = TextEditingController(text: _hex(widget.original))
    ..selection = const TextSelection(baseOffset: 0, extentOffset: 6);
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  String get digits => text.text.trim().replaceFirst(RegExp(r'^#'), '');
  bool get valid => RegExp(r'^[a-fA-F0-9]{6}$').hasMatch(digits);
  void confirm() {
    if (valid) {
      Navigator.pop(context, Color(0xff000000 | int.parse(digits, radix: 16)));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: _night,
    title: const Text('Colore esatto', style: TextStyle(color: ivory)),
    scrollable: true,
    content: TextField(
      key: const ValueKey('ink_hex_text'),
      controller: text,
      autofocus: true,
      autocorrect: false,
      enableSuggestions: false,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp('[#0-9a-fA-F]')),
      ],
      style: const TextStyle(color: ivory),
      decoration: InputDecoration(
        labelText: 'Codice HEX',
        hintText: '#RRGGBB',
        labelStyle: const TextStyle(color: _pip),
        errorText: valid ? null : 'Usa sei cifre da 0 a 9 e da A a F.',
      ),
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => confirm(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annulla', style: TextStyle(color: _pale)),
      ),
      FilledButton(
        onPressed: valid ? confirm : null,
        child: const Text('Conferma'),
      ),
    ],
  );
}

class _PaletteSeal extends CustomPainter {
  const _PaletteSeal(this.land, this.sides);
  final int land;
  final List<int> sides;
  @override
  void paint(Canvas canvas, Size size) {
    final (_, a, b) = _landscapes[land];
    final box = Offset.zero & size;
    final pen = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(a), Color(b)],
      ).createShader(box);
    canvas.drawRect(box, pen);
    for (final (i, side) in sides.take(3).indexed) {
      final (_, c, d) = _jewels[side];
      final pos = box.center + Offset((i - 1) * min(21.0, size.width * .24), 0);
      final radius = i == 1 ? 12.0 : 8.5;
      final shape = polygon(pos, radius, 6, spin: -pi / 2);
      final ink = InkRamp(Color(c), Color(d));
      canvas.drawPath(
        shape,
        pen..shader = ink.gradient().createShader(shape.getBounds()),
      );
      canvas.drawPath(
        shape,
        Paint()
          ..color = alpha(ivory, .64)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .7,
      );
      canvas.drawPath(
        polygon(pos, radius * .57, 6, spin: -pi / 2),
        Paint()..color = alpha(_night, .64),
      );
      canvas.drawPath(polygon(pos, 2.4, 4), Paint()..color = Color(c));
    }
  }

  @override
  bool shouldRepaint(_PaletteSeal old) =>
      old.land != land || !listEquals(old.sides, sides);
}
