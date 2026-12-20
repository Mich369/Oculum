part of '../../main.dart';

// ignore_for_file: invalid_use_of_protected_member, unused_element

extension _OculumVttPanels on _OculumHomePageState {
  Widget vttContextMenuAnchor({
    required Widget child,
    required Future<void> Function(Offset globalPosition) onOpen,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onSecondaryTapDown: (details) => onOpen(details.globalPosition),
      onLongPressStart: (details) => onOpen(details.globalPosition),
      child: child,
    );
  }

  List<OculumVttScene> orderedVttScenes({bool includeArchived = false}) {
    final scenes = vttState.scenes
        .where((scene) => includeArchived || !scene.archived)
        .toList(growable: false);
    scenes.sort((a, b) {
      final collection = a.collectionName.toLowerCase().compareTo(
        b.collectionName.toLowerCase(),
      );
      if (collection != 0) return collection;
      final order = a.sortOrder.compareTo(b.sortOrder);
      return order != 0 ? order : a.name.compareTo(b.name);
    });
    return scenes;
  }

  Widget vttSceneManagerPanel() {
    final scenes = orderedVttScenes();
    final active = vttSceneForDisplay();
    final remote = vttShowingRemoteScene;
    return gothicPanel(
      borderColor: tertiaryColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.layers, color: tertiaryColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t('Luoghi e scene', 'Places and scenes'),
                  style: TextStyle(
                    color: tertiaryColor,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (vttCanManageMap) ...<Widget>[
                IconButton(
                  tooltip: t('Nuova scena', 'New scene'),
                  onPressed: showCreateVttSceneDialog,
                  icon: const Icon(Icons.add),
                ),
                IconButton(
                  tooltip: t('Duplica scena', 'Duplicate scene'),
                  onPressed: () => showCreateVttSceneDialog(duplicate: true),
                  icon: const Icon(Icons.copy),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          if (remote)
            ListTile(
              dense: true,
              leading: const Icon(Icons.cast_connected),
              title: Text(active.name),
              subtitle: Text(
                '${active.collectionName}${active.levelName.isEmpty ? '' : ' / ${active.levelName}'}',
              ),
              trailing:
                  realtimeVttAssetProgress < 1 &&
                      realtimeVisibleVttAssetId.isNotEmpty
                  ? SizedBox(
                      width: 76,
                      child: LinearProgressIndicator(
                        value: realtimeVttAssetProgress <= 0
                            ? null
                            : realtimeVttAssetProgress,
                      ),
                    )
                  : const Icon(Icons.visibility),
            )
          else
            DropdownButtonFormField<String>(
              initialValue:
                  scenes.any((scene) => scene.id == vttState.activeSceneId)
                  ? vttState.activeSceneId
                  : null,
              isExpanded: true,
              decoration: fieldDecoration(t('Scena attiva', 'Active scene')),
              items: <DropdownMenuItem<String>>[
                for (final scene in scenes)
                  DropdownMenuItem<String>(
                    value: scene.id,
                    child: vttContextMenuAnchor(
                      onOpen: (position) =>
                          showVttSceneContextMenu(scene, position),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            scene.visibleToPlayers
                                ? Icons.visibility
                                : Icons.visibility_off,
                            size: 16,
                            color: scene.isPrimary
                                ? tertiaryColor
                                : Colors.white60,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${scene.collectionName} / ${scene.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value != null) activateVttScene(value);
              },
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (vttCanManageMap && !remote)
                OutlinedButton.icon(
                  key: const ValueKey('vtt-bundled-maps'),
                  onPressed: showBundledVttMapsDialog,
                  icon: const Icon(Icons.hexagon_outlined),
                  label: Text(t('Mappe pronte', 'Battle maps')),
                ),
              Chip(
                avatar: const Icon(Icons.place, size: 16),
                label: Text(active.collectionName),
              ),
              if (active.category.isNotEmpty)
                Chip(
                  avatar: const Icon(Icons.category_outlined, size: 16),
                  label: Text(active.category),
                ),
              if (active.levelName.isNotEmpty)
                Chip(
                  avatar: const Icon(Icons.stairs, size: 16),
                  label: Text(active.levelName),
                ),
              if (vttCanManageMap)
                IconButton.filledTonal(
                  tooltip: t('Modifica scena', 'Edit scene'),
                  onPressed: () => showEditVttSceneDialog(activeVttScene),
                  icon: const Icon(Icons.edit),
                ),
              if (vttUsesLocalMasterRoomState && realtimeService?.isConnected == true)
                FilledButton.icon(
                  onPressed: vttPublishing
                      ? null
                      : () => unawaited(
                          publishActiveVttScene(includeAsset: true),
                        ),
                  icon: Icon(vttPublishing ? Icons.sync : Icons.cast),
                  label: Text(t('Mostra ai giocatori', 'Show players')),
                ),
              if (!vttUsesLocalMasterRoomState && realtimeService?.isConnected == true)
                OutlinedButton.icon(
                  onPressed: requestRealtimeVttScene,
                  icon: const Icon(Icons.refresh),
                  label: Text(t('Aggiorna scena', 'Refresh scene')),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> showBundledVttMapsDialog() async {
    if (!vttCanManageMap || vttShowingRemoteScene) return;
    final campaign = _campaignTransitionToken;
    final selected = await showDialog<OculumVttBundledMap>(
      context: context,
      builder: (_) =>
          _VttMapLibrary(english: linguaInglese, accent: primaryColor),
    );
    if (!mounted || selected == null || campaign != _campaignTransitionToken) {
      return;
    }
    openBundledVttMap(selected);
  }

  Future<T?> _showVttSceneEditor<T>({required WidgetBuilder builder}) async {
    Future<dynamic>? dismissed;
    final result = await showDialog<T>(
      context: context,
      builder: (dialogContext) {
        dismissed = ModalRoute.of(dialogContext)?.completed;
        return builder(dialogContext);
      },
    );
    // The animation still builds the fields after Navigator.pop.
    await dismissed;
    return result;
  }

  Future<void> showCreateVttSceneDialog({bool duplicate = false}) async {
    if (!vttCanManageMap) return;
    final source = activeVttScene;
    final nameController = TextEditingController(
      text: duplicate ? '${activeVttScene.name} - copia' : '',
    );
    final placeController = TextEditingController(
      text: activeVttScene.collectionName,
    );
    final result = await _showVttSceneEditor<Map<String, String>>(
      builder: (dialogContext) => AlertDialog(
        title: Text(
          duplicate
              ? t('Duplica scena', 'Duplicate scene')
              : t('Nuova scena', 'New scene'),
        ),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: nameController,
                autofocus: true,
                maxLength: 100,
                decoration: fieldDecoration(t('Nome scena', 'Scene name')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: placeController,
                maxLength: 100,
                decoration: fieldDecoration(
                  t('Luogo o raccolta', 'Place or collection'),
                ),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(t('Annulla', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, <String, String>{
              'name': nameController.text,
              'place': placeController.text,
            }),
            child: Text(t('Crea', 'Create')),
          ),
        ],
      ),
    );
    nameController.dispose();
    placeController.dispose();
    if (!mounted || result == null || !identical(source, activeVttScene)) {
      return;
    }
    createVttScene(
      name: result['name'] ?? '',
      collectionName: result['place'],
      duplicateActive: duplicate,
    );
  }

  Future<void> showEditVttSceneDialog(OculumVttScene scene) async {
    if (!vttCanManageMap) return;
    final nameController = TextEditingController(text: scene.name);
    final placeController = TextEditingController(text: scene.collectionName);
    final categoryController = TextEditingController(text: scene.category);
    final levelController = TextEditingController(text: scene.levelName);
    final descriptionController = TextEditingController(
      text: scene.description,
    );
    final tagsController = TextEditingController(text: scene.tags.join(', '));
    var visible = scene.visibleToPlayers;
    var primary = scene.isPrimary;
    var archived = scene.archived;
    final result = await _showVttSceneEditor<Map<String, dynamic>>(
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(t('Modifica scena', 'Edit scene')),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextField(
                    controller: nameController,
                    decoration: fieldDecoration(t('Nome scena', 'Scene name')),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: placeController,
                    decoration: fieldDecoration(
                      t('Luogo o raccolta', 'Place or collection'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: categoryController,
                          decoration: fieldDecoration(
                            t('Categoria', 'Category'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: levelController,
                          decoration: fieldDecoration(
                            t('Piano o livello', 'Floor or level'),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: tagsController,
                    decoration: fieldDecoration(
                      t('Tag separati da virgola', 'Comma-separated tags'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descriptionController,
                    maxLines: 3,
                    decoration: fieldDecoration(
                      t('Descrizione', 'Description'),
                    ),
                  ),
                  SwitchListTile.adaptive(
                    value: visible,
                    onChanged: (value) => setDialogState(() => visible = value),
                    title: Text(
                      t('Visibile ai giocatori', 'Visible to players'),
                    ),
                  ),
                  SwitchListTile.adaptive(
                    value: primary,
                    onChanged: (value) => setDialogState(() => primary = value),
                    title: Text(
                      t('Scena principale del luogo', 'Primary place scene'),
                    ),
                  ),
                  SwitchListTile.adaptive(
                    value: archived,
                    onChanged: (value) =>
                        setDialogState(() => archived = value),
                    title: Text(t('Archiviata', 'Archived')),
                  ),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(t('Annulla', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, <String, dynamic>{
                'name': nameController.text.trim(),
                'place': placeController.text.trim(),
                'category': categoryController.text.trim(),
                'level': levelController.text.trim(),
                'description': descriptionController.text.trim(),
                'tags': tagsController.text,
                'visible': visible,
                'primary': primary,
                'archived': archived,
              }),
              child: Text(t('Salva', 'Save')),
            ),
          ],
        ),
      ),
    );
    for (final controller in <TextEditingController>[
      nameController,
      placeController,
      categoryController,
      levelController,
      descriptionController,
      tagsController,
    ]) {
      controller.dispose();
    }
    if (!mounted || result == null || !identical(scene, activeVttScene)) {
      return;
    }
    final oldPlace = scene.collectionName;
    mutateActiveVttScene((active) {
      active.name = '${result['name']}'.trim().isEmpty
          ? active.name
          : '${result['name']}'.trim();
      final nextPlace = '${result['place']}'.trim();
      if (nextPlace.isNotEmpty && nextPlace != oldPlace) {
        final existing = vttState.scenes.where(
          (candidate) =>
              candidate.collectionName.toLowerCase() == nextPlace.toLowerCase(),
        );
        active.collectionName = nextPlace;
        active.collectionId = existing.isEmpty
            ? oculumVttGenerateId('place')
            : existing.first.collectionId;
      }
      active.category = '${result['category']}';
      active.levelName = '${result['level']}';
      active.description = '${result['description']}';
      active.tags = '${result['tags']}'
          .split(',')
          .map((tag) => tag.trim())
          .where((tag) => tag.isNotEmpty)
          .toSet()
          .take(40)
          .toList();
      active.visibleToPlayers = result['visible'] == true;
      active.archived = result['archived'] == true;
      if (result['primary'] == true) {
        for (final candidate in vttState.scenes) {
          if (candidate.collectionId == active.collectionId) {
            candidate.isPrimary = candidate.id == active.id;
          }
        }
      } else {
        active.isPrimary = false;
      }
    }, includeAsset: true);
    vttState.normalize();
    setState(() {});
  }

  Future<void> showVttSceneContextMenu(
    OculumVttScene scene,
    Offset globalPosition,
  ) async {
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlay == null) return;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromPoints(globalPosition, globalPosition),
        Offset.zero & overlay.size,
      ),
      items: <PopupMenuEntry<String>>[
        PopupMenuItem(
          value: 'open',
          child: ListTile(
            leading: const Icon(Icons.open_in_new),
            title: Text(t('Apri scena', 'Open scene')),
          ),
        ),
        if (vttCanManageMap) ...<PopupMenuEntry<String>>[
          PopupMenuItem(
            value: 'edit',
            child: ListTile(
              leading: const Icon(Icons.edit),
              title: Text(t('Modifica', 'Edit')),
            ),
          ),
          PopupMenuItem(
            value: 'duplicate',
            child: ListTile(
              leading: const Icon(Icons.copy),
              title: Text(t('Duplica', 'Duplicate')),
            ),
          ),
          PopupMenuItem(
            value: 'up',
            child: ListTile(
              leading: const Icon(Icons.arrow_upward),
              title: Text(t('Sposta prima', 'Move earlier')),
            ),
          ),
          PopupMenuItem(
            value: 'down',
            child: ListTile(
              leading: const Icon(Icons.arrow_downward),
              title: Text(t('Sposta dopo', 'Move later')),
            ),
          ),
          PopupMenuItem(
            value: 'archive',
            child: ListTile(
              leading: Icon(scene.archived ? Icons.unarchive : Icons.archive),
              title: Text(
                scene.archived
                    ? t('Ripristina', 'Restore')
                    : t('Archivia', 'Archive'),
              ),
            ),
          ),
          const PopupMenuDivider(),
          PopupMenuItem(
            value: 'delete',
            enabled: vttState.scenes.length > 1,
            child: ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(t('Elimina', 'Delete')),
            ),
          ),
        ],
      ],
    );
    if (!mounted ||
        choice == null ||
        !vttCanManageMap ||
        !vttState.scenes.contains(scene)) {
      return;
    }
    switch (choice) {
      case 'open':
        activateVttScene(scene.id);
        break;
      case 'edit':
        if (scene.id != vttState.activeSceneId) {
          activateVttScene(scene.id);
        }
        await showEditVttSceneDialog(scene);
        break;
      case 'duplicate':
        if (scene.id != vttState.activeSceneId) activateVttScene(scene.id);
        createVttScene(name: '${scene.name} - copia', duplicateActive: true);
        break;
      case 'up':
        moveVttScene(scene, -1);
        break;
      case 'down':
        moveVttScene(scene, 1);
        break;
      case 'archive':
        archiveVttScene(scene, !scene.archived);
        break;
      case 'delete':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(t('Eliminare la scena?', 'Delete scene?')),
            content: Text(scene.name),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(t('Annulla', 'Cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(t('Elimina', 'Delete')),
              ),
            ],
          ),
        );
        if (confirmed == true && mounted && vttState.scenes.contains(scene)) {
          deleteVttScene(scene);
        }
        break;
    }
  }

  List<OculumVttTool> get vttAvailableTools => <OculumVttTool>[
    OculumVttTool.pan,
    OculumVttTool.select,
    OculumVttTool.ruler,
    if (vttModuleEnabled('ping')) OculumVttTool.ping,
    if (!vttShowingRemoteScene) ...[
      if (vttModuleEnabled('annotations')) ...<OculumVttTool>[
        OculumVttTool.line,
        OculumVttTool.rectangle,
        OculumVttTool.circle,
        OculumVttTool.cone,
        OculumVttTool.note,
      ],
      if (vttModuleEnabled('fog')) ...<OculumVttTool>[
        OculumVttTool.fogReveal,
        OculumVttTool.fogHide,
      ],
      if (vttModuleEnabled('walls_doors')) ...<OculumVttTool>[
        OculumVttTool.wall,
        OculumVttTool.halfWall,
        OculumVttTool.door,
      ],
      if (vttModuleEnabled('lights')) OculumVttTool.light,
      if (vttModuleEnabled('triggers')) OculumVttTool.trigger,
      OculumVttTool.erase,
    ],
  ];

  Widget _vttClearMeasurementButton() => IconButton(
    tooltip: t('Cancella misura', 'Clear measurement'),
    onPressed: vttMeasurePoints.isEmpty
        ? null
        : () {
            vttMeasurePoints.clear();
            vttCanvasRevision.value++;
          },
    icon: const Icon(Icons.clear_all),
  );

  Widget vttToolbarPanel() {
    final tools = vttAvailableTools;
    return gothicPanel(
      borderColor: primaryColor,
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                for (final tool in tools)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: IconButton(
                      tooltip: vttToolLabel(tool),
                      onPressed: !vttCanSelectTool(tool)
                          ? null
                          : () {
                              setState(() => vttTool = tool);
                              vttCanvasRevision.value++;
                            },
                      style: IconButton.styleFrom(
                        backgroundColor: vttTool == tool
                            ? primaryColor.withValues(alpha: 0.36)
                            : null,
                        foregroundColor: vttTool == tool
                            ? Colors.white
                            : Colors.white70,
                      ),
                      icon: Icon(vttToolIcon(tool)),
                    ),
                  ),
                const VerticalDivider(width: 12),
                IconButton(
                  tooltip: t('Annulla', 'Undo'),
                  onPressed: !vttCanManageMap || vttUndoHistory.isEmpty
                      ? null
                      : undoVttChange,
                  icon: const Icon(Icons.undo),
                ),
                IconButton(
                  tooltip: t('Ripristina', 'Redo'),
                  onPressed: !vttCanManageMap || vttRedoHistory.isEmpty
                      ? null
                      : redoVttChange,
                  icon: const Icon(Icons.redo),
                ),
                ValueListenableBuilder<int>(
                  valueListenable: vttCanvasRevision,
                  builder: (context, _, _) => _vttClearMeasurementButton(),
                ),
                IconButton(
                  tooltip: t('Griglia e scala', 'Grid and scale'),
                  onPressed: vttCanManageMap ? showVttGridSettingsDialog : null,
                  icon: const Icon(Icons.grid_4x4),
                ),
                IconButton(
                  tooltip: t('Moduli mappa', 'Map modules'),
                  onPressed: vttCanManageMap ? showVttModulesDialog : null,
                  icon: const Icon(Icons.extension),
                ),
                IconButton(
                  tooltip: t('Permessi', 'Permissions'),
                  onPressed: vttUsesLocalMasterRoomState ? showVttPermissionsDialog : null,
                  icon: const Icon(Icons.admin_panel_settings),
                ),
              ],
            ),
          ),
          if (vttCanManageMap && vttModuleEnabled('fog')) ...<Widget>[
            const Divider(height: 10),
            Row(
              children: <Widget>[
                Icon(Icons.visibility, size: 16, color: tertiaryColor),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: vttFogAudience,
                    isExpanded: true,
                    decoration: fieldDecoration(t('Nebbia per', 'Fog for')),
                    items: <DropdownMenuItem<String>>[
                      DropdownMenuItem(
                        value: 'party',
                        child: Text(t('Party condiviso', 'Shared party')),
                      ),
                      for (final tag
                          in realtimeUsers
                              .map(
                                (user) => normalizeOculumFriendTag(
                                  '${user['activeSheetTag'] ?? ''}',
                                ),
                              )
                              .where((tag) => tag.isNotEmpty)
                              .toSet())
                        DropdownMenuItem(value: tag, child: Text(tag)),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => vttFogAudience = value);
                      vttCanvasRevision.value++;
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Switch.adaptive(
                  value: activeVttScene.fogEnabled,
                  onChanged: (value) =>
                      mutateActiveVttScene((scene) => scene.fogEnabled = value),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> showVttGridSettingsDialog() async {
    if (!vttCanManageMap) return;
    final campaignId = activeCampaignId;
    final scene = activeVttScene;
    var showGrid = scene.showGrid;
    var gridType = scene.gridType;
    var gridSize = scene.gridSizePx;
    final minGrid = scene.bundledMap?.isTerritory == true ? 4.0 : 12.0;
    var distance = scene.distancePerCell;
    var unit = scene.distanceUnit;
    var diagonal = scene.diagonalRule;
    var snap = scene.snapToGrid;
    var showCoordinates = scene.showCoordinates;
    var lockAspectRatio = scene.lockAspectRatio;
    var rotation = scene.rotationDegrees;
    var widthMeters = mapWidthMetersValue();
    var heightMeters = mapHeightMetersValue();
    final aspectRatio = widthMeters / heightMeters;
    final widthController = TextEditingController(
      text: _oculumVttCompactNumber(widthMeters),
    );
    final heightController = TextEditingController(
      text: _oculumVttCompactNumber(heightMeters),
    );
    final formKey = GlobalKey<FormState>();
    String? validateScale(String? text, double min, double max) {
      final number = double.tryParse((text ?? '').replaceAll(',', '.'));
      if (number == null || !number.isFinite || number < min || number > max) {
        return '$min – $max';
      }
      return null;
    }

    Future<dynamic>? dismissed;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        dismissed = ModalRoute.of(dialogContext)?.completed;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(t('Griglia e misure', 'Grid and measurement')),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SegmentedButton<String>(
                        direction: MediaQuery.sizeOf(context).width < 490
                            ? Axis.vertical
                            : Axis.horizontal,
                        segments: <ButtonSegment<String>>[
                          ButtonSegment(
                            value: 'none',
                            label: Text(t('Nessuna', 'None')),
                          ),
                          ButtonSegment(
                            value: 'square',
                            label: Text(t('Quadrata', 'Square')),
                          ),
                          ButtonSegment(
                            value: 'hex',
                            label: Text(t('Esagonale', 'Hex')),
                          ),
                        ],
                        selected: <String>{gridType},
                        onSelectionChanged: (selection) =>
                            setDialogState(() => gridType = selection.first),
                      ),
                      if (gridType != 'none') ...[
                        SwitchListTile.adaptive(
                          key: const ValueKey('vtt-grid-visibility'),
                          contentPadding: EdgeInsets.zero,
                          value: showGrid,
                          onChanged: (value) =>
                              setDialogState(() => showGrid = value),
                          title: Text(t('Mostra griglia', 'Show grid')),
                        ),
                        SwitchListTile.adaptive(
                          key: const ValueKey('vtt-grid-snap'),
                          contentPadding: EdgeInsets.zero,
                          value: snap,
                          onChanged: (value) =>
                              setDialogState(() => snap = value),
                          title: Text(t('Snap alla griglia', 'Snap to grid')),
                          subtitle: Text(
                            snap
                                ? t(
                                    'Aggancia pedine e misure anche a griglia nascosta.',
                                    'Snap tokens and measurements even when hidden.',
                                  )
                                : t('Movimento libero', 'Free movement'),
                          ),
                        ),
                        if (showGrid)
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            value: showCoordinates,
                            onChanged: (value) =>
                                setDialogState(() => showCoordinates = value),
                            title: Text(
                              t('Mostra coordinate', 'Show coordinates'),
                            ),
                          ),
                      ],
                      const SizedBox(height: 16),
                      Text(
                        '${t('Dimensione cella', 'Cell size')}: ${gridSize.round()} px',
                      ),
                      Slider(
                        value: gridSize.clamp(minGrid, 512),
                        min: minGrid,
                        max: 512,
                        divisions: (512 - minGrid).round(),
                        onChanged: (value) =>
                            setDialogState(() => gridSize = value),
                      ),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: TextFormField(
                              initialValue: distance.toString(),
                              validator: (value) =>
                                  validateScale(value, .001, 100000),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: fieldDecoration(
                                t('Distanza per cella', 'Distance per cell'),
                              ),
                              onChanged: (value) => distance =
                                  double.tryParse(value.replaceAll(',', '.')) ??
                                  distance,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: unit,
                              isExpanded: true,
                              decoration: fieldDecoration(t('Unita', 'Unit')),
                              items: const <DropdownMenuItem<String>>[
                                DropdownMenuItem(
                                  value: 'cm',
                                  child: Text('cm'),
                                ),
                                DropdownMenuItem(value: 'm', child: Text('m')),
                                DropdownMenuItem(
                                  value: 'km',
                                  child: Text('km'),
                                ),
                                DropdownMenuItem(
                                  value: 'cells',
                                  child: Text('celle'),
                                ),
                              ],
                              onChanged: (value) => unit = value ?? unit,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: diagonal,
                        isExpanded: true,
                        decoration: fieldDecoration(
                          t('Diagonali', 'Diagonals'),
                        ),
                        items: <DropdownMenuItem<String>>[
                          DropdownMenuItem(
                            value: 'euclidean',
                            child: Text(t('Euclidea', 'Euclidean')),
                          ),
                          DropdownMenuItem(
                            value: 'chebyshev',
                            child: Text(t('Una cella', 'One cell')),
                          ),
                          DropdownMenuItem(
                            value: 'alternating',
                            child: Text(t('Alternata', 'Alternating')),
                          ),
                          DropdownMenuItem(
                            value: 'manhattan',
                            child: Text(t('Ortogonale', 'Orthogonal')),
                          ),
                        ],
                        onChanged: (value) => diagonal = value ?? diagonal,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: TextFormField(
                              validator: (value) =>
                                  validateScale(value, 1, 5000),
                              controller: widthController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: fieldDecoration(
                                t('Larghezza mappa', 'Map width'),
                              ),
                              onChanged: (value) {
                                final parsed = double.tryParse(
                                  value.replaceAll(',', '.'),
                                );
                                if (parsed == null ||
                                    !parsed.isFinite ||
                                    parsed <= 0 ||
                                    parsed > 5000) {
                                  return;
                                }
                                widthMeters = parsed;
                                if (lockAspectRatio) {
                                  heightMeters = parsed / aspectRatio;
                                  heightController.text =
                                      _oculumVttCompactNumber(heightMeters);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              validator: (value) =>
                                  validateScale(value, 1, 5000),
                              controller: heightController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: fieldDecoration(
                                t('Altezza mappa', 'Map height'),
                              ),
                              onChanged: (value) {
                                final parsed = double.tryParse(
                                  value.replaceAll(',', '.'),
                                );
                                if (parsed == null ||
                                    !parsed.isFinite ||
                                    parsed <= 0 ||
                                    parsed > 5000) {
                                  return;
                                }
                                heightMeters = parsed;
                                if (lockAspectRatio) {
                                  widthMeters = parsed * aspectRatio;
                                  widthController.text =
                                      _oculumVttCompactNumber(widthMeters);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      SwitchListTile.adaptive(
                        value: lockAspectRatio,
                        onChanged: (value) =>
                            setDialogState(() => lockAspectRatio = value),
                        title: Text(
                          t('Blocca proporzioni', 'Lock aspect ratio'),
                        ),
                      ),
                      Text(
                        '${t('Rotazione', 'Rotation')}: ${rotation.round()} deg',
                      ),
                      Slider(
                        value: rotation.clamp(-180, 180),
                        min: -180,
                        max: 180,
                        divisions: 72,
                        onChanged: (value) =>
                            setDialogState(() => rotation = value),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(t('Annulla', 'Cancel')),
              ),
              FilledButton(
                onPressed: () {
                  if (formKey.currentState?.validate() == true) {
                    Navigator.pop(dialogContext, true);
                  }
                },
                child: Text(t('Applica', 'Apply')),
              ),
            ],
          ),
        );
      },
    );
    // The fields are still mounted during the dialog's exit transition.
    await dismissed;
    widthController.dispose();
    heightController.dispose();
    if (result != true ||
        !mounted ||
        campaignId != activeCampaignId ||
        !vttCanManageMap ||
        !identical(scene, activeVttScene)) {
      return;
    }
    syncActiveVttSceneFromLegacyMapState();
    mutateActiveVttScene((active) {
      active.gridType = gridType;
      active.gridSizePx = gridSize.clamp(minGrid, 512);
      active.distancePerCell = distance.clamp(0.001, 100000);
      active.distanceUnit = unit;
      active.diagonalRule = diagonal;
      active.snapToGrid = snap;
      active.showGrid = showGrid;
      active.showCoordinates = showCoordinates;
      active.lockAspectRatio = lockAspectRatio;
      active.rotationDegrees = rotation.clamp(-180, 180);
      active.widthMeters = widthMeters.clamp(1, 5000);
      active.heightMeters = heightMeters.clamp(1, 5000);
    });
    // Keep unsaved notes, image, live tokens and the current camera intact.
    mapWidthMetersController.text = _oculumVttCompactNumber(scene.widthMeters);
    mapHeightMetersController.text = _oculumVttCompactNumber(
      scene.heightMeters,
    );
    setState(() {});
  }

  Future<void> showVttModulesDialog() async {
    if (!vttCanManageMap) return;
    final scene = activeVttScene;
    var bypass = vttState.masterBypassCollisions;
    final working = Map<String, bool>.from(vttState.modules);
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(t('Moduli mappa', 'Map modules')),
          content: SizedBox(
            width: 480,
            height: min(560, MediaQuery.of(context).size.height * 0.65),
            child: ListView(
              children: <Widget>[
                if (vttUsesLocalMasterRoomState)
                  SwitchListTile.adaptive(
                    key: const ValueKey('vtt-master-bypass'),
                    value: bypass,
                    onChanged: (value) => setDialogState(() => bypass = value),
                    title: Text(
                      t(
                        'Il Master ignora le collisioni',
                        'Master ignores collisions',
                      ),
                    ),
                    subtitle: Text(
                      t(
                        'Solo quando il Master trascina le pedine.',
                        'Only when the Master drags tokens.',
                      ),
                    ),
                  ),
                for (final entry in working.entries)
                  SwitchListTile.adaptive(
                    value: entry.value,
                    onChanged: (value) =>
                        setDialogState(() => working[entry.key] = value),
                    title: Text(vttModuleLabel(entry.key)),
                  ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(t('Annulla', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(t('Salva', 'Save')),
            ),
          ],
        ),
      ),
    );
    if (result != true ||
        !mounted ||
        !vttCanManageMap ||
        !identical(scene, activeVttScene)) {
      return;
    }
    setState(() {
      if (vttUsesLocalMasterRoomState) vttState.masterBypassCollisions = bypass;
      if (working['walls_doors'] != true &&
          const {
            OculumVttTool.wall,
            OculumVttTool.halfWall,
            OculumVttTool.door,
          }.contains(vttTool)) {
        vttTool = OculumVttTool.select;
        _clearVttInteraction();
      }
      vttState.modules
        ..clear()
        ..addAll(working);
      if (!vttAvailableTools.contains(vttTool)) {
        vttTool = OculumVttTool.pan;
        _clearVttInteraction();
      }
    });
    vttCanvasRevision.value++;
    programmaSalvataggio(invalidateCaches: false);
    scheduleVttRealtimePublish();
  }

  String vttModuleLabel(String key) {
    return <String, String>{
          'advanced_measurement': t(
            'Misurazione avanzata',
            'Advanced measurement',
          ),
          'fog': t('Nebbia di guerra', 'Fog of war'),
          'dynamic_vision': t('Visione dinamica', 'Dynamic vision'),
          'walls_doors': t('Muri e porte', 'Walls and doors'),
          'initiative': t('Iniziativa', 'Initiative'),
          'combat': t('Combattimento', 'Combat'),
          'conditions': t('Condizioni', 'Conditions'),
          'areas': t('Aree di effetto', 'Areas of effect'),
          'ping': 'Ping',
          'annotations': t('Annotazioni', 'Annotations'),
          'lights': t('Luci', 'Lights'),
          'triggers': t('Trigger e zone', 'Triggers and zones'),
          'ambient_audio': t('Audio ambientale', 'Ambient audio'),
          'random_tables': t('Tabelle casuali', 'Random tables'),
          'calendar_weather': t('Calendario e meteo', 'Calendar and weather'),
        }[key] ??
        key;
  }

  Future<void> showVttPermissionsDialog() async {
    if (!vttUsesLocalMasterRoomState) return;
    final campaign = _campaignTransitionToken;
    final working = <String, Map<String, bool>>{
      for (final entry in vttState.permissions.entries)
        entry.key: Map<String, bool>.from(entry.value),
    };
    var selectedRole = 'player';
    const permissions = <String>[
      'view',
      'tokens',
      'doors',
      'sheets',
      'stats',
      'notes',
      'chat',
      'rolls',
      'scene',
      'map',
      'audio',
      'ping',
      'tools',
      'bestiary',
      'manual',
      'secret_images',
    ];
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(t('Permessi mappa', 'Map permissions')),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  DropdownButtonFormField<String>(
                    initialValue: selectedRole,
                    decoration: fieldDecoration(t('Ruolo', 'Role')),
                    items: <DropdownMenuItem<String>>[
                      for (final role in <String>[
                        'master',
                        'co_master',
                        'player',
                        'observer',
                      ])
                        DropdownMenuItem(value: role, child: Text(role)),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => selectedRole = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final itemWidth = constraints.maxWidth >= 520
                          ? (constraints.maxWidth - 8) / 2
                          : constraints.maxWidth;
                      return Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: <Widget>[
                          for (final permission in permissions)
                            SizedBox(
                              width: itemWidth,
                              child: SwitchListTile.adaptive(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                value:
                                    working[selectedRole]?[permission] ?? false,
                                onChanged: selectedRole == 'master'
                                    ? null
                                    : (value) => setDialogState(
                                        () =>
                                            working[selectedRole]![permission] =
                                                value,
                                      ),
                                title: Text(vttPermissionLabel(permission)),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(t('Annulla', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(t('Salva', 'Save')),
            ),
          ],
        ),
      ),
    );
    if (result != true ||
        !mounted ||
        !vttUsesLocalMasterRoomState ||
        campaign != _campaignTransitionToken) {
      return;
    }
    final restoreView = working.entries.any(
      (entry) => entry.value['view'] == true &&
          vttState.permissions[entry.key]?['view'] != true,
    );
    setState(() => vttState.permissions = working);
    programmaSalvataggio(invalidateCaches: false);
    scheduleVttRealtimePublish(includeAsset: restoreView);
  }

  String vttPermissionLabel(String permission) =>
      <String, String>{
        'view': t('Vedere la mappa', 'View map'),
        'tokens': t('Muovere pedine', 'Move tokens'),
        'doors': t('Aprire porte', 'Open doors'),
        'sheets': t('Modificare schede', 'Edit sheets'),
        'stats': t('Vedere statistiche', 'View stats'),
        'notes': t('Vedere note', 'View notes'),
        'chat': t('Usare chat', 'Use chat'),
        'rolls': t('Usare tiri', 'Use rolls'),
        'scene': t('Cambiare scena', 'Change scene'),
        'map': t('Modificare mappa', 'Edit map'),
        'audio': t('Controllare audio', 'Control audio'),
        'ping': t('Creare ping', 'Create pings'),
        'tools': t('Usare strumenti', 'Use tools'),
        'bestiary': t('Accedere al bestiario', 'Access bestiary'),
        'manual': t('Accedere al manuale', 'Access manual'),
        'secret_images': t('Vedere immagini segrete', 'View secret images'),
      }[permission] ??
      permission;
}

class _VttMapLibrary extends StatefulWidget {
  const _VttMapLibrary({required this.english, required this.accent});
  final bool english;
  final Color accent;

  @override
  State<_VttMapLibrary> createState() => _VttMapLibraryState();
}

class _VttMapLibraryState extends State<_VttMapLibrary> {
  final search = TextEditingController();
  final scroll = ScrollController();
  String query = '';

  @override
  void dispose() {
    search.dispose();
    scroll.dispose();
    super.dispose();
  }

  void filter(String value) {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() => query = value.trim().toLowerCase());
  }

  @override
  Widget build(BuildContext context) {
    final english = widget.english;
    final accent = widget.accent;
    final words = query.split(RegExp(r'\s+'));
    final results = oculumVttBundledMaps
        .where((map) {
          final names = '${map.nameIt} ${map.nameEn} ${map.id}'.toLowerCase();
          return words.every(names.contains);
        })
        .toList(growable: false);
    final theme = Theme.of(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: accent.withValues(alpha: .62)),
      ),
      child: SizedBox(
        width: 1060,
        height: 794,
        child: LayoutBuilder(
          builder: (context, bounds) {
            final compact = bounds.maxHeight < 360;
            final columns = bounds.maxWidth >= 830
                ? 3
                : bounds.maxWidth >= 524
                ? 2
                : 1;
            final cardWidth =
                (bounds.maxWidth - 24 - 12 * (columns - 1)) / columns;
            final fontHeight = MediaQuery.textScalerOf(context).scale(15) * 1.4;
            final preview = min(
              cardWidth / OculumVttBundledMap.aspectRatio,
              220.0,
            );
            return Column(
              children: [
                if (!compact)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 6, 4),
                    child: Row(
                      children: [
                        Icon(Icons.map_outlined, color: accent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            english ? 'Battle maps' : 'Mappe pronte',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            '${results.length} / ${oculumVttBundledMaps.length}',
                            style: TextStyle(color: accent),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                          tooltip: english ? 'Cancel' : 'Annulla',
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const ValueKey('vtt-board-search'),
                          controller: search,
                          textInputAction: TextInputAction.search,
                          onChanged: filter,
                          onSubmitted: (_) {
                            if (results.length == 1) {
                              Navigator.pop(context, results.single);
                            }
                          },
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.search),
                            hintText: english
                                ? 'Search by place or map'
                                : 'Cerca luogo o mappa',
                            isDense: true,
                            suffixIcon: query.isEmpty
                                ? null
                                : IconButton(
                                    key: const ValueKey('vtt-board-clear'),
                                    tooltip: english
                                        ? 'Clear search'
                                        : 'Cancella ricerca',
                                    icon: const Icon(Icons.clear),
                                    onPressed: () {
                                      search.clear();
                                      filter('');
                                    },
                                  ),
                          ),
                        ),
                      ),
                      if (compact)
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                          tooltip: english ? 'Cancel' : 'Annulla',
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: results.isEmpty
                      ? Center(
                          child: SingleChildScrollView(
                            child: Text(
                              english
                                  ? 'No matching maps'
                                  : 'Nessuna mappa trovata',
                            ),
                          ),
                        )
                      : Scrollbar(
                          controller: scroll,
                          child: GridView.builder(
                            controller: scroll,
                            scrollCacheExtent: ScrollCacheExtent.pixels(
                              compact ? 96 : 250,
                            ),
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  mainAxisSpacing: 12,
                                  crossAxisSpacing: 12,
                                  mainAxisExtent: preview + 2 * fontHeight + 20,
                                ),
                            itemCount: results.length,
                            itemBuilder: (context, index) {
                              final map = results[index];
                              final name = map.name(english: english);
                              return Semantics(
                                button: true,
                                child: Material(
                                  color: accent.withValues(alpha: .06),
                                  clipBehavior: Clip.antiAlias,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    side: BorderSide(
                                      color: accent.withValues(alpha: .4),
                                    ),
                                  ),
                                  child: InkWell(
                                    key: ValueKey('vtt-board-${map.id}'),
                                    onTap: () => Navigator.pop(context, map),
                                    focusColor: accent.withValues(alpha: .26),
                                    hoverColor: accent.withValues(alpha: .13),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        SizedBox(
                                          height: preview,
                                          child: Image.asset(
                                            map.assetPath,
                                            fit: BoxFit.contain,
                                            cacheWidth:
                                                (preview *
                                                        OculumVttBundledMap
                                                            .aspectRatio *
                                                        MediaQuery.devicePixelRatioOf(
                                                          context,
                                                        ))
                                                    .ceil()
                                                    .clamp(1, 1586),
                                            excludeFromSemantics: true,
                                          ),
                                        ),
                                        Expanded(
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                            ),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    name,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 15,
                                                      height: 1.35,
                                                    ),
                                                  ),
                                                ),
                                                Icon(
                                                  Icons.chevron_right,
                                                  color: accent,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
