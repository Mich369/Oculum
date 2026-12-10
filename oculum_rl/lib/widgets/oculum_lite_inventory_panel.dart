import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:flutter/material.dart';

import '../game/oculum_lite_run.dart';
import 'oculum_lite_arena.dart';

Future<void> showLiteInventoryGrid(
  BuildContext context, {
  required Listenable refresh,
  required LiteInventoryGrid? Function() read,
  required bool Function() canEdit,
  required bool Function(String, LiteInventoryPlacement) onPlace,
  bool Function(String)? onDrop,
  bool Function(int)? onPickUp,
  LiteQuickSlots? Function()? readQuickSlots,
  bool Function(int, LiteWeapon?)? onQuickWeapon,
  bool Function(LiteScroll?)? onQuickScroll,
}) => showDialog<void>(
  context: context,
  builder: (_) => _InventoryDialog(
    refresh: refresh,
    read: read,
    canEdit: canEdit,
    onPlace: onPlace,
    onDrop: onDrop,
    onPickUp: onPickUp,
    readQuickSlots: readQuickSlots,
    onQuickWeapon: onQuickWeapon,
    onQuickScroll: onQuickScroll,
  ),
);

class _InventoryDialog extends StatefulWidget {
  const _InventoryDialog({
    required this.refresh,
    required this.read,
    required this.canEdit,
    required this.onPlace,
    required this.onDrop,
    required this.onPickUp,
    required this.readQuickSlots,
    required this.onQuickWeapon,
    required this.onQuickScroll,
  });

  final Listenable refresh;
  final LiteInventoryGrid? Function() read;
  final bool Function() canEdit;
  final bool Function(String, LiteInventoryPlacement) onPlace;
  final bool Function(String)? onDrop;
  final bool Function(int)? onPickUp;
  final LiteQuickSlots? Function()? readQuickSlots;
  final bool Function(int, LiteWeapon?)? onQuickWeapon;
  final bool Function(LiteScroll?)? onQuickScroll;

  @override
  State<_InventoryDialog> createState() => _InventoryDialogState();
}

class _InventoryDialogState extends State<_InventoryDialog> {
  final _boardKey = GlobalKey();
  final _horizontal = ScrollController();
  final _vertical = ScrollController();
  String? _selected;
  int _turns = 0;
  Point<int>? _hover;
  bool Function(LiteInventoryGrid)? _pending;
  Timer? _confirm;
  String? _message;

  @override
  void dispose() {
    _confirm?.cancel();
    _horizontal.dispose();
    _vertical.dispose();
    super.dispose();
  }

  LiteInventoryEntry? _find(LiteInventoryGrid? grid, String? id) =>
      grid?.entries.where((entry) => entry.item.id == id).firstOrNull;

  bool _confirmed(LiteInventoryGrid? grid) =>
      grid != null && (_pending?.call(grid) ?? true);

  void _select(LiteInventoryEntry entry) => setState(() {
    _selected = entry.item.id;
    _turns = entry.placement?.turns ?? 0;
    _hover = null;
    _message = null;
  });

  Point<int>? _cell(Offset local, double extent, int side) {
    final x = (local.dx / extent).floor(), y = (local.dy / extent).floor();
    return x >= 0 && x < side && y >= 0 && y < side ? Point(x, y) : null;
  }

  Point<int>? _dragCell(Offset global, double extent, int side) {
    final box = _boardKey.currentContext?.findRenderObject();
    return box is RenderBox
        ? _cell(box.globalToLocal(global), extent, side)
        : null;
  }

  void _setHover(Point<int>? cell) {
    if (mounted && _hover != cell) setState(() => _hover = cell);
  }

  void _place(String id, Point<int> to, int turns) {
    final grid = widget.read();
    if (!widget.canEdit() ||
        grid == null ||
        _pending != null && !_confirmed(grid)) {
      return;
    }
    final spot = (x: to.x, y: to.y, turns: turns);
    if (!grid.canPlace(id, spot)) {
      setState(() => _message = 'La forma non entra nella posizione scelta.');
      return;
    }
    if (_find(grid, id)?.placement == spot) return;
    if (!widget.onPlace(id, spot)) {
      setState(() => _message = 'Spostamento non disponibile. Riprova.');
      return;
    }
    _waitForGrid(
      (grid) => _find(grid, id)?.placement == spot,
      'Spostamento non confermato. Riprova.',
    );
  }

  void _waitForGrid(
    bool Function(LiteInventoryGrid) confirmed,
    String failedMessage,
  ) {
    _confirm?.cancel();
    setState(() {
      _pending = confirmed;
      _message = null;
    });
    _confirm = Timer(const Duration(seconds: 4), () {
      final placed = _confirmed(widget.read());
      setState(() {
        _pending = null;
        if (!placed) _message = failedMessage;
      });
    });
  }

  void _drop(String id) {
    final grid = widget.read();
    if (!widget.canEdit() ||
        grid == null ||
        !_confirmed(grid) ||
        !grid.droppableIds.contains(id)) {
      return;
    }
    if (widget.onDrop?.call(id) != true) {
      setState(() => _message = 'Oggetto ancora nell’inventario.');
      return;
    }
    _waitForGrid(
      (grid) => _find(grid, id) == null,
      'Oggetto ancora nell’inventario.',
    );
  }

  void _pickUp(LiteInventoryDrop drop) {
    final grid = widget.read();
    if (!widget.canEdit() || !_confirmed(grid)) return;
    final before = _find(grid, drop.item.id)?.item.quantity ?? 0;
    final fusion = drop.fusion;
    if (widget.onPickUp?.call(drop.id) != true) {
      setState(() => _message = 'Oggetto ancora a terra. Controlla lo spazio.');
      return;
    }
    _waitForGrid(
      (grid) =>
          (_find(grid, drop.item.id)?.item.quantity ?? 0) >=
              before + drop.item.quantity &&
          (fusion == null ||
              grid.fusion?.primary == fusion.primary &&
                  grid.fusion?.secondary == fusion.secondary),
      'Raccolta non confermata. Controlla lo spazio.',
    );
  }

  void _tap(LiteInventoryGrid grid, Point<int> cell) {
    final selected = _find(grid, _selected);
    if (selected == null) {
      if (_find(grid, grid.occupied[cell]) case final entry?) _select(entry);
      return;
    }
    _place(selected.item.id, cell, _turns);
  }

  Widget _dragItem(
    LiteInventoryEntry entry, {
    required bool editable,
    required Widget child,
  }) {
    final item = entry.item;
    return Draggable<String>(
      data: item.id,
      maxSimultaneousDrags: editable ? 1 : 0,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      onDragStarted: () {
        if (_selected != item.id) _select(entry);
      },
      onDragEnd: (_) => _setHover(null),
      feedback: Material(
        borderRadius: BorderRadius.circular(14),
        color: const Color(0xff46313c),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            _itemLabel(item),
            style: const TextStyle(color: Color(0xffffe6c6)),
          ),
        ),
      ),
      child: child,
    );
  }

  Widget _itemChip(LiteInventoryEntry entry, {required bool editable}) {
    final item = entry.item;
    return _dragItem(
      entry,
      editable: editable,
      child: ChoiceChip(
        key: ValueKey('inventory-item-${item.id}'),
        avatar: _inventoryIllustration(item, 17),
        selected: _selected == item.id,
        label: Text(_itemLabel(item)),
        onSelected: (selected) {
          if (selected) {
            _select(entry);
          } else {
            setState(() {
              _selected = null;
              _hover = null;
              _message = null;
            });
          }
        },
      ),
    );
  }

  Widget _board(
    LiteInventoryGrid grid,
    LiteInventoryEntry? selected,
    bool editable,
  ) => LayoutBuilder(
    builder: (context, constraints) {
      final extent = (constraints.maxWidth / grid.side).clamp(34.0, 62.0);
      final size = grid.side * extent;
      final focusCell =
          _hover ??
          (selected?.placement == null
              ? null
              : Point(selected!.placement!.x, selected.placement!.y));
      final origin = focusCell == null
          ? null
          : (x: focusCell.x, y: focusCell.y, turns: _turns);
      final preview = selected == null || origin == null
          ? const <Point<int>>[]
          : selected.item.shape.cellsAt(origin).toList();
      return SizedBox(
        height: min(size, 290.0),
        child: Scrollbar(
          controller: _vertical,
          child: SingleChildScrollView(
            controller: _vertical,
            primary: false,
            child: Scrollbar(
              controller: _horizontal,
              notificationPredicate: (notice) =>
                  notice.metrics.axis == Axis.horizontal,
              child: SingleChildScrollView(
                controller: _horizontal,
                primary: false,
                scrollDirection: Axis.horizontal,
                child: DragTarget<String>(
                  onWillAcceptWithDetails: (drag) =>
                      editable && _find(grid, drag.data) != null,
                  onMove: (drag) =>
                      _setHover(_dragCell(drag.offset, extent, grid.side)),
                  onLeave: (_) => _setHover(null),
                  onAcceptWithDetails: (drag) {
                    if (_dragCell(drag.offset, extent, grid.side)
                        case final to?) {
                      _place(drag.data, to, _turns);
                    }
                  },
                  builder: (context, candidates, rejected) => MouseRegion(
                    onHover: (event) => _setHover(
                      _cell(event.localPosition, extent, grid.side),
                    ),
                    onExit: (_) => _setHover(null),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (tap) {
                        if (_cell(tap.localPosition, extent, grid.side)
                            case final point?) {
                          _tap(grid, point);
                        }
                      },
                      child: Semantics(
                        label: 'Griglia ${grid.side} per ${grid.side}',
                        child: SizedBox(
                          key: _boardKey,
                          width: size,
                          height: size,
                          child: Stack(
                            key: const ValueKey('inventory-grid-cells'),
                            children: [
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: _InventoryPainter(
                                    grid: grid,
                                    cell: extent,
                                    selected: _selected,
                                    preview: preview,
                                    valid:
                                        origin != null &&
                                        selected != null &&
                                        grid.canPlace(selected.item.id, origin),
                                  ),
                                ),
                              ),
                              for (final entry in grid.entries)
                                if (entry.placement case final spot?)
                                  Positioned(
                                    left: extent * spot.x,
                                    top: extent * spot.y,
                                    width: entry.item.artwork == null
                                        ? extent
                                        : extent * (spot.turns.isOdd
                                            ? entry.item.shape.height
                                            : entry.item.shape.width),
                                    height: entry.item.artwork == null
                                        ? extent
                                        : extent * (spot.turns.isOdd
                                            ? entry.item.shape.width
                                            : entry.item.shape.height),
                                    child: _dragItem(
                                      entry,
                                      editable: editable,
                                      child: Center(
                                        key: ValueKey(
                                          'inventory-shape-${entry.item.id}',
                                        ),
                                        child: RotatedBox(
                                          quarterTurns: entry.item.artwork == null
                                              ? 0
                                              : spot.turns,
                                          child: _inventoryIllustration(
                                            entry.item,
                                            extent * (entry.item.weapon != null
                                                ? .90
                                                : entry.item.artwork == null
                                                ? .43
                                                : 1.56),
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
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _quickSlotMenu<T extends Enum>({
    required String title,
    required String key,
    required T? current,
    required Iterable<T> items,
    required String Function(T) label,
    required bool editable,
    required bool Function(T?) assign,
    required bool Function(LiteQuickSlots, T?) confirmed,
  }) {
    final choices = items.toList();
    return PopupMenuButton<String>(
      key: ValueKey(key),
      enabled: editable,
      tooltip: title,
      onSelected: (name) {
        final item = choices.where((item) => item.name == name).firstOrNull;
        if (item == current) return;
        if (!assign(item)) {
          setState(() => _message = 'Assegnazione non disponibile.');
          return;
        }
        _waitForGrid((_) {
          final slots = widget.readQuickSlots?.call();
          return slots != null && confirmed(slots, item);
        }, 'Assegnazione non confermata.');
      },
      itemBuilder: (_) => [
        if (current != null)
          const PopupMenuItem(value: '-', child: Text('Svuota slot')),
        for (final item in choices)
          PopupMenuItem(value: item.name, child: Text(label(item))),
      ],
      child: Chip(
        avatar: const Icon(Icons.arrow_drop_down, size: 17),
        label: Text(
          title + ' · ' + (current == null ? 'Vuoto' : label(current)),
        ),
      ),
    );
  }

  Widget _quickSlots(LiteQuickSlots slots, bool editable) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('Slot rapidi'),
      Wrap(
        spacing: 6,
        children: [
          for (var index = 0; index < slots.weapons.length; index++)
            _quickSlotMenu<LiteWeapon>(
              title: 'Arma ' + (index + 1).toString(),
              key: 'quick-weapon-' + index.toString(),
              current: slots.weapons[index],
              items: slots.availableWeapons,
              label: (item) =>
                  item.label + (slots.activeWeapon == item ? ' (in mano)' : ''),
              editable: editable && widget.onQuickWeapon != null,
              assign: (item) => widget.onQuickWeapon?.call(index, item) == true,
              confirmed: (updated, item) => updated.weapons[index] == item,
            ),
          _quickSlotMenu<LiteScroll>(
            title: switch (slots.scrollIndex) {
              0 => 'Pergamena Q',
              1 => 'Pergamena 1',
              _ => 'Pergamena rapida',
            },
            key: 'quick-scroll',
            current: slots.scroll,
            items: slots.availableScrolls,
            label: (item) => item.label,
            editable:
                editable &&
                widget.onQuickScroll != null &&
                (slots.scroll != null || slots.availableScrolls.isNotEmpty),
            assign: (item) => widget.onQuickScroll?.call(item) == true,
            confirmed: (updated, item) => updated.scroll == item,
          ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.refresh,
    builder: (context, _) {
      final grid = widget.read();
      final selected = _find(grid, _selected);
      final waiting = _pending != null && !_confirmed(grid);
      final editable = widget.canEdit() && !waiting;
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        backgroundColor: const Color(0xff281e29),
        surfaceTintColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
          child: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Griglia inventario',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: SingleChildScrollView(
                    child: grid == null
                        ? const Text('In attesa del personaggio.')
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${grid.side} × ${grid.side} · ${grid.occupied.length} caselle occupate',
                              ),
                              const SizedBox(height: 8),
                              if (widget.readQuickSlots?.call()
                                  case final slots?)
                                _quickSlots(slots, editable),
                              _board(grid, selected, editable),
                              const SizedBox(height: 8),
                              if (!widget.canEdit())
                                const Text('Spostamenti non disponibili.')
                              else
                                const Text(
                                  'Seleziona un oggetto e tocca una casella, oppure trascinalo sulla griglia.',
                                ),
                              if (selected != null &&
                                  selected.item.shape.rotatable)
                                TextButton.icon(
                                  key: const ValueKey('inventory-grid-rotate'),
                                  onPressed: !editable
                                      ? null
                                      : () => setState(
                                          () => _turns = (_turns + 1) % 4,
                                        ),
                                  icon: const Icon(Icons.rotate_right),
                                  label: Text('Ruota · ${_turns * 90}°'),
                                ),
                              if (selected != null &&
                                  widget.onDrop != null &&
                                  grid.droppableIds.contains(selected.item.id))
                                PopupMenuButton<String>(
                                  key: const ValueKey('inventory-item-actions'),
                                  enabled: editable,
                                  tooltip: 'Azioni oggetto',
                                  onSelected: (_) => _drop(selected.item.id),
                                  itemBuilder: (context) => [
                                    PopupMenuItem(
                                      value: 'drop',
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            grid.isFusionComponent(
                                                  selected.item.id,
                                                )
                                                ? 'Lascia a terra entrambe le armi fuse'
                                                : 'Lascia a terra qui',
                                          ),
                                          const Text(
                                            'Recuperalo prima di lasciare il piano.',
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              if (_message != null || waiting)
                                Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    _message ?? 'In attesa di conferma…',
                                  ),
                                ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                children: [
                                  for (final entry in grid.entries)
                                    if (entry.placement != null)
                                      _itemChip(entry, editable: editable),
                                ],
                              ),
                              if (grid.overflow.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                const Text('Fuori griglia'),
                                Wrap(
                                  spacing: 6,
                                  children: [
                                    for (final entry in grid.overflow)
                                      _itemChip(entry, editable: editable),
                                  ],
                                ),
                              ],
                              if (grid.entries.isEmpty)
                                const Text('Inventario vuoto.'),
                              if (widget.onPickUp != null &&
                                  grid.nearbyDrops.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                const Text('A terra, vicino a te'),
                                for (final drop in grid.nearbyDrops)
                                  TextButton.icon(
                                    key: ValueKey(
                                      'inventory-pickup-${drop.id}',
                                    ),
                                    onPressed: editable
                                        ? () => _pickUp(drop)
                                        : null,
                                    icon: _inventoryIllustration(drop.item, 18),
                                    label: Text(
                                      'Raccogli ${_itemLabel(drop.item)}',
                                    ),
                                  ),
                              ],
                            ],
                          ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Chiudi'),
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

String _itemLabel(LiteInventoryItem item) =>
    item.quantity > 1 ? '${item.label} ×${item.quantity}' : item.label;

Widget _inventoryIllustration(LiteInventoryItem item, double size) {
  if (item.weapon case final weapon?) {
    if (item.secondaryWeapon case final secondary?) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OculumLiteWeaponIcon(weapon: weapon, size: size / 2),
          OculumLiteWeaponIcon(weapon: secondary, size: size / 2),
        ],
      );
    }
    return OculumLiteWeaponIcon(weapon: weapon, size: size);
  }
  final icon = Icon(
    _itemIcon(item.kind),
    color: const Color(0xffffe0b0),
    size: size,
  );
  final artwork = item.artwork;
  if (artwork == null) return icon;
  return Image.asset(
    artwork,
    width: size,
    height: size,
    fit: BoxFit.contain,
    cacheHeight: 256,
    excludeFromSemantics: true,
    errorBuilder: (context, error, stackTrace) => icon,
  );
}

IconData _itemIcon(LiteInventoryKind kind) => switch (kind) {
  LiteInventoryKind.weapon => Icons.gavel,
  LiteInventoryKind.scroll => Icons.description_outlined,
  LiteInventoryKind.revivalToken => Icons.stars_outlined,
  LiteInventoryKind.lunarFragments => Icons.dark_mode_outlined,
  LiteInventoryKind.relic => Icons.ac_unit,
};

class _InventoryPainter extends CustomPainter {
  const _InventoryPainter({
    required this.grid,
    required this.cell,
    required this.selected,
    required this.preview,
    required this.valid,
  });

  final LiteInventoryGrid grid;
  final double cell;
  final String? selected;
  final List<Point<int>> preview;
  final bool valid;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final paint = Paint()..color = const Color(0xff211923);
    canvas.drawRect(Offset.zero & size, paint);

    Rect bounds(Point<int> point) =>
        Rect.fromLTWH(cell * point.x, cell * point.y, cell, cell).deflate(1);
    for (final occupied in grid.occupied.entries) {
      paint.color = occupied.value == selected
          ? const Color(0xff885e48)
          : const Color(0xff4a3945);
      canvas.drawRect(bounds(occupied.key), paint);
    }
    for (final point in preview) {
      paint.color = valid ? const Color(0xaa508765) : const Color(0xabac5550);
      canvas.drawRect(bounds(point), paint);
    }
    paint.color = const Color(0xff6d5150);
    final clip = canvas.getLocalClipBounds();
    final firstX = (clip.left / cell).floor().clamp(0, grid.side);
    final lastX = (clip.right / cell).ceil().clamp(0, grid.side);
    final firstY = (clip.top / cell).floor().clamp(0, grid.side);
    final lastY = (clip.bottom / cell).ceil().clamp(0, grid.side);
    for (var index = firstX; index <= lastX; index++) {
      canvas.drawLine(
        Offset(index * cell, 0),
        Offset(index * cell, size.height),
        paint,
      );
    }
    for (var index = firstY; index <= lastY; index++) {
      canvas.drawLine(
        Offset(0, index * cell),
        Offset(size.width, index * cell),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_InventoryPainter old) =>
      old.grid.side != grid.side ||
      old.cell != cell ||
      old.selected != selected ||
      old.valid != valid ||
      !mapEquals(old.grid.occupied, grid.occupied) ||
      !listEquals(old.preview, preview);
}
